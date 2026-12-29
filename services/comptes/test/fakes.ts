import type { Evenement, Langue, Role, StatutCompte } from '@resto/contracts';
import { ErreurMetier } from '../src/commun/erreurs.js';
import type { Horloge } from '../src/commun/horloge.js';
import type {
  AccordConditions,
  ActiviteUtilisateur,
  ChampsAdmin,
  ChampsProfil,
  DepotJetons,
  EnvoyeurEmail,
  IdentiteGoogle,
  VerificateurGoogle,
  DepotUtilisateurs,
  EnvoyeurSms,
  FiltresComptes,
  JetonRafraichissement,
  NouvelUtilisateur,
  ResultatEssai,
  StockageCodes,
  UtilisateurAvecSecret,
} from '../src/domaine/modele.js';

// Implémentations en mémoire, fidèles aux règles des implémentations MongoDB et Redis.

export class HorlogeFixe implements Horloge {
  constructor(public t = new Date('2026-12-16T08:00:00Z')) {}
  maintenant() {
    return new Date(this.t);
  }
  avancer(secondes: number) {
    this.t = new Date(this.t.getTime() + secondes * 1000);
  }
}

export class EnvoyeurSmsMemoire implements EnvoyeurSms {
  envois: Array<{ telephone: string; texte: string }> = [];
  async envoyer(telephone: string, texte: string) {
    this.envois.push({ telephone, texte });
  }
  dernierCode(): string {
    const dernier = this.envois.at(-1);
    if (!dernier) throw new Error('aucun SMS envoyé');
    return dernier.texte.match(/\d{6}/)![0];
  }
}

export class StockageCodesMemoire implements StockageCodes {
  private codes = new Map<string, { h: string; essais: number; expire: number }>();
  private envois = new Map<string, { n: number; expire: number }>();
  constructor(private readonly horloge: Horloge) {}
  private now() {
    return this.horloge.maintenant().getTime();
  }
  async compterEnvoi(tel: string, fenetreS: number) {
    const e = this.envois.get(tel);
    if (!e || e.expire <= this.now()) {
      this.envois.set(tel, { n: 1, expire: this.now() + fenetreS * 1000 });
      return 1;
    }
    e.n += 1;
    return e.n;
  }
  async enregistrer(tel: string, h: string, dureeS: number) {
    this.codes.set(tel, { h, essais: 0, expire: this.now() + dureeS * 1000 });
  }
  async essayer(tel: string, h: string, max: number): Promise<ResultatEssai> {
    const c = this.codes.get(tel);
    if (!c || c.expire <= this.now()) return 'absent';
    if (c.essais >= max) return 'bloque';
    if (c.h === h) return 'ok';
    c.essais += 1;
    return 'invalide';
  }
  async supprimer(tel: string) {
    this.codes.delete(tel);
  }
}

