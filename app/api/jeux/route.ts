import { NextResponse } from "next/server";
import { jeuxVisibles } from "@/modules/veille";

/** Jeux visibles, pour le menu « Les jeux » : les pages en cache découvrent ainsi un jeu ajouté depuis /admin/jeux. */
export const revalidate = 300;

export async function GET() {
  return NextResponse.json((await jeuxVisibles()).map(({ slug, nom, couleur, etat }) => ({ slug, nom, couleur, etat })));
}
