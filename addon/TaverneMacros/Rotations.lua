-- TaverneMacros 3.1 : rotation conseillée pour chaque spécialisation, selon le niveau du personnage (01/01/2027).
-- Une spécialisation = une liste de paliers { niveau, titre, étapes, conseil }. Une étape = { sort, texte, niveau? } :
-- le sort est nommé comme dans CarnetData.lua (sorts du maître, ou talent de l'arbre de la classe). Le carnet en tire
-- l'icône, le niveau où il s'apprend et s'il est déjà su ; « niveau » ne sert qu'à forcer ce niveau.
-- Priorités écrites pour monter de niveau en solo, sauf mention ; tests/tavernemacros-rotations.test.ts vérifie que
-- chaque sort existe pour sa classe. « parMode » : spécialisation prise seulement par un mode de ROTATIONS_MODES (ou
-- choisie à la main), jamais d'après l'arbre le plus rempli.
local _, ns = ...

ns.ROTATIONS = {
WARRIOR = {
    { cle = "armes", nom = "Armes", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Charge", "Pour ouvrir, de loin : le combat commence avec de la rage." },
            { "Pourfendre", "Sur tout monstre qui va durer plus de quelques secondes." },
            { "Frappe héroïque", "Dès 15 points de rage, pour vider la barre." },
            { "Brise-genou", "Sur un humanoïde qui fuit à bas niveau de vie." } } },
        { 12, "Fulgurance", {
            { "Cri de guerre", "Avant de charger, toutes les 2 min." },
            { "Charge", "Pour ouvrir." },
            { "Pourfendre", "Une fois, au début." },
            { "Fulgurance", "Dès qu'elle s'allume après une esquive : votre meilleur coup." },
            { "Frappe héroïque", "Avec la rage qui reste." },
            { "Coup de tonnerre", "À partir de trois monstres au contact." } } },
        { 24, "Exécution et Ivresse", {
            { "Charge", "Pour ouvrir." },
            { "Pourfendre", "Une fois, au début." },
            { "Fulgurance", "Dès qu'elle s'allume." },
            { "Enchaînement", "À la place de Frappe héroïque dès deux monstres au contact." },
            { "Exécution", "Sous 20 % de vie de la cible : toute la rage y passe." },
            { "Ivresse de la victoire", "Juste après chaque monstre tué : 10 % de vie rendus, sans boire." } },
            "Maîtrise de la Rage (talent) vous donne de la rage au premier coup : ne restez pas sans rien faire entre deux packs." },
        { 40, "Frappe mortelle", {
            { "Charge", "Pour ouvrir." },
            { "Frappe mortelle", "À chaque recharge : c'est la priorité." },
            { "Fulgurance", "Entre deux Frappes mortelles." },
            { "Pourfendre", "Sur les cibles qui durent, pour Exaltation sanguinaire." },
            { "Tourbillon", "En posture berserker, dès deux monstres." },
            { "Exécution", "Sous 20 % de vie." },
            { "Frappe héroïque", "Seulement au-delà de 60 points de rage." } } },
    } },
    { cle = "fureur", nom = "Fureur", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Charge", "Pour ouvrir." },
            { "Pourfendre", "Sur les monstres qui durent." },
            { "Frappe héroïque", "Dès 15 points de rage." } } },
        { 20, "Deux armes", {
            { "Cri de guerre", "Avant le combat." },
            { "Charge", "Pour ouvrir." },
            { "Heurtoir", "Votre coup principal tant que Sanguinaire manque." },
            { "Enchaînement", "Dès deux monstres au contact." },
            { "Ivresse de la victoire", "Après chaque monstre tué." },
            { "Frappe héroïque", "Avec le surplus de rage : les coups blancs ratent moins." } } },
        { 30, "Posture berserker", {
            { "Interception", "En posture berserker, pour rejoindre un monstre éloigné." },
            { "Rage berserker", "En recharge : rage en plus, et protège de la peur." },
            { "Tourbillon", "Dès deux monstres (niveau 36)." },
            { "Exécution", "Sous 20 % de vie." },
            { "Frappe héroïque", "Au-delà de 50 points de rage." } } },
        { 43, "Sanguinaire", {
            { "Sanguinaire", "À chaque recharge : la priorité." },
            { "Tourbillon", "Entre deux Sanguinaires, même sur une seule cible." },
            { "Exécution", "Sous 20 % de vie." },
            { "Frappe héroïque", "Avec le surplus de rage." },
            { "Souhait mortel", "Sur les élites et les gros packs." } } },
    } },
    { cle = "protection", nom = "Protection", arbre = 3, paliers = {
        { 1, "Premiers combats", {
            { "Charge", "Pour ouvrir." },
            { "Pourfendre", "Sur les monstres qui durent." },
            { "Frappe héroïque", "Dès 15 points de rage." } } },
        { 10, "Posture défensive", {
            { "Posture défensive", "Pour tenir un groupe ; en solo, restez en posture de combat." },
            { "Fracasser armure", "À répéter sur la cible : la menace la moins chère." },
            { "Provocation", "Quand un monstre part vers un allié." },
            { "Coup de tonnerre", "Sur les groupes (posture de combat)." } } },
        { 14, "Vengeance", {
            { "Vengeance", "Après chaque blocage ou esquive : le meilleur rapport menace et rage." },
            { "Coup de bouclier", "Pour interrompre un sort." },
            { "Fracasser armure", "Entre deux Vengeances." },
            { "Cri démoralisant", "Dès que le groupe de monstres arrive." },
            { "Frappe héroïque", "Avec le surplus de rage." } } },
        { 40, "Heurt de bouclier", {
            { "Heurt de bouclier", "À chaque recharge : la menace sur cible unique." },
            { "Vengeance", "Dès qu'elle s'allume." },
            { "Fracasser armure", "Pour combler." },
            { "Enchaînement", "À la place de Frappe héroïque sur un groupe." },
            { "Dernier rempart", "Quand la vie tombe brutalement." } } },
    } },
},

