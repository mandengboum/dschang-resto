import { inflateSync } from 'node:zlib';
import PDFDocument from 'pdfkit';

/** Côté maximal d'une image dessinée dans le PDF (l'app réduit les photos à 1600 px). */
const COTE_MAX = 4096;

/**
 * Un PNG dont les pixels décompressés dépassent ce qu'annoncent ses dimensions est refusé avant
 * d'être confié à pdfkit, qui décompresse sans limite.
 */
function pngSain(png: Buffer): boolean {
  const largeur = png.readUInt32BE(16);
  const hauteur = png.readUInt32BE(20);
  if (!largeur || !hauteur || largeur > COTE_MAX || hauteur > COTE_MAX) return false;
  const donnees: Buffer[] = [];
  for (let p = 8; p + 8 <= png.length;) {
    const taille = png.readUInt32BE(p);
    const type = png.toString('latin1', p + 4, p + 8);
    if (type === 'IDAT') donnees.push(png.subarray(p + 8, p + 8 + taille));
    if (type === 'IEND') break;
    p += taille + 12;
  }
  // Au plus 8 octets par pixel (RVBA 16 bits), plus les octets de filtre (images entrelacées comprises).
  inflateSync(Buffer.concat(donnees), {
    maxOutputLength: largeur * hauteur * 8 + (largeur + hauteur) * 16,
  });
  return true;
}

/**
 * L'image peut-elle être dessinée par pdfkit ? (JPEG et PNG ; WebP non pris en charge.)
 * Essai dans un document jetable : une image abîmée ne doit ni bloquer ni abîmer le vrai rapport.
 */
export function imageUtilisable(image: Buffer): boolean {
  try {
    const png = image.length > 24 && image.readUInt32BE(0) === 0x89504e47;
    if (png && !pngSain(image)) return false;
    const essai = new PDFDocument({ size: [100, 100] });
    essai.on('error', () => undefined);
    // `openImage` manque dans les types de pdfkit.
    const { width, height } = (
      essai as unknown as { openImage(i: Buffer): { width: number; height: number } }
    ).openImage(image);
    if (!(width > 0 && height > 0 && width <= COTE_MAX && height <= COTE_MAX)) return false;
    essai.image(image, 0, 0, { width: 10 });
    essai.end();
    essai.resume();
    return true;
  } catch {
    return false;
  }
}
