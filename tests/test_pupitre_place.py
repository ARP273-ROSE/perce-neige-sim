"""Pupitre en surimpression : même place en conduite et en skieur, y compris déplacé à la main."""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

from PyQt6.QtCore import QRect
from PyQt6.QtWidgets import QApplication, QWidget


def test_meme_place_dans_les_deux_modes():
    _app = QApplication.instance() or QApplication([])
    import perce_neige_sim as pn
    jeu = QWidget()
    jeu._skieur = False
    sp = pn.PupitreSurimpression(jeu)
    for lg, ht in ((1280, 720), (1920, 1080), (3840, 2160)):
        zone = QRect(0, 0, lg, ht)
        for place in (None, (0.6, 0.2)):
            sp._place = place
            geos = []
            for skieur in (False, True, False):
                jeu._skieur = skieur
                sp.placer(zone)
                geos.append(sp._geo)
            assert geos[0] == geos[1] == geos[2]
            x, y, w, h = geos[0]
            assert 0 <= x and x + w <= lg and 0 <= y and y + h <= ht
            if place is None:
                assert x + w < lg / 2
    sp.deleteLater()
