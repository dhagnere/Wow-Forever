import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { FicheBossPoe2, pageBoss } from "@/components/SallePoe2";
import { EPISODES_POE2, bossPoe2 } from "@/content/poe2";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

type Props = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const b = bossPoe2((await params).slug);
  if (!b) return {};
  return {
    title: `${b.nom} : battre ce boss de Path of Exile 2`,
    description: `${b.zone}, acte 1. ${b.essentiel.fr}`,
    alternates: { canonical: pageBoss(b.slug, "fr"), languages: languesDe(pageBoss(b.slug, "fr")) },
    openGraph: { images: [{ url: EPISODES_POE2[b.video.episode - 1].image }] },
  };
}

export default async function Boss({ params }: Props) {
  const b = bossPoe2((await params).slug);
  if (!b) notFound();
  return <FicheBossPoe2 boss={b} />;
}
