import type { Metadata } from "next";
import Link from "next/link";
import { languesDe } from "@/lib/anglais";
import { Ariane } from "@/components/Ariane";
import { SITE } from "@/lib/site";
import { fondBandeau } from "@/lib/ecrans";

export const metadata: Metadata = {
  title: "Qui est Jobwow ?",
  description: "Jobwow, tavernier de la Taverne Éternelle et joueur de toujours : qui il est, comment le site est fait, d'où viennent les informations.",
  alternates: { canonical: "/a-propos/", languages: languesDe("/a-propos/") },
};

export default function APropos() {
  return (
    <>
      <section className="bandeau-page" style={fondBandeau("cite-de-dalaran")}>
        <div className="wrap">
          <Ariane etapes={[{ nom: "Qui est Jobwow ?" }]} />
          <div className="presentation-auteur">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/images/jobwow-512.png" width={200} height={200} alt="Avatar de Jobwow : mort-vivant de la Horde, capture du jeu" className="avatar-jobwow" />
            <div>
              <p className="surtitre">Le tavernier</p>
              <h1>Qui est Jobwow ?</h1>
              <p className="chapo">« Mes genoux craquent, mes réflexes négocient, mais devant un boss j&apos;ai toujours douze ans. »</p>
            </div>
          </div>
        </div>
      </section>
    <div className="wrap contenu">
      <article className="article corps">
        <p>
          Jobwow est le tavernier de la maison : mort-vivant de la Horde dans Azeroth, Ombre en campagne dans Path of Exile 2. Il joue, il filme, il
          raconte, morts comprises, et sert les deux factions au même comptoir.
        </p>
        <h2>Pourquoi une taverne ?</h2>
        <p>
          La taverne, c&apos;est l&apos;auberge où les aventuriers se retrouvent et où circulent les nouvelles. « Éternelle » traduit Forever,
          le jeu par lequel tout a commencé. Depuis janvier 2027, la maison a plusieurs portes : chaque jeu a la sienne, et on les pousse toutes.
        </p>
        <h2>Comment le site est fait</h2>
        <p>
          Chaque matin, un outil repère les nouvelles sur WoW Forever dans les sources françaises et étrangères, les traduit et prépare des
          brouillons. Jobwow les relit, ajoute son avis et décide de ce qui est publié. Aucun article ne paraît sans cette relecture.
        </p>
        <p>Les guides, les fiches et le carnet de WoW Forever sont écrits à partir du jeu. Les fiches de boss de Path of Exile 2 partent des vidéos de Jobwow, puis sont recoupées avec des guides cités au bas de chaque page.</p>
        <h2>La charte de la Taverne</h2>
        <ul>
          <li><strong>Des sources citées.</strong> Chaque information reprise d&apos;un autre site renvoie vers lui. Jamais de rumeur présentée comme un fait.</li>
          <li><strong>Des articles neufs.</strong> Les nouvelles sont réécrites, jamais copiées. Une citation courte au plus, toujours attribuée.</li>
          <li><strong>Des corrections visibles.</strong> Une erreur signalée et vérifiée est corrigée, avec sa date. <Link href="/contact/">Signaler une erreur</Link>.</li>
          <li><strong>Une indépendance affichée.</strong> {SITE.mentionBlizzard} {SITE.mentionGgg}</li>
        </ul>
        <h2>Nous suivre</h2>
        <p>
          Chaque article publié part sur la <a href={SITE.facebook} rel="noopener noreferrer">Page Facebook de la Taverne Éternelle</a>, entre 8h et 22h.
          Pour tout recevoir le dimanche, il y a <Link href="/lettre/">la Lettre</Link> ; pour en discuter, <Link href="/communaute/">la communauté</Link>.
        </p>
        <p>
          Les séances de jeu de Jobwow sont sur <Link href="/carnet/videos/">la page des vidéos</Link>
          {SITE.youtube ? <> et sur <a href={SITE.youtube} rel="noopener noreferrer">la chaîne YouTube de la Taverne</a></> : null}.
        </p>
      </article>
    </div>
    </>
  );
}
