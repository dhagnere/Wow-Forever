import type { Metadata } from "next";
import { comptesLieuxTrace, journauxTrace, lieuxTrace } from "@/modules/veille";
import { exigerAdmin } from "@/lib/admin";
import { dateLongue } from "@/lib/site";
import { importer, supprimer } from "./actions";

export const dynamic = "force-dynamic";
export const metadata: Metadata = { title: "Journal TaverneTrace" };

type Props = { searchParams: Promise<{ erreur?: string; ok?: string; supprime?: string; genre?: string }> };

const GENRES_AFFICHES: [string, string][] = [
  ["prendre", "Prises"], ["objectif", "Objectifs"], ["rendre", "Rendus"], ["butin", "Butin"], ["victoire", "Victoires"],
  ["vol", "Vols"], ["discussion", "Discussions"],
];

export default async function AdminJournal({ searchParams }: Props) {
  await exigerAdmin();
  const q = await searchParams;
  const genre = q.genre === "o" ? "o" : "p";
  const [journaux, comptes, lieux] = await Promise.all([journauxTrace(), comptesLieuxTrace(), lieuxTrace({ genre, limite: 300 })]);
  return (
    <div>
      <h1 style={{ marginTop: 0 }}>Journal de TaverneTrace</h1>
      <p className="doux" style={{ maxWidth: 820 }}>
        Pendant un enregistrement, TaverneTrace (1.3 et plus) note tout : quêtes prises et rendues, objectifs (tuer, ramasser, cliquer, parler),
        butin, monstres vaincus, vols, PNJ croisés. Tapez <code>/trace journal</code>, copiez le texte de la fenêtre (Ctrl+A, Ctrl+C) et collez-le
        ci-dessous. La position des PNJ et des objets de quête (relevée là où vous étiez à portée) s&apos;ajoute aux lieux déjà connus ; réimporter
        la même route remplace son journal sans rien compter deux fois.
      </p>
      {q.erreur && <p className="info" role="alert" style={{ borderColor: "#ff8d7a", color: "#ffd2c9", background: "rgba(255,141,122,0.08)" }}>{q.erreur}</p>}
      {q.ok && <p className="succes" role="status">Journal enregistré : {q.ok}.</p>}
      {q.supprime && <p className="succes" role="status">Journal {q.supprime} supprimé (les lieux relevés restent).</p>}

      <form action={importer} className="formulaire" style={{ maxWidth: 820, marginBottom: 32 }}>
        <div className="champ">
          <label htmlFor="texte">Texte de /trace journal</label>
          <textarea id="texte" name="texte" required rows={8} placeholder={"TTJ1\nv|1.5.0\nr|trace-…"} style={{ fontFamily: "monospace", fontSize: 12 }} />
        </div>
        <button type="submit" className="btn btn-or">Importer le journal</button>
      </form>

      <h2>Routes importées ({journaux.length})</h2>
      {journaux.length ? (
        <div className="tableau-boite">
          <table>
            <thead>
              <tr>
                <th scope="col">Route</th><th scope="col">Personnage</th><th scope="col">Reçu</th><th scope="col" className="num">Événements</th>
                {GENRES_AFFICHES.map(([, l]) => <th key={l} scope="col" className="num">{l}</th>)}
                <th scope="col"><span className="sr-only">Action</span></th>
              </tr>
            </thead>
            <tbody>
              {journaux.map((j) => (
                <tr key={j.route}>
                  <td><code>{j.route}</code><br /><span className="doux" style={{ fontSize: 13 }}>TaverneTrace {j.version}</span></td>
                  <td>{[j.race, j.classe, j.faction].filter(Boolean).join(" · ") || "—"}</td>
                  <td>{dateLongue(j.recuLe)}</td>
                  <td className="num">{j.evenements}</td>
                  {GENRES_AFFICHES.map(([g]) => <td key={g} className="num">{j.genres[g] ?? 0}</td>)}
                  <td>
                    <form action={supprimer}>
                      <input type="hidden" name="route" value={j.route} />
                      <button type="submit" className="btn btn-contour">Supprimer</button>
                    </form>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : <p className="doux">Aucun journal importé pour l&apos;instant.</p>}

      <h2>Lieux relevés en jeu</h2>
      <p className="doux">
        {comptes.pnj} PNJ et {comptes.objets} objets du décor placés.{" "}
        <a href="?genre=p">PNJ</a> · <a href="?genre=o">Objets du décor</a>
      </p>
      {lieux.length ? (
        <div className="tableau-boite">
          <table>
            <thead><tr><th scope="col">Numéro</th><th scope="col">Nom</th><th scope="col" className="num">Carte</th><th scope="col" className="num">x</th><th scope="col" className="num">y</th><th scope="col" className="num">Relevés</th></tr></thead>
            <tbody>
              {lieux.map((l) => (
                <tr key={`${l.genre}-${l.id}-${l.carte}-${l.x}-${l.y}`}>
                  <td><code>{l.id}</code></td>
                  <td>{l.nom || "—"}</td>
                  <td className="num">{l.carte}</td>
                  <td className="num">{l.x.toFixed(1)}</td>
                  <td className="num">{l.y.toFixed(1)}</td>
                  <td className="num">{l.releves}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : <p className="doux">Aucun lieu relevé pour l&apos;instant.</p>}
    </div>
  );
}
