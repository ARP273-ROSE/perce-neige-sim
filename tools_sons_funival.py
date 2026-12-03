#!/usr/bin/env python3
"""Boucles du Funival prises à vitesse CONSTANTE (retour d'essai du 03/12/2026 : accélérations et ralentissements
entendus à vitesse constante ; salle des machines qui ne changeait pas avec la vitesse).

  python3 tools_sons_funival.py montee.wav descente.wav      (mono ou stéréo, 16 bits)

Les fenêtres évitent départs, ralentissements, croisement, voix et hélicoptère. Chaque boucle est mise à niveau
constant. La machinerie est séparée : raies fixes (ventilation : 299, 599, 790 Hz…) dans « _repos », le reste dans la
boucle dont le jeu règle la hauteur à v / 12.
"""
import os
import sys
import wave
import numpy as np
import tools_sons_reels as t

SR = t.SR
FIXES = (299.5, 392.0, 444.0, 599.0, 790.0)
# nom, piste, début, fin, niveau (dB efficace)
BOUCLES = (
    ("funi_dehors", 0, 137, 162, -16), ("funi_tunnel", 0, 180, 206, -16), ("funi_gare_haut", 0, 428, 435, -24),
    ("funi_quai_bas", 0, 35, 40, -18),
    ("funi_d_tunnel", 1, 1262, 1276, -16), ("funi_d_dehors", 1, 1280, 1298, -16))
COUPS = (("funi_croisement", 0, 229, 247),)      # (descente : le bruit y monte de 180 à 250 Hz, celui de la montée sert aux deux)
MACHINES = (("funi_machines_pleine", 973, 996, -13), ("funi_quai_haut", 650, 659, -17))


def niveler(x, db):
    """Niveau constant (moyenne glissante de 1 s) : pas de respiration à chaque tour de boucle."""
    k = SR
    e = np.sqrt(np.convolve(np.pad(x * x, k // 2, mode="reflect"), np.ones(k) / k, "same")[k // 2:k // 2 + len(x)])
    y = x / np.maximum(e, 1e-5)
    return y * 10 ** (db / 20) / np.sqrt(np.mean(y * y))


def boucler(x, fondu=1.0):
    """Raccord à puissance constante : pas de creux à chaque tour."""
    k = int(fondu * SR)
    w = np.linspace(0, 1, k)
    y = x[:-k].copy()
    y[:k] = x[:k] * np.sqrt(w) + x[-k:] * np.sqrt(1 - w)
    return y


def raies(x, dedans):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    g = np.zeros(len(f))
    for r in FIXES:
        g = np.maximum(g, np.clip(2.0 - np.abs(f - r) / 3.0, 0.0, 1.0))
    return np.fft.irfft(X * (g if dedans else 1.0 - g), len(x))


def ecrire(nom, x):
    x = np.clip(x, -1, 1)
    with wave.open(os.path.join(t.SORTIE, nom + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print(nom, "%.1f s" % (len(x) / SR))


def main():
    p = [t.lire(a) for a in sys.argv[1:3]]
    cut = lambda i, a, b: (lambda s: s - s.mean())(p[i][int(a * SR):int(b * SR)])
    for nom, i, a, b, db in BOUCLES:
        ecrire(nom, boucler(niveler(cut(i, a, b), db), 1.0))
    for nom, i, a, b in COUPS:
        ecrire(nom, t.bords(niveler(cut(i, a, b), -17), 1.0))
    for nom, a, b, db in MACHINES:
        s = niveler(cut(1, a, b), db)
        ecrire(nom, boucler(raies(s, False), 1.0))
        if nom == "funi_machines_pleine":
            ecrire("funi_machines_repos", boucler(raies(s, True), 1.0))


if __name__ == "__main__":
    main()
