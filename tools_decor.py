"""Décors détaillés du PC (point 42 : « routes, barrage du Chevril, bâtiments 3D des villes ») — régénérable :
    python3 tools_decor.py [dossier_cache]
      → godot_project/data/decor/decor.bin

Source : IGN BD TOPO V3 (Géoplateforme, service WFS, Licence Ouverte Etalab 2.0), sur l'emprise du relief HD
(tools_relief_hd.py) : couches batiment (emprise, hauteur, altitudes du toit, usage), troncon_de_route (axe,
largeur, nature ; au sol seulement : ni tunnels ni ponts) et construction_surfacique (barrages). Seules des valeurs
numériques entrent dans le dépôt, en coordonnées du jeu (x vers l'est, z vers le sud, mètres, origine au pied de la
voie du Perce-Neige).

decor.bin, petit-boutiste : 'PNDC', u32 version (1), u32 nb de bâtiments, u32 nb de routes, u32 nb de barrages.
  Bâtiment : u8 n points, u8 style (0 chalet / maison, 1 immeuble, 2 hôtel ou commerce, 3 bâtiment léger),
             u16 hauteur des murs (dm), u16 hauteur du toit (dm), i32 x0, i32 z0 (dm), puis (n−1) × i16 dx, dz (dm,
             par rapport au point précédent).
  Route : u16 n points, u8 largeur (dm/2), u8 importance (1 à 6), i32 x0, z0 (dm), (n−1) × i16 dx, dz (dm).
  Barrage : u8 n points, i32 x0, z0, (n−1) × i16 dx, dz (dm).
"""
import json
import math
import os
import struct
import sys
import time
import urllib.request

LAT_O, LON_O = 45.45188591, 6.89898136
M_LAT = 111320.0
M_LON = M_LAT * math.cos(math.radians(LAT_O))
X0, X1, Z0, Z1 = -6167.80, 14917.00, -8695.66, 8558.94
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "godot_project", "data", "decor", "decor.bin")


def jeu(lo, la):
    return (lo - LON_O) * M_LON, (LAT_O - la) * M_LAT


def wfs(couche, filtre=""):
    bbox = "%.6f,%.6f,%.6f,%.6f" % (LAT_O - Z1 / M_LAT, LON_O + X0 / M_LON, LAT_O - Z0 / M_LAT, LON_O + X1 / M_LON)
    out, debut = [], 0
    while True:
        u = ("https://data.geopf.fr/wfs/ows?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=BDTOPO_V3:%s"
             "&COUNT=5000&STARTINDEX=%d&SORTBY=cleabs&OUTPUTFORMAT=application/json&SRSNAME=urn:ogc:def:crs:EPSG::4326"
             "&BBOX=%s,urn:ogc:def:crs:EPSG::4326%s" % (couche, debut, bbox, filtre))
        for essai in range(6):
            try:
                g = json.load(urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "pn-sim-carto/1.0"}),
                                                     timeout=240))
                break
            except Exception as e:
                print(" reprise", str(e)[:100], flush=True)
                time.sleep(10 + 20 * essai)
        else:
            raise RuntimeError(u)
        out += g["features"]
        print(couche, len(out), flush=True)
        if len(g["features"]) < 5000:
            return out
        debut += 5000


def lonlat(p):
    # (le service rend lat, lon ou lon, lat selon la version : on reconnaît la latitude à sa valeur)
    return (p[0], p[1]) if p[0] < 20.0 else (p[1], p[0])


def douglas(pts, tol):
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    dmax, imax = 0.0, 0
    ab = (b[0] - a[0], b[1] - a[1])
    lab = math.hypot(*ab) or 1e-9
    for i in range(1, len(pts) - 1):
        p = pts[i]
        d = abs(ab[0] * (a[1] - p[1]) - ab[1] * (a[0] - p[0])) / lab
        if d > dmax:
            dmax, imax = d, i
    if dmax <= tol:
        return [a, b]
    return douglas(pts[:imax + 1], tol)[:-1] + douglas(pts[imax:], tol)


def anneau(r, tol):
    """Contour fermé simplifié (sans le point de fermeture) : coupé au point le plus loin du premier."""
    if r[0] == r[-1]:
        r = r[:-1]
    if len(r) < 4:
        return r
    k = max(range(len(r)), key=lambda i: math.hypot(r[i][0] - r[0][0], r[i][1] - r[0][1]))
    a = douglas(r[:k + 1], tol)
    b = douglas(r[k:] + [r[0]], tol)
    return a[:-1] + b[:-1]


