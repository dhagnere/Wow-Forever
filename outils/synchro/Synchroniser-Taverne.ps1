# Synchroniser la Taverne : addons et sauvegardes de WoW Forever entre plusieurs PC, par Google Drive.
#
# A lancer jeu ferme, avant de jouer (recupere la version la plus recente) et apres avoir joue (l'envoie).
# Un seul PC fait foi a la fois : si les deux cotes ont change depuis la derniere synchronisation, rien n'est copie
# sans ton accord. Avant d'ecraser quoi que ce soit, une copie de ce qui est remplace est gardee sur le PC
# (dossier %LOCALAPPDATA%\TaverneSynchro\sauvegardes, cinq dernieres).
#
# Lancement : double-clic sur « Synchroniser la Taverne.cmd », ou
#   powershell -ExecutionPolicy Bypass -File Synchroniser-Taverne.ps1 [-Mode auto|envoyer|recevoir] [-Essai]
#   -Essai : montre ce qui serait fait, sans rien copier.
#
# Ce qui voyage : les dossiers d'addons listes dans la configuration (TaverneTrace, TaverneRoutes, TaverneMacros par
# defaut) et tout WTF\Account (sauvegardes du compte et de chaque personnage, macros, raccourcis), sans les copies
# de secours *.bak et *.old. Config.wtf (reglages graphiques propres a chaque PC) ne voyage pas.

[CmdletBinding()]
param(
    [ValidateSet("auto", "envoyer", "recevoir")]
    [string]$Mode = "auto",
    [switch]$Essai
)

$ErrorActionPreference = "Stop"
$VERSION = "1.0.0"

function Dire([string]$texte, [string]$couleur = "Gray") { Write-Host $texte -ForegroundColor $couleur }

# ---------------------------------------------------------------------------------------------------------------
# Configuration, gardee par PC dans %LOCALAPPDATA%\TaverneSynchro\config.json
# ---------------------------------------------------------------------------------------------------------------
$base = Join-Path $env:LOCALAPPDATA "TaverneSynchro"
if (-not (Test-Path $base)) { New-Item -ItemType Directory -Path $base | Out-Null }
$fichierConfig = Join-Path $base "config.json"
$fichierEtat = Join-Path $base "etat.json"

function Lire-Json([string]$chemin) {
    if (Test-Path $chemin) { return (Get-Content -Raw -Encoding UTF8 $chemin | ConvertFrom-Json) }
    return $null
}
function Ecrire-Json([string]$chemin, $objet) {
    $objet | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 -Path $chemin
}

function Trouver-Jeu {
    $candidats = @(
        "C:\WOW\World of Warcraft\_forever_",
        "C:\Program Files (x86)\World of Warcraft\_forever_",
        "C:\Program Files\World of Warcraft\_forever_",
        "D:\World of Warcraft\_forever_",
        "D:\WOW\World of Warcraft\_forever_",
        "E:\World of Warcraft\_forever_"
    )
    foreach ($c in $candidats) { if (Test-Path (Join-Path $c "Interface\AddOns")) { return $c } }
    return $null
}

function Trouver-Drive {
    foreach ($d in (Get-PSDrive -PSProvider FileSystem)) {
        foreach ($nom in @("Mon Drive", "My Drive")) {
            $p = Join-Path $d.Root $nom
            if (Test-Path $p) { return $p }
        }
    }
    return $null
}

$config = Lire-Json $fichierConfig
if (-not $config) { $config = [pscustomobject]@{ jeu = $null; drive = $null; addons = @("TaverneTrace", "TaverneRoutes", "TaverneMacros") } }

