# Fermeture de la station et rangement des véhicules

Dans le moteur (`rangement_*.gd`), active pour tous depuis la 0.2.38 ; `--sans-rangement` la retire. La fermeture automatique est
éteinte par défaut, et les garages pilotes ne sont pas dessinés. Données : `outils/rangement_vehicules.json` (380 lignes, 11 stations), refaites par
`outils/rangement_vehicules.py`. Phrases : `outils/piques_rangement.json`. Durées et seuils sans source : ESTIMÉ.

## 1. Ce que montrent les données

| Rangement | Lignes | En jeu |
|---|---|---|
| garage accolé (`accole`) | 154 | un aiguillage envoie chaque véhicule dans le bâtiment voisin |
| souterrain (`souterrain`) | 37 | pareil, par une rampe ou un ascenseur, sous la gare |
| une partie seulement (`mixte`) | 17 | le garage prend sa part, le reste reste en gare ou sur le câble |
| tassés dans le demi-tour (`contour`) | 5 | les véhicules se serrent sur le rail de gare |
| rien (`aucun`) | 167 | les véhicules passent la nuit sur le câble (7 de ces lignes sont à pinces fixes) |

- Sûr par reportage : 216 lignes. Bâtiment accolé assez grand : 15. ESTIMÉ par règle : 149, presque toutes des télésièges
  français dont le reportage ne parle d'aucun garage.
- **Tasser tout le monde dans le demi-tour ne marche presque jamais** : 83 lignes sur 373 tiendraient dans leurs deux gares
  avec le nombre de véhicules du jeu. Ce n'est donc pas une solution de repli pour les autres.
- Règle d'estimation, jugée sur les 180 lignes connues : 148 justes (82 %). « Toujours un garage » ferait 159 (88 %), mais
  les reportages parlent surtout des garages qui existent ; cette règle en mettrait un à 134 télésièges français dont le
  reportage n'en montre pas. Par cas : cabines 88/91, sièges hors de France 41/44, sièges à bulle 7/8, sièges français
  sans bulle 12/37. Bonne gare : 101/129.

## 2. États d'une ligne

Un état par **ligne entière** (tous ses tronçons), en plus de `marche / arrêt / urgence`, qui ne changent pas.

| État | Ce qui se passe | Passe au suivant quand |
|---|---|---|
| `ouverte` | service normal | heure de fermeture, ou bouton |
| `derniere_montee` | annonce, 2 min ESTIMÉ ; on embarque encore | délai écoulé |
| `se_vide` | portillons fermés, le câble tourne ; chaque véhicule vide qui arrive en gare est déjà rangé | plus aucun passager ni joueur en ligne |
| `range` | les derniers véhicules quittent le câble à leur tour | tous rangés, sauf un par gare d'extrémité |
| `arretee` | câble arrêté, lumières éteintes, portes des deux véhicules gardés ouvertes | bouton « rallumer » ou « sortir une cabine » |
| `sort_un` | seuls les deux véhicules gardés tournent | 5 min ESTIMÉ sans joueur à bord ni sur un quai → `range` |
| `remet` | les véhicules ressortent un par un | tous en ligne → `ouverte` |

- `aucun` : pas d'état `range`. La ligne se vide, puis s'arrête quand un véhicule est au quai du bas ; celui du haut est
  amené au quai par le rail de gare.
- `mixte` : `range` s'arrête quand la part du garage est pleine (`part`, `nombre`) ; le reste suit la règle de `aucun`.
- Rouvrir pendant `se_vide` ou `range` passe à `remet` ; fermer pendant `remet` repasse à `range`. Jamais d'attente forcée.
- Panne, arrêt d'urgence ou tempête : l'état est gelé tant que le câble est arrêté, puis reprend. Une panne qui dure ne
  laisse personne en ligne : c'est l'évacuation existante qui s'en charge.
- **Pleine vitesse** : le câble ne ralentit jamais pour ranger ni pour remettre en ligne (§ 3 bis).
- **Règle dure** : le câble ne s'arrête jamais pour fermeture avec quelqu'un en ligne.

## 3. Où vit un véhicule rangé

**Idée centrale : la place sur le câble continue de tourner sans son véhicule.** `_vehicules[i][1]` garde l'abscisse
théorique, toujours avancée. Un tableau `_au_garage[i]` vaut −1 (sur le câble) ou l'abscisse sur la voie de garage.

- Le véhicule *i* entre quand sa place passe à l'aiguillage, et ressort quand elle y repasse. La cadence est donc juste à
  la remise en ligne sans rien recaler, et le nombre de véhicules ne change jamais : ni perte, ni doublon.