export class DepotUtilisateursMemoire implements DepotUtilisateurs {
  utilisateurs = new Map<string, UtilisateurAvecSecret>();
  statuts = new Map<string, StatutCompte>();
  creation = new Map<string, string>();
  private n = 0;
  outbox: Evenement[] = [];
  private sansSecret(u?: UtilisateurAvecSecret) {
    if (!u) return null;
    const { hashMotDePasse: _, ...reste } = u;
    return structuredClone(reste);
  }
  async parId(id: string) {
    return this.sansSecret(this.utilisateurs.get(id));
  }
  async parTelephone(tel: string) {
    return this.sansSecret([...this.utilisateurs.values()].find((u) => u.telephone === tel));
  }
  async parEmail(email: string) {
    const u = [...this.utilisateurs.values()].find((x) => x.email === email);
    return u ? structuredClone(u) : null;
  }
  google = new Map<string, string>();
  async parGoogle(sub: string) {
    const id = this.google.get(sub);
    return id ? this.sansSecret(this.utilisateurs.get(id)) : null;
  }
  async lierGoogle(id: string, sub: string) {
    this.google.set(sub, id);
  }
  async creer(u: NouvelUtilisateur, e: Evenement<'comptes.utilisateur.cree'>) {
    const tous = [...this.utilisateurs.values()];
    if (u.email && tous.some((x) => x.email === u.email))
      throw new ErreurMetier('EMAIL_DEJA_UTILISE');
    if (u.telephone && tous.some((x) => x.telephone === u.telephone)) {
      throw new ErreurMetier('TELEPHONE_DEJA_UTILISE');
    }
    const { hashMotDePasse, googleSub, conditions, ...reste } = u;
    if (conditions) this.accords.set(u.id, conditions);
    if (googleSub) this.google.set(googleSub, u.id);
    this.utilisateurs.set(u.id, { ...reste, ...(hashMotDePasse && { hashMotDePasse }) });
    this.creation.set(u.id, new Date(Date.UTC(2026, 11, 1) + ++this.n * 1000).toISOString());
    this.outbox.push(e);
  }
  accords = new Map<string, AccordConditions>();
  async accepterConditions(id: string, accord: AccordConditions) {
    const u = this.utilisateurs.get(id);
    if (!u) return null;
    u.conditionsVersion = accord.version;
    this.accords.set(id, accord);
    return this.sansSecret(u);
  }
  async supprimer(id: string, e: Evenement<'comptes.utilisateur.supprime'>) {
    if (!this.utilisateurs.delete(id)) return false;
    this.outbox.push(e);
    return true;
  }
  async modifierAdmin(id: string, champs: ChampsAdmin) {
    const avant = this.utilisateurs.get(id);
    if (!avant) return null;
    const { email, ...reste } = champs;
    if (email && [...this.utilisateurs.values()].some((x) => x.id !== id && x.email === email))
      throw new ErreurMetier('EMAIL_DEJA_UTILISE');
    await this.modifier(id, reste);
    const u = this.utilisateurs.get(id)!;
    if (email !== undefined && email !== avant.email) {
      if (email) u.email = email;
      else delete u.email;
      for (const [sub, uid] of this.google) if (uid === id) this.google.delete(sub);
    }
    if (!u.email && !u.telephone) {
      this.utilisateurs.set(id, avant);
      throw new ErreurMetier('VALIDATION', { champ: 'telephone' });
    }
    return this.admin(id);
  }
  async modifier(id: string, champs: ChampsProfil) {
    const u = this.utilisateurs.get(id);
    if (!u) return null;
    if (
      champs.telephone &&
      [...this.utilisateurs.values()].some((x) => x.id !== id && x.telephone === champs.telephone)
    )
      throw new ErreurMetier('TELEPHONE_DEJA_UTILISE');
    const copie: Record<string, unknown> = { ...u };
    for (const [k, val] of Object.entries(champs)) {
      if (val === undefined) continue;
      copie[k] = val ?? undefined;
    }
    const nouveau = JSON.parse(JSON.stringify(copie)) as UtilisateurAvecSecret;
    this.utilisateurs.set(id, nouveau);
    return this.sansSecret(nouveau);
  }
  async statut(id: string) {
    return this.utilisateurs.has(id) ? (this.statuts.get(id) ?? 'actif') : null;
  }
  private admin(id: string) {
    return {
      ...this.sansSecret(this.utilisateurs.get(id))!,
      statut: this.statuts.get(id) ?? ('actif' as StatutCompte),
      creeLe: this.creation.get(id) ?? '2026-12-01T00:00:00.000Z',
    };
  }
  async lister(f: FiltresComptes, page: number, taillePage: number) {
    const q = f.q?.toLowerCase();
    const tous = [...this.utilisateurs.keys()]
      .map((id) => this.admin(id))
      .filter((u) => !f.role || u.roles.includes(f.role))
      .filter((u) => !f.statut || u.statut === f.statut)
      .filter(
        (u) =>
          !q || [u.nom, u.email ?? '', u.telephone ?? ''].some((x) => x.toLowerCase().includes(q)),
      )
      .sort((a, b) => b.creeLe.localeCompare(a.creeLe));
    return { elements: tous.slice((page - 1) * taillePage, page * taillePage), total: tous.length };
  }
  async changerStatut(id: string, statut: StatutCompte) {
    if (!this.utilisateurs.has(id)) return null;
    this.statuts.set(id, statut);
    return this.admin(id);
  }
  async ajouterRole(
    id: string,
    role: Role,
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    const u = this.utilisateurs.get(id);
    if (!u || u.roles.includes(role)) return null;
    u.roles.push(role);
    this.outbox.push(evenement([...u.roles]));
    return [...u.roles];
  }
  async definirMotDePasse(id: string, hash: string) {
    const u = this.utilisateurs.get(id);
    if (u) u.hashMotDePasse = hash;
  }
  configures = new Map<string, string>();
  async motDePasseConfigure(id: string) {
    return this.configures.get(id) ?? null;
  }
  async retenirMotDePasseConfigure(id: string, hash: string) {
    this.configures.set(id, hash);
  }
  async definirRoles(
    id: string,
    roles: Role[],
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    const u = this.utilisateurs.get(id);
    if (!u) return null;
    const memes = u.roles.length === roles.length && roles.every((r) => u.roles.includes(r));
    u.roles = [...roles];
    if (!memes) this.outbox.push(evenement([...roles]));
    return this.admin(id);
  }
}

