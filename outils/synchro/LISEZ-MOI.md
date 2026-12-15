# Synchroniser la Taverne

Fait voyager les addons de la Taverne (TaverneTrace, TaverneRoutes, TaverneMacros) et les sauvegardes du jeu
(`WTF\Account` : routes, séances, chapitres, notes, progression de chaque personnage, macros) d'un PC à l'autre,
par Google Drive pour ordinateur. Un seul PC fait foi à la fois.

## Installation (une fois)

1. Dans Google Drive (« Mon Drive »), créer le dossier `Taverne-Synchro`.
2. Y déposer les trois fichiers : `Synchroniser-Taverne.ps1`, `Synchroniser la Taverne.cmd`,
   `Essai (rien n'est copie).cmd`. Google Drive les fait apparaître sur chaque PC où il est installé.
3. Sur le PC qui a tes routes, jeu fermé : double-clic sur « Essai », lire ce qui serait fait, puis double-clic
   sur « Synchroniser la Taverne ». Premier envoi.

Au premier lancement sur un PC, le script cherche le dossier `_forever_` du jeu et « Mon Drive » ; s'il ne les
trouve pas, il demande leur chemin et s'en souvient (`%LOCALAPPDATA%\TaverneSynchro\config.json`, où l'on peut
aussi ajouter d'autres addons à la liste `addons`).

## À chaque partie

- **Avant de jouer**, jeu fermé : « Synchroniser la Taverne ». Il récupère ce qui a été envoyé par l'autre PC.
- **Après avoir joué**, jeu fermé : « Synchroniser la Taverne ». Il envoie tes nouvelles séances.
  Laisse Google Drive finir de téléverser avant d'éteindre le PC.

Le script choisit seul le sens. Si les deux côtés ont changé (parties jouées sur les deux PC sans synchroniser),
il ne copie rien et demande : `E` garde ce PC, `R` garde le Drive. Ce qui est remplacé est toujours gardé en copie
de secours sur le PC (`%LOCALAPPDATA%\TaverneSynchro\sauvegardes`, cinq dernières).

Le Drive n'a pas fini de recevoir les fichiers de l'autre PC : le script le voit (empreinte du contenu) et demande
de relancer un peu plus tard, au lieu de copier une moitié de sauvegarde.

## Ce qui ne voyage pas

- `Config.wtf` (réglages graphiques, propres à chaque PC).
- Les copies `*.bak` et `*.old` du jeu, et l'ancienne sauvegarde `TaverneTrace.avant-vidage-…`.
- Les autres addons (Questie, Shortest Path Forever, guide suivi) : à installer sur chaque PC, ou à ajouter à la
  liste `addons` de la configuration.
