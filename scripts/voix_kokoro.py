"""
Voix de la gnomette des Carnets de Jobwow (sur le PC de Jobwow, jamais sur le serveur du site) :

    npm run carnet:voix -- "<vidéo>.narration.json" [--hauteur 285] [--timbre 1.1] [--refaire]
    (lancé d'office par npm run carnet avant le rendu d'une narration validée des Carnets)

Même voix que l'épisode 1 (version 6, validée par Jobwow le 28/11/2026) : la voix française « ff_siwis » de Kokoro
(modèle Apache 2.0, kokoro-onnx, calcul au processeur), passée au vocodeur WORLD (pyworld) qui la rend plus aiguë
(hauteur moyenne 285 Hz) et plus « petite » (timbre remonté de 10 %), avec une intonation élargie. Chaque bulle est
découpée en morceaux de phrase, joués chacun avec son émotion (enthousiaste, surprise, fière, hésitante, déçue,
chuchotée, neutre) d'après sa ponctuation et le moment : « ! » s'enthousiasme, « ? » s'étonne, « … » hésite, une mort
déçoit. Les nombres sont dits en toutes lettres.

Les fichiers vont dans « voix-<vidéo>/ » à côté de la narration, qui reçoit pour chaque bulle `voix`, `voixTexte` et
`dureeVoix` ; la bulle reste affichée le temps de la phrase. Une bulle déjà dite n'est refaite que si son texte a changé
(ou avec --refaire).

Installation, une fois : npm run voix:gnomette (kokoro-onnx, pyworld-prebuilt et les deux fichiers du modèle dans .voix/kokoro).
Sans pyworld, la voix est seulement remontée (librosa), sans le travail d'intonation.
"""
import argparse
import json
import os
import re
import subprocess
import sys

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELES = [os.path.join(RACINE, ".voix", "kokoro"), os.path.join(os.path.expanduser("~"), ".cache", "kokoro")]
SR = 24000
MARGE = 0.6  # secondes de bulle après la fin de la phrase

# émotion : vitesse, hauteur relative, amplitude d'intonation, pause après (s), volume (dB)
STYLES = {
    "normal":   dict(speed=0.94, pitch=1.00, rng=1.45, pause=0.30, gain=0),
    "excite":   dict(speed=1.06, pitch=1.13, rng=1.75, pause=0.28, gain=1),
    "surpris":  dict(speed=0.98, pitch=1.18, rng=1.90, pause=0.40, gain=1),
    "fier":     dict(speed=0.90, pitch=1.05, rng=1.55, pause=0.32, gain=0.5),
    "hesite":   dict(speed=0.80, pitch=0.96, rng=1.25, pause=0.45, gain=-1),
    "decu":     dict(speed=0.80, pitch=0.90, rng=1.15, pause=0.40, gain=-1.5),
    "chuchote": dict(speed=0.86, pitch=0.97, rng=1.10, pause=0.30, gain=-4),
}

# ——— Lecture : nombres et mots écrits pour la voix ———

UNITES = ["zéro", "un", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix", "onze", "douze",
          "treize", "quatorze", "quinze", "seize"]
DIZAINES = {2: "vingt", 3: "trente", 4: "quarante", 5: "cinquante", 6: "soixante"}


def moins_de_cent(n: int) -> str:
    if n <= 16:
        return UNITES[n]
    if n < 20:
        return "dix-" + UNITES[n - 10]
    d, u = divmod(n, 10)
    if d in (7, 9):
        base = "soixante" if d == 7 else "quatre-vingt"
        reste = 10 + u
        return base + ("-et-onze" if d == 7 and u == 1 else "-" + moins_de_cent(reste))
    if d == 8:
        return "quatre-vingts" if u == 0 else "quatre-vingt-" + UNITES[u]
    if u == 0:
        return DIZAINES[d]
    return DIZAINES[d] + ("-et-un" if u == 1 else "-" + UNITES[u])


def en_lettres(n: int) -> str:
    if n < 0:
        return "moins " + en_lettres(-n)
    if n < 100:
        return moins_de_cent(n)
    if n < 1000:
        c, r = divmod(n, 100)
        tete = "cent" if c == 1 else UNITES[c] + " cent" + ("s" if r == 0 else "")
        return tete + ("" if r == 0 else " " + moins_de_cent(r))
    if n < 1_000_000:
        m, r = divmod(n, 1000)
        tete = "mille" if m == 1 else en_lettres(m).replace("cents", "cent") + " mille"
        return tete + ("" if r == 0 else " " + en_lettres(r))
    return str(n)


