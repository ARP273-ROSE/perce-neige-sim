"""Fils de construction du moteur : ce que plusieurs fils écrivent à la fois reste sous verrou.

Une chaîne statique écrite par deux fils en même temps est libérée deux fois (plantage « double free » au chargement,
13/12/2026). Les lignes se construisent chacune sur un fil et fusionnent leurs maillages par MeshMerge : son nom de
fusion en cours et son premier accès au module de calcul ne s'écrivent que sous verrou.
"""
import re
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "godot_project" / "scripts"


def _fonctions(texte: str) -> dict:
    """{nom de fonction: corps} d'un script."""
    morceaux = re.split(r"(?m)^(?:static )?func (\w+)\(", texte)
    return {morceaux[k]: morceaux[k + 1] for k in range(1, len(morceaux) - 1, 2)}


def test_nom_de_fusion_ecrit_sous_verrou():
    texte = (SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8")
    for nom, corps in _fonctions(texte).items():
        ecrit = re.search(r"(?m)^\s*_ctx\s*=", corps)
        lit = re.search(r"\b_ctx\b", corps)
        if nom in ("_noter_ctx", "_lire_ctx"):
            assert lit and corps.index("verrou.lock()") < lit.start() < corps.index("verrou.unlock()")
        else:
            assert not ecrit and not lit, f"{nom} touche _ctx sans verrou"


def test_module_de_calcul_cherche_sous_verrou():
    corps = _fonctions((SCRIPTS / "mesh_merge.gd").read_text(encoding="utf-8"))["_outils_cpp"]
    pose = corps.index("_outils = ClassDB.instantiate")
    assert corps.index("verrou.lock()") < pose < corps.index("_outils_cherche = true") < corps.index("verrou.unlock()")


# Caches statiques remplis pendant la construction des lignes (sur un fil par ligne) : chaque lecture ou écriture sous
# le verrou de son script (audit du 14/12/2026, I2).
CACHES = {
    # (les quatre noms sont cherchés dans les deux fichiers : LigneRemontee hérite de LigneRemonteeGare, qui porte le verrou)
    "ligne_remontee.gd": ("_caches_verrou", ["_periodes", "_trou_vide", "_mats_capot", "_miroirs"]),
    "ligne_remontee_gare.gd": ("_caches_verrou", ["_periodes", "_trou_vide", "_mats_capot", "_miroirs"]),
    "vehicule_remontee.gd": ("_caches_verrou", ["_numeros", "_modeles", "_px_textes", "_mats_texte", "_cache_cabines"]),
    "extrusion_voie.gd": ("_verrou", ["_cpp", "_cpp_cherche"]),
}

VERROU_DECLARE = {"ligne_remontee.gd": "ligne_remontee_gare.gd"}


def _sous_verrou(corps: str, pos: int, verrou: str) -> bool:
    avant = corps[:pos]
    return avant.rfind(verrou + ".lock()") > avant.rfind(verrou + ".unlock()")


def test_caches_des_remontees_sous_verrou():
    for script, (verrou, noms) in CACHES.items():
        texte = (SCRIPTS / script).read_text(encoding="utf-8")
        porteur = (SCRIPTS / VERROU_DECLARE.get(script, script)).read_text(encoding="utf-8")
        assert f"static var {verrou}: Mutex = Mutex.new()" in porteur
        for fonction, corps in _fonctions(texte).items():
            for nom in noms:
                for m in re.finditer(rf"(?<![\w.]){nom}\b", corps):
                    debut = corps.rfind("\n", 0, m.start()) + 1
                    if corps[debut:m.start()].lstrip().startswith(("#", "##")) or corps[debut:].startswith("static var"):
                        continue
                    assert _sous_verrou(corps, m.start(), verrou), f"{script} : {fonction} touche {nom} sans verrou"


def test_verrous_des_caches_sans_attente_ni_verrou_imbrique():
    """Entre lock() et unlock() : ni await, ni autre verrou (pas d'interblocage possible)."""
    for script, (verrou, _noms) in CACHES.items():
        texte = (SCRIPTS / script).read_text(encoding="utf-8")
        for fonction, corps in _fonctions(texte).items():
            for m in re.finditer(rf"{verrou}\.lock\(\)", corps):
                fin = corps.index(f"{verrou}.unlock()", m.end())
                dessous = corps[m.end():fin]
                assert "await" not in dessous and ".lock()" not in dessous, f"{script} : {fonction}"


def test_matieres_fabriquees_sur_le_fil_principal():
    """Godot 4.6 : une matière créée ou copiée par un fil de construction abîme la liste de son nuanceur (arrêt brutal
    0xC0000005, le plus souvent à la fermeture). Les lignes les demandent à FilPrincipal ; seules ses fabriques en créent."""
    fabrique = re.compile(r"(?:ShaderMaterial|StandardMaterial3D|ORMMaterial3D)\.new\(\)|as (?:Shader|Standard)Material(?:3D)?\)\.duplicate\(\)")
    for script in ("ligne_remontee.gd", "ligne_remontee_gare.gd", "ligne_remontee_trace.gd", "telepherique.gd",
                   "vehicule_remontee.gd", "machinerie_3s.gd", "tapis_tsf.gd", "livree_midi.gd",
                   "cabine_moderne.gd", "gare_tcd_moderne.gd"):
        texte = (SCRIPTS / script).read_text(encoding="utf-8")
        lignes = texte.split("\n")
        for k, ligne in enumerate(lignes):
            if fabrique.search(ligne.split("#")[0]) and "FilPrincipal.demander(func()" not in lignes[k - 1]:
                # (fabrique nommée : admise si on ne l'appelle nulle part, sauf par FilPrincipal.demander)
                nom = next(re.match(r"(?:static )?func (\w+)", x)[1] for x in reversed(lignes[:k]) if re.match(r"(?:static )?func ", x))
                usages = re.findall(rf"(?<!func )\b{nom}\b", texte)
                demandes = re.findall(rf"FilPrincipal\.demander\({nom}\)", texte)
                assert demandes and len(usages) == len(demandes), f"{script}:{k + 1} crée une matière sur un fil"


def test_pieces_du_relief_attendues_une_seule_fois():
    """Quitter pendant le chargement : une tâche déjà attendue n'existe plus, l'attendre encore fige le jeu."""
    from pathlib import Path

    source = (Path(__file__).resolve().parents[1] / "godot_project/scripts/relief_builder.gd").read_text(encoding="utf-8")
    assert "for t in _pieces_taches" not in source
    assert "for k in range(_k_fin, _pieces_taches.size()):\n\t\tFilPrincipal.attendre(_pieces_taches[k])" in source


def test_aucune_matiere_demandee_en_tenant_un_verrou():
    """Un fil qui demande une matière attend le fil principal : s'il tient alors un verrou que le fil principal prend, le
    jeu reste figé pour de bon (galet des gares sous le verrou du kit, chargement de Chamonix, 28/12/2026)."""
    demande = re.compile(r"FilPrincipal\.(?:demander|copie)\(|RollerMesh\.(?:build_\w+|materiaux)\(|Modeles3D\.(?:maillages|pieces)\("
                         r"|RemonteeKit\.(?:mat|mat_couleur)\(")
    for script in ("remontee_kit.gd", "ligne_remontee.gd", "ligne_remontee_gare.gd", "ligne_remontee_trace.gd", "telepherique.gd",
                   "vehicule_remontee.gd", "mesh_merge.gd", "modeles_3d.gd", "cabine_moderne.gd", "gare_tcd_moderne.gd",
                   "livree_midi.gd", "tapis_tsf.gd", "ligne_cuite.gd", "pylone_remontee.gd", "pince.gd"):
        for fonction, corps in _fonctions((SCRIPTS / script).read_text(encoding="utf-8")).items():
            tenu = False
            for ligne in (x.split("#")[0] for x in corps.split("\n")):
                if re.search(r"verrou\w*\.lock\(\)", ligne):
                    tenu = True
                if re.search(r"verrou\w*\.unlock\(\)", ligne):
                    tenu = False
                assert not (tenu and demande.search(ligne)), f"{script} : {fonction} demande une matière sous verrou : {ligne.strip()}"


def _demandes_sous_verrou(racine):
    """Appels, directs ou indirects, qui attendent le fil principal pendant qu'un verrou est tenu."""
    fonctions = {}
    for fichier in sorted([*(racine / "godot_project/scripts").glob("*.gd"), *(racine / "godot_project/cimes").glob("*.gd")]):
        if fichier.name.startswith(("banc_", "essai_")):
            continue
        texte = fichier.read_text(encoding="utf-8")
        m = re.search(r"^class_name (\w+)", texte, re.M)
        classe, nom = (m[1] if m else fichier.name), None
        for n, ligne in enumerate(texte.split("\n"), 1):
            m = re.match(r"(?:static )?func (\w+)", ligne)
            if m:
                nom = (classe, m[1])
                fonctions[nom] = (fichier.name, [])
            elif nom and ligne and not ligne[0].isspace() and not ligne.startswith("#"):
                nom = None
            elif nom:
                fonctions[nom][1].append((n, ligne.split("#")[0]))
    directe = re.compile(r"FilPrincipal\.(?:demander|copie|attendre\w*)\(")

    def appelees(classe, ligne):
        for m in re.finditer(r"(?:\b([A-Z]\w+)\.)?\b(\w+)\(", ligne):
            if m[1]:
                cle = (m[1], m[2])
            elif m.start() == 0 or ligne[m.start() - 1] != ".":
                cle = (classe, m[2])
            else:
                continue
            if cle in fonctions:
                yield cle

    appels = {k: {c for _, x in lignes for c in appelees(k[0], x)} for k, (_, lignes) in fonctions.items()}
    attend = {k for k, (_, lignes) in fonctions.items() if any(directe.search(x) for _, x in lignes)}
    while True:
        neuves = {k for k, c in appels.items() if k not in attend and c & attend}
        if not neuves:
            break
        attend |= neuves
    trouves = []
    for cle, (fichier, lignes) in fonctions.items():
        tenu = False
        for n, x in lignes if cle[0] != "FilPrincipal" else []:
            if re.search(r"(?:verrou|mutex)\w*\.lock\(\)", x):
                tenu = True
            if re.search(r"(?:verrou|mutex)\w*\.unlock\(\)", x):
                tenu = False
                continue
            if tenu and (directe.search(x) or any(c in attend for c in appelees(cle[0], x))):
                trouves.append(f"{fichier}:{n} {x.strip()}")
    return len(fonctions), trouves


def test_aucune_attente_indirecte_du_fil_principal_sous_verrou():
    from pathlib import Path

    nombre, trouves = _demandes_sous_verrou(Path(__file__).resolve().parents[1])
    assert nombre > 1000 and not trouves, "\n".join(trouves)


def test_le_controle_des_verrous_voit_un_appel_indirect(tmp_path):
    dossier = tmp_path / "godot_project/scripts"
    dossier.mkdir(parents=True)
    (tmp_path / "godot_project/cimes").mkdir()
    (dossier / "a.gd").write_text("class_name Aaa\nstatic func f():\n\t_verrou.lock()\n\tBbb.g()\n\t_verrou.unlock()\n", encoding="utf-8")
    (dossier / "b.gd").write_text("class_name Bbb\nstatic func g():\n\treturn h()\nstatic func h():\n\treturn FilPrincipal.demander(x)\n", encoding="utf-8")
    assert _demandes_sous_verrou(tmp_path)[1] == ["a.gd:4 Bbb.g()"]