PALADIN = {
    { cle = "shockadin", nom = "Shockadin", arbre = 1, parMode = true, paliers = {
        { 1, "Sceau et Jugement", {
            { "Sceau de piété", "Actif avant chaque combat, relancé s'il tombe." },
            { "Jugement", "Dès qu'il est prêt (niveau 4), puis relancez le sceau." },
            { "Frappe sacrée", "À chaque recharge (niveau 6)." },
            { "Lumière sacrée", "Entre deux monstres, pour ne pas boire." } } },
        { 20, "Exorcisme et Consécration", {
            { "Exorcisme", "En approche, sur un mort-vivant ou un démon." },
            { "Jugement", "Avec Frappe sacrée : les deux reviennent toutes les 10 s." },
            { "Frappe sacrée", "À chaque recharge." },
            { "Consécration", "Dès trois monstres au contact." },
            { "Marteau de la justice", "Vie basse : étourdir, puis Lumière sacrée." } } },
        { 30, "Horion sacré", {
            { "Horion sacré", "Sur le monstre qui fuit ou qui frappe fort, ou sur vous entre deux packs." },
            { "Jugement", "Avec Frappe sacrée." },
            { "Frappe sacrée", "À chaque recharge." },
            { "Faveur divine", "Juste avant Horion sacré : critique assuré, mana rendue." },
            { "Bouclier divin", "À deux monstres ou plus et vie basse (niveau 34)." } } },
        { 41, "Sceau d'autorité", {
            { "Sceau d'autorité", "Le sceau de dégâts avec une arme lente." },
            { "Jugement", "En recharge." },
            { "Horion sacré", "Dégâts ou soin selon le combat." },
            { "Frappe sacrée", "À chaque recharge." },
            { "Marteau de courroux", "Sous 20 % de vie de la cible (niveau 44)." } } },
    } },
    { cle = "vindicte", nom = "Vindicte", arbre = 3, paliers = {
        { 1, "Sceau et Jugement", {
            { "Sceau de piété", "Actif avant chaque combat." },
            { "Jugement", "Dès qu'il est prêt (niveau 4), puis relancez le sceau." },
            { "Frappe sacrée", "À chaque recharge (niveau 6)." },
            { "Bénédiction de puissance", "Toujours active." } } },
        { 20, "Sceau d'autorité", {
            { "Sceau d'autorité", "Avec une arme lente : votre sceau de dégâts.", 20 },
            { "Jugement", "En recharge, puis relancez le sceau." },
            { "Frappe sacrée", "À chaque recharge." },
            { "Exorcisme", "Sur les morts-vivants et les démons." },
            { "Consécration", "Dès trois monstres." } } },
        { 44, "Marteau de courroux", {
            { "Sceau d'autorité", "Toujours actif." },
            { "Jugement", "En recharge." },
            { "Frappe sacrée", "À chaque recharge." },
            { "Marteau de courroux", "Sous 20 % de vie, juste après un coup d'arme." },
            { "Repentir", "Pour neutraliser un second humanoïde." } } },
    } },
    { cle = "protection", nom = "Protection", arbre = 2, paliers = {
        { 1, "Sceau et Jugement", {
            { "Sceau de piété", "Actif avant chaque combat." },
            { "Jugement", "Dès qu'il est prêt." },
            { "Frappe sacrée", "À chaque recharge." } } },
        { 20, "Tenir un groupe", {
            { "Fureur vertueuse", "Toujours active pour tanker : sans elle, pas de menace." },
            { "Consécration", "Sur chaque groupe, dès le contact." },
            { "Jugement", "En recharge, sur la cible principale." },
            { "Aura de dévotion", "En permanence." },
            { "Bouclier sacré", "Dès que vous l'avez : blocage et dégâts sacrés." } } },
        { 40, "Marteau du vertueux", {
            { "Marteau du vertueux", "En recharge : la cible et trois voisins." },
            { "Bouclier sacré", "Toujours actif." },
            { "Consécration", "Sur les groupes." },
            { "Jugement", "En recharge." } } },
    } },
    { cle = "sacre", nom = "Sacré", arbre = 1, paliers = {
        { 1, "Soigner en groupe", {
            { "Lumière sacrée", "Le soin de base ; un rang plus bas pour les petits coups." },
            { "Bénédiction de sagesse", "Sur vous, pour la mana (niveau 14)." },
            { "Purification", "Sur un poison ou une maladie." } } },
        { 20, "Éclair lumineux", {
            { "Eclair lumineux", "Pour entretenir la vie sans vider la mana." },
            { "Lumière sacrée", "Pour les gros dégâts." },
            { "Aura de concentration", "Pour ne pas être interrompu (niveau 22)." },
            { "Faveur divine", "Avant un gros soin urgent." } } },
        { 30, "Horion sacré", {
            { "Horion sacré", "Soin instantané, à lancer en bougeant." },
            { "Eclair lumineux", "Pour entretenir." },
            { "Lumière sacrée", "Pour les gros dégâts." },
            { "Serment de lumière", "Sur le tank." } } },
        { 50, "Vigile de Lumière", {
            { "Vigile de Lumière", "Avant les dégâts de groupe : le prochain Horion soigne tout le groupe." },
            { "Horion sacré", "Juste après Vigile de Lumière." },
            { "Eclair lumineux", "Pour entretenir." },
            { "Epuration", "Sur les affaiblissements magiques." } } },
    } },
},