REMPLACEMENTS = [
    (r"taverne-eternelle\.fr", "taverne éternelle point F R"),
    (r"TaverneRoutes", "Taverne Routes"),
    (r"Ta-daa", "Tadaa"),
    (r"\bpo\b", "pièces d'or"), (r"\bpa\b", "pièces d'argent"), (r"\bpc\b", "pièces de cuivre"),
    (r"\bPX\b", "points d'expérience"),
    (r"«\s*|\s*»", ""),
]


def texte_parle(t: str) -> str:
    t = t.replace("’", "'").replace(" ", " ").replace(" ", " ")
    for motif, mot in REMPLACEMENTS:
        t = re.sub(motif, mot, t)
    t = re.sub(r"(\d+)\s*e\b", lambda m: ("premier" if m.group(1) == "1" else en_lettres(int(m.group(1))) + "ième"), t)
    t = re.sub(r"\d+", lambda m: en_lettres(int(m.group(0))), t)
    return " ".join(t.split())


# ——— Émotions ———

TRISTES = {"mort", "hecatombe", "malchance"}


def morceaux(bulle: str, genre: str) -> list[tuple[str, str]]:
    """Découpe une bulle en morceaux de phrase, chacun avec son émotion."""
    parts = [p.strip() for p in re.findall(r"[^.!?…]+(?:[.!?…]+|$)", bulle) if p.strip()]
    out: list[tuple[str, str]] = []
    for i, p in enumerate(parts):
        bas = p.lower()
        if p.endswith("?"):
            style = "surpris"
        elif p.endswith("…") or re.match(r"^(hum|euh|bon\b|hein)", bas):
            style = "hesite"
        elif p.endswith("!"):
            style = "excite" if len(p) > 12 or i > 0 else "surpris"
        elif re.match(r"^(chut|psst|enfin\b|presque|un peu|si, si|n'importe)", bas) or (len(p) < 18 and i == len(parts) - 1 and i > 0):
            style = "chuchote"
        elif genre in TRISTES:
            style = "decu"
        elif genre in {"niveau", "exploit", "jackpot", "rafale"} or re.match(r"^(niveau|bravo|et de)", bas):
            style = "fier"
        else:
            style = "normal"
        out.append((style, p))
    return out or [("normal", bulle)]


# ——— Synthèse ———

def charger_kokoro():
    from kokoro_onnx import Kokoro
    for d in MODELES:
        m, v = os.path.join(d, "kokoro-v1.0.onnx"), os.path.join(d, "voices-v1.0.bin")
        if os.path.exists(m) and os.path.exists(v):
            return Kokoro(m, v)
    sys.exit("Modèle Kokoro introuvable (kokoro-v1.0.onnx et voices-v1.0.bin) : lancez npm run voix:installer.")


def deformer_env(sp, a):
    import numpy as np
    n = sp.shape[1]
    idx = np.arange(n) / a
    lo = np.clip(np.floor(idx).astype(int), 0, n - 1)
    hi = np.clip(lo + 1, 0, n - 1)
    fr = idx - np.floor(idx)
    return sp[:, lo] * (1 - fr) + sp[:, hi] * fr


def styler(x, st, hauteur, timbre):
    import numpy as np
    try:
        import pyworld as pw
    except ImportError:
        import librosa
        y = librosa.effects.pitch_shift(x.astype(np.float32), sr=SR, n_steps=12 * np.log2(hauteur * st["pitch"] / 200))
        return y * (10 ** (st["gain"] / 20))
    x = x.astype(np.float64)
    f0, t = pw.harvest(x, SR, f0_floor=100, f0_ceil=700, frame_period=5.0)
    sp = pw.cheaptrick(x, f0, t, SR)
    ap = pw.d4c(x, f0, t, SR)
    v = f0 > 0
    f0n = f0.copy()
    if v.sum() > 5:
        lf = np.log(f0[v])
        f0n[v] = np.exp(np.log(hauteur * st["pitch"]) + (lf - np.median(lf)) * st["rng"])
    sp = np.ascontiguousarray(deformer_env(sp, timbre))
    y = pw.synthesize(np.ascontiguousarray(f0n), sp, np.ascontiguousarray(ap), SR, 5.0)
    return y * (10 ** (st["gain"] / 20))


