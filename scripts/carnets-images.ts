/**
 * Images de l'habillage des Carnets de Jobwow (personnage « carnets » de content/personnages.ts, depuis le 28/11/2026) :
 * reprises de l'épisode 1 monté à la main, validé par Jobwow. Bandeau doré du haut (titre de la série, épisode, niveau,
 * lieu, « Guidée par TaverneRoutes »), bande des sous-titres en bas, générique d'ouverture, carton de fin TaverneRoutes,
 * et les deux animations du personnage en pied (repos, parole), décodées une fois pour ffmpeg.
 *
 * Polices libres (OFL) livrées avec le dépôt : Cinzel (titres) et Outfit (textes), pour un rendu identique sur tous les PC.
 * Fonctions appelées par scripts/incrustation-video.ts (sharp et ffmpeg ; rien ne part sur Internet).
 */
import { execFile } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, statSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import ffmpeg from "@ffmpeg-installer/ffmpeg";
import sharp, { type OverlayOptions } from "sharp";
import type { PersonnageVideo } from "@/content/personnages";
import { typographie } from "@/lib/incrustation";

const POLICE_TITRE = { nom: "Cinzel", fichier: path.join(process.cwd(), "visuels/polices/Cinzel.ttf") };
const POLICE_TEXTE = { nom: "Outfit", fichier: path.join(process.cwd(), "visuels/polices/Outfit.ttf") };
export const COULEURS = { fond: "#1f1711", or: "#e9b44c", liseré: "#b5832f", texte: "#eadfc9", sourd: "#d6a840" };

const echapper = (t: string) => t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** Texte en image transparente (police du dépôt, retour à la ligne, centré ou non). */
async function texte(t: string, o: { titre?: boolean; graisse?: string; taille: number; couleur: string; largeur?: number; centre?: boolean; espacement?: number }) {
  const p = o.titre ? POLICE_TITRE : POLICE_TEXTE;
  const espace = o.espacement ? ` letter_spacing="${Math.round(o.espacement * 1024)}"` : "";
  return sharp({
    text: {
      // espace fine insécable (typographie) absente des polices : espace insécable ordinaire
      text: `<span foreground="${o.couleur}"${espace}>${echapper(typographie(t).replace(/\u202f/g, "\u00a0"))}</span>`,
      font: `${p.nom} ${o.graisse ?? (o.titre ? "Black" : "SemiBold")} ${o.taille}`,
      fontfile: existsSync(p.fichier) ? p.fichier : undefined,
      width: o.largeur, wrap: "word", align: o.centre ? "centre" : "left", rgba: true, dpi: 72,
    },
  }).png().toBuffer({ resolveWithObject: true });
}

