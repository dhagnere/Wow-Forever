"use client";

import Link from "next/link";
import { useState } from "react";

export interface Nouvelle {
  cle: string;
  href: string;
  titre: string;
  image: string;
  /** Slug, nom et couleur du jeu ; null quand on ne sait pas à quel jeu la ranger. */
  jeu: { slug: string; nom: string; couleur: string } | null;
  genre: string;
  date: string;
}

/** « Ce soir à la Taverne » : vidéos et articles de tous les jeux, filtrés par jeu sans recharger la page. */
export function FilTaverne({ nouvelles, langue = "fr" }: { nouvelles: Nouvelle[]; langue?: "fr" | "en" }) {
  const [choix, setChoix] = useState("");
  const jeux = [...new Map(nouvelles.flatMap((n) => (n.jeu ? [[n.jeu.slug, n.jeu] as const] : []))).values()];
  const retenues = nouvelles.filter((n) => !choix || n.jeu?.slug === choix);
  // La grande carte vaut quatre cases : cinq ou neuf nouvelles remplissent des rangées entières.
  const liste = retenues.slice(0, retenues.length >= 9 ? 9 : 5);
  const filtres = [{ slug: "", nom: langue === "en" ? "All" : "Tout" }, ...jeux];
  return (
    <>
      <div className="fil-tete">
        <h2 id="t-fil">{langue === "en" ? "Tonight at the Tavern" : "Ce soir à la Taverne"}</h2>
        {jeux.length > 1 ? (
          <div className="fil-filtres" role="group" aria-label={langue === "en" ? "Filter by game" : "Filtrer par jeu"}>
            {filtres.map((f) => (
              <button key={f.slug} type="button" aria-pressed={choix === f.slug} onClick={() => setChoix(f.slug)} data-cta={`fil-${f.slug || "tout"}`}>{f.nom}</button>
            ))}
          </div>
        ) : null}
      </div>
      <div className="fil-grille" aria-live="polite">
        {liste.map((n, i) => {
          const contenu = (
            <>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={n.image} alt="" loading="lazy" />
              <span className="fil-corps">
                <span className="fil-meta">{n.jeu ? <span className="tag-jeu" style={{ background: n.jeu.couleur }}>{n.jeu.nom}</span> : null}<span>{n.genre}{n.date ? `, ${n.date}` : ""}</span></span>
                <strong>{n.titre}</strong>
              </span>
            </>
          );
          const classe = i === 0 ? "fil-carte fil-grande" : "fil-carte";
          return n.href.startsWith("/")
            ? <Link key={n.cle} href={n.href} className={classe}>{contenu}</Link>
            : <a key={n.cle} href={n.href} rel="noopener noreferrer" className={classe} data-cta="fil-video">{contenu}</a>;
        })}
      </div>
    </>
  );
}
