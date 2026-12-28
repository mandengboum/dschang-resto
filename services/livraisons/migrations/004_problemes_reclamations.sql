-- Livraison close sans code de remise : le livreur est venu, son gain est compté.
ALTER TABLE courses DROP CONSTRAINT courses_statut_check;
ALTER TABLE courses ADD CONSTRAINT courses_statut_check
  CHECK (statut IN ('a_attribuer', 'proposee', 'acceptee', 'recuperee', 'livree', 'annulee',
                    'non_remise'));
ALTER TABLE courses
  ADD COLUMN non_remise_le timestamptz,
  -- L'admin a retiré le gain après une réclamation du client.
  ADD COLUMN gain_retire   boolean NOT NULL DEFAULT false;
DROP INDEX courses_gains;
CREATE INDEX courses_gains ON courses (livreur_id, COALESCE(livree_le, non_remise_le))
  WHERE statut IN ('livree', 'non_remise');

-- Problème signalé par le livreur chez le client, un par course.
CREATE TABLE problemes (
  course_id       uuid PRIMARY KEY REFERENCES courses (id),
  livreur_id      uuid             NOT NULL,
  client_id       uuid             NOT NULL,
  type            text             NOT NULL CHECK (type IN ('client_absent', 'code_refuse', 'repas_pris')),
  -- attente : le client peut encore donner son code ; resolu : il l'a donné ; clos : course non remise ;
  -- annule : l'admin a donné raison au client.
  statut          text             NOT NULL CHECK (statut IN ('attente', 'resolu', 'clos', 'annule')),
  photo_url       text             NOT NULL,
  lat             double precision,
  lng             double precision,
  -- NULL : le client n'a pas placé son adresse sur la carte, la distance n'a pas pu être vérifiée.
  distance_metres integer,
  signale_le      timestamptz      NOT NULL DEFAULT now(),
  echeance        timestamptz      NOT NULL
);
CREATE INDEX problemes_attente ON problemes (echeance) WHERE statut = 'attente';
CREATE INDEX problemes_livreur ON problemes (livreur_id, signale_le);
CREATE INDEX problemes_client ON problemes (client_id);

-- « Signaler un problème » côté client, une réclamation par course, tranchée par l'admin.
CREATE TABLE reclamations (
  id             uuid PRIMARY KEY,
  course_id      uuid        NOT NULL UNIQUE REFERENCES courses (id),
  client_id      uuid        NOT NULL,
  motif          text        NOT NULL
                 CHECK (motif IN ('non_recue', 'incomplete', 'mauvais_etat', 'signalement_injuste', 'autre')),
  description    text,
  photo_url      text,
  statut         text        NOT NULL DEFAULT 'ouverte' CHECK (statut IN ('ouverte', 'acceptee', 'refusee')),
  reponse        text,
  remboursee     boolean     NOT NULL DEFAULT false,
  gain_retire    boolean     NOT NULL DEFAULT false,
  cree_le        timestamptz NOT NULL DEFAULT now(),
  tranchee_le    timestamptz,
  tranchee_par   uuid
);
CREATE INDEX reclamations_statut ON reclamations (statut, cree_le);
