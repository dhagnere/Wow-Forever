import Link from "next/link";
import { BarreJeu, NavPrincipale } from "./NavPrincipale";
import { SITE } from "@/lib/site";
import { PiedColonnes } from "./PiedColonnes";
import { ChoixLangue, SuggestionAnglais } from "./ChoixLangue";

/** Enseigne de la Taverne (chope et sablier), décorative : le nom du site est écrit à côté. */
export function Medaillon({ taille }: { taille: number }) {
  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img src="/images/enseigne-taverne.svg" width={Math.round((taille * 240) / 228)} height={taille} alt="" className="logo-medaillon" />
  );
}

export function NomSite() {
  return <span className="logo-texte">LA TAVERNE <span>ÉTERNELLE</span></span>;
}

export function Entete() {
  return (
    <header className="entete">
      <div className="wrap entete-barre">
        <Link href="/" className="logo logo-pile" aria-label="La Taverne Éternelle, accueil">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/images/jobwow-192.png" width={48} height={48} alt="" className="logo-portrait" />
          <NomSite />
        </Link>
        <NavPrincipale />
        <div className="outils-entete">
          <ChoixLangue langue="fr" />
          <Link href="/compte/" aria-label="Mon compte" data-cta="compte-entete">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><circle cx="12" cy="8" r="4" /><path d="M4 21a8 8 0 0 1 16 0" /></svg>
            <span className="sr-only">Mon compte</span>
          </Link>
          <Link href="/recherche/" aria-label="Rechercher dans les articles">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><circle cx="11" cy="11" r="7" /><path d="m20 20-3.5-3.5" /></svg>
            <span className="sr-only">Rechercher</span>
          </Link>
          <a href={SITE.facebook} rel="noopener noreferrer" className="reseau" aria-label="Page Facebook de la Taverne Éternelle">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="M15 3h-2a4 4 0 0 0-4 4v3H7v4h2v7h4v-7h3l1-4h-4V7a1 1 0 0 1 1-1h2z" /></svg>
          </a>
          {SITE.youtube ? (
            <a href={SITE.youtube} rel="noopener noreferrer" className="reseau" aria-label="Chaîne YouTube de la Taverne Éternelle" data-cta="youtube-entete">
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><rect x="2" y="5" width="20" height="14" rx="4" /><path d="m10 9 5 3-5 3z" /></svg>
            </a>
          ) : null}
          <Link href="/lettre/" className="btn btn-or lettre-bouton" data-cta="lettre-entete">Recevoir la Lettre</Link>
        </div>
      </div>
      <BarreJeu />
    </header>
  );
}

export function Pied() {
  return (
    <>
      <footer className="pied">
        <div className="wrap pied-ornement" aria-hidden="true">
          <Medaillon taille={40} />
        </div>
        <PiedColonnes
          marque={
            <>
              <p className="logo" style={{ fontSize: 20, margin: 0 }}>
                <NomSite />
              </p>
              <p>{SITE.signature} Guides, boss et vidéos en français, par Jobwow.</p>
            </>
          }
        />
        <div className="wrap pied-bas">
          <p>
            {SITE.mentionBlizzard} {SITE.mentionGgg} Les images des jeux restent la propriété de leurs éditeurs. Certains liens
            sont affiliés : ils peuvent rapporter une commission au site, sans surcoût pour vous.
          </p>
          <p className="pied-devise">Écrit par un joueur, pour les joueurs ✦</p>
        </div>
      </footer>
    </>
  );
}

export function SiteCadre({ children }: { children: React.ReactNode }) {
  return (
    <>
      <a href="#contenu" className="sr-only">Aller au contenu</a>
      <Entete />
      <SuggestionAnglais />
      <main id="contenu">{children}</main>
      <Pied />
    </>
  );
}
