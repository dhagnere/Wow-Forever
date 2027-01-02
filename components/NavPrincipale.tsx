"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { JEUX } from "@/config/jeux";
import { Decompte } from "./Decompte";

interface Lien { href: string; label: string; detail?: string }
interface Groupe { label: string; prefixe: string[]; liens: Lien[]; jeux?: boolean }
type Entree = (Lien & { prefixe: string[] }) | Groupe;
type Langue = "fr" | "en";

/** Barre de la Taverne, la même partout. Le groupe « jeux » reçoit la liste des jeux visibles. */
const MENU: Record<Langue, Entree[]> = {
  fr: [
  { label: "Les jeux", prefixe: [], jeux: true, liens: [] },
  { href: "/carnet/videos/", label: "Vidéos", prefixe: ["/carnet/videos"] },
  { href: "/actualites/", label: "Actualités", prefixe: ["/actualites", "/articles", "/rubriques"] },
  {
    label: "Le Comptoir",
    prefixe: ["/carnet", "/calendrier", "/lettre", "/communaute", "/guildes", "/a-propos"],
    liens: [
      { href: "/carnet/", label: "Le Carnet de Jobwow", detail: "Le récit, semaine après semaine" },
      { href: "/calendrier/", label: "Calendrier", detail: "Raids, Hardcore, été 2027" },
      { href: "/lettre/", label: "La Lettre de la Taverne", detail: "Chaque dimanche à 10 h" },
      { href: "/guildes/", label: "Tableau des guildes", detail: "Les guildes francophones qui recrutent" },
      { href: "/communaute/", label: "Communauté", detail: "Où nous retrouver" },
      { href: "/a-propos/", label: "Qui est Jobwow ?", detail: "Le tavernier et sa charte" },
    ],
  },
  ],
  en: [
  { label: "Games", prefixe: [], jeux: true, liens: [] },
  { href: "/en/notebook/videos/", label: "Videos", prefixe: ["/en/notebook/videos"] },
  { href: "/en/news/", label: "News", prefixe: ["/en/news", "/en/topics", "/en/articles"] },
  {
    label: "The Bar",
    prefixe: ["/en/notebook", "/en/newsletter", "/en/guilds", "/en/calendar", "/en/community", "/en/about"],
    liens: [
      { href: "/en/notebook/", label: "Jobwow's notebook", detail: "The story, week after week" },
      { href: "/en/calendar/", label: "Calendar", detail: "Raids, Hardcore, summer 2027" },
      { href: "/en/newsletter/", label: "The Tavern's newsletter", detail: "Every Sunday at 10 am" },
      { href: "/en/guilds/", label: "Guild board", detail: "French-speaking guilds recruiting" },
      { href: "/en/community/", label: "Community", detail: "Where to find us" },
      { href: "/en/about/", label: "Who is Jobwow?", detail: "The innkeeper and his charter" },
    ],
  },
  ],
};

