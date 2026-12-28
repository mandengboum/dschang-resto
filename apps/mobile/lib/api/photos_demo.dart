/// Photo d'exemple du mode démo, prise sur Wikimedia Commons et servie depuis `assets/demo/`.
///
/// Elle montre un plat ressemblant : ce n'est pas une photo du restaurant. Seules des licences qui
/// se contentent d'un lien vers la page d'origine sont acceptées (CC0, domaine public, CC BY 4.0, CC BY-SA 4.0).
class PhotoDemo {
  const PhotoDemo(this.nom, this.source, this.licence);

  /// Nom du fichier dans `assets/demo/`, sans extension.
  final String nom;

  /// Nom du fichier d'origine sur Wikimedia Commons ; sa page donne l'auteur.
  final String source;
  final LicencePhoto licence;

  String get chemin => 'assets/demo/$nom.jpg';
  String get titre => source.substring(0, source.lastIndexOf('.')).replaceAll('_', ' ');
  Uri get page => Uri.https('commons.wikimedia.org', '/wiki/File:$source');
}

enum LicencePhoto {
  cc0('CC0 1.0', 'https://creativecommons.org/publicdomain/zero/1.0/'),
  domainePublic('Public domain', 'https://creativecommons.org/publicdomain/mark/1.0/'),
  ccBy4('CC BY 4.0', 'https://creativecommons.org/licenses/by/4.0/'),
  ccBySa4('CC BY-SA 4.0', 'https://creativecommons.org/licenses/by-sa/4.0/');

  const LicencePhoto(this.libelle, this.adresse);
  final String libelle;
  final String adresse;
}

/// Photos du mode démo. Une photo ajoutée ici apparaît aussi dans les crédits.
abstract final class PhotosDemo {
  static const ndoleCrevettes = PhotoDemo(
    'ndole-crevettes',
    'Ndolè_à_la_viande,_morue_et_crevettes.jpg',
    LicencePhoto.ccBySa4,
  );
  static const ndole = PhotoDemo('ndole', 'Ndolè_à_la_morue.jpg', LicencePhoto.ccBySa4);
  static const achu = PhotoDemo('achu', 'Achu_meal.jpg', LicencePhoto.cc0);
  static const eru = PhotoDemo('eru', 'Water_fufu_and_Eru.jpg', LicencePhoto.ccBySa4);
  static const koki = PhotoDemo('koki', 'Moin-Moin-good.jpg', LicencePhoto.cc0);
  static const poissonBraise = PhotoDemo('poisson-braise', 'Tilapia_Escabeche_(Philippines).jpg', LicencePhoto.ccBySa4);
  static const soya = PhotoDemo('soya', 'SuyavarietiesTX.JPG', LicencePhoto.cc0);
  static const pouletDg = PhotoDemo(
    'poulet-dg',
    'Jollof_rice_with_boiled_egg_and_fried_chicken.jpg',
    LicencePhoto.ccBySa4,
  );
  static const pouletPane = PhotoDemo(
    'poulet-pane',
    'Shige_Sushi_and_Izakaya_-_Nov_2019_-_Stierch_02.jpg',
    LicencePhoto.ccBy4,
  );
  static const omelette = PhotoDemo('omelette', 'Onion_omlette.jpg', LicencePhoto.cc0);
  static const pouletBraise = PhotoDemo('poulet-braise', 'Pollo_a_la_brasa_con_arroz.jpg', LicencePhoto.ccBySa4);

  static const mamaNgo = PhotoDemo('mama-ngo', 'Eru_traditionnel.jpg', LicencePhoto.ccBySa4);
  static const menouaGrill = PhotoDemo('menoua-grill', 'Suyawithriceplaintains.JPG', LicencePhoto.cc0);
  static const saveursMenoua = PhotoDemo(
    'saveurs-menoua',
    'Jollof_rice_with_fried_fish_and_plantains_garnished_with_cucumber_and_tomatoes.jpg',
    LicencePhoto.ccBySa4,
  );
  static const tsinkopBraise = PhotoDemo('tsinkop-braise', 'Chicken_dinner.jpg', LicencePhoto.ccBySa4);
  static const bonCoinNgui = PhotoDemo('bon-coin-ngui', "Un_plat_d'alloco_Fried_Plantains.JPG", LicencePhoto.ccBySa4);
  static const snackPaidGround = PhotoDemo(
    'snack-paid-ground',
    'Pollo_a_la_brasa_pierna_con_papas.JPG',
    LicencePhoto.domainePublic,
  );

  static const toutes = [
    ndoleCrevettes,
    ndole,
    achu,
    eru,
    koki,
    poissonBraise,
    soya,
    pouletDg,
    pouletPane,
    omelette,
    pouletBraise,
    mamaNgo,
    menouaGrill,
    saveursMenoua,
    tsinkopBraise,
    bonCoinNgui,
    snackPaidGround,
  ];
}