HUNTER = {
    { cle = "betes", nom = "Maîtrise des bêtes", arbre = 1, paliers = {
        { 1, "Avant le familier", {
            { "Aspect du singe", "En permanence à bas niveau." },
            { "Morsure de serpent", "Dès le tir d'ouverture (niveau 4)." },
            { "Tir des arcanes", "En recharge (niveau 6)." },
            { "Attaque du raptor", "Quand le monstre arrive au contact." } } },
        { 10, "Le familier", {
            { "Aspect du faucon", "En permanence dès qu'il est appris." },
            { "Marque du chasseur", "Sur la cible, avant tout." },
            { "Morsure de serpent", "Le familier attaque d'abord, puis vous." },
            { "Tir des arcanes", "En recharge." },
            { "Guérison du familier", "Entre deux combats (niveau 12)." } } },
        { 20, "Groupes et distance", {
            { "Flèches multiples", "Dès deux monstres, ou pour finir." },
            { "Trait de choc", "Sur un monstre qui vient vers vous." },
            { "Désengagement", "Si le monstre vous prend le familier." },
            { "Tir rapide", "Sur les élites et les monstres qui résistent (niveau 26)." } } },
        { 30, "Courroux bestial", {
            { "Marque du chasseur", "Sur chaque cible." },
            { "Courroux bestial", "Sur les élites et les mauvais pulls." },
            { "Intimidation", "Pour étourdir et garder la menace sur le familier." },
            { "Morsure de serpent", "Sur les monstres qui durent." },
            { "Tir des arcanes", "En recharge." },
            { "Flèches multiples", "En recharge." } } },
        { 60, "Aspect de l'épervier", {
            { "Aspect de l'épervier", "Remplace Aspect du faucon." },
            { "Courroux bestial", "En recharge sur les combats longs." },
            { "Tir des arcanes", "En recharge." },
            { "Flèches multiples", "En recharge." } } },
    } },
    { cle = "precision", nom = "Précision", arbre = 2, paliers = {
        { 1, "Avant le familier", {
            { "Aspect du singe", "En permanence à bas niveau." },
            { "Morsure de serpent", "À l'ouverture." },
            { "Tir des arcanes", "En recharge." } } },
        { 10, "Le familier", {
            { "Aspect du faucon", "En permanence." },
            { "Marque du chasseur", "Sur la cible, avant tout." },
            { "Morsure de serpent", "Sur les monstres qui durent." },
            { "Tir des arcanes", "En recharge." } } },
        { 26, "Tir rapide", {
            { "Tir rapide", "En recharge." },
            { "Tir des arcanes", "En recharge." },
            { "Flèches multiples", "En recharge, dès deux monstres." },
            { "Flèche de dispersion", "Pour éloigner un monstre au contact." } } },
        { 40, "Tir de précision", {
            { "Tir de précision", "En ouverture, puis en recharge." },
            { "Tir rapide", "En recharge." },
            { "Tir des arcanes", "En recharge." },
            { "Flèches multiples", "En recharge." },
            { "Flèche noire", "Sur un monstre qui court vers vous (niveau 50)." } } },
    } },
    { cle = "survie", nom = "Survie", arbre = 3, paliers = {
        { 1, "Avant le familier", {
            { "Aspect du singe", "En permanence." },
            { "Morsure de serpent", "À l'ouverture." },
            { "Attaque du raptor", "Au contact." } } },
        { 16, "Mêlée et pièges", {
            { "Piège d'Immolation", "Posé avant de tirer." },
            { "Attaque du raptor", "En recharge au contact." },
            { "Morsure de la mangouste", "Après chaque esquive de la cible." },
            { "Coupure d'ailes", "Pour ralentir et reprendre la distance." } } },
        { 30, "Contre-attaque", {
            { "Contre-attaque", "Après une parade : elle immobilise la cible." },
            { "Coup de trotteur", "Pour frapper et prendre de la vitesse." },
            { "Attaque du raptor", "En recharge." },
            { "Feindre la mort", "Si un monstre de trop arrive." } } },
    } },
},

