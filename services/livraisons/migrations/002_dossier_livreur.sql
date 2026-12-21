-- Dossier du livreur demandé à l'inscription (usages des plateformes de livraison au Cameroun) :
-- photo, quartiers desservis, et un dossier réservé au livreur lui-même et aux admins
-- (CNI, permis, immatriculation, compte Mobile Money, contact d'urgence).
ALTER TABLE livreurs
  ADD COLUMN photo_url text,
  ADD COLUMN zones     text[] NOT NULL DEFAULT '{}',
  ADD COLUMN dossier   jsonb  NOT NULL DEFAULT '{}';
