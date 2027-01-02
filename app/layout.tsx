import type { Metadata } from "next";
import { SITE } from "@/lib/site";
import { IMAGE_PARTAGE } from "@/lib/referencement";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL(SITE.url),
  title: { default: `${SITE.nom} : guides, boss et journal vidéo, un jeu à la fois`, template: `%s · ${SITE.nom}` },
  description:
    "Le site multi-jeux de Jobwow : WoW Forever de 1 à 60 quête par quête, la campagne de Path of Exile 2 boss par boss, des vidéos et l'actualité, en français.",
  applicationName: SITE.nom,
  // Image de partage par défaut ; une page qui déclare la sienne (article, vidéo) la remplace.
  openGraph: { siteName: SITE.nom, locale: "fr_FR", type: "website", images: [IMAGE_PARTAGE] },
  twitter: { card: "summary_large_image", images: [IMAGE_PARTAGE.url] },
  alternates: { canonical: "/", types: { "application/rss+xml": [{ url: "/rss.xml", title: "La Taverne Éternelle" }] } },
  // Condition pour apparaître dans Google Discover avec une grande image.
  robots: { index: true, follow: true, "max-image-preview": "large", googleBot: { index: true, follow: true, "max-image-preview": "large" } },
  // Validation Google Search Console (méthode « Balise HTML ») : contenu de l'attribut content, sans guillemets.
  // Bing Webmaster Tools (balise msvalidate.01, doublée par public/BingSiteAuth.xml) ; BING_SITE_VERIFICATION la remplace si besoin.
  verification: {
    ...(process.env.GOOGLE_SITE_VERIFICATION ? { google: process.env.GOOGLE_SITE_VERIFICATION } : {}),
    other: { "msvalidate.01": process.env.BING_SITE_VERIFICATION ?? "D0A5AE7B6D90D5C7E0D4D788612D894F" },
  },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="fr">
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="" />
        {/* eslint-disable-next-line @next/next/no-page-custom-font */}
        <link
          rel="stylesheet"
          href="https://fonts.googleapis.com/css2?family=Cinzel:wght@700;800&family=Alegreya+Sans:ital,wght@0,400;0,700;0,800;1,400&display=swap"
        />
      </head>
      <body>{children}</body>
    </html>
  );
}
