/**
 * Point d'entrée unique du module de veille.
 * Les pages du site n'importent RIEN d'autre que ce fichier (voir CLAUDE.md).
 */

export type { Article, SourceCitee, Statut } from "./types";
export type { Modifications } from "./articles/depot";
export type { Revue, BilanPassage, EtatRedaction } from "./passage";

export {
  lirePublie,
  lireParSlug,
  listerPublies,
  compterPublies,
  rechercherPublies,
  listerPourPlan,
  listerPourAdmin,
  compterParRubrique,
  lireParId,
  creerBrouillon,
  modifier,
  publier,
  changerStatut,
  relancerRelais,
  ErreurPublication,
} from "./articles/depot";
export { verifierPublication, sourcesPubliees, AVIS_MINIMUM } from "./articles/publication";
export { markdownVersHtml } from "./rendu/html";
export { lienFrancais, nomLangue, type LienSource, type ModeLien } from "./rendu/liens";
export { themeDe, rechercherDossiers, etatDossier } from "./passage";
export { DOSSIERS } from "@/config/dossiers";
export { selectionVariee } from "./collecte/themes";
export { derniereRevue, etatRedaction, preparerRedaction, redigerSujets, MAX_PAR_LANCEMENT } from "./passage";
export { urlArticle, messageFacebook, requeteFacebook, urlMedia, imagePostFacebook } from "./facebook/relais";
export { texteReseau, longueurX, texteVideoCourte, type VideoCourte } from "./reseaux/textes";
export { videoReel, ErreurVideo, DUREE_REEL_S } from "./reels/video";
export { obtenirVideo, lireVideoStockee, etatVideo, demanderVideo } from "./reels/stockage";
export type { EtatVideo } from "./reels/stockage";
export { urlAutorisationTiktok, connecterTiktok, urlRetourTiktok } from "./reseaux/tiktok";
export { lireJeton, supprimerJeton } from "./reseaux/jetons";
export { compteInstagram } from "./reseaux/instagram";
export { definirImage, enregistrerAvisPropose, renseignerImage } from "./articles/depot";
export { proposerAvis, proposerLegende, nettoyerLegende, proposerTexteFacebook, nettoyerTexteFacebook } from "./redaction/redacteur";
// Version anglaise des articles.
export { lirePublieEn, listerPubliesEn, compterPubliesEn, compterParRubriqueEn, listerTraduitsPourPlan, rechercherPubliesEn } from "./articles/depot";
export { lireTraduction, enregistrerTraduction, supprimerTraduction, empreinte as empreinteTraduction } from "./traduction/depot";
export type { Traduction } from "./traduction/depot";
export { traduireArticle } from "./traduction/traducteur";
export { enregistrerImage, lireImage, ErreurImage, TAILLE_MAX_OCTETS, LARGEUR_MIN } from "./medias/images";
import { config as configVeille } from "./config";
export const brouillonsParJour = (): number => configVeille.brouillonsParJour();
export { COOKIE_SESSION, DUREE_SESSION_S, creerJeton, jetonValide, motDePasseCorrect } from "./auth/session";

// Base d'objets (wago.tools).
export type { Objet, ObjetResume, Categorie, FiltresObjets, EtatBase, LangueObjets } from "./objets/depot";
export { categoriesObjets, chercherObjets, lireObjet, objetsParIds, iconeObjet, iconeFichier, objetsParNoms, type ObjetDOrigine, etatBase, listerObjetsPourPlan, recettesObjet, OBJETS_PAR_PAGE } from "./objets/depot";
export { iconeObjetOrigine, iconesOrigine, majIconesOrigine, type BilanIconesOrigine } from "./objets/origine";
export type { Recette, Composant } from "./objets/depot";
export { NOMS_CARACTERISTIQUES, NOMS_CARACTERISTIQUES_EN, bonusPrincipal } from "./objets/caracteristiques";
export type { Caracteristique } from "./objets/caracteristiques";
export {
  qualite, qualites, QUALITES, emplacement, lien as lienObjet, classesAutorisees, decouperPrix, prixEnTexte, vitesse as vitesseArme, nomCategorie,
} from "./objets/libelles";

// Statistiques d'audience (sans cookie).
export type { Signal } from "./statistiques/collecte";
export type { Tableau, Compteurs } from "./statistiques/tableau";
export type { StatsFacebook } from "./statistiques/facebook";
export { enregistrerSignal } from "./statistiques/collecte";
export { tableauStatistiques, csvParJour, evolution } from "./statistiques/tableau";
export { statsFacebook } from "./statistiques/facebook";
export { NOMS_SOURCES } from "./statistiques/classement";

// Tableau des guildes.
export type { Guilde, FiltresGuildes, StatutGuilde } from "./guildes/depot";
export type { FicheGuilde } from "./guildes/validation";
export {
  deposerGuilde, guildeParJeton, modifierGuilde, confirmerGuilde, listerGuildes, lireGuilde, guildesARelire, guildesPubliees,
  deciderGuilde, listerGuildesPourPlan, ErreurGuilde, DUREE_VALIDITE_JOURS, empreinteDepot,
} from "./guildes/depot";
export { validerFiche, FACTIONS, TYPES_ROYAUME, OBJECTIFS, ROLES, CLASSES_GUILDE } from "./guildes/validation";

