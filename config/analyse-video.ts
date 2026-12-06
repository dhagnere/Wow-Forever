/**
 * Analyse des vidéos (demandée par Jobwow le 19/11/2026) : où lire, à l'image, ce qui se passe dans la partie, quand
 * la sonde n'a rien noté. Zones relevées sur l'interface de Jobwow, enregistrée en 2560 × 1080 par Warcraft Recorder ;
 * pour une autre taille d'image, les positions sont mises à l'échelle (même disposition de l'interface).
 *
 * Interface recalée le 04/12/2026 sur une capture de Jobwow (2553 × 1069, ramenée à 2560 × 1080) ; les
 * enregistrements d'avant gardent l'interface relevée le 19/11 (`ANCIENNE_INTERFACE`, choisie d'après la date du
 * fichier par `zonesPour`).
 *
 * - lieu : le nom du lieu, dans le bandeau tout en haut à droite, au-dessus de la minicarte (texte doré ; l'heure, en
 *   blanc, est écartée par la couleur) ;
 * - niveau : le chiffre du médaillon de niveau, en bas à gauche du portrait du personnage ;
 * - nom : le nom du personnage, sur son cadre (« Jobwow Asham ») ;
 * - cible : la barre de vie de la cible (verte quand une cible est prise : combat ou PNJ) ; pas visible sur la capture
 *   du 04/12 (aucune cible) : position du 19/11 gardée, à recaler sur une capture avec une cible ;
 * - etape et guide : la fenêtre du guide suivi, en bas à droite de l'écran depuis le 06/12/2026 (demandé par Jobwow :
 *   à gauche, elle gênait la lecture des quêtes classiques) : en haut les cadres des étapes en cours (« Étape n »),
 *   dessous la fenêtre du guide (nom du tronçon, étapes suivantes). Relevé sur sa capture du 06/12/2026 (2537 × 1066,
 *   ramenée ici à 2560 × 1080) : cadres d'étape de x 1980 à 2456, y 624 à 757 ; fenêtre du guide de x 1980 à 2456,
 *   y 758 à 916. Lieu, niveau et nom remesurés sur la même capture : inchangés. Les enregistrements faits entre le
 *   04/12 et le 06/12 à midi gardent la fenêtre à gauche (`INTERFACE_DU_04_12`).
 */
export interface Zone { x: number; y: number; w: number; h: number }

export const ANALYSE_VIDEO = {
  largeur: 2560,
  hauteur: 1080,
  zones: {
    lieu: { x: 2362, y: 2, w: 146, h: 18 },
    niveau: { x: 760, y: 790, w: 36, h: 36 },
    nom: { x: 828, y: 762, w: 130, h: 20 },
    cible: { x: 1425, y: 840, w: 115, h: 14 },
    etape: { x: 1998, y: 632, w: 480, h: 134 },
    guide: { x: 1998, y: 768, w: 480, h: 160 },
  } satisfies Record<string, Zone>,
  /**
   * Centre de l'image (sans l'interface, dont les icônes restent en couleur), réduit, pour la couleur : en esprit,
   * le monde passe au gris. Mesuré le 19/11 : une scène de nuit violette reste au-dessus de 0,17, un fantôme est
   * presque à 0 (SEUIL_GRIS).
   */
  vue: { x: 640, y: 162, w: 1280, h: 594, sortieW: 128, sortieH: 54 },
  seuilGris: 0.08,
} as const;

/**
 * Dispositions de l'interface à essayer (28/11/2026, gnomette des Carnets) : celle de Jobwow, puis celle de chaque
 * personnage qui a la sienne (`interfaceJeu` de content/personnages.ts), zones manquantes reprises de celle de Jobwow.
 * `base` : zones de Jobwow à la date de l'enregistrement (`zonesPour`), celles d'aujourd'hui par défaut.
 */
export function dispositions(propres: { id: string; zones?: Partial<Record<NomZone, Zone>> }[], base: Record<NomZone, Zone> = ANALYSE_VIDEO.zones): { id: string; zones: Record<NomZone, Zone> }[] {
  return [{ id: "jobwow", zones: { ...base } },
    ...propres.filter((p) => p.zones && Object.keys(p.zones).length).map((p) => ({ id: p.id, zones: { ...base, ...p.zones } }))];
}

/** Une zone à la taille réelle de la vidéo (nombres pairs, comme le veut ffmpeg). */
export function zoneALEchelle(z: Zone, largeur: number, hauteur: number): Zone {
  const sx = largeur / ANALYSE_VIDEO.largeur, sy = hauteur / ANALYSE_VIDEO.hauteur;
  const pair = (v: number) => Math.max(2, Math.round(v / 2) * 2);
  return { x: pair(z.x * sx), y: pair(z.y * sy), w: pair(z.w * sx), h: pair(z.h * sy) };
}

/** Interface relevée le 19/11/2026, valable pour les enregistrements faits avant le 04/12/2026. */
export const ANCIENNE_INTERFACE = {
  jusquAu: new Date("2026-12-04T00:00:00+01:00"),
  zones: {
    lieu: { x: 2158, y: 66, w: 182, h: 26 },
    niveau: { x: 582, y: 852, w: 36, h: 36 },
    nom: { x: 650, y: 822, w: 130, h: 20 },
    cible: { x: 1425, y: 840, w: 115, h: 14 },
  },
} as const;

/** Interface du 04/12/2026 : fenêtre du guide suivi à gauche, jusqu'à son déplacement en bas à droite le 06/12/2026. */
export const INTERFACE_DU_04_12 = {
  jusquAu: new Date("2026-12-06T12:00:00+01:00"),
  zones: {
    etape: { x: 0, y: 350, w: 226, h: 66 },
    guide: { x: 0, y: 420, w: 226, h: 148 },
  },
} as const;

export type NomZone = keyof typeof ANALYSE_VIDEO.zones;
export type NomInterface = "2026-11" | "2026-12" | "2026-12-06";

/** Zones de l'interface en place à la date de l'enregistrement, et le nom de cette interface (gardé avec l'analyse). */
export function zonesPour(date: Date): { interface: NomInterface; zones: Record<NomZone, Zone> } {
  if (date < ANCIENNE_INTERFACE.jusquAu) {
    return { interface: "2026-11", zones: { ...ANALYSE_VIDEO.zones, ...INTERFACE_DU_04_12.zones, ...ANCIENNE_INTERFACE.zones } };
  }
  if (date < INTERFACE_DU_04_12.jusquAu) return { interface: "2026-12", zones: { ...ANALYSE_VIDEO.zones, ...INTERFACE_DU_04_12.zones } };
  return { interface: "2026-12-06", zones: { ...ANALYSE_VIDEO.zones } };
}
