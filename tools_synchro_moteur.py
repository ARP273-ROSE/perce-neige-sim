"""Synchronise le moteur 3D du simulateur sur le moteur commun du dépôt Cimes.

Le moteur 3D (godot_project/) est le même que celui de Cimes (dossier moteur/ de son dépôt) : on le recopie tel quel
pour que la scène Tignes – Val d'Isère reste identique dans les deux programmes. Restent propres au simulateur :
  - export_presets.cfg (préréglages d'export du simulateur, page web iOS comprise) ;
  - la porte des stations de Cimes (moteur/cimes/, autoload CimesPorte) : le simulateur n'ouvre que Tignes ;
  - les modèles 3D sous licence (modeles_prives/) : jamais dans ce dépôt public. Ils viennent du dépôt privé
    Cimes-modeles (dernier commit, dossiers complet/, leger/, sons/) et sont recopiés dans godot_project/modeles_prives/
    (hors git, comme dans Cimes) ; sans eux, le moteur garde son dessin. Les modèles publics de Cimes (moteur/modeles/,
    la dameuse) sont recopiés comme le reste du moteur ;
  - les scripts propres au simulateur absents de Cimes (écran de chargement…), laissés en place ;
  - les sons que Cimes-modeles fournit aussi (sons/complet|leger/NOM.wav) : Cimes peut les garder dans son dépôt
    public, mais le simulateur ne les reçoit que dans modeles_prives/ (décision du 22/12/2026, sons de téléphérique
    « Meiringen-Reuti ») ; une copie publique déjà présente dans godot_project/sounds/ est retirée.
Le module C++ (gdextension/src) suit moteur_cpp/src du même dépôt.

Usage : python tools_synchro_moteur.py CHEMIN_DU_DEPOT_CIMES [révision, défaut main] [--modeles CHEMIN_DE_CIMES-MODELES] [--modeles-rev RÉVISION, défaut HEAD]
(défaut : Cimes-modeles à côté du dépôt Cimes ; s'il manque, modeles_prives/ n'est pas touché)
"""
import io
import json
import shutil
import subprocess
import sys
import tarfile
from pathlib import Path

RACINE = Path(__file__).resolve().parent
PROJET = RACINE / "godot_project"
CPP = RACINE / "gdextension" / "src"

# chemins de moteur/ jamais recopiés (relatifs à moteur/)
EXCLUS_DOSSIERS = ("cimes/", "modeles_prives/")
# logos/ : seulement la feuille de ce domaine (Tignes, Val d'Isère, STGM) ; ni les autres stations, ni les constructeurs
STATION = "tignes-val-disere"
LOGOS = {f"logos/{STATION}.png", f"logos/{STATION}.png.import", "logos/logos.json"}
PRIVES = PROJET / "modeles_prives"
DOSSIERS_PRIVES = ("complet/", "leger/", "sons/")
EXCLUS_FICHIERS = {"ORIGINE", "cimes.gdextension", "export_presets.cfg"}


def _exclu(rel: str) -> bool:
    nom = rel.rsplit("/", 1)[-1]
    if rel.startswith("logos/"):
        return rel not in LOGOS
    return rel.startswith(EXCLUS_DOSSIERS) or rel in EXCLUS_FICHIERS or nom.startswith("x_")


def _logos_du_domaine(texte: str) -> str:
    """logos.json de Cimes, réduit aux logos de la feuille du domaine et à ses lignes."""
    j = json.loads(texte)
    logos = {k: v for k, v in j["logos"].items() if v[0] == STATION}
    st = j["stations"][STATION]
    poses = {p[0] for groupe in (st.get("lignes", {}), st.get("secteurs", {})) for g in groupe.values()
             for liste in g.values() for p in liste}
    if poses - set(logos):
        raise SystemExit(f"logos posés mais absents de la feuille du domaine : {sorted(poses - set(logos))}")
    lignes = set(st.get("lignes", {}))
    return json.dumps({
        "images": {STATION: j["images"][STATION]},
        "logos": logos,
        "encres": {k: v for k, v in j.get("encres", {}).items() if k in logos},
        "variantes": {k: w for k, v in j.get("variantes", {}).items() if k in logos and (w := [x for x in v if x in logos])},
        "stations": {STATION: st},
        "a_part": [x for x in j.get("a_part", []) if x in lignes],
        "caisses": {k: v for k, v in j.get("caisses", {}).items() if k in lignes},
    }, ensure_ascii=False, indent=1) + "\n"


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


