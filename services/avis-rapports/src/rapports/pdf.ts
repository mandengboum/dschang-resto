import PDFDocument from 'pdfkit';
import type { Langue } from '../http/erreurs.js';
import type { Statistiques } from './statistiques.js';

export interface EnTeteRapport {
  /** Absent pour le rapport global de l'admin. */
  restaurant?: IdentiteRestaurant;
  genereLe: Date;
}

/** Ce qui personnalise le rapport : le restaurant tel qu'il se présente sur la plateforme. */
export interface IdentiteRestaurant {
  nom: string;
  quartier: string;
  quartierLibelle?: { fr: string; en: string };
  adresse?: string;
  telephone?: string;
  email?: string;
  cuisines?: { fr: string; en: string }[];
  /** Images déjà vérifiées par `imageUtilisable` : logo entier, ou photo recadrée au carré. */
  logo?: Buffer;
  photo?: Buffer;
}

export const PLATEFORME = 'Dschang Saveurs';

const TEXTES = {
  fr: {
    titre: "Rapport d'activité",
    global: 'Toute la plateforme',
    periode: 'Période',
    au: 'au',
    genere: 'Généré le',
    source: `Rapport tiré de la plateforme ${PLATEFORME}`,
    provenance: 'Chiffres calculés à partir des commandes, réservations et avis enregistrés.',
    totaux: 'Totaux',
    commandes: 'Commandes reçues',
    terminees: 'Commandes terminées (livrées ou servies)',
    ca: "Chiffre d'affaires (commandes terminées, hors livraison)",
    panier: 'Panier moyen',
    reservations: 'Réservations',
    reservationsMontant: 'Réservations payées',
    reservationsCommissions: '  dont part de la plateforme',
    reservationsRemboursements: '  remboursées aux clients',
    reservationsNet: '  net du restaurant',
    note: 'Note moyenne des avis',
    actifs: 'Restaurants actifs',
    commissions: 'Commissions de la plateforme',
    commissionsRemboursements: '  dont commandes remboursées',
    bonsRestaurants: 'Bons de retard à la charge du restaurant',
    bonsPlateforme: 'Bons de retard payés par la plateforme',
    remboursements: 'Remboursé aux clients',
    net: 'Net du restaurant (hors livraison)',
    parMode: 'Par mode',
    mode: 'Mode',
    nombre: 'Commandes',
    montant: "Chiffre d'affaires",
    modes: { sur_place: 'Sur place', emporter: 'À emporter', livraison: 'Livraison' },
    parJour: 'Par jour',
    date: 'Date',
    plats: 'Plats les plus vendus',
    plat: 'Plat',
    quantite: 'Quantité',
    aucun: 'Aucune vente sur la période.',
    page: 'Page',
  },
  en: {
    titre: 'Activity report',
    global: 'Whole platform',
    periode: 'Period',
    au: 'to',
    genere: 'Generated on',
    source: `Report generated from the ${PLATEFORME} platform`,
    provenance: 'Figures computed from the orders, reservations and reviews recorded there.',
    totaux: 'Totals',
    commandes: 'Orders received',
    terminees: 'Completed orders (delivered or served)',
    ca: 'Revenue (completed orders, excluding delivery)',
    panier: 'Average basket',
    reservations: 'Reservations',
    reservationsMontant: 'Paid reservations',
    reservationsCommissions: '  platform share',
    reservationsRemboursements: '  refunded to customers',
    reservationsNet: '  restaurant net',
    note: 'Average review rating',
    actifs: 'Active restaurants',
    commissions: 'Platform commissions',
    commissionsRemboursements: '  of which refunded orders',
    bonsRestaurants: 'Late-delivery vouchers paid by the restaurant',
    bonsPlateforme: 'Late-delivery vouchers paid by the platform',
    remboursements: 'Refunded to customers',
    net: 'Restaurant net (excluding delivery)',
    parMode: 'By order type',
    mode: 'Type',
    nombre: 'Orders',
    montant: 'Revenue',
    modes: { sur_place: 'Dine-in', emporter: 'Takeaway', livraison: 'Delivery' },
    parJour: 'By day',
    date: 'Date',
    plats: 'Best-selling dishes',
    plat: 'Dish',
    quantite: 'Quantity',
    aucun: 'No sales in this period.',
    page: 'Page',
  },
} as const;

/** Montant entier en francs CFA, séparateur de milliers selon la langue (espace simple, police standard). */
export function formaterMontant(montant: number, langue: Langue): string {
  const sep = langue === 'fr' ? ' ' : ',';
  return `${String(Math.trunc(montant)).replace(/\B(?=(\d{3})+(?!\d))/g, sep)} FCFA`;
}