/** Barre d'un jeu, sous la première, sur toutes les pages de ce jeu. Un jeu ajouté depuis /admin/jeux n'en a pas. */
const SALLES: { slug: string; menu: Record<Langue, Entree[]> }[] = [
  {
    slug: "wow-forever",
    menu: {
  fr: [
  {
    label: "Guides",
    prefixe: ["/guides", "/addon"],
    liens: [
      { href: "/guides/parcours/", label: "Guide de 1 à 60", detail: "Quête par quête, pour votre race et votre classe" },
      { href: "/addon/", label: "Addon TaverneRoutes", detail: "Le guide dans le jeu, sur demande" },
      { href: "/guides/bien-demarrer/", label: "Bien débuter", detail: "Race, classe, zone, premiers métiers" },
      { href: "/guides/zones-de-depart/", label: "Zones de départ", detail: "Où commence chaque race" },
      { href: "/guides/zones-par-niveau/", label: "Zones par niveau", detail: "Toutes les zones, de 1 à 60" },
      { href: "/guides/quetes-de-classe/", label: "Quêtes de classe", detail: "Chaînes, donneurs et récompenses" },
      { href: "/guides/liste-des-donjons/", label: "Liste des donjons", detail: "Donjons et raids par niveau" },
    ],
  },
  {
    label: "Explorer",
    prefixe: ["/classes", "/races", "/zones", "/donjons", "/base-de-donnees", "/cartes"],
    liens: [
      { href: "/classes/", label: "L'Armurerie · Classes", detail: "Sorts, talents et calculateur" },
      { href: "/races/", label: "Le Registre · Races", detail: "Traits raciaux, combinaisons" },
      { href: "/races/skyborne/", label: "Skyborne", detail: "La nouvelle race jouable" },
      { href: "/zones/", label: "La Salle des cartes · Zones", detail: "Les nouvelles terres de Forever" },
      { href: "/cartes/", label: "Cartes du monde", detail: "Kalimdor, Royaumes de l'Est, Zéphras" },
      { href: "/donjons/", label: "La Cave · Donjons et raids", detail: "Boss, butin, entrées" },
      { href: "/base-de-donnees/", label: "Base d'objets", detail: "Tous les objets du jeu, en français" },
    ],
  },
  ],
  en: [
  {
    label: "Guides",
    prefixe: ["/en/leveling-guide", "/en/guides", "/en/addon"],
    liens: [
      { href: "/en/leveling-guide/", label: "Leveling guide 1-60", detail: "Quest by quest, for your race and class" },
      { href: "/en/addon/", label: "TaverneRoutes addon", detail: "The guide in the game, on request" },
      { href: "/en/leveling-guide/#alliance", label: "Alliance and Horde routes", detail: "Zones in order, from 1 to 60" },
      { href: "/en/guides/getting-started/", label: "Getting started", detail: "Launch, subscription, class, race" },
      { href: "/en/guides/starting-zones/", label: "Starting zones", detail: "Where each race begins" },
      { href: "/en/guides/zones-by-level/", label: "Zones by level", detail: "Every zone, from 1 to 60" },
      { href: "/en/guides/class-quests/", label: "Class quests", detail: "Chains, quest givers and rewards" },
      { href: "/en/guides/dungeon-list/", label: "Dungeon list", detail: "Dungeons and raids by level" },
    ],
  },
  {
    label: "Explore",
    prefixe: ["/en/classes", "/en/races", "/en/maps", "/en/item-database", "/en/zones", "/en/dungeons"],
    liens: [
      { href: "/en/classes/", label: "The Armoury · Classes", detail: "Spells, talents, calculator" },
      { href: "/en/races/", label: "The Register · Races", detail: "Racial traits, Skyborne included" },
      { href: "/en/races/skyborne/", label: "Skyborne", detail: "The new playable race" },
      { href: "/en/zones/", label: "The Map Room · Zones", detail: "Forever's new lands" },
      { href: "/en/maps/", label: "World maps", detail: "Kalimdor, Eastern Kingdoms, Zephras Isle" },
      { href: "/en/dungeons/", label: "The Cellar · Dungeons and raids", detail: "Bosses, loot, entrances" },
      { href: "/en/item-database/", label: "Item database", detail: "Every item in the game" },
    ],
  },
  ],
    },
  },
  {
    slug: "path-of-exile-2",
    menu: {
      fr: [
        { href: "/jeux/path-of-exile-2/#campagne", label: "Campagne", prefixe: [] },
        { href: "/jeux/path-of-exile-2/#boss", label: "Boss", prefixe: ["/jeux/path-of-exile-2/boss"] },
        { href: "/jeux/path-of-exile-2/#videos", label: "Journal vidéo", prefixe: [] },
      ],
      en: [
        { href: "/en/games/path-of-exile-2/#campagne", label: "Campaign", prefixe: [] },
        { href: "/en/games/path-of-exile-2/#boss", label: "Bosses", prefixe: ["/en/games/path-of-exile-2/bosses"] },
        { href: "/en/games/path-of-exile-2/#videos", label: "Video journal", prefixe: [] },
      ],
    },
  },
];

const pageJeu = (slug: string, langue: Langue) => (langue === "en" ? `/en/games/${slug}/` : `/jeux/${slug}/`);
const prefixes = (menu: Entree[]) => menu.flatMap((e) => e.prefixe);
const actif = (chemin: string, prefixe: string[]) => prefixe.some((p) => chemin.startsWith(p));
const salleDe = (chemin: string, langue: Langue) =>
  SALLES.find((s) => chemin.startsWith(pageJeu(s.slug, langue).slice(0, -1)) || actif(chemin, prefixes(s.menu[langue])));

