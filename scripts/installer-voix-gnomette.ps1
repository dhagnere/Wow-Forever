# Installe la voix de la gnomette des Carnets de Jobwow sur ce PC Windows, une seule fois : npm run voix:gnomette
# (appelé aussi à la fin de npm run voix:installer). Ensuite, npm run carnet la fait d'office avant le rendu.
#
# Kokoro (voix française « ff_siwis », modèle Apache 2.0, kokoro-onnx, calcul au processeur) et le vocodeur WORLD
# (pyworld) qui la rend aiguë et expressive, comme dans l'épisode 1. Tout va dans l'environnement .voix du site
# (créé par npm run voix:installer, ou ici s'il manque) ; le modèle (environ 350 Mo) dans .voix\kokoro.

$ErrorActionPreference = "Stop"
$racine = Split-Path -Parent $PSScriptRoot
$env_voix = Join-Path $racine ".voix"
$pyVoix = Join-Path $env_voix "Scripts\python.exe"

if (-not (Test-Path $pyVoix)) {
    Write-Host "Environnement .voix absent : création avec le Python du PC."
    if (Get-Command py -ErrorAction SilentlyContinue) { & py -m venv $env_voix } else { & python -m venv $env_voix }
    if ($LASTEXITCODE -ne 0) { throw "Création de l'environnement .voix impossible." }
}

Write-Host "Voix de la gnomette (Carnets de Jobwow) : Kokoro et WORLD" -ForegroundColor Yellow
& $pyVoix -m pip install --upgrade pip
& $pyVoix -m pip install kokoro-onnx soundfile
if ($LASTEXITCODE -ne 0) { Write-Host "Kokoro ne s'installe pas avec ce Python : la gnomette n'aura pas de voix. Installez Python 3.12 (python.org), supprimez le dossier .voix et relancez npm run voix:installer." -ForegroundColor Red }
# WORLD : pyworld-prebuilt (même module « pyworld », déjà compilé pour Windows jusqu'à Python 3.14) ; pyworld seul
# demande les outils de compilation Microsoft C++ avec Python 3.14
& $pyVoix -c "import pyworld" 2>$null
if ($LASTEXITCODE -ne 0) { & $pyVoix -m pip install pyworld-prebuilt }
if ($LASTEXITCODE -ne 0) { Write-Host "WORLD (pyworld-prebuilt) ne s'installe pas : la voix de la gnomette sera seulement remontée, sans le travail d'intonation de l'épisode 1." -ForegroundColor Red }
$kokoro = Join-Path $env_voix "kokoro"
New-Item -ItemType Directory -Force -Path $kokoro | Out-Null
$base = "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0"
# tailles attendues : un téléchargement interrompu est repris au lancement suivant
$tailles = @{ "kokoro-v1.0.onnx" = 325532387; "voices-v1.0.bin" = 28214398 }
foreach ($f in "kokoro-v1.0.onnx", "voices-v1.0.bin") {
    $dest = Join-Path $kokoro $f
    if (-not (Test-Path $dest) -or (Get-Item $dest).Length -ne $tailles[$f]) {
        Write-Host "Téléchargement de $f…"
        Invoke-WebRequest -Uri "$base/$f" -OutFile $dest -UseBasicParsing
    }
}
& $pyVoix -c "from kokoro_onnx import Kokoro; import os; d=os.path.join(r'$kokoro'); Kokoro(os.path.join(d,'kokoro-v1.0.onnx'), os.path.join(d,'voices-v1.0.bin')); print('Voix de la gnomette prête')"
if ($LASTEXITCODE -eq 0) { Write-Host "Terminé. npm run carnet fera la voix de la gnomette avant chaque rendu des Carnets." -ForegroundColor Green }
