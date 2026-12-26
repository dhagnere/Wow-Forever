# TaverneRoutes

**1.5.2** : routes TaverneTrace 1.5 : les étapes d'objectif portent les endroits relevés en jeu (`spots` : corps
fouillés, plantes et coffres, objets cliqués) ; la flèche et Shortest Path vont au plus proche, avant Questie et la
base. Les étapes « prendre » et « rendre » sont placées sur le PNJ lui-même.

**1.5.1** : étapes d'un seul objectif, produites par TaverneTrace 1.3 : `{ complete = { q }, obj = 2, kill = { … } }`
(« Tuer 10 × … ») ou `loot = …` (« Récolter 6 × … »). L'étape est finie dès que cet objectif l'est ; la fenêtre
n'affiche que sa ligne, et la flèche ne vise que ses secteurs.

**1.5.0** : objectifs plus précis. Chaque objectif a ses **secteurs** au lieu d'un point unique par quête : là où
vivent les monstres à tuer, ceux qui lâchent l'objet à rapporter (pesés par leur chance de butin), les coffres et
les plantes qui le contiennent. Les objectifs finis au journal sont écartés ; la flèche part du secteur où le guide
place l'étape, puis passe au secteur restant le plus proche (sans sauter de l'un à l'autre). Source : **Questie en jeu**
(QuestieDB : apparitions de Forever, corrections de Questie comprises), sinon `SecteursData_Forever.lua` (1 194 quêtes).
Avec **Shortest Path Forever**, l'arrêt « objectif » porte le rayon du secteur visé et tous les secteurs utiles :
arrivé dans l'un d'eux, ses indications s'effacent pour laisser chasser ; les arrêts « prendre » et « rendre »
nomment le PNJ (mis en évidence). Un trajet effacé par le joueur n'est pas renvoyé avant l'étape suivante, même si
le secteur change. L'anneau d'objectif de la carte se pose sur le secteur visé, à sa taille. `/tr secteurs` : sources
et secteurs de l'étape (on, off).

**1.4.6** : une étape d'objectifs porte le nom de sa quête en titre (dans la fenêtre et sur la flèche) au lieu de « Objectifs à faire » ; deux quêtes : « Quête A · Quête B » ; trois et plus : « Quête A (+2) ».

**1.4.5** : correctifs. Les liens d'objets des métiers redeviennent cliquables (le lien était perdu, seul le nom entre crochets s'affichait). Le rapport d'erreur note la race et la classe du jeu (et non plus leur nom traduit). La collecte garde le rang des sorts et l'identifiant des sorts du grimoire.

**1.4.4** : page Talents refaite (version A « spé en vedette ») : modèles en pastilles avec leur badge, arbre de la spé
en grand (paliers 0, 5, 10… et rangs placés/prévus), niveau et prochains points à droite, les deux autres arbres en
petit, « Pourquoi ce modèle » repliable, bouton « Importer un code » ; filet aux couleurs de la classe. Le panneau
ajouté à la fenêtre des talents du jeu suit la même allure (modèle et spé, prochains points en lignes, le premier en or).
Mêmes fonctions qu'avant, pour toutes les classes et spés.

**1.4.3** : avec Shortest Path Forever, seuls ses repères s'affichent : la flèche, l'étoile de la carte et de la
minimap, les numéros des étapes suivantes et la balise dans le monde de TaverneRoutes s'effacent (la flèche reste
active, invisible, pour valider les étapes « aller à »). Sous la flèche de Shortest Path : les objectifs en cours
(lus dans le journal), ou « Prendre : … » / « Rendre : … », ou la consigne de l'étape. `/tr chemin reperes` (ou
Réglages › Guidage) garde aussi les repères de TaverneRoutes. Sans Shortest Path, rien ne change.

**1.4.2** : onglets de la fenêtre du guide en pastilles (version B), dans une piste discrète sous l'en-tête.

