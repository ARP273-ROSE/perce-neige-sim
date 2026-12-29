# Pannes des remontées : la cause d'abord, la panne ensuite

Règle du 28/12/2026 : une panne ne sort que si la simulation en a la cause.

- **Grandeur mesurable** (angle du pendule, vitesse, température, pression, tension du réseau…) : la panne sort quand la
  grandeur passe son seuil, et finit quand elle est revenue au-delà d'un seuil de retour, plus bas. Le tirage au hasard et
  le bouton du pupitre posent la cause ; si la grandeur n'atteint pas son seuil, il n'y a pas de message.
- **Fait ponctuel** (une personne, un contact qui s'ouvre) : l'effet est l'arrêt réel de la ligne et, quand il s'agit d'un
  skieur, un skieur à terre à l'endroit dit.
- Une panne liée au temps ne sort pas par un temps qui la rend impossible, même demandée au pupitre.
- Le texte dit ce qui est mesuré (« Cabine n° 12 : jusqu'à 9° en travers, rafale de travers »).

Code : `moteur/scripts/physique_pannes.gd` (causes, grandeurs, seuils), `pannes_remontees.gd` (textes, gravité),
`exploitation_remontee.gd` (message, arrêt, reprise). Bancs : `banc_pannes_physique.gd`, `banc_pannes_funi.gd` ; contrôle
sans moteur : `tests/test_pannes_physique.py`.

## Balancement

| Cause | Ce que fait la simulation |
|---|---|
| Vent du moment | champ de rafales de la météo, traînée sur chaque caisse (déjà en place) |
| Rafale locale | rafale « 1 − cosinus » portée par le vent moyen, large de 45 m, pointe à 1,5 fois la rafale du relevé (ESTIMÉ), durée 1,2 fois la période de la cabine (ESTIMÉ) ; seulement si le relevé donne 10 m/s de rafales ou plus. Le souffle entendu et la neige soulevée la suivent |
| Passagers | 4 personnes assises en télécabine, 6 debout en 3S, 12 au téléphérique portent leur poids d'un bord à l'autre au rythme de la cabine ; leur poids décale son équilibre de quelques degrés, la résonance fait le reste. Nombre et course (0,30, 0,45 et 0,80 m) ESTIMÉS |
| Freinage | décélération du câble, comme avant |

Dans tous les cas c'est l'équation du pendule qui bouge la cabine ; aucune animation, aucun amortissement ajouté. Seuils :
0,15 rad (8,6°) en travers et 0,255 rad (14,6°) en long, soit les trois quarts (ESTIMÉ) des 0,20 et 0,34 rad du guide STRMTG
RM2 ; fin à la moitié du seuil (ESTIMÉ). Le jeu ne calcule le pendule que près de la vue : la surveillance porte sur ces
véhicules-là. Funitels, téléskis et funiculaires : sans objet.

## Fréquence

Une cause toutes les 30 minutes en moyenne (ESTIMÉ ; 15 auparavant), sur la seule ligne suivie, jamais deux fois la même
de suite, jamais une panne grave. Le poids de chacune dépend du moment : pas de chute sans skieurs, réseau plus fragile par
orage, neige ou grand vent, contacts de pylône plus fragiles par le vent et le givre.

## Audit des 63 pannes

61 existaient ; 27 annonçaient quelque chose qui n'avait pas lieu ou sortaient sans leur cause possible, 18 avaient un arrêt
ou un plafond réels mais aucune cause simulée. 2 ont été ajoutées : la simulation calculait la grandeur sans rien en dire.
« Tirage » : poids au hasard. Seuils entre parenthèses : seuil → retour. Températures, pressions, durées : ESTIMÉ.

| Panne | Cause | Condition | Mesure (seuil → retour) | Ce qu'on voit | Ce qu'on entend | La ligne | On repart quand | Tirage | Avant le 28/12 |
|---|---|---|---|---|---|---|---|---|---|
| Vent fort (`vent_fort`) | rafales au-dessus du seuil de ralentissement | rafales du relevé à la gare haute | anémomètre | petite vitesse tant que le vent dure | souffle du vent | 50 % de la vitesse | la mesure redescend | jamais | incohérente : tirée au sort par beau temps ; levée après 90 s même si le vent durait |
| Arrêt d'urgence actionné par un usager (`arret_usager`) | bouton d'arrêt appuyé par un joueur | bouton appuyé par un joueur | bouton | arrêt d'urgence d'une minute | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 51 s | jamais | réelle |
| Seuil d'arrêt du vent (`tempete`) | rafales au-dessus du seuil d'arrêt | rafales du relevé à la gare haute | anémomètre | arrêt tant que le vent dure | arrêt puis sonnerie de redémarrage | arrêt normal | la mesure redescend | jamais | incohérente : tirée au sort par beau temps ; levée après 150 s puis redite aussitôt |
| Coupure du réseau (`coupure_reseau`) | coupure du réseau | réseau ; plus probable par orage, neige ou grand vent | tension du réseau (85 → 95 %) | arrêt sur le frein, puis moteur de secours à 30 % | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 180 s, puis la mesure revient | 1,5 | réelle (événement ponctuel) |
| Défaut du variateur (`variateur`) | creux de tension du réseau | réseau ; idem | tension du réseau (85 → 95 %) | arrêt, réarmement | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 45 s, puis la mesure revient | 1,5 | effet général, cause absente |
| Surchauffe du réducteur (`surchauffe`) | refroidisseur d'huile arrêté | ligne en marche | température d'huile (95 → 88 °C) | 70 % de la vitesse : l'huile cesse de chauffer | — | 70 % de la vitesse | intervention 120 s, puis la mesure revient | 1,5 | incohérente : 95 °C annoncés, aucune température dans le jeu |
| Défaut du frein de service (`frein_service`) | fuite au circuit du frein de service | ligne en marche | pression du frein (80 → 95 %) | arrêt sur le frein de poulie | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 60 s, puis la mesure revient | 0,8 | effet général, cause absente |
| Boucle de sécurité de ligne (`secu_ligne`) | contact de pylône ouvert (givre, vibration) | vent ou givre : plus probable | contact de pylône | arrêt d'urgence, inspection | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 75 s | 1,5 | effet général, cause absente |
| Givre sur le câble (`givre`) | brouillard givrant ou neige par le gel | moins de 1 °C, et neige ou nuage humide | épaisseur de givre (4 → 1,5 mm) | 80 % de la vitesse (le givre lui-même n'est pas dessiné) | — | 80 % de la vitesse | intervention 120 s, puis la mesure revient | 1 | incohérente : sortait par grand beau |
| Course du contrepoids (`tension`) | fuite du vérin : le chariot de tension avance | ligne en marche | course du chariot (95 → 80 %) | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 60 s, puis la mesure revient | 0,8 | effet général, cause absente |
| Déraillement du câble (`sortie_cable`) | câble sorti de ses galets (pupitre seulement) | pupitre seulement | contact de pylône | arrêt d'urgence, évacuation (le câble sorti n'est pas dessiné) | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | effet général : le câble sorti n'est pas dessiné (toujours vrai) |
| Déraillement du chariot (`deraillement_tph`) | chariot sorti du porteur (pupitre seulement) | pupitre seulement | contact de chariot | arrêt d'urgence, évacuation (le chariot sorti n'est pas dessiné) | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | effet général : le chariot sorti n'est pas dessiné (toujours vrai) |
| Déraillement du câble (`sortie_cable_tk`) | câble sorti de ses galets (pupitre seulement) | pupitre seulement | contact de pylône | arrêt d'urgence, évacuation à ski (le câble sorti n'est pas dessiné) | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | effet général : le câble sorti n'est pas dessiné (toujours vrai) |
| Contrôle de pince (`pince`) | ressort de pince fatigué | véhicule en gare | contrôle de serrage | arrêt avant la sortie du véhicule nommé | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 45 s | 2 | effet général : véhicule non nommé |
| Défaut d'espacement (`espacement`) | capteur qui a manqué un passage | débrayables | comptage des véhicules | arrêt, comptage à refaire | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 1,5 | incohérente : « deux véhicules trop proches » alors qu'ils étaient bien espacés |
| Porte non verrouillée (`portes`) | contact de verrouillage de porte | véhicule en gare ; téléphérique : à quai | contact de porte | arrêt, départ refusé | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 2 | effet général : sortait aussi en pleine ligne au téléphérique |
| Chute à l'embarquement (`chute`) | un skieur tombe | des skieurs sur la ligne | agent | un skieur à terre au quai de départ ; arrêt jusqu'à ce qu'il soit relevé | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 25 s | 3 | incohérente : aucun skieur à terre |
| Sécurité de dépassement (`depassement`) | un skieur n'a pas débarqué à temps | des skieurs sur la ligne | contact après le quai | un skieur à terre après le quai ; arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 30 s | 1,5 | incohérente : aucun skieur |
| Enrouleur bloqué (`enrouleur`) | ressort d'enrouleur fatigué | téléski | agent | avis à l'agent, sans effet sur la marche | — | marche inchangée | intervention 60 s | 1,5 | incohérente : perche annoncée traînant au sol, invisible |
| Frein sur câble porteur (`frein_porteur`) | frein de chariot serré (pupitre seulement) | pupitre seulement | contact de frein | arrêt d'urgence, évacuation | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | réelle (événement ponctuel) |
| Pic de tension du câble (`f_tension`) | freinage ou à-coup : la voiture tire sur le câble élastique | freinage, à-coup | effort dans le câble élastique | la voiture oscille au bout de son câble ; avis | — | marche inchangée | la mesure redescend | jamais | incohérente : message sans à-coup |
| Capteur de porte (`f_porte`) | capteur de porte | à quai | capteur de porte | départ refusé tant que les portes n'ont pas été refermées | — | départ refusé | cycle ou agent, 40 s | 2 | réelle (événement ponctuel) |
| Surchauffe moteur (`f_thermique`) | ventilation du moteur arrêtée | en marche | température des bobinages (105 → 95 °C) | vitesse plafonnée : les bobinages refroidissent | — | 67 % de la vitesse | intervention 150 s, puis la mesure revient | 1,5 | incohérente : 105 °C annoncés, aucune température |
| Rail mouillé (`f_rail_mouille`) | suintement du tunnel | tunnel | hauteur d'eau (2 → 1 mm d'eau) | vitesse plafonnée | — | 50 % de la vitesse | intervention 120 s, puis la mesure revient | 1,5 | effet général, cause absente |
| Groupe moteur hors service (`f_moteur`) | un groupe moteur isolé | en marche | contrôle du groupe | vitesse plafonnée | — | 75 % de la vitesse | cycle ou agent, 40 s | 1 | réelle (événement ponctuel) |
| Perte des auxiliaires (`f_alim`) | perte du 400 V auxiliaire | réseau | tension auxiliaire (85 → 95 %) | arrêt d'urgence, frein à manque de courant | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 25 s, puis la mesure revient | 1 | effet général, cause absente |
| Frein de parking collé (`f_frein_parking`) | frein de parking collé | à quai | contact de frein | départ refusé | — | départ refusé | cycle ou agent, 40 s | 1 | réelle (événement ponctuel) |
| Rupture du câble tracteur (`f_rupture`) | rupture du tracteur (pupitre seulement) | pupitre seulement | contact de câble | arrêt d'urgence, évacuation | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | réelle (événement ponctuel) |
| Frein de service défaillant (`f_frein_service`) | perte du frein de service (pupitre seulement) | pupitre seulement | pression du frein | arrêt d'urgence, évacuation | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | réelle (événement ponctuel) |
| Eau dans le tunnel (`f_inondation`) | pompe de relevage arrêtée | tunnel | hauteur d'eau (30 → 10 mm d'eau) | vitesse plafonnée | — | 33 % de la vitesse | intervention 180 s, puis la mesure revient | 0,8 | effet général, cause absente |
| Perte des communications (`f_comms`) | radio du tunnel coupée | tunnel | radio | avis à l'agent, sans effet sur la marche | — | marche inchangée | intervention 90 s | 1 | réelle (événement ponctuel) |
| Aiguillage de l'évitement (`f_aiguillage`) | contact de position de l'évitement | évitement | contact de position | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 60 s | 1 | réelle (événement ponctuel) |
| Détection de fumée (`f_incendie`) | détecteur de fumée (pupitre seulement) | pupitre seulement | détecteur de fumée | arrêt d'urgence, évacuation (pas de fumée dessinée) | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | effet général : pas de fumée dessinée (toujours vrai) |
| Embrayage incorrect (`embrayage`) | capteur d'accouplement : pince mal posée | véhicule en gare | capteur d'accouplement | arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 50 s | 1,5 | effet général : véhicule non nommé |
| Câble mal placé en gare (`position_cable`) | capteur de position du câble en gare | gare | capteur de câble | arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 60 s | 1 | réelle (événement ponctuel) |
| Anticollision en gare (`anticollision`) | capteur de zone resté occupé | véhicule en gare | capteur de zone | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 35 s | 2 | incohérente : « le suivant allait le rattraper » : rien de tel |
| Pince mal refermée (`refermeture_pince`) | pince qui ne se referme pas assez à l'essai | véhicule en gare | essai de refermeture | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 40 s | 1 | effet général : véhicule non nommé |
| Entraînement des pneus (`pneus_lanceur`) | courroie du lanceur rompue | gare | contrôle des pneus | arrêt avant qu'un véhicule parte trop lentement | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 45 s | 1 | incohérente : « n'ont plus la vitesse du câble » : ils l'avaient |
| Survitesse (`survitesse`) | consigne du variateur qui dérive | en marche | vitesse du câble (110 → — %) | la ligne accélère vraiment, puis arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 60 s, puis la mesure revient | 0,6 | incohérente : la vitesse n'avait jamais dépassé la consigne ; aussi au téléphérique, où c'est impossible |
| Sécurité antidévirage (`devire`) | frein de service qui glisse, ligne chargée à l'arrêt | ligne arrêtée et chargée | vitesse du câble en arrière | la ligne recule vraiment, puis le frein de poulie la bloque | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 70 s, puis la mesure revient | 0,4 | incohérente : tirée en pleine marche ; aucun recul |
| Roulement de poulie chaud (`roulement_poulie`) | graissage insuffisant | en marche | température du roulement (80 → 70 °C) | moitié de la vitesse : le roulement refroidit | — | 50 % de la vitesse | intervention 150 s, puis la mesure revient | 0,8 | incohérente : aucune température |
| Pression d'huile basse (`pression_huile`) | pompe de graissage arrêtée | en marche | pression d'huile (0,8 → 1,5 bar) | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 50 s, puis la mesure revient | 0,8 | effet général, cause absente |
| Orage proche (`orage`) | orage dans le relevé météo (code 95 et plus) | orage au relevé météo | relevé météo | arrêt tant que l'orage dure | arrêt puis sonnerie de redémarrage | arrêt normal | la mesure redescend | jamais | incohérente : tirée au sort par beau temps |
| Bouton d'arrêt actionné (`bouton_arret`) | bouton d'arrêt appuyé en gare | gare | bouton | arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 20 s | 1,5 | réelle (événement ponctuel) |
| Portique de non-débarquement (`non_debarquement`) | passager resté assis après le quai (portique du sommet) | sommet d'un télésiège de crête | portique | arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 20 s | jamais | réelle |
| Chute au débarquement (`chute_debarquement`) | un skieur tombe | des skieurs sur la ligne | agent | un skieur à terre au quai d'arrivée ; arrêt jusqu'à ce qu'il soit relevé | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 3 | incohérente : aucun skieur à terre |
| Usager heurté par un siège (`choc_vehicule`) | un skieur resté sur le passage | des skieurs sur la ligne | agent | un skieur à terre au quai de départ ; arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 1 | incohérente : aucun skieur à terre |
| Skieur tombé sur la trace (`usager_hors_trace`) | un skieur lâche la perche | des skieurs sur la ligne | agent, caméra | un skieur à terre sur la trace ; arrêt jusqu'à ce qu'il soit parti | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 25 s | 2 | incohérente : aucun skieur à terre |
| Pince fixe qui glisse (`pince_fixe_glisse`) | pince fixe qui glisse sur le câble | pinces fixes | contrôle d'espacement | arrêt, resserrage | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 60 s | 0,6 | incohérente : écart annoncé, sièges inchangés |
| Magasin à perches bloqué (`magasin_perches`) | perche coincée au magasin | gare | contact du magasin | arrêt | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 1,5 | réelle (événement ponctuel) |
| Corde de perche usée (`corde_perche`) | corde de perche usée | téléski | agent | avis à l'agent, sans effet sur la marche | — | marche inchangée | intervention 60 s | 1 | réelle (événement ponctuel) |
| Portillon de quai ouvert (`detection_porte_quai`) | contact du portillon de quai | à quai | contact du portillon | départ refusé | arrêt puis sonnerie de redémarrage | arrêt normal | intervention 30 s | 1,5 | effet général : sortait en pleine ligne |
| Entrée en gare trop rapide (`vitesse_entree`) | consigne trop haute à l'approche du quai | approche du quai | vitesse contre vitesse permise (110 → — %) | la cabine arrive trop vite, puis arrêt d'urgence | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 60 s, puis la mesure revient | 0,6 | incohérente : la cabine n'arrivait jamais trop vite |
| Véhicule qui balance (`balancement`) | rafale de travers, freinage, ou passagers qui se balancent | vent de travers, freinage, passagers | angle réel du pendule, en travers et en long | la cabine nommée balance pour de vrai (équation du pendule) ; petite vitesse jusqu'au calme | souffle du vent | 40 % de la vitesse | la mesure redescend | 1,5 | incohérente : 90 s de petite vitesse ; aucune cabine ne bougeait |
| Galet de chariot abîmé (`fourreau_3s`) | galet de chariot abîmé | en marche | contrôle en gare | 80 % de la vitesse | — | 80 % de la vitesse | intervention 90 s | 0,8 | incohérente : claquement annoncé, inexistant |
| Mou de câble (`f_mou`) | freinage : la voiture qui monte rattrape son câble | freinage | effort dans le câble élastique | la voiture oscille au bout de son câble ; avis | — | marche inchangée | la mesure redescend | jamais | incohérente : message sans freinage |
| Fumée et désenfumage en panne (`f_desenfumage`) | détecteur de fumée, ventilation arrêtée (pupitre seulement) | pupitre seulement | détecteur de fumée | arrêt d'urgence, évacuation (pas de fumée dessinée) | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | évacuation, remise en service | jamais | effet général : pas de fumée dessinée (toujours vrai) |
| Éclairage du tunnel éteint (`f_eclairage`) | disjoncteur de l'éclairage | tunnel éclairé | disjoncteur | le tunnel est vraiment éteint ; vitesse plafonnée | — | 50 % de la vitesse | intervention 120 s | 1 | incohérente : le tunnel restait éclairé |
| Obstacle sur la voie (`f_obstacle`) | détecteur d'obstacle de la voie | voie | détecteur d'obstacle | arrêt d'urgence, inspection | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 70 s | 0,6 | incohérente : objet annoncé sur la voie, absent |
| Galet de voie bloqué (`f_galet_voie`) | galet de voie grippé | voie | ronde | vitesse plafonnée | — | 70 % de la vitesse | intervention 150 s | 1 | réelle (événement ponctuel) |
| Neige sur la voie (`f_neige_voie`) | neige qui tombe ou que le vent soulève | neige qui tombe ou soufflée | agent | vitesse plafonnée jusqu'au déneigement | — | 50 % de la vitesse | intervention 120 s | 1 | incohérente : sortait par grand beau |
| Câble qui ondule (`pompage`) | freinage brusque d'une ligne chargée | ligne lourde arrêtée fort | amplitude de l'onde | le câble ondule (onde des portées) ; avis jusqu'au calme | — | marche inchangée | la mesure redescend | jamais | manquait : jamais signalé |
| Freinage insuffisant (`decel_insuffisante`) | ligne lourde en descente que le frein de service retient mal | ligne chargée en descente | décélération mesurée | le frein de poulie prend le relais | sirène ou frein (sons d'arrêt existants) | arrêt d'urgence | intervention 40 s, puis la mesure revient | jamais | manquait : jamais signalé |

## Mesures (banc `banc_pannes_physique.gd`, 28/12/2026)

Chaque ligne : la cause posée, l'instant du message, la grandeur, ce que fait la ligne, le retour à la marche normale.

| Essai | 3S (Matterhorn Glacier Ride II) | Télécabine (Plan Joran) | Télésiège débrayable (Index) | Téléski (Floria) |
|---|---|---|---|---|
| Rien, beau temps | aucun message | aucun message | aucun message | aucun message |
| Passagers qui se balancent | message à 28 s ; 9,5° ; 7,5 → 3,0 m/s | message à 11 s ; 11,5° ; 6,0 → 2,4 m/s ; normal à 60 s | sans objet | sans objet |
| Rafale sous le seuil de vent | 5,7°, pas de message | 3,7°, pas de message | 2,8°, pas de message | sans objet |
| Arrêt d'urgence | 1,43 m/s² ; 17,5° en long, signalé | 1,42 m/s² ; 16,0° en long, signalé | 1,43 m/s² ; 20,8° en long, signalé | 1,50 m/s² |
| Survitesse | — | 110 % à 5,3 s, arrêt | 110 % à 3,6 s, arrêt | 110 % à 2,6 s, arrêt |
| Recul (antidévirage) | — | 0,30 m/s, 0,19 m | 0,25 m/s, 0,14 m | sans objet |
| Surchauffe | — | 95 °C à 41 s ; 6,0 → 4,2 m/s | 95 °C à 41 s ; 5,0 → 3,5 m/s | 95 °C à 41 s ; 2,9 → 2,0 m/s |
| Vent fort | — | 50 km/h à 14 s ; 6,0 → 3,0 m/s | 50 km/h à 14 s ; 5,0 → 2,5 m/s | 65 km/h à 14 s ; 2,9 → 1,45 m/s |
| Skieur à terre | sans objet | sans objet | arrêt, relevé à 25 s | arrêt, relevé à 25 s |
| Coût par image | 4,7 µs | 12,0 µs | 27,9 µs | 1,8 µs |

Téléphérique (Brévent) : 32 passagers, message à 19 s, 10,2° en travers, 12 → 4,8 m/s ; arrêt d'urgence 1,74 m/s², 11,5° en long,
sous le seuil, pas de message ; arrivée trop rapide : 110 % de la vitesse permise mesurés, arrêt d'urgence. Télésiège fixe
(Évettes) : recul de 0,12 m/s, urgence 1,45 m/s² et 19,8° en long, signalé.

Angle dessiné et angle annoncé (images du 28/12/2026, dix instants par appareil) : écart de 0,02° au plus sur la télécabine (Jardin Alpin 1), 0,03° sur le 3S et
0,04° sur le téléphérique (Plomb du Cantal) ; au téléphérique, la cabine va de −9,3° à +8,7° à l'écran quand le message dit 9°.

Sièges : la mesure en travers ne commence que 15 s après la gare (ESTIMÉ). Un skieur qui s'assoit au bord fait pencher le
siège de lui-même ; un télésiège fixe l'annonçait en « vent de travers » par beau temps.

### Vent de travers (essai « vent », sans carte graphique, à l'heure du poste)

Angle le plus grand mesuré près de la vue, en 60 s de rafales à large bande puis une rafale locale, cabines vides et chargées
confondues ; le message sort à 8,6°, jamais avant, et à 0,1 s près.

| Palier | Télécabine (Jardin Alpin 1) | 3S (Matterhorn Glacier Ride II) | Téléphérique (Plomb du Cantal) | Télésiège débrayable (Buron du Baguet) |
|---|---|---|---|---|
| Sous le ralentissement | 49 km/h : 4,9° | 77 km/h : 7,5° | 59 km/h : 4,5° | 49 km/h : 1,7° |
| Entre les deux seuils (ligne déjà à mi-vitesse) | 59 km/h : 7,2° | 90 km/h : **9,9°**, message | 70 km/h : 7,8° | 59 km/h : 3,0° |
| Juste sous l'arrêt | 66 km/h : 8,0° | 98 km/h : 6,8° | 77 km/h : 6,8° | 66 km/h : 3,1° |
| « Ignorer le vent », un quart au-dessus de l'arrêt | 86 km/h : **12,2°**, message | 126 km/h : **19,2°**, message | 99 km/h : **12,6°**, message | 86 km/h : **9,6°**, message |

La loi de vent ralentit donc, puis arrête la ligne, avant que la plupart des cabines n'atteignent 8,6°. Avec « ignorer le vent »
la cabine balance, le message sort et le dit, et la ligne garde sa vitesse. La rafale locale tombe au hasard dans le temps : un
palier plus fort peut donner un angle plus petit.


## Ce qui n'est pas simulé

- Le givre n'est pas dessiné sur le câble ; seule la vitesse baisse.
- Pannes graves (pupitre seulement) : le câble ou le chariot sorti de ses galets n'est pas dessiné, ni la fumée.
- L'âge de l'appareil ne change pas la fréquence des pannes.
- Températures, pressions et courses n'ont pas d'effet visible autre que le texte, le voyant et la vitesse.

## Sources

- STRMTG, guide technique RM2 v3 (12/07/2023), A3-7.2.1.4, A3-7.3.3 : 0,20 rad en travers, 0,34 rad en long ; A5-5.1.8 et
  D2-3.1.2 : survitesse, antidévirage (au plus 10 % de la vitesse nominale ; 5 % ici).
- STRMTG, guide technique RM1 v5 (12/07/2023) : A326 (survitesse à 110 %), A204 (décélération insuffisante : l'autre frein
  prend le relais), A601 (câble hors des galets), A603 (vent), décélération de 2,5 m/s² au plus, A.2.2.1 (vent qui fait
  balancer dangereusement : vider la ligne, au besoin en ralentissant).
- Règlement du Colorado 3 CCR 718-1 : survitesse, 10 % puis 15 %.
- Certification des avions CS 25.341 : forme « 1 − cosinus » d'une rafale isolée.
