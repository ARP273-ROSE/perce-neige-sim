"""Sons RÉELS des remontées (25/10/2026), tirés de vidéos enregistrées depuis
l'intérieur d'une cabine — extraits choisis par un utilisateur, avec l'accord de
l'auteur des vidéos. Régénérables à partir de la piste audio de chaque vidéo :
    python3 tools_sons_reels.py 3s  piste_3s.wav    → godot_project/sounds/remontees/3s_*.wav
    python3 tools_sons_reels.py tcd piste_tcd.wav   → godot_project/sounds/remontees/tcd_*.wav
    python3 tools_sons_reels.py tkd piste_tkd.wav   → godot_project/sounds/remontees/tkd_*.wav
    python3 tools_sons_reels.py tsf piste_tsf.wav   → godot_project/sounds/remontees/tsf_*.wav
    python3 tools_sons_reels.py tsd piste_tsd.wav   → godot_project/sounds/remontees/tsd_*.wav
    python3 tools_sons_reels.py boisses piste.wav   → godot_project/sounds/remontees/boisses_*.wav
    python3 tools_sons_reels.py tke piste_tke.wav   → godot_project/sounds/remontees/tke_*.wav
    python3 tools_sons_reels.py tph piste_tph.wav   → godot_project/sounds/remontees/tph_*.wav

3s — un 3S Doppelmayr de la même génération que l'Olympique (téléphérique des
Prodains, Avoriaz) :
  3s_gare          0:09–0:15   cabine en gare, portes ouvertes          (boucle)
  3s_lanceur_acc   0:28–0:42   accélération dans le lanceur au départ
  3s_ligne         1:00–1:07   en ligne                                 (boucle)
  3s_pylone        2:55–2:59   passage d'un pylône (chocs vers 1,5–2,9 s)
  3s_lanceur_dec   6:35–6:42   freinage dans le lanceur à l'arrivée
  3s_motrice       6:44–6:50   gare motrice, portes fermées             (boucle)
tcd — une télécabine débrayable de 8 places (Saulire Express 2, Méribel) :
  tcd_gare         0:00–0:03   cabine en gare                           (boucle)
  tcd_lanceur_acc  0:09–0:16   accélération au départ
  tcd_pyl_cc       0:17–0:21   deux pylônes de compression rapprochés (choc vers 2,9 s)
  tcd_pyl_s        0:31–0:33   pylône porteur, 6 galets (choc vers 1,1 s)
  tcd_ligne        0:34–0:53   en ligne, entre deux pylônes             (boucle)
  tcd_pyl_sc       4:27,5–4:30 pylône porteur et compression, 2 × 4 galets (choc vers 0,6 s)
  tcd_pyl_c        5:00–5:10   approche et passage d'une compression : la cabine
                               vibre de plus en plus avant le pylône (choc vers 6,8 s)
  tcd_lanceur_dec  6:21–6:24   freinage à l'entrée en gare
tkd — un téléski DÉBRAYABLE (Tête de Torraz, La Giettaz), pour les TKD seulement
(les téléskis à enrouleur sont différents) :
  tkd_gare          0:00–0:06   au départ                                (boucle)
  tkd_depart        0:15–0:19,5 prise de la perche, départ
  tkd_ligne         0:25–0:30   tracté en ligne                          (boucle)
  tkd_pyl_s         0:40–0:41   pylône (choc vers 0,5 s)
  tkd_pyl_c         2:08–2:09   pylône de compression (choc vers 0,3 s)
  tkd_lacher        3:28–3:35   lâcher de la perche et son retour (avec du vent)
tsf — un télésiège à pinces fixes (les Souffles, Hirmentaz), pour les TSF :
  tsf_motrice      0:40–0:45   gare motrice (aval)                      (boucle)
  tsf_arret        0:55–1:04   arrêt normal, la motrice ralentit et se tait
  tsf_redemarrage  1:11–1:20   redémarrage, avec le klaxon
  tsf_embarquement 1:53–2:00   le siège prend le skieur au départ
  tsf_pyl_c        2:26–2:31   pylône de compression
  tsf_ligne        3:05–3:14   en ligne : presque rien                  (boucle)
  tsf_pyl_s        3:59–4:04   pylône porteur
  tsf_arrivee      6:10–6:17   gare d'arrivée, sans moteur              (boucle)
  tsf_ruisseau     2:35–2:42   un ruisseau sous la ligne, au début du trajet : le
                               passage le plus régulier dans les aigus ; graves
                               retirés (câble, vent)                    (boucle)
tsd — un télésiège débrayable de 8 places (l'Altiport, Méribel), pour les TSD :
  tsd_forfait      0:12–0:15   validation du forfait sous le portique (toutes les remontées)
  tsd_gare         0:26–0:32   gare de départ                           (boucle)
  tsd_portillons   0:38–0:50   passage des portillons et tapis roulant
  tsd_embarquement 0:55–1:04   embarquement et accélération dans le lanceur
  tsd_pyl_cc       1:05–1:11   deux premiers pylônes de compression (avec du vent)
  tsd_pyl_s        2:05–2:08   pylône porteur (moins de vent qu'à 3:49 ; choc vers 1,6 s)
  tsd_ligne        2:10–2:15   en ligne, sans vent                      (boucle)
  tsd_arret        5:17–5:20   décélération jusqu'à l'arrêt en ligne
  tsd_arrete       5:24–5:36   arrêté en ligne                          (boucle)
  tsd_redemarrage  6:00–7:05   redémarrage : près d'une minute pour reprendre la
                               pleine vitesse, un pylône passé au ralenti
  tsd_arrivee      8:26–8:34   entrée en gare, décélération
  tsd_debarquement 8:34–8:40   débarquement
  tsd_gare_haut    8:46–8:54   gare d'arrivée                           (boucle)
boisses — la télécabine des Boisses elle-même (passages repérés à l'image) :
  boisses_gare        0:00–0:03   cabine en gare                        (boucle)
  boisses_lanceur_acc 0:03–0:12   départ, lanceur
  boisses_ligne       0:38–0:48   en ligne                              (boucle)
  boisses_pyl_s       2:52,5–2:56 pylône (choc vers 1,9 s)
  boisses_lanceur_dec 4:28–4:40   arrivée, lanceur
tke — un téléski à enrouleurs, perches en T (TKE2 du Montet, Val d'Isère), pour les TKE :
  tke_gare         0:00–0:23   gare de départ, moteur                   (boucle)
  tke_depart       1:08–1:22   prise de la perche, départ ; le son de la gare s'éloigne
  tke_ligne        1:38–1:44   en ligne, avant un pylône                (boucle)
  tke_pyl_s        1:45–1:48   pylône porteur
  tke_pyl_c        2:51–2:54   pylône de compression (et une perche qui redescend)
  tke_arrivee      5:49–5:55   arrivée
tph — le téléphérique du Fornet (vue avant), pour les téléphériques :
  tph_quai         0:00–0:28   sur le quai, la cabine arrive et freine  (boucle)
  tph_ligne        0:57–1:06   en ligne (le passage où l'on parle le moins) (boucle)
  tph_croisement   1:36–1:48   les deux cabines se croisent
  tph_arrivee      2:21–2:30   approche de la gare du haut
funi — le Funival lui-même (vidéo de la montée, vue depuis la cabine de conduite ; les voix des passagers
évitées, spectrogramme du 11/11/2026 ; vidéos de la montée et de la descente reprises avec l'accord
de leur auteur) :
  funi_buzzer      0:01–0:06,5 bips de fermeture des portes, à quai en gare aval
  funi_portes      0:06–0:08,5 fermeture des portes (deux claquements)
  funi_dehors      1:10–1:20   en ligne sur le viaduc, à pleine vitesse   (boucle)
  funi_tunnel      2:46–2:58   en ligne dans le tunnel, à pleine vitesse (boucle)
  funi_croisement  2:38–2:50   passage de l'évitement
  funi_ralenti     4:40–4:50   ralentissement à l'approche de la gare amont
funival — le Funival, vidéo de la montée vue de l'arrière (minutages d'un utilisateur, 25/11/2026) :
  funi_quai_bas      0:35–0:40   intérieur de la rame à quai en gare aval         (boucle)
  funi_buzzer        0:56–0:58   buzzer de fermeture des portes
  funi_portes        0:58–1:12   fermeture des portes (claquements désynchronisés)
  funi_buzzer_depart 1:19–1:25   buzzer de départ
  funi_depart        1:25–2:00   démarrage et accélération sur le viaduc
  funi_dehors        2:05–2:25   croisière dehors                                (boucle)
  funi_entree_tunnel 2:43–2:55   approche et entrée du tunnel (2:49)
  funi_tunnel        4:14–4:34   croisière dans le tunnel                        (boucle)
  funi_ralenti_evit  3:29–3:49   ralentissement avant l'évitement
  funi_croisement    3:49–4:11   croisement
  funi_reprise       4:11–4:22   réaccélération après l'évitement
  funi_ralenti       5:39–7:22   ralentissement, entrée en gare (6:45), arrêt (7:22)
  funi_gare_haut     7:08–7:15   en gare amont                                   (boucle)
  funi_compresseur   7:24–7:27   compresseurs des portes
  funi_ouverture     7:27–7:34,5 ouverture des portes, petit buzzer
funi_machines — la salle des machines de Bellevarde (vidéo de la descente, piste prise en salle des machines) :
  funi_machines    1:10–1:40   treuil à pleine vitesse                    (boucle)
  funi_machines_dem 0:28–0:45  démarrage du treuil
Passages uniques recoupés dans les prises ci-dessus (11/11/2026, instants relus au spectrogramme : le son des
compressions était décalé et doublé) :
  tsd_pyl_c   = tsd_pyl_cc  1,45–3,40 s (1:06,45–1:08,40) : le premier train de chocs seul, choc à 0,30 s
  tke_pyl_c1  = tke_pyl_c   1,70–3,00 s (2:52,70–2:54,00) : les galets, sans la perche qui redescend, choc à 0,30 s
  tcd_pyl_c1  = tcd_pyl_cc  0,25–1,95 s (0:17,25–0:18,95) : le premier des deux pylônes rapprochés, choc à 0,25 s
Les niveaux relatifs d'un même profil sont conservés (un seul gain par profil).
"""
import os
import sys
import wave

