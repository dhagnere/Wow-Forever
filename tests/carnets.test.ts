import { describe, expect, it } from "vitest";
import { GENRES_MOMENT, listeRepliques, remplir } from "@/content/repliques-jobwow";
import { bornesParties, PERSONNAGES, personnageDuJeu, personnageDuNom, personnageVideo } from "@/content/personnages";
import { ANALYSE_VIDEO, dispositions } from "@/config/analyse-video";
import { nettoyerNom } from "@/lib/analyseVideo";
import { chapitresNarration, etatsBandeau, grapheRendu, listeAvatar, pisteAvatar, type Moment } from "@/lib/incrustation";
import { choisirParties, coupesPossibles, plancherDe } from "@/lib/parties";
import { descriptionVideo, titreVideo, type Seance } from "@/lib/videoCarnet";

// Les Carnets de Jobwow (gnomette mage, depuis le 28/11/2026) : personnage, répliques, découpage de 20 à 30 minutes,
// habillage de l'épisode 1 (bandeau, personnage animé), interface en jeu reconnue à l'image.

const G = PERSONNAGES.gnomette;

describe("La gnomette des Carnets", () => {
  it("est un personnage à part : dossier, noms de fichiers, série, voix et parties", () => {
    expect(G.apparition).toBe("carnets");
    expect(G.dossier).toBe("Carnets de Jobwow");
    expect(personnageDuNom("carnets-jobwow_2026-11-28_p2.narration.json")?.id).toBe("gnomette");
    expect(personnageDuNom("journal-jobwow_2026-11-28.narration.json")?.id).toBe("jobwow");
    expect(G.voix?.moteur).toBe("kokoro");
    expect(bornesParties(G)).toEqual({ min: 1200, max: 1800 });
    expect(bornesParties(personnageVideo("thesham"))).toEqual({ min: 900, max: 1200 });
  });

  it("est reconnue d'après son nom en jeu, sans être prise pour Jobwow le tavernier", () => {
    expect(personnageDuJeu("Jobwowamage-Forever")?.id).toBe("gnomette");
    expect(personnageDuJeu("Jobwow Amage")?.id).toBe("gnomette");
    expect(personnageDuJeu("Jobwow-Forever")?.id).toBe("jobwow");
    expect(nettoyerNom("Jobw0w Amage")).toBe("Jobwow Amage");
  });

  it("a ses répliques pour chaque moment, courtes une fois remplies, sans redite", () => {
    const j = G.repliques;
    const valeurs = { zone: "Les Paluns", niveau: "27", nom: "Gardien de la crique", titre: "Une quête au long titre", montant: "1 po 20 pa", nombre: "4", duree: "3 min 20 s" };
    for (const g of GENRES_MOMENT) {
      expect(j.parGenre[g].length).toBeGreaterThanOrEqual(6);
      expect(G.onomatopees?.[g]).toBeTruthy();
    }
    for (const liste of [...Object.values(j.parGenre), ...Object.values(j.paliers), j.capacite, j.mortRepetee]) {
      expect(new Set(liste).size).toBe(liste.length);
      for (const r of liste) {
        expect(remplir(r, valeurs).length).toBeLessThanOrEqual(100);
        expect(r).not.toMatch(/zygor|wowhead/i);
      }
    }
    for (const r of j.parGenre.exploit) expect(r).toContain("{nom}");
    expect(listeRepliques("niveau", { niveau: 40 }, j).liste).toBe(j.paliers[40]);
  });

  it("donne aux titres et descriptions le nom de la série, avec son article", () => {
    const s: Seance = { clips: [{ fichier: "a.mp4", debut: Date.UTC(2026, 10, 28, 20), duree: 1500 }], debut: Date.UTC(2026, 10, 28, 20), fin: Date.UTC(2026, 10, 28, 20, 25), duree: 1500 };
    const t = titreVideo(s, { zones: ["Dun Morogh"], niveaux: [8, 10] }, 2, G);
    expect(t).toMatch(/^Carnets de Jobwow · 28 novembre 2026 – épisode 2 · Dun Morogh · niveaux 8 à 10$/);
    const d = descriptionVideo(s, { liste: [], valides: false, zones: ["Dun Morogh"], niveaux: [8, 10] }, "https://www.taverne-eternelle.fr", undefined, { numero: 1, total: 2, episode: 2 }, G);
    expect(d).toContain("Les Carnets de Jobwow");
    expect(d).toContain("Épisode 2 des Carnets de Jobwow");
    expect(d).toContain("L'épisode 1 le précède.");
    expect(d).not.toMatch(/Le Carnets|du Carnets|[Pp]artie \d/);
    // les séries déjà publiées gardent « partie »
    expect(titreVideo(s, { zones: ["Dun Morogh"], niveaux: [8, 10] }, 2, personnageVideo("thesham"))).toContain("– partie 2 ·");
  });

  it("ne prend pas le titre de la série pour un lieu dans les chapitres", () => {
    const ch = chapitresNarration({ introSecondes: 0, dureeVideo: 600, moments: [
      { seconde: 0, duree: 6, genre: "intro", bulle: "", sousTitre: "Carnets de Jobwow · Dun Morogh · niveau 8" },
      { seconde: 200, duree: 5, genre: "zone", bulle: "", sousTitre: "Arrivée : Loch Modan" },
    ] });
    expect(ch.liste[0].titre).toBe("Début · Dun Morogh · niveau 8");
  });
});

