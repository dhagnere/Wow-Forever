import Link from "next/link";
import { SITE } from "@/lib/site";
import { PiedColonnes } from "./PiedColonnes";
import { Medaillon, NomSite } from "./Cadre";
import { ChoixLangue } from "./ChoixLangue";
import { BarreJeu, NavPrincipale } from "./NavPrincipale";

/** Cadre de la version anglaise (/en/) : en-tête, menu et pied de page en anglais. */

function Entete() {
  return (
    <header className="entete">
      <div className="wrap entete-barre">
        <Link href="/en/" className="logo logo-pile" aria-label="La Taverne Éternelle (The Eternal Tavern), home">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/images/jobwow-192.png" width={48} height={48} alt="" className="logo-portrait" />
          <NomSite />
        </Link>
        <NavPrincipale langue="en" />
        <div className="outils-entete">
          <ChoixLangue langue="en" />
          <Link href="/en/account/" aria-label="My account" data-cta="compte-entete">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><circle cx="12" cy="8" r="4" /><path d="M4 21a8 8 0 0 1 16 0" /></svg>
            <span className="sr-only">My account</span>
          </Link>
          <Link href="/en/search/" aria-label="Search the articles">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><circle cx="11" cy="11" r="7" /><path d="m20 20-3.5-3.5" /></svg>
            <span className="sr-only">Search</span>
          </Link>
          <a href={SITE.facebook} rel="noopener noreferrer" className="reseau" aria-label="Facebook page of La Taverne Éternelle">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="M15 3h-2a4 4 0 0 0-4 4v3H7v4h2v7h4v-7h3l1-4h-4V7a1 1 0 0 1 1-1h2z" /></svg>
          </a>
          {SITE.youtube ? (
            <a href={SITE.youtube} rel="noopener noreferrer" className="reseau" aria-label="YouTube channel of La Taverne Éternelle" data-cta="youtube-entete">
              <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><rect x="2" y="5" width="20" height="14" rx="4" /><path d="m10 9 5 3-5 3z" /></svg>
            </a>
          ) : null}
          <Link href="/en/newsletter/" className="btn btn-or lettre-bouton" data-cta="lettre-entete-en">Get the newsletter</Link>
        </div>
      </div>
      <BarreJeu langue="en" />
    </header>
  );
}

function Pied() {
  return (
    <>
      <footer className="pied">
        <div className="wrap pied-ornement" aria-hidden="true">
          <Medaillon taille={40} />
        </div>
        <PiedColonnes
          langue="en"
          marque={
            <>
              <p className="logo" style={{ fontSize: 20, margin: 0 }}>
                <NomSite />
              </p>
              <p>Every game has its door. We push them all. Guides, bosses and videos by Jobwow.</p>
            </>
          }
        />
        <div className="wrap pied-bas">
          <p>
            Independent fan site, not affiliated with Blizzard Entertainment. World of Warcraft and Warcraft are trademarks of Blizzard Entertainment.
            Game screenshots, maps, icons and names remain the property of Blizzard Entertainment. Path of Exile is a trademark of Grinding Gear Games; this site is neither
            affiliated with nor endorsed by Grinding Gear Games.
          </p>
          <p className="pied-devise">Written by a player, for players ✦</p>
        </div>
      </footer>
    </>
  );
}

export function CadreEn({ children }: { children: React.ReactNode }) {
  return (
    <div lang="en">
      <a href="#contenu" className="sr-only">Skip to content</a>
      <Entete />
      <main id="contenu">{children}</main>
      <Pied />
    </div>
  );
}
