# TaverneTrace

Enregistreur de routes pour **TaverneRoutes** : joue normalement, TaverneTrace note tes quêtes et tes déplacements, puis fabrique un guide que TaverneRoutes sait suivre (fenêtre, flèche, suivi, carte, quêtes automatiques).

Depuis TaverneRoutes, l'onglet **Enregistrer** reprend ces routes : démarrer ou arrêter l'enregistrement, charger une route dans TaverneRoutes et l'exporter, sans quitter le panneau.

## Mes routes : retrouver, renommer et exporter

**Pour le site** : bouton **Site** de chaque route (ou `/trace site 2`) → texte TTG1 à coller dans l'administration du site,
« Routes à valider » (`/admin/probe/`). Après vérification et publication, la route passe en tête de ses zones dans les
pages du guide de 1 à 60.

Chaque route porte un nom sur un modèle fixe, « Race Classe · Zone · niveaux » : « Nain Paladin · Dun Morogh · 1-6 »,
« Mort-vivant Démoniste · Clairières de Tirisfal → Forêt des Pins-Argentés · 5-12 ». À l'arrêt de l'enregistrement,
une petite fenêtre propose ce nom : Entrée le garde, ou tape le tien (`/trace nommer non` pour ne plus la voir). Une
route au nom du modèle suit le modèle (il est refait au chargement) ; un nom tapé à la main n'est jamais changé.
Sur le site, la source publiée reprend ce nom.

**Routes enchaînées (1.6.5).** Pour un même personnage (même race, même classe), une route commencée au niveau 1
est un **départ** ; une route qui commence au niveau où une route plus ancienne s'est arrêtée (ou un niveau plus
haut) en est la **suite**, de préférence celle qui finit dans la zone où elle commence. Le nom le montre
(« Nain Paladin · Dun Morogh · 1-6 · départ », « Nain Paladin · Dun Morogh → Loch Modan · 6-10 · suite ») et
« Mes routes » indique « après « … » · puis la suite ». Dans TaverneRoutes, la fin d'une route ouvre la suivante
toute seule (`next`). Une partie rejouée remplace l'ancienne dans la chaîne (la plus récente l'emporte) ; supprimer
une route refait les liens.

**Lue d'un seul tenant dans TaverneRoutes (1.7.3).** Une route enregistrée en plusieurs parties est proposée à
TaverneRoutes comme une seule route, « Dun Morogh · 1-7 · Chaman · 3 parties », étapes mises bout à bout dans
l'ordre joué ; c'est elle que TaverneRoutes choisit seul, et sa reprise place le joueur où il en est. Les parties
restent telles quelles (export, site) ; « Charger » sur une partie charge la route groupée au début de cette partie.
`/trace grouper non` revient à la lecture partie par partie, `/trace grouper oui` regroupe. Dans la fenêtre de TaverneRoutes, le compteur
indique la partie de l'étape en cours : « Étape 30 / 101 · partie 2/3 ».

**Rassembler des routes (1.7.5).** Dans « Mes routes », coche plusieurs routes d'un même personnage (même race, même
classe) puis « Rassembler les N routes » : elles deviennent une seule route, étapes dans l'ordre joué, niveaux de la plus
basse à la plus haute, nommée sur le modèle (« Dun Morogh · 1-11 », la fenêtre « Renommer » s'ouvre pour
la retoucher). C'est cette route, plus lisible, que l'on choisit ensuite dans TaverneRoutes. Les routes d'origine et
leurs journaux sont mis de côté : `/trace separer <n°>` défait le rassemblement. En commande : `/trace rassembler 1 2 3`.

