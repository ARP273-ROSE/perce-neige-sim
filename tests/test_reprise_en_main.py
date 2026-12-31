"""Exploitation AUTO : un arrêt rend la main, le reste est refusé en le disant ; en pause, les commandes des remontées
partent et la 3D ne reçoit pas de faux appuis (retour d'utilisateur du 30/12/2026 : « les boutons arrêt sont figés »)."""
import os
import re
import sys
from pathlib import Path

import pytest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE))

from PyQt6.QtCore import QEvent, Qt  # noqa: E402
from PyQt6.QtGui import QKeyEvent  # noqa: E402
from PyQt6.QtWidgets import QApplication  # noqa: E402

import perce_neige_sim as pn  # noqa: E402

K = Qt.Key


@pytest.fixture(scope="module")
def jeu(tmp_path_factory):
    app = QApplication.instance() or QApplication(sys.argv)
    data = tmp_path_factory.mktemp("pn_main")
    pn._persistent_data_dir = lambda: Path(data)
    pn._writable_dir = lambda: Path(data)
    try:
        win = pn.MainWindow()
    except Exception as e:
        pytest.skip(f"MainWindow impossible hors écran : {e}")
    win.game.sounds.enabled = False
    win.game._show_help = False
    win.resize(1536, 1000)
    yield app, win.game
    win.close()
    app.processEvents()


def _en_ligne(g):
    """AUTO en marche, rame lancée au milieu du tunnel."""
    if g.auto_ops.enabled:
        g.auto_ops.toggle()
    g.new_trip()
    st, tr = g.state, g.state.train
    st.mode, st.trip_started, st.finished = pn.MODE_RUN, True, False
    tr.s, tr.v, tr.speed_cmd = 1500.0, 8.0, 1.0
    tr.emergency = tr.electric_stop = False
    g._t_refus_auto = -10.0
    g.auto_ops.toggle()
    assert g.auto_ops.enabled
    st.events = []
    return st, tr


def _dit(st, mot):
    return any(mot in e.message_fr for e in st.events)


@pytest.mark.parametrize("touche,effet", [
    (K.Key_4, lambda tr: tr.emergency), (K.Key_3, lambda tr: tr.electric_stop), (K.Key_Shift, lambda tr: tr.emergency),
    (K.Key_0, lambda tr: tr.speed_cmd == 0.0), (K.Key_Space, lambda tr: True), (K.Key_B, lambda tr: True)])
def test_un_arret_rend_la_main(jeu, touche, effet):
    _app, g = jeu
    st, tr = _en_ligne(g)
    g._sim_press(touche)
    assert not g.auto_ops.enabled and effet(tr)
    assert _dit(st, "AUTO coupé")
    g._sim_release(touche)
    g._key_state.clear()


def test_arret_verrouille_pas_relache(jeu):
    """Urgence déjà verrouillée par une panne : l'appui rend la main sans desserrer le frein."""
    _app, g = jeu
    _st, tr = _en_ligne(g)
    tr.emergency = True
    g._sim_press(K.Key_4)
    assert not g.auto_ops.enabled and tr.emergency


@pytest.mark.parametrize("touche", [K.Key_D, K.Key_V, K.Key_I, K.Key_Up])
def test_le_reste_est_refuse_et_dit(jeu, touche):
    _app, g = jeu
    st, tr = _en_ligne(g)
    avant = (tr.doors_cmd, tr.ready, tr.direction)
    g._sim_press(touche)
    assert g.auto_ops.enabled and (tr.doors_cmd, tr.ready, tr.direction) == avant
    assert _dit(st, "AUTO conduit")
    n = len(st.events)
    g._sim_press(touche)
    assert len(st.events) == n                       # (pas un message par appui)
    g._sim_release(touche)
    g._key_state.clear()


def test_touche_tenue_ne_coupe_pas(jeu):
    _app, g = jeu
    _en_ligne(g)
    g.keyPressEvent(QKeyEvent(QEvent.Type.KeyPress, K.Key_Space, Qt.KeyboardModifier.NoModifier, "", True))
    assert g.auto_ops.enabled
    g._key_state.clear()


@pytest.mark.parametrize("touche,coupe", [(K.Key_0, True), (K.Key_4, True), (K.Key_D, False)])
def test_clic_du_pupitre(jeu, touche, coupe):
    app, g = jeu
    _en_ligne(g)
    app.processEvents()
    g.grab()
    zones = {int(qk): r for r, qk, _t in g._hit_zones}
    if int(touche) not in zones:
        pytest.skip("bouton absent de cette vue")
    assert g._clic_hud(zones[int(touche)].center())
    assert g.auto_ops.enabled is not coupe
    g._relacher_hud()
    g._key_state.clear()