/** Ferme les sous-menus au changement de page, au clic ailleurs et à la touche Échap. */
function useFermeture(chemin: string) {
  const nav = useRef<HTMLElement>(null);
  useEffect(() => {
    nav.current?.querySelectorAll("details[open]").forEach((d) => d.removeAttribute("open"));
  }, [chemin]);
  useEffect(() => {
    const fermer = (e: Event) => {
      if (e instanceof KeyboardEvent && e.key !== "Escape") return;
      if (e instanceof MouseEvent && nav.current?.contains(e.target as Node)) return;
      nav.current?.querySelectorAll("details[open]").forEach((d) => d.removeAttribute("open"));
    };
    document.addEventListener("click", fermer);
    document.addEventListener("keydown", fermer);
    return () => {
      document.removeEventListener("click", fermer);
      document.removeEventListener("keydown", fermer);
    };
  }, []);
  return nav;
}

function Menu({ menu, langue, etiquette }: { menu: Entree[]; langue: Langue; etiquette: string }) {
  const chemin = usePathname() ?? "/";
  const nav = useFermeture(chemin);
  const [jeux, setJeux] = useState<{ slug: string; nom: string; couleur: string; etat: string }[]>(() => JEUX.filter((j) => j.etat !== "cache"));
  const charge = useRef(false);
  const chargerJeux = () => {
    if (charge.current) return;
    charge.current = true;
    fetch("/api/jeux/").then((r) => r.json()).then(setJeux).catch(() => { charge.current = false; });
  };
  const racine = langue === "en" ? "/en/games/" : "/jeux/";
  const ferme = langue === "en" ? "Closed door, up for a vote" : "Porte fermée, au vote";
  return (
    <nav className="nav" aria-label={etiquette} ref={nav}>
      {menu.map((e) =>
        "liens" in e ? (
          <details
            key={e.label}
            className="nav-groupe"
            data-actif={actif(chemin, e.prefixe) && !(e.prefixe.includes("/carnet") && chemin.startsWith("/carnet/videos")) && !(e.prefixe.includes("/en/notebook") && chemin.startsWith("/en/notebook/videos")) ? "" : undefined}
            onToggle={(ev) => {
              // Un seul sous-menu ouvert à la fois.
              if (!(ev.currentTarget as HTMLDetailsElement).open) return;
              nav.current?.querySelectorAll("details[open]").forEach((d) => d !== ev.currentTarget && d.removeAttribute("open"));
              if (e.jeux) chargerJeux();
            }}
          >
            <summary>{e.label}</summary>
            <div className="nav-sousmenu">
              {e.jeux ? (
                <>
                  {jeux.map((j) => (
                    <Link key={j.slug} href={j.etat === "ouvert" ? pageJeu(j.slug, langue) : `${racine}#vote`} style={{ ["--jeu" as string]: j.couleur, borderLeftColor: j.couleur }}>
                      {j.nom}{j.etat === "ouvert" ? null : <small>{ferme}</small>}
                    </Link>
                  ))}
                  <Link href={racine}>{langue === "en" ? "All the games" : "Tous les jeux"}</Link>
                </>
              ) : e.liens.map((l) => (
                <Link key={l.href} href={l.href} aria-current={chemin === l.href ? "page" : undefined}>
                  {l.label}
                  {l.detail ? <small>{l.detail}</small> : null}
                </Link>
              ))}
            </div>
          </details>
        ) : (
          <Link key={e.href} href={e.href} aria-current={actif(chemin, e.prefixe) ? "page" : undefined}>{e.label}</Link>
        ),
      )}
    </nav>
  );
}

export function NavPrincipale({ langue = "fr" }: { langue?: Langue }) {
  return <Menu menu={MENU[langue]} langue={langue} etiquette={langue === "en" ? "Sections" : "Rubriques"} />;
}

/** Seconde barre : le jeu de la page en cours, à sa couleur. */
export function BarreJeu({ langue = "fr" }: { langue?: Langue }) {
  const chemin = usePathname() ?? "/";
  const salle = salleDe(chemin, langue);
  const jeu = JEUX.find((j) => j.slug === salle?.slug);
  if (!salle || !jeu) return null;
  return (
    <div className="barre-jeu" style={{ ["--jeu" as string]: jeu.couleur }}>
      <div className="wrap">
        <Link href={pageJeu(jeu.slug, langue)} className="barre-jeu-nom">{jeu.nom}</Link>
        <Menu menu={salle.menu[langue]} langue={langue} etiquette={jeu.nom} />
        {jeu.slug === "wow-forever" ? <Decompte langue={langue} /> : null}
      </div>
    </div>
  );
}