ROGUE = {
    { cle = "combat", nom = "Combat", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Attaque sournoise", "Camouflé, dans le dos, pour ouvrir." },
            { "Attaque pernicieuse", "Jusqu'à 3 ou 4 points de combo." },
            { "Eviscération", "Pour finir le monstre." } } },
        { 10, "Débiter", {
            { "Débiter", "Le premier coup de grâce, même à 1 ou 2 points." },
            { "Attaque pernicieuse", "Pour remonter les points de combo." },
            { "Eviscération", "À 5 points, ou pour achever." },
            { "Coup de pied", "Pour interrompre un sort (niveau 12)." } } },
        { 20, "Riposte et Surin", {
            { "Débiter", "Actif en permanence sur les combats qui durent." },
            { "Riposte", "Après chaque parade." },
            { "Attaque pernicieuse", "Pour les points de combo." },
            { "Surin", "Quand l'énergie manque : il en rend (niveau 24)." },
            { "Eviscération", "À 5 points." } } },
        { 30, "Déluge de lames", {
            { "Déluge de lames", "Dès deux monstres." },
            { "Poussée d'adrénaline", "Sur les élites et les mauvais pulls." },
            { "Débiter", "En permanence." },
            { "Attaque pernicieuse", "Pour les points de combo." },
            { "Eviscération", "À 5 points." },
            { "Evasion", "Quand plusieurs monstres vous frappent." } } },
    } },
    { cle = "assassinat", nom = "Assassinat", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Attaque sournoise", "Camouflé, dans le dos." },
            { "Attaque pernicieuse", "Jusqu'à 3 ou 4 points." },
            { "Eviscération", "Pour finir." } } },
        { 10, "Débiter", {
            { "Débiter", "Le premier coup de grâce." },
            { "Attaque pernicieuse", "Pour les points de combo." },
            { "Eviscération", "À 5 points." } } },
        { 20, "Rupture et Garrot", {
            { "Garrot", "Camouflé, à l'ouverture, sur un monstre qui dure." },
            { "Débiter", "D'abord." },
            { "Rupture", "Sur les élites, à 5 points." },
            { "Eviscération", "Sur les monstres normaux." } } },
        { 40, "Estropier", {
            { "Estropier", "Sur une cible empoisonnée : votre générateur de combo." },
            { "Sang froid", "Avant une Eviscération à 5 points." },
            { "Débiter", "En permanence." },
            { "Eviscération", "À 5 points." } } },
    } },
    { cle = "finesse", nom = "Finesse", arbre = 3, paliers = {
        { 1, "Premiers combats", {
            { "Attaque sournoise", "Camouflé, dans le dos." },
            { "Attaque pernicieuse", "Jusqu'à 3 ou 4 points." },
            { "Eviscération", "Pour finir." } } },
        { 18, "Embuscade", {
            { "Embuscade", "Dague en main, camouflé, dans le dos." },
            { "Débiter", "D'abord." },
            { "Attaque pernicieuse", "Pour les points de combo." },
            { "Eviscération", "À 5 points." } } },
        { 30, "Hémorragie", {
            { "Préméditation", "Camouflé, avant l'ouverture : deux points de combo offerts." },
            { "Hémorragie", "Votre générateur de combo." },
            { "Débiter", "D'abord." },
            { "Eviscération", "À 5 points." } } },
        { 40, "Marque de mort", {
            { "Frappe fantomatique", "Sur un monstre qui frappe fort : esquive en plus." },
            { "Hémorragie", "Pour les points de combo." },
            { "Marque de mort", "À 5 points, sur les élites." },
            { "Eviscération", "À 5 points, sur les monstres normaux." } } },
    } },
},