**Noms et races servies (1.7.6).** Une route s'appelle par sa zone et ses niveaux, sans race ni classe : « Dun Morogh ·
1-11 ». À la connexion, TaverneRoutes y ajoute la classe du personnage : un chaman voit « Dun Morogh · 1-11 · Chaman », un
mage gnome « Dun Morogh · 1-11 · Mage ». Le personnage qui a joué la route reste écrit dans « Mes routes » et `/trace liste`,
et part sur le site avec la route. Les races servies dépendent de l'endroit où la route commence : dans une zone de
départ (niveau 12 au plus), toutes les races qui y démarrent (nain et gnome à Dun Morogh, orc et troll à Durotar,
humain à Elwynn, elfe de la nuit à Teldrassil, tauren à Mulgore, mort-vivant à Tirisfal) ; ailleurs, toute la faction,
Skyborne compris. Chacune reçoit sa copie, comme pour les classes : les quêtes réservées à une autre race sortent, les
siennes entrent au bon endroit (la note de service du gnome à la place de la rune du nain). Une quête laissée de côté
pendant l'enregistrement n'est pas rajoutée : c'est un choix de la route. Quand plusieurs routes conviennent,
TaverneRoutes essaie d'abord celle jouée par la même race et la même classe, puis la même classe, puis la même race.
`/trace classes` donne aussi les races qui peuvent suivre la route.

**Quêtes de classe sur les routes communes et couverture (1.7.7).** Une route commune, jouée hors des zones de départ,
contient souvent des quêtes de classe : celles du personnage enregistré sortent de la copie des autres classes, et
celles de la classe jouée entrent, même quand leur donneur est hors du chemin (capitale, maître de classe). Elles
s'affichent alors « Quête de classe, hors du chemin : … », au premier endroit où le niveau est atteint ; une chaîne reste
entière, même si elle passe par plusieurs cartes, et d'une quête proposée dans chaque capitale, seule celle de ta race
est gardée. `/trace classes` compte ces détours. Une route de zone de départ n'en a pas : ses quêtes de classe se donnent sur
place. `/trace couverture` (ou `/trace couverture horde`) dit, pour la faction, quelles races ont leur route de départ (jouée,
servie par adaptation ou à enregistrer), quelles tranches de niveaux communes sont faites et lesquelles manquent jusqu'au
niveau 60, et quelles classes enregistrer à part (chasseur pour le familier, démoniste pour les démons). Depuis la 1.7.8, le bouton « Couverture » de « Mes routes »
fait la même chose, et à l'arrêt d'un enregistrement l'addon dit ce que la route vient d'ajouter, par exemple « Gnome :
départ servi par adaptation · routes communes : 19-24 en plus · première route jouée en Guerrier ».

**Commande `/trace` et notes (1.7.9).** La commande devient `/trace` (`/tavernetrace` marche aussi) : `/tt` est laissé à
l'addon de totems qui l'utilisait déjà. Pour noter une remarque en jouant, `/trace note` ouvre une petite fenêtre (aussi le
bouton « Note » de « Mes routes », Ctrl + clic sur l'icône d'enregistrement, ou un raccourci à régler dans Options >
Raccourcis > TaverneTrace). Entrée enregistre, Maj+Entrée passe à la ligne, Échap ferme. `/trace note <texte>` enregistre
directement. Chaque note garde la date, la position, la zone, le niveau et le personnage ; pendant un enregistrement, elle
suit la route (étape en cours). Toutes vont aussi dans le carnet du compte : `/trace notes` les affiche, prêtes à copier,
`/trace notes loup` filtre, `/trace notes effacer` vide le carnet. Les notes restent chez toi : elles ne partent pas sur le
site. Écrite pendant un enregistrement, une note s'affiche aussi dans TaverneRoutes sous l'étape
où tu l'as écrite (« Conseil de la route : … », `/tr notes non` pour les masquer).

**Tranches et chapitres (1.9.0).** Le guide de chaque faction se lit en cinq tranches (1-20, 20-30, 30-40, 40-50,
50-60), et chaque tranche en courts chapitres de zéro à trois niveaux : « 12-14 Loch Modan (Nain/Gnome) », « 14-15
Marche de l'Ouest », « 34-35 Vallée de Strangleronce I ». Tu n'as rien à découper : l'addon coupe tes routes là où la zone
principale change pour de bon. Un crochet de quelques étapes par une autre zone ou une escale en capitale reste dans le
chapitre en cours ; une zone qui revient dans la même tranche prend un numéro (I, II). À l'arrêt, l'addon annonce les
chapitres de la route.

