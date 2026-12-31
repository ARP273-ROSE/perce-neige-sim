"""Fermeture et rangement des remontées : entrées réseau admises par le relais, piques à jour, fonction active, fermeture automatique éteinte."""
import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SCRIPTS = RACINE / "godot_project" / "scripts"
sys.path.insert(0, str(RACINE / "reseau" / "relais"))

import salons  # noqa: E402


def _lire(nom):
    return (SCRIPTS / nom).read_text(encoding="utf-8")


def test_entrees_admises_par_le_relais():
    """Les entrées ajoutées passent le relais tel qu'il est en ligne : même forme que les pannes, huit nombres au plus."""
    ligne = ["tcd10_exemple_rg", 0.0, 0.0, 1.0, 0, 0, 0.0, [3.0, 1001.0, 12.345, 9328.0, 3904.0, 903.0, 5.0, 300.0]]
    station = ["station_rangement", 0.0, 0.0, 0.0, 0, 0, 0.0, [1.0, 2.0]]
    m = salons.valider(json.dumps({"t": "lignes", "d": [station, ligne], "tc": 1.0}))
    assert [e[0] for e in m["d"]] == ["station_rangement", "tcd10_exemple_rg"]
    assert m["d"][1][7] == ligne[7]


def test_sortir_une_cabine_passe_en_ordre_connu():
    """« Sortir une cabine » est un départ de cran 9 : le relais l'admet, une version d'avant y voit un simple départ."""
    m = salons.valider(json.dumps({"t": "cmd", "l": "tcd10_exemple", "a": 2, "o": "demarrer", "k": 9, "tc": 1.0}))
    assert (m["o"], m["k"]) == ("demarrer", 9)
    assert re.search(r"const K_UNE: int = 9\b", _lire("reseau_client.gd"))


def test_jamais_plus_de_huit_nombres():
    """Trois nombres, puis les suites deux par deux : le code refuse au-delà de dix suites."""
    assert "s.size() > 11" in _lire("rangement_ligne.gd")
    assert 3 + 10 // 2 == salons.EXTRA_MAX


def test_fermeture_automatique_eteinte_par_defaut():
    assert "static var fermeture_auto: bool = false" in _lire("rangement_station.gd")


def test_skieurs_du_decor_partent():
    """Dès l'ordre de fermer, plus personne ne vient : le tirage des passagers et les files suivent le même état."""
    assert "if not accueille(lg, h):" in _lire("occupation_remontees.gd")
    assert "OccupationRemontees.closes[String(l.name)]" in _lire("rangement_ligne.gd")
    assert _lire("skieurs_pistes.gd").count("OccupationRemontees.accueille(") >= 4


def test_piques_connues():
    connues = set(re.findall(r'"(RANG_[A-Z_]+)"', _lire("piques_rangement.gd")))
    for nom in ("rangement_ligne.gd", "rangement_station.gd"):
        assert set(re.findall(r'"(RANG_[A-Z_]+)"', _lire(nom))) <= connues


def test_table_de_la_station():
    """Chaque remontée de la table existe dans la station, avec un type connu ; « aucun » n'y est pas écrit."""
    d = json.loads((RACINE / "godot_project" / "data" / "station" / "domaine.json").read_text(encoding="utf-8"))
    table = d["tables"]["RANGEMENT"]
    connues = {p.stem for p in (RACINE / "godot_project" / "data" / "remontees").glob("*.json")}
    assert table and set(table) <= connues
    assert {x["type"] for x in table.values()} <= {"accole", "souterrain", "mixte", "contour"}
    assert '"dessin"' not in json.dumps(table)


def test_active_par_defaut():
    assert 'static var autorise: bool = not "--sans-rangement" in OS.get_cmdline_user_args()' in _lire("rangement_station.gd")
