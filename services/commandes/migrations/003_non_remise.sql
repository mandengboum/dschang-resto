-- Livraison close sans code de remise (client absent, code refusé, repas gardé).
ALTER TABLE commandes DROP CONSTRAINT commandes_statut_check;
ALTER TABLE commandes ADD CONSTRAINT commandes_statut_check
  CHECK (statut IN ('recue', 'acceptee', 'refusee', 'en_preparation', 'prete', 'en_route', 'livree',
                    'servie', 'annulee', 'non_remise'));
ALTER TABLE commandes DROP CONSTRAINT commandes_statut_course_check;
ALTER TABLE commandes ADD CONSTRAINT commandes_statut_course_check
  CHECK (statut_course IN ('a_attribuer', 'proposee', 'acceptee', 'recuperee', 'livree', 'annulee',
                           'non_remise'));

-- L'admin a donné raison au client : la commande ne compte plus dans ses signalements.
ALTER TABLE commandes ADD COLUMN signalement_annule boolean NOT NULL DEFAULT false;
CREATE INDEX commandes_signalements ON commandes (client_id)
  WHERE statut = 'non_remise' AND NOT signalement_annule;