describe("Découpage des Carnets : 20 à 30 minutes", () => {
  it("coupe une soirée de 75 minutes en parties de 20 à 30 minutes au plus", () => {
    const bornes = bornesParties(G);
    const seance: Seance = { clips: [{ fichier: "a.mp4", debut: 0, duree: 4500 }], debut: 0, fin: 4500000, duree: 4500 };
    const parties = choisirParties(coupesPossibles({ seance, dureeVideo: 4500, signaux: [] }), 4500, bornes);
    expect(parties.length).toBeGreaterThanOrEqual(3);
    for (const p of parties) {
      expect(p.duree).toBeLessThanOrEqual(1800);
      expect(p.duree).toBeGreaterThanOrEqual(plancherDe(bornes));
    }
    expect(Math.round(parties.reduce((t, p) => t + p.duree, 0))).toBe(4500);
  });

  it("garde d'un seul tenant une soirée de 28 minutes (15 à 20 pour les autres personnages)", () => {
    expect(choisirParties([], 1680, bornesParties(G))).toHaveLength(1);
    expect(choisirParties([], 1680).length).toBeGreaterThan(1);
  });
});

describe("Personnage animé des Carnets", () => {
  const o = { repos: 45, parle: 186 };

  it("tourne en boucle au repos et couvre toute la partie, image par image", () => {
    const p = pisteAvatar([], 10, o);
    expect(p.every((s) => s.anim === "repos")).toBe(true);
    expect(p.reduce((t, s) => t + s.images, 0)).toBe(300);
    expect(p[0]).toEqual({ anim: "repos", debut: 0, images: 45 });
    expect(Math.max(...p.map((s) => s.debut + s.images))).toBeLessThanOrEqual(45);
  });

  it("joue la parole en entier à chaque réplique, puis revient au repos", () => {
    const p = pisteAvatar([2, 3], 20, o);
    expect(p[0]).toEqual({ anim: "repos", debut: 0, images: 45 });
    expect(p[1]).toEqual({ anim: "repos", debut: 0, images: 15 });
    // la réplique à 3 s arrive pendant l'animation : elle ne la relance pas
    expect(p[2]).toEqual({ anim: "parle", debut: 0, images: 186 });
    expect(p[3]).toEqual({ anim: "repos", debut: 0, images: 45 });
    expect(p.reduce((t, s) => t + s.images, 0)).toBe(600);
  });

  it("relance la parole si la réplique suivante arrive dans le dernier tiers", () => {
    const p = pisteAvatar([0, 5], 12, o);
    expect(p[0]).toEqual({ anim: "parle", debut: 0, images: 150 });
    expect(p[1]).toEqual({ anim: "parle", debut: 0, images: 186 });
  });

  it("écrit une liste concat avec points d'entrée et de sortie", () => {
    const l = listeAvatar([{ anim: "repos", debut: 0, images: 45 }, { anim: "parle", debut: 0, images: 30 }, { anim: "repos", debut: 0, images: 15 }],
      { repos: "C:\\tmp\\repos.mov", parle: "C:\\tmp\\parle.mov" });
    expect(l.split("\n")).toEqual(["ffconcat version 1.0",
      "file 'C:/tmp/repos.mov'", "outpoint 1.5000", "file 'C:/tmp/parle.mov'", "outpoint 1.0000", "file 'C:/tmp/repos.mov'", "outpoint 0.5000", ""]);
  });
});

