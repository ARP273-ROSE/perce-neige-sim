"""Bouton ARRÊT du pupitre (consigne à 0 %) et touche 0 du clavier (zoom de la coupe).

Le bouton envoie la touche 0 ; une branche plus haut dans keyPressEvent la prenait pour « zoom à 1 », et la
consigne ne tombait jamais (relevé en comparant l'aide au code, 22/12/2026).
"""
import os
import sys
from pathlib import Path

import pytest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from PyQt6.QtCore import QPoint, Qt  # noqa: E402
from PyQt6.QtTest import QTest  # noqa: E402
from PyQt6.QtWidgets import QApplication  # noqa: E402

import perce_neige_sim as pn  # noqa: E402


@pytest.fixture(scope="module")
def jeu(tmp_path_factory):
    app = QApplication.instance() or QApplication(sys.argv)
    data = tmp_path_factory.mktemp("pn_arret")
    pn._persistent_data_dir = lambda: Path(data)
    pn._writable_dir = lambda: Path(data)
    try:
        win = pn.MainWindow()
    except Exception as e:
        pytest.skip(f"MainWindow impossible hors écran : {e}")
    g = win.game
    g._show_help = False
    g.new_trip()
    g.resize(1536, 1000)
    app.processEvents()
    g.grab()
    yield app, g
    win.close()
    app.processEvents()


def test_clic_arret_coupe_la_consigne(jeu):
    app, g = jeu
    zones = {int(qk): rect for rect, qk, _h in g._hit_zones}
    assert int(Qt.Key.Key_0) in zones, "bouton ARRÊT absent du pupitre"
    g.state.train.speed_cmd = 0.6
    g._profile_zoom = 2.0
    k = g._ui_k()
    c = zones[int(Qt.Key.Key_0)].center()
    QTest.mouseClick(g, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier,
                     QPoint(round(c.x() * k), round(c.y() * k)))
    app.processEvents()
    assert g.state.train.speed_cmd == 0.0
    assert g._profile_zoom == 2.0


def test_touche_0_remet_le_zoom(jeu):
    app, g = jeu
    g.state.train.speed_cmd = 0.6
    g._profile_zoom = 2.0
    QTest.keyClick(g, Qt.Key.Key_0)
    app.processEvents()
    assert g._profile_zoom == 1.0
    assert g.state.train.speed_cmd == 0.6
