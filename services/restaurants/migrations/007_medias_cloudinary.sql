-- Photos et vidéos stockées sur Cloudinary quand il est configuré (CLOUDINARY_URL).
-- La ligne reste ici (propriétaire, type, taille, privée ou non) ; `octets` est alors vide et
-- `cloudinary_cloud` dit dans quel compte Cloudinary se trouve le fichier.

ALTER TABLE images
  ADD COLUMN cloudinary_cloud text,
  ALTER COLUMN octets DROP NOT NULL,
  ADD CONSTRAINT images_contenu_check CHECK ((octets IS NULL) <> (cloudinary_cloud IS NULL));
ALTER TABLE videos
  ADD COLUMN cloudinary_cloud text,
  ALTER COLUMN octets DROP NOT NULL,
  ADD CONSTRAINT videos_contenu_check CHECK ((octets IS NULL) <> (cloudinary_cloud IS NULL));

-- Fichiers à effacer de Cloudinary : ceux dont la ligne a été supprimée, et les envois en cours
-- (inscrits avant l'envoi, retirés avec l'enregistrement : un envoi interrompu est donc effacé).
CREATE TABLE cloudinary_a_effacer (
  id           uuid PRIMARY KEY,
  genre        text NOT NULL CHECK (genre IN ('image', 'video')),
  cloud        text NOT NULL,
  privee       boolean NOT NULL DEFAULT false,
  a_partir_de  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX cloudinary_a_effacer_idx ON cloudinary_a_effacer (cloud, a_partir_de);

-- Par déclencheur : aucune suppression (compte supprimé, vidéo remplacée…) ne peut l'oublier.
CREATE FUNCTION effacer_de_cloudinary() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO cloudinary_a_effacer (id, genre, cloud, privee)
  VALUES (OLD.id, TG_ARGV[0], OLD.cloudinary_cloud,
          COALESCE((to_jsonb(OLD) ->> 'privee')::boolean, false))
  ON CONFLICT (id) DO UPDATE SET a_partir_de = now();
  RETURN NULL;
END $$;
CREATE TRIGGER images_cloudinary AFTER DELETE ON images FOR EACH ROW
  WHEN (OLD.cloudinary_cloud IS NOT NULL) EXECUTE FUNCTION effacer_de_cloudinary('image');
CREATE TRIGGER videos_cloudinary AFTER DELETE ON videos FOR EACH ROW
  WHEN (OLD.cloudinary_cloud IS NOT NULL) EXECUTE FUNCTION effacer_de_cloudinary('video');
