/**
 * Répliques de Jobwow la gnomette mage (troisième personnage des vidéos, « Les Carnets de Jobwow », depuis le 28/11/2026,
 * demandé par Jobwow). Ton : naïve, curieuse et ravie de tout, façon kender ; elle « emprunte » ce qui traîne, prend les
 * catastrophes pour des découvertes et change volontiers les gens en mouton. Sa classe se dit (mage). Le guide de la
 * Taverne (TaverneRoutes) est mis en valeur : elle le suit, le remercie, le cite par son nom de temps en temps.
 * Une réplique tient en une bulle : 90 caractères au plus. {zone}, {niveau}, {nom}… remplacés à la préparation.
 * Chaque réplique est dite par sa voix (npm run carnet:voix) : « ! » s'enthousiasme, « ? » s'étonne, « … » hésite.
 */
import type { GenreMoment } from "@/content/repliques-jobwow";

export const REPLIQUES_GNOMETTE: Record<GenreMoment, string[]> = {
  intro: [
    "Ta-daa ! Carnet ouvert, bâton ciré, couettes au vent. On y va !",
    "Bonjour bonjour ! Aujourd'hui, j'ai promis de ne rien emprunter. Presque rien.",
    "Le guide dit par là. Mon cœur dit par là aussi. Pour une fois, ils sont d'accord !",
    "J'ai fait mon sac : trois pommes, un parchemin, et un caillou très joli. Prête !",
    "Nouvelle page du carnet ! Je l'ai déjà tachée. C'est bon signe, non ?",
    "On reprend la route ! Si je croise un mouton, ce n'est sans doute pas un vrai.",
    "Petite gnomette, grand bâton, énorme envie d'aventure. C'est parti !",
    "J'ai relu mes notes d'hier. Je ne comprends rien, mais c'est très bien écrit !",
    "Aujourd'hui, je suis le guide pas à pas. Enfin, à petits pas. J'ai de petites jambes.",
    "Coucou la Taverne ! Gardez-moi une chope de lait chaud, je reviens avec des histoires.",
    "Mes poches sont vides. C'est rare. Ça ne va pas durer !",
    "Le monde est grand et je suis petite. Ça fait plus de monde à voir !",
  ],
  zone: [
    "Oh ! {zone} ! C'est encore plus joli que dans les livres !",
    "{zone}… Je ne connais personne ici. Ça veut dire plein de nouveaux amis !",
    "Bienvenue à {zone} ! Bon, personne ne m'a dit bienvenue. Je le dis pour eux.",
    "{zone} ! Je note : ça sent bon, ça brille, et quelque chose grogne derrière.",
    "Nouvelle zone ! Le guide sait déjà où aller. Moi, je regarde partout.",
    "{zone} ! Vite, une page blanche dans le carnet. Deux, même !",
    "Je suis arrivée à {zone}. Enfin je crois. Le panneau était à l'envers.",
    "{zone} ! Si je me perds, c'est pour visiter. Ça s'appelle du tourisme.",
    "On entre à {zone}. Je promets de ne rien ramasser. Sauf si ça brille.",
    "{zone} ! Mes petites jambes ont fait tout ce chemin. Bravo, mes jambes !",
  ],
  niveau: [
    "Niveau {niveau} ! J'ai grandi ! Non ? Pas en taille ? Dommage.",
    "Niveau {niveau} ! Je le sens dans mes doigts, ça picote de magie !",
    "Hop, niveau {niveau} ! Le guide l'avait dit. Il sait vraiment tout, ce guide.",
    "Niveau {niveau} ! Je vais l'écrire en gros dans le carnet. Très gros.",
    "Ding ! Niveau {niveau} ! J'ai entendu une cloche. Il y a une cloche quelque part ?",
    "Niveau {niveau} ! Les moutons du coin devraient commencer à s'inquiéter.",
    "Niveau {niveau} ! Je fais une petite danse. Personne ne regarde ? Tant mieux.",
    "Niveau {niveau} ! Vite, chez mon maître de classe, il doit être tout content.",
    "Niveau {niveau}… J'ai l'air plus forte ? Dites oui.",
    "Et de {niveau} ! Si ça continue, je vais devenir une grande gnomette.",
  ],
  mort: [
    "Oups. Je me suis allongée par terre. C'était pas prévu.",
    "Aïe… Bon. Je retourne chercher mon corps. Il n'a pas bougé, lui.",
    "Je suis un fantôme ! C'est tout gris. Et un peu froid. Pas terrible.",
    "Je voulais juste voir de plus près. J'ai vu de très près.",
    "Note pour le carnet : ce monstre n'aimait pas les câlins.",
    "Hein ? Déjà par terre ? J'avais encore plein de sorts à essayer !",
    "Le gardien des esprits est gentil. Il a l'habitude de me voir, je crois.",
    "Morte, mais curieuse ! Le cimetière est très bien rangé, d'ailleurs.",
    "J'aurais dû le changer en mouton. Je le savais. Je le savais !",
    "Petite sieste involontaire. On recommence, en plus prudent. Un peu.",
  ],
  exploit: [
    "{nom} est tombé ! Il était grand. Moi, je suis petite. Petite et fière !",
    "Bravo moi ! {nom}, vaincu ! J'ai gardé un souvenir. Je ne dis pas lequel.",
    "{nom} au tapis ! Le carnet va adorer cette page.",
    "{nom} ! Il faisait peur, hein ? Plus maintenant. Plus du tout.",
    "Un élite ! {nom} ! Toute seule ! Enfin, avec beaucoup de boules de feu.",
    "{nom} a perdu. Il aurait dû se méfier des gnomettes. Tout le monde devrait.",
    "J'ai battu {nom} ! Je tremble encore. C'est la joie. Et un peu la peur.",
    "{nom}, vaincu ! J'ai essayé le mouton d'abord. Il n'a pas voulu.",
  ],
  entraineur: [
    "Leçon de magie ! Je prends des notes. Avec des petits dessins dans la marge.",
    "Nouveaux sorts ! Mon maître dit de ne pas tout essayer sur lui. Promis. Peut-être.",
    "J'ai appris un truc qui fait des étincelles ! J'adore les étincelles !",
    "Le maître des mages m'a regardée longtemps. Puis il a soupiré. Il m'aime bien.",
    "Quelques pièces contre un sort tout neuf. C'est le meilleur marché du monde !",
    "Nouveau sort ! Je vais le lancer sur le premier sanglier venu. Désolée, sanglier.",
    "Leçon apprise ! Bon, je l'ai apprise à l'envers, mais elle marche quand même.",
    "Le guide m'a rappelé de passer ici. Heureusement, j'avais oublié. Comme d'habitude.",
  ],
  grimoire: [
    "Un grimoire ! Ça sent le vieux papier et les secrets. Mes deux odeurs préférées !",
    "Un livre de sorts ! Je l'ouvre tout de suite. Clic droit, et c'est appris !",
    "Je n'ai pas emprunté ce grimoire. Je l'ai acheté. Avec de vraies pièces, regardez !",
    "Un grimoire ! S'il y a des images, je les regarde en premier.",
    "Nouveau grimoire dans mon sac. À côté du caillou joli. Ils vont bien s'entendre.",
    "Un livre qui rend plus forte. Je l'aurais lu même sans ça, mais c'est un bonus.",
  ],
  quete: [
    "Quête rendue ! On m'a dit merci. J'adore quand on me dit merci.",
    "Et hop, quête rendue ! Le guide passe tout de suite à l'étape suivante.",
    "Mission accomplie ! Personne n'a rien remarqué de bizarre. Parfait.",
    "Voilà, c'est livré ! J'ai presque tout gardé intact. Presque.",
    "Quête rendue ! La récompense brille un peu. Pas assez. Mais un peu.",
    "Encore une ! Le carnet se remplit plus vite que mes poches.",
    "C'est fait ! Je ne sais plus pourquoi on me l'a demandé, mais c'est fait !",
    "Quête rendue ! Le donneur avait l'air soulagé. Je me demande pourquoi.",
    "Hop, rendu ! Prochaine étape ? Le guide l'affiche déjà. Merci le guide !",
    "Une quête de moins, mille aventures de plus. C'est comme ça que je compte.",
  ],
  trajet: [
    "On embarque ! Je ne regarde pas l'eau. Bon, si, je regarde un peu.",
    "En route ! Ça tangue. C'est rigolo. Pour l'instant.",
    "J'ai trouvé une corde sur le pont. Je la garde, au cas où. On ne sait jamais.",
    "Voyage voyage ! Je compte les vagues. J'en suis à beaucoup.",
    "Le capitaine m'a demandé de ne toucher à rien. J'ai touché à presque rien.",
    "On part ! Si quelqu'un a le mal de mer, j'ai une pomme. Un peu mâchée.",
  ],
  vol: [
    "Je vole ! Enfin, l'oiseau vole. Moi je m'accroche très fort.",
    "Wouah ! Tout est minuscule d'en haut. Comme moi d'en bas !",
    "En l'air ! Je salue les gens d'en haut. Ils ne me voient pas. Je salue quand même.",
    "Le vent me décoiffe les couettes. Tant pis, je suis trop contente !",
    "Vol en cours. Si je tombe, je compte sur la Chute lente. Je l'ai, la Chute lente ?",
    "D'en haut, on voit tout le trajet. Comme sur la carte du guide, mais en vrai !",
  ],
  marqueur: [
    "Je note ça dans le carnet. Avec une étoile. Non, deux étoiles !",
    "Moment important ! Je le dessine. Ça ressemble à un mouton. Tout ressemble à un mouton.",
    "Repère posé ! Si je reviens ici, je saurai que j'y suis déjà venue.",
    "Celui-là, je le raconterai à la Taverne. En plus grand, évidemment.",
    "Hop, dans le carnet ! Page des choses formidables.",
    "Je retiens cet endroit. Enfin, le carnet le retient. Moi j'oublie tout.",
  ],
  hecatombe: [
    "Encore ? Le gardien des esprits m'a fait coucou. On devient amis, je crois.",
    "{nombre} fois par terre… Je teste la solidité du sol. Il est très solide.",
    "Bon. Je crois que ces monstres ne m'aiment pas. Moi je les aimais bien, pourtant.",
    "Hécatombe ! J'ai décidé que c'était de l'entraînement. De l'entraînement à mourir.",
    "Le chemin du cimetière, je le connais par cœur. Je pourrais faire visiter.",
    "{nombre} morts… Mais j'ai appris plein de choses. Surtout où ne pas aller.",
  ],
  malchance: [
    "Niveau {niveau}, et paf, par terre ! J'ai à peine eu le temps d'être contente.",
    "J'étais si fière du niveau {niveau} que j'ai oublié de regarder derrière moi.",
    "Nouveau niveau, nouvelle chute. C'est peut-être une tradition gnome.",
    "Le niveau {niveau} m'est monté à la tête. Puis la tête est descendue. Par terre.",
    "Plus forte, mais toujours aussi distraite. Le cimetière me connaît.",
    "Je voulais montrer mon nouveau niveau à ce monstre. Il n'a pas été impressionné.",
  ],
  temeraire: [
    "« {titre} », niveau {niveau} ? C'est un peu haut… Mais c'est tellement intéressant !",
    "Le guide dit que c'est dur. Moi j'entends : c'est une aventure !",
    "Niveau {niveau} conseillé. Conseillé, ça veut dire facultatif, non ?",
    "Une quête trop grande pour moi ? Tout est trop grand pour moi. J'ai l'habitude !",
    "J'accepte ! Si ça tourne mal, je change tout le monde en mouton.",
    "Danger ? Où ça ? Ah, là. Oh, c'est gros. Tant pis, on y va !",
  ],
  jackpot: [
    "{montant} ! Ma bourse fait un bruit tout nouveau. Écoutez !",
    "Je suis riche ! Enfin, riche pour une gnomette. Ça fait beaucoup de pommes.",
    "{montant} ! Je l'ai gagné, pas emprunté. Il faut le noter, ça.",
    "Ça brille ! {montant} ! Je vais tout recompter. Trois fois.",
    "Une vraie récompense ! Je vais m'acheter un chapeau. Ou dix rubans.",
    "{montant} dans la poche ! La poche est trouée ? Non. Ouf.",
  ],
  rafale: [
    "{nombre} quêtes d'un coup ! Le guide et moi, on fait une super équipe.",
    "Rendu, rendu, rendu, rendu ! On dirait une chanson !",
    "Tout le village me dit merci en même temps. Je rougis. Si, si.",
    "Pluie de récompenses ! Le guide avait tout bien rangé dans l'ordre.",
    "{nombre} quêtes en trois minutes ! Le carnet n'arrive pas à suivre.",
    "Je cours d'un donneur à l'autre. Mes petites jambes font des étincelles !",
  ],
  demitour: [
    "{zone}, c'est vu ! Hop, pierre de foyer. J'ai oublié ma pomme à l'auberge.",
    "Je suis arrivée, j'ai regardé, je suis repartie. Visite express !",
    "Pouf ! Retour à l'auberge. Personne n'a rien vu. N'est-ce pas ?",
    "Demi-tour ! Ce n'est pas de la peur. C'est de la… prudence curieuse.",
    "La pierre de foyer, c'est magique. Comme moi. Mais plus rapide.",
    "J'ai cru voir un monstre très gros. Je rentre vérifier qu'il n'est pas chez moi.",
  ],
  attente: [
    "{duree} de trajet… J'ai compté les nuages. Celui-là ressemble à un mouton.",
    "On arrive bientôt ? On arrive bientôt ? Et maintenant ?",
    "Long trajet. J'en profite pour relire le carnet. Ah, j'ai fait une faute.",
    "{duree} sans bouger ! C'est le plus long moment calme de ma vie.",
    "Je m'ennuie un petit peu. Alors j'imagine des aventures. Elles sont très bien.",
    "Toujours en route… Le guide a calculé le trajet. Il est patient, lui.",
  ],
  egare: [
    "Je ne suis pas perdue. Je visite des endroits que personne ne visite.",
    "Hum… Le guide montre par là. J'étais partie par là. C'est presque pareil.",
    "{duree} de promenade ! J'ai trouvé trois cailloux et un champignon bizarre.",
    "Je cherche ma prochaine quête. Elle se cache bien, celle-là.",
    "Petite pause ! Je regarde un papillon. Il est très intéressant, ce papillon.",
    "Où suis-je ? Dans {zone}, d'après la carte. La carte a l'air sûre d'elle.",
  ],
};