describe("Bandeau et graphe des Carnets", () => {
  it("suit le niveau et le lieu au fil de la partie", () => {
    const m: Pick<Moment, "seconde" | "genre" | "sousTitre">[] = [
      { seconde: 0, genre: "intro", sousTitre: "Carnets de Jobwow · Dun Morogh · niveau 8" },
      { seconde: 120, genre: "niveau", sousTitre: "Niveau 9 atteint." },
      { seconde: 200, genre: "quete", sousTitre: "Quête rendue : X." },
      { seconde: 300, genre: "zone", sousTitre: "Arrivée : Loch Modan" },
    ];
    expect(etatsBandeau(m, 600)).toEqual([
      { debut: 0, fin: 120, niveau: "8", zone: "Dun Morogh" },
      { debut: 120, fin: 300, niveau: "9", zone: "Dun Morogh" },
      { debut: 300, fin: 600, niveau: "9", zone: "Loch Modan" },
    ]);
  });

  it("réduit le jeu dans sa fenêtre, pose l'habillage puis le personnage animé par-dessus", () => {
    const { entrees, graphe } = grapheRendu({
      largeur: 1920, hauteur: 1080, audio: true, dureeJeu: 60, intro: { fichier: "g.jpg", secondes: 5.5 },
      medaillons: null, etats: { mort: [], niveau: [], parle: [] }, calques: [{ fichier: "st.png", x: "500", y: "960", debut: 1, fin: 5 }],
      cadre: { fond: "habillage.png", jeu: { x: 0, y: 89, l: 1920, h: 810 }, couleur: "0x1f1711" },
      avatarAnime: { liste: "avatar.txt", x: 95, y: 590, echelle: 1.2 },
    });
    expect(graphe).toContain("scale=1920:810:force_original_aspect_ratio=decrease,pad=1920:1080:0+(1920-iw)/2:89+(810-ih)/2:color=0x1f1711");
    const iHab = graphe.indexOf("enable='between(t,5.5,65.5)'"), iAv = graphe.indexOf("eof_action=pass");
    expect(iHab).toBeGreaterThan(0);
    expect(iAv).toBeGreaterThan(iHab);
    expect(graphe).toContain("setpts=PTS-STARTPTS+5.5/TB,format=rgba,scale=trunc(iw*1.2/2)*2:-2");
    expect(entrees.flat()).toEqual(expect.arrayContaining(["concat", "avatar.txt", "habillage.png"]));
    // l'habillage passe avant les sous-titres, le personnage après
    const ordre = entrees.map((e) => e[e.length - 1]);
    expect(ordre.indexOf("habillage.png")).toBeLessThan(ordre.indexOf("st.png"));
    expect(ordre.indexOf("st.png")).toBeLessThan(ordre.indexOf("avatar.txt"));
  });
});

describe("Son du jeu", () => {
  it("est lu par une seconde entrée et complété de silence depuis 0 (son qui commence tard)", () => {
    const { graphe } = grapheRendu({
      largeur: 1920, hauteur: 1080, audio: true, audioSepare: true, dureeJeu: 60, intro: null,
      medaillons: null, etats: { mort: [], niveau: [], parle: [] }, calques: [],
      voix: [{ fichier: "v.wav", debut: 3, fin: 6 }],
    });
    expect(graphe).toContain("[1:a]aresample=48000:async=1:first_pts=0,atrim=duration=60,asetpts=PTS-STARTPTS,");
    expect(graphe).not.toContain("[0:a]");
    expect(graphe).toContain("[2:a]aresample=48000,aformat=channel_layouts=stereo,adelay=3000|3000");
  });
});

describe("Interface en jeu de chaque personnage", () => {
  it("essaie celle de Jobwow, puis celle de la gnomette", () => {
    const ds = dispositions(Object.values(PERSONNAGES).map((p) => ({ id: p.id, zones: p.interfaceJeu })));
    expect(ds.map((d) => d.id)).toEqual(["jobwow", "gnomette"]);
    expect(ds[0].zones).toEqual(ANALYSE_VIDEO.zones);
    expect(ds[1].zones.nom).toEqual(G.interfaceJeu!.nom);
    for (const z of Object.values(ds[1].zones)) {
      expect(z.x + z.w).toBeLessThanOrEqual(ANALYSE_VIDEO.largeur);
      expect(z.y + z.h).toBeLessThanOrEqual(ANALYSE_VIDEO.hauteur);
    }
  });
});