export function formaterDate(date: string, langue: Langue): string {
  const [a, m, j] = date.split('-');
  return langue === 'fr' ? `${j}/${m}/${a}` : `${a}-${m}-${j}`;
}

/** Date et heure de Dschang (UTC+1), `JJ/MM/AAAA HH:MM`. */
function formaterInstant(instant: Date, langue: Langue): string {
  const local = new Date(instant.getTime() + 60 * 60 * 1000).toISOString();
  return `${formaterDate(local.slice(0, 10), langue)} ${local.slice(11, 16)}`;
}

const MARGE = 50;
const LARGEUR = 595.28 - 2 * MARGE; // A4
const HAUTEUR = 841.89;
/** Charte Dschang Saveurs (apps/mobile/lib/theme). */
const INDIGO = '#22307A';
const SAFRAN = '#FFB627';
const SAFRAN_CLAIR = '#FFF4DC';
const ENCRE = '#14162B';
const GRIS = '#5B5F77';
const LIGNE = '#E6E8F0';

type Doc = InstanceType<typeof PDFDocument>;

/** Icône de la plateforme (160 × 160, comme apps/mobile/lib/ui/logo.dart), dessinée en vectoriel. */
function dessinerIcone(doc: Doc, x: number, y: number, cote: number) {
  doc.save();
  doc.translate(x, y).scale(cote / 160);
  doc.roundedRect(0, 0, 160, 160, 44).fill(SAFRAN);
  doc.path('M40 34 h30 a46 46 0 0 1 0 92 h-30 z').fill(INDIGO);
  doc.path('M60 58 l12 22 l-12 22 l-12 -22 z').fill(SAFRAN);
  doc
    .path('M122 44 v72 M131 44 v22 a9 9 0 0 1 -18 0 v-22')
    .lineWidth(7)
    .lineCap('round')
    .stroke(INDIGO);
  doc.restore();
}

/** `+237677000001` → `+237 677 00 00 01`. */
const formaterTelephone = (t: string) =>
  t.replace(/^\+237(\d{3})(\d{2})(\d{2})(\d{2})$/, '+237 $1 $2 $3 $4');

/** `Chez Mama Ndolé` → `CM`, quand le restaurant n'a ni logo ni photo. */
const initiales = (nom: string) =>
  nom
    .split(/[^\p{L}\p{N}]+/u)
    .filter(Boolean)
    .slice(0, 2)
    .map((m) => m[0]!.toLocaleUpperCase('fr'))
    .join('');

const COTE_VISUEL = 84;

/** Bandeau du restaurant : logo (ou photo, ou initiales), nom, cuisines, adresse et contacts. */
function dessinerIdentite(doc: Doc, r: IdentiteRestaurant, langue: Langue): number {
  const x = MARGE + COTE_VISUEL + 18;
  const largeur = MARGE + LARGEUR - x;
  const quartier = r.quartierLibelle?.[langue] ?? r.quartier;
  // L'adresse cite souvent déjà le quartier (« Carrefour Foto », quartier Foto).
  const adresse = r.adresse?.toLowerCase().includes(quartier.toLowerCase())
    ? r.adresse
    : [r.adresse, quartier].filter(Boolean).join(', ');
  const lignes = [
    (r.cuisines ?? []).map((c) => c[langue]).join(', '),
    adresse,
    [r.telephone && formaterTelephone(r.telephone), r.email].filter(Boolean).join('  |  '),
  ].filter(Boolean);

  doc.font('Helvetica-Bold').fontSize(20);
  const hauteurNom = Math.min(doc.heightOfString(r.nom, { width: largeur }), 48);
  const hauteurTexte = hauteurNom + 4 + lignes.length * 15;
  const hauteur = Math.max(COTE_VISUEL, hauteurTexte) + 44;
  doc.rect(0, 0, doc.page.width, hauteur).fill(INDIGO);

  const y = (hauteur - COTE_VISUEL) / 2;
  doc.roundedRect(MARGE, y, COTE_VISUEL, COTE_VISUEL, 14).fill('white');
  doc.save();
  doc.roundedRect(MARGE, y, COTE_VISUEL, COTE_VISUEL, 14).clip();
  const cadre: [number, number] = [COTE_VISUEL, COTE_VISUEL];
  if (r.logo) {
    const dans: [number, number] = [COTE_VISUEL - 12, COTE_VISUEL - 12];
    doc.image(r.logo, MARGE + 6, y + 6, { fit: dans, align: 'center', valign: 'center' });
  } else if (r.photo) {
    doc.image(r.photo, MARGE, y, { cover: cadre, align: 'center', valign: 'center' });
  } else {
    doc
      .font('Helvetica-Bold')
      .fontSize(34)
      .fillColor(INDIGO)
      .text(initiales(r.nom), MARGE, y + COTE_VISUEL / 2 - 12, {
        width: COTE_VISUEL,
        align: 'center',
        lineBreak: false,
      });
  }
  doc.restore();

  let yTexte = (hauteur - hauteurTexte) / 2;
  doc.font('Helvetica-Bold').fontSize(20).fillColor('white');
  doc.text(r.nom, x, yTexte, { width: largeur, height: 48, ellipsis: true });
  yTexte += hauteurNom + 4;
  doc.font('Helvetica').fontSize(10);
  for (const ligne of lignes) {
    doc.text(ligne, x, yTexte, { width: largeur, height: 12, ellipsis: true });
    yTexte += 15;
  }
  return hauteur;
}

