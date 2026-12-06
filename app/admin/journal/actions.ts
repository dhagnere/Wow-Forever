"use server";

import { redirect } from "next/navigation";
import { enregistrerJournalTrace, lireJournalTrace, supprimerJournalTrace } from "@/modules/veille";
import { exigerAdmin } from "@/lib/admin";

const PAGE = "/admin/journal/";

/** Texte collé depuis /trace journal : lu, vérifié, puis enregistré (une même route remplace son journal). */
export async function importer(f: FormData): Promise<void> {
  await exigerAdmin();
  let message: string;
  try {
    const brut = String(f.get("texte") ?? "");
    const j = lireJournalTrace(brut);
    const { lieux, nouveaux } = await enregistrerJournalTrace(j, brut);
    message = `route ${j.route}, ${j.evenements} événement(s), ${lieux} lieu(x) dont ${nouveaux} nouveau(x)`;
  } catch (e) {
    redirect(`${PAGE}?erreur=${encodeURIComponent(e instanceof Error ? e.message : "Journal illisible.")}`);
  }
  redirect(`${PAGE}?ok=${encodeURIComponent(message)}`);
}

export async function supprimer(f: FormData): Promise<void> {
  await exigerAdmin();
  const route = String(f.get("route") ?? "");
  if (route) await supprimerJournalTrace(route);
  redirect(`${PAGE}?supprime=${encodeURIComponent(route)}`);
}