Les races se décident chapitre par chapitre. Une route partie d'une zone de départ réserve aux races qui y démarrent ses
chapitres finis au niveau 14 au plus (le nain et le gnome partagent Dun Morogh, Elwynn et le Loch Modan) ; tous les autres
chapitres servent toute la faction, Skyborne compris. Un humain fait donc ses chapitres d'Elwynn, puis rejoint ta route de
nain à « 14-15 Marche de l'Ouest ».

Dans TaverneRoutes, chaque chapitre est une route à part, adaptée à la classe et à la race du personnage, qui mène au
chapitre suivant ; le dernier d'une route mène au chapitre d'une autre route qui commence là où il finit. Le bouton
« Feuille de route » (en haut de « Mes routes », ou `/trace feuille`) montre les cinq tranches et, dans chacune, les
chapitres de ton chemin, chacun avec son bouton « Charger » ; `/trace partie 3` charge le premier chapitre de la tranche
30-40. `/trace couverture` compte les tranches faites. `/trace chapitres non` rend à TaverneRoutes les routes entières.
Les morceaux d'une même séance de jeu enchaînés s'appellent « séances » (« · 3 séances »).

**Rassemblements proposés (1.9.1).** Le bouton « Propositions » de « Mes routes » (ou `/trace propositions`) liste les
séances d'un même personnage qui s'enchaînent sans trou de niveau, réunies tranche par tranche, avec le titre du modèle :
« Tranche 1-20 · Dun Morogh → Sombrivage · 1-19 » (les niveaux restent dans le titre tant que la tranche n'est pas faite
en entier). Rien n'est coché d'office : tu coches, tu corriges le titre si tu veux, puis « Assembler les cochées ».
Une route rassemblée se rassemble de nouveau avec les séances suivantes ; `/trace separer` défait un rassemblement.
À l'arrêt d'un enregistrement, l'addon signale le rassemblement que la nouvelle séance permet.

**Vallées de départ (1.9.2).** La vallée de départ est un chapitre à part : « 1-6 Vallée des Frigères », puis « 6-11 Dun
Morogh ». Chaque étape note désormais sa sous-zone, qui nomme la vallée ; pour les routes plus anciennes, la vallée se
reconnaît à l'endroit des étapes sur la carte. 
**Sauvegarde allégée (1.7.4).** Des guides lus dans la fenêtre du guide suivi, TaverneTrace ne garde que les guides de
la faction du personnage (groupes marqués « (A) » ou « (H) » : montée de niveau, avec ou sans donjons, quêtes de
donjon), et de chacun seulement ce qui en fait un guide : quêtes, objectifs, lieux, niveaux, PNJ et un texte par ligne.
Les guides de fin de jeu, les doublons de texte et l'état interne de la fenêtre ne sont plus gardés. Une sauvegarde plus
ancienne est allégée une fois, au premier chargement (quelques secondes), avec un message dans le chat.

**Pour le site, toute la chaîne d'un coup (1.6.6).** Le bouton « Site » (ou `/trace site <n°>`) donne la route et toute
sa chaîne, du départ à la dernière suite : un bloc `TTG1` par route, à coller en une fois dans « Routes à valider ».
Le site les assemble dans l'ordre joué et vérifie le parcours entier : une quête prise dans une route et rendue dans
la suivante passe. `/trace site <n°> seule` : cette route seulement.

**Une route par race, pour toutes ses classes (1.7.0).** Une route enregistrée par un guerrier humain sert à tous les
humains. Pour une autre classe, TaverneRoutes en reçoit une copie adaptée, refaite à chaque connexion (la route
enregistrée ne bouge jamais) et nommée « … · pour Paladin » :
- les quêtes réservées à une autre classe sortent de la route ;
- les quêtes de la classe jouée et de sa race que la base de TaverneRoutes connaît sont ajoutées (prendre, faire,
  rendre), au premier endroit de la route où le niveau requis est atteint sur la carte du donneur, après la quête qui
  les débloque ; une étape dont la quête préalable est hors de la route ne s'affiche que si cette quête est connue ;