// Où trouver les objets (données communautaires de l'Azeroth d'origine).
export type { OuTrouver, SourceMonstre, SourceDecor, SourceMarchand, SourceQuete, Emplacement } from "./objets/butin";
export { ouTrouver, RANGS, RANGS_EN, sourceDesDonnees } from "./objets/butin";

// Sorts et talents des classes (fichiers du jeu, npm run sorts:jeu → content/sorts-jeu.json).
export type { Specialisation, Sort, Talent, RangSort, TraitRacial, Familiers, FamilleFamilier, TechniqueFamilier } from "./sorts/conversion";

// Comptes joueurs : connexion, Lettre, progression du guide de 1 à 60.
export type { Joueur, CompteInscrit } from "./joueurs/depot";
export type { Inscription } from "./joueurs/validation";
export {
  COOKIE_JOUEUR, DUREE_SESSION_JOUEUR_S, ErreurCompte, creerCompte, connecter, joueurDeSession, fermerSession, modifierCompte,
  changerMotDePasse, supprimerCompte, demanderReinitialisation, reinitialiser, lireProgression, enregistrerProgression, guidesDuJoueur,
  listerComptes,
} from "./joueurs/depot";
export { validerInscription, erreurMotDePasse, normaliserCourriel, cleGuideValide } from "./joueurs/validation";
export { MOT_DE_PASSE_MIN } from "./joueurs/motdepasse";

// Lettre : abonnés en double validation, numéros écrits dans /admin/lettre, envoi par Resend (npm run veille:lettre).
export type { LangueLettre } from "./lettre/messages";
export type { EnvoiLettre, ChiffresAbonnes, LettreParue, AbonneSansCompte } from "./lettre/depot";
export type { ResultatInscription } from "./lettre/expedition";
export { inscrireALaLettre, confirmerAbonnement, desabonnerAdresse, desinscrireParLien, envoyerEssai, expedierLettres } from "./lettre/expedition";
export {
  listerEnvois, lireEnvoi, enregistrerEnvoi, supprimerEnvoi, lancerEnvoi, chiffresAbonnes, importerAbonnes, lettresParues, lettresCarnet, abonnesSansCompte,
} from "./lettre/depot";
export { PAGES_LETTRE, plafondJour } from "./lettre/messages";
// Traduction automatique des Lettres françaises (édition anglaise en brouillon, à relire avant lancement).
export type { OptionsTraductionLettre, ResultatTraductionLettre } from "./lettre/traduction";
export { traduireLettre, traduireLettresEnAttente, empreinteLettre, CONSIGNES_TRADUCTION_LETTRE } from "./lettre/traduction";
/** Ferme la connexion à la base (scripts en ligne de commande hors du module). */
export { fermer as fermerBase } from "./db/pool";


// Courriels du site (Resend) : mot de passe oublié, confirmations, Lettre.
export type { Courriel } from "./courriel/resend";
export { courrielConfigure, envoyerCourriel } from "./courriel/resend";

// Chaîne YouTube : dernières vidéos lues dans le flux public (page « Les vidéos de Jobwow »).
export type { VideoChaine } from "./youtube/chaine";
export { videosChaine, videosDepuisFlux, idChaineValide, etatFluxChaine, TAG_VIDEOS_CHAINE } from "./youtube/chaine";
export { miniatureVideoYoutube, idVideoValide } from "./youtube/miniature";
export type { EtatFlux } from "./youtube/chaine";

// Routes à valider (/admin/probe) : routes de TaverneTrace (/tt site), publiées dans le guide de 1 à 60 sans déploiement.
export type { EtatProbe, LigneProbe, PorteeProbe, ReleveProbe } from "./probe/depot";
export { deposerGuideProbe, guidesProbe, lireGuideProbe, majGuideProbe, publierGuideProbe, decliner as declinerGuideProbe, parcoursProbePublies } from "./probe/depot";

// Butin relevé en jeu par TaverneTrace (/admin/butin) : remplace le butin de l'Azeroth d'origine sur les fiches des donjons.
export type { CreatureReleve, ObjetReleve, ReleveButin, SerieButin } from "./butin/releve";
export { butinReleve, butinReleveInstance, enregistrerReleveButin, lireReleveButin, seriesButin, supprimerSerieButin } from "./butin/releve";
export type { JournalImporte, JournalTrace, LieuTrace } from "./trace/journal";
export { comptesLieuxTrace, enregistrerJournalTrace, journauxTrace, lieuxTrace, lireJournalTrace, supprimerJournalTrace } from "./trace/journal";

// Jeux de la Taverne (config/jeux.ts et table « jeux », /admin/jeux) et vote pour la prochaine porte.
export type { SaisieJeu } from "./jeux/regles";
export { jeuDeVideo, lireRubriques, reunirJeux, verifierJeu } from "./jeux/regles";
export { enregistrerJeu, jeuxVisibles, supprimerJeu, tousLesJeux, voixDesJeux, voterPourJeu } from "./jeux/depot";