def _modeles_prives(depot_modeles: Path, rev: str = "HEAD") -> str:
    """Recopie le commit rev (défaut : le dernier) de Cimes-modeles dans godot_project/modeles_prives/ (hors git) ; retire ce qui n'y est plus."""
    if not (depot_modeles / ".git").exists():
        return f"modèles privés : {depot_modeles} absent, modeles_prives/ laissé tel quel"
    sha = subprocess.run(["git", "-C", str(depot_modeles), "rev-parse", rev], capture_output=True, text=True,
                         check=True).stdout.strip()
    archive = subprocess.run(["git", "-C", str(depot_modeles), "archive", sha, *DOSSIERS_PRIVES],
                             capture_output=True, check=True).stdout
    gardes = set()
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        for m in tar.getmembers():
            if not m.isfile():
                continue
            donnees = tar.extractfile(m).read()
            cible = PRIVES / m.name
            gardes.add(cible)
            cible.parent.mkdir(parents=True, exist_ok=True)
            if not cible.exists() or cible.read_bytes() != donnees:
                cible.write_bytes(donnees)
    retires = 0
    if PRIVES.exists():
        for f in PRIVES.rglob("*"):
            # les .import et .uid sont écrits par Godot à côté des modèles : gardés tant que leur modèle l'est
            base = f.with_suffix("") if f.suffix in (".import", ".uid") else f
            if f.is_file() and base not in gardes:
                f.unlink()
                retires += 1
    return f"modèles privés {sha[:10]} : {len(gardes)} fichiers dans modeles_prives/ (hors git), {retires} retirés"


def _sons_prives(depot_modeles: Path, rev: str) -> set:
    """Noms des sons (« tph_cabine.wav ») fournis par le commit rev de Cimes-modeles (sons/complet|leger/)."""
    if not (depot_modeles / ".git").exists():
        return set()
    noms = subprocess.run(["git", "-C", str(depot_modeles), "ls-tree", "-r", "--name-only", rev, "sons/"],
                          capture_output=True, text=True, check=True).stdout.split()
    return {n.rsplit("/", 1)[-1] for n in noms if n.endswith(".wav")}


def main() -> int:
    args = sys.argv[1:]
    depot_modeles = None
    rev_modeles = "HEAD"
    if "--modeles-rev" in args:
        i = args.index("--modeles-rev")
        rev_modeles = args[i + 1]
        del args[i:i + 2]
    if "--modeles" in args:
        i = args.index("--modeles")
        depot_modeles = Path(args[i + 1])
        del args[i:i + 2]
    if not args:
        print(__doc__)
        return 2
    depot = Path(args[0])
    rev = args[1] if len(args) > 1 else "main"
    if depot_modeles is None:
        depot_modeles = depot.resolve().parent / "Cimes-modeles"
    sha = subprocess.run(["git", "-C", str(depot), "rev-parse", rev], capture_output=True, text=True,
                         check=True).stdout.strip()
    archive = subprocess.run(["git", "-C", str(depot), "archive", sha, "moteur", "moteur_cpp/src"],
                             capture_output=True, check=True).stdout
    copies, cpp = 0, 0
    sons_prives = _sons_prives(depot_modeles, rev_modeles)
    sons_retires = 0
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
                nom = rel.rsplit("/", 1)[-1]
                if rel.startswith("sounds/") and nom.removesuffix(".import") in sons_prives:
                    if (PROJET / rel).exists():
                        (PROJET / rel).unlink()
                        sons_retires += 1
                    continue
                cible = PROJET / rel
                if rel == "project.godot":
                    donnees = _projet_godot(donnees.decode("utf-8")).encode("utf-8")
                if rel == "logos/logos.json":
                    donnees = _logos_du_domaine(donnees.decode("utf-8")).encode("utf-8")
                copies += 1
            cible.parent.mkdir(parents=True, exist_ok=True)
            if not cible.exists() or cible.read_bytes().replace(b"\r\n", b"\n") != donnees.replace(b"\r\n", b"\n"):
                cible.write_bytes(donnees)
    (PROJET / "ORIGINE_MOTEUR").write_text(f"moteur commun du dépôt Cimes, révision {sha}\n", encoding="utf-8")
    propres = sorted(p.name for p in (PROJET / "scripts").glob("*.gd")
                     if not subprocess.run(["git", "-C", str(depot), "cat-file", "-e", f"{sha}:moteur/scripts/{p.name}"],
                                           capture_output=True).returncode == 0)
    print(f"moteur {sha[:10]} : {copies} fichiers du moteur, {cpp} du module C++ ; sons privés laissés hors dépôt : "
          f"{len(sons_prives)}, copies publiques retirées : {sons_retires}")
    print(_modeles_prives(depot_modeles, rev_modeles))
    print("scripts propres au simulateur (absents de Cimes) : " + (", ".join(propres) or "aucun"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
