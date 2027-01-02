/**
 * Salle Path of Exile 2 : campagne de Jobwow (acte 1), fiches de boss et épisodes de la chaîne.
 * Les passages viennent des chapitres des vidéos publiques. Attaques, zones et récompenses sont recoupées sur plusieurs guides
 * (Maxroll, PoE Vault, Conquest Capped, lus le 02/01/2027) et rédigées avec nos mots ; une information donnée par un seul n'est pas
 * reprise. Noms de boss et de zones en anglais, comme dans les vidéos : ne pas inventer leur nom français.
 */

type Bilingue = { fr: string; en: string };

export interface EpisodePoe2 { numero: number; id: string; titre: string; image: string; resume: Bilingue }

export const VERSION_POE2 = "1.0.1";
export const BUILD_POE2 = { nom: "Immortal One Button Whirling Blades", auteur: "Peuget2", lien: "https://mobalytics.gg/poe-2/builds/pueget2-shadow-league-starter" };
/** Guides consultés pour recouper les fiches, cités au bas de chacune. */
export const SOURCES_POE2 = [
  { nom: "Maxroll", lien: "https://maxroll.gg/poe2/getting-started/path-of-exile-2-campaign-guide" },
  { nom: "PoE Vault", lien: "https://www.poe-vault.com/poe2/guides/act-1-boss-guide" },
  { nom: "Conquest Capped", lien: "https://conquestcapped.com/guides/path-of-exile-2/act-1/" },
];
/** Clé de progression du joueur (/api/progression/). Ne jamais renuméroter les étapes : leurs numéros sont en base. */
export const GUIDE_POE2_ACTE_1 = "poe2:acte-1";

export const EPISODES_POE2: EpisodePoe2[] = [
  {
    numero: 1, id: "1cEkJZtShps", titre: "My Shadow Campaign Starts Badly", image: "/images/jeux/poe2-episode-1.jpg",
    resume: { fr: "Huit morts en quarante minutes, de la Riverbank au Rust King.", en: "Eight deaths in forty minutes, from the Riverbank to the Rust King." },
  },
  {
    numero: 2, id: "_iixqIvpIrM", titre: "4 Bosses, First Try. Then THIS Killed Me", image: "/images/jeux/poe2-episode-2.jpg",
    resume: { fr: "Quatre boss battus du premier coup, et deux morts dont aucun boss n'est coupable.", en: "Four bosses beaten first try, and two deaths no boss can take credit for." },
  },
  {
    numero: 3, id: "v3vQn5gbicQ", titre: "I Died 4 More Times. Then I Met the Act 1 Final Boss", image: "/images/jeux/poe2-episode-3.jpg",
    resume: { fr: "Un village en flammes, un bourreau, quatre morts, puis Count Geonor.", en: "A burning village, an Executioner, four deaths, then Count Geonor." },
  },
];

export interface BossPoe2 {
  slug: string;
  nom: string;
  zone: string;
  /** Nécessaire pour finir l'acte. */
  obligatoire: boolean;
  degats: Bilingue;
  recompense?: Bilingue;
  /** La phrase à retenir. */
  essentiel: Bilingue;
  dangers: { attaque: Bilingue; parade: Bilingue }[];
  video: { episode: number; debut: string };
  /** Ce qui est arrivé à Jobwow, d'après la description et les chapitres de la vidéo. */
  chezJobwow: Bilingue;
}

const PHYS_FROID = { fr: "Physiques et froid", en: "Physical and cold" };
const PHYS_FEU = { fr: "Physiques et feu", en: "Physical and fire" };