@pytest.mark.parametrize("bouton,coupe", [("rouge_1", True), ("rouge_2", True), ("montee", False), ("vite_plus", False)])
def test_cabine_3d(jeu, bouton, coupe):
    _app, g = jeu
    st, _tr = _en_ligne(g)
    g._pupitre_3d(bouton, True)
    assert g.auto_ops.enabled is not coupe
    assert _dit(st, "AUTO coupé" if coupe else "AUTO conduit")
    g._pupitre_3d(bouton, False)
    assert not g._mouse_hold


def test_battement_sans_faux_appui(jeu):
    """Chaque compteur que la 3D compare à sa dernière valeur est dans le message de pause."""
    _app, g = jeu
    texte = (RACINE / "godot_project" / "scripts" / "state_receiver.gd").read_text(encoding="utf-8")
    lus = set(re.findall(r'_i\(d, "((?:skieur|pn)_\w+)"', texte)) - {"skieur_touches"}      # (absentes : aucune touche tenue)
    assert len(lus) >= 7
    g._skieur_carte_n += 1
    b = g._battement_3d()
    assert lus <= set(b) and b["hb"] == 1 and b["skieur_carte"] == g._skieur_carte_n


def test_commande_de_remontee_en_pause(jeu, monkeypatch):
    _app, g = jeu
    _en_ligne(g)
    envois = []

    class Pont:
        def is_running(self):
            return True

        def send_state(self, d):
            envois.append(d)

        def poll_messages(self):
            return []

        def __getattr__(self, _nom):
            return lambda *a, **k: None

    monkeypatch.setattr(g, "_godot_bridge", Pont())
    monkeypatch.setattr(g, "_faux_remontee", None)
    monkeypatch.setattr(g._remontee, "a_envoyer", lambda *a: [["tsd_essai", 1, "arret", None]])
    g.state.mode = pn.MODE_PAUSED
    g._tick()
    assert any(d.get("remontee_cmd") for d in envois)
    assert all("skieur_carte" in d for d in envois if d.get("hb"))
    g.state.mode = pn.MODE_RUN


def test_panne_dit_pourquoi(jeu):
    _app, g = jeu
    if g.auto_ops.enabled:
        g.auto_ops.toggle()
    g.state.mode, g.state.run_mode, g.state.events = pn.MODE_RUN, "normal", []
    g._sim_press(K.Key_F)
    g._key_state.clear()
    assert _dit(g.state, "mode PANNES")


def test_bouton_eteint_dit_pourquoi(jeu):
    from PyQt6.QtCore import QRectF
    from PyQt6.QtGui import QImage, QPainter
    _app, g = jeu
    g._recevoir_remontee({"id": "tph_x", "nom": "Essai", "groupe": "tph", "v": 5.0, "v_nom": 10.0, "kw": 0.0, "etat": "marche",
                          "mode": "auto", "evts": [], "portes_pilotables": True, "a_quai": False, "secours_possible": False,
                          "trajet": "Parcouru 1 234 m sur 2 345 m, arrivée dans 3 min 20 s, " * 3})
    img = QImage(400, 760, QImage.Format.Format_ARGB32)
    p = QPainter(img)
    try:
        g._draw_hud_remontee(p, QRectF(0, 0, 390, 740))
    finally:
        p.end()
    refus = [a for _r, a in g._zones_remontee if a[0] == "refus"]
    assert len(refus) == 2
    g.state.events = []
    g._action_remontee(refus[0])
    assert g.state.events and g.state.events[-1].message_fr == refus[0][2]
    g._recevoir_remontee(None)


@pytest.mark.parametrize("texte", ["MODE [M] CHALLENGE", "MODE [M] NORMAL", "REMISE EN SERVICE"])
def test_texte_du_bouton_entier(jeu, texte):
    from PyQt6.QtGui import QFont, QFontMetricsF
    f = pn._police_ajustee("Segoe UI", 9, texte, 112, QFont.Weight.Bold)
    assert QFontMetricsF(f).horizontalAdvance(texte) <= 112


def test_langue_de_la_3d():
    import godot_bridge
    b = godot_bridge.GodotBridge(bundled_dir=RACINE)
    assert "--langue=en" not in b._args_utilisateur()
    b.anglais = True
    assert "--langue=en" in b._args_utilisateur()
