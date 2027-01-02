import Link from "next/link";
import type { Jeu } from "@/config/jeux";
import { PORTES_PAR_RANGEE } from "@/config/jeux";
import { cheminAnglais } from "@/lib/anglais";

type Langue = "fr" | "en";
const interne = (l: string) => l.startsWith("/") && !l.startsWith("//");

/** Lien d'un jeu : page anglaise quand elle existe, nouvel onglet jamais. Une adresse extérieure ne transmet pas de référence. */
export function LienJeu({ href, langue, className, children, cta }: { href: string; langue: Langue; className?: string; children: React.ReactNode; cta?: string }) {
  if (!interne(href)) return <a href={href} rel="noopener noreferrer" className={className} data-cta={cta}>{children}</a>;
  const [chemin, ancre] = href.split("#");
  const cible = langue === "en" ? cheminAnglais(chemin) ?? chemin : chemin;
  return <Link href={ancre ? `${cible}#${ancre}` : cible} className={className} data-cta={cta}>{children}</Link>;
}

const NOMS_EN: Record<string, string> = { "Base d'objets": "Item database", Talents: "Talents", Boss: "Bosses", "Journal vidéo": "Video journal" };

const T = {
  fr: { entrer: "Entrer", voter: "Voter pour ce jeu", bientot: "Porte fermée", prochaine: "Et la prochaine ?", texte: "Cette porte attend son jeu. Dites-nous lequel vous voulez voir ici.", proposer: "Proposer un jeu", jeux: "Les jeux de la Taverne" },
  en: { entrer: "Enter", voter: "Vote for this game", bientot: "Closed door", prochaine: "What's next?", texte: "One door is still waiting for its game. Tell us which one you want to see here.", proposer: "Suggest a game", jeux: "The Tavern's games" },
} as const;

/** Grandes portes de l'accueil : une par jeu visible, cinq par rangée, et une porte libre tant qu'aucun jeu n'est annoncé. */
export function Portes({ jeux, langue = "fr" }: { jeux: Jeu[]; langue?: Langue }) {
  const t = T[langue];
  const base = langue === "en" ? "/en/games/" : "/jeux/";
  const libre = !jeux.some((j) => j.etat === "annonce") && jeux.length < PORTES_PAR_RANGEE;
  const rangees: Jeu[][] = [];
  for (let i = 0; i < jeux.length; i += PORTES_PAR_RANGEE) rangees.push(jeux.slice(i, i + PORTES_PAR_RANGEE));
  return (
    <section id="jeux" aria-label={t.jeux}>
      {rangees.map((r, n) => (
        <div key={n} className={`portes${r.length > 3 ? " portes-serrees" : ""}`}>
          {r.map((j) => (
            <article key={j.slug} className={`porte${j.etat === "annonce" ? " porte-fermee" : ""}`} style={{ ["--jeu" as string]: j.couleur }}>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={j.image} alt={j.imageAlt} style={{ objectPosition: j.cadrage }} fetchPriority={n === 0 ? "high" : undefined} />
              <div className="porte-texte">
                <h2><Link href={j.etat === "ouvert" ? `${base}${j.slug}/` : `${base}#vote`}>{j.nom}</Link></h2>
                <p>{langue === "en" ? j.accrocheEn || j.accroche : j.accroche}</p>
                <div className="porte-liens">
                  {j.etat === "ouvert" ? (
                    <>
                      <Link href={`${base}${j.slug}/`} className="porte-bouton porte-entrer" data-cta={`porte-${j.slug}`}>{t.entrer}</Link>
                      {j.rubriques.slice(0, 2).map((x) => (
                        <LienJeu key={x.lien} href={x.lien} langue={langue} className="porte-bouton" cta={`porte-${j.slug}-rubrique`}>{langue === "en" ? NOMS_EN[x.titre] ?? x.titre : x.titre}</LienJeu>
                      ))}
                    </>
                  ) : (
                    <Link href={`${base}#vote`} className="porte-bouton" data-cta={`vote-${j.slug}`}>{t.voter}</Link>
                  )}
                </div>
              </div>
            </article>
          ))}
          {libre && n === rangees.length - 1 ? (
            <article className="porte porte-fermee porte-libre">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src="/images/kit/arbre-geant-entoure-de-lumiere-bleue-800.jpg" alt="" loading="lazy" />
              <div className="porte-texte">
                <h2>{t.prochaine}</h2>
                <p>{t.texte}</p>
                <div className="porte-liens"><Link href={langue === "en" ? "/en/contact/" : "/contact/"} className="porte-bouton" data-cta="proposer-jeu">{t.proposer}</Link></div>
              </div>
            </article>
          ) : null}
        </div>
      ))}
    </section>
  );
}

/** Étiquette de couleur d'un jeu. */
export function EtiquetteJeu({ jeu, children }: { jeu: Pick<Jeu, "nom" | "couleur">; children?: React.ReactNode }) {
  return <span className="tag-jeu" style={{ background: jeu.couleur }}>{children ?? jeu.nom}</span>;
}