PRIEST = {
    { cle = "ombre", nom = "Ombre", arbre = 3, paliers = {
        { 1, "Premiers combats", {
            { "Châtiment", "Pour ouvrir." },
            { "Mot de l'ombre : Douleur", "Sur chaque monstre (niveau 4)." },
            { "Mot de pouvoir : Bouclier", "Avant le contact (niveau 6)." } } },
        { 10, "Attaque mentale", {
            { "Mot de pouvoir : Bouclier", "Sur vous, avant le pull." },
            { "Attaque mentale", "Pour ouvrir." },
            { "Mot de l'ombre : Douleur", "Juste après." },
            { "Châtiment", "Pour finir, ou la baguette pour garder la mana." } } },
        { 20, "Fouet mental", {
            { "Mot de pouvoir : Bouclier", "Sur vous, avant le pull." },
            { "Attaque mentale", "Pour ouvrir." },
            { "Mot de l'ombre : Douleur", "Juste après." },
            { "Fouet mental", "Pour finir et ralentir." },
            { "Etreinte vampirique", "Sur les élites et les combats longs." } } },
        { 40, "Forme d'Ombre", {
            { "Forme d'Ombre", "En permanence : plus de dégâts, moins de dégâts subis." },
            { "Etreinte vampirique", "D'abord sur chaque cible qui dure." },
            { "Mot de l'ombre : Douleur", "Ensuite." },
            { "Attaque mentale", "En recharge." },
            { "Fouet mental", "Pour combler et finir." },
            { "Silence", "Sur un lanceur de sorts." } } },
    } },
    { cle = "discipline", nom = "Discipline", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Châtiment", "Pour ouvrir." },
            { "Mot de l'ombre : Douleur", "Sur chaque monstre." },
            { "Mot de pouvoir : Bouclier", "Avant le contact." } } },
        { 10, "Attaque mentale", {
            { "Mot de pouvoir : Bouclier", "Sur vous, avant le pull." },
            { "Attaque mentale", "Pour ouvrir." },
            { "Mot de l'ombre : Douleur", "Juste après." },
            { "Châtiment", "Pour finir." } } },
        { 20, "Flammes sacrées", {
            { "Flammes sacrées", "Pour ouvrir : dégâts et brûlure." },
            { "Mot de l'ombre : Douleur", "Juste après." },
            { "Châtiment", "Pour finir." },
            { "Plan d'urgence", "Sur vous avant un gros pull." } } },
        { 30, "Pénitence", {
            { "Pénitence", "Dégâts sur un ennemi, soin sur un allié." },
            { "Infusion de puissance", "Sur les élites." },
            { "Flammes sacrées", "Pour ouvrir." },
            { "Châtiment", "Pour combler." } } },
    } },
    { cle = "sacre", nom = "Sacré", arbre = 2, paliers = {
        { 1, "Soigner en groupe", {
            { "Soins inférieurs", "Le soin de base." },
            { "Rénovation", "Sur le tank, à entretenir (niveau 8)." },
            { "Mot de pouvoir : Bouclier", "Avant les gros coups." } } },
        { 20, "Soins rapides", {
            { "Soins", "Pour entretenir sans vider la mana." },
            { "Soins rapides", "Pour les urgences." },
            { "Rénovation", "Sur le tank." },
            { "Dissipation de la magie", "Sur les affaiblissements." } } },
        { 30, "Prière de soins", {
            { "Prière de soins", "Quand tout le groupe prend des dégâts." },
            { "Soins", "Pour entretenir." },
            { "Rénovation", "Sur le tank." },
            { "Nova sacrée", "Pour les petits dégâts de groupe." } } },
        { 40, "Soins supérieurs", {
            { "Soins supérieurs", "Sur le tank, pour les gros dégâts." },
            { "Rénovation", "Sur le tank." },
            { "Prière de soins", "Dégâts de groupe." },
            { "Esprit de rédemption", "Talent passif : mort, vous soignez encore quelques secondes." } } },
    } },
},

