"""Relais du mode réseau : schéma strict, limites, salons (logique seule), puis un échange réel si `websockets`
est installé (deux clients dans un salon, rejets)."""
import asyncio
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "reseau" / "relais"))
import salons as S  # noqa: E402


def _etat(**k):
    m = {"t": "etat", "p": [100.0, 2100.0, -50.0], "cap": 1.0, "v": [3.0, -1.0, 0.0], "po": 0, "tc": 1.7e9}
    m.update(k)
    return json.dumps(m)


def test_etat_valide_reconstruit():
    m = S.valider(_etat(extra="<script>", l="tsd6_bollin", i=3, s=120.5, o=[0.3, 0.5, 0.0]))
    assert "extra" not in m
    assert m["l"] == "tsd6_bollin" and m["i"] == 3 and m["o"] == [0.3, 0.5, 0.0]


@pytest.mark.parametrize("champ,val", [
    ("p", [1e9, 0, 0]), ("p", [0, 0]), ("p", ["a", 0, 0]), ("cap", float("nan")), ("cap", True),
    ("v", [500, 0, 0]), ("po", 9), ("l", "../etc"), ("l", "A" * 50), ("tc", -1)])
def test_etat_hors_bornes(champ, val):
    with pytest.raises(S.Refus):
        S.valider(_etat(**{champ: val, "i": 0, "s": 0, "o": [0, 0, 0]}) if champ == "l" else _etat(**{champ: val}))


def test_etat_dameuse():
    # au poste d'une dameuse : son état passe le relais (il était retiré : les autres ne la voyaient pas bouger)
    m = S.valider(_etat(dam=[10.0, 2100.0, -5.0, 1.2, 0.5, 0.0, 1, 3, 1]))
    assert m["dam"] == [10.0, 2100.0, -5.0, 1.2, 0.5, 0.0, 1, 3, 1]
    for faux in ([1, 2, 3], [1e9, 0, 0, 0, 0, 0, 0, 0, 0], "x"):
        with pytest.raises(S.Refus):
            S.valider(_etat(dam=faux))


def test_etat_passager_dameuse():
    # passager d'une dameuse (DameusePilote.etat_passager, 22/12/2026) : la « ligne » dameuse_<id du conducteur>, sa place,
    # ses pieds dans le repère de la dameuse, assis — passe le relais tel quel (pas de changement du relais), même avec
    # un identifiant de conducteur au-delà de la borne de « i »
    m = S.valider(_etat(po=2, l="dameuse_123456", i=1, s=0.0, o=[-0.62, 1.19, -1.55]))
    assert m["l"] == "dameuse_123456" and m["i"] == 1 and m["po"] == 2 and m["o"] == [-0.62, 1.19, -1.55]


def test_trop_gros_et_types():
    with pytest.raises(S.Refus):
        S.valider("x" * (S.TAILLE_MAX + 1))
    for b in ["[]", "1", "{\"t\":\"inconnu\"}", "{", "\"t\""]:
        with pytest.raises(S.Refus):
            S.valider(b)


def test_nom_filtre():
    assert S.nom_propre("  <b>Éq-1</b>  ;DROP  ") == "bÉq-1b DROP"
    assert S.nom_propre("a" * 40) == "a" * 16
    assert S.nom_propre("<<>>") == "Skieur"


def test_code_et_jeton():
    c = S.nouveau_code()
    assert len(c) == 8 and all(x in S.ALPHABET for x in c)
    cle = b"k" * 32
    j = S.jeton(cle, c)
    assert S.jeton_valide(cle, c, j) and not S.jeton_valide(cle, c, "0" * 32) and not S.jeton_valide(b"x" * 32, c, j)
    m = S.valider(json.dumps({"t": "rejoindre", "code": c.lower()[:4] + "-" + c.lower()[4:], "nom": "A"}))
    assert m["code"] == c
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "rejoindre", "code": "ABC"}))


