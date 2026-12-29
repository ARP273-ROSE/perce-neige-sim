"""Menu FERMETURE du pupitre des remontées : état, choix possibles, commande renvoyée à la vue 3D, dessin.

Exécution : QT_QPA_PLATFORM=offscreen pytest tests/test_pupitre_rangement.py -v
"""
import os
import sys

import pytest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import pupitre_remontee as pr  # noqa: E402

RG = {"etat": "ouverte", "ranges": 0, "nombre": 57, "range": True, "cabine": False, "station": False,
      "fermees": 0, "total": 16, "hote": True}


def possibles(**k):
    return {c[2] for c in pr.choix_rangement({**RG, **k}) if c[3]}


def test_vue_3d_sans_la_cle():
    assert pr.rangement({"id": "x"}) is None
    assert pr.rangement(None) is None
    assert pr.rangement({"rangement": {"etat": "inconnu"}}) is None


def test_choix_possibles():
    assert possibles() == {"fermer", "fermer_station"}
    assert possibles(hote=False) == set()
    assert possibles(etat="arretee", fermees=1) == {"rallumer", "une", "fermer_station", "rallumer_tout"}
    assert possibles(etat="range", station=True) == {"rallumer", "rallumer_tout"}
    assert "une" not in {c[2] for c in pr.choix_rangement({**RG, "range": False})}


def test_etats_en_clair():
    assert pr.etat_rangement({**RG, "etat": "range", "ranges": 12})[1] == "Fermée, elle se range (12 / 57)"
    assert pr.etat_rangement({**RG, "etat": "remet", "ranges": 12})[0] == "Open, vehicles coming back out (45 / 57)"
    assert pr.etat_station({**RG, "station": True, "fermees": 9})[1] == "Fermeture en cours : 9 remontées sur 16 fermées"


def test_commande_ne_passe_pas_en_manuel():
    m = pr.ModeleRemontee()
    m.recevoir({"id": "a", "nom": "A", "mode": "auto", "rangement": RG}, 1.0)
    m.commander("rangement", "fermer", 1.0)
    assert m.d["mode"] == "auto"
    assert m.a_envoyer(1.1)[0][2:] == ["rangement", "fermer"]


def test_menu_et_bouton():
    qt = pytest.importorskip("PyQt6.QtWidgets")
    app = qt.QApplication.instance() or qt.QApplication([])
    import perce_neige_sim as pns
    m = pr.ModeleRemontee()
    m.recevoir({"id": "a", "nom": "A", "rangement": {**RG, "etat": "arretee", "fermees": 1}}, 1.0)
    vus = []
    dlg = pns.RangementRemonteeDialog(m, lambda c, a: vus.append((c, a)))
    assert dlg.boutons["une"].isEnabled() and not dlg.boutons["fermer"].isEnabled()
    dlg.boutons["une"].click()
    assert vus == [("rangement", "une")]
    assert app is not None
