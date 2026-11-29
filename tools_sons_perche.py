"""Sons des téléskis (29/11/2026) — HISTORIQUE, plus utilisé.

skis_teleski.wav et perche_retour.wav sont maintenant les enregistrements réels, extraits des deux vidéos fournies
avec l'accord de leur auteur (glisse : 6 s en boucle raccordée, coupé sous 150 Hz ; retour de perche : 0,85 s,
débruité). La synthèse ci-dessous sonnait « xylophone » pour la perche (retour d'essai PWA du 29/11/2026) ;
elle est gardée pour mémoire et n'écrit plus rien.

Retour d'essai PC du 29/11/2026 : « le bruit des skis sur un TKD et un TKE », « le bruit d'une perche qui rentre en
gare du bas, à chaque retour de perche ». Calés sur deux vidéos désignées par l'utilisateur (analyse du signal, pas
de copie) :
  skis_teleski   souffle large bande, 13 % entre 250 et 500 Hz, 20 % entre 0,5 et 1 kHz, 36 % entre 1 et 2 kHz, 17 %
                 entre 2 et 4 kHz, 7 % au-dessus ; enveloppe qui varie de ±40 % sur 50 ms (crissement irrégulier de
                 la neige sous les carres), boucle raccordée.
  perche_retour  la douille qui monte sur la glissière : deux claquements métalliques à 0,15 s (énergie vers 4–8 kHz,
                 corps vers 200–350 Hz), la tige qui vibre, puis deux autres à 0,35 s d'écart, 0,8 s plus tard, quand
                 elle rejoint la file du magasin.
"""
import os
import wave

import numpy as np

SR = 22050
rng = np.random.default_rng(20261129)
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "godot_project", "sounds", "remontees")


def bande(x, f0, f1, rampe=0.15):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    g = np.clip((f - f0 * (1 - rampe)) / (2 * rampe * f0), 0, 1) \
        * np.clip((f1 * (1 + rampe) - f) / (2 * rampe * f1), 0, 1)
    return np.fft.irfft(X * g, len(x))


def ecrire(nom, x, crete_db=-3.0):
    os.makedirs(SORTIE, exist_ok=True)
    x = x / (np.max(np.abs(x)) + 1e-9) * 10 ** (crete_db / 20.0)
    chemin = os.path.join(SORTIE, nom + ".wav")
    with wave.open(chemin, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    print(chemin, "%.1f s" % (len(x) / SR))


def boucle(x, fondu=0.25):
    k = int(fondu * SR)
    w = np.linspace(0, 1, k)
    x = x.copy()
    x[:k] = x[:k] * w + x[-k:] * (1 - w)
    return x[:-k]


def skis_teleski(duree=6.0):
    m = int((duree + 0.25) * SR)
    b = rng.standard_normal(m)
    x = 0.36 * bande(b, 250, 500) + 0.45 * bande(b, 500, 1000) + 0.60 * bande(b, 1000, 2000) \
        + 0.41 * bande(b, 2000, 4000) + 0.26 * bande(b, 4000, 8000)
    # crissement : enveloppe aléatoire lissée sur ~50 ms, ±40 %
    n_env = int(m / (0.05 * SR)) + 2
    pts = 1.0 + 0.4 * rng.uniform(-1, 1, n_env)
    env = np.interp(np.arange(m), np.linspace(0, m, n_env), pts)
    # grains de neige : petits craquements épars
    grains = np.zeros(m)
    for _ in range(int(duree * 14)):
        i = rng.integers(0, m - 400)
        grains[i:i + 400] += rng.standard_normal(400) * np.exp(-np.arange(400) / 60.0) * rng.uniform(0.5, 1.5)
    x = x * env + 0.25 * bande(grains, 1500, 6000)
    return boucle(x)


def claquement(m, t0, force=1.0):
    t = np.arange(m) / SR - t0
    on = t >= 0
    tt = np.where(on, t, 0)
    s = np.zeros(m)
    for f, a, d in [(1180, 0.5, 0.05), (2930, 0.8, 0.035), (4700, 1.0, 0.025), (6300, 0.7, 0.018), (260, 0.9, 0.06)]:
        s += a * np.sin(2 * np.pi * f * tt * rng.uniform(0.97, 1.03)) * np.exp(-tt / d)
    n = bande(rng.standard_normal(m), 3000, 9000) * np.exp(-tt / 0.012) * 0.8
    return np.where(on, (s + n) * force, 0.0)


def perche_retour():
    m = int(2.4 * SR)
    x = np.zeros(m)
    for t0, f in [(0.05, 1.0), (0.20, 0.7), (0.95, 0.85), (1.30, 1.0)]:
        x += claquement(m, t0 + rng.uniform(-0.01, 0.01), f)
    # la tige qui vibre après les premiers chocs (ressort, 300 Hz qui s'éteint)
    t = np.arange(m) / SR
    x += 0.15 * np.sin(2 * np.pi * 310 * t) * np.exp(-(t - 0.05).clip(0) / 0.25) * (t > 0.05)
    # frottement de la douille sur la glissière, entre les deux paires
    fr = bande(rng.standard_normal(m), 800, 3000) * 0.06
    x += fr * ((t > 0.2) & (t < 1.3)) * np.sin(np.pi * ((t - 0.2) / 1.1).clip(0, 1))
    return x


if __name__ == "__main__":
    # Les deux sons sont désormais des enregistrements réels (voir plus haut) : ne rien écraser.
    print("skis_teleski.wav et perche_retour.wav sont des enregistrements : rien à générer.")
