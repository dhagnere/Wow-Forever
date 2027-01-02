import type { Metadata } from "next";
import { jeuxVisibles } from "@/modules/veille";
import { SalleJeu } from "@/components/SalleJeu";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

type Props = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const j = (await jeuxVisibles()).find((x) => x.slug === slug && x.etat === "ouvert");
  if (!j) return {};
  return { title: j.nom, description: j.accrocheEn || j.accroche, alternates: { canonical: `/en/games/${slug}/`, languages: languesDe(`/jeux/${slug}/`) }, openGraph: { images: [{ url: j.image }] } };
}

export default async function Salle({ params }: Props) {
  return <SalleJeu slug={(await params).slug} langue="en" />;
}