SHAMAN = {
    { cle = "amelioration", nom = "Amélioration", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Arme Croque-roc", "Sur l'arme, en permanence." },
            { "Eclair", "Pour ouvrir." },
            { "Horion de terre", "Pour interrompre ou finir (niveau 4)." } } },
        { 10, "Langue de feu et totems", {
            { "Arme Langue de feu", "Remplace Croque-roc en solo." },
            { "Totem de Force de la Terre", "Posé avant le pull." },
            { "Horion de flammes", "Sur chaque monstre qui dure." },
            { "Horion de terre", "Pour interrompre." } } },
        { 20, "Deux horions", {
            { "Horion de flammes", "Sur chaque monstre." },
            { "Horion de givre", "Sur un monstre qui fuit." },
            { "Totem de Force de la Terre", "Avant le pull." },
            { "Loup fantôme", "Pour courir entre deux packs." } } },
        { 30, "Furie-des-vents", {
            { "Arme Furie-des-vents", "Sur l'arme à deux mains : attaques supplémentaires." },
            { "Rage long-voyante", "En début de combat." },
            { "Horion de terre", "En recharge." },
            { "Totem Furie-des-vents", "En groupe, pour la mêlée (niveau 32)." },
            { "Totem Langue de feu", "Sinon, pour les dégâts de feu." } } },
    } },
    { cle = "elementaire", nom = "Élémentaire", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Eclair", "Deux ou trois fois pendant que le monstre approche." },
            { "Horion de terre", "Au contact (niveau 4)." } } },
        { 10, "Totem incendiaire", {
            { "Totem incendiaire", "Posé avant le pull." },
            { "Horion de flammes", "Pour ouvrir." },
            { "Eclair", "Pendant l'approche." },
            { "Horion de terre", "Pour finir." } } },
        { 32, "Chaîne d'éclairs", {
            { "Chaîne d'éclairs", "Dès deux monstres, ou en ouverture." },
            { "Horion de flammes", "Sur chaque monstre." },
            { "Eclair", "Pour combler." },
            { "Horion de terre", "Pour interrompre." } } },
        { 40, "Maîtrise de la foudre", {
            { "Maîtrise de la foudre", "Avant un gros pull : Éclair plus rapide, Chaîne sans recharge." },
            { "Chaîne d'éclairs", "En recharge." },
            { "Eclair", "Pour combler." },
            { "Horion de flammes", "Sur les monstres qui durent." } } },
    } },
    { cle = "restauration", nom = "Restauration", arbre = 3, paliers = {
        { 1, "Soigner en groupe", {
            { "Vague de soins", "Le soin de base." },
            { "Totem de Peau de pierre", "Sur le tank (niveau 4)." } } },
        { 20, "Totem guérisseur", {
            { "Vague de soins inférieurs", "Pour les urgences." },
            { "Vague de soins", "Pour entretenir." },
            { "Totem guérisseur", "Pendant tout le combat." } } },
        { 40, "Salve de guérison", {
            { "Salve de guérison", "Dès que plusieurs alliés sont blessés." },
            { "Remous", "Sur le tank, pour renforcer la salve (niveau 50)." },
            { "Vague de soins", "Pour les gros dégâts." },
            { "Rapidité de la nature", "Pour un soin instantané en urgence." } } },
    } },
},

