import { Injectable } from '@nestjs/common';
import { ajouterEnveloppe, champsEnDouble, echapperRegex, type Filter } from '@resto/base-mongo';
import type { Evenement, Role, StatutCompte } from '@resto/contracts';
import { ErreurMetier } from '../commun/erreurs.js';
import { Base } from '../db/base.js';
import type { DocJeton, DocMotDePasseConfigure, DocUtilisateur } from '../db/collections.js';
import type {
  AccordConditions,
  ChampsAdmin,
  ChampsProfil,
  DepotUtilisateurs,
  FiltresComptes,
  NouvelUtilisateur,
  Utilisateur,
  UtilisateurAdmin,
  UtilisateurAvecSecret,
} from '../domaine/modele.js';

function versUtilisateur(l: DocUtilisateur): UtilisateurAvecSecret {
  return {
    id: l._id,
    nom: l.nom,
    roles: l.roles,
    langue: l.langue,
    ...(l.telephone && { telephone: l.telephone }),
    ...(l.email && { email: l.email }),
    ...(l.photo_url && { photoUrl: l.photo_url }),
    ...(l.quartier && { quartier: l.quartier }),
    ...(l.adresse && { adresse: l.adresse }),
    ...(l.conditions_version && { conditionsVersion: l.conditions_version }),
    ...(l.hash_mot_de_passe && { hashMotDePasse: l.hash_mot_de_passe }),
  };
}

function versAdmin(l: DocUtilisateur): UtilisateurAdmin {
  const { hashMotDePasse: _, ...u } = versUtilisateur(l);
  return { ...u, statut: l.statut, creeLe: l.cree_le.toISOString() };
}

/** Code MongoDB d'un document refusé par les règles de sa collection. */
const DOCUMENT_REFUSE = 121;

/** Doublon de contact, ou compte laissé sans téléphone ni e-mail ; toute autre erreur est rendue telle quelle. */
function erreurContact(e: unknown): unknown {
  const double = champsEnDouble(e);
  if (double?.includes('email')) return new ErreurMetier('EMAIL_DEJA_UTILISE');
  if (double?.includes('telephone')) return new ErreurMetier('TELEPHONE_DEJA_UTILISE');
  if ((e as { code?: unknown }).code === DOCUMENT_REFUSE)
    return new ErreurMetier('VALIDATION', { champ: 'telephone' });
  return e;
}

function sansSecret(l: DocUtilisateur | null): Utilisateur | null {
  if (!l) return null;
  const { hashMotDePasse: _, ...reste } = versUtilisateur(l);
  return reste;
}

/** Retire les champs `undefined` : ceux-là ne sont pas modifiés. */
function renseignes<T extends object>(champs: T): Partial<T> {
  return Object.fromEntries(
    Object.entries(champs).filter(([, v]) => v !== undefined),
  ) as Partial<T>;
}

@Injectable()
export class DepotUtilisateursMongo implements DepotUtilisateurs {
  constructor(private readonly base: Base) {}

  private get utilisateurs() {
    return this.base.acces.col<DocUtilisateur>('utilisateurs');
  }

  async parId(id: string) {
    return sansSecret(await this.utilisateurs.un({ _id: id }));
  }

  async parTelephone(telephone: string) {
    return sansSecret(await this.utilisateurs.un({ telephone }));
  }

  async parEmail(email: string) {
    const l = await this.utilisateurs.un({ email });
    return l ? versUtilisateur(l) : null;
  }

  async parGoogle(sub: string) {
    return sansSecret(await this.utilisateurs.un({ google_sub: sub }));
  }

  async lierGoogle(id: string, sub: string) {
    await this.utilisateurs.modifier(
      { _id: id },
      { $set: { google_sub: sub, modifie_le: new Date() } },
    );
  }

  async creer(u: NouvelUtilisateur, evenement: Evenement<'comptes.utilisateur.cree'>) {
    const maintenant = new Date();
    try {
      await this.base.transaction(async (tx) => {
        await tx.col<DocUtilisateur>('utilisateurs').inserer({
          _id: u.id,
          nom: u.nom,
          telephone: u.telephone ?? null,
          email: u.email ?? null,
          hash_mot_de_passe: u.hashMotDePasse ?? null,
          google_sub: u.googleSub ?? null,
          roles: u.roles,
          langue: u.langue,
          photo_url: u.photoUrl ?? null,
          quartier: null,
          adresse: null,
          conditions_version: u.conditions?.version ?? null,
          conditions_acceptees_le: u.conditions?.le ?? null,
          statut: 'actif',
          motif_suspension: null,
          statut_modifie_le: null,
          cree_le: maintenant,
          modifie_le: maintenant,
        });
        await ajouterEnveloppe(tx, evenement);
      });
    } catch (e) {
      throw erreurContact(e);
    }
  }

  async accepterConditions(id: string, accord: AccordConditions) {
    return sansSecret(
      await this.utilisateurs.modifierEtLire(
        { _id: id },
        {
          $set: {
            conditions_version: accord.version,
            conditions_acceptees_le: accord.le,
            modifie_le: new Date(),
          },
        },
      ),
    );
  }

  supprimer(id: string, evenement: Evenement<'comptes.utilisateur.supprime'>) {
    return this.base.transaction(async (tx) => {
      if (!(await tx.col<DocUtilisateur>('utilisateurs').effacer({ _id: id }))) return false;
      // Les jetons de rafraîchissement partent avec le compte.
      await tx.col<DocJeton>('jetons_rafraichissement').effacerTous({ utilisateur_id: id });
      await ajouterEnveloppe(tx, evenement);
      return true;
    });
  }