def aire(r):
    return 0.5 * abs(sum(r[i][0] * r[i + 1][1] - r[i + 1][0] * r[i][1] for i in range(len(r) - 1)))


def suite(pts):
    """i32 x0, z0 puis deltas i16 (décimètres) ; découpe si un delta dépasse ±3,2 km (jamais ici)."""
    b = bytearray()
    q = [(int(round(x * 10)), int(round(z * 10))) for x, z in pts]
    b += struct.pack("<ii", *q[0])
    for k in range(1, len(q)):
        b += struct.pack("<hh", max(-32768, min(32767, q[k][0] - q[k - 1][0])), max(-32768, min(32767, q[k][1] - q[k - 1][1])))
    return b


def main():
    cache = sys.argv[1] if len(sys.argv) > 1 else None
    def lire(couche, filtre=""):
        f = os.path.join(cache, couche + ".json") if cache else None
        if f and os.path.exists(f):
            return json.load(open(f))
        d = wfs(couche, filtre)
        if f:
            os.makedirs(cache, exist_ok=True)
            json.dump(d, open(f, "w"))
        return d

    bat = bytearray()
    nb = 0
    for f in lire("batiment"):
        p = f["properties"]
        if p.get("etat_de_l_objet") not in (None, "En service"):
            continue
        h = p.get("hauteur") or 0.0
        if h <= 1.5:
            continue
        g = f["geometry"]
        polys = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
        for poly in polys:
            r = [jeu(*lonlat(q)) for q in poly[0]]
            if aire(r) < 12.0:
                continue
            r = anneau(r, 0.4)
            if len(r) < 3 or len(r) > 250:
                continue
            t0, t1 = p.get("altitude_minimale_toit"), p.get("altitude_maximale_toit")
            toit = max(0.0, min(25.0, (t1 - t0) if (t0 and t1) else 0.0))
            u = (p.get("usage_1") or "") + " " + (p.get("nature") or "")
            style = 3 if p.get("construction_legere") else (2 if ("Commercial" in u or "Industriel" in u or "Sportif" in u) else
                                                            (1 if (h > 13.0 or aire(r + [r[0]]) > 600.0) else 0))
            bat += struct.pack("<BBHH", len(r), style, int(min(h, 80.0) * 10), int(toit * 10)) + suite(r)
            nb += 1
    rou = bytearray()
    nr = 0
    for f in lire("troncon_de_route"):
        p = f["properties"]
        if str(p.get("position_par_rapport_au_sol", "0")) != "0":
            continue
        nat = p.get("nature") or ""
        if nat not in ("Route à 1 chaussée", "Route à 2 chaussées", "Bretelle", "Rond-point", "Type autoroutier",
                       "Route empierrée"):
            continue
        imp = int(p.get("importance") or 5) if str(p.get("importance") or "5").isdigit() else 5
        larg = p.get("largeur_de_chaussee") or (6.0 if imp <= 3 else 4.5)
        g = f["geometry"]
        lignes = g["coordinates"] if g["type"] == "MultiLineString" else [g["coordinates"]]
        for li in lignes:
            pts = douglas([jeu(*lonlat(q)) for q in li], 0.6)
            if len(pts) < 2:
                continue
            rou += struct.pack("<HBB", len(pts), int(min(larg, 25.0) * 5), max(1, min(6, imp))) + suite(pts)
            nr += 1
    bar = bytearray()
    nba = 0
    for f in lire("construction_surfacique"):
        p = f["properties"]
        if (p.get("nature") or "") != "Barrage":
            continue
        g = f["geometry"]
        polys = g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
        for poly in polys:
            r = anneau([jeu(*lonlat(q)) for q in poly[0]], 0.3)
            if 3 <= len(r) <= 250:
                bar += struct.pack("<B", len(r)) + suite(r)
                nba += 1
    os.makedirs(os.path.dirname(SORTIE), exist_ok=True)
    with open(SORTIE, "wb") as s:
        s.write(struct.pack("<4sIIII", b"PNDC", 1, nb, nr, nba))
        s.write(bat)
        s.write(rou)
        s.write(bar)
    print("bâtiments", nb, "routes", nr, "barrages", nba, "Ko", os.path.getsize(SORTIE) >> 10)


if __name__ == "__main__":
    main()