import numpy as np

SR = 22050
PROFILS = {
    "3s": [
        ("3s_gare", 9.0, 15.0, True),
        ("3s_lanceur_acc", 28.0, 42.0, False),
        ("3s_ligne", 60.0, 67.0, True),
        ("3s_pylone", 175.0, 179.0, False),
        ("3s_lanceur_dec", 395.0, 402.0, False),
        ("3s_motrice", 404.0, 410.0, True),
    ],
    "tcd": [
        ("tcd_gare", 0.0, 3.0, True),
        ("tcd_lanceur_acc", 9.0, 16.0, False),
        ("tcd_pyl_cc", 17.0, 21.0, False),
        ("tcd_pyl_s", 31.0, 33.0, False),
        ("tcd_ligne", 34.0, 53.0, True),
        ("tcd_pyl_sc", 267.5, 270.0, False),
        ("tcd_pyl_c", 300.0, 310.0, False),
        ("tcd_lanceur_dec", 381.0, 384.0, False),
    ],
    "tkd": [
        ("tkd_gare", 0.0, 6.0, True),
        ("tkd_depart", 15.0, 19.5, False),
        ("tkd_ligne", 25.0, 30.0, True),
        ("tkd_pyl_s", 40.0, 41.0, False),
        ("tkd_pyl_c", 128.0, 129.0, False),
        ("tkd_lacher", 208.0, 215.0, False),
    ],
    "tsf": [
        ("tsf_motrice", 40.0, 45.0, True),
        ("tsf_arret", 55.0, 64.0, False),
        ("tsf_redemarrage", 71.0, 80.0, False),
        ("tsf_embarquement", 113.0, 120.0, False),
        ("tsf_pyl_c", 146.0, 151.0, False),
        ("tsf_ligne", 185.0, 194.0, True),
        ("tsf_pyl_s", 239.0, 244.0, False),
        ("tsf_arrivee", 370.0, 377.0, True),
        ("tsf_ruisseau", 155.0, 162.0, True, 700.0),
    ],
    "tsd": [
        ("tsd_forfait", 12.0, 15.0, False),
        ("tsd_gare", 26.0, 32.0, True),
        ("tsd_portillons", 38.0, 50.0, False),
        ("tsd_embarquement", 55.0, 64.0, False),
        ("tsd_pyl_cc", 65.0, 71.0, False),
        ("tsd_pyl_s", 125.0, 128.0, False),
        ("tsd_ligne", 130.0, 135.0, True),
        ("tsd_arret", 317.0, 320.0, False),
        ("tsd_arrete", 324.0, 336.0, True),
        ("tsd_redemarrage", 360.0, 425.0, False),
        ("tsd_arrivee", 506.0, 514.0, False),
        ("tsd_debarquement", 514.0, 520.0, False),
        ("tsd_gare_haut", 526.0, 534.0, True),
    ],
    "boisses": [
        ("boisses_gare", 0.0, 3.0, True),
        ("boisses_lanceur_acc", 3.0, 12.0, False),
        ("boisses_ligne", 38.0, 48.0, True),
        ("boisses_pyl_s", 172.5, 176.0, False),
        ("boisses_lanceur_dec", 268.0, 280.0, False),
    ],
    "tke": [
        ("tke_gare", 0.0, 23.0, True),
        ("tke_depart", 68.0, 82.0, False),
        ("tke_ligne", 98.0, 104.0, True),
        ("tke_pyl_s", 105.0, 108.0, False),
        ("tke_pyl_c", 171.0, 175.0, False),
        ("tke_arrivee", 349.0, 355.0, False),
    ],
    "funi": [
        ("funi_buzzer", 1.0, 6.5, False),
        ("funi_portes", 6.0, 8.5, False),
        ("funi_dehors", 70.0, 80.0, True),
        ("funi_tunnel", 166.0, 178.0, True),
        ("funi_croisement", 158.0, 170.0, False),
        ("funi_ralenti", 280.0, 290.0, False),
    ],
    # (vidéo de la montée vue de l'arrière, minutages donnés par un utilisateur le 25/11/2026 ; remplace « funi »)
    "funival": [
        ("funi_quai_bas", 35.0, 40.0, True),
        ("funi_buzzer", 56.0, 58.0, False),
        ("funi_portes", 58.0, 72.0, False),
        ("funi_buzzer_depart", 79.0, 85.0, False),
        ("funi_depart", 85.0, 120.0, False),
        ("funi_dehors", 125.0, 145.0, True),
        ("funi_entree_tunnel", 163.0, 175.0, False),
        ("funi_tunnel", 254.0, 274.0, True),
        ("funi_ralenti_evit", 209.0, 229.0, False),
        ("funi_croisement", 229.0, 251.0, False),
        ("funi_reprise", 251.0, 262.0, False),
        ("funi_ralenti", 339.0, 442.0, False),
        ("funi_gare_haut", 428.0, 435.0, True),
        ("funi_compresseur", 444.0, 447.0, False),
        ("funi_ouverture", 447.0, 454.5, False),
    ],
    # TPH du Fornet, vue du quai (25/11/2026, consigne d'un utilisateur) : 0:00–0:27 = ralentissement entendu du quai ;
    # le début, à vitesse constante, sert de boucle de marche
    "tph_fornet_gare": [
        ("tph_gare_marche", 0.0, 2.5, True),
        ("tph_gare_ralenti", 0.0, 27.0, False),
    ],
    # TPH de la Grande Motte, à bord : en ligne, un passage sans voix (2:31–2:42, mesuré sur la bande vocale)
    "tph_gm": [
        ("tph_gm_ligne", 151.0, 162.0, True),
    ],
    # (vidéo prise à Bellevarde puis dans la rame à la descente, minutages d'un utilisateur, 03/12/2026 ; rien là où
    # l'on parle ni où l'on entend l'hélicoptère)
    "funival_haut": [
        ("funi_quai_haut", 650.0, 659.0, True),
        ("funi_machines_pleine", 973.0, 996.0, True),
        ("funi_buzzer_haut", 923.0, 926.0, False),
    ],
    "funival_descente": [
        ("funi_d_portes", 1172.0, 1180.0, False),
        ("funi_d_depart", 1181.0, 1214.0, False),
        ("funi_d_croisement", 1228.0, 1250.0, False),
        ("funi_d_tunnel", 1254.0, 1272.0, True),
        ("funi_d_sortie", 1275.0, 1284.0, False),
        ("funi_d_dehors", 1288.0, 1310.0, True),
        ("funi_d_quai", 1324.0, 1344.0, False),
        ("funi_d_ouverture", 1353.0, 1362.0, False),
    ],
    "funi_machines": [
        ("funi_machines", 70.0, 100.0, True),
        ("funi_machines_dem", 28.0, 45.0, False),
    ],
    "tph": [
        ("tph_quai", 0.0, 28.0, True),
        ("tph_ligne", 57.0, 66.0, True),
        ("tph_croisement", 96.0, 108.0, False),
        ("tph_arrivee", 141.0, 150.0, False),
    ],
}
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "godot_project", "sounds", "remontees")