/** Réponses de Restaurants et de Commandes, réglées par chaque test. */
export class ActiviteFactice implements ActiviteUtilisateur {
  restaurants: string[] = [];
  enCours = 0;
  panne = false;
  async restaurantsDe() {
    if (this.panne) throw new ErreurMetier('SERVICE_INDISPONIBLE');
    return this.restaurants;
  }
  async commandesEnCours() {
    return this.enCours;
  }
}

export class DepotJetonsMemoire implements DepotJetons {
  jetons = new Map<string, JetonRafraichissement & { hash: string }>();
  async enregistrer(j: JetonRafraichissement & { hash: string }) {
    this.jetons.set(j.id, { ...j });
  }
  async parHash(hash: string) {
    const j = [...this.jetons.values()].find((x) => x.hash === hash);
    return j ? { ...j } : null;
  }
  async consommer(id: string, le: Date) {
    const j = this.jetons.get(id);
    if (!j || j.utiliseLe) return false;
    j.utiliseLe = le;
    return true;
  }
  async revoquerUtilisateur(utilisateurId: string, le: Date) {
    for (const j of this.jetons.values())
      if (j.utilisateurId === utilisateurId && !j.revoqueLe) j.revoqueLe = le;
  }
  async revoquerFamille(familleId: string, le: Date) {
    for (const j of this.jetons.values())
      if (j.familleId === familleId && !j.revoqueLe) j.revoqueLe = le;
  }
}

export class EnvoyeurEmailMemoire implements EnvoyeurEmail {
  envois: Array<{ a: string; sujet: string; texte: string }> = [];
  async envoyer(m: { a: string; sujet: string; texte: string }) {
    this.envois.push({ a: m.a, sujet: m.sujet, texte: m.texte });
  }
  dernierCode(a: string): string {
    const e = [...this.envois].reverse().find((x) => x.a === a);
    return /\b(\d{6})\b/.exec(e?.texte ?? '')?.[1] ?? '';
  }
}

/** Jetons Google de test : `google:<sub>:<email>[:<nom>]` est valide, tout le reste est refusé. */
export class VerificateurGoogleFactice implements VerificateurGoogle {
  configure = true;
  async verifier(idToken: string): Promise<IdentiteGoogle> {
    const [prefixe, sub, email, nom] = idToken.split(':');
    if (prefixe !== 'google' || !sub || !email) throw new ErreurMetier('GOOGLE_JETON_INVALIDE');
    return { sub, email, ...(nom && { nom }) };
  }
}
