"""Une exception que Windows rattrape ne doit pas partir comme un crash."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import reporting  # noqa: E402


def _relever(tmp_path, texte, monkeypatch):
    envois = []
    monkeypatch.setattr(reporting, 'envoyer', lambda genre, **c: envois.append(genre))
    f = tmp_path / 'crash.log'
    f.write_text(texte, encoding='utf-8')
    r = reporting.relever_crash_natif(f)
    assert not f.exists()
    return r, envois


def test_exception_rattrapee_ignoree(tmp_path, monkeypatch):
    r, envois = _relever(tmp_path, "Windows fatal exception: code 0x8001010d\n\nThread 0x1 (most recent call first):\n", monkeypatch)
    assert r is False and envois == []


def test_vrai_crash_envoye(tmp_path, monkeypatch):
    r, envois = _relever(tmp_path, "Windows fatal exception: access violation\n\nThread 0x1:\n", monkeypatch)
    assert r is True and envois == ['crash_natif']


def test_melange_envoye(tmp_path, monkeypatch):
    t = "Windows fatal exception: code 0x8001010d\n\nWindows fatal exception: code 0xc0000005\n"
    r, envois = _relever(tmp_path, t, monkeypatch)
    assert r is True and envois == ['crash_natif']


def _vigie_figee(monkeypatch):
    import time
    envois = []
    monkeypatch.setattr(reporting, 'envoyer', lambda genre, **c: envois.append(genre))
    v = reporting.Vigie(seuil=0.2, periode=0.05)
    v.battre()
    return v, envois, time


def test_vigie_signale_un_vrai_gel(monkeypatch):
    v, envois, time = _vigie_figee(monkeypatch)
    v.demarrer()
    time.sleep(0.6)
    v.arreter()
    assert 'gel' in envois


def test_vigie_en_pause_se_tait(monkeypatch):
    v, envois, time = _vigie_figee(monkeypatch)
    v.demarrer()
    with v.pause():
        time.sleep(0.6)
    v.arreter()
    assert envois == []


def test_vigie_ignore_le_glisser_deposer(monkeypatch):
    v, envois, time = _vigie_figee(monkeypatch)

    def startDrag():
        time.sleep(0.6)

    v.demarrer()
    startDrag()
    v.arreter()
    assert envois == []