def ffmpeg():
    try:
        out = subprocess.run(["node", "-e", "process.stdout.write(require('@ffmpeg-installer/ffmpeg').path)"],
                             cwd=RACINE, capture_output=True, text=True, check=True).stdout.strip()
        if out:
            return out
    except Exception:
        pass
    return "ffmpeg"


def dire(k, bulle, genre, sortie, hauteur, timbre, ff):
    import numpy as np
    import soundfile as sf
    parts = []
    for style, texte in morceaux(bulle, genre):
        st = STYLES[style]
        s, _ = k.create(texte_parle(texte), voice="ff_siwis", speed=st["speed"], lang="fr-fr")
        y = styler(np.asarray(s), st, hauteur, timbre)
        parts += [y, np.zeros(int(SR * st["pause"]))]
    y = np.concatenate(parts[:-1]) if len(parts) > 1 else parts[0]
    brut = sortie + ".brut.wav"
    sf.write(brut, (y / (np.abs(y).max() + 1e-9) * 0.9).astype(np.float32), SR)
    # même traitement que l'épisode 1 : graves allégés, présence, compression douce, volume normalisé
    subprocess.run([ff, "-v", "error", "-y", "-i", brut, "-af",
                    "aresample=48000,highpass=f=110,equalizer=f=3200:t=q:w=1.2:g=2.5,equalizer=f=250:t=q:w=1:g=-2,"
                    "acompressor=threshold=-20dB:ratio=2.5:attack=5:release=120,loudnorm=I=-16:TP=-2,aresample=48000",
                    "-ac", "1", sortie], check=True)
    os.remove(brut)
    info = sf.info(sortie)
    return round(info.frames / info.samplerate, 2)


def main() -> None:
    ap = argparse.ArgumentParser(description="Voix de la gnomette sur les bulles d'une narration")
    ap.add_argument("narration")
    ap.add_argument("--hauteur", type=float, default=285.0)
    ap.add_argument("--timbre", type=float, default=1.1)
    ap.add_argument("--refaire", action="store_true")
    a, _ = ap.parse_known_args()

    if not os.path.exists(a.narration):
        sys.exit(f"Narration introuvable : {a.narration}")
    with open(a.narration, encoding="utf-8") as f:
        n = json.load(f)

    dossier = os.path.dirname(os.path.abspath(a.narration))
    base = os.path.splitext(os.path.basename(a.narration))[0].replace(".narration", "")
    sous_dossier = f"voix-{base}"
    os.makedirs(os.path.join(dossier, sous_dossier), exist_ok=True)

    a_faire = []
    for i, m in enumerate(n["moments"]):
        bulle = (m.get("bulle") or "").strip()
        if not bulle:
            continue
        deja = m.get("voix") and m.get("voixTexte") == m["bulle"] and os.path.exists(os.path.join(dossier, m["voix"]))
        if deja and not a.refaire:
            continue
        a_faire.append(i)
    if not a_faire:
        print("Toutes les bulles ont déjà leur voix (--refaire pour tout refaire).")
        return

    k = charger_kokoro()
    ff = ffmpeg()
    print(f"Voix de la gnomette (Kokoro + WORLD, {a.hauteur:.0f} Hz) : {len(a_faire)} bulle(s) à dire…")
    for i in a_faire:
        m = n["moments"][i]
        nom = f"{sous_dossier}/{i + 1:02d}.wav"
        duree = dire(k, m["bulle"], m.get("genre", ""), os.path.join(dossier, nom), a.hauteur, a.timbre, ff)
        m["voix"], m["voixTexte"], m["dureeVoix"] = nom, m["bulle"], duree
        m["duree"] = max(float(m.get("duree", 5)), round(duree + MARGE, 1))
        print(f"  {i + 1:02d} · {duree:4.1f} s · {m['bulle'][:60]}")

    ms = n["moments"]
    for x, y in zip(ms, ms[1:]):
        if x["seconde"] + x["duree"] > y["seconde"]:
            print(f"Attention : la bulle de {x['seconde']} s déborde sur celle de {y['seconde']} s (à décaler dans l'atelier).")

    with open(a.narration, "w", encoding="utf-8") as f:
        json.dump(n, f, ensure_ascii=False, indent=2)
    print(f"Narration mise à jour : {a.narration}")


if __name__ == "__main__":
    main()
