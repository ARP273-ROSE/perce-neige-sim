"""Pannes des remontées : pas de panne sans cause ni effet déclarés (PhysiquePannes.FICHES, docs/PANNES.md)."""
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
SCRIPTS = RACINE / "godot_project" / "scripts"
PANNES = (SCRIPTS / "pannes_remontees.gd").read_text(encoding="utf-8")
PHYS = (SCRIPTS / "physique_pannes.gd").read_text(encoding="utf-8")
EXPL = (SCRIPTS / "exploitation_remontee.gd").read_text(encoding="utf-8")


def _catalogue() -> dict:
    corps = PANNES[PANNES.index("const P: Dictionary"):PANNES.index("## Pannes possibles pour un groupe")]
    morceaux = re.split(r'^\t"(\w+)": \{(?="g")', corps, flags=re.M)
    return dict(zip(morceaux[1::2], morceaux[2::2]))


def _fiches() -> dict:
    return dict(re.findall(r'^\t"(\w+)": \{("type".*)\},$', PHYS, re.M))


def _nombre(champ: str, texte: str) -> float:
    return float(re.search(r'"%s": ([\d.]+)' % champ, texte)[1])


def test_chaque_panne_a_sa_cause_et_son_effet():
    pannes, fiches = _catalogue(), _fiches()
    assert len(pannes) > 55
    assert set(pannes) == set(fiches)
    for nom, f in fiches.items():
        assert re.search(r'"type": "(mesure|evenement)"', f), nom
        for champ in ("cause", "effet"):
            m = re.search(r'"%s": "([^"]*)"' % champ, f)
            assert m and len(m[1]) > 4, f"{nom} : {champ} absent"


def test_mesures_avec_hysteresis():
    """Un modèle (sain, panne, tau) passe son seuil quand la cause agit, et revient au-delà de « retour » une fois réparé."""
    n = 0
    for nom, f in _fiches().items():
        if '"tau"' not in f:
            continue
        n += 1
        sain, seuil, retour, panne = (_nombre(c, f) for c in ("sain", "seuil", "retour", "panne"))
        assert sain < retour < seuil < panne or sain > retour > seuil > panne, nom
        assert _nombre("tau", f) > 0.0
    assert n >= 10


def test_chauffe_calmee_par_le_plafond():
    """Température : au plafond de vitesse de la panne, l'échauffement reste sous le seuil (machinerie à 15 °C)."""
    pannes = _catalogue()
    for nom, f in _fiches().items():
        if '"marche": true' in f:
            cap = _nombre("cap", pannes[nom])
            assert 15.0 + (_nombre("panne", f) - 15.0) * cap < _nombre("seuil", f), nom


def test_hasard_sans_temps_ni_grave():
    pannes, fiches = _catalogue(), _fiches()
    for nom, p in pannes.items():
        if '"grav": "grave"' in p or ('"naturelle": true' in fiches[nom] and nom != "balancement"):
            assert _nombre("poids", p) == 0.0, nom
    # une panne tirée au hasard passe par sa cause, jamais par le message directement
    assert "PannesRemontees.au_hasard(groupe, _facteur, _derniere)" in EXPL
    assert "phys.imposer(id, menu)" in EXPL


def test_document_a_jour():
    doc = (RACINE / "docs" / "PANNES.md").read_text(encoding="utf-8")
    for nom in _catalogue():
        assert f"(`{nom}`)" in doc, nom
