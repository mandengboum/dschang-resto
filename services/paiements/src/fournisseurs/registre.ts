import type { Config } from '../config.js';
import { Campay } from './campay.js';
import type { FournisseurPaiement } from './fournisseur-paiement.js';
import type { AppelHttp } from './http.js';
import { NotchPay } from './notchpay.js';
import { Simulateur } from './simulateur.js';

/** Instancie les agrégateurs configurés, par nom. Le simulateur n'existe que si son secret est fourni. */
export function creerFournisseurs(config: Config, http?: AppelHttp) {
  const fournisseurs = new Map<string, FournisseurPaiement>();
  let simulateur: Simulateur | undefined;
  if (config.secretSimulateur) {
    simulateur = new Simulateur({
      secret: config.secretSimulateur,
      urlNotification: `${config.urlPublique}/paiements/notifications/simulateur`,
    });
    fournisseurs.set(simulateur.nom, simulateur);
  }
  if (config.campay) {
    const c = new Campay({ ...config.campay, ...(http ? { http } : {}) });
    fournisseurs.set(c.nom, c);
  }
  if (config.notchpay) {
    const n = new NotchPay({ ...config.notchpay, ...(http ? { http } : {}) });
    fournisseurs.set(n.nom, n);
  }
  return { fournisseurs, simulateur };
}