if (-not $config.jeu -or -not (Test-Path (Join-Path $config.jeu "Interface\AddOns"))) {
    $trouve = Trouver-Jeu
    if (-not $trouve) {
        $trouve = Read-Host "Dossier _forever_ du jeu introuvable. Colle son chemin (celui qui contient Interface et WTF)"
    }
    if (-not (Test-Path (Join-Path $trouve "Interface\AddOns"))) { throw "Pas de dossier Interface\AddOns dans : $trouve" }
    $config.jeu = $trouve
}
if (-not $config.drive -or -not (Test-Path $config.drive)) {
    $trouve = Trouver-Drive
    if (-not $trouve) {
        $trouve = Read-Host "Google Drive introuvable (dossier « Mon Drive »). Colle son chemin, par exemple G:\Mon Drive"
    }
    if (-not (Test-Path $trouve)) { throw "Dossier introuvable : $trouve" }
    $config.drive = $trouve
}
Ecrire-Json $fichierConfig $config

$jeu = $config.jeu
$depot = Join-Path $config.drive "Taverne-Synchro"
$donnees = Join-Path $depot "donnees"
$manifeste = Join-Path $depot "etat.json"

# Les morceaux qui voyagent : [nom dans le Drive] = chemin sur le PC
$morceaux = [ordered]@{}
foreach ($a in $config.addons) { $morceaux["AddOns\$a"] = Join-Path $jeu "Interface\AddOns\$a" }
$morceaux["WTF-Account"] = Join-Path $jeu "WTF\Account"

function Exclu([string]$nom) {
    return ($nom -like "*.bak") -or ($nom -like "*.old") -or ($nom -like "*avant-vidage*")
}

# ---------------------------------------------------------------------------------------------------------------
# Empreintes : contenu de chaque fichier (SHA-256), pour ne dependre ni des dates ni de l'ordre d'arrivee du Drive
# ---------------------------------------------------------------------------------------------------------------
function Fichiers([string]$racine) {
    $liste = @{}
    if (-not (Test-Path -LiteralPath $racine)) { return $liste }
    $racineNette = (Resolve-Path -LiteralPath $racine).ProviderPath.TrimEnd("\")
    foreach ($f in (Get-ChildItem -LiteralPath $racineNette -Recurse -File -Force)) {
        if (Exclu $f.Name) { continue }
        $rel = $f.FullName.Substring($racineNette.Length).TrimStart("\")
        $liste[$rel] = $f
    }
    return $liste
}

$cacheHash = @{}
function Hash($fichier) {
    $cle = $fichier.FullName + "|" + $fichier.Length + "|" + $fichier.LastWriteTimeUtc.Ticks
    if (-not $cacheHash.ContainsKey($cle)) { $cacheHash[$cle] = (Get-FileHash -Algorithm SHA256 -LiteralPath $fichier.FullName).Hash }
    return $cacheHash[$cle]
}

function Empreinte($racines) {
    $lignes = New-Object System.Collections.Generic.List[string]
    $n = 0
    foreach ($nom in $racines.Keys) {
        $fs = Fichiers $racines[$nom]
        foreach ($rel in ($fs.Keys | Sort-Object)) {
            $lignes.Add("$nom\$rel|" + (Hash $fs[$rel]))
            $n++
        }
    }
    $texte = [string]::Join("`n", $lignes)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $octets = [System.Text.Encoding]::UTF8.GetBytes($texte)
    return @{ empreinte = ([BitConverter]::ToString($sha.ComputeHash($octets)) -replace "-", ""); fichiers = $n }
}

function Racines-Locales { $r = [ordered]@{}; foreach ($k in $morceaux.Keys) { $r[$k] = $morceaux[$k] }; return $r }
function Racines-Drive { $r = [ordered]@{}; foreach ($k in $morceaux.Keys) { $r[$k] = Join-Path $donnees $k }; return $r }

# ---------------------------------------------------------------------------------------------------------------
# Copie miroir : la destination devient identique a la source (fichiers exclus laisses de cote des deux cotes)
# ---------------------------------------------------------------------------------------------------------------
function Miroir([string]$source, [string]$destination) {
    # source absente (addon pas installé de ce côté) : on ne touche pas à la destination
    if (-not (Test-Path -LiteralPath $source)) {
        Dire "  Absent, laissé tel quel de l'autre côté : $source" "Yellow"
        return @{ copies = 0; retires = 0 }
    }
    $src = Fichiers $source
    $dst = Fichiers $destination
    $copies = 0; $retires = 0
    foreach ($rel in $src.Keys) {
        $a = $src[$rel]
        $b = $dst[$rel]
        if ($b -and $b.Length -eq $a.Length -and (Hash $b) -eq (Hash $a)) { continue }
        $cible = Join-Path $destination $rel
        if (-not $Essai) {
            $dossier = Split-Path -Parent $cible
            if (-not (Test-Path -LiteralPath $dossier)) { New-Item -ItemType Directory -Path $dossier -Force | Out-Null }
            Copy-Item -LiteralPath $a.FullName -Destination $cible -Force
        }
        $copies++
    }
    foreach ($rel in $dst.Keys) {
        if (-not $src.ContainsKey($rel)) {
            if (-not $Essai) { Remove-Item -LiteralPath $dst[$rel].FullName -Force }
            $retires++
        }
    }
    if (-not $Essai -and (Test-Path -LiteralPath $destination)) {
        Get-ChildItem -LiteralPath $destination -Recurse -Directory -Force | Sort-Object { $_.FullName.Length } -Descending |
            Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force) } |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
    }
    return @{ copies = $copies; retires = $retires }
}