def test_lignes():
    e = ["tsd6_bollin", 12.5, 5.0, 1.0, 0, 2, 1.0, []]
    m = S.valider(json.dumps({"t": "lignes", "tc": 5.0, "d": [e]}))
    assert m["d"][0][0] == "tsd6_bollin" and m["d"][0][4] == 0 and m["d"][0][7] == []
    # va-et-vient : état complet dans les nombres propres
    tph = ["tph_grande_motte", 812.3, -9.5, 0.9, 3, 2, 1.0, [812.3, -9.5, -1, 1, 0, 0, 0, 0]]
    m = S.valider(json.dumps({"t": "lignes", "tc": 5.0, "d": [tph]}))
    assert m["d"][0][4] == 3 and len(m["d"][0][7]) == 8
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "lignes", "tc": 5.0, "d": [e] * (S.LIGNES_MAX + 1)}))
    for mauvais in (e[:4], e[:7] + [[0] * (S.EXTRA_MAX + 1)], e[:4] + [7] + e[5:], e[:7] + ["x"],
                    e[:2] + [99.0] + e[3:], ["Bollin;"] + e[1:]):
        with pytest.raises(S.Refus):
            S.valider(json.dumps({"t": "lignes", "tc": 5.0, "d": [mauvais]}))


def test_cmd_et_pilotes():
    m = S.valider(json.dumps({"t": "cmd", "l": "tph_fornet", "a": 0, "x": "ignoré"}))
    assert m == {"t": "cmd", "l": "tph_fornet", "a": 0}
    # commande partagée (arrêt fait par un joueur, exécutée par tous)
    m2 = S.valider(json.dumps({"t": "cmd", "l": "tcd10_daille", "a": 2, "o": "arreter", "k": 3, "tc": 12.5, "z": 1}))
    assert m2 == {"t": "cmd", "l": "tcd10_daille", "a": 2, "o": "arreter", "k": 3, "tc": 12.5}
    for mauvais_o in ({"t": "cmd", "l": "tcd10_daille", "a": 2, "o": "panne", "tc": 1.0},
                      {"t": "cmd", "l": "tcd10_daille", "a": 2, "tc": 1.0},
                      {"t": "cmd", "l": "tcd10_daille", "a": 2, "o": "cran", "k": 12, "tc": 1.0},
                      {"t": "cmd", "l": "tcd10_daille", "a": 2, "o": ["arreter"], "tc": 1.0}):
        with pytest.raises(S.Refus):
            S.valider(json.dumps(mauvais_o))
    for mauvais in ({"t": "cmd", "l": "tph_fornet", "a": 5}, {"t": "cmd", "l": "../x", "a": 0},
                    {"t": "cmd", "a": 0}):
        with pytest.raises(S.Refus):
            S.valider(json.dumps(mauvais))
    m = S.valider(json.dumps({"t": "pilotes", "d": [["perce_neige", 3], ["tsd6_bollin", 1]]}))
    assert m["d"] == [["perce_neige", 3], ["tsd6_bollin", 1]]
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "pilotes", "d": [["a", 1]] * (S.PILOTES_MAX + 1)}))
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "pilotes", "d": [["a", -1]]}))


