-- Fiche enrichie par le restaurateur : types de cuisine ajoutés par lui et vidéo de présentation.

-- NULL : type fourni par la plateforme ; sinon le restaurateur (ou l'admin) qui l'a ajouté.
ALTER TABLE cuisines ADD COLUMN cree_par uuid;
CREATE INDEX cuisines_cree_par_idx ON cuisines (cree_par) WHERE cree_par IS NOT NULL;
-- « Sénégalaise » et « senegalaise » sont le même type.
CREATE UNIQUE INDEX cuisines_libelle_idx ON cuisines (texte_normalise(libelle_fr));

-- Vidéos stockées dans PostgreSQL comme les images : 20 Mo max, une seule par restaurant.
CREATE TABLE videos (
  id               uuid PRIMARY KEY,
  proprietaire_id  uuid NOT NULL,
  type_mime        text NOT NULL CHECK (type_mime IN ('video/mp4', 'video/webm')),
  octets           bytea NOT NULL,
  taille           integer NOT NULL CHECK (taille > 0 AND taille <= 20971520),
  cree_le          timestamptz NOT NULL DEFAULT now()
);
-- Sans compression, substring() lit seulement le morceau demandé (lecture par plages d'octets).
ALTER TABLE videos ALTER COLUMN octets SET STORAGE EXTERNAL;
CREATE INDEX videos_proprietaire_idx ON videos (proprietaire_id);

ALTER TABLE restaurants ADD COLUMN video_id uuid REFERENCES videos(id) ON DELETE SET NULL;
CREATE INDEX restaurants_video_idx ON restaurants (video_id) WHERE video_id IS NOT NULL;

-- L'app propose la catégorie « Grillades », que la carte refusait jusqu'ici.
ALTER TABLE plats DROP CONSTRAINT plats_categorie_check;
ALTER TABLE plats ADD CONSTRAINT plats_categorie_check
  CHECK (categorie IN ('entree', 'plat', 'grillades', 'boisson', 'dessert'));