- Modèle à suivre : le magasin des téléskis débrayables (`_au_magasin`, `_maj_magasin`), qui fait déjà cela pour les perches.
- Un tour de câble range tout (une moitié s'il y a un garage à chaque bout), compté dès la fin de l'embarquement. Tour médian : 11 min, le plus long : 30 min.
- Voie de garage : files parallèles dans l'emprise du bâtiment accolé (`batiment`) ; à défaut d'emprise, file droite derrière
  la gare, cachée. `souterrain` : rampe, puis files sous la gare. `contour` : le rail de gare, au pas serré (`par_gare`).
- Le garage n'est construit que si un joueur est à moins de 120 m, le seuil actuel des véhicules lointains.

**Noyau C++** : il avance déjà toutes les places, ce qui convient. Il lui faut un masque pour ne plus poser, peser ni donner
de corps aux véhicules rangés. Si le module n'a pas cette fonction (`has_method`), la ligne passe à la boucle GDScript tant
que `_au_garage` n'est pas vide ; c'est aussi le cas des versions web sans module.

## 3 bis. Rangés dans les voies de la gare

Le véhicule arrive à la vitesse de ligne, est débrayé et ralenti comme d'habitude, puis avance sur un entraînement séparé du
câble jusqu'à toucher celui de devant. Ce que disent les reportages :

| Moyen | Où |
|---|---|
| pneus débrayés un par un ou deux par deux (embrayage pneumatique, électrovannes) | Buron du Baguet 5302, Enversin 6418, Skyvall 7078, Vieux Moulin 6837, Eau d'Olle 7652 |
| zones de pneus à moteur séparé, cinq cabines gardées dans le lanceur | Espiaube 8398 |
| pneus levés et chaîne de traînage | Beauregard 9427, Côte du Bois 8253 |
| pneus du contour entraînés en marche arrière | Olympique 6752 |
| décyclage « à vitesse réduite » : seul contre-exemple trouvé, pas repris | Airelles 8721 |

- **Places = longueur de rail / encombrement**, sans la vitesse du câble : du bout du lanceur (2 m gardés pour la came
  d'embrayage, ESTIMÉ) au ralentisseur, où il reste la distance d'arrêt. Plus d'écart dans le demi-tour.
- **Mouvement** : vitesse du quai, départ et arrêt à 0,5 m/s² sur le quai, 1,5 m/s² au plus dans lanceur et ralentisseur
  (ESTIMÉ). La file finit de se placer même câble arrêté.
- **Quand** : dès que tous ceux qui sont encore à bord sont sûrs d'arriver à un quai ; les deux gares commencent ensemble.
  Un véhicule occupé n'est jamais rangé.
- **Remise en ligne** : la file recule de la longueur du lanceur (ESTIMÉ), puis chaque véhicule prend une place libre du câble,
  à l'intervalle d'exploitation.
- Si tout ne tient pas dans les gares, la file reste au quai et le surplus demeure sur le câble.

Durées mesurées (câble à pleine vitesse, depuis l'ordre de fermer, 2 min d'annonce comprises) et véhicules rangés :

| Ligne | Tour de câble | Avant | Après |
|---|---|---|---|
| Buron du Baguet, 64 sièges (62 en vrai) | 556 s | 438 s, 18 rangés sur 76 | 428 s, tous rangés, 32 par gare |
| Falaise, 57 sièges | 411 s | 734 s | 545 s, tous rangés |
| Matterhorn, 236 cabines, 5 tronçons | 2616 s | 1464 s | 1437 s, tous rangés ; la borne est le trajet du dernier passager |
| Perdrix de 1974 | 1770 s | 2748 s, 123 cabines | 1891 s, 111 cabines, toutes rangées |

Le débit du Buron est celui d'aujourd'hui, 2 500 p/h (reportage 5302 ; 3 000 possibles avec dix sièges de plus) : un siège
toutes les 8,64 s, `outils/remontees_actuelles.json`. Les paquets du Lioran faits avant le 29/12/2026 en mettent encore 76 : à ce
nombre, tout ne tient pas dans les gares, et 22 seulement sont rangés.

## 4. Cas particuliers

- **Tronçons consécutifs** : la ligne ferme en bloc, et le calcul n'y voit qu'une boucle, du quai du bas à celui du haut. `ou`
  donne le garage de chaque tronçon ; un garage de gare intermédiaire sert le haut du tronçon du bas et le bas du tronçon du
  haut, par deux aiguillages (montée et descente). Un tronçon sans garage envoie ses véhicules au voisin s'ils le traversent
  (`continu`). Une ligne où un siège sur deux seulement passe à l'autre suit la règle de `aucun`.
- **Va-et-vient** (téléphériques, funitels en navette) : rien à ranger. Dernier voyage, une cabine à quai en bas et l'autre en
  haut, portes ouvertes. « Sortir une cabine » lance un voyage.
- **Marche pulsée, pinces fixes, téléskis** : se vident, puis s'arrêtent ; pas de garage.
- **Funiculaire et trains** : ils suivent leur horaire ; la fermeture de station ne les coupe pas.
- **Treuils de dameuse** : autorisés sous une ligne seulement à l'état `arretee` ; la rallumer avertit d'abord.

## 5. Station entière

- Bouton FERMETURE du skieur (`panneau_rangement.gd`) : « Fermer la station », « Tout rallumer », et pour la remontée la plus
  proche « Rallumer cette remontée », « Sortir une cabine », « Fermer cette remontée ». Les trois derniers sont aussi au pupitre.
- « Fermer chaque soir à 16 h 45 » : réglage du joueur, éteint par défaut, heure réglable de 15 h à 22 h (− et +). Elle
  ferme quand l'heure du jeu PASSE l'heure choisie (préavis dix minutes avant), jamais à l'activation du réglage ni à
  l'entrée dans le jeu ; à plusieurs, seul le réglage de l'hôte compte. Essais : `banc_fermeture_auto.gd`.
- Pupitre du programme PC : clé `rangement` de la télémesure (`rangement_station.gd`, `telemesure`), commande `rangement`
  (`ordre_pc`), menu FERMETURE côté PC. Un programme PC d'avant ignore la clé.
- Chaîne de tronçons au retour du joueur : les tronçons se construisent l'un après l'autre. D'ici là, une chaîne fermée ne
  montre que ses véhicules à quai ; rallumée, elle tourne à vide et les fait sortir quand tout est construit (`_attend`,
  180 s au plus, puis elle s'arrête ou repart simplement). Une ligne cuite (vue de loin) fermée ne bouge plus.
- Ordre : les lignes du haut d'abord, par altitude d'arrivée décroissante, celles qui ramènent au village en dernier. Une ligne
  attend que celles qui déposent les skieurs plus haut qu'elle soient vides.
- Skieurs du décor (`skieurs_pistes.gd`, `OccupationRemontees.accueille`) : dès l'ordre, dernière montée comprise, plus personne
  ne vient ni ne monte. La file et ceux qui arrivaient repartent vers une piste proche ou s'éloignent, ceux qui descendent
  contournent la gare, et la file revient de 22 m ESTIMÉ à la réouverture. Le joueur, lui, a encore les deux minutes.
- Retour près d'une ligne fermée : ses véhicules vont à leur place rangée avant d'être montrés (`_en_route`).
- L'heure de fermeture vient de la station (`fermeture` de `station.json`), sinon 16 h 45 comme aujourd'hui.
- Un joueur encore en haut est prévenu ; il peut toujours appeler une cabine depuis la gare du haut.

## 6. Joueur dans un véhicule qu'on range

1. À l'arrivée en gare, porte ouverte, message « terminus » et pique. Le véhicule attend 20 s ESTIMÉ.
2. S'il reste, il part au garage avec le véhicule (piques selon le type). Pas d'écran noir : il voit le garage.
3. « Descendre » marche toujours, y compris au garage : il est posé dans l'allée, jamais entre deux véhicules.
4. Sortie à pied par une porte de service vers le quai (escalier au souterrain). Elle n'est jamais verrouillée.
5. Un véhicule qui avance s'arrête à 1,5 m ESTIMÉ d'un joueur à pied ; la file attend. Rien n'écrase ni n'enferme.
6. « Me faire ressortir » remet son véhicule en ligne (`sort_un`).
7. Partie quittée au garage : on reprend sur le quai.

Sur un siège, on descend à l'arrivée comme d'habitude ; celui qui refuse suit la même liste.

## 7. À plusieurs, sauvegarde, anciens paquets

- **Réseau** : le pilote de la ligne publie une entrée de plus, `<ligne>_rangement` = [état, instant commun du début, numéro du
  premier véhicule rangé, véhicules gardés]. Chacun en déduit la même suite, puisque les places sont déjà calées. Modèle :
  `_pannes`, entrée à part que les anciennes versions ignorent. Chez elles, la ligne tourne ou s'arrête, sans rangement.
- L'hôte ferme la station ; n'importe qui rallume une ligne. Un joueur en ligne, où qu'il soit, retient l'état `se_vide`.
- Arrivée en cours de rangement : l'état et l'instant suffisent à poser chaque véhicule directement.
- Essai à trois jeux ensemble (l'hôte ferme, un joueur rallume, un troisième rejoint) : `outils/banc_rangement_reseau.py --trois`.
- **Sauvegarde** : seulement l'état de chaque ligne. Un état de passage reprend à son état final.
- **Paquets de station** : clé facultative `rangement` {type, ou, part, nombre, repartition, contour} de la remontée, dans `moteur/livrees.json`
  (`outils/rangement_vehicules.py poser RELEVE`) ; dans le jeu, table RANGEMENT. Absente : comportement de `aucun`, jamais
  d'erreur. Pas dans REGLAGES : une version d'avant refuse cette table en entier au premier champ inconnu, alors qu'elle
  ignore une table ou une clé de `livrees.json` qu'elle ne connaît pas.

## 8. Coût

- Station fermée : lignes arrêtées, donc moins de calcul qu'aujourd'hui. À l'arrêt, plus de mise à jour par image.
- Pendant le rangement : une comparaison par véhicule et par image, plus la boucle GDScript si le masque manque.
- Garage : dessiné de près seulement, véhicules en un lot. Objectif : aucun écart mesurable de temps d'image hors d'une gare.

## 9. Bancs à écrire

| Banc | Vérifie |
|---|---|
| `bench_rangement_compte` | chaque type : même nombre avant, pendant, après ; aucun chevauchement |
| `bench_rangement_cadence` | après `remet`, espacement retrouvé à 1 % |
| `bench_rangement_passager` | jamais d'arrêt avec quelqu'un en ligne ; joueur qui refuse de descendre |
| `bench_rangement_sortie` | sortie à pied de chaque garage construit, accolé et souterrain |
| `bench_rangement_incident` | panne, urgence, tempête, réouverture au milieu du rangement |
| `bench_rangement_nuit` | `sort_un` depuis le bas et le haut, retour au garage seul |
| `bench_rangement_reseau` | deux joueurs, un arrivant en cours, une ancienne version |
| `bench_rangement_noyau` | mêmes places avec et sans module C++ |
| `bench_rangement_ancien_paquet` | paquet sans la clé, et clé lue par un ancien moteur |
| `bench_fermeture_station` | ordre haut → bas, personne en haut, temps d'image |

## 10. Étapes livrables

1. **Fermer sans ranger** : états, portillons, vidage, arrêt avec un véhicule à chaque quai, boutons par ligne, sauvegarde.
2. **Station entière** : ordre, heure, « tout rallumer », « sortir une cabine » (sur une ligne `aucun`, le câble tourne avec tous
   ses véhicules), piques de nuit.
3. **Garage accolé** : `_au_garage`, voie, masque du noyau, joueur au garage. À faire d'abord sur une seule ligne.
4. **Souterrain, contour, mixte**, puis tronçons consécutifs.
5. **Réseau** (dès l'étape 1 pour l'état, ici pour le rangement) et données dans les paquets.

## 11. Choix à trancher

| Question | Conseil |
|---|---|
| Lignes sans garage connu (167) | laisser les véhicules sur le câble, comme en vrai ; ne pas inventer de garage |
| Durée du rangement | vraie durée si un joueur est à moins de 300 m d'une gare ; sinon, état final d'un coup |
| Fermeture à l'heure | automatique, avec un réglage pour la couper |
| À plusieurs | l'hôte ferme la station, tout le monde peut rallumer une ligne |
| « Sortir une cabine » | les deux véhicules gardés à quai partent, un de chaque bout |
| Remontée oubliée allumée la nuit | une pique après 10 min, pas d'arrêt automatique |

## 12. Données à revoir

- 17 lignes dont le reportage annonce un garage que l'emprise ne montre pas, ou trop petit : `rangement_vehicules.py bilan`.
  Le reportage l'emporte ; la forme du bâtiment est à reprendre avant de construire ce garage.
- Nombre de véhicules du jeu contre reportage : 85 lignes sur 99 à 20 % près.
- Perdrix de 1974 : garage du bas pour environ 70 cabines, du haut pour environ 30, 7 laissées dans le contour du bas.
  Le jeu en a 111, gares comprises (tableau d'exploitation d'époque) : 30 en haut plus une à quai, 7 au contour du bas, les
  73 autres au garage du bas (`repartition` [70, 30] : le haut est plafonné, le bas prend le reste).
