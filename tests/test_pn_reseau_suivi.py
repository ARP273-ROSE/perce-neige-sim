"""Pupitre du PC et salon réseau de la 3D (11/12/2026).

Lancé depuis Cimes, le pupitre ouvre la 3D en mode client. Quand un autre joueur du salon mène le
funiculaire, la 3D suivait sa rame mais le pupitre gardait la sienne : deux rames différentes, et
les commandes du pupitre restaient sans effet. Désormais la 3D relaie l'état du pilote
(« pn_suivi »), le pupitre le suit, et un geste au pupitre demande la main (compteur « pn_main »).

La vue 3D est remplacée par un faux pont (comme test_retour_3d).

Exécution : QT_QPA_PLATFORM=offscreen pytest tests/test_pn_reseau_suivi.py -v
"""
import os
import sys
from pathlib import Path

import pytest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from PyQt6.QtCore import QEvent, Qt  # noqa: E402
from PyQt6.QtGui import QKeyEvent  # noqa: E402
from PyQt6.QtWidgets import QApplication  # noqa: E402

import perce_neige_sim as pn  # noqa: E402

DT = 1.0 / 60.0


class FauxPont:
    def __init__(self):
        self.a_poster = []
        self.etats = []
        self.bundled_dir = None
        self.quality = "auto"
        self.messages_recus = 0
        self.t_dernier_message = 0.0

    def qualite_effective(self):
        return self.quality

    def code_sortie(self):
        return None

    def is_running(self):
        return True

    def poll_messages(self):
        out, self.a_poster = self.a_poster, []
        return out

    def send_state(self, d):
        self.etats.append(d)

    def is_available(self):
        return True, ""

    def find_window_id_once(self):
        return None

    def stop(self):
        pass


@pytest.fixture(scope="module")
def fenetre(tmp_path_factory):
    app = QApplication.instance() or QApplication(sys.argv)
    data = tmp_path_factory.mktemp("pn")
    pn._persistent_data_dir = lambda: Path(data)
    pn._writable_dir = lambda: Path(data)
    clock = [1000.0]
    pn.time.monotonic = lambda: clock[0]
    try:
        win = pn.MainWindow()
    except Exception as e:  # pas d'audio, pas de base : on ne teste pas ici
        pytest.skip(f"MainWindow impossible hors écran : {e}")
    win.game.sounds.enabled = False
    yield win, clock
    win.close()
    app.processEvents()


def _step(win, clock, seconds, pont=None, etat=None):
    for _ in range(int(seconds * 60)):
        clock[0] += DT
        if pont is not None and etat is not None:
            # la 3D relaie ~10 fois par seconde : ici à chaque image, la rame du pilote avance
            etat["s"] += etat["v"] * DT
            pont.a_poster.append({"pn_suivi": dict(etat)})
        win.game._tick()


def test_pupitre_suit_le_pilote_du_salon_puis_reprend_la_main(fenetre):
    win, clock = fenetre
    g = win.game
    if g.auto_ops.enabled:
        g.auto_ops.toggle()
    g._skieur = False
    g.new_trip()
    g.state.mode = pn.MODE_RUN
    pont = FauxPont()
    g._godot_bridge = pont
    g._cabin_view_state = 2
    g._sync_godot_overlay_visibility = lambda: None
    _step(win, clock, 0.5)
    tr = g.state.train
    s_quai = tr.s
    # un autre joueur mène la rame, à 1 200 m en montée à 10 m/s, portes fermées
    etat = {"s": 1200.0, "v": 10.0, "dir": 1, "portes": False, "urg": False}
    _step(win, clock, 2.0, pont, etat)
    assert g._pn_suivi_actif()
    assert abs(tr.s - etat["s"]) < 0.5, (tr.s, etat["s"], s_quai)
    assert abs(tr.v - 10.0) < 1e-6 and not tr.doors_open
    assert abs(g.state.ghost_s - pn.miroir(tr.s)) < 1e-6
    # aucun geste : la 3D ne reçoit pas de demande de main
    n0 = pont.etats[-1]["pn_main"]
    # geste au pupitre (touche de conduite) : compteur relayé à la 3D
    g.keyPressEvent(QKeyEvent(QEvent.Type.KeyPress, Qt.Key.Key_D, Qt.KeyboardModifier.NoModifier))
    g.keyReleaseEvent(QKeyEvent(QEvent.Type.KeyRelease, Qt.Key.Key_D, Qt.KeyboardModifier.NoModifier))
    _step(win, clock, 0.1, pont, etat)
    assert pont.etats[-1]["pn_main"] == n0 + 1
    # touche de fonction (volume) : pas une demande de main
    g.keyPressEvent(QKeyEvent(QEvent.Type.KeyPress, Qt.Key.Key_F8, Qt.KeyboardModifier.NoModifier))
    _step(win, clock, 0.1, pont, etat)
    assert pont.etats[-1]["pn_main"] == n0 + 1
    # la main est accordée : la 3D envoie null, le pupitre repart de la position suivie
    s_rendu = tr.s
    pont.a_poster.append({"pn_suivi": None})
    _step(win, clock, 0.5)
    assert not g._pn_suivi_actif()
    assert abs(tr.s - s_rendu) < 10.0, "le pupitre reprend là où était la rame du salon"


def test_suivi_perime_au_bout_de_3_s(fenetre):
    win, clock = fenetre
    g = win.game
    etat = {"s": 2000.0, "v": 0.0, "dir": -1, "portes": True, "urg": False}
    g._message_3d({"pn_suivi": etat})
    assert g._pn_suivi_actif()
    # 3D muette (plantée, réseau coupé) : le pupitre ne reste pas figé
    _step(win, clock, 3.5)
    assert not g._pn_suivi_actif()