MAGE = {
    { cle = "givre", nom = "Givre", arbre = 3, paliers = {
        { 1, "Premiers combats", {
            { "Boule de feu", "Tant qu'Éclair de givre n'est pas appris." },
            { "Eclair de givre", "Dès le niveau 4 : il ralentit le monstre." },
            { "Trait de feu", "Pour finir en courant." } } },
        { 10, "Nova de givre", {
            { "Eclair de givre", "Deux fois pendant l'approche." },
            { "Nova de givre", "Au contact : le monstre est gelé, reculez." },
            { "Eclair de givre", "Pendant qu'il est gelé." },
            { "Projectiles des arcanes", "Pour finir." } } },
        { 20, "Javelot de glace", {
            { "Eclair de givre", "Pour ouvrir." },
            { "Nova de givre", "Au contact." },
            { "Javelot de glace", "Sur le monstre gelé : dégâts triplés." },
            { "Cône de froid", "Sur un groupe au contact (niveau 26)." },
            { "Bouclier de mana", "Quand plusieurs monstres frappent." } } },
        { 40, "Barrière de glace", {
            { "Barrière de glace", "Avant chaque pull (niveau 46)." },
            { "Eclair de givre", "Pour ouvrir." },
            { "Nova de givre", "Au contact." },
            { "Javelot de glace", "Sur le monstre gelé." },
            { "Morsure du froid", "Pour relancer Nova de givre tout de suite." } } },
    } },
    { cle = "givre_zone", nom = "Givre de zone", arbre = 3, parMode = true, paliers = {
        { 1, "Premiers combats", {
            { "Boule de feu", "Tant qu'Éclair de givre n'est pas appris." },
            { "Eclair de givre", "Dès le niveau 4." } } },
        { 20, "Blizzard", {
            { "Armure de givre", "En permanence." },
            { "Eclair de givre", "Pour attirer le groupe." },
            { "Nova de givre", "Quand le groupe est au contact." },
            { "Blizzard", "Reculez, puis posez-le sur le groupe gelé." },
            { "Cône de froid", "Pour finir les survivants (niveau 26)." } } },
        { 30, "Rassembler plus large", {
            { "Armure de glace", "En permanence." },
            { "Nova de givre", "Sur le groupe rassemblé." },
            { "Blizzard", "Deux fois s'il le faut." },
            { "Explosion des arcanes", "Sur les survivants au contact." },
            { "Transfert", "Si le groupe vous rattrape." } } },
        { 46, "Barrière de glace", {
            { "Barrière de glace", "Avant chaque grand rassemblement." },
            { "Nova de givre", "Sur le groupe." },
            { "Blizzard", "Sur le groupe gelé." },
            { "Morsure du froid", "Pour une seconde Nova de givre." },
            { "Cône de froid", "Pour finir." } } },
    } },
    { cle = "feu", nom = "Feu", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Boule de feu", "Votre sort principal." },
            { "Trait de feu", "Pour finir en courant (niveau 6)." } } },
        { 16, "Choc de flammes", {
            { "Boule de feu", "Pour ouvrir." },
            { "Choc de flammes", "Sur un groupe au contact." },
            { "Trait de feu", "Pour finir." },
            { "Métamorphose", "Sur un second monstre." } } },
        { 24, "Explosion pyrotechnique", {
            { "Explosion pyrotechnique", "Pour ouvrir, de loin." },
            { "Boule de feu", "Ensuite." },
            { "Brûlure", "Pour finir sans incantation." },
            { "Vague explosive", "Sur un groupe au contact (niveau 36)." } } },
        { 40, "Combustion", {
            { "Combustion", "Sur les élites et les gros pulls." },
            { "Explosion pyrotechnique", "Pour ouvrir." },
            { "Boule de feu", "Pour combler." },
            { "Brûlure", "Pour finir." },
            { "Éclair de givrefeu", "Sur un monstre qui court vers vous." } } },
    } },
    { cle = "arcanes", nom = "Arcanes", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Boule de feu", "Votre sort principal." },
            { "Projectiles des arcanes", "Dès le niveau 8." } } },
        { 14, "Explosion des arcanes", {
            { "Projectiles des arcanes", "Pour ouvrir." },
            { "Explosion des arcanes", "Sur un groupe au contact." },
            { "Nova de givre", "Pour reprendre la distance." } } },
        { 30, "Déflagration des arcanes", {
            { "Déflagration des arcanes", "À enchaîner : chaque lancer renforce les sorts, mais coûte plus de mana." },
            { "Projectiles des arcanes", "Pour laisser retomber le coût." },
            { "Présence spirituelle", "Pour un sort instantané." } } },
        { 40, "Pouvoir des arcanes", {
            { "Pouvoir des arcanes", "Sur les élites : 30 % de dégâts en plus." },
            { "Déflagration des arcanes", "À enchaîner pendant Pouvoir des arcanes." },
            { "Projectiles des arcanes", "Pour combler." } } },
    } },
},

WARLOCK = {
    { cle = "affliction", nom = "Affliction", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Immolation", "Pour ouvrir." },
            { "Corruption", "Dès le niveau 4." },
            { "Trait de l'ombre", "Pour finir." } } },
        { 8, "Plaies", {
            { "Plaie d'agonie", "Sur chaque monstre qui dure." },
            { "Corruption", "Sur chaque monstre." },
            { "Peur", "Pour éloigner un second monstre." },
            { "Connexion", "Entre deux combats, la vie contre la mana." } } },
        { 14, "Drain de vie", {
            { "Corruption", "D'abord." },
            { "Plaie d'agonie", "Ensuite." },
            { "Drain de vie", "Pendant que le familier tient le monstre." },
            { "Siphon d'âme", "Sur les derniers points de vie, pour un fragment." } } },
        { 40, "Siphon de vie et Calvaire", {
            { "Siphon de vie", "Sur chaque monstre." },
            { "Corruption", "Sur chaque monstre." },
            { "Plaie d'agonie", "Sur chaque monstre." },
            { "Calvaire", "Sur les élites." },
            { "Drain de vie", "Pour combler." } } },
    } },
    { cle = "demonologie", nom = "Démonologie", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Immolation", "Pour ouvrir." },
            { "Corruption", "Dès le niveau 4." },
            { "Trait de l'ombre", "Pour finir." } } },
        { 10, "Le marcheur du Vide", {
            { "Corruption", "Le marcheur prend le monstre." },
            { "Plaie d'agonie", "Ensuite." },
            { "Trait de l'ombre", "Pour combler." },
            { "Drain de vie", "Pour vous soigner (niveau 14)." } } },
        { 30, "Domination corrompue", {
            { "Domination corrompue", "Pour réinvoquer un démon instantanément en plein combat." },
            { "Corruption", "Sur chaque monstre." },
            { "Plaie d'agonie", "Sur chaque monstre." },
            { "Drain de vie", "Pour combler." } } },
    } },
    { cle = "destruction", nom = "Destruction", arbre = 3, paliers = {
        { 1, "Premiers combats", {
            { "Immolation", "Pour ouvrir." },
            { "Trait de l'ombre", "Votre sort principal." } } },
        { 24, "Brûlure de l'ombre", {
            { "Immolation", "Pour ouvrir." },
            { "Trait de l'ombre", "Votre sort principal." },
            { "Brûlure de l'ombre", "Pour finir sans incantation." } } },
        { 32, "Conflagration", {
            { "Immolation", "Pour ouvrir." },
            { "Conflagration", "Juste après Immolation." },
            { "Trait de l'ombre", "Pour combler." },
            { "Brûlure de l'ombre", "Pour finir." } } },
        { 50, "Incinérer", {
            { "Immolation", "Pour ouvrir." },
            { "Incinérer", "Sur une cible brûlée : 25 % de dégâts en plus." },
            { "Conflagration", "En recharge." },
            { "Brûlure de l'ombre", "Pour finir." } } },
    } },
},

