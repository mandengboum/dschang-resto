import type { Evenement, Langue, Role } from '@resto/contracts';
import { ErreurMetier } from '../src/commun/erreurs.js';
import type { Horloge } from '../src/commun/horloge.js';
import type {
  DepotJetons,
  DepotUtilisateurs,
  EnvoyeurSms,
  JetonRafraichissement,
  NouvelUtilisateur,
  ResultatEssai,
  StockageCodes,
  UtilisateurAvecSecret,
} from '../src/domaine/modele.js';

// Implémentations en mémoire, fidèles aux règles des implémentations PostgreSQL et Redis.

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
  async creer(u: NouvelUtilisateur, e: Evenement<'comptes.utilisateur.cree'>) {
    const tous = [...this.utilisateurs.values()];
    if (u.email && tous.some((x) => x.email === u.email))
      throw new ErreurMetier('EMAIL_DEJA_UTILISE');
    if (u.telephone && tous.some((x) => x.telephone === u.telephone)) {
      throw new ErreurMetier('TELEPHONE_DEJA_UTILISE');
    }
    const { hashMotDePasse, ...reste } = u;
    this.utilisateurs.set(u.id, { ...reste, ...(hashMotDePasse && { hashMotDePasse }) });
    this.outbox.push(e);
  }
  async modifier(id: string, champs: { nom?: string; langue?: Langue }) {
    const u = this.utilisateurs.get(id);
    if (!u) return null;
    if (champs.nom) u.nom = champs.nom;
    if (champs.langue) u.langue = champs.langue;
    return this.sansSecret(u);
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
  async revoquerFamille(familleId: string, le: Date) {
    for (const j of this.jetons.values())
      if (j.familleId === familleId && !j.revoqueLe) j.revoqueLe = le;
  }
}