- chaque visite au maître de classe mène au maître de la classe jouée le plus proche, sur la même carte ;
- une étape propre à la classe enregistrée (familier, grimoire…) est retirée.
La route ne s'affiche plus que pour sa race. Une route enregistrée avec la classe elle-même reste la référence.
À l'arrêt de l'enregistrement, et par `/trace classes [n°]`, TaverneTrace dit ce que la route donne aux autres classes de
la race (quêtes de classe ajoutées / retirées) et signale celles qui valent une route à part (chasseur : familier).

**Quêtes de classe apprises en jeu (1.7.1).** Quand tu prends une quête que le journal range sous le nom de ta classe
et que TaverneRoutes ne connaît pas (souvent une quête ajoutée par Forever), TaverneTrace la note pour tout le compte :
titre, niveau, classe et race, donneur et receveur (là où tu leur parles), et la quête rendue au même PNJ juste avant,
sa quête préalable probable. Elle rejoint aussitôt les routes adaptées des autres personnages de cette classe, et sort
de celles des autres classes. Ça marche en jouant, enregistrement ou pas. `/trace quetes` les liste.

- **Clic droit sur l'icône de TaverneTrace** (ou `/trace routes`) : fenêtre « Mes routes », de la plus récente à la plus
  ancienne, avec une recherche par nom ou par zone, et pour chaque route **Exporter**, **Charger**, **Renommer**,
  **Suppr.** (deux clics) ; **Tout exporter** donne toutes les routes affichées d'un coup.
- Dans le chat, le numéro suffit : `/trace liste` (ou `/trace liste pins` pour filtrer), puis `/trace export 2`,
  `/trace charger 2`, `/trace renommer 2 Départ du démoniste`, `/trace supprimer 2`, `/trace export tout`. Un bout du nom marche
  aussi : `/trace export pins`.
- En haut de la fenêtre, l'**enregistrement en cours** (ou en pause) : il ne devient une route qu'à l'arrêt
  (« Arrêter et charger », `/trace stop charger` ou Maj + clic sur l'icône). Pendant l'enregistrement, l'icône est
  rouge et pulse ; orange, il est en pause.
- **Sauvegarder** recharge l'interface : c'est à ce moment-là (ou à la déconnexion) que le jeu écrit les routes sur
  le disque. Un plantage ou un Alt+F4 perd tout ce qui a été fait depuis.
- Dans TaverneRoutes, l'onglet **Enregistrer** range les routes par date et ouvre la même fenêtre
  (« Toutes mes routes »).

## Nouveautés 1.6.0 : le guide de classe de RXPGuides, relevé tel quel et suivi dans TaverneRoutes

**Relevé.** Avec RXPGuides installé, TaverneTrace garde exactement ce que RXPGuides tire de chacun de ses guides :
les champs du guide (nom, groupe, version, guide suivant…), de chaque étape et de chaque ligne d'étape (quête,
objectif, objet et quantité, monstres, PNJ, vol, foyer, entraîneur, marchand, niveau, textes, position sur la
carte du jeu et dans le monde, rayon, conditions…), sans tri. Seuls les fonctions, les cadres de l'interface et
les renvois d'une ligne vers son étape sont laissés. RXPGuides saute les lignes réservées à une autre race ou
classe : chaque guide est donc gardé pour la race et la classe qui l'ont lu.

- à la connexion, les guides pas encore lus par ta race et ta classe (ou changés depuis) sont lus tout seuls, un
  toutes les 0,1 s ; le guide affiché est relu à chaque changement (`/trace rxp auto` pour couper) ;
- `/trace rxp tout` relit tout ; `/trace rxp liste` ; `/trace rxp export [nom]` donne tout ce qui a été lu (format `TTR1`) ;
- pendant un enregistrement, chaque étape affichée par RXPGuides est notée avec l'heure et ta position
  (`/trace rxp suivi`).

**Guide de classe dans TaverneRoutes.** À chaque connexion, les guides lus par la classe du personnage sont mis au
format de TaverneRoutes : prendre, faire (un objectif seul suivi à part, endroits en `spots`), rendre, PNJ visé,
niveau, foyer, pierre de foyer, point à atteindre ; les simples conseils restent de côté. Ils portent le nom du
guide et de la classe (« 1-6 Tirisfal Glades (Démoniste) »), s'enchaînent comme dans RXPGuides et deviennent la
route du personnage, au bon guide pour son niveau. Une route choisie à la main dans TaverneRoutes n'est jamais
remplacée. `/trace rxp suivre` arrête ou reprend ce suivi (les guides restent dans « Choisir un guide »).

