"""Horizon lointain : relief réel de 22 à ~75 km autour du domaine (point 42 : « le mont Blanc au loin ») —
régénérable :
    python3 tools_horizon.py  →  godot_project/data/horizon/horizon.bin

Le relief lointain (tools_relief_lointain.py) s'arrête à 22 km du centre du bloc ; le mont Blanc est à ~42 km au
nord, le Grand Paradis à ~25 km à l'est. Cette grille de PAS m prolonge l'horizon ; le jeu n'en dessine que
l'extérieur de l'anneau existant. Altitudes : Terrain Tiles (AWS Open Data, encodage terrarium ; SRTM, EU-DEM produit
avec des données Copernicus, GMTED) — tools_mnt.py. Rotondité de la Terre et réfraction (k = 0,13) comptées
depuis le pied de la voie, comme le relief lointain.

horizon.bin, petit-boutiste : 'PNHZ', u32 nx, u32 nz, f32 x0, f32 z0, f32 pas, puis nx × nz u16 (altitude × 8,
rangées de z croissant, x croissant dans la rangée).
"""
import math
import os
import struct

import numpy as np

from tools_mnt import altitude

LAT_O, LON_O = 45.45188591, 6.89898136
M_LAT = 111320.0
M_LON = 111320.0 * math.cos(math.radians(LAT_O))
X0, X1 = -76000.0, 76000.0
Z0, Z1 = -86000.0, 66000.0
PAS = 500.0
R_TERRE = 6371000.0
K_REFR = 0.13
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "godot_project", "data", "horizon", "horizon.bin")


def main():
    xs = np.arange(X0, X1 + 1, PAS)
    zs = np.arange(Z0, Z1 + 1, PAS)
    X, Z = np.meshgrid(xs, zs)
    lat = LAT_O - Z / M_LAT
    lon = LON_O + X / M_LON
    h = altitude(lat, lon, 10)
    d2 = X * X + Z * Z
    h = h - d2 / (2.0 * R_TERRE) * (1.0 - K_REFR)
    q = np.clip(np.round(h * 8.0), 0, 65535).astype("<u2")
    os.makedirs(os.path.dirname(SORTIE), exist_ok=True)
    with open(SORTIE, "wb") as s:
        s.write(struct.pack("<4sIIfff", b"PNHZ", len(xs), len(zs), X0, Z0, PAS))
        s.write(q.tobytes())
    mb = altitude(np.array([45.8326]), np.array([6.8652]), 12)
    print("grille", len(xs), "×", len(zs), "Ko", os.path.getsize(SORTIE) >> 10, "max %.0f m" % h.max(),
          "mont Blanc (tuile z12) %.0f m" % mb[0])


if __name__ == "__main__":
    main()
