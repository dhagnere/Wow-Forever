"use client";

import { useActionState } from "react";
import type { Jeu } from "@/config/jeux";
import { enregistrer, type EtatSaisie } from "./actions";

/** Fiche d'un jeu ; sans `jeu`, formulaire d'ajout. */
export function FormulaireJeu({ jeu }: { jeu?: Jeu }) {
  const [etat, envoyer, enCours] = useActionState<EtatSaisie, FormData>(enregistrer, { erreurs: [] });
  const p = jeu?.slug ?? "nouveau";
  const champ = (nom: string, label: string, defaut: string, aide?: string, requis = false) => (
    <div className="champ">
      <label htmlFor={`${p}-${nom}`}>{label}</label>
      <input id={`${p}-${nom}`} name={nom} type="text" defaultValue={defaut} required={requis} />
      {aide ? <small>{aide}</small> : null}
    </div>
  );
  return (
    <form action={envoyer} className="formulaire">
      {etat.erreurs.length ? <div className="alerte" role="alert"><ul>{etat.erreurs.map((e) => <li key={e}>{e}</li>)}</ul></div> : null}
      {etat.ok ? <p className="succes" role="status">{etat.ok}</p> : null}
      {jeu ? <input type="hidden" name="slug" value={jeu.slug} /> : <input type="hidden" name="nouveau" value="oui" />}
      <div className="g2">
        {champ("nom", "Nom du jeu", jeu?.nom ?? "", undefined, true)}
        {jeu ? null : champ("slug", "Adresse de la salle", "", "Minuscules et tirets, par exemple diablo-4. Elle ne change plus ensuite.", true)}
        <div className="champ">
          <label htmlFor={`${p}-etat`}>État de la porte</label>
          <select id={`${p}-etat`} name="etat" defaultValue={jeu?.etat ?? "annonce"}>
            <option value="cache">Cachée</option>
            <option value="annonce">Fermée, soumise au vote</option>
            <option value="ouvert">Ouverte</option>
          </select>
        </div>
        {champ("ordre", "Ordre sur l'accueil", String(jeu?.ordre ?? 100), "Le plus petit nombre passe en premier.")}
        {champ("accroche", "Accroche", jeu?.accroche ?? "")}
        {champ("accrocheEn", "Accroche en anglais", jeu?.accrocheEn ?? "", "Vide : l'accroche française s'affiche.")}
        {champ("couleur", "Couleur du jeu", jeu?.couleur ?? "#8fd6b0", "Une teinte claire, par exemple #8fb4ff.")}
        {champ("motsVideo", "Mots des titres de vidéos", jeu?.motsVideo.join(", ") ?? "", "Séparés par des virgules : une vidéo dont le titre contient l'un d'eux se range sous ce jeu.")}
        {champ("credit", "Mention des droits", jeu?.credit ?? "", "Par exemple © Grinding Gear Games.")}
        {champ("imageAlt", "Description de l'image", jeu?.imageAlt ?? "")}
      </div>
      <div className="champ">
        <label htmlFor={`${p}-rubriques`}>Rubriques de la salle</label>
        <textarea id={`${p}-rubriques`} name="rubriques" defaultValue={jeu?.rubriques.map((r) => `${r.titre} | ${r.texte} | ${r.lien}`).join("\n")} placeholder="Bien débuter | Le premier soir, sans se perdre | /articles/mon-guide/" />
        <small>Une par ligne : Titre | phrase | lien. Les deux premières s&apos;affichent aussi sur la porte.</small>
      </div>
      <div className="champ">
        <label htmlFor={`${p}-image`}>{jeu ? "Remplacer l'image de la porte" : "Image de la porte"}</label>
        <input id={`${p}-image`} name="image" type="file" accept="image/jpeg,image/png,image/webp" />
      </div>
      <label className="case"><input type="checkbox" name="droitsImages" /> <span>L&apos;image m&apos;appartient, vient d&apos;un kit officiel de l&apos;éditeur ou est utilisée avec autorisation.</span></label>
      <button type="submit" className="btn btn-or" disabled={enCours} style={{ alignSelf: "flex-start" }}>{enCours ? "Enregistrement…" : jeu ? "Enregistrer" : "Ajouter ce jeu"}</button>
    </form>
  );
}