  async modifier(id: string, champs: ChampsProfil) {
    try {
      return sansSecret(
        await this.utilisateurs.modifierEtLire(
          { _id: id },
          {
            $set: {
              ...renseignes({
                nom: champs.nom,
                langue: champs.langue,
                telephone: champs.telephone,
                photo_url: champs.photoUrl,
                quartier: champs.quartier,
                adresse: champs.adresse,
              }),
              modifie_le: new Date(),
            },
          },
        ),
      );
    } catch (e) {
      throw erreurContact(e);
    }
  }

  async modifierAdmin(id: string, c: ChampsAdmin) {
    try {
      const u = await this.base.transaction(async (tx) => {
        const utilisateurs = tx.col<DocUtilisateur>('utilisateurs');
        const avant = await utilisateurs.verrouiller({ _id: id });
        if (!avant) return null;
        // Un compte Google reste lié à l'adresse qu'il a prouvée : changer d'e-mail le détache.
        const detacher = c.email !== undefined && c.email !== avant.email;
        return utilisateurs.modifierEtLire(
          { _id: id },
          {
            $set: {
              ...renseignes({
                nom: c.nom,
                langue: c.langue,
                telephone: c.telephone,
                email: c.email,
              }),
              ...(detacher ? { google_sub: null } : {}),
              modifie_le: new Date(),
            },
          },
        );
      });
      return u && versAdmin(u);
    } catch (e) {
      throw erreurContact(e);
    }
  }

  async statut(id: string) {
    const u = await this.utilisateurs.un({ _id: id }, { projection: { statut: 1 } });
    return u?.statut ?? null;
  }

  async lister(filtres: FiltresComptes, page: number, taillePage: number) {
    const filtre: Filter<DocUtilisateur> = {
      ...(filtres.role ? { roles: filtres.role } : {}),
      ...(filtres.statut ? { statut: filtres.statut } : {}),
    };
    if (filtres.q) {
      // Les caractères spéciaux saisis sont neutralisés : la recherche est littérale.
      const contient = { $regex: echapperRegex(filtres.q), $options: 'i' };
      filtre.$or = [{ nom: contient }, { email: contient }, { telephone: contient }];
    }
    const [elements, total] = await Promise.all([
      this.utilisateurs.trouver(filtre, {
        sort: { cree_le: -1, _id: 1 },
        skip: (page - 1) * taillePage,
        limit: taillePage,
      }),
      this.utilisateurs.compter(filtre),
    ]);
    return { elements: elements.map(versAdmin), total };
  }

  async changerStatut(id: string, statut: StatutCompte, motif?: string) {
    const maintenant = new Date();
    const u = await this.utilisateurs.modifierEtLire(
      { _id: id },
      {
        $set: {
          statut,
          motif_suspension: statut === 'suspendu' ? (motif ?? null) : null,
          statut_modifie_le: maintenant,
          modifie_le: maintenant,
        },
      },
    );
    return u && versAdmin(u);
  }

  ajouterRole(
    id: string,
    role: Role,
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    return this.base.transaction(async (tx) => {
      const u = await tx
        .col<DocUtilisateur>('utilisateurs')
        .modifierEtLire(
          { _id: id, roles: { $ne: role } },
          { $push: { roles: role }, $set: { modifie_le: new Date() } },
        );
      if (!u) return null;
      await ajouterEnveloppe(tx, evenement(u.roles));
      return u.roles;
    });
  }

  definirMotDePasse(id: string, hash: string) {
    const maintenant = new Date();
    return this.base.transaction(async (tx) => {
      await tx
        .col<DocUtilisateur>('utilisateurs')
        .modifier({ _id: id }, { $set: { hash_mot_de_passe: hash, modifie_le: maintenant } });
      await tx
        .col<DocJeton>('jetons_rafraichissement')
        .modifierTous(
          { utilisateur_id: id, revoque_le: null },
          { $set: { revoque_le: maintenant } },
        );
    });
  }

  async motDePasseConfigure(id: string) {
    const l = await this.base.acces.col<DocMotDePasseConfigure>('mots_de_passe_configures').un({
      _id: id,
    });
    return l?.hash ?? null;
  }

  async retenirMotDePasseConfigure(id: string, hash: string) {
    await this.base.acces
      .col<DocMotDePasseConfigure>('mots_de_passe_configures')
      .modifier({ _id: id }, { $set: { hash, applique_le: new Date() } }, { upsert: true });
  }

  definirRoles(
    id: string,
    roles: Role[],
    evenement: (roles: Role[]) => Evenement<'comptes.utilisateur.roles_modifies'>,
  ) {
    return this.base.transaction(async (tx) => {
      const utilisateurs = tx.col<DocUtilisateur>('utilisateurs');
      const avant = await utilisateurs.verrouiller({ _id: id });
      if (!avant) return null;
      const memes =
        avant.roles.length === roles.length && roles.every((r) => avant.roles.includes(r));
      const u = await utilisateurs.modifierEtLire(
        { _id: id },
        { $set: { roles, modifie_le: new Date() } },
      );
      if (!memes) await ajouterEnveloppe(tx, evenement(roles));
      return versAdmin(u!);
    });
  }
}
