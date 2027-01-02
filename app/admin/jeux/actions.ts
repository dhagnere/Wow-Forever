"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { TAILLE_MAX_OCTETS, enregistrerImage, enregistrerJeu, lireRubriques, supprimerJeu, tousLesJeux, verifierJeu, type SaisieJeu } from "@/modules/veille";
import type { EtatJeu } from "@/config/jeux";
import { exigerAdmin } from "@/lib/admin";

const PAGE = "/admin/jeux/";
export type EtatSaisie = { erreurs: string[]; ok?: string };

/** Ajoute ou modifie un jeu. Le formulaire garde la saisie quand elle est refusée. */
export async function enregistrer(_e: EtatSaisie, f: FormData): Promise<EtatSaisie> {
  await exigerAdmin();
  const texte = (n: string) => String(f.get(n) ?? "").trim();
  const { rubriques, erreurs } = lireRubriques(texte("rubriques"));
  const jeu: SaisieJeu = {
    slug: texte("slug").toLowerCase(), nom: texte("nom"), accroche: texte("accroche"), accrocheEn: texte("accrocheEn"), etat: texte("etat") as EtatJeu,
    ordre: Number(texte("ordre") || "100"), couleur: texte("couleur").toLowerCase(), imageAlt: texte("imageAlt").slice(0, 200), credit: texte("credit").slice(0, 120),
    motsVideo: texte("motsVideo").split(",").map((m) => m.trim()).filter(Boolean).slice(0, 10), rubriques,
  };
  const existant = (await tousLesJeux()).find((j) => j.slug === jeu.slug);
  if (f.get("nouveau") === "oui" && existant) erreurs.push("Cette adresse est déjà prise par un autre jeu.");
  const envoi = f.get("image");
  const fichier = envoi instanceof File && envoi.size > 0 ? envoi : null;
  erreurs.push(...verifierJeu(jeu, !!fichier || !!existant?.image));
  // Garde-fou « Droit d'auteur » : même déclaration que pour les images d'article.
  if (fichier && f.get("droitsImages") !== "on") erreurs.push("Cochez la case confirmant que l'image vous appartient ou est utilisée avec autorisation.");
  if (fichier && fichier.size > TAILLE_MAX_OCTETS) erreurs.push("Image trop lourde, 8 Mo au maximum.");
  if (erreurs.length) return { erreurs };
  try {
    await enregistrerJeu(jeu, fichier ? await enregistrerImage(Buffer.from(await fichier.arrayBuffer())) : null);
  } catch (e) {
    return { erreurs: [e instanceof Error ? e.message : "Enregistrement impossible."] };
  }
  revalidatePath("/", "layout");
  return { erreurs: [], ok: `« ${jeu.nom} » est enregistré.` };
}

export async function supprimer(f: FormData): Promise<void> {
  await exigerAdmin();
  await supprimerJeu(String(f.get("slug") ?? ""));
  revalidatePath("/", "layout");
  redirect(PAGE);
}
