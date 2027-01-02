"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { ACTE_1_POE2, GUIDE_POE2_ACTE_1 } from "@/content/poe2";

const TXT = {
  fr: { compteur: "sur", etapes: "étapes", facultatif: "facultatif", fiche: "La fiche", ok: "Progression sauvegardée.", envoi: "Sauvegarde…", erreur: "Sauvegarde impossible, réessayez dans un instant.", invite: "Ces cases s'effacent quand vous quittez la page.", compte: "Un compte gratuit les garde", connecte: "Votre compte garde la trace, sur tous vos appareils." },
  en: { compteur: "of", etapes: "steps", facultatif: "optional", fiche: "Boss page", ok: "Progress saved.", envoi: "Saving…", erreur: "Could not save, try again in a moment.", invite: "These boxes are cleared when you leave the page.", compte: "A free account keeps them", connecte: "Your account keeps track, on all your devices." },
} as const;

/** Acte 1 à cocher : progression gardée par le compte, avec la même interface que le guide de 1 à 60. */
export function CampagnePoe2({ langue = "fr" }: { langue?: "fr" | "en" }) {
  const t = TXT[langue];
  const [faites, setFaites] = useState<Set<number>>(new Set());
  const [connecte, setConnecte] = useState<boolean | null>(null);
  const [etat, setEtat] = useState<"" | "envoi" | "ok" | "erreur">("");
  const minuteur = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    fetch(`/api/progression/?guide=${encodeURIComponent(GUIDE_POE2_ACTE_1)}`, { cache: "no-store" })
      .then((r) => r.json())
      .then((d: { connecte: boolean; quetes?: number[] }) => { setConnecte(d.connecte); if (d.quetes) setFaites(new Set(d.quetes)); })
      .catch(() => setConnecte(false));
  }, []);

  const basculer = (id: number) => {
    const s = new Set(faites);
    if (s.has(id)) s.delete(id); else s.add(id);
    setFaites(s);
    if (!connecte) return;
    if (minuteur.current) clearTimeout(minuteur.current);
    setEtat("envoi");
    minuteur.current = setTimeout(() => {
      fetch("/api/progression/", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ guide: GUIDE_POE2_ACTE_1, quetes: [...s] }) })
        .then((r) => setEtat(r.ok ? "ok" : "erreur"))
        .catch(() => setEtat("erreur"));
    }, 600);
  };

  const fiche = langue === "en" ? "/en/games/path-of-exile-2/bosses/" : "/jeux/path-of-exile-2/boss/";
  const retour = langue === "en" ? "/en/games/path-of-exile-2/" : "/jeux/path-of-exile-2/";
  const compte = `${langue === "en" ? "/en/account/" : "/compte/"}?retour=${encodeURIComponent(retour)}`;
  return (
    <div>
      <p style={{ margin: 0 }} aria-live="polite">
        <strong>{faites.size} {t.compteur} {ACTE_1_POE2.length} {t.etapes}.</strong>{" "}
        <span className="doux">
          {connecte ? (etat ? t[etat] : t.connecte) : connecte === false ? <>{t.invite} <Link href={compte} data-cta="compte-poe2">{t.compte}</Link>.</> : null}
        </span>
      </p>
      <span className="jauge" aria-hidden="true"><span style={{ width: `${(faites.size / ACTE_1_POE2.length) * 100}%` }} /></span>
      <ol className="cocher">
        {ACTE_1_POE2.map((e) => (
          <li key={e.id}>
            <label>
              <input type="checkbox" checked={faites.has(e.id)} onChange={() => basculer(e.id)} />
              <span>
                <strong>{e.nom}</strong>
                <small>{[e.zone, e.facultatif ? t.facultatif : "", e.gain?.[langue] ?? ""].filter(Boolean).join(", ")}</small>
              </span>
            </label>
            {e.boss ? <Link href={`${fiche}${e.boss}/`} aria-label={`${t.fiche} : ${e.nom}`}>{t.fiche}</Link> : null}
          </li>
        ))}
      </ol>
    </div>
  );
}
