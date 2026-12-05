import type { Metadata } from "next";
import Link from "next/link";
import { guidesProbe, parcoursProbePublies, type LigneProbe, type ReleveProbe } from "@/modules/veille";
import { exigerAdmin } from "@/lib/admin";
import { dateLongue } from "@/lib/site";
import { nomLieu } from "@/lib/quetes";
import { comparerAvecPublie, corrigerGuide, texteCorrectif, type ComparaisonZone, type EtapeComparee, type GuideProbe, type Verification } from "@/lib/probe";
import { annulerCorrectifs, corriger, ecarter, importerRoute, publier, retirer } from "./actions";

export const dynamic = "force-dynamic";
export const metadata: Metadata = { title: "Routes à valider" };

type Props = { searchParams: Promise<{ erreur?: string; ok?: string; publie?: string; corrige?: string }> };

const PORTEES = [
  { valeur: "race", libelle: "Toutes les classes de cette race" },
  { valeur: "faction", libelle: "Toute la faction" },
  { valeur: "classe", libelle: "Cette race et cette classe seulement" },
] as const;

const ETATS: Record<LigneProbe["etat"], string> = { a_valider: "à valider", publie: "publié", ecarte: "écarté", retire: "retiré" };

function minutes(s: number | null) {
  if (s === null) return "?";
  return `${Math.floor(s / 60)} min ${String(s % 60).padStart(2, "0")} s`;
}

const VERBE: Record<EtapeComparee["action"], string> = { prendre: "Prendre", faire: "Faire", rendre: "Rendre" };

/** Rang d'une étape dans l'autre colonne : ↑ montée, ↓ descendue, = même place, « nouvelle » si absente. */
function Mouvement({ e, cote }: { e: EtapeComparee; cote: "avant" | "apres" }) {
  const autre = cote === "avant" ? e.apres : e.avant;
  const ici = cote === "avant" ? e.avant : e.apres;
  if (autre === null) return <span className="doux"> · {cote === "apres" ? "nouvelle" : "retirée"}</span>;
  if (autre === ici) return null;
  const monte = cote === "apres" ? (e.avant ?? 0) > (e.apres ?? 0) : (e.apres ?? 0) < (e.avant ?? 0);
  return <span style={{ color: monte ? "#8fd18f" : "#ffb38a" }}> {monte ? "↑" : "↓"} {cote === "apres" ? `était n° ${e.avant}` : `devient n° ${e.apres}`}</span>;
}

/** Ordre publié et ordre avec cette route, côte à côte, zone par zone. */
function Comparaison({ zones }: { zones: ComparaisonZone[] }) {
  if (!zones.length) return null;
  const ligne = (e: EtapeComparee, cote: "avant" | "apres") => {
    const bouge = e.avant !== e.apres;
    return (
      <li key={`${cote}-${e.cle}`} style={bouge ? { background: "rgba(255,200,120,0.07)" } : undefined}>
        {VERBE[e.action]} « {e.titre} »<Mouvement e={e} cote={cote} />
      </li>
    );
  };
  return (
    <details open={zones.some((z) => z.deplacees > 0)} style={{ marginTop: 16 }}>
      <summary><strong>Ce que la route change dans le guide</strong> — {zones.map((z) => `${nomLieu(z.lieu)} : ${z.deplacees} étape(s) sur ${z.total} changent de place`).join(" · ")}</summary>
      {zones.map((z) => (
        <div key={z.lieu} style={{ marginTop: 12 }}>
          <h4 style={{ margin: "8px 0" }}>{nomLieu(z.lieu)} <span className="doux">({z.page.titre})</span></h4>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
            <div>
              <p className="doux" style={{ margin: "0 0 4px" }}>Ordre publié aujourd&apos;hui</p>
              <ol style={{ margin: 0, paddingLeft: 22, fontSize: 14 }}>{z.avant.map((e) => ligne(e, "avant"))}</ol>
            </div>
            <div>
              <p className="doux" style={{ margin: "0 0 4px" }}>Ordre avec cette route</p>
              <ol style={{ margin: 0, paddingLeft: 22, fontSize: 14 }}>{z.apres.map((e) => ligne(e, "apres"))}</ol>
            </div>
          </div>
        </div>
      ))}
    </details>
  );
}