export const BOSS_POE2: BossPoe2[] = [
  {
    slug: "beira-of-the-rotten-pack", nom: "Beira of the Rotten Pack", zone: "Clearfell", obligatoire: false, degats: PHYS_FROID,
    recompense: { fr: "+10 % de résistance au froid, pour toute la partie", en: "+10% cold resistance, permanent" },
    essentiel: { fr: "Elle relève ses loups morts : tuez-les dès qu'ils se lèvent, puis revenez à elle.", en: "She raises her dead wolves: kill them as they stand up, then go back to her." },
    dangers: [
      { attaque: { fr: "Éclats de glace qui suivent votre course", en: "Ice shards that track you" }, parade: { fr: "Changez de direction au dernier moment.", en: "Change direction at the last moment." } },
      { attaque: { fr: "Cercles de givre au sol", en: "Frost circles on the ground" }, parade: { fr: "Des pointes en sortent après un court délai : quittez la marque, pas la zone entière.", en: "Spikes burst out after a short delay: leave the mark, not the whole area." } },
      { attaque: { fr: "Anneau de glace autour d'elle", en: "Ring of ice around her" }, parade: { fr: "Les pointes partent en ligne droite. Placez-vous entre deux.", en: "The spikes fly in straight lines. Stand between two of them." } },
    ],
    video: { episode: 1, debut: "2:53" }, chezJobwow: { fr: "Premier vrai boss de l'épisode 1.", en: "The first real boss of episode 1." },
  },
  {
    slug: "rust-king", nom: "The Rust King", zone: "The Red Vale", obligatoire: true, degats: { fr: "Surtout physiques", en: "Mostly physical" },
    essentiel: { fr: "Ses épées reviennent sans cesse : battez-vous au large, où l'écart entre deux lames est plus grand.", en: "His swords keep coming: fight further out, where the gaps between blades are wider." },
    dangers: [
      { attaque: { fr: "Éclats en ligne, main droite", en: "Line of shards, right hand" }, parade: { fr: "Il vise, puis frappe tout droit. Un pas de côté une fois la ligne fixée.", en: "He aims, then strikes straight ahead. Sidestep once the line is set." } },
      { attaque: { fr: "Cercle d'épées projeté vers l'extérieur", en: "Circle of swords fired outwards" }, parade: { fr: "Passez dans un trou, ne reculez pas en ligne droite.", en: "Go through a gap, don't back away in a straight line." } },
      { attaque: { fr: "Deux coups de fouet, puis une volée", en: "Two whip slashes, then a volley" }, parade: { fr: "Gardez une esquive pour la volée : c'est le troisième temps qui touche.", en: "Save a dodge for the volley: the third beat is the one that lands." } },
      { attaque: { fr: "Guerriers ezomytes", en: "Ezomyte warriors" }, parade: { fr: "Nettoyez-les avant de reprendre le roi.", en: "Clear them before you go back to the king." } },
    ],
    video: { episode: 1, debut: "6:59" }, chezJobwow: { fr: "Deux défaites, victoire au troisième essai (8:24).", en: "Two defeats, then a win on the third attempt (8:24)." },
  },
  {
    slug: "asinia", nom: "Asinia, the Praetor's Consort", zone: "Tomb of the Consort", obligatoire: true, degats: { fr: "Surtout physiques", en: "Mostly physical" },
    essentiel: { fr: "Marchez sur les âmes avant qu'elles passent sur une tombe, sinon un chevalier en sort.", en: "Walk over the souls before they cross a grave, or a knight climbs out." },
    dangers: [
      { attaque: { fr: "Quatre runes sous vos pieds", en: "Four runes under your feet" }, parade: { fr: "La dernière est plus grande et plus tardive : n'y revenez pas trop tôt.", en: "The last is larger and later: don't step back in too soon." } },
      { attaque: { fr: "Téléportation dans votre dos", en: "Teleport behind you" }, parade: { fr: "Elle vous ralentit de 30 % pendant 5 secondes, puis frappe. Éloignez-vous dès qu'elle disparaît.", en: "She slows you by 30% for 5 seconds, then slashes. Move away as soon as she vanishes." } },
      { attaque: { fr: "Cage d'os", en: "Bone cage" }, parade: { fr: "Cassez un mur pour sortir, sans attendre la pluie d'os.", en: "Break one wall to get out before the bones rain down." } },
      { attaque: { fr: "Chevaliers qui bloquent", en: "Blocking knights" }, parade: { fr: "Ils renvoient les coups pendant leur parade. Arrêtez de tirer.", en: "They reflect attacks while blocking. Hold your fire." } },
    ],
    video: { episode: 2, debut: "3:50" }, chezJobwow: { fr: "Battue du premier coup.", en: "Beaten on the first try." },
  },
  {
    slug: "draven", nom: "Draven, the Eternal Praetor", zone: "Mausoleum of the Praetor", obligatoire: true, degats: PHYS_FEU,
    essentiel: { fr: "Mêmes âmes et mêmes tombes que chez Asinia, avec un boss qui frappe bien plus fort de près.", en: "Same souls and graves as Asinia, with a boss who hits much harder up close." },
    dangers: [
      { attaque: { fr: "Coup chargé qui projette des lames d'âme", en: "Charged swing that fires soul blades" }, parade: { fr: "Il peut l'enchaîner deux fois. Attendez la seconde salve avant de revenir.", en: "He can swing twice. Wait for the second salvo before going back in." } },
      { attaque: { fr: "Coup de pied au sol", en: "Ground stomp" }, parade: { fr: "Un signal sonore l'annonce. L'onde s'élargit en avançant : esquivez sur le côté, près de lui.", en: "A sound cue announces it. The wave widens as it travels: dodge sideways, close to him." } },
      { attaque: { fr: "Spectre d'Asinia", en: "Asinia's ghost" }, parade: { fr: "Elle repose ses quatre runes. Bougez, même si Draven est à votre portée.", en: "She lays her four runes again. Move, even if Draven is in reach." } },
    ],
    video: { episode: 2, debut: "6:08" }, chezJobwow: { fr: "Battu du premier coup, en une minute de vidéo.", en: "Beaten on the first try, in about a minute of footage." },
  },
  {
    slug: "lachlann", nom: "Lachlann of Endless Lament", zone: "Cemetery of the Eternals", obligatoire: true, degats: PHYS_FROID,
    essentiel: { fr: "Un seul coup tue pour de bon : la grande onde de terre en cône. Gardez toujours une esquive pour elle.", en: "Only one attack really kills: the big cone of erupting earth. Always keep a dodge for it." },
    dangers: [
      { attaque: { fr: "Onde de terre en cône", en: "Cone of erupting earth" }, parade: { fr: "Peut tuer d'un coup un personnage fragile. Sortez par le côté.", en: "Can one-shot a fragile character. Leave by the side." } },
      { attaque: { fr: "Trois esprits lancés en ligne", en: "Three spirits in a line" }, parade: { fr: "Ils laissent un sol glacé qui ralentit. Ne vous battez pas dessus.", en: "They leave chilled ground that slows you. Don't fight on it." } },
      { attaque: { fr: "Fantôme qui fouit vers vous", en: "Ghost burrowing towards you" }, parade: { fr: "Courez, puis écartez-vous quand il ressort en spirale.", en: "Run, then step away when it surfaces in a spiral." } },
      { attaque: { fr: "Coup devant, puis derrière", en: "Slam in front, then behind" }, parade: { fr: "Son dos n'est pas sûr. Restez sur ses flancs.", en: "His back isn't safe. Stay on his flanks." } },
    ],
    video: { episode: 2, debut: "7:11" }, chezJobwow: { fr: "Battu du premier coup.", en: "Beaten on the first try." },
  },
  {
    slug: "the-crowbell", nom: "The Crowbell", zone: "Hunting Grounds", obligatoire: false, degats: { fr: "Physiques", en: "Physical" },
    recompense: { fr: "2 points de talents passifs d'ensemble d'armes", en: "2 weapon set passive points" },
    essentiel: { fr: "Presque tout est annoncé. Laissez-le frapper, esquivez, répondez.", en: "Almost everything is telegraphed. Let it swing, dodge, answer." },
    dangers: [
      { attaque: { fr: "Cloche abattue au sol", en: "Overhead bell slam" }, parade: { fr: "L'onde part en ligne. Un pas de côté suffit.", en: "The shockwave runs in a line. One sidestep is enough." } },
      { attaque: { fr: "Série de coups au sol, enragé", en: "Enraged flurry of slams" }, parade: { fr: "Il rugit avant. Reculez et attendez la fin.", en: "It roars first. Back off and wait it out." } },
      { attaque: { fr: "Double moulinet de cloche", en: "Double bell swing" }, parade: { fr: "Il avance en tournant : ne restez pas devant.", en: "It moves forward as it spins: don't stay in front." } },
    ],
    video: { episode: 2, debut: "8:58" }, chezJobwow: { fr: "Battu du premier coup. La mort est venue juste après (10:14).", en: "Beaten on the first try. Death came right after (10:14)." },
  },
  {
    slug: "king-in-the-mists", nom: "The King in the Mists", zone: "Freythorn", obligatoire: false, degats: { fr: "Physiques et chaos", en: "Physical and chaos" },
    recompense: { fr: "+30 d'Esprit et une gemme d'Esprit brute", en: "+30 Spirit and an Uncut Spirit Gem" },
    essentiel: { fr: "Cercle rouge, on ne bouge plus. Cercle violet, on ne s'arrête plus.", en: "Red circle, stand still. Purple circle, keep moving." },
    dangers: [
      { attaque: { fr: "Rituel rouge", en: "Red ritual" }, parade: { fr: "Bouger vous étourdit. Une esquive isolée passe, pas une course.", en: "Moving stuns you. A single dodge is fine, running isn't." } },
      { attaque: { fr: "Rituel violet", en: "Purple ritual" }, parade: { fr: "Rester sur place vous étourdit. Tournez autour de l'arène.", en: "Standing still stuns you. Circle the arena." } },
      { attaque: { fr: "Totem d'affliction", en: "Affliction totem" }, parade: { fr: "Plus il vit, plus il fait mal, et il a peu de vie. À tuer en premier.", en: "The longer it lives, the more it hurts, and it has little health. Kill it first." } },
      { attaque: { fr: "Nuées d'insectes, seconde phase", en: "Insect swarms, second phase" }, parade: { fr: "Elles infligent du chaos tant que vous restez dedans.", en: "They deal chaos damage for as long as you stand in them." } },
    ],
    video: { episode: 3, debut: "1:44" }, chezJobwow: { fr: "Une défaite, puis la revanche à 3:04.", en: "A defeat, then the rematch at 3:04." },
  },
  {
    slug: "the-executioner", nom: "The Executioner", zone: "Ogham Village", obligatoire: true, degats: PHYS_FEU,
    essentiel: { fr: "Les soldats n'arrêtent pas d'arriver. Videz l'arène entre deux coups de hache.", en: "Soldiers never stop coming. Clear the arena between two axe swings." },
    dangers: [
      { attaque: { fr: "Hache qui rougeoie", en: "Axe glowing red" }, parade: { fr: "Le coup explose. Éloignez-vous franchement, un pas ne suffit pas.", en: "The slam explodes. Get well clear, one step won't do." } },
      { attaque: { fr: "Guillotine", en: "Guillotine" }, parade: { fr: "Il tire sa hache comme un levier, la lame tombe sur vous. Esquivez à ce moment-là.", en: "He pulls his axe like a lever and the blade drops on you. Dodge right then." } },
      { attaque: { fr: "Saut, demi-tour, second coup", en: "Leap, turn, second slam" }, parade: { fr: "Ne fêtez pas la première esquive : il se retourne et recommence.", en: "Don't celebrate the first dodge: he turns round and does it again." } },
    ],
    video: { episode: 3, debut: "5:53" }, chezJobwow: { fr: "Juste après Ogham Village et Yseld (5:00).", en: "Right after Ogham Village and Yseld (5:00)." },
  },
  {
    slug: "count-geonor", nom: "Count Geonor", zone: "Ogham Manor", obligatoire: true, degats: PHYS_FROID,
    recompense: { fr: "L'accès à l'acte 2", en: "Access to Act 2" },
    essentiel: { fr: "Deux combats d'affilée : le comte et son épée, puis le loup. Gardez des fioles pour le second.", en: "Two fights in a row: the count with his sword, then the wolf. Keep flasks for the second." },
    dangers: [
      { attaque: { fr: "Deux murs de givre en cône", en: "Two frost walls in a cone" }, parade: { fr: "Un grand coup les brise juste après. Roulez à travers le mur.", en: "A heavy slam shatters them right after. Roll through the wall." } },
      { attaque: { fr: "Brouillard, puis bond", en: "Fog, then a leap" }, parade: { fr: "Il disparaît et revient en sautant. Bougez sans vous arrêter tant que vous ne le voyez pas.", en: "He vanishes and comes back leaping. Keep moving until you can see him." } },
      { attaque: { fr: "Morsure bondissante du loup", en: "The wolf's lunging bite" }, parade: { fr: "Il garde ses coups d'épée et y ajoute des charges. Esquivez sur le côté.", en: "He keeps his sword swings and adds lunges. Dodge sideways." } },
    ],
    video: { episode: 3, debut: "9:06" }, chezJobwow: { fr: "Combat complet. Le loup, Geonor the Putrid Wolf, arrive à 9:50.", en: "The full fight. The wolf, Geonor the Putrid Wolf, shows up at 9:50." },
  },
];

