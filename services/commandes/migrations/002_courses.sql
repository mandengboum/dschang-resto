-- Sprint 2 : course de livraison rattachée à la commande, d'après livraisons.course.statut_change.
-- `livreur_id` n'est renseigné que tant qu'un livreur tient la course (proposée, acceptée, récupérée, livrée).
ALTER TABLE commandes
  ADD COLUMN course_id     uuid,
  ADD COLUMN livreur_id    uuid,
  ADD COLUMN statut_course text
    CHECK (statut_course IN ('a_attribuer', 'proposee', 'acceptee', 'recuperee', 'livree', 'annulee'));

-- Avis : commande terminée d'un client dans un restaurant.
CREATE INDEX commandes_client_restaurant_terminees ON commandes (client_id, restaurant_id, cree_le DESC)
  WHERE statut IN ('livree', 'servie');