function Sauvegarder($racines, [string]$quoi) {
    if ($Essai) { return }
    $dossier = Join-Path $base ("sauvegardes\" + (Get-Date -Format "yyyy-MM-dd_HH-mm-ss") + "_" + $quoi)
    foreach ($nom in $racines.Keys) {
        if (Test-Path -LiteralPath $racines[$nom]) { [void](Miroir $racines[$nom] (Join-Path $dossier $nom)) }
    }
    $toutes = Get-ChildItem -LiteralPath (Join-Path $base "sauvegardes") -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending
    $toutes | Select-Object -Skip 5 | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force }
    Dire "  Copie de secours : $dossier" "DarkGray"
}

# ---------------------------------------------------------------------------------------------------------------
# Les deux sens
# ---------------------------------------------------------------------------------------------------------------
function Envoyer($empreinteLocale) {
    Dire "Envoi de ce PC vers le Drive…" "Cyan"
    if (Test-Path $donnees) { Sauvegarder (Racines-Drive) "drive-avant-envoi" }
    $c = 0; $r = 0
    foreach ($nom in $morceaux.Keys) {
        $res = Miroir $morceaux[$nom] (Join-Path $donnees $nom)
        $c += $res.copies; $r += $res.retires
    }
    Dire ("  {0} fichier(s) envoyé(s), {1} retiré(s) du Drive." -f $c, $r)
    if ($Essai) { Dire "Essai : rien n'a été copié." "Yellow"; return }
    $version = [guid]::NewGuid().ToString()
    $drive = Empreinte (Racines-Drive)
    Ecrire-Json $manifeste ([pscustomobject]@{
        version = $version; pc = $env:COMPUTERNAME; date = (Get-Date).ToString("dd/MM/yyyy HH:mm")
        empreinte = $drive.empreinte; fichiers = $drive.fichiers; outil = $VERSION })
    Ecrire-Json $fichierEtat ([pscustomobject]@{ versionVue = $version; empreinteLocale = $empreinteLocale.empreinte })
    Dire "Envoyé. Laisse Google Drive finir de téléverser (icône dans la barre des tâches) avant d'éteindre ce PC." "Green"
}