export interface EtapePoe2 { id: number; nom: string; zone: string; boss?: string; gain?: Bilingue; facultatif?: boolean }

/** Acte 1 dans l'ordre de la route. */
export const ACTE_1_POE2: EtapePoe2[] = [
  { id: 1, nom: "Beira of the Rotten Pack", zone: "Clearfell", boss: "beira-of-the-rotten-pack", facultatif: true, gain: { fr: "+10 % de résistance au froid", en: "+10% cold resistance" } },
  { id: 2, nom: "The Devourer", zone: "Mud Burrow", facultatif: true },
  { id: 3, nom: "The Brambleghast", zone: "The Grelwood", facultatif: true },
  { id: 4, nom: "The Rust King", zone: "The Red Vale", boss: "rust-king" },
  { id: 5, nom: "The Rotten Druid", zone: "The Grim Tangle", facultatif: true },
  { id: 6, nom: "Asinia", zone: "Tomb of the Consort", boss: "asinia" },
  { id: 7, nom: "Draven", zone: "Mausoleum of the Praetor", boss: "draven" },
  { id: 8, nom: "Lachlann", zone: "Cemetery of the Eternals", boss: "lachlann" },
  { id: 9, nom: "The Crowbell", zone: "Hunting Grounds", boss: "the-crowbell", facultatif: true, gain: { fr: "2 points de talents d'armes", en: "2 weapon set points" } },
  { id: 10, nom: "The King in the Mists", zone: "Freythorn", boss: "king-in-the-mists", facultatif: true, gain: { fr: "+30 d'Esprit", en: "+30 Spirit" } },
  { id: 11, nom: "Una's Lute", zone: "Ogham Farmlands", facultatif: true, gain: { fr: "2 points de talents d'armes", en: "2 weapon set points" } },
  { id: 12, nom: "The Executioner", zone: "Ogham Village", boss: "the-executioner" },
  { id: 13, nom: "Candlemass", zone: "Ogham Manor", facultatif: true, gain: { fr: "+20 points de vie", en: "+20 maximum life" } },
  { id: 14, nom: "Count Geonor", zone: "Ogham Manor", boss: "count-geonor" },
];

export const bossPoe2 = (slug: string): BossPoe2 | undefined => BOSS_POE2.find((b) => b.slug === slug);

/** « 6:08 » → 368. */
export const secondes = (t: string): number => t.split(":").reduce((s, x) => s * 60 + Number(x), 0);
export const lienPassage = (b: BossPoe2): string => `https://www.youtube.com/watch?v=${EPISODES_POE2[b.video.episode - 1].id}&t=${secondes(b.video.debut)}s`;
