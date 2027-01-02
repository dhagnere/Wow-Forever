"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { voterPourJeu } from "@/modules/veille";
import { joueurConnecte } from "@/lib/joueur";

/** Vote pour la prochaine porte : joueur connecté seulement, une voix par compte. */
export async function voter(d: FormData): Promise<void> {
  const en = d.get("langue") === "en";
  const page = en ? "/en/games/" : "/jeux/";
  const j = await joueurConnecte();
  if (!j) redirect(`${en ? "/en/account/" : "/compte/"}?mode=connexion&retour=${encodeURIComponent(page)}`);
  const ok = await voterPourJeu(j.id, String(d.get("jeu") ?? "").slice(0, 60));
  revalidatePath(page);
  redirect(`${page}?vote=${ok ? "ok" : "non"}#vote`);
}