function Fiche({ l, publies = [] }: { l: LigneProbe; publies?: ReleveProbe[] }) {
  const g = l.guide as GuideProbe;
  const v = l.verification as Verification;
  const modifiable = l.etat === "a_valider" || l.etat === "retire";
  // Correctifs proposés, calculés à l'affichage avec les autres guides publiés (comme à la publication).
  const proposition = modifiable && !v.ok
    ? corrigerGuide(g, l.portee, publies.filter((r) => !l.releves.some((x) => x.race === r.race && x.lieu === r.lieu && x.source === r.source)))
    : null;
  const lieu = (x: string | null) => (x ? nomLieu(x) : "zone inconnue");
  return (
    <article id={`guide-${l.id}`} className="encadre" style={{ marginBottom: 24 }}>
      <h2>
        N° {l.id} · {g.personnage || "Personnage inconnu"} · {g.race ?? `race « ${g.raceFichier || "?"} »`}{g.classe ? ` ${g.classe}` : ""} · niveaux {g.niveaux[0]} à {g.niveaux[1]}
      </h2>
      <p className="doux" style={{ marginTop: 0 }}>
        {g.morceaux?.length ? <>Chaîne de {g.morceaux.length} routes TaverneTrace · </> : g.route ? <>Route TaverneTrace <code>{g.route}</code> · </> : <>Ancien code EternalProbe · </>}
        Reçu le {dateLongue(l.recuLe)} · {g.partie === "depart" ? "zone de départ" : g.partie === "commune" ? "partie commune" : g.partie === "complet" ? "zone de départ et suite" : "partie non précisée"} ·{" "}
        {g.evenements} événements · état : <strong>{ETATS[l.etat]}</strong>{l.decideLe ? ` le ${dateLongue(l.decideLe)}` : ""}
      </p>

      {g.morceaux?.length ? (
        <ol className="doux" style={{ margin: "0 0 12px", paddingLeft: 22, fontSize: 14 }}>
          {g.morceaux.map((m) => <li key={m.route}>{m.nom} <code>{m.route}</code></li>)}
        </ol>
      ) : null}

      <div className={v.ok ? "succes" : "info"} role="note" style={v.ok ? undefined : { borderColor: "#ff8d7a", color: "#ffd2c9", background: "rgba(255,141,122,0.08)" }}>
        {v.ok
          ? <>Vérification réussie : l&apos;ordre reste jouable dans {v.pages.length} guide(s). {v.reconnues} étape(s) sur {v.total} reprise(s) par le guide.</>
          : <>À corriger avant publication : <ul style={{ margin: "6px 0 0" }}>{v.problemes.map((p) => <li key={p}>{p}</li>)}</ul></>}
      </div>

      {modifiable && (
        <Comparaison zones={comparerAvecPublie(g, l.portee, publies.filter((r) => !l.releves.some((x) => x.race === r.race && x.lieu === r.lieu && x.source === r.source)))} />
      )}

      {proposition && proposition.correctifs.length > 0 && (
        <div className="encadre" style={{ marginTop: 12 }}>
          <h3 style={{ marginTop: 0 }}>Correctifs proposés ({proposition.correctifs.length})</h3>
          <ul>{proposition.correctifs.map((c) => <li key={`${c.lieu}-${c.id}`}>{texteCorrectif(c)}</li>)}</ul>
          <p className="doux">
            {proposition.verification.ok
              ? <>Après correctifs : vérification réussie, {proposition.verification.reconnues} étape(s) sur {proposition.verification.total} gardée(s) dans l&apos;ordre joué.</>
              : <>Après correctifs, il resterait : {proposition.verification.problemes[0]}</>}
            {" "}Rien n&apos;est publié : le bouton « Publier » reste à cliquer ensuite.
          </p>
          <form action={corriger}>
            <input type="hidden" name="id" value={l.id} />
            <button type="submit" className="btn btn-or">Appliquer les correctifs</button>
          </form>
        </div>
      )}
      {proposition && !proposition.correctifs.length && (
        <p className="doux">Aucun correctif automatique pour ces problèmes : ils ne tiennent pas à l&apos;ordre d&apos;une quête.</p>
      )}

      {g.correctifs && g.correctifs.length > 0 && (
        <details style={{ marginTop: 12 }}>
          <summary>Correctifs déjà appliqués ({g.correctifs.length})</summary>
          <ul>{g.correctifs.map((c) => <li key={`${c.lieu}-${c.id}`}>{texteCorrectif(c)}</li>)}</ul>
          {modifiable && (
            <form action={annulerCorrectifs}>
              <input type="hidden" name="id" value={l.id} />
              <button type="submit" className="btn btn-contour">Annuler les correctifs</button>
            </form>
          )}
        </details>
      )}

      <h3>Zones jouées, dans l&apos;ordre</h3>
      <div className="tableau-boite">
        <table>
          <thead><tr><th scope="col">Zone</th><th scope="col">Étapes</th><th scope="col">Début du parcours</th></tr></thead>
          <tbody>
            {g.zones.map((z) => (
              <tr key={z.lieu}>
                <td>{nomLieu(z.lieu)}</td>
                <td className="num">{z.etapes.length}</td>
                <td className="doux">{z.etapes.slice(0, 6).join(" · ")}{z.etapes.length > 6 ? " …" : ""}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {g.inconnues.length > 0 && (
        <>
          <h3>Quêtes que le guide ne connaît pas ({g.inconnues.length})</h3>
          <p className="doux">Souvent des quêtes propres à Forever : à saisir dans content/ajouts-forever.ts pour qu&apos;elles entrent dans le guide.</p>
          <ul>{g.inconnues.map((q) => <li key={q.id}>{q.titre} <span className="doux">(n° {q.id}, {lieu(q.lieu)})</span></li>)}</ul>
        </>
      )}

      {g.trajets.length > 0 && (
        <>
          <h3>Trajets ({g.trajets.length})</h3>
          <ul>{g.trajets.map((t, i) => <li key={i}>{t.nom} : {t.depart.zone} → {t.arrivee?.zone ?? "?"} ({minutes(t.duree)})</li>)}</ul>
        </>
      )}

      {g.exploits.length > 0 && (
        <>
          <h3>Élites et rares vaincus ({g.exploits.length})</h3>
          <ul>{g.exploits.map((x, i) => <li key={i}>{x.nom} <span className="doux">({x.classement}, {lieu(x.lieu)})</span></li>)}</ul>
        </>
      )}

      {v.pages.length > 0 && (
        <p className="doux">
          Guides concernés : {v.pages.map((p, i) => (
            <span key={`${p.race}-${p.classe}`}>{i ? ", " : ""}<Link href={`/guides/parcours/${p.race}/${p.classe}/`} target="_blank">{p.titre}</Link></span>
          ))}
        </p>
      )}

      {(l.etat === "a_valider" || l.etat === "retire") && (
        <div className="actions-bandeau" style={{ alignItems: "center", flexWrap: "wrap", gap: 10 }}>
          <form action={publier} style={{ display: "flex", gap: 10, alignItems: "center", flexWrap: "wrap" }}>
            <input type="hidden" name="id" value={l.id} />
            <label htmlFor={`portee-${l.id}`}>S&apos;applique à</label>
            <select id={`portee-${l.id}`} name="portee" defaultValue={l.portee}>
              {PORTEES.map((p) => <option key={p.valeur} value={p.valeur}>{p.libelle}</option>)}
            </select>
            <button type="submit" className="btn btn-or">Publier</button>
          </form>
          {l.etat === "a_valider" && (
            <form action={ecarter}><input type="hidden" name="id" value={l.id} /><button type="submit" className="btn btn-contour">Écarter</button></form>
          )}
        </div>
      )}
      {l.etat === "publie" && (
        <form action={retirer}><input type="hidden" name="id" value={l.id} /><button type="submit" className="btn btn-contour">Retirer du site</button></form>
      )}
    </article>
  );
}

/**
 * Routes à valider : coller la route de TaverneTrace (/trace site, bouton « Site » de « Mes routes »), relire ce qui a été
 * joué, publier. Une route publiée passe en tête de ses zones dans les pages du guide de 1 à 60, sans déploiement ;
 * « Retirer » rend l'ordre d'avant. Les guides déjà reçus d'EternalProbe restent listés (publiés ou non).
 */
export default async function AdminProbe({ searchParams }: Props) {
  await exigerAdmin();
  const q = await searchParams;
  const [aValider, publies, archives, releves] = await Promise.all([guidesProbe(["a_valider"]), guidesProbe(["publie"]), guidesProbe(["retire", "ecarte"]), parcoursProbePublies()]);
  return (
    <div>
      <h1 style={{ marginTop: 0 }}>Routes à valider</h1>
      <p className="doux" style={{ maxWidth: 860 }}>
        Les routes enregistrées en jeu avec TaverneTrace alimentent les pages du guide de 1 à 60. En jeu : clic droit sur l&apos;icône de
        TaverneTrace, puis bouton <strong>Site</strong> de la route (ou <code>/trace site 1</code>) ; Ctrl+A, Ctrl+C, collez ci-dessous, relisez et publiez.
        Avant chaque publication, le site vérifie que l&apos;ordre reste jouable (prendre, faire, rendre, quête préalable d&apos;abord) dans chaque guide concerné.
        Sous chaque route, « Ce que la route change dans le guide » montre, zone par zone, l&apos;ordre publié et l&apos;ordre avec cette route.
      </p>
      {q.erreur && <p className="info" role="alert" style={{ borderColor: "#ff8d7a", color: "#ffd2c9", background: "rgba(255,141,122,0.08)" }}>{q.erreur}</p>}
      {q.ok && <p className="succes" role="status">Route lue : n° {q.ok} à relire ci-dessous.</p>}
      {q.corrige && <p className="succes" role="status">Correctifs appliqués au guide n° {q.corrige} : relisez la vérification, puis publiez.</p>}
      {q.publie && <p className="succes" role="status">Guide n° {q.publie} publié : les pages concernées se mettent à jour dans la minute.</p>}

      <form action={importerRoute} className="formulaire" style={{ maxWidth: 820, marginBottom: 32 }}>
        <div className="champ">
          <label htmlFor="route">Route ou chaîne de routes de TaverneTrace (bouton « Site » ou /trace site : départ et suites partent ensemble)</label>
          <textarea id="route" name="route" required rows={6} placeholder={"TTG1\nv|1.6.0\nr|trace-…"} style={{ fontFamily: "monospace", fontSize: 12 }} />
        </div>
        <button type="submit" className="btn btn-or">Importer la route</button>
      </form>

      <h2>À valider ({aValider.length})</h2>
      {aValider.length ? aValider.map((l) => <Fiche key={l.id} l={l} publies={releves} />) : <p className="doux">Aucun guide en attente.</p>}

      <h2 style={{ marginTop: 40 }}>Publiés ({publies.length})</h2>
      {publies.length ? publies.map((l) => <Fiche key={l.id} l={l} />) : <p className="doux">Aucun guide publié pour l&apos;instant.</p>}

      {archives.length > 0 && (
        <details style={{ marginTop: 40 }}>
          <summary>Retirés et écartés ({archives.length})</summary>
          {archives.map((l) => <Fiche key={l.id} l={l} publies={releves} />)}
        </details>
      )}
    </div>
  );
}
