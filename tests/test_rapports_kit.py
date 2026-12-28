"""reporting.py : vrais plantages, vrais gels, veille du PC et file d’attente (tests du kit commun, 28/12/2026)."""
import importlib.util
import pathlib

GABARIT = pathlib.Path(__file__).resolve().parent.parent / 'reporting.py'


def _module():
    spec = importlib.util.spec_from_file_location('reporting_essai', GABARIT)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def test_exception_com_rattrapee_ignoree():
    r = _module()
    t = "Windows fatal exception: code 0x8001010d\n\nThread 0x1 [vigie] (most recent call first):\n  File \"main.py\", line 413 in main\n"
    assert r._seulement_exceptions_rattrapees(t)


def test_vrais_crashs_gardes():
    r = _module()
    assert not r._seulement_exceptions_rattrapees('Fatal Python error: Segmentation fault\n')
    assert not r._seulement_exceptions_rattrapees('Windows fatal exception: access violation\n')
    assert not r._seulement_exceptions_rattrapees(
        'Windows fatal exception: code 0x8001010d\nWindows fatal exception: code 0xc0000005\n')
    assert not r._seulement_exceptions_rattrapees('')
    # une exception sans suite ne cache pas le vrai plantage qui la suit
    sans_suite = 'Windows fatal exception: code 0x8001010d\n\nThread 0x1:\n'
    assert r._seulement_exceptions_rattrapees(sans_suite * 2)
    for vrai in ('Windows fatal exception: int divide by zero\n', 'Windows fatal exception: page error\n',
                 'Windows fatal exception: access violation\n', 'Fatal Python error: Aborted\n'):
        assert not r._seulement_exceptions_rattrapees(sans_suite + vrai), vrai


def test_crash_rattrape_non_envoye(tmp_path, monkeypatch):
    r = _module()
    envoyes = []
    monkeypatch.setattr(r, 'envoyer', lambda genre, **c: envoyes.append(genre))
    f = tmp_path / 'faulthandler.log'
    f.write_text('Windows fatal exception: code 0x8001010d\n\nCurrent thread 0x2:\n', encoding='utf-8')
    assert r.relever_crash_natif(f) is False and envoyes == [] and not f.exists()
    f.write_text('Fatal Python error: Segmentation fault\n', encoding='utf-8')
    assert r.relever_crash_natif(f) is True and envoyes == ['crash_natif']


def test_processeur_sans_wmi_sous_windows(monkeypatch):
    r = _module()
    monkeypatch.setattr(r.sys, 'platform', 'win32')
    monkeypatch.setenv('PROCESSOR_IDENTIFIER', 'AMD64 Family 25 Model 33 Stepping 2, AuthenticAMD')
    monkeypatch.setattr(r.platform, 'processor', lambda: (_ for _ in ()).throw(AssertionError('WMI appelé')))
    assert r._processeur().startswith('AMD64 Family 25')


def _vigie_essai(r, monkeypatch, travail):
    """Fait « geler » un faux fil graphique pendant 0,6 s et renvoie les genres de rapports envoyés."""
    import threading
    import time
    envoyes = []
    monkeypatch.setattr(r, 'envoyer', lambda genre, **c: envoyes.append(c.get('phase')))
    v = r.Vigie(seuil=0.3, periode=0.05)
    pret = threading.Event()

    def fil():
        v.battre(); pret.set(); travail(v); v.battre()
    t = threading.Thread(target=fil)
    t.start(); pret.wait()
    v.demarrer(fil_gui=t.ident)
    t.join(); time.sleep(0.15); v.arreter()
    return envoyes


def test_vrai_gel_signale(monkeypatch):
    import time
    r = _module()
    assert 'debut' in _vigie_essai(r, monkeypatch, lambda v: time.sleep(0.6))


def _faux_glisser():
    """Comme QDrag : exec est une fonction native, le fil attend sur la ligne qui l'appelle."""
    import time
    import types
    return types.SimpleNamespace(exec=time.sleep)


def test_glisser_deposer_pas_un_gel(monkeypatch):
    r = _module()

    def startDrag(v):
        d = _faux_glisser()
        d.exec(0.6)
    assert _vigie_essai(r, monkeypatch, startDrag) == []

    def autre_nom(v):
        drag = _faux_glisser()
        drag.exec(0.6)
    assert _vigie_essai(r, monkeypatch, autre_nom) == []


def test_glisser_par_le_startdrag_de_qt(monkeypatch):
    import time
    import types
    r = _module()

    def depart(v):
        vue = types.SimpleNamespace(startDrag=time.sleep)
        vue.startDrag(0.6)
    assert _vigie_essai(r, monkeypatch, depart) == []


def test_gel_dans_startdrag_avant_le_glisser_signale(monkeypatch):
    """Préparer l'image ou lire une base dans startDrag peut figer : c'est un vrai gel."""
    import time
    r = _module()

    def startDrag(v):
        time.sleep(0.6)      # avant le drag.exec
        _faux_glisser().exec(0)
    assert 'debut' in _vigie_essai(r, monkeypatch, startDrag)


def test_gel_dans_un_depot_pendant_le_glisser_signale(monkeypatch):
    import time
    import types
    r = _module()

    def deposer(duree):
        time.sleep(duree)

    def startDrag(v):
        drag = types.SimpleNamespace(exec=deposer)
        drag.exec(0.6)
    assert 'debut' in _vigie_essai(r, monkeypatch, startDrag)