**1.4.1** : onglets en haut de la fenêtre du guide (Guide · Quêtes · Métiers, sous l'en-tête) et du panneau central ;
page Réglages rangée par thème (Jeu et quêtes, Guidage, Fenêtres, Groupe et sécurité, Confort, Apparence,
Dimensions, Langue), mêmes interrupteurs et même effet ; page Aide rangée par thème (`/tr aide` plantait : la page
n'existait plus).

Guide de leveling pas à pas pour WoW Classic : Classic Era / Hardcore (interfaces 11500 à 11510) et WoW Forever (interface 16001).

## Flèche TomTom

Si TomTom est installé, TaverneRoutes lui confie la navigation : un waypoint est posé sur l'objectif
de l'étape (titre = objectif/action, PNJ ou zone), TomTom affiche sa flèche et son suivi, et la flèche
interne devient invisible (elle continue de valider les étapes « aller à »). `/tr fleche interne` revient
à la flèche de TaverneRoutes, `/tr fleche tomtom` repasse à TomTom. Les images et boutons de monstres de la barre d'action ont été retirés : il ne reste qu'un bouton de ciblage en losange.

## Objectifs sous la flèche TomTom

Quand TomTom guide l'étape, un panneau **OBJECTIFS** s'affiche juste sous sa flèche : quêtes à prendre,
à faire et à rendre de l'étape, avec l'avancement (`3/10`), les sous-objectifs (jusqu'à 5 lignes) et les
barres de progression. Il se met à jour avec le journal de quêtes et disparaît si TomTom n'est pas utilisé
ou si l'étape n'a pas d'objectif.

## Habillage

L'interface suit l'enseigne de La Taverne Éternelle : verre noir translucide, filets et losanges ambre,
typographie d'enseigne (Morpheus), sommaire à chiffres romains, ornements et sceau. Le logo sert d'icône
de l'addon, de bouton de minicarte et d'emblème du panneau. L'ancien habillage « journal » n'est plus utilisé.

## Mode Hardcore ou normal

Le mode est détecté sur le serveur (serveur Hardcore ou non) ; `/tr mode normal`, `/tr mode hardcore` ou la case
« Mode Hardcore » des options le forcent, `/tr mode auto` revient à la détection.

| | Hardcore | Normal |
|---|---|---|
| Quêtes de groupe (élites, Vieux Troubloeil…) | 3 joueurs dont un tank ou un soigneur | dès le duo |
| Escortes risquées (Torek) | retirées | proposées |
| Zones de récolte proposées | jusqu'à 2 niveaux au-dessus de toi | jusqu'à 6 niveaux au-dessus |
| Alertes de danger | activées | coupées (`/tr alerts` pour les remettre) |

## WoW Forever

**0.24** : guide de départ des **Éolides (Skyborne)** sur l'Île de Zéphras, un par faction (Ordre suprême pour
l'Alliance, Sculpte-vents pour la Horde), du niveau 1 à la sortie de l'île, puis relais vers la Marche de l'Ouest ou
les Tarides. Environ 230 quêtes propres à Forever ajoutées aux guides (Comté du Nord, Elwynn, Dun Morogh, Teldrassil,
Sombrivage, Durotar, Mulgore, Tirisfal, Pins-Argentés, Tarides, Paluns, cratère de Dalaran, Mille pointes, Désolace,
Arathi…), et les quêtes de classe des nouvelles combinaisons : chasseur humain, chaman nain, prêtre gnome, mage orc,
démoniste troll, paladin mort-vivant. Données de la bêta (Questie, 2 novembre 2026) : à confirmer après la sortie.
Entre 40 et 60, les nouvelles quêtes n'ont pas encore de donneur dans les données : routes de Classic Era.

Le même dossier `TaverneRoutes` marche sur les deux versions : le jeu choisit tout seul `TaverneRoutes.toc` (Classic Era)
ou `TaverneRoutes_Forever.toc` (WoW Forever). La version Forever charge ses propres données (`Data_Forever.lua`,
`ProfData_Forever.lua`, guides dans `GuidesForever/`), générées depuis la base Questie de WoW Forever : quêtes
ajoutées ou modifiées, PNJ déplacés, nouveaux prérequis. Le message de connexion affiche « (Forever) ».

Changements de route déjà pris en compte :
- Teldrassil : la suite de « Le cristal de lune » passe par les nouvelles quêtes 98392 et 98398 avant Aubeclaire.
- Les Carmines (en groupe) : Tharil'zun et Magie des Ténèbres demandent désormais « Blocus Blackrock » (98387) ;
  la route Forever fait Blocus Blackrock à la place (armes et provisions au camp Blackrock du sud-est).
- Dun Morogh : nouvelle chaîne de Senir Barbe-Blanche (98322, 98319, 98323) près de Kharanos, intégrée.
- Camping, dans chaque village de départ (Comté-de-l'Or, Kharanos, Dolanaar, Tranchecolline, Brill) : « The Great
  Outdoors » (s'asseoir au feu de camp) puis « Camping 101 : Cooking » (la cuisine apprise gratuitement), placés
  avant l'entrée dans l'auberge pour éviter les allers-retours. Mulgore : PNJ du feu de camp pas encore positionné.

Métiers sur Forever (fenêtre Métiers) :
- quête « Camping 101 » de chacun de tes métiers (XP + objet de camp), avec « The Great Outdoors » d'abord si besoin,
  et la flèche vers le bon PNJ au clic ;
- objet de camp au niveau 20 du métier ; Kit de feu de camp et bonus d'XP de la nourriture pour la cuisine ;
- points de récolte et maîtres issus des données Forever ;
- parcours de fabrication propres à Forever pour les 8 métiers d'artisanat (alchimie, forge, enchantement,
  ingénierie, travail du cuir, couture, secourisme, cuisine), d'après les guides testés sur la bêta
  (wow-professions.com/forever) : nouvelles recettes (Minor Arcane Elixir, Mote of Magic, Copper Rod…),
  potions de soin passées au secourisme, recettes de forge/cuir/couture grises ~25 points plus tôt ;
- au-delà de 225 (la bêta s'arrête au niveau 30), les étapes sont marquées « non testé » dans la fenêtre ;
  forge, cuir et couture 225-300 reprennent le parcours Classic en attendant mieux.

Pas encore couvert : la race Skyborne et les nouvelles zones. Un personnage Skyborne reçoit un message et peut
suivre une route de sa faction avec `/tr route`. Ces routes viendront après la sortie (4 novembre 2026), une fois
le contenu jouable. Les données viennent de la bêta : signale toute étape qui ne correspond pas au jeu.

## Langues (0.20)

TaverneRoutes est disponible en **français, anglais, allemand et espagnol** : interface, guides 1-60, alertes,
conseils de métiers et modèles de talents.

- La langue suit celle du client (enGB → anglais, esMX → espagnol ; les autres langues passent en anglais).
- Pour la forcer : panneau central, onglet Réglages, section Langue, ou `/tr langue auto|fr|en|de|es`
  (alias `language`, `lang`), puis recharger l'interface.
- Les noms du jeu (quêtes, PNJ, objets, zones, talents) sont les noms officiels de chaque langue, tirés des données de
  Questie et des fichiers du jeu ; les textes des guides ont été traduits à partir du français.
- Seule la langue choisie est chargée en mémoire.
- Commandes : les mots-clés anglais marchent partout (`/tr professions`, `/tr group`, `/tr settings`, `/tr help`…).

## Raccourci par la mort (mode normal)

Option désactivée par défaut (`/tr mort` ou Réglages > « Raccourci par la mort »), **jamais proposée en Hardcore**.
Quand la destination de l'étape est à plus de 600 m et que le cimetière où tu réapparaîtrais en est bien plus près
(gain d'au moins 800 m et de la moitié du trajet), le guide affiche un bandeau : mourir, libérer ton esprit,
ressusciter auprès du gardien des âmes. Il indique le Mal de la résurrection selon ton niveau (aucun jusqu'au 10,
1 min par niveau au-delà, 10 min dès le 20) : on peut rendre ses quêtes pendant ce temps.
Cimetières : positions des gardiens des âmes de la base Questie (84 cimetières, 43 zones).

Les routes contiennent aussi des étapes **« Meurs ici »** (11 sur la route 1-60) aux endroits où le cimetière où l'on
réapparaît est juste à côté de l'étape suivante. Elles n'apparaissent que si l'option est activée, en mode normal, et
selon le niveau : toujours jusqu'au 10, gain d'au moins 1200 m de 11 à 19, 1500 m dès le 20. Elles se passent toutes
seules si, d'où tu es, tu ne réapparaîtrais pas à ce cimetière.

## Signaler un bug ou une idée

Bouton « Signaler un bug » en bas du panneau central, ou `/tr bug` (`/tr idee` pour une suggestion). WoW interdit
aux addons tout accès à Internet : la fenêtre prépare un message complet (description + version, langue, race,
classe, niveau, mode, guide, étape, position) à copier et à coller sur la page de contact du site de La Taverne Éternelle.

## Comparaison d'équipement (0.22)

Activée par défaut (Réglages > « Comparer l'équipement », ou `/tr equipement`). Les poids de statistiques viennent du
modèle de talents choisi (onglet Talents, ligne « Équipement : Force > Agilité > … »), sinon de l'arbre où tu as le
plus de points, sinon de ta classe.

- **Récompenses de quête** : avec les quêtes automatiques et « Choisir la meilleure récompense », l'addon prend la
  meilleure amélioration pour toi, sinon l'objet qui se revend le plus cher (`/tr recompense` pour couper). En rendu
  manuel, il encadre la meilleure récompense et l'annonce dans le chat.
- **Fenêtre « Équiper ? »** : quand un objet de tes sacs est meilleur que ce que tu portes (+x %), avec les boutons
  Équiper / Ignorer. En combat, elle attend la fin du combat.
- **Infobulle** : ligne « TaverneRoutes : +x % pour <ton modèle> » sur les objets meilleurs.
- Gère ce que ta classe peut porter (mailles et plaques au 40, armes par classe), arme à deux mains contre arme +
  main gauche, ambidextrie, anneaux (comparés au moins bon des deux), niveau requis. Les bijoux ne sont pas comparés
  (effets « Utiliser »).
- Calcul simplifié (somme pondérée des statistiques principales, armure, DPS de l'arme) : fait pour le leveling.

## Meilleurs objets (0.23)

Onglet **Équipement** du panneau central : pour chaque emplacement, les 3 meilleurs objets (BiS 1, 2, 3) au niveau
choisi (‹ › ou « Mon niveau »), selon ta classe, ta race, ta faction et ton modèle de talents.

- Sources : récompenses de quête (filtrées par faction, race et classe), butin des donjons (hors raids) et des PNJ
  nommés avec le taux de chance, marchands. Objets JcJ, de réputation, de métier et d'événements exclus.
- Interrupteurs « Donjons » et « Quêtes de groupe » pour les retirer.
- Coche verte : objet déjà dans tes sacs ou porté. Clic sur un objet : la source dans le chat et la flèche vers le
  donneur de quête, le PNJ ou l'entrée du donjon. Infobulle : l'objet et sa source.
- Arme à deux mains ou arme + main gauche : la meilleure combinaison est choisie.
- Données : base VMaNGOS (objets, quêtes, butin, marchands), Questie (factions et positions), fichiers du jeu
  (effets « Équipé : »). Sur WoW Forever, listes de Classic Era en attendant les données de la sortie.

## Installation

Copier le dossier `TaverneRoutes` dans :
- `World of Warcraft/_classic_era_/Interface/AddOns/` (Classic Era / Hardcore) ;
- `World of Warcraft/_forever_/Interface/AddOns/` (WoW Forever).

Le dossier contient les deux `.toc` : le jeu choisit `TaverneRoutes.toc` (Classic Era) ou `TaverneRoutes_Forever.toc` (WoW Forever) selon la version du client.

## Commandes

| Commande | Effet |
|---|---|
| `/tr` | Aide |
| `/tr options` | Panneau de tous les réglages (aussi le bouton **O** de la fenêtre du guide) |
| `/tr metiers` | Afficher / masquer le suivi des métiers (bouton **M**) |
| `/tr metiers add <métier>` / `del <métier>` | Suivre ou retirer un métier (ex. `/tr metiers add minage`) |
| `/tr metiers auto` | Suivre les métiers détectés sur ton personnage |
| `/tr metiers conseil` | Métiers conseillés pour ta classe et ton rôle |
| `/tr show` / `/tr hide` | Afficher / masquer la fenêtre |
| `/tr next` / `/tr prev` | Passer l'étape / revenir en arrière |
| `/tr guides` | Ta route, puis les autres guides de ta faction (`/tr guides all` : toutes factions) |
| `/tr load <id>` | Charger un guide (il est gardé même s'il ne correspond pas à ta race) |
| `/tr mode [auto\|normal\|hardcore]` | Mode de jeu (auto : détecté sur le serveur) |
| `/tr detect` | Détecte ta race, ta classe et ton niveau et charge le bon guide à la bonne étape |
| `/tr reset` | Recommencer le guide actuel |
| `/tr auto` | Activer / désactiver les quêtes automatiques |
| `/tr lock` | Verrouiller les fenêtres |
| `/tr arrow` | Afficher / masquer la flèche |
| `/tr tracker` | Afficher / masquer le suivi des quêtes |
| `/tr stats` | Temps et XP par étape du guide actuel |
| `/tr share` | Partager à ton duo les quêtes qui lui manquent |
| `/tr autoshare` | Activer / désactiver le partage automatique |
| `/tr alerts` | Activer / désactiver les alertes de danger |
| `/tr watch` | Activer / désactiver la surveillance du duo |
| `/tr pins` | Afficher / masquer les repères carte et minimap |
| `/tr width 400` | Largeur de la fenêtre (260 à 700) |
| `/tr height 260` | Hauteur max de l'étape (au-delà, molette pour défiler) |
| `/tr fontsize 13` | Taille du texte du guide (10 à 20) |
| `/tr scale 0.9` | Taille du guide (0,5 à 2) |
| `/tr trackerscale 0.8` | Taille du suivi des quêtes |
| `/tr arrowscale 1.2` | Taille de la flèche |
| `/tr attach` | Coller / détacher le suivi des quêtes de la fenêtre du guide |
| `/tr trackerwidth 300` | Largeur du suivi quand il est détaché |
| `/tr resetlayout` | Tailles et positions par défaut |
| `/tr groupe` | Fenêtre du groupe : membres, race, classe, rôle, route commune |
| `/tr mate add <nom> <race> <classe> [rôle]` | Ajouter un coéquipier à la main (ex. `/tr mate add Thorgal nain paladin soigneur`) |
| `/tr mate del <nom>` / `/tr mate clear` | Retirer un coéquipier / tous |
| `/tr mate role <nom> <rôle>` | Rôle d'un membre : tank, soigneur ou dps |
| `/tr role <rôle>` | Ton rôle |
| `/tr route` / `/tr route <n>` / `/tr route auto` | Lister / choisir la route commune / revenir à celle de ta race |
| `/tr classsteps` | Afficher ou masquer les quêtes de classe des coéquipiers |
| `/tr groupquests` | Activer ou désactiver les quêtes de groupe |

**Taille des fenêtres** : la poignée en bas à droite du guide règle sa largeur et sa hauteur.
L'étape est limitée à cette hauteur : la **molette** fait défiler le reste (« (suite : molette) » s'affiche
quand il y a plus de texte). **Ctrl + molette** au-dessus du guide, du suivi ou de la flèche change la taille du texte.
`/tr lock` verrouille tout (la poignée disparaît).

Le suivi des quêtes est une fenêtre séparée : déplace-la avec un clic gauche maintenu et élargis-la avec
sa propre poignée. `/tr attach` la recolle sous le guide (elle suit alors ses déplacements et sa largeur).

Maintenir **Maj** en parlant à un PNJ désactive ponctuellement l'auto-accept / l'auto-rendu.
Par défaut, seules les quêtes présentes dans le guide sont prises automatiquement.

## Écrire un guide

Créer un fichier dans `Guides/`, l'ajouter au `.toc`, puis :

```lua
local _, PK = ...
PK:RegisterGuide({
    id = "mon-guide", name = "Ma zone (6-10)",
    faction = "Alliance", minLevel = 6, maxLevel = 10,
    map = 1429,             -- uiMapID par défaut des étapes
    next = "guide-suivant", -- chargé automatiquement à la fin
    quests = { [123] = "Nom de secours" },
    steps = {
        { accept = { 123 }, npc = "Nom du PNJ", at = { 42.1, 65.9 } },
        { complete = { 123 }, at = { 40.0, 70.0 }, danger = "Mob élite" },
        { turnin = { 123 }, npc = "Nom du PNJ", at = { 42.1, 65.9 } },
        { level = 8, text = "Farm jusqu'au niveau 8" },
        { at = { 30.0, 50.0 }, text = "Aller ici" },          -- validé à l'arrivée
        { text = "Acheter de l'eau", manual = true },        -- validé avec >
        { class = "WARRIOR", accept = { 1684 } },            -- réservé à une classe
        { needs = { 1823 }, turnin = { 1823 } },             -- seulement si 1823 est faite ou en cours
        { unless = { 2379 }, accept = { 2380 } },            -- masquée si 2379 est faite ou en cours
    },
})
```

Une étape est validée quand toutes ses conditions (`accept`, `complete`, `turnin`, `level`) sont remplies.

## Routes incluses (1-60, toutes races et classes)

**Détection automatique** : à la connexion, l'addon lit ta race, ta classe et ton niveau, charge le guide de ta route
à la bonne étape et l'annonce dans le chat. Un guide enregistré qui ne correspond pas à ta race est remplacé
(sauf s'il a été chargé à la main avec `/tr load`). `/tr detect` relance la détection à tout moment.
Si une quête demande un niveau que tu n'as pas encore, l'étape l'indique (« Niveau 10 requis (tu es 7) »).
Les guides s'enchaînent automatiquement.
`/tr guides` affiche ta route en premier ; `/tr load <id>` charge un guide précis.
Les étapes de classe ne s'affichent que pour la bonne classe (et la bonne race quand la quête l'exige).

### Alliance

| Race | Route |
|---|---|
| Humain | `alliance-northshire` Comté du Nord 1-6 → `alliance-elwynn` Elwynn 9-11 → `alliance-westfall` Marche de l'Ouest 11-17 → Carmines → Bois de la Pénombre |
| Nain, gnome | `alliance-coldridge` Froidecrête 1-6 → `alliance-dunmorogh` Dun Morogh 6-12 → `alliance-lochmodan` Loch Modan 12-18 → Carmines → Bois de la Pénombre |
| Humain, nain, gnome (commun) | `alliance-redridge` Carmines 17-25 → `alliance-duskwood-1` 24-27 → `alliance-duskwood-2` 26-30 |
| Elfe de la nuit | `alliance-teldrassil` Teldrassil 1-11 → `alliance-darkshore` Sombrivage 11-20 → `alliance-ashenvale` Orneval 20-25 → `alliance-kalimdor-2630` Orneval est 25-30 |

### Horde

| Race | Route |
|---|---|
| Orc, troll | `horde-durotar` Durotar 1-12 → `horde-barrens` Tarides 12-20 → suite commune |
| Tauren | `horde-mulgore` Mulgore 1-12 → `horde-barrens` Tarides 12-20 → suite commune |
| Mort-vivant | `horde-tirisfal` Tirisfal 1-12 → `horde-silverpine` Pins-Argentés 12-20 (zeppelin vers Orgrimmar) → suite commune |
| Suite commune 20-30 | `horde-2030-a` Croisée et Serres-Rocheuses → `-b` Tarides du sud → `-c` Orneval → `-d` Val calciné → `-e` Hautebrande → `-f` Mille pointes, entraînement aux Pitons-du-Tonnerre |

### Suite 30-60 (commune à chaque faction)

Les routes 1-30 enchaînent automatiquement sur la suite de leur faction ; un personnage déjà haut niveau est placé
directement dans le bon guide.

| Faction | Route |
|---|---|
| Alliance | Paluns 30-32 → Arathi et Hautebrande 31-34 → Hurlevent et Strangleronce nord 33-37 → Ratchet et Âprefange 36-38 → Strangleronce sud 37-39 → Alterac, Arathi et monture 38-40 → Hurlevent et Baie-du-Butin 40-42 → Tanaris 41-43 → Féralas 43-45 → Darnassus et Hinterlands 44-46 → Terres ingrates et Gorge des Vents brûlants 45-47 → Féralas et Tanaris 47-50 → Un'Goro 50-52 → Gangrebois 52-54 → Berceau-de-l'Hiver 54-56 → Steppes ardentes 56-57 → Maleterres de l'Ouest 56-58 → Maleterres de l'Est 58-60 |
| Horde | Mille pointes 30-31 → Désolace 31-33 → Hautebrande et Alterac 33-34 → Strangleronce 34-36 → Arathi et Baie-du-Butin 36-38 → Âprefange et monture 38-40 → Marais des Chagrins et Strangleronce 40-43 → Brackenwall et Féralas 43-45 → Tanaris 44-46 → Féralas ouest et Tanaris sud 46-48 → Azshara, Terres foudroyées et Hinterlands 48-50 → Un'Goro 50-52 → Gangrebois 52-53 → Berceau-de-l'Hiver 53-55 → Maleterres de l'Ouest 55-57 → Maleterres de l'Est 57-59 → Silithus 59-60 |

- Monture au 40 chez le maître de monte de ta race ; quêtes de classe (posture berserker, totem d'eau, palefroi
  du démoniste…) et maîtres de classe en ville sur le trajet.
- Quêtes élites de groupe (Kurzen, Jintha'alor, Gammerita, draconiens des Steppes…) marquées « groupe » :
  visibles dès le duo en mode normal, à 3 avec tank ou soigneur en Hardcore. Pas de donjons.
- Farm imposé mesuré sur la route complète : 4 à 12 % de l'XP selon la tranche (le reste vient des quêtes et des
  monstres tués en route).

### Optimisation XP / temps

- Dans chaque village, les étapes sont regroupées par PNJ : tout ce qui se fait dehors, puis tout ce qui se fait
  dedans, sans revenir voir un PNJ qu'on vient de quitter (dans la limite de l'ordre obligatoire des quêtes).
- Chaque quête a été évaluée en XP par minute : l'XP qu'elle rapporte contre le temps passé hors combat
  (trajets, arrêts aux PNJ, exploration, ramassage). Celles qui rapportent moins que de tuer des monstres de ton
  niveau pendant ce temps sont retirées, ainsi que les escortes longues et risquées. Les quêtes de zone de départ
  et les vols gratuits sont gardés.

### Quêtes de classe

Les quêtes de classe faisables sur la route sont incluses (postures, familiers, marcheur du Vide et succube,
totems, forme d'ours et forme aquatique, poisons, Rédemption, prières raciales…). Celles qui imposent un donjon,
un élite ou un très long détour sont exclues. Une étape qui continue une quête prise sur une autre route
ne s'affiche que si tu as cette quête.

### Hardcore

Les escortes risquées, élites et quêtes de donjon sont exclues ou marquées **[DANGER]** ; quelques quêtes
risquées restent optionnelles (passe-les avec `>`).

## Interface (0.17)

Un style plat et sombre, le même pour toutes les fenêtres, police Arial Narrow (plus lisible et compacte ;
`/tr font` ou Réglages pour revenir à la police classique).

**La fenêtre du guide**, de haut en bas :
1. l'en-tête : zone et tranche de niveaux, une fine barre de progression du guide, et les boutons
   `–` (mode compact), `<` `>` (étapes) et le bouton menu à trois traits (clic droit : réglages) ;
2. « Étape 11 / 49 » et des pastilles : mode **Hardcore** / **Normal**, **Duo** / **Groupe 3** ;
3. **la carte d'action** : icône, consigne en grand (couleur selon le type : prendre/rendre, combat, trajet),
   zone, coordonnées et distance ; un clic ramène la flèche à l'étape si elle suivait autre chose ;
4. la note de l'étape, puis **les alertes en bandeaux colorés** (danger, niveau requis, objectifs pas finis,
   quête de groupe, pierre de foyer) ;
5. **QUÊTES** : une ligne par quête avec son état (À prendre, À rendre, Finie…) ou son décompte,
   une barre d'avancement, les objectifs et sur quels monstres ; un clic met la flèche dessus ;
6. **ENSUITE** : les trois étapes suivantes, et « Sur le chemin » ;
7. en bas : prévision de fin de guide, groupe, et la barre d'XP (repos en bleu clair).

**Mode compact** (`–` ou `/tr compact`) : seulement l'en-tête, la carte d'action et un danger éventuel.

**Le menu** (trois traits, bouton de la minimap ou `/tr menu`) regroupe tout dans un panneau à onglets
placés en haut du panneau (la barre latérale a disparu : les pages prennent toute la largeur), dans cet ordre :
- **Parcours** : guide en cours et avancement, détecter / recommencer / passer, mode de jeu (Automatique,
  Normal, Hardcore), ta route complète (clic pour charger un guide) ou tous les guides de ta faction ;
- **Équipement** : les meilleurs objets par emplacement ;
- **Enregistrer** : les routes de TaverneTrace (démarrer / arrêter, charger dans TaverneRoutes, exporter) ;
- **Talents** : modèles et points ;
- **Groupe** : membres (nom, race, classe, rôle, cliquer pour changer), ajouter un coéquipier,
  route commune, quêtes de groupe, quêtes de classe des coéquipiers, partage, surveillance ;
- **Métiers** : afficher la fenêtre Métiers, choisir les métiers suivis, détection automatique,
  métiers conseillés pour ta classe (bouton « Suivre ») ;
- **Réglages** : rangés par thème, dans cet ordre : Jeu et quêtes (mode Hardcore, quêtes automatiques, récompense,
  comparaison d'objets, donjons, quêtes proches), Guidage (flèche, vrais chemins, balise, repères, boutons d'action,
  voyage par la mort), Fenêtres (onglets, suivi, fond du suivi, métiers, verrouillage, minicarte, police), Groupe et
  sécurité (alertes, surveillance, partage, quêtes de classe et de groupe, ton rôle), Confort, Apparence, Dimensions
  (tailles, opacité, tailles par défaut), Langue ;
- **Aide** : toutes les commandes, rangées par thème dans l'ordre où l'on s'en sert (Bien démarrer, Suivre le guide,
  Se repérer, Quêtes et suivi, Ton personnage, Groupe et donjons, Sécurité, Affichage, Aide et données) ;
  `/tr aide` ouvre cette page, `/tr aide chat` écrit la même liste dans la discussion, `/tr` seul donne l'essentiel ;
- **Admin** : protégé par mot de passe, export de chaque route pour le site et vérification des bases.

Le pied du menu affiche **www.taverne-eternelle.fr** : un clic sélectionne l'adresse pour la copier
(WoW n'ouvre pas de navigateur). `/tr site` fait la même chose.

## Admin et export pour le site

`/tr admin` ou l'onglet **Admin** : mot de passe par défaut **taverne** (à changer dans l'onglet).

- **Export des routes pour le site** : clique une route pour obtenir son code Lua complet, ou
  « Exporter tout » pour l'ensemble des guides. Un clic droit sur une route affiche son résumé dans le chat.
  Le code se colle dans l'import du site.
- **Bases de données** : version de Questie détectée, version des données de l'addon, date des données.
  « Vérifier les bases » signale en orange ce qui doit être mis à jour. Les bases sont régénérées
  hors jeu (scripts) puis l'addon est réinstallé : un addon ne peut ni télécharger ni modifier les
  fichiers de Questie.
- **Mot de passe** : saisir un nouveau mot de passe (3 caractères minimum), « Enregistrer ».
  « Garder ouvert sur ce PC » (ou `/tr admin ouvert`), une fois l'onglet déverrouillé, évite de retaper le mot de
  passe : le réglage reste dans la sauvegarde du joueur, l'addon garde sa protection.
  `/tr admin verrouiller` referme l'accès et efface ce réglage. La protection empêche l'accès accidentel : un addon
  ne peut pas garantir un secret contre quelqu'un qui lit les fichiers du jeu.

**Bouton de la minimap** : clic = afficher / masquer le guide, clic droit = menu, glisser pour le déplacer
(`/tr minimap` pour le masquer). À la première connexion, une carte de bienvenue explique l'essentiel.

## Talents

Onglet **Talents** du menu (ou `/tr talents`) : pour chaque classe, 3 modèles — le conseillé pour monter de niveau,
une alternative (autre style, soigneur ou tank) et le modèle de raid au niveau 60 — avec un résumé, les avantages,
les inconvénients et comment le jouer. Les mini-arbres montrent où vont les points au niveau choisi (`<` `>` ou
« Mon niveau »), le prochain talent est encadré en or, et la liste « Prochains points » donne la suite niveau par niveau.

- **Rappel dans le guide** : un bandeau « point de talent à placer : X (arbre, rang n/max) » dès qu'un point est libre,
  et un message au passage de niveau.
- **Fenêtre des talents du jeu** (touche N) : le prochain talent est encadré, le modèle est affiché à côté avec
  les 6 prochains points et un bouton « Apprendre ce point ».
- Arbres tirés des fichiers du jeu (positions, rangs, prérequis, noms français). Chaque modèle est vérifié
  automatiquement (51 points, paliers, rangs, prérequis). La source de l'ordre des points est indiquée sous chaque modèle.
- **WoW Forever** : les arbres y ont été entièrement refaits ; les modèles arriveront après la sortie.

## Guidage

Chaque étape est écrite comme une consigne :
- **quoi faire** : « Va voir Garde Thomas : rends puis prends la suite », « Termine les objectifs suivants » ;
- **l'objectif de chaque quête prise**, en français ;
- **sur qui** : « Tuer : Rôdeur, Jeune ours des forêts », « Poussière d'or sur : Mineur kobold, Tunnelier kobold »,
  « Poignée d'avoine : à ramasser au sol (Sac d'avoine) », avec le décompte en direct ;
- **où** : PNJ, coordonnées et distance ;
- **ensuite** : à qui rendre une fois les objectifs finis ;
- **sur le chemin** : les autres quêtes en cours dont la zone est sur ton trajet (ou dans le même coin).

## Suivi des quêtes

Masqué par défaut (les étapes affichent déjà objectifs, cibles et « sur le chemin ») : `/tr tracker` ou Réglages l'affiche.
Même style que le guide ; fond visible au survol (ou toujours, au choix).

Sous la fenêtre du guide, la liste des quêtes en cours : décompte de chaque objectif, et pour chaque quête
l'étape où le guide la fait terminer ou rendre (« maintenant », « étape 34 (dans 5) », « plus tard » ou
« hors guide »). Un message dans le chat signale les quêtes dont les objectifs sont terminés.
`/tr tracker` l'affiche ou le masque.

## Reprise intelligente

Au premier lancement, l'addon lit l'historique de quêtes du personnage et place le joueur juste après
le bloc d'étapes déjà fait. Une quête oubliée en route est ignorée (`<` pour y revenir) ; une quête faite
très en avance ne fait pas sauter ce qui reste à faire avant. Un guide déjà terminé est passé directement.
PNJ, coordonnées des PNJ et noms français viennent de la base de quêtes Questie (Classic Era).
Les zones de combat (« Tue X ») sont des centres de zone approximatifs.

Les quêtes élites, donjons et pièges Hardcore sont soit exclues, soit marquées **[DANGER]**.
Optionnelles : Lardeur (Hogger) — passez-la avec `>` si vous n'êtes pas à l'aise.

## Suivi des métiers

Fenêtre à part (bouton **M**, `/tr metiers` ou case du panneau d'options), déplaçable : **-** la replie,
**x** la masque, un clic sur le nom d'un métier replie juste ce métier, et un clic droit le retire du suivi.

- **Détection** : les métiers de ton personnage et leur niveau sont lus automatiquement (Minage 47/75…).
  Tu peux aussi choisir les métiers à suivre (`/tr metiers add`). Sans métier, la fenêtre propose les
  métiers conseillés pour ta classe et ton rôle : un clic les ajoute (avec secourisme et cuisine).
- **Minage et herboristerie** : ce qu'il faut récolter dans ta tranche (« Cuivre jusqu'à 65 ») et les zones
  où il y en a le plus, calculées à partir des vraies positions des filons et des herbes. Priorité à la zone
  où tu es, puis aux zones de ta route. Seules les zones de ta faction (ou contestées) et pas plus de 2 niveaux
  au-dessus de toi sont proposées. Un clic sur une zone y envoie la flèche ; **clic droit sur la flèche** pour
  revenir à l'étape du guide. Rappels de fonte pour le minage.
- **Dépeçage et pêche** : niveau des bêtes à dépecer et zones conseillées ; zones de pêche par tranche.
- **Artisanat** (alchimie, forge, enchantement, ingénierie, cuir, couture, cuisine, secourisme) : quoi
  fabriquer et combien jusqu'à quelle compétence, les composants avec ce que tu as dans tes sacs et ta banque
  (vert si tu as tout), la recette à acheter et où, une alternative, et l'étape suivante. Parcours 1-300.
- **Paliers** : à l'approche du plafond (75, 150, 225), le maître le plus proche qui enseigne le rang suivant,
  ou le niveau qu'il te faut. Pour cuisine, secourisme et pêche, le livre ou la quête d'Expert et d'Artisan.

## Groupe (jusqu'à 5 joueurs)

- **Composition** : les membres du groupe sont détectés automatiquement (race, classe, niveau), même sans
  l'addon. Tu peux aussi ajouter des coéquipiers à la main (5 joueurs maximum, toi compris) pour préparer une
  session, dans la fenêtre `/tr groupe` (clique sur la race, la classe ou le rôle pour changer) ou avec `/tr mate`.
- **Rôles** : tank, soigneur ou DPS (par défaut : guerrier tank, prêtre soigneur, les autres DPS). Avec l'addon,
  chacun envoie son rôle aux autres. Le rôle change la récompense de quête conseillée (endurance et bouclier
  pour un tank, intelligence et esprit pour un soigneur) et les alertes de portée de soin ne vont qu'aux soigneurs.
- **Route commune** : si les races n'ont pas la même zone de départ, l'addon le signale et tu choisis la route
  (`/tr route` ou bouton « Changer » de la fenêtre). Tout le monde suit alors la même chaîne de guides ;
  `/tr route auto` revient à la route de ta race. Sur la route d'une autre race, tes propres quêtes de classe
  propres à ta race ne sont pas proposées.
- **Quêtes de classe des coéquipiers** : masquées par défaut, chacun suit ses propres quêtes de classe. Si tu veux les voir (« Pour Thorgal (paladin) :
  accompagne-le »), coche la case dans les options ou tape `/tr classsteps`.
- **Quêtes de groupe** : à 3 joueurs ou plus avec au moins un tank ou un soigneur, des quêtes élites retirées
  en duo reviennent : Vieux Troubloeil (Marche de l'Ouest), Tharil'zun et Magie des Ténèbres (Carmines),
  La lignée Rougefurie (Serres-Rocheuses).

## Duo

Si les deux joueurs ont l'addon et sont groupés :
- chacun voit l'étape de l'autre (même étape / X étapes devant / derrière) ;
- une quête du guide prise par l'un est partagée automatiquement à l'autre s'il ne l'a pas,
  et le suivi signale « duo : manquante » ;
- alerte quand le partenaire passe sous 35 % de vie, ou sort de la portée de soin en combat.

## Pierre de foyer

Chaque route lie la pierre aux bons relais (par exemple Comté-de-l'Or, Comté-du-Lac puis Sombre-Comté pour les humains), et l'utilise aux moments où elle
évite le plus de course. Le temps de recharge (1 h) est affiché : si elle n'est pas prête, l'étape se valide
aussi en arrivant à pied.

## Prévision et chrono

- La fenêtre affiche le niveau prévu en fin de guide avec les quêtes restantes, et l'XP de monstres
  à prévoir pour atteindre l'objectif. L'XP réelle de chaque quête rendue est mémorisée et affine la prévision.
- Le temps et l'XP de chaque étape sont enregistrés (`/tr stats`). Envoie le fichier
  `WTF\Account\<compte>\<royaume>\<personnage>\SavedVariables\TaverneRoutes.lua` pour réoptimiser la route.

## Aides en jeu

- Infobulle des monstres : les quêtes en cours qu'ils font avancer, avec le décompte.
- Repère (losange ambre) de l'étape en cours sur la carte du monde et sur la minimap, anneau de zone d'objectif.
- Rappel d'entraînement à chaque niveau pair, avec la prochaine visite prévue ou le maître le plus proche.
- Récompense de quête conseillée (et mise en surbrillance) selon ta classe et ton équipement.

## Alertes Hardcore

Alerte à l'écran et sonore quand un élite ou un rare hostile apparaît à proximité, ou quand tu cibles
un monstre 3 niveaux ou plus au-dessus de toi. Active les plaques de nom ennemies (touche V) pour
que les alertes arrivent avant le contact.

## À vérifier en jeu

- Sens de rotation de la flèche.
- Auto-accept sur les PNJ à plusieurs quêtes.

## Noms des quêtes (1.5.3)

Une étape affiche toujours le nom de la quête quand une source le connaît : journal de quêtes, cache du jeu, guide suivi
et autres guides chargés, base de TaverneRoutes, Questie, quêtes de classe apprises par TaverneTrace. Chaque nom trouvé
est retenu pour le compte. Un nom encore inconnu (« Quête #1234 ») est demandé au jeu et remplacé dès qu'il arrive.
`/tr quetes` liste les quêtes des guides chargés qui n'ont toujours pas de nom.

## Conseils des routes (1.5.4)

Une remarque écrite en jeu pendant l'enregistrement d'une route (`/trace note` de TaverneTrace) s'affiche sous l'étape où
elle a été écrite : « Conseil de la route : le loup élite patrouille au nord ». Elle suit la route dans ses copies pour
les autres classes et races. `/tr notes non` masque ces conseils, `/tr notes oui` les rend.


## Détection automatique : routes jouées seulement (1.6.1)

À la connexion, TaverneRoutes ne choisit plus d'office que parmi les routes enregistrées en jeu avec TaverneTrace
(chapitres et copies adaptées à la classe et à la race compris) : la race doit être celle du personnage (un chapitre
réservé aux nains et gnomes n'est jamais donné à un humain), et la tranche de niveaux la plus proche du sien est
retenue. Le guide suivi est revérifié deux secondes après la connexion, une fois les routes de TaverneTrace
reproposées ; un guide choisi à la main (`/tr load`) est toujours respecté. Sans route jouée pour le personnage,
rien n'est chargé et l'addon le dit. `/tr routes toutes` rend l'ancienne détection (guides intégrés compris),
`/tr routes jouees` revient aux routes jouées.

## Habillage épuré et étapes détaillées (1.6.0)

- **Habillage « pro »**, par défaut : verre noir transparent, filets neutres, pastilles rondes à la place des losanges
  d'enseigne, police Inter (SIL Open Font License, `Media/Inter-Regular.ttf`, `Media/Inter-SemiBold.ttf`,
  licence dans `Media/OFL-Inter.txt`). `/tr habillage journal` ou `moderne` rend les anciens styles (après `/reload`) ;
  l'opacité se règle toujours dans les options. Une police absente retombe sur Arial Narrow. Les fichiers de police
  ajoutés ne sont vus qu'après un redémarrage complet du jeu.
- **Rendre et prendre séparés** : une ligne par quête, nommée comme dans l'onglet Quêtes (« Rendre : Menace
  intérieure », « Prendre : Kobolds au travail »), chacune avec son icône ; le PNJ passe sur la ligne du lieu
  (« Maréchal McBride · Forêt d'Elwynn 49, 42 · 42 m »). Une seule quête : « Rendre : … » ou « Prendre : … ».

## Icône de la classe jouée (1.5.6)

TaverneRoutes reconnaît la classe et la race du personnage à la connexion, et TaverneTrace lui fournit la route
adaptée (quêtes de classe ajoutées, quêtes réservées aux autres retirées). L'en-tête de la fenêtre montre l'icône de
cette classe à la place du losange. Un petit losange doré sur l'icône signale une route adaptée, enregistrée avec un
autre personnage ; le survol donne la classe, la race et le personnage d'origine de la route. `/tr icone non` la
masque, `/tr icone oui` la rend.

## Chapitres du guide de 1 à 60 (1.5.5)

Les routes enregistrées avec TaverneTrace 1.9 arrivent découpées en chapitres (« 12-14 Loch Modan (Nain/Gnome) »,
« 14-15 Marche de l'Ouest »), rangés en cinq tranches (1-20, 20-30, 30-40, 40-50, 50-60). La fenêtre l'affiche :

- le compteur donne l'étape, le chapitre et la tranche : « Étape 4 / 9 · chapitre 3/7 · tranche 1-20 » ;
- au début de chaque chapitre, son nom s'affiche en grand au milieu de l'écran pendant deux secondes, puis s'efface
  (`/tr titres non` pour le couper pendant une vidéo, `/tr titres oui` pour le rendre) ;
- sous la dernière étape d'un chapitre, une ligne dit où mène la suite : « Chapitre suivant : 14-15 Marche de l'Ouest » ;
- dans le Hub et le menu « Choisir un guide », les chapitres sont rangés sous le titre de leur tranche ; dans le Hub,
  la tranche en cours est dépliée et un clic sur une autre tranche l'ouvre ou la referme.