def test_corde_et_file():
    m = S.valider(json.dumps({"t": "corde", "l": "tsd6_grattalu", "s": 512.5, "ph": 0, "tc": 10.0, "x": 1}))
    assert m == {"t": "corde", "l": "tsd6_grattalu", "s": 512.5, "ph": 0, "tc": 10.0}
    m = S.valider(json.dumps({"t": "corde", "l": "tsd6_grattalu", "s": 512.5, "ph": 1, "tc": 10.0,
                              "a": [10.0, 2100.0, -5.0], "p": [10.2, 2090.0, -5.1], "psi": 1.5, "lc": 10.0}))
    assert m["p"] == [10.2, 2090.0, -5.1] and m["lc"] == 10.0 and m["psi"] == 1.5
    m = S.valider(json.dumps({"t": "corde", "l": "tsd6_grattalu", "s": 1.0, "ph": 2, "tc": 1.0, "tr": 2.5, "am": 12.0}))
    assert m["tr"] == 2.5 and m["am"] == 12.0 and "p" not in m
    for mauvais in ({"t": "corde", "l": "x", "s": 1.0, "ph": 3, "tc": 1.0},
                    {"t": "corde", "l": "../x", "s": 1.0, "ph": 0, "tc": 1.0},
                    {"t": "corde", "l": "x", "s": 1.0, "ph": 1, "tc": 1.0},           # descente sans pendule
                    {"t": "corde", "l": "x", "s": 1.0, "ph": 1, "tc": 1.0, "a": [0, 0, 0], "p": [0, 0, 0],
                     "psi": 0.0, "lc": 5000.0},
                    {"t": "corde", "l": "x", "s": 1.0, "ph": 2, "tc": 1.0, "am": 200.0}):
        with pytest.raises(S.Refus):
            S.valider(json.dumps(mauvais))
    m = S.valider(json.dumps({"t": "file", "l": "tsd6_grattalu", "d": [3, 1]}))
    assert m == {"t": "file", "l": "tsd6_grattalu", "d": [3, 1]}
    for mauvais in ({"t": "file", "l": "x", "d": list(range(S.FILE_MAX + 1))}, {"t": "file", "l": "x", "d": [-1]},
                    {"t": "file", "l": "x", "d": "1,2"}):
        with pytest.raises(S.Refus):
            S.valider(json.dumps(mauvais))


def test_seau():
    t = [0.0]
    s = S.Seau(horloge=lambda: t[0])
    assert sum(s.prendre() for _ in range(100)) == int(S.RAFALE)
    t[0] += 1.0
    assert sum(s.prendre() for _ in range(100)) == int(S.DEBIT_PAR_S)


def test_salons_plein_et_expiration():
    t = [0.0]
    r = S.Registre(b"k" * 32, horloge=lambda: t[0])
    s = r.creer()
    for i in range(S.JOUEURS_MAX):
        s.entrer(i, "n", [0, 0, 0], None)
    with pytest.raises(S.Refus):
        s.entrer(99, "n", [0, 0, 0], None)
    assert s.hote == 0
    for i in range(S.JOUEURS_MAX):
        s.sortir(i)
    t[0] += S.EXPIRATION_VIDE_S + 1
    with pytest.raises(S.Refus):
        r.trouver(s.code)
    for _ in range(S.SALONS_MAX):
        r.creer()
    with pytest.raises(S.Refus):
        r.creer()


def test_liste_des_salons():
    # rejoindre sans clavier (21/11/2026) : la liste ne donne que code, nom de l'hôte, nombre de joueurs
    assert S.valider(json.dumps({"t": "liste", "x": "ignoré"})) == {"t": "liste"}
    t = [0.0]
    r = S.Registre(b"k" * 32, horloge=lambda: t[0])
    vide = r.creer()
    a = r.creer()
    a.entrer(1, "Kev", [1, 0, 0], None, hote=True)
    t[0] += 1.0
    b = r.creer()
    b.entrer(2, "Frere", [0, 0, 1], None, hote=True)
    b.entrer(3, "Autre", [0, 1, 0], None)
    t[0] += 1.0
    plein = r.creer()
    for i in range(S.JOUEURS_MAX):
        plein.entrer(10 + i, "p", [0, 0, 0], None, hote=(i == 0))
    li = r.ouverts()
    assert li == [{"code": b.code, "hote": "Frere", "n": 2, "station": ""},
                  {"code": a.code, "hote": "Kev", "n": 1, "station": ""}]
    assert vide.code not in [e["code"] for e in li] and plein.code not in [e["code"] for e in li]
    for _ in range(S.LISTE_MAX + 5):
        r.creer().entrer(99, "x", [0, 0, 0], None, hote=True)
    assert len(r.ouverts()) == S.LISTE_MAX


def _module(nom):
    """Module du relais chargé par son chemin, sous un nom propre (aucun conflit avec d'autres tests)."""
    import importlib.util
    chemin = Path(__file__).resolve().parents[1] / "reseau" / "relais" / (nom + ".py")
    spec = importlib.util.spec_from_file_location("reseau_relais_" + nom, chemin)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def _port_libre() -> int:
    import socket
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as so:
        so.bind(("127.0.0.1", 0))
        return so.getsockname()[1]


