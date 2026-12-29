"""Démarrage des remontées : une accélération par type (TSF, TCD, TSD, 3S), rien de changé pour les autres.
Le calcul lui-même est vérifié par godot_project/bench_demarrages_3d.gd."""
import re
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent.parent / "godot_project" / "scripts"
LIGNE = (SCRIPTS / "ligne_remontee.gd").read_text(encoding="utf-8")


def _lois() -> dict:
    return {g: float(a) for g, a in re.findall(r'"(\w+)": ([\d.]+)', LIGNE.split("const A_DEMARRAGE: Dictionary = ")[1].split("\n")[0])}


def test_accelerations_par_type():
    lois = _lois()
    assert set(lois) == {"tsf", "tsd", "tcd", "3s"}
    assert all(0.15 <= a <= 0.5 for a in lois.values())       # guide RM2, A5 - 5.7
    # un télésiège fixe arrive à sa vitesse bien avant un débrayable, une télécabine et un 3S
    durees = {"tsf": 2.3 / lois["tsf"], "tsd": 5.0 / lois["tsd"], "tcd": 6.0 / lois["tcd"], "3s": 7.5 / lois["3s"]}
    assert durees["tsf"] < 0.5 * durees["tsd"] < durees["tsd"] < durees["tcd"] < durees["3s"] <= 50.0


def test_hors_perimetre():
    assert "const T_DEMARRAGE: float = 50.0" in LIGNE and "const T_DEMARRAGE_TK: float = 8.0" in LIGNE
    assert "const A_DEMARRAGE_PULSE: float = 0.3 " in LIGNE
    assert "if funitel() or pulsee() or vaetvient():\n\t\treturn vitesse / T_DEMARRAGE" in LIGNE
    for f in ("telepherique.gd", "funival.gd", "funi_air_libre.gd", "funi_souterrain.gd"):
        texte = (SCRIPTS / f).read_text(encoding="utf-8")
        assert "A_DEMARRAGE" not in texte and "a_demarrage(" not in texte, f