class _Horloge:
    """time de la vigie : l'heure avance à la demande, sans attendre."""

    def __init__(self, vrai):
        self.vrai, self.t, self.cpu, self.pas = vrai, 1000.0, 0.0, []

    def __getattr__(self, nom):
        return getattr(self.vrai, nom)

    def monotonic(self):
        return self.t

    def process_time(self):
        return self.cpu

    def sleep(self, duree):
        attente, calcul, battre = self.pas.pop(0)
        self.t += attente
        self.cpu += calcul
        if battre:
            self.vigie.battre()
        if not self.pas:
            self.vigie.arreter()


def _vigie_simulee(monkeypatch, pas):
    """Boucle de la vigie sur un scénario : (durée du sommeil, processeur consommé, l'interface bat-elle)."""
    import time
    r = _module()
    envoyes = []
    monkeypatch.setattr(r, 'envoyer', lambda genre, **c: envoyes.append((c.get('phase'), h.t - 1000.0)))
    h = _Horloge(time)
    monkeypatch.setattr(r, 'time', h)
    v = h.vigie = r.Vigie()
    v.battre()
    h.pas = list(pas)
    v._actif = True
    v._boucle()
    return envoyes


def test_mise_en_veille_pas_un_gel(monkeypatch):
    """PC en veille 8 h : ni la vigie ni l'interface ne tournaient ; l'interface repart juste après."""
    assert _vigie_simulee(monkeypatch, [(2, 0, True), (8 * 3600, 0, False), (2, 0, True), (2, 0, True)]) == []


def test_gel_apres_la_veille_signale_un_seuil_plus_tard(monkeypatch):
    envoyes = _vigie_simulee(monkeypatch, [(3600, 0, False)] + [(2, 0, False)] * 8)
    assert [p for p, _ in envoyes] == ['debut'] and envoyes[0][1] - 3600 <= 10 + 2


def test_gel_ordinaire_signale_a_l_heure(monkeypatch):
    envoyes = _vigie_simulee(monkeypatch, [(2, 0, False)] * 8)
    assert [p for p, _ in envoyes] == ['debut'] and envoyes[0][1] <= 12


def test_calcul_qui_retient_la_vigie_reste_un_gel(monkeypatch):
    """Un calcul natif qui garde le verrou de Python endort aussi la vigie, mais il consomme du processeur."""
    envoyes = _vigie_simulee(monkeypatch, [(2, 0, True), (30, 29, False), (2, 0, True)])
    assert [p for p, _ in envoyes] == ['debut', 'fin']


def _file(tmp_path, monkeypatch, n, age_jours, accord=True):
    import os
    import time
    r = _module()
    monkeypatch.setattr(r, '_dossier', tmp_path)
    monkeypatch.setattr(r, 'consentement', lambda: accord)
    for i in range(n):
        f = tmp_path / f'2026-{i:03d}.json'
        f.write_text(f'{{"n": {i}}}', encoding='utf-8')
        t = time.time() - age_jours * 86400
        os.utime(f, (t, t))
    return r


def test_vieux_rapports_envoyes_avant_tout_menage(tmp_path, monkeypatch):
    r = _file(tmp_path, monkeypatch, 60, 90)
    recus = []
    monkeypatch.setattr(r, '_poster', lambda charge: recus.append(charge) or True)
    assert r.vider_file() == 60 and len(recus) == 60 and not list(tmp_path.glob('*.json'))


def test_envoi_impossible_file_bornee_par_le_nombre(tmp_path, monkeypatch):
    r = _file(tmp_path, monkeypatch, 60, 90)
    monkeypatch.setattr(r, '_poster', lambda charge: False)
    assert r.vider_file() == 0
    restants = sorted(f.name for f in tmp_path.glob('*.json'))
    assert len(restants) == r.FILE_MAX and restants[-1] == '2026-059.json'


def test_429_garde_le_rapport(tmp_path, monkeypatch):
    import urllib.error
    r = _file(tmp_path, monkeypatch, 3, 90)
    appels = []

    def refuse(requete, timeout=None):
        appels.append(1)
        raise urllib.error.HTTPError(requete.full_url, 429, 'trop', {}, None)

    monkeypatch.setattr(r, 'ouvrir_url', refuse)
    assert r.vider_file() == 0 and len(appels) == 1
    assert len(list(tmp_path.glob('*.json'))) == 3


def test_sans_accord_rien_n_est_envoye_et_les_vieux_partent(tmp_path, monkeypatch):
    r = _file(tmp_path, monkeypatch, 3, 90, accord=False)
    monkeypatch.setattr(r, '_poster', lambda charge: (_ for _ in ()).throw(AssertionError('envoi sans accord')))
    assert r.vider_file() == 0 and not list(tmp_path.glob('*.json'))


def test_pause_explicite(monkeypatch):
    import time
    r = _module()

    def modal(v):
        with v.pause():
            time.sleep(0.6)
    assert _vigie_essai(r, monkeypatch, modal) == []


def test_vieux_rapport_reanonymise_avant_envoi(tmp_path, monkeypatch):
    """Un rapport écrit avant l'anonymat du poste ne part pas avec le nom de la machine."""
    import json
    r = _file(tmp_path, monkeypatch, 0, 0)
    monkeypatch.setattr(r.platform, 'node', lambda: 'POSTE-ESSAI')
    (tmp_path / '2026-old.json').write_text(json.dumps(
        {'genre': 'gel', 'poste': 'POSTE-ESSAI', 'n': 3, 'trace': 'ouvert sur POSTE-ESSAI'}), encoding='utf-8')
    (tmp_path / '2026-pire.json').write_text('{abîmé', encoding='utf-8')
    recus = []
    monkeypatch.setattr(r, '_poster', lambda charge: recus.append(charge.decode('utf-8')) or True)
    assert r.vider_file() == 1
    assert 'POSTE-ESSAI' not in recus[0]
    d = json.loads(recus[0])
    assert d['poste'] == r.empreinte_poste() and d['n'] == 3 and d['genre'] == 'gel'