@pytest.mark.timeout(30)
def test_echange_reel(monkeypatch):
    pytest.importorskip("websockets")
    # (plusieurs essais du simulateur figent time.monotonic pour toute la suite — pn.time.monotonic = horloge
    # simulée, jamais rendue : la boucle asyncio, qui s'en sert, n'avançait plus. Une vraie horloge, le temps de
    # cet essai.)
    import time as _time
    monkeypatch.setattr(_time, "monotonic", _time.perf_counter)
    sys.modules.setdefault("salons", S)
    R = _module("relais")
    from websockets.asyncio.client import connect

    D = 5.0          # délai de chaque attente (s) : jamais de blocage

    async def recv(ws):
        return await asyncio.wait_for(ws.recv(), D)

    async def ouvrir(url, **kw):
        return await asyncio.wait_for(connect(url, open_timeout=D, close_timeout=1, **kw), D)

    async def coupe(ws):
        """Le relais coupe la connexion : recv lève (ou rien n'arrive) dans le délai."""
        try:
            for _ in range(5):
                await recv(ws)
        except Exception:
            return True
        return False

    async def scenario():
        port = _port_libre()
        srv = asyncio.ensure_future(R.principal("127.0.0.1", port))
        try:
            url = "ws://127.0.0.1:%d" % port
            for _ in range(50):
                try:
                    (await ouvrir(url)).transport.close()
                    break
                except Exception:
                    await asyncio.sleep(0.1)
            a = await ouvrir(url)
            b = await ouvrir(url)
            try:
                await a.send(json.dumps({"t": "creer", "nom": "A"}))
                b1 = json.loads(await recv(a))
                assert b1["t"] == "bienvenue" and len(b1["jeton"]) == 32
                await b.send(json.dumps({"t": "rejoindre", "code": b1["code"], "nom": "B"}))
                b2 = json.loads(await recv(b))
                assert b2["hote"] == b1["id"] and len(b2["membres"]) == 2
                assert json.loads(await recv(a))["t"] == "arrivee"
                await a.send(_etat())
                e = json.loads(await recv(b))
                assert e["t"] == "etat" and e["id"] == b1["id"]
                # pilotage : la demande d'un joueur va à l'hôte ; seul l'hôte publie les pilotes ; l'état d'une
                # remontée est relayé de n'importe qui (chacun ne garde que celui du pilote)
                await b.send(json.dumps({"t": "cmd", "l": "tph_fornet", "a": 0}))
                c1 = json.loads(await recv(a))
                assert c1 == {"t": "cmd", "l": "tph_fornet", "a": 0, "id": b2["id"]}
                await b.send(json.dumps({"t": "pilotes", "d": [["tph_fornet", b2["id"]]]}))      # ignoré
                await a.send(json.dumps({"t": "pilotes", "d": [["tph_fornet", b2["id"]]]}))
                p1 = json.loads(await recv(b))
                assert p1["t"] == "pilotes" and p1["d"] == [["tph_fornet", b2["id"]]]
                await b.send(json.dumps({"t": "lignes", "tc": 2.0,
                                         "d": [["tph_fornet", 10.0, 2.0, 1.0, 0, 2, 1.0, [10.0, 2.0, 1, 1]]]}))
                l1 = json.loads(await recv(a))
                assert l1["t"] == "lignes" and l1["id"] == b2["id"]
                await b.send(json.dumps({"t": "horloge", "c": 1.0}))
                h = json.loads(await recv(b))
                assert h["t"] == "horloge" and h["s"] > 1e9
                # message trop gros : coupé
                await b.send("{" + " " * 2000 + "}")
                assert await coupe(b)
            finally:
                await a.close()
                await b.close()
            # liste des salons ouverts, puis entrée d'un bouton (sans code tapé) sur la même connexion
            h1 = await ouvrir(url)
            g = await ouvrir(url)
            try:
                await h1.send(json.dumps({"t": "creer", "nom": "Hote"}))
                bh = json.loads(await recv(h1))
                await g.send(json.dumps({"t": "liste"}))
                li = json.loads(await recv(g))
                assert li["t"] == "liste" and {"code": bh["code"], "hote": "Hote", "n": 1, "station": ""} in li["d"]
                await g.send(json.dumps({"t": "liste"}))
                assert json.loads(await recv(g))["t"] == "liste"
                await g.send(json.dumps({"t": "rejoindre", "code": li["d"][0]["code"], "nom": "Invite"}))
                bg = json.loads(await recv(g))
                assert bg["t"] == "bienvenue" and bg["code"] == bh["code"] and len(bg["membres"]) == 2
                # une fois dans un salon, plus de liste : coupé
                await g.send(json.dumps({"t": "liste"}))
                assert await coupe(g)
            finally:
                await h1.close()
                await g.close()
            # mauvais code : refusé
            c = await ouvrir(url)
            try:
                await c.send(json.dumps({"t": "rejoindre", "code": "ZZZZZZZZ", "nom": "C"}))
                assert json.loads(await recv(c))["t"] == "erreur"
            finally:
                await c.close()
            # débit : coupé au-delà de la rafale
            d = await ouvrir(url)
            try:
                await d.send(json.dumps({"t": "creer", "nom": "D"}))
                await recv(d)
                try:
                    for _ in range(200):
                        await asyncio.wait_for(d.send(_etat()), D)
                except Exception:
                    pass
                assert await coupe(d)
            finally:
                await d.close()
        finally:
            srv.cancel()
            try:
                await asyncio.wait_for(srv, D)
            except BaseException:
                pass

    boucle = asyncio.new_event_loop()
    try:
        boucle.run_until_complete(asyncio.wait_for(scenario(), 25))
    finally:
        boucle.close()