/**
 * Rapport PDF, généré côté serveur avec pdfkit (bibliothèque libre, polices standard intégrées).
 * `compresser: false` sert aux tests, pour lire le texte du document.
 */
export function genererRapportPdf(
  stats: Statistiques,
  enTete: EnTeteRapport,
  langue: Langue,
  options: { compresser?: boolean } = {},
): Promise<Buffer> {
  const t = TEXTES[langue];
  const doc = new PDFDocument({
    size: 'A4',
    margin: MARGE,
    compress: options.compresser ?? true,
    bufferPages: true,
    info: {
      Title: `${t.titre} ${enTete.restaurant?.nom ?? t.global} ${stats.du} - ${stats.au}`,
      Author: PLATEFORME,
      Subject: t.source,
    },
  });
  const morceaux: Buffer[] = [];
  doc.on('data', (b: Buffer) => morceaux.push(b));
  const fini = new Promise<Buffer>((ok, ko) => {
    doc.on('end', () => ok(Buffer.concat(morceaux)));
    doc.on('error', ko);
  });

  const m = (v: number) => formaterMontant(v, langue);
  const titreSection = (texte: string) => {
    if (doc.y > 700) doc.addPage();
    doc.moveDown(1).font('Helvetica-Bold').fontSize(13).fillColor(INDIGO).text(texte, MARGE);
    doc.moveDown(0.3).fillColor(ENCRE).font('Helvetica').fontSize(10);
  };

  /** Tableau simple ; colonnes : largeur relative et alignement. */
  const tableau = (
    entetes: string[],
    lignes: string[][],
    colonnes: { part: number; align: 'left' | 'right' }[],
  ) => {
    const largeurs = colonnes.map((c) => c.part * LARGEUR);
    const ligne = (cellules: string[], gras: boolean) => {
      if (doc.y > 770) doc.addPage();
      const y = doc.y;
      let x = MARGE;
      doc.font(gras ? 'Helvetica-Bold' : 'Helvetica').fontSize(10);
      cellules.forEach((cellule, i) => {
        doc.text(cellule, x, y, {
          width: largeurs[i]! - 6,
          align: colonnes[i]!.align,
          lineBreak: false,
        });
        x += largeurs[i]!;
      });
      doc.y = y + 16;
      doc
        .moveTo(MARGE, doc.y - 3)
        .lineTo(MARGE + LARGEUR, doc.y - 3)
        .strokeColor(LIGNE)
        .stroke();
    };
    if (entetes.some(Boolean)) ligne(entetes, true);
    lignes.forEach((l) => ligne(l, false));
    doc.x = MARGE;
  };

  // En-tête : le restaurant d'abord, puis la provenance du document
  let y = 0;
  if (enTete.restaurant) y = dessinerIdentite(doc, enTete.restaurant, langue);
  const HAUTEUR_SOURCE = 46;
  doc.rect(0, y, doc.page.width, HAUTEUR_SOURCE).fill(SAFRAN_CLAIR);
  dessinerIcone(doc, MARGE, y + 9, 28);
  doc.font('Helvetica-Bold').fontSize(11).fillColor(INDIGO);
  doc.text(t.source, MARGE + 38, y + 11, { lineBreak: false });
  doc.font('Helvetica').fontSize(8.5).fillColor(GRIS);
  doc.text(t.provenance, MARGE + 38, y + 26, { lineBreak: false });
  y += HAUTEUR_SOURCE + 22;

  doc.font('Helvetica-Bold').fontSize(18).fillColor(INDIGO).text(t.titre, MARGE, y);
  if (!enTete.restaurant) doc.moveDown(0.2).fontSize(13).fillColor(ENCRE).text(t.global);
  doc.moveDown(0.3).font('Helvetica').fontSize(10).fillColor(ENCRE);
  doc.text(
    `${t.periode} : ${formaterDate(stats.du, langue)} ${t.au} ${formaterDate(stats.au, langue)}`,
  );
  doc.fillColor(GRIS).text(`${t.genere} ${formaterInstant(enTete.genereLe, langue)}`);
  doc.fillColor(ENCRE);

  // Totaux
  const terminees = Object.entries(stats.commandesParStatut)
    .filter(([s]) => s === 'livree' || s === 'servie')
    .reduce((n, [, v]) => n + v, 0);
  const totaux: [string, string][] = [
    [t.commandes, String(stats.commandes)],
    [t.terminees, String(terminees)],
    [t.ca, m(stats.chiffreAffaires)],
    [t.panier, m(stats.panierMoyen)],
    [t.reservations, String(stats.reservations)],
  ];
  if (stats.reservationsCommissions > 0) {
    totaux.push(
      [t.reservationsMontant, m(stats.reservationsMontant)],
      [t.reservationsCommissions, m(stats.reservationsCommissions)],
    );
    if (stats.reservationsRemboursements > 0)
      totaux.push([t.reservationsRemboursements, m(stats.reservationsRemboursements)]);
    if (enTete.restaurant) totaux.push([t.reservationsNet, m(stats.reservationsNet)]);
  }
  if (stats.noteMoyenne !== undefined) totaux.push([t.note, `${stats.noteMoyenne} / 5`]);
  if (stats.restaurantsActifs !== undefined)
    totaux.push([t.actifs, String(stats.restaurantsActifs)]);
  totaux.push([t.commissions, m(stats.commissions)]);
  if (stats.remboursements > 0)
    totaux.push(
      [t.commissionsRemboursements, m(stats.commissionsRemboursements)],
      [t.remboursements, m(stats.remboursements)],
    );
  if (stats.bonsRestaurants > 0) totaux.push([t.bonsRestaurants, m(stats.bonsRestaurants)]);
  if (stats.bonsPlateforme) totaux.push([t.bonsPlateforme, m(stats.bonsPlateforme)]);
  if (enTete.restaurant) totaux.push([t.net, m(stats.net)]);
  titreSection(t.totaux);
  tableau(['', ''], totaux, [
    { part: 0.7, align: 'left' },
    { part: 0.3, align: 'right' },
  ]);

  titreSection(t.parMode);
  tableau(
    [t.mode, t.nombre, t.montant],
    (['sur_place', 'emporter', 'livraison'] as const).map((mode) => [
      t.modes[mode],
      String(stats.parMode[mode].nombre),
      m(stats.parMode[mode].montant),
    ]),
    [
      { part: 0.4, align: 'left' },
      { part: 0.25, align: 'right' },
      { part: 0.35, align: 'right' },
    ],
  );

  titreSection(t.plats);
  if (stats.platsLesPlusVendus.length === 0) {
    doc.text(t.aucun);
  } else {
    tableau(
      [t.plat, t.quantite, t.montant],
      stats.platsLesPlusVendus.map((p) => [p.nom, String(p.quantite), m(p.chiffreAffaires)]),
      [
        { part: 0.5, align: 'left' },
        { part: 0.2, align: 'right' },
        { part: 0.3, align: 'right' },
      ],
    );
  }

  titreSection(t.parJour);
  tableau(
    [t.date, t.nombre, t.montant],
    stats.parJour.map((j) => [
      formaterDate(j.date, langue),
      String(j.commandes),
      m(j.chiffreAffaires),
    ]),
    [
      { part: 0.4, align: 'left' },
      { part: 0.25, align: 'right' },
      { part: 0.35, align: 'right' },
    ],
  );

  // Pied de chaque page : la provenance reste visible même si une page circule seule
  const pages = doc.bufferedPageRange();
  for (let i = 0; i < pages.count; i++) {
    doc.switchToPage(pages.start + i);
    // Sans marge basse, écrire dans le pied n'ajoute pas de page.
    doc.page.margins.bottom = 0;
    const yPied = HAUTEUR - 35;
    dessinerIcone(doc, MARGE, yPied - 4, 14);
    doc.font('Helvetica').fontSize(8).fillColor(GRIS);
    const pied = [t.source, enTete.restaurant?.nom].filter(Boolean).join(' - ');
    doc.text(pied, MARGE + 20, yPied, { width: LARGEUR - 90, height: 9, ellipsis: true });
    doc.text(`${t.page} ${i + 1} / ${pages.count}`, MARGE, yPied, {
      width: LARGEUR,
      align: 'right',
      lineBreak: false,
    });
  }
  doc.end();
  return fini;
}
