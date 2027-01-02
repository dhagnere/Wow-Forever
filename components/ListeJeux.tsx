import Link from "next/link";
import { jeuxVisibles, voixDesJeux } from "@/modules/veille";
import { Portes } from "@/components/Jeux";
import { voter } from "@/app/(site)/jeux/actions";
import { joueurConnecte } from "@/lib/joueur";

const TXT = {
  fr: { titre: "Les jeux de la Taverne", chapo: "Une porte, une salle : ses guides, ses vidéos, ses nouvelles. Celles qui sont fermées attendent votre voix.", vote: "Quelle porte ouvrir ensuite ?", regle: "Une voix par compte, que vous pouvez changer quand vous voulez.", choisir: "Voter", mien: "Votre voix", connexion: "Se connecter pour voter", aucun: "Aucun jeu n'est encore soumis au vote.", proposer: "Proposer le vôtre", merci: "Votre voix est comptée.", perdu: "Ce jeu n'est plus soumis au vote.", voix: (n: number) => `${n} voix` },
  en: { titre: "The Tavern's games", chapo: "One door, one room: its guides, its videos, its news. The closed ones are waiting for your vote.", vote: "Which door should open next?", regle: "One vote per account, and you can change it whenever you like.", choisir: "Vote", mien: "Your vote", connexion: "Sign in to vote", aucun: "No game is up for a vote yet.", proposer: "Suggest yours", merci: "Your vote has been counted.", perdu: "This game is no longer up for a vote.", voix: (n: number) => `${n} vote${n === 1 ? "" : "s"}` },
};

/** Page /jeux/ : toutes les portes, et le vote pour la prochaine (compte obligatoire, une voix). */
export async function ListeJeux({ langue = "fr", vote }: { langue?: "fr" | "en"; vote?: string }) {
  const t = TXT[langue];
  const en = langue === "en";
  const [jeux, joueur] = await Promise.all([jeuxVisibles(), joueurConnecte()]);
  const annonces = jeux.filter((j) => j.etat === "annonce");
  const voix = await voixDesJeux(joueur?.id ?? null);
  const classes = [...annonces].sort((a, b) => (voix.parJeu[b.slug] ?? 0) - (voix.parJeu[a.slug] ?? 0));
  const retour = en ? "/en/games/" : "/jeux/";
  return (
    <>
      <section className="portail-tete"><h1>{t.titre}</h1><p>{t.chapo}</p></section>
      <Portes jeux={jeux} langue={langue} />
      <section id="vote" className="salle-section" style={{ paddingBottom: 72 }} aria-labelledby="t-vote">
        <h2 id="t-vote" className="salle-titre">{t.vote}</h2>
        {vote === "ok" ? <p className="succes" role="status">{t.merci}</p> : vote === "non" ? <p className="alerte" role="alert">{t.perdu}</p> : null}
        {classes.length ? (
          <>
            <p>{t.regle}</p>
            <ul className="liste-vote">
              {classes.map((j) => (
                <li key={j.slug}>
                  <span><strong>{j.nom}</strong> <span className="doux">{t.voix(voix.parJeu[j.slug] ?? 0)}</span></span>
                  {!joueur ? <Link href={`${en ? "/en/account/" : "/compte/"}?mode=connexion&retour=${encodeURIComponent(retour)}`} className="btn btn-contour">{t.connexion}</Link>
                    : voix.maVoix === j.slug ? <strong className="tag-jeu">{t.mien}</strong>
                    : <form action={voter}><input type="hidden" name="jeu" value={j.slug} /><input type="hidden" name="langue" value={langue} /><button type="submit" className="btn btn-or" data-cta={`voix-${j.slug}`}>{t.choisir}</button></form>}
                </li>
              ))}
            </ul>
          </>
        ) : <p>{t.aucun} <Link href={en ? "/en/contact/" : "/contact/"}>{t.proposer}</Link>.</p>}
      </section>
    </>
  );
}