@pytest.mark.timeout(30)
def test_client_qui_ne_lit_plus_est_coupe(monkeypatch):
    """Les envois vers un client qui ne lit plus ne s'empilent pas sans fin : passé ATTENTE_MAX, il est coupé une
    fois, et les messages suivants ne lui sont plus destinés."""
    pytest.importorskip("websockets")
    import asyncio
    import time as _time
    monkeypatch.setattr(_time, "monotonic", _time.perf_counter)
    R = _module("relais")

    class Sourd:
        def __init__(self):
            self.fermetures, self.envois, self.verrou = [], 0, asyncio.Event()

        async def send(self, texte):
            self.envois += 1
            await self.verrou.wait()

        async def close(self, code, raison):
            self.fermetures.append((code, raison))

    async def essai():
        sourd = Sourd()
        for _ in range(R.ATTENTE_MAX + 50):
            R._diffuser([sourd], "x")
        await asyncio.sleep(0.05)
        assert sourd.envois == R.ATTENTE_MAX and sourd.fermetures == [(1008, "lent")]
        assert R.COMPTEURS["coupures_lenteur"] == 1
        sourd.verrou.set()
        await asyncio.sleep(0.05)
        assert sourd not in R._en_attente or R._en_attente[sourd] <= 1

    asyncio.run(essai())


def test_salon_lie_a_sa_station():
    # deux stations ne partagent pas un salon : on se verrait sur un autre relief (11/12/2026)
    assert S.valider(json.dumps({"t": "creer", "nom": "A", "station": "les-3-vallees"}))["station"] == "les-3-vallees"
    assert S.valider(json.dumps({"t": "creer", "nom": "A"}))["station"] == ""
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "creer", "nom": "A", "station": "../etc"}))
    r = S.Registre(b"k" * 32)
    s3v = r.creer("les-3-vallees")
    s3v.entrer(1, "A", [1, 0, 0], None, hote=True)
    assert r.trouver(s3v.code, "les-3-vallees") is s3v
    with pytest.raises(S.Refus):
        r.trouver(s3v.code, "vallee-de-chamonix")
    # station inconnue (pages web jusqu'à la 0.2.41) : admise, dans les deux sens (31/12/2026)
    assert r.trouver(s3v.code, "") is s3v
    web = r.creer("")
    assert r.trouver(web.code, "les-3-vallees") is web
    assert r.ouverts()[0]["station"] == "les-3-vallees"