DRUID = {
    { cle = "farouche", nom = "Combat farouche", arbre = 2, paliers = {
        { 1, "Premiers combats", {
            { "Colère", "Pour ouvrir." },
            { "Eclat lunaire", "Pendant l'approche (niveau 4)." },
            { "Récupération", "Entre deux combats." } } },
        { 10, "Forme d'ours", {
            { "Forme d'ours", "Au contact." },
            { "Rugissement démoralisant", "Dès l'entrée en forme." },
            { "Mutiler", "Avec la rage qui reste." },
            { "Enrager", "Pour démarrer avec de la rage (niveau 12)." } } },
        { 20, "Forme de félin", {
            { "Rôder", "Pour approcher sans être vu." },
            { "Lambeau", "Dans le dos, en ouverture." },
            { "Griffe", "Jusqu'à 3 points de combo." },
            { "Déchirure", "Sur un monstre qui dure." } } },
        { 24, "Griffure et Morsure féroce", {
            { "Rôder", "Pour approcher." },
            { "Griffure", "En ouverture, puis sur chaque monstre qui dure." },
            { "Griffe", "Jusqu'à 5 points de combo." },
            { "Morsure féroce", "À 5 points, pour finir." },
            { "Ravage", "En ouverture dès le niveau 32." } } },
        { 40, "Ours redoutable", {
            { "Forme d'ours redoutable", "Pour tanker les donjons." },
            { "Lacérer", "En recharge : menace sur la cible." },
            { "Balayage", "Sur un groupe." },
            { "Mutiler", "Avec la rage qui reste." } } },
    } },
    { cle = "equilibre", nom = "Équilibre", arbre = 1, paliers = {
        { 1, "Premiers combats", {
            { "Colère", "Votre sort principal." },
            { "Eclat lunaire", "Sur chaque monstre (niveau 4)." } } },
        { 20, "Feu stellaire", {
            { "Feu stellaire", "Pour ouvrir, de loin." },
            { "Eclat lunaire", "Juste après." },
            { "Colère", "Pour finir." },
            { "Sarments", "Pour garder un monstre à distance." } } },
        { 30, "Essaim d'insectes", {
            { "Lucioles", "Sur la cible, avant tout." },
            { "Feu stellaire", "Pour ouvrir." },
            { "Essaim d'insectes", "Sur chaque monstre qui dure." },
            { "Eclat lunaire", "Ensuite." },
            { "Colère", "Pour combler." } } },
        { 40, "Forme de sélénien", {
            { "Forme de sélénien", "En permanence." },
            { "Feu stellaire", "Pour ouvrir." },
            { "Essaim d'insectes", "Sur chaque monstre." },
            { "Eclat lunaire", "Sur chaque monstre." },
            { "Ouragan", "Sur un groupe." } } },
    } },
    { cle = "restauration", nom = "Restauration", arbre = 3, paliers = {
        { 1, "Soigner en groupe", {
            { "Récupération", "Sur le tank, à entretenir." },
            { "Toucher guérisseur", "Pour les gros dégâts." } } },
        { 12, "Rétablissement", {
            { "Rétablissement", "Soin rapide, puis soin sur la durée." },
            { "Récupération", "Sur le tank." },
            { "Toucher guérisseur", "Pour les gros dégâts." } } },
        { 40, "Croissance sauvage", {
            { "Croissance sauvage", "Dès que le groupe prend des dégâts (niveau 50)." },
            { "Récupération", "Sur le tank." },
            { "Prompte guérison", "Pour une urgence." },
            { "Rapidité de la nature", "Pour un Toucher guérisseur instantané." } } },
    } },
},
}

-- Modes du carnet qui ne suivent pas l'arbre le plus rempli de leur modèle.
ns.ROTATIONS_MODES = {
    PALADIN = { montee = "shockadin", pve = "shockadin", pvp = "shockadin" },
    MAGE = { aoe = "givre_zone" },
}