function Recevoir($m) {
    $drive = Empreinte (Racines-Drive)
    if ($drive.empreinte -ne $m.empreinte) {
        Dire "Le Drive n'a pas encore reçu tous les fichiers envoyés par $($m.pc) le $($m.date)." "Yellow"
        Dire "Attends que Google Drive ait fini de synchroniser, puis relance." "Yellow"
        return
    }
    Dire "Réception depuis le Drive (envoi de $($m.pc) le $($m.date))…" "Cyan"
    Sauvegarder (Racines-Locales) "pc-avant-reception"
    $c = 0; $r = 0
    foreach ($nom in $morceaux.Keys) {
        $res = Miroir (Join-Path $donnees $nom) $morceaux[$nom]
        $c += $res.copies; $r += $res.retires
    }
    Dire ("  {0} fichier(s) reçu(s), {1} retiré(s) de ce PC." -f $c, $r)
    if ($Essai) { Dire "Essai : rien n'a été copié." "Yellow"; return }
    $cacheHash.Clear()
    $apres = Empreinte (Racines-Locales)
    Ecrire-Json $fichierEtat ([pscustomobject]@{ versionVue = $m.version; empreinteLocale = $apres.empreinte })
    Dire "Reçu. Tu peux lancer le jeu." "Green"
}

# ---------------------------------------------------------------------------------------------------------------
# Programme
# ---------------------------------------------------------------------------------------------------------------
Dire "Synchroniser la Taverne $VERSION$(if ($Essai) { ' (essai, rien ne sera copié)' })" "White"
Dire "  Jeu   : $jeu" "DarkGray"
Dire "  Drive : $depot" "DarkGray"

$wow = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "*World of Warcraft*" }
if ($wow) { Dire "Le jeu est ouvert : ferme-le d'abord (il réécrit ses sauvegardes en quittant)." "Red"; return }

if (-not (Test-Path $donnees) -and -not $Essai) { New-Item -ItemType Directory -Path $donnees -Force | Out-Null }

$local = Empreinte (Racines-Locales)
$m = Lire-Json $manifeste
$etat = Lire-Json $fichierEtat
Dire ("  Ce PC : {0} fichier(s) suivis." -f $local.fichiers) "DarkGray"

if ($Mode -eq "envoyer") { Envoyer $local; return }
if ($Mode -eq "recevoir") {
    if (-not $m) { Dire "Rien dans le Drive pour l'instant : lance d'abord un envoi depuis le PC qui a tes routes." "Yellow"; return }
    Recevoir $m; return
}

# Mode auto
$sauvegardeLocale = Join-Path $jeu "WTF\Account"
$pcNeuf = -not (Get-ChildItem -LiteralPath $sauvegardeLocale -Recurse -File -Filter "TaverneTrace.lua" -ErrorAction SilentlyContinue)

if (-not $m) {
    if ($pcNeuf) { Dire "Rien à envoyer : ce PC n'a pas encore de routes. Lance d'abord la synchronisation sur le PC qui les a." "Yellow"; return }
    Dire "Premier envoi depuis ce PC." "Cyan"; Envoyer $local; return
}

if ($local.empreinte -eq $m.empreinte) {
    if (-not $Essai) { Ecrire-Json $fichierEtat ([pscustomobject]@{ versionVue = $m.version; empreinteLocale = $local.empreinte }) }
    Dire "Déjà à jour : ce PC et le Drive sont identiques (dernier envoi : $($m.pc), $($m.date))." "Green"
    return
}

if (-not $etat) {
    if ($pcNeuf) { Recevoir $m; return }
    $localChange = $true; $driveChange = $true
} else {
    $localChange = $local.empreinte -ne $etat.empreinteLocale
    $driveChange = $m.version -ne $etat.versionVue
}

if ($localChange -and -not $driveChange) { Envoyer $local; return }
if ($driveChange -and -not $localChange) { Recevoir $m; return }

Dire ""
Dire "Attention : ce PC ET le Drive ont changé depuis la dernière synchronisation." "Red"
Dire "  Drive : envoyé par $($m.pc) le $($m.date)." "Red"
Dire "  Ce PC : des parties ont été jouées ici sans être envoyées." "Red"
Dire "Une seule version peut être gardée (l'autre reste en copie de secours sur ce PC)." "Yellow"
$choix = Read-Host "E = garder CE PC et l'envoyer, R = garder le DRIVE et le recevoir, Entrée = ne rien faire"
switch ($choix.ToUpper()) {
    "E" { Envoyer $local }
    "R" { Recevoir $m }
    default { Dire "Rien n'a été copié." "Yellow" }
}