def test_liste_filtree_par_station():
    # vingt salons d'une autre station ne masquent plus ceux de la sienne ; sans station demandée : tous (anciens clients)
    assert S.valider(json.dumps({"t": "liste"})) == {"t": "liste"}
    assert S.valider(json.dumps({"t": "liste", "station": "praz-de-lys"})) == {"t": "liste", "station": "praz-de-lys"}
    assert S.valider(json.dumps({"t": "liste", "station": ""})) == {"t": "liste", "station": ""}
    with pytest.raises(S.Refus):
        S.valider(json.dumps({"t": "liste", "station": "../x"}))
    r = S.Registre(b"k" * 32)
    for k in range(S.LISTE_MAX + 5):
        s = r.creer("les-3-vallees")
        s.entrer(k + 1, "A", [1, 0, 0], None, hote=True)
    mien = r.creer("praz-de-lys")
    mien.entrer(100, "B", [1, 0, 0], None, hote=True)
    # (le plus récent d'abord : on le vieillit pour qu'il sorte du lot des vingt)
    mien.cree -= 1000.0
    assert mien.code not in [e["code"] for e in r.ouverts()]
    assert [e["code"] for e in r.ouverts("praz-de-lys")] == [mien.code]
    assert len(r.ouverts("les-3-vallees")) == S.LISTE_MAX
    # station inconnue : elle voit les salons, sans leur station (le jeu écarterait un salon d'une autre que la sienne)
    vus = r.ouverts("")
    assert len(vus) == S.LISTE_MAX and all("station" not in e for e in vus)
    web = r.creer("")
    web.entrer(200, "W", [1, 0, 0], None, hote=True)
    assert {"code": web.code, "hote": "W", "n": 1} in r.ouverts("praz-de-lys")
    assert mien.code not in [e["code"] for e in r.ouverts("les-3-vallees")]


def test_creations_limitees_par_origine():
    t = [0.0]
    r = S.Registre(b"k" * 32, horloge=lambda: t[0])
    for _ in range(S.CREATIONS_PAR_ORIGINE):
        r.creer("", "a")
    with pytest.raises(S.Refus):
        r.creer("", "a")
    r.creer("", "b")                       # une autre adresse n'est pas gênée
    t[0] += S.CREATIONS_FENETRE_S + 1.0
    r.creer("", "a")                       # la fenêtre passée, elle peut de nouveau
    assert list(r.creations) == ["a"]      # les adresses anciennes sont oubliées


def test_dameuse_laissee_et_treuil():
    # la dameuse que l'on quitte reste chez les autres, son treuil se voit (01/01/2027)
    base = {"t": "etat", "p": [1, 2, 3], "cap": 0.5, "v": [0, 0, 0], "po": 0, "tc": 1.0}
    dg = [10.0, 1500.0, -20.0, 1.2, 0.0, 1.0, 1, -1, 1]
    m = S.valider(json.dumps({**base, "dg": dg, "tr": [15.0, 1510.0, -80.0]}))
    assert m["dg"] == dg and list(m["tr"]) == [15.0, 1510.0, -80.0] and "dam" not in m
    assert "dg" not in S.valider(json.dumps(base))
    for faux in ({"dg": dg[:8]}, {"dg": [*dg[:3], 99.0, *dg[4:]]}, {"dg": "x"}, {"tr": [1.0, 2.0]}, {"tr": [1e9, 0, 0]}):
        with pytest.raises(S.Refus):
            S.valider(json.dumps({**base, **faux}))
    gros = json.dumps({**base, "dam": dg, "dg": dg, "tr": [15.0, 1510.0, -80.0], "l": "x" * 20, "i": 1, "s": 1.0, "o": [0, 0, 0]})
    assert len(gros) < S.TAILLE_MAX
