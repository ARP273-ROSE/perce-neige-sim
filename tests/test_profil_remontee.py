"""Pupitre des remontées : vue de profil (petite et grande) et commandes du Funival."""
import os
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")

import pupitre_remontee as pr


def _tel():
    return {"id": "funival", "nom": "Funival", "groupe": "funival", "catalogue": [], "catalogue_v": 1,
            "profil": {"L": 2088.0, "sol": [1800 + 9.5 * k for k in range(91)],
                       "cable": [1798 + 9.5 * k for k in range(91)], "pyl": [[500, 1900, 1915]], "portail": 496},
            "veh": [[300, True], [1780, False]], "joueur": 300.0, "v": 8.0, "v_nom": 12.0, "crans": ["P", "M", "G"],
            "cran": 2, "etat": "marche", "mode": "manuel", "inversible": True, "consigne": 0.9,
            "cmd_vehicule": ["phares", "eclairage", "klaxon", "ecl_tunnel"], "tunnel_on": True,
            "va_et_vient": {"pos": [0.14, 0.86], "portes": ["fermees", "fermees"]}}


def test_profil_garde_entre_deux_paquets():
    m = pr.ModeleRemontee()
    m.recevoir(_tel())
    sans = _tel()
    sans.pop("profil")
    sans.pop("catalogue")
    m.recevoir(sans)
    assert m.profils["funival"]["L"] == 2088.0


def test_dessin_et_commandes():
    from PyQt6.QtCore import QRectF
    from PyQt6.QtGui import QImage, QPainter
    from PyQt6.QtWidgets import QApplication
    _app = QApplication.instance() or QApplication([])
    import perce_neige_sim as pn
    jeu = pn.GameWidget.__new__(pn.GameWidget)
    jeu._remontee = pr.ModeleRemontee()
    jeu._remontee.recevoir(_tel())
    for taille, grand in (((360, 70), False), ((1400, 800), True)):
        im = QImage(*taille, QImage.Format.Format_ARGB32)
        im.fill(0)
        q = QPainter(im)
        pn.GameWidget._draw_profil_remontee(jeu, q, QRectF(0, 0, *taille), grand)
        q.end()
        couleurs = {im.pixel(x, y) for x in range(0, taille[0], 2) for y in range(0, taille[1], 2)}
        assert len(couleurs) > 6
        if grand:
            im.save("/tmp/profil.png")
    assert "inverser" in pr.COMMANDES_CONDUITE and "consigne" in pr.COMMANDES_CONDUITE
