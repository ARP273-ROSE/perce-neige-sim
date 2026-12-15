"""Fils de construction du moteur : ce que plusieurs fils écrivent à la fois reste sous verrou.

Une chaîne statique écrite par deux fils en même temps est libérée deux fois (plantage « double free » au chargement,
13/12/2026). Les lignes se construisent chacune sur un fil et fusionnent leurs maillages par MeshMerge : son nom de
fusion en cours et son premier accès au module de calcul ne s'écrivent que sous verrou.
"""
import re
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "godot_project" / "scripts"


def _fonctions(texte: str) -> dict:
    """{nom de fonction: corps} d'un script."""
    morceaux = re.split(r"(?m)^(?:static )?func (\w+)\(", texte)
    return {morceaux[k]: morceaux[k + 1] for k in range(1, len(morceaux) - 1, 2)}


def test_nom_de_fusion_ecrit_sous_verrou():
    texte = (SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8")
    for nom, corps in _fonctions(texte).items():
        ecrit = re.search(r"(?m)^\s*_ctx\s*=", corps)
        lit = re.search(r"\b_ctx\b", corps)
        if nom in ("_noter_ctx", "_lire_ctx"):
            assert lit and corps.index("verrou.lock()") < lit.start() < corps.index("verrou.unlock()")
        else:
            assert not ecrit and not lit, f"{nom} touche _ctx sans verrou"


def test_module_de_calcul_cherche_sous_verrou():
    corps = _fonctions((SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8"))["_outils_cpp"]
    pose = corps.index("_outils = ClassDB.instantiate")
    assert corps.index("verrou.lock()") < pose < corps.index("_outils_cherche = true") < corps.index("verrou.unlock()")


# Caches statiques remplis pendant la construction des lignes (sur un fil par ligne) : chaque lecture ou écriture sous
# le verrou de son script (audit du 14/12/2026, I2).
CACHES = {
    "ligne_remontee.gd": ("_caches_verrou", ["_periodes", "_trou_vide", "_mats_capot", "_miroirs", "_tires_maillages"]),
    "vehicule_remontee.gd": ("_caches_verrou", ["_numeros", "_modeles", "_px_textes", "_mats_texte", "_cache_cabines",
                                                  "_tex_aigle", "_pax_maillages"]),
    "extrusion_voie.gd": ("_verrou", ["_cpp", "_cpp_cherche"]),
}


def _sous_verrou(corps: str, pos: int, verrou: str) -> bool:
    avant = corps[:pos]
    return avant.rfind(verrou + ".lock()") > avant.rfind(verrou + ".unlock()")


def test_caches_des_remontees_sous_verrou():
    for script, (verrou, noms) in CACHES.items():
        texte = (SCRIPTS / script).read_text(encoding="utf-8")
        assert f"static var {verrou}: Mutex = Mutex.new()" in texte
        for fonction, corps in _fonctions(texte).items():
            for nom in noms:
                for m in re.finditer(rf"(?<![\w.]){nom}\b", corps):
                    debut = corps.rfind("\n", 0, m.start()) + 1
                    if corps[debut:m.start()].lstrip().startswith(("#", "##")) or corps[debut:].startswith("static var"):
                        continue
                    assert _sous_verrou(corps, m.start(), verrou), f"{script} : {fonction} touche {nom} sans verrou"


def test_verrous_des_caches_sans_attente_ni_verrou_imbrique():
    """Entre lock() et unlock() : ni await, ni autre verrou (pas d'interblocage possible)."""
    for script, (verrou, _noms) in CACHES.items():
        texte = (SCRIPTS / script).read_text(encoding="utf-8")
        for fonction, corps in _fonctions(texte).items():
            for m in re.finditer(rf"{verrou}\.lock\(\)", corps):
                fin = corps.index(f"{verrou}.unlock()", m.end())
                dessous = corps[m.end():fin]
                assert "await" not in dessous and ".lock()" not in dessous, f"{script} : {fonction}"


def test_derniere_etape_sous_verrou():
    """Chaîne écrite par le fil de construction, lue par PerfManager : le plantage constaté le 13/12/2026 dans Cimes."""
    for nom, corps in _fonctions((SCRIPTS / "ligne_remontee.gd").read_text(encoding="utf-8")).items():
        for m in re.finditer(r"(?<!\w)_derniere_etape\b", corps):
            debut = corps.rfind("\n", 0, m.start()) + 1
            if corps[debut:].startswith("static var") or corps[debut:].startswith("#"):
                continue
            assert _sous_verrou(corps, m.start(), "_etape_verrou"), nom
    for script in SCRIPTS.glob("*.gd"):
        assert not re.search(r"\.derniere_etape\b(?!\()", script.read_text(encoding="utf-8")), script.name