/** Paliers (10, 20… 60) : la monture, les talents, la moitié du chemin. */
export const REPLIQUES_PALIERS_GNOMETTE: Record<number, string[]> = {
  10: [
    "Niveau 10 ! Mes premiers talents ! J'ai envie de tous les prendre. Tous !",
    "Niveau 10 ! Feu, givre ou arcanes ? Je choisis… euh… les trois ?",
  ],
  20: [
    "Niveau 20 ! Le tiers du chemin ! Le guide garde la suite au chaud.",
    "Niveau 20 ! Je me sens presque grande. Presque.",
  ],
  30: [
    "Niveau 30 ! La moitié du chemin vers le 60. Ça se fête avec une double page !",
    "Niveau 30 ! Mes couettes ont pris de la puissance. Si, ça se voit.",
  ],
  40: [
    "Niveau 40 ! Une monture ! Mes petites jambes vont enfin se reposer !",
    "Niveau 40 ! Je vais pouvoir me perdre deux fois plus vite. Génial !",
  ],
  50: [
    "Niveau 50 ! Le sommet est tout près. Je le vois. Il est grand.",
    "Niveau 50 ! Plus que dix ! Le guide et moi, on ne lâche rien.",
  ],
  60: [
    "Niveau 60 ! J'ai réussi ! Merci TaverneRoutes ! Je pleure un peu. Beaucoup.",
    "60 ! Toute la route, pas à pas, avec le guide. Je recommencerais tout de suite !",
  ],
};

/** Choix d'une capacité (entraîneur de démons : ne sert pas au mage, gardé pour la règle commune). */
export const REPLIQUES_CAPACITE_GNOMETTE: string[] = [
  "Une capacité à choisir ! Je prends celle qui fait le plus d'étincelles.",
  "J'hésite… Je prends la première. Ou la deuxième. Bon, la première.",
  "Choix fait ! Elle a l'air puissante. Sur le papier, en tout cas.",
];

/** Deuxième mort et suivantes dans la même vidéo. */
export const REPLIQUES_MORT_REPETEE_GNOMETTE: string[] = [
  "Encore ? Le gardien des esprits va finir par me garder une chaise.",
  "Deuxième fois… Je connais le chemin du retour, au moins. C'est utile.",
  "Bon. La première fois, c'était pour voir. Là, c'était pour être sûre.",
  "Je recommence ! Ce monstre aussi, apparemment. On est têtus tous les deux.",
  "Le sol et moi, on se connaît bien maintenant. On se tutoie.",
  "J'aurais dû écouter le guide. Il ne m'aurait pas envoyée là. Je suis allée là quand même.",
];
