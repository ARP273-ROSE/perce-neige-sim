"""Toits et chaussées de decor.bin lus par le module de calcul (gdextension/src/obstacles_decor.h), compilé seul."""
import os
import shutil
import struct
import subprocess

import pytest

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ESSAI = '''#include "obstacles_decor.h"
#include <cstdio>
int main(int, char **v) {
	std::vector<uint8_t> d(1 << 16);
	FILE *f = fopen(v[1], "rb");
	d.resize(fread(d.data(), 1, d.size(), f));
	fclose(f);
	ObstaclesDecor o;
	printf("%d", int(v[2][0] == 'r' ? o.lire_releves(d.data(), d.size()) : o.lire(d.data(), d.size())));
	const float eglise[8] = { 300, 300, 310, 310, 300, 320, 290, 310 };
	if (v[2][0] == '1') {
		o.ajouter_quadrilatere(eglise);
	}
	float x, z;
	while (scanf("%f %f", &x, &z) == 2) {
		printf(" %d", int(o.touche(x, z)));
	}
}
'''


@pytest.fixture(scope='module')
def lire(tmp_path_factory):
    if not shutil.which('g++'):
        pytest.skip('g++ absent')
    t = tmp_path_factory.mktemp('obstacles')
    (t / 'e.cpp').write_text(ESSAI)
    subprocess.run(['g++', '-std=c++17', '-I', os.path.join(RACINE, 'gdextension', 'src'), '-o', str(t / 'e'), str(t / 'e.cpp')], check=True)

    def f(octets, points=(), eglise='0'):
        (t / 'd.bin').write_bytes(octets)
        r = subprocess.run([str(t / 'e'), str(t / 'd.bin'), eglise], input='\n'.join('%f %f' % p for p in points), capture_output=True, text=True, check=True)
        return [int(q) for q in r.stdout.split()]
    return f


def _decor():
    toit = struct.pack('<BBHH', 4, 0, 60, 20) + struct.pack('<ii', -200, 0) + struct.pack('<6h', 100, 0, 0, 100, -100, 0)
    route = struct.pack('<HBB', 3, 40, 5) + struct.pack('<ii', 1000, 0) + struct.pack('<4h', 0, 1000, 1000, 0)
    return struct.pack('<4sIIII', b'PNDC', 1, 1, 1, 0) + toit + route


def test_toit_et_chaussee(lire):
    # toit de 10 m de côté (x −20 à −10, z 0 à 10) ; route de 4 m de large, coudée en (100, 100)
    pts = [(-15, 5), (-20.5, 5), (-22, 5), (-9.5, 9.5), (0, 0), (102, 50), (103, 50), (150, 101), (150, 97), (97.8, 100)]
    assert lire(_decor(), pts) == [1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1]


def test_fichier_tronque_rien_de_garde(lire):
    # coupé dans la route : le toit, lu en entier juste avant, ne doit pas rester
    d = _decor()
    assert lire(d, [(-15, 5)]) == [1, 1]
    for n in range(1, 24):
        assert lire(d[:-n], [(-15, 5), (102, 50)]) == [0, 0, 0]


def test_eglise_en_plus(lire):
    # losange de centre (300, 310) ; le coin de sa boîte reste libre ; compte aussi sans decor.bin
    pts = [(300, 310), (292, 302), (-15, 5)]
    assert lire(_decor(), pts, '1') == [1, 1, 0, 1]
    assert lire(b'', pts, '1') == [0, 1, 0, 0]


def test_batiments_releves(lire):
    # une zone, un bâtiment de centre (100, 50) en deux corps : carré de 10 m, triangle plus à l'est
    corps = [[(-50, -50), (50, -50), (50, 50), (-50, 50)], [(200, 0), (300, 0), (200, 100)]]
    d = struct.pack('<4sIII', b'PNBR', 1, 1, 1) + bytes(12) + bytes([2]) + bytes(29) + struct.pack('<iiH', 1000, 500, 0)
    for c in corps:
        d += struct.pack('<BBhhh', len(c), 0, 500, 0, 0) + b''.join(struct.pack('<hh', *p) for p in c) + bytes(len(c))
    pts = [(100, 50), (105.5, 50), (110, 50), (122, 52), (129, 59)]
    assert lire(d, pts, 'r') == [1, 1, 1, 0, 1, 0]
    for n in range(1, 30):
        assert lire(d[:-n], pts[:1], 'r') == [0, 0]


def test_fichier_autre(lire):
    assert lire(b'PNAB' + bytes(40)) == [0]


def test_forme_demesuree_ignoree(lire):
    toit = struct.pack('<BBHH', 255, 0, 60, 20) + struct.pack('<ii', 0, 0) + struct.pack('<hh', 30000, 30000) * 254
    assert lire(struct.pack('<4sIIII', b'PNDC', 1, 1, 0, 0) + toit, [(1500, 1500)]) == [1, 0]