def lire(chemin):
    with wave.open(chemin, "rb") as w:
        n = w.getnframes()
        sr = w.getframerate()
        ch = w.getnchannels()
        x = np.frombuffer(w.readframes(n), dtype=np.int16).astype(np.float32) / 32768.0
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    if sr != SR:
        t = np.arange(int(len(x) * SR / sr)) / SR
        x = np.interp(t, np.arange(len(x)) / sr, x)
    return x


def boucle(x, fondu=0.5):
    fondu = min(fondu, len(x) / SR * 0.25)
    k = int(fondu * SR)
    w = np.linspace(0, 1, k)
    y = x.copy()
    y[:k] = x[:k] * w + x[-k:] * (1 - w)
    return y[:-k]


def bords(x, d=0.05):
    k = int(d * SR)
    y = x.copy()
    y[:k] *= np.linspace(0, 1, k)
    y[-k:] *= np.linspace(1, 0, k)
    return y


def main():
    x = lire(sys.argv[2])
    sons = {}
    for e in PROFILS[sys.argv[1]]:
        nom, a, b, en_boucle = e[:4]
        s = x[int(a * SR):int(b * SR)]
        s = s - s.mean()
        if len(e) > 4:
            # passe-haut (FFT, rampe d'une demi-octave)
            X = np.fft.rfft(s)
            f = np.fft.rfftfreq(len(s), 1.0 / SR)
            X *= np.clip((f - e[4] * 0.7) / (e[4] * 0.3), 0.0, 1.0)
            s = np.fft.irfft(X, len(s))
        sons[nom] = boucle(s) if en_boucle else bords(s)
    filtres = {e[0] for e in PROFILS[sys.argv[1]] if len(e) > 4}
    crete = max(np.max(np.abs(s)) for n, s in sons.items() if n not in filtres)
    gain = 10 ** (-3.0 / 20.0) / crete
    # (les prises filtrées, isolées de leur contexte, sont mises à −9 dB crête)
    for n in filtres:
        sons[n] = sons[n] * (10 ** (-9.0 / 20.0) / np.max(np.abs(sons[n]))) / gain
    os.makedirs(SORTIE, exist_ok=True)
    for nom, s in sons.items():
        with wave.open(os.path.join(SORTIE, nom + ".wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(s * gain, -1, 1) * 32767).astype(np.int16).tobytes())
        print(nom, "%.1f s" % (len(s) / SR))


if __name__ == "__main__":
    main()
