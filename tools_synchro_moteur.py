"""Synchronise le moteur 3D du simulateur sur le moteur commun du dépôt Cimes.

Le moteur 3D (godot_project/) est le même que celui de Cimes (dossier moteur/ de son dépôt) : on le recopie tel quel
pour que la scène Tignes – Val d'Isère reste identique dans les deux programmes. Restent propres au simulateur :
  - export_presets.cfg (préréglages d'export du simulateur, page web iOS comprise) ;
  - la porte des stations de Cimes (moteur/cimes/, autoload CimesPorte) : le simulateur n'ouvre que Tignes ;
  - les modèles 3D sous licence (modeles/, modeles_prives/) : jamais dans ce dépôt public ;
  - les scripts propres au simulateur absents de Cimes (écran de chargement…), laissés en place.
Le module C++ (gdextension/src) suit moteur_cpp/src du même dépôt.

Usage : python tools_synchro_moteur.py CHEMIN_DU_DEPOT_CIMES [révision, défaut main]
"""
import io
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

RACINE = Path(__file__).resolve().parent
PROJET = RACINE / "godot_project"
CPP = RACINE / "gdextension" / "src"

# chemins de moteur/ jamais recopiés (relatifs à moteur/)
EXCLUS_DOSSIERS = ("cimes/", "modeles/", "modeles_prives/")
EXCLUS_FICHIERS = {"ORIGINE", "cimes.gdextension", "export_presets.cfg"}


def _exclu(rel: str) -> bool:
    nom = rel.rsplit("/", 1)[-1]
    return rel.startswith(EXCLUS_DOSSIERS) or rel in EXCLUS_FICHIERS or nom.startswith("x_")


def _projet_godot(texte: str) -> str:
    """project.godot de Cimes, au nom du simulateur et sans la porte des stations."""
    texte = texte.replace('config/name="Cimes"', 'config/name="Perce-Neige Simulator 3D"')
    lignes, garder, sortie = texte.splitlines(), True, []
    for ligne in lignes:
        if ligne.strip() == "[autoload]":
            garder = False
            continue
        if not garder and ligne.startswith("["):
            garder = True
        if garder:
            sortie.append(ligne)
    return "\n".join(sortie).rstrip("\n") + "\n"


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    depot = Path(sys.argv[1])
    rev = sys.argv[2] if len(sys.argv) > 2 else "main"
    sha = subprocess.run(["git", "-C", str(depot), "rev-parse", rev], capture_output=True, text=True,
                         check=True).stdout.strip()
    archive = subprocess.run(["git", "-C", str(depot), "archive", sha, "moteur", "moteur_cpp/src"],
                             capture_output=True, check=True).stdout
    copies, cpp = 0, 0
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        for m in tar.getmembers():
            if not m.isfile():
                continue
            donnees = tar.extractfile(m).read()
            if m.name.startswith("moteur_cpp/src/"):
                cible = CPP / m.name.removeprefix("moteur_cpp/src/")
                cpp += 1
            else:
                rel = m.name.removeprefix("moteur/")
                if _exclu(rel):
                    continue
                cible = PROJET / rel
                if rel == "project.godot":
                    donnees = _projet_godot(donnees.decode("utf-8")).encode("utf-8")
                copies += 1
            cible.parent.mkdir(parents=True, exist_ok=True)
            if not cible.exists() or cible.read_bytes().replace(b"\r\n", b"\n") != donnees.replace(b"\r\n", b"\n"):
                cible.write_bytes(donnees)
    (PROJET / "ORIGINE_MOTEUR").write_text(f"moteur commun du dépôt Cimes, révision {sha}\n", encoding="utf-8")
    propres = sorted(p.name for p in (PROJET / "scripts").glob("*.gd")
                     if not subprocess.run(["git", "-C", str(depot), "cat-file", "-e", f"{sha}:moteur/scripts/{p.name}"],
                                           capture_output=True).returncode == 0)
    print(f"moteur {sha[:10]} : {copies} fichiers du moteur, {cpp} du module C++")
    print("scripts propres au simulateur (absents de Cimes) : " + (", ".join(propres) or "aucun"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
