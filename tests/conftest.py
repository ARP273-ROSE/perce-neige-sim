"""Réglages communs de la suite.

`ssl` est importé AVANT PyQt6 : dans le conteneur python-lab (Python conda
+ PyQt6 du venv), Qt Multimedia charge d'abord la libssl du système, et le
module `_ssl` de conda refuse ensuite de se charger (« OPENSSL_3.3.0 not
found »). Les tests de mise à jour (urllib) échouaient alors selon l'ORDRE
des fichiers — pas selon le code.
"""
import ssl  # noqa: F401

import threading  # noqa: E402

import pytest  # noqa: E402


@pytest.fixture(autouse=True)
def _sans_filet_de_sortie():
    """La fenêtre du poste arme, en se fermant, un minuteur qui tue le processus 4 s plus tard (os._exit(0), filet
    contre une sortie bloquée). Dans la suite, il tuait pytest au milieu, avec le code 0 et sans résumé : une partie
    des tests ne tournait pas. Les minuteurs restés armés sont annulés après chaque test."""
    yield
    for t in threading.enumerate():
        if isinstance(t, threading.Timer):
            t.cancel()


@pytest.fixture(autouse=True, scope="module")
def _horloge_retablie():
    """Plusieurs modules figent l'horloge du jeu (pn.time.monotonic = lambda: …) pour piloter la simulation. Le
    module time est partagé : sans retour, l'horloge restait figée pour les modules suivants (la vigie des rapports
    ne voyait plus le temps passer)."""
    import time
    origine = time.monotonic
    yield
    time.monotonic = origine
