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
    title: `${b.nom}: how to beat this Path of Exile 2 boss`,
    description: `${b.zone}, Act 1. ${b.essentiel.en}`,
    alternates: { canonical: pageBoss(b.slug, "en"), languages: languesDe(pageBoss(b.slug, "fr")) },
    openGraph: { images: [{ url: EPISODES_POE2[b.video.episode - 1].image }] },
  };
}

export default async function Boss({ params }: Props) {
  const b = bossPoe2((await params).slug);
  if (!b) notFound();
  return <FicheBossPoe2 boss={b} langue="en" />;
}