**Enregistrer en suivant la fenêtre.** Pendant un enregistrement, chaque étape affichée par la fenêtre de
RXPGuides est notée (heure, position, contenu). À l'arrêt, elles se mêlent à tes étapes, dans l'ordre où elles ont
été faites : une quête prise, faite ou rendue garde ce que TaverneTrace a vu (PNJ réel, endroit exact) et prend le
texte de la fenêtre (« Rendez la quête au garde, en bas de la rampe ») ; ce que TaverneTrace ne voit pas seul est
ajouté (« Parlez à Azar Stronghammer à l'intérieur, en haut des escaliers », maître de classe, aller à un endroit,
vol, foyer). Les niveaux viennent toujours du jeu. `/trace rxp etapes` coupe ce mélange (seulement ce que tu fais).

**Surveillance de la fenêtre d'étape (1.7.2).** Pendant un enregistrement, TaverneTrace regarde chaque seconde ce que
la fenêtre du guide affiche comme étape en cours (le cadre « Étape n » et les étapes actives de la liste) et note
chaque nouvelle étape dès qu'elle apparaît, avec ta position, une seule fois. Rien ne se perd quand plusieurs étapes
sont actives en même temps ou quand la fenêtre avance sans changer d'étape « principale ». Garde la fenêtre à sa place
(à gauche de l'écran, à mi-hauteur) : l'analyse des vidéos la lit au même endroit.

Une route que tu joues en suivant la fenêtre est la tienne : les étapes ont été faites en jeu. Elle s'exporte et se
publie comme les autres, avec les seuls textes de TaverneTrace : ceux de la fenêtre servent en jeu, sur ce PC. Les
guides de classe reconstruits pour TaverneRoutes restent aussi sur ce PC (en mémoire, à chaque connexion).

## Nouveautés 1.5.0 : position des PNJ et des objets de quête

Le jeu ne donne pas la position d'un PNJ ni d'un objet du décor : TaverneTrace prend celle du joueur au moment où il
est à portée (quelques mètres d'écart au plus) :

- **PNJ** : en lui parlant (quête, discussion, marchand, maître, maître de vol, banque) ; les visites successives se
  fondent en une position moyenne, plus juste à chaque passage ;
- **monstres** : là où ils tombent et là où leur corps est fouillé ;
- **objets de quête à récolter** : plante, coffre ou objet au sol, à l'ouverture du butin.

Les étapes « prendre » et « rendre » sont placées sur le PNJ lui-même. Les étapes d'objectif portent `spots` : les
endroits exacts (8 au plus) où l'objectif a avancé ; TaverneRoutes 1.5.2 y mène la flèche, au plus proche.
Les lieux sont gardés d'une route à l'autre et ajoutés à l'export `/trace journal` (lignes `l|p|numéro|carte|x|y|relevés|nom`).

## Nouveautés 1.4.0 : ce que le joueur a fait, étape par étape

Chaque étape dit maintenant **comment** elle s'est faite (champ `action`, repris dans le texte de l'étape) :

- **prendre** et **rendre** : `parler` à un PNJ (« Parler à Garde Thomas pour prendre la quête »), `cliquer` sur un objet
  du décor (affiche, coffre), ou `objet` (un objet des sacs commence la quête) ;
- **objectifs** : `tuer`, `tuer-ramasser` (l'objet tombe d'un monstre : « Tuer et ramasser 6 × Patte de loup (sur Loup
  des prairies) »), `ramasser` (plante, coffre, objet au sol), `cliquer`, `parler` (« Parler à Maréchal Dughan », avec
  le numéro du PNJ dans `talk`), `utiliser` (un objet des sacs), `explorer` (aller sur place).

Le journal note aussi l'**arrivée sur chaque objectif** (`debut-objectif`, première avancée), avec le temps écoulé
depuis la prise de la quête.

## Nouveautés 1.3.0 : journal complet et objectifs un par un

Pendant l'enregistrement, **tout est noté** (heure, carte, position, numéros du jeu) :

- **quêtes** prises, rendues, abandonnées : numéro de la quête, numéro et nom du PNJ, expérience, argent, récompense choisie ;
- **objectifs** : chaque avancée, avec ce qui l'a provoquée (monstre vaincu et son numéro, objet ramassé et la créature
  ou le coffre d'où il vient, objet du décor utilisé, objet utilisé depuis les sacs) ;
- **butin** : chaque objet pris (numéro, quantité, qualité, objet de quête et sa quête, source), l'argent, les objets
  reçus hors butin (récompenses, achats, créations) ;
- **monstres** ciblés et vaincus : numéro, nom, niveau, élite ou rare (sans journal de combat, bloqué sur Forever) ;
- **PNJ** : discussions, marchands et achats, ventes, maîtres de classe et de métier, banque, courrier, aubergiste ;
- **vols** : maître de vol (nœud, trajets connus), départ et arrivée (numéros de nœuds), prix, durée prévue et réelle,
  nouveaux trajets découverts ;
- morts, retours à la vie, zones, réputation, niveaux, messages d'objectif du jeu.

Chaque objectif terminé devient aussi une **étape** de la route : « Tuer 10 × Vermine kobold » (`obj`, `kill` = numéros
des monstres) ou « Récolter 6 × Patte de loup » (`loot` = numéro de l'objet, `from` = d'où il vient), placée au centre
du secteur où il a avancé. Une quête se lit donc : prendre → tuer / récolter → rendre. TaverneRoutes 1.5.1 suit ces
étapes objectif par objectif.

Si l'addon de guide RXPGuides est installé, il est lu en jeu (rien n'est recopié) : durée prévue des vols entre deux
nœuds, objet à utiliser pour faire une quête (`use`).

