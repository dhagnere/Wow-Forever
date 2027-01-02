import Link from "next/link";
import { jeuxVisibles } from "@/modules/veille";
import { BOSS_POE2 } from "@/content/poe2";
import { pageBoss } from "@/components/SallePoe2";

const plat = (s: string) => s.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();

/** Jeux et boss qui répondent à une recherche, au-dessus des articles. */
export async function TrouvesJeux({ q, langue = "fr" }: { q: string; langue?: "fr" | "en" }) {
  const en = langue === "en";
  const mots = plat(q).split(/\s+/).filter((m) => m.length > 1);
  if (!mots.length) return null;
  const va = (texte: string) => mots.every((m) => plat(texte).includes(m));
  const jeux = await jeuxVisibles();
  const poe2 = jeux.some((j) => j.slug === "path-of-exile-2" && j.etat === "ouvert");
  const liens = [
    ...jeux.filter((j) => j.etat === "ouvert" && va(`${j.nom} ${j.motsVideo.join(" ")}`)).map((j) => ({ href: `${en ? "/en/games/" : "/jeux/"}${j.slug}/`, nom: j.nom, detail: en ? "Game" : "Jeu" })),
    ...(poe2 ? BOSS_POE2.filter((b) => va(`${b.nom} ${b.zone} boss`)).map((b) => ({ href: pageBoss(b.slug, langue), nom: b.nom, detail: `Boss, Path of Exile 2, ${b.zone}` })) : []),
  ];
  if (!liens.length) return null;
  return (
    <ul className="lignes" style={{ marginBottom: 28 }}>
      {liens.map((l) => <li key={l.href}><Link href={l.href}><span className="ligne-titre">{l.nom}</span><span className="ligne-resume">{l.detail}</span></Link></li>)}
    </ul>
  );
}