/** Ombre portée douce sous un texte (lisible sur le jeu comme sur la bande). */
async function avecOmbre(img: { data: Buffer; info: { width: number; height: number } }, flou = 3, decal = 2) {
  const m = flou * 2 + decal;
  const alpha = await sharp(img.data).extend({ top: m, bottom: m, left: m, right: m, background: { r: 0, g: 0, b: 0, alpha: 0 } })
    .extractChannel(3).blur(flou).linear(0.85, 0).toBuffer();
  const W = img.info.width + 2 * m, H = img.info.height + 2 * m;
  const ombre = await sharp({ create: { width: W, height: H, channels: 3, background: "#000000" } }).joinChannel(alpha).png().toBuffer();
  const data = await sharp({ create: { width: W, height: H, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
    .composite([{ input: ombre, left: decal, top: decal }, { input: img.data, left: m, top: m }]).png().toBuffer();
  return { data, info: { width: W, height: H } };
}

// ——— Gabarits ———

export interface GabaritCarnets {
  W: number; H: number;
  bandeau: number;                                  // hauteur du bandeau du haut (liseré compris)
  jeu: { x: number; y: number; l: number; h: number };
  bande: number;                                    // haut de la bande des sous-titres (liseré compris)
  /** Centre et largeur des sous-titres, à droite du personnage ; centre vertical. */
  st: { cx: number; largeur: number; cy: number; taille: number; tailleScene: number };
  /** Texte d'état (épisode, niveau, lieu) : centre, taille, largeur au plus (entre le titre et le badge). */
  etat: { cx: number; cy: number; taille: number; largeur: number };
  /** Personnage animé : coin haut gauche, échelle. */
  avatar: { x: number; y: number; echelle: number };
}

/** 16:9, comme l'épisode 1 : un enregistrement 2560 × 1080 remplit exactement la fenêtre de jeu (1920 × 810). */
export const CARNETS_PAYSAGE: GabaritCarnets = {
  W: 1920, H: 1080, bandeau: 89, jeu: { x: 0, y: 89, l: 1920, h: 810 }, bande: 899,
  st: { cx: 1170, largeur: 1320, cy: 990, taille: 34, tailleScene: 26 },
  etat: { cx: 1000, cy: 44, taille: 32, largeur: 840 },
  avatar: { x: 95, y: 590, echelle: 1 },
};

/** Clips verticaux 1080 × 1920 : titre et état en haut, jeu recadré au centre, bande basse avec le personnage. */
export const CARNETS_VERTICAL: GabaritCarnets = {
  W: 1080, H: 1920, bandeau: 174, jeu: { x: 0, y: 174, l: 1080, h: 1246 }, bande: 1420,
  st: { cx: 790, largeur: 540, cy: 1690, taille: 40, tailleScene: 30 },
  etat: { cx: 540, cy: 128, taille: 34, largeur: 1020 },
  avatar: { x: -12, y: 1300, echelle: 1.3 },
};

/**
 * Habillage fixe (PNG transparent sur la fenêtre de jeu) : bandeau du haut en dégradé de bois sombre, titre de la série,
 * badge doré « Guidée par TaverneRoutes », liserés dorés, bande basse en dégradé.
 */
export async function habillageCarnets(g: GabaritCarnets, perso: PersonnageVideo, sortie: string): Promise<void> {
  const { W, H } = g;
  const vertical = H > W;
  const fond = Buffer.from(`<svg width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#22150e"/><stop offset="1" stop-color="#160f0b"/></linearGradient>
      <linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1b0f08"/><stop offset="0.15" stop-color="#170d07"/><stop offset="1" stop-color="#0e0803"/></linearGradient>
    </defs>
    <rect x="0" y="0" width="${W}" height="${g.bandeau - 3}" fill="url(#h)"/>
    <rect x="0" y="${g.bandeau - 3}" width="${W}" height="1" fill="#a2855a"/>
    <rect x="0" y="${g.bandeau - 2}" width="${W}" height="2" fill="${COULEURS.liseré}"/>
    <rect x="0" y="${g.bande}" width="${W}" height="3" fill="${COULEURS.liseré}"/>
    <rect x="0" y="${g.bande + 3}" width="${W}" height="${H - g.bande - 3}" fill="url(#b)"/>
  </svg>`);
  const couches: OverlayOptions[] = [];
  const nomSerie = `${perso.article?.le ?? "Le"} ${perso.serie}`;
  const titre = await texte(nomSerie, { titre: true, taille: vertical ? 52 : 46, couleur: COULEURS.or });
  const t = await avecOmbre(titre);
  couches.push({ input: t.data, left: vertical ? Math.round((W - t.info.width) / 2) : 30, top: vertical ? 16 : Math.round((g.bandeau - 3 - t.info.height) / 2) });
  // badge doré
  const lib = await texte("Guidée par TaverneRoutes", { graisse: "Bold", taille: vertical ? 30 : 31, couleur: "#2a1a08" });
  const bl = lib.info.width + (vertical ? 44 : 50), bh = vertical ? 56 : 52, r = 10;
  const badge = Buffer.from(`<svg width="${bl + 16}" height="${bh + 16}" xmlns="http://www.w3.org/2000/svg">
    <defs><linearGradient id="o" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6d98a"/><stop offset="0.5" stop-color="#e2b45e"/><stop offset="1" stop-color="#c99a45"/></linearGradient>
    <filter id="f" x="-20%" y="-40%" width="140%" height="180%"><feGaussianBlur stdDeviation="4"/></filter></defs>
    <rect x="8" y="9" width="${bl}" height="${bh}" rx="${r}" fill="#000" fill-opacity="0.55" filter="url(#f)"/>
    <rect x="8" y="8" width="${bl}" height="${bh}" rx="${r}" fill="url(#o)" stroke="#fff1cf" stroke-width="2"/>
  </svg>`);
  const badgeImg = await sharp(badge).composite([{ input: lib.data, left: 8 + Math.round((bl - lib.info.width) / 2), top: 8 + Math.round((bh - lib.info.height) / 2) }]).png().toBuffer();
  couches.push(vertical
    ? { input: badgeImg, left: W - bl - 16 - 14, top: g.bande + 18 }
    : { input: badgeImg, left: W - bl - 16 - 28, top: Math.round((g.bandeau - 3 - bh - 16) / 2) });
  await sharp(fond).composite(couches).png().toFile(sortie);
}

/** Texte d'état du bandeau (« Épisode 3 · Niveau 9 · Dun Morogh »), transparent ; rend sa taille. */
export async function texteEtat(t: string, g: GabaritCarnets, sortie: string): Promise<{ l: number; h: number }> {
  // sur une ligne : un lieu au nom long réduit la taille plutôt que d'empiéter sur le titre ou le badge
  let taille = g.etat.taille, brut = await texte(t, { graisse: "Medium", taille, couleur: COULEURS.texte });
  while (brut.info.width > g.etat.largeur && taille > 20) {
    taille -= 2;
    brut = await texte(t, { graisse: "Medium", taille, couleur: COULEURS.texte });
  }
  const img = await avecOmbre(brut, 2, 1);
  await sharp(img.data).png().toFile(sortie);
  return { l: img.info.width, h: img.info.height };
}

/**
 * Sous-titre de la bande basse : la réplique dite (blanc), puis ce qui se passe à l'écran (doré, plus petit) ; l'un ou
 * l'autre peut manquer. Image transparente, centrée sur elle-même ; rend sa taille.
 */
export async function sousTitreCarnets(replique: string, scene: string, g: GabaritCarnets, sortie: string): Promise<{ l: number; h: number } | null> {
  const blocs: { data: Buffer; info: { width: number; height: number } }[] = [];
  if (replique.trim()) blocs.push(await avecOmbre(await texte(replique.trim(), { taille: g.st.taille, couleur: "#ffffff", largeur: g.st.largeur, centre: true })));
  if (scene.trim()) blocs.push(await avecOmbre(await texte(scene.trim(), { graisse: "Medium", taille: g.st.tailleScene, couleur: COULEURS.sourd, largeur: g.st.largeur, centre: true }), 2, 1));
  if (!blocs.length) return null;
  const l = Math.max(...blocs.map((b) => b.info.width)), ecart = 2;
  const h = blocs.reduce((s, b) => s + b.info.height, 0) + ecart * (blocs.length - 1);
  let y = 0;
  const couches: OverlayOptions[] = blocs.map((b) => { const c = { input: b.data, left: Math.round((l - b.info.width) / 2), top: y }; y += b.info.height + ecart; return c; });
  await sharp({ create: { width: l, height: h, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } }).composite(couches).png().toFile(sortie);
  return { l, h };
}

/** Le personnage fixe (première image du repos), à la hauteur voulue, auréolé d'or. */
async function personnageFixe(perso: PersonnageVideo, hauteur: number): Promise<{ data: Buffer; info: { width: number; height: number } }> {
  const corps = await sharp(path.join(process.cwd(), perso.avatar)).resize({ height: hauteur }).png().toBuffer({ resolveWithObject: true });
  const m = Math.round(hauteur * 0.05);
  const etendu = await sharp(corps.data).extend({ top: m, bottom: m, left: m, right: m, background: { r: 0, g: 0, b: 0, alpha: 0 } }).png().toBuffer();
  const W = corps.info.width + 2 * m, H = corps.info.height + 2 * m;
  const alpha = await sharp(etendu).extractChannel(3).blur(m * 0.5).linear(1.4, 0).toBuffer();
  const halo = await sharp({ create: { width: W, height: H, channels: 3, background: "#f2c94c" } }).joinChannel(alpha).png().toBuffer();
  const data = await sharp({ create: { width: W, height: H, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } } })
    .composite([{ input: halo, left: 0, top: 0, blend: "over" }, { input: corps.data, left: m, top: m }]).png().toBuffer();
  return { data, info: { width: W, height: H } };
}

/** Fond commun du générique et du carton : bois sombre, ou la miniature floutée et assombrie. */
async function fondCarte(W: number, H: number, image: string | null): Promise<Buffer> {
  if (image && existsSync(image)) {
    return sharp(image).resize(W, H, { fit: "cover" }).blur(18).modulate({ brightness: 0.32, saturation: 0.7 })
      .composite([{ input: Buffer.from(`<svg width="${W}" height="${H}"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#120b06" stop-opacity="0.85"/><stop offset="0.6" stop-color="#120b06" stop-opacity="0.35"/><stop offset="1" stop-color="#120b06" stop-opacity="0.6"/></linearGradient></defs><rect width="${W}" height="${H}" fill="url(#g)"/></svg>`) }])
      .png().toBuffer();
  }
  return Buffer.from(`<svg width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg"><defs><radialGradient id="g" cx="60%" cy="45%" r="80%"><stop offset="0" stop-color="#3a2b1f"/><stop offset="0.6" stop-color="#1f1711"/><stop offset="1" stop-color="#070504"/></radialGradient></defs><rect width="${W}" height="${H}" fill="url(#g)"/></svg>`);
}

/**
 * Générique d'ouverture 1920 × 1080 (comme l'épisode 1) : « La Taverne Éternelle présente », le titre de la série,
 * l'épisode et le niveau, une ligne de résumé (lieux, niveaux), et le personnage à droite ; sur la miniature floutée
 * quand il y en a une.
 */
export async function generiqueCarnets(o: { perso: PersonnageVideo; episode?: number; niveau?: string | null; resume: string; miniature: string | null }, sortie: string): Promise<void> {
  const W = 1920, H = 1080;
  const couches: OverlayOptions[] = [];
  let y = 210;
  const ligne = async (t: string, opt: Parameters<typeof texte>[1], apres: number) => {
    const img = await avecOmbre(await texte(t, opt));
    couches.push({ input: img.data, left: 140, top: y });
    y += img.info.height + apres;
  };
  await ligne("La Taverne Éternelle présente", { graisse: "SemiBold", taille: 30, couleur: COULEURS.texte, espacement: 4 }, 6);
  await ligne(`${o.perso.article?.le ?? "Le"} ${o.perso.serie}`, { titre: true, taille: 118, couleur: COULEURS.or, largeur: 1050 }, 26);
  couches.push({ input: Buffer.from(`<svg width="420" height="4"><rect width="420" height="4" fill="${COULEURS.liseré}"/></svg>`), left: 144, top: y });
  y += 34;
  const ep = [o.episode ? `Épisode ${o.episode}` : null, o.niveau ? `Niveau ${o.niveau}` : null].filter(Boolean).join(" — ");
  if (ep) await ligne(ep, { graisse: "Bold", taille: 54, couleur: "#ffffff" }, 14);
  if (o.resume) await ligne(o.resume, { graisse: "Regular", taille: 36, couleur: COULEURS.texte, largeur: 1000 }, 0);
  const p = await personnageFixe(o.perso, 620);
  couches.push({ input: p.data, left: 1880 - p.info.width, top: H - p.info.height - 70 });
  await sharp(await fondCarte(W, H, o.miniature)).composite(couches).jpeg({ quality: 92 }).toFile(sortie);
}

/**
 * Carton de fin 1920 × 1080 (comme l'épisode 1) : à gauche la miniature de l'épisode suivant (ou d'une autre série),
 * sinon le personnage ; à droite « Mon guide de 1 à 60 : TaverneRoutes », l'adresse du site, l'appel à s'abonner et
 * le titre de l'épisode suivant. L'image ne peut pas porter de lien : il est dans la description.
 */
export async function carteFinCarnets(o: {
  perso: PersonnageVideo; site: string; suivante: string | null; titreSuivante: string;
  autre?: { miniature: string; titre: string; serie: string } | null;
}, sortie: string): Promise<void> {
  const W = 1920, H = 1080;
  const couches: OverlayOptions[] = [];
  const cadre = (l: number, h: number, b: number) => Buffer.from(`<svg width="${l + 2 * b}" height="${h + 2 * b}"><rect width="${l + 2 * b}" height="${h + 2 * b}" rx="22" fill="${COULEURS.or}"/></svg>`);
  const image = o.suivante ?? o.autre?.miniature ?? null;
  if (image && existsSync(image)) {
    const l = 780, h = 439, x = 110, yImg = 330, b = 8;
    const lab = await avecOmbre(await texte(o.suivante ? "Prochain épisode" : `Découvre aussi ${o.autre!.serie.startsWith("Carnets") ? "les" : "le"} ${o.autre!.serie}`, { titre: true, graisse: "Bold", taille: 44, couleur: COULEURS.texte, largeur: l }));
    couches.push({ input: lab.data, left: x, top: yImg - lab.info.height - 22 });
    const img = await sharp(image).resize(l, h, { fit: "cover" })
      .composite([{ input: Buffer.from(`<svg width="${l}" height="${h}"><rect width="${l}" height="${h}" rx="16" fill="#fff"/></svg>`), blend: "dest-in" }]).png().toBuffer();
    couches.push({ input: cadre(l, h, b), left: x - b, top: yImg - b }, { input: img, left: x, top: yImg });
    const t = await avecOmbre(await texte(o.suivante ? o.titreSuivante : o.autre!.titre, { taille: 32, couleur: COULEURS.or, largeur: l }));
    couches.push({ input: t.data, left: x, top: yImg + h + 26 });
  } else {
    const p = await personnageFixe(o.perso, 700);
    couches.push({ input: p.data, left: 470 - Math.round(p.info.width / 2), top: H - p.info.height - 80 });
  }
  const X = 1010;
  let y = 190;
  const ligne = async (t: string, opt: Parameters<typeof texte>[1], apres: number) => {
    const img = await avecOmbre(await texte(t, { largeur: 820, ...opt }));
    couches.push({ input: img.data, left: X, top: y });
    y += img.info.height + apres;
    return img.info;
  };
  await ligne("Mon guide de 1 à 60", { titre: true, graisse: "Bold", taille: 38, couleur: COULEURS.texte, espacement: 3 }, 0);
  await ligne("TaverneRoutes", { titre: true, taille: 104, couleur: COULEURS.or }, 18);
  await ligne("L'étape suivante, la distance, le temps de trajet, le prochain maître de classe : il pense à tout, même quand je pense aux moutons.",
    { graisse: "Regular", taille: 34, couleur: COULEURS.texte }, 34);
  await ligne(o.site.replace(/^https?:\/\//, "").replace(/^www\./, "").replace(/\/+$/, "").toUpperCase(), { titre: true, taille: 60, couleur: "#ffffff" }, 30);
  // bouton « Abonne-toi à la Taverne »
  const lib = await texte("Abonne-toi à la Taverne", { graisse: "Bold", taille: 36, couleur: "#2a1a08" });
  const bl = lib.info.width + 60, bh = 70;
  const bouton = await sharp(Buffer.from(`<svg width="${bl}" height="${bh}" xmlns="http://www.w3.org/2000/svg"><defs><linearGradient id="o" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6d98a"/><stop offset="1" stop-color="#c99a45"/></linearGradient></defs><rect x="1" y="1" width="${bl - 2}" height="${bh - 2}" rx="12" fill="url(#o)" stroke="#fff1cf" stroke-width="2"/></svg>`))
    .composite([{ input: lib.data, left: 30, top: Math.round((bh - lib.info.height) / 2) }]).png().toBuffer();
  couches.push({ input: bouton, left: X, top: y });
  y += bh + 26;
  if (o.suivante && o.titreSuivante) await ligne(`Prochain épisode : ${o.titreSuivante}`, { graisse: "Medium", taille: 30, couleur: COULEURS.texte }, 0);
  if (image && existsSync(image)) {
    const p = await personnageFixe(o.perso, 360);
    couches.push({ input: p.data, left: W - p.info.width - 20, top: H - p.info.height - 10 });
  }
  await sharp(await fondCarte(W, H, null)).composite(couches).jpeg({ quality: 92 }).toFile(sortie);
}

// ——— Animations du personnage ———

function lancer(args: string[]): Promise<void> {
  return new Promise((ok, ko) => execFile(ffmpeg.path, args, { maxBuffer: 64 * 1024 * 1024 }, (e, _o, err) => (e ? ko(new Error(String(err).slice(-600))) : ok())));
}

/**
 * Les deux animations du personnage (WebP animés du dépôt) remises en vidéos PNG avec transparence, une fois par PC
 * (dossier temporaire, refait si l'image change) : `repos.mov` et `parle.mov`, à 30 images par seconde. Une image
 * tenue plus longtemps dans le WebP (deux images identiques fusionnées) est répétée, pour garder le compte.
 */
export async function animationsPersonnage(perso: PersonnageVideo): Promise<{ repos: string; parle: string; nbRepos: number; nbParle: number; l: number; h: number }> {
  if (!perso.animation) throw new Error(`${perso.nom} n'a pas d'animation.`);
  const sources = { repos: path.join(process.cwd(), perso.animation.repos), parle: path.join(process.cwd(), perso.animation.parle) };
  const empreinte = Object.values(sources).map((f) => `${statSync(f).size}-${Math.round(statSync(f).mtimeMs)}`).join("_");
  const dossier = path.join(os.tmpdir(), "taverne-eternelle", "avatars", `${perso.id}-${empreinte}`);
  const out: Record<string, { fichier: string; nb: number }> = {};
  let l = 0, h = 0;
  for (const [nom, src] of Object.entries(sources)) {
    const fichier = path.join(dossier, `${nom}.mov`), compte = path.join(dossier, `${nom}.txt`);
    const meta = await sharp(src, { pages: -1 }).metadata();
    l = meta.width ?? 0; h = meta.pageHeight ?? meta.height ?? 0;
    if (!existsSync(fichier) || !existsSync(compte)) {
      const images = path.join(dossier, nom);
      mkdirSync(images, { recursive: true });
      const delais = meta.delay ?? Array(meta.pages ?? 1).fill(33);
      let k = 0;
      for (let i = 0; i < (meta.pages ?? 1); i++) {
        const png = await sharp(src, { page: i }).png().toBuffer();
        const fois = Math.max(1, Math.round((delais[i] ?? 33) / (1000 / 30)));
        for (let r = 0; r < fois; r++) writeFileSync(path.join(images, `${String(++k).padStart(4, "0")}.png`), png);
      }
      await lancer(["-hide_banner", "-loglevel", "error", "-y", "-framerate", "30", "-i", path.join(images, "%04d.png"), "-c:v", "png", "-pix_fmt", "rgba", fichier]);
      writeFileSync(compte, String(k), "utf8");
    }
    out[nom] = { fichier, nb: readdirSync(path.join(dossier, nom)).filter((f) => f.endsWith(".png")).length };
  }
  return { repos: out.repos.fichier, parle: out.parle.fichier, nbRepos: out.repos.nb, nbParle: out.parle.nb, l, h };
}