`/trace journal` affiche le journal (format `TTJ1`, une ligne par événement : `genre|secondes|carte|x|y|détails`) à copier
pour le site. `/trace journal <id>` pour une route enregistrée, `/trace journal off` / `on` pour le couper ou le remettre.

## Installation

Copier le dossier `TaverneTrace` dans `Interface/AddOns/` du client (WoW Forever : `C:\WOW\World of Warcraft\_forever_\Interface\AddOns\`). TaverneRoutes doit être installé à côté : TaverneTrace s'y branche tout seul.

## Les deux icônes de la minicarte

Deux boutons déplaçables entourent la minicarte :

- **la carte** : affiche ou masque la fenêtre de TaverneRoutes. Clic droit : réglages de TaverneRoutes.
- **la note** : démarre ou arrête l'enregistrement. Rouge pendant l'enregistrement, orange quand une route est en pause. Clic droit : exporte la dernière route.

Glisse une icône autour de la minicarte pour la déplacer. La position est gardée. `/trace boutons` les masque ou les affiche, `/trace reset` les replace.

## Enregistrer une route

1. Clique sur la note (ou `/trace start`).
2. Joue normalement. TaverneTrace note seul :
   - chaque quête **prise** et **rendue**, avec le PNJ et sa position ;
   - chaque quête **faite**, placée au centre du secteur où ses objectifs ont avancé (et non chez le PNJ qui la reçoit) ;
   - les **abandons** : une quête abandonnée sort de la route, et la reprendre plus tard la note de nouveau ;
   - les **vols** (étape au maître de vol, avec la destination), les **bateaux et zeppelins** (étape au quai où tu as attendu, détectée au changement de continent ; ni la pierre de foyer, ni une téléportation, ni un donjon ne comptent) ;
   - la **pierre de foyer** liée chez un aubergiste et utilisée ;
   - les visites au **maître de classe**, une par niveau ;
   - les montées de niveau (`/trace niveaux` pour couper).
3. Pour ajouter une étape à la main à ta position : `/trace etape Ramasser les herbes près du moulin`.
4. Pour commenter la dernière étape : `/trace note Attention, patrouille de gardes`.
5. Clique de nouveau sur la note (ou `/trace stop`) : la route est enregistrée et proposée à TaverneRoutes. Avec `/trace stop charger`, elle
   s'ouvre en plus aussitôt dans TaverneRoutes, à sa première étape. Même chose sans rien taper : **Maj + clic** sur l'icône de TaverneTrace
   près de la minicarte (sans enregistrement en cours, il ouvre la dernière route).

Un `/reload` en cours de route ne perd rien : la route en pause est retrouvée à la connexion (`/trace start` pour reprendre, `/trace stop` pour l'enregistrer, `/trace abandonner` pour l'oublier).

## Suivre la route

`/trace charger` (ou `/trace charger <id>`) enregistre la route dans TaverneRoutes et la charge à la première étape. On peut aussi lancer `/tr load <id>` : la route apparaît dans `/tr guides`, avec toutes les fonctions de TaverneRoutes (flèche, suivi des quêtes, repères de carte, quêtes automatiques, étapes « aller à »).

## Exporter en fichier

`/trace export` ouvre une fenêtre avec le code Lua complet du guide :

1. Ctrl+A puis Ctrl+C dans la fenêtre.
2. Colle le code dans un fichier de `TaverneRoutes/Guides/`, par exemple `ma-route.lua`.
3. Ajoute la ligne `Guides\ma-route.lua` en bas de `TaverneRoutes.toc` (et de `TaverneRoutes_Forever.toc` pour WoW Forever).

La route devient alors un guide permanent, chargé avec l'addon.

## Relever le butin des donjons et des raids

Dans un donjon ou un raid, chaque corps fouillé (et chaque coffre de fin de rencontre) est noté : la créature, sa victoire et les objets verts et mieux qu'elle donnait, objets de quête compris. Le gris, le blanc et l'argent sont laissés de côté. Un corps rouvert ne compte qu'une fois. Hors instance, rien n'est noté. Le relevé est indépendant de l'enregistrement des routes : il tourne tout seul.

`/trace butin` ouvre une fenêtre avec le texte du relevé (format `TTB1`). Ctrl+A puis Ctrl+C, puis colle-le dans la page « Butin relevé » de l'administration du site (`/admin/butin/`). Le site calcule la chance de chaque objet (nombre de fois vu / nombre de victoires) et l'affiche sur la fiche du donjon à la place du butin de l'Azeroth d'origine, boss par boss. Recoller le relevé plus tard ne compte rien deux fois : chaque relevé porte un numéro de série, et le site remplace les chiffres de la même série au lieu de les additionner. Après `/trace butin oublier`, le relevé repart sous une nouvelle série, qui s'ajoute aux précédentes.


| Commande | Effet |
|---|---|
| `/trace start` | Démarrer (ou reprendre) l'enregistrement |
| `/trace stop` | Arrêter et enregistrer la route |
| `/trace stop charger` | Arrêter, enregistrer et ouvrir aussitôt la route dans TaverneRoutes |
| `/trace toggle` | Basculer l'enregistrement |
| `/trace etape <texte>` | Ajouter une étape à ta position |
| `/trace note <texte>` | Commenter la dernière étape |
| `/trace annuler` | Retirer la dernière étape |
| `/trace abandonner` | Abandonner l'enregistrement en cours |
| `/trace recuperer` | Reprendre le dernier enregistrement abandonné ou arrêté sans étape |
| `/trace routes` | Fenêtre « Mes routes » (aussi clic droit sur l'icône) : chercher, exporter, charger, renommer, supprimer |
| `/trace liste [mot]` | Routes numérotées, de la plus récente à la plus ancienne (mot : filtre) |
| `/trace charger [n°, nom]` | Charger une route dans TaverneRoutes (sans rien : la dernière) |
| `/trace export [n°, nom, tout]` | Code Lua du guide à copier |
| `/trace site [n°, nom]` | La route pour le site (aussi bouton « Site » de « Mes routes ») : à coller dans Routes à valider (`/admin/probe/`), elle alimente les pages du guide de 1 à 60 |
| `/trace renommer <n°> [nom]` | Donner un nom à une route (sans nom : nom automatique) |
| `/trace nommer oui\|non` | Proposer le nom de la route à l'arrêt de l'enregistrement |
| `/trace supprimer <n°, nom>` | Supprimer une route |
| `/trace statut` | État de l'enregistrement |
| `/trace diag` | Diagnostic : événements reçus du jeu, étapes, journal, erreurs notées (aussi gardées dans la sauvegarde) |
| `/trace niveaux` | Enregistrer ou non les montées de niveau |
| `/trace messages` | Une ligne dans la discussion à chaque étape, ou rien (pour filmer) |
| `/trace voyages` | Noter ou non vols, bateaux, zeppelins et pierre de foyer |
| `/trace maitres` | Noter ou non les visites au maître de classe |
| `/trace journal [id]` | Journal complet à copier pour le site (off, on) |
| `/trace rxp` | Guides de RXPGuides lus tels quels et suivis par classe : lire, tout, liste, export [nom], suivi, suivre, auto, oublier |
| `/trace butin` | Butin relevé dans les donjons et raids, à copier pour le site |
| `/trace butin off` / `on` | Arrêter ou reprendre le relevé du butin |
| `/trace butin oublier` | Vider le relevé du butin (après l'avoir importé sur le site) |
| `/trace boutons` | Afficher / masquer les icônes |
| `/trace reset` | Replacer les icônes autour de la minicarte |
| `/trace aide` | Aide |

## Ce que contient une route

Un guide au format TaverneRoutes : `id`, `name`, `faction`, `minLevel`, `maxLevel`, `map`, `rev`, `quests` (noms des quêtes) et une liste d'étapes :

- `accept`, `complete`, `turnin` : quêtes prises, faites, rendues ;
- `npc` : PNJ de l'étape ;
- `map` et `at` : carte et coordonnées (0-100) de l'étape ;
- `level` : montée de niveau ;
- `bind` : pierre de foyer à lier (lieu), `hearth` : pierre de foyer à utiliser ;
- étapes « aller à » (`at` et `text` seuls) : vol, bateau, zeppelin ;
- `text` : tes notes ;
- `manual` : étape à valider à la main (quand aucune position n'est disponible).

Les étapes de quête sont fusionnées automatiquement : un double événement ne crée pas de doublon.

## Sauvegardes

Tout est dans `TaverneTraceDB` (WTF/Account/<compte>/SavedVariables/TaverneTrace.lua) : routes enregistrées, enregistrement en cours, butin relevé (`butin`), positions des icônes. Les routes sont aussi ajoutées à TaverneRoutes au chargement, sans modifier ses fichiers.

**Chapitres propres pour chaque personnage (1.9.3).** Seuls les chapitres joués dans une zone de départ avant le niveau
14 sont réservés à la race de la route : Loch Modan, Marche de l'Ouest ou Les Carmines servent toute la faction. Les
étapes vues seulement dans la fenêtre du guide suivi, sans que l'addon ait vu la quête prise ou rendue, ne passent plus
dans les chapitres, pas plus que les doublons. Une quête commencée dans un chapitre que ton personnage ne joue pas est
reprise dans le chapitre suivant quand c'est la même zone, sinon retirée. Tes routes enregistrées ne changent pas.

**Chaînes de classe suivies (1.9.4).** Une quête de classe qui se prend auprès du PNJ à qui l'on vient de rendre la
précédente est ajoutée, même si la route enregistrée ne passait pas par là : un démoniste humain reçoit Convocation de
Gakin, puis Surena Caledon et Le lien (le marcheur du Vide) chez Gakin, à Hurlevent.

**Quêtes de classe de Forever (1.10.0).** `QuetesClasse_Forever.lua` (écrit par `npm run addon:classes`) apporte les
chaînes de classe de la base du site, filtrées sur les fichiers de Forever. L'addon y prend ce qui manque à TaverneRoutes
(Le Tome de divinité et Le Tome de la bravoure du paladin, qui commencent par un objet ; La dévoreuse d'âmes du
démoniste…), et n'ajoute plus les anciennes quêtes de classe que Forever n'a plus. Une quête commencée par un objet
s'affiche « ouvre « Tome de valeur » dans tes sacs ». Nouveau fichier : quitter et relancer le jeu.
