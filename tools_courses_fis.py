"""Résultats réels des courses de Coupe du monde de Val d'Isère (pages de résultats FIS) → données du jeu :
    python3 tools_courses_fis.py DOSSIER_DES_PAGES [SORTIE]
      → godot_project/scripts/courses_fis.gd (par défaut)

Retour d'essai PC/PWA du 01/12/2026 : « prends les temps réels avec les coureurs réels qui s'élancent avec leur vrai
dossard et une étiquette avec leur nom, avec les résultats FIS des dernières années ».

Pages : https://www.fis-ski.com/DB/general/results.html?sectorcode=AL&raceid=N, enregistrées sous rN.html (les
entraînements sont ignorés). Pour chaque course : discipline, date, et la liste de départ de la 1re manche (ou de la
manche unique) : dossard, nom, nation, temps de manche en secondes (−1 : abandon). Les coureurs sans temps de 1re
manche connu (disqualifiés, absents) ne sont pas repris.
"""
import glob
import os
import re
import sys

DISC = {"Giant Slalom": "GS", "Slalom": "SL", "Downhill": "DH", "Super G": "SG"}


def texte(x):
    return re.sub(r"\s+", " ", re.sub("<[^>]+>", " ", x)).strip()


def secondes(t):
    t = t.strip()
    if not re.fullmatch(r"(\d+:)?\d+\.\d+", t):
        return None
    if ":" in t:
        m, s = t.split(":")
        return int(m) * 60 + float(s)
    return float(t)


def course(chemin):
    s = open(chemin, encoding="utf-8").read()
    k = re.search(r'event-header__kind">(.*?)</div', s, re.S)
    kind = texte(k.group(1)) if k else ""
    if "Training" in kind:
        return None
    disc = None
    for cle, v in DISC.items():
        if kind.endswith(cle):
            disc = v
    if disc is None or "Giant Slalom" in kind and disc == "SL":
        disc = "GS" if "Giant Slalom" in kind else disc
    if disc is None:
        return None
    genre = "F" if kind.startswith("Women") else "H"
    d = re.search(r'so-date="(\d{4}-\d\d-\d\d)', s)
    i = s.find('id="events-info-results"')
    if i < 0:
        return None
    # sections : classés, puis « Did not qualify for 2nd run », « Did not finish 1st run »…
    morceaux = re.split(r'<div class="g-xs-24 bold">(.*?)</div>', s[i:])
    coureurs = []
    section = "classés"
    for n, m in enumerate(morceaux):
        if n % 2 == 1:
            section = texte(m)
            continue
        for r in re.findall(r'<a class="table-row".*?</a>', m, re.S):
            c = [texte(x) for x in re.findall(r'<div class="[^"]*(?:justify|g-lg)[^"]*">(.*?)</div>', r, re.S)]
            if len(c) < 7 or not c[1].isdigit():
                continue
            dos, nom = int(c[1]), c[3]
            nat = re.search(r'country__name-short">(\w+)<', r)
            temps = [secondes(x) for x in c[7:] if secondes(x) is not None]
            sec = section.lower()
            if sec in ("did not finish", "did not finish 1st run", "disqualified", "disqualified 1st run"):
                t1 = -1.0          # (parti, pas arrivé : abandon en route)
            elif temps:
                t1 = temps[0]
            else:
                continue
            coureurs.append([dos, nom, nat.group(1) if nat else "", round(t1, 2)])
    coureurs.sort(key=lambda x: x[0])
    # altitudes officielles de la piste (données techniques de la page : « Start Altitude: 2300 m. »)
    t = texte(s)
    za = re.search(r"Start Altitude:?\s*(\d{3,4})\s*m", t)
    zb = re.search(r"Finish Altitude:?\s*(\d{3,4})\s*m", t)
    return {"z0": int(za.group(1)) if za else 0, "z1": int(zb.group(1)) if zb else 0,"disc": disc, "genre": genre, "date": d.group(1) if d else "", "raceid": os.path.basename(chemin)[1:-5],
            "coureurs": coureurs}


def main():
    dossier = sys.argv[1]
    sortie = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(__file__), "godot_project", "scripts",
                                                                   "courses_fis.gd")
    courses = [c for c in (course(f) for f in sorted(glob.glob(os.path.join(dossier, "r*.html"))))
               if c and any(x[3] > 0 for x in c["coureurs"])]          # (course annulée : rien)
    courses.sort(key=lambda c: (c["disc"], c["date"]))
    l = ["class_name CoursesFis", "extends RefCounted",
         "## GÉNÉRÉ par tools_courses_fis.py — résultats FIS des courses de Coupe du monde de Val d'Isère",
         "## (fis-ski.com). Ne pas éditer à la main.", "##",
         "## Par discipline : [date, n° de course FIS, [[dossard, nom, nation, temps de 1re manche (s) ou −1 : abandon]…],",
         "## altitude de départ, altitude d'arrivée (m, données techniques FIS ; 0 : inconnue)]",
         "## dans l'ordre des dossards.", "const COURSES: Dictionary = {"]
    for disc in ["GS", "SL", "DH", "SG"]:
        l.append('\t"%s": [' % disc)
        for c in [c for c in courses if c["disc"] == disc]:
            l.append('\t\t["%s", %s, [' % (c["date"], c["raceid"]))
            for dos, nom, nat, t in c["coureurs"]:
                l.append('\t\t\t[%d, "%s", "%s", %.2f],' % (dos, nom.replace('"', "'"), nat, t))
            l.append("\t\t], %d, %d]," % (c["z0"], c["z1"]))
        l.append("\t],")
    l.append("}")
    open(sortie, "w", encoding="utf-8").write("\n".join(l) + "\n")
    for c in courses:
        fin = [x for x in c["coureurs"] if x[3] > 0]
        best = min(fin, key=lambda x: x[3]) if fin else None
        print(c["disc"], c["genre"], c["date"], c["z0"], c["z1"], len(c["coureurs"]), "partants,", len(fin), "à l'arrivée ; meilleur :",
              best[1] if best else "-", best[3] if best else "")


if __name__ == "__main__":
    main()
