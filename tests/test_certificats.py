"""Certificats (28/12/2026) : un magasin système vieilli ne bloque pas les mises à jour, et « impossible de vérifier »
ne s'affiche jamais « à jour »."""
import json
import os
import ssl
import sys
import urllib.error
from pathlib import Path

import pytest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
RACINE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE))
import reporting  # noqa: E402
import updater  # noqa: E402

FIN = "-----END CERTIFICATE-----"
DER = [ssl.PEM_cert_to_DER_cert("-----BEGIN" + b.split("-----BEGIN", 1)[1] + FIN)
       for b in (RACINE / "racines_isrg.pem").read_text(encoding="utf-8").split(FIN) if "-----BEGIN" in b]


class _Magasin:
    """Contexte dont les premiers certificats se disent périmés (magasin d'un Windows vieilli)."""

    def __init__(self, perimes):
        self.perimes = perimes

    def get_ca_certs(self, binary_form=False):
        if binary_form:
            return DER
        return [{"notAfter": f"Sep 15 16:00:00 {2025 if i < self.perimes else 2099} GMT"} for i in range(len(DER))]


def test_racines_livrees():
    kit = json.loads((RACINE / "kit.json").read_text(encoding="utf-8"))
    assert kit["racines_tls"] == "racines_isrg.pem"
    ctx = reporting.contexte_tls_secours()
    noms = json.dumps(ctx.get_ca_certs())
    assert "ISRG Root X1" in noms and "ISRG Root X2" in noms
    assert ctx.verify_mode == ssl.CERT_REQUIRED and ctx.check_hostname


def test_perimes_ecartes_verification_gardee():
    assert len(DER) == 2
    propre = reporting._sans_perimes(_Magasin(1))
    assert propre.get_ca_certs(binary_form=True) == DER[1:]
    assert propre.verify_mode == ssl.CERT_REQUIRED and propre.check_hostname


@pytest.mark.parametrize("perimes", [0, 2])
def test_magasin_sain_ou_tout_perime_laisse_tel_quel(perimes):
    m = _Magasin(perimes)
    assert reporting._sans_perimes(m) is m


def test_echec_n_est_pas_a_jour(monkeypatch):
    def panne(url):
        raise urllib.error.URLError("certificate has expired")

    monkeypatch.setattr(updater, "_open", panne)
    assert updater.check("0.0.1") is None and "expired" in updater.DERNIERE_ERREUR


def test_la_fenetre_dit_la_verite(monkeypatch):
    import perce_neige_sim as pn
    boites, refus = [], []

    class Fenetre:
        _tr = staticmethod(lambda en, fr: fr)
        _kit_non_verifiee = staticmethod(refus.append)

    monkeypatch.setattr(pn.QMessageBox, "information", lambda *a: boites.append(a[-1]))
    offre = next(c.__dict__["_kit_offer"] for c in vars(pn).values()
                 if isinstance(c, type) and "_kit_offer" in c.__dict__)
    offre(Fenetre(), None, False, "certificate has expired")
    assert refus == ["certificate has expired"] and not boites
    offre(Fenetre(), None, True, "panne")                    # contrôle au démarrage : silencieux
    assert len(refus) == 1 and not boites
    offre(Fenetre(), None, False, "")
    assert len(boites) == 1 and "dernière version" in boites[0] and "injoignable" not in boites[0]
