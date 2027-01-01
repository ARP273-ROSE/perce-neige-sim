# Journal des versions — Perce-Neige Simulator

Historique détaillé, version par version, du plus récent au plus ancien.
Chaque entrée dit ce qui a changé, pourquoi (souvent un retour d'essai),
et comment ça a été vérifié. Le README ne garde que la présentation du
projet ; les versions antérieures à la 1.12 sont résumées dans le manuel.

## 1.94.1 — 1er janvier 2027

- **Logos** : ceux de Tignes, de Val d'Isère et de la STGM, redessinés, sont posés sur les cabines, les sièges et les gares
  du domaine, comme en vrai.
- **Jeu à plusieurs** : pendant la mise en vitesse, le Funival et les téléphériques roulent à la même vitesse chez tous les
  joueurs (il y avait jusqu'à 1,1 m/s et près de 1 m d'écart au Funival).
- **Pupitre** : plus d'erreur quand on lit la puissance d'une remontée pas encore construite.

## 1.94.0 — 1er janvier 2027

- **Même moteur que Cimes 0.2.42**.
- **Jeu à plusieurs** : sur une remontée, la main va à celui qui a touché le pupitre en dernier (elle pouvait être refusée
  pendant une minute). Chaque joueur règle l'heure et la météo de tout le salon. La dameuse qu'un joueur vient de
  quitter et le câble de son treuil restent visibles chez les autres.
- **Arrêt d'urgence d'une remontée** : plus rien ne la relance toute seule, ni AUTO ni une panne levée. Il faut réarmer
  puis démarrer, ou dépanner.
- **Remontée fermée** : le câble peut tourner à vide (panneau de fermeture de la vue 3D), sauf sur les va-et-vient.
- **Puissance** : calculée véhicule par véhicule, avec les passagers à bord, la pente, les frottements et les
  accélérations ; l'aiguille ne saute plus.
- **Affichage** : pente sous soi dans le bandeau de la vue 3D ; vent et rafales en km/h aux pupitres des remontées.
- **Sons** : le klaxon du Funival s'arrête ; les portes du Perce-Neige ne s'entendent plus loin de la rame.
- **Dameuse** : sur la carte, la flèche suit la machine.
- **Neige** : autour des gares, le terrain remodelé a la même neige que les pistes.

Contrôles : 120 bancs 3D sur 121 réussis du premier coup ; celui des charges mesurait la puissance à l'ancienne
manière, il est corrigé. Deux bancs restent instables d'un essai à l'autre : le jeu à plusieurs (position de l'autre skieur)
et les charges (un skieur du décor trop loin).

## 1.93.0 — 31 décembre 2026

- **Même moteur que Cimes 0.2.39**.
- **AUTO** : pendant l'exploitation automatique, seuls les boutons d'arrêt (arrêt électrique, frein, urgence) coupent
  AUTO et rendent la main. Les autres commandes disent pourquoi elles n'agissent pas, au lieu de rester muettes.
- **Pause** : la vue 3D n'ouvre plus la carte, ne change plus de vue et ne chausse plus les skis toute seule ; les
  commandes des remontées passent aussi pendant la pause.
- **Pupitre** : boutons au repos bien visibles, textes entiers. PANNE, portes hors quai et entraînement de secours
  disent pourquoi ils ne répondent pas.
- **Fermeture** : plus personne ne monte dès l'ordre, une banderole « FERMÉ » barre chaque entrée, et les cabines
  roulent sur leur rail jusqu'au garage (elles disparaissaient à l'aiguillage). À Tovière, la gare sous la terrasse
  et son garage sont construits.
- **Téléskis** : file d'attente et départ refaits, câble posé sur les roues des pylônes, bouton d'arrêt utilisable
  en haut.
- **Vent et neige** : banderoles, filets, girouettes et anémomètres suivent le vent du lieu ; la neige n'entre plus dans
  les bâtiments fermés.
- **Montagne** : dameuses garées le jour au pied des remontées, cris de chocards, plus d'arbre sur les voies, les toits
  et les routes.
- **Télésièges** : le garde-corps du siège goutte est à sa place ; Tommeuses a sa gare du haut à la bonne altitude.
- **Langue** : l'affichage de la vue 3D suit la langue du programme, ou celle du navigateur sur la page web.
- **Corrigé dans le moteur commun** : à pied au bas de l'escalier d'une gare de téléski, on n'est plus mis de force dans
  la file ; huit dameuses garées sur ou contre une descente enregistrée sont déplacées ; on ne tombe plus par
  l'ouverture des cabines de Tovière.
- **Vérifié** : 120 bancs 3D (114 du premier coup ; trois défauts du jeu corrigés, un banc adapté, deux repassés seuls),
  dont un reste instable : un skieur du décor parfois un peu au-delà de la distance prévue (2 passages réussis sur 5).
  Fermeture et réouverture des télécabines de Solaise et de Tovière, essai d'AUTO, des arrêts et de la pause avec la vraie
  vue 3D (sans affichage), 243 scripts et 29 modèles chargés, fils 67/67, empreinte du Funival inchangée, 7 chemins de
  nuanceurs ; tests Python 334 réussis et 1 ignoré, sur 335 ; test de confidentialité.

## 1.92.10 — 29 décembre 2026

- **Même moteur que Cimes 0.2.38** (les 0.2.36 et 0.2.37 sont comprises).
- **Fermer une remontée ou toute la station** : bouton FERMETURE au pupitre, et boutons dans la 3D. Les skieurs partent,
  la ligne se vide, les cabines et les sièges qui ont un garage s'y rangent un à un, puis le câble s'arrête. On peut
  rallumer, ou sortir une seule cabine la nuit. Rien ne ferme tout seul : la fermeture automatique du soir est au choix.
- **Pannes** : la cause d'abord (rafale, passagers, freinage, chauffe), la panne ensuite ; la cabine balance vraiment.
- **Démarrage** : chaque type de remontée a son accélération.
- **Villages** : bâtiments relevés (volumes et toits d'après le LiDAR), routes d'hiver, lampadaires, églises et
  chapelles éclairées la nuit.
- **Haute montagne** : nouveaux itinéraires, au tracé estimé (leur nom le dit).
- **Chargement** : écran d'attente redessiné ; quitter pendant le chargement ne fige plus le jeu.
- **Télésiège qui poussait le skieur** : pris juste après une autre remontée, le siège l'assoit.
- **Départ du jeu à ski** : dehors, sur la neige, face à la gare.
- **Corrigé** : sols qui clignotaient dans les gares, pinces sans cabine au sol, arbres dans le passage des câbles ;
  plantage à la fermeture contourné.
- **Rapports d'incident** : un vrai plantage n'est plus passé sous silence, une mise en veille n'est plus prise pour un
  gel, les rapports en attente partent au lieu d'être effacés, et ils repassent par l'anonymat avant l'envoi.
- **Menus et listes** : la police du programme ne change plus avec le thème de Windows (pas essayé sur un vrai Windows).
- **Vérifié** : 120 bancs 3D (119 du premier coup ; celui des pannes en réseau, tiré au hasard sans regarder la météo,
  corrigé puis passé six fois), fermeture et réouverture complètes des télécabines des Boisses et de Solaise, 220 scripts et
  29 modèles chargés, fils 67/67, empreinte du Funival inchangée, 7 chemins de nuanceurs ; tests Python 301 réussis et
  1 ignoré (sortie audio absente), sur 302 ; test de confidentialité.

## 1.92.9 — 28 décembre 2026

- **Mise à jour** : quand la vérification échoue, le programme dit « Impossible de vérifier… », avec la raison et un
  bouton vers la page de téléchargement ; il annonçait avant « dernière version… ou GitHub est injoignable ».
- **Certificats** : depuis le 26 décembre, le certificat de GitHub passe par une racine dont certains Windows gardent
  une copie périmée. Les certificats périmés du système sont écartés avant la connexion ; les racines de secours
  livrées depuis octobre restent en place. La vérification n'est jamais désactivée.
- **Documents PDF** : leur téléchargement profite aussi des racines de secours.
- Moteur 3D inchangé (Cimes 0.2.32).
- **Vérifié** : panne reproduite avec l'ancien certificat périmé dans un magasin simulé sous Linux (pas sur un vrai
  Windows) ; certificat autosigné toujours refusé ; tests Python 258 réussis et 1 ignoré (sortie audio absente), sur
  259 ; test de confidentialité.

## 1.92.8 — 27 décembre 2026

- **Même moteur que Cimes 0.2.32** (la 0.2.31 est comprise).
- **Panneaux ronds de piste** : retour au panneau d'origine (disque simple, nom en arc, numéro de balise au centre,
  décroissant vers le bas) ; un nom sur deux lignes ne mord plus sur le numéro.
- **Vent** : remontées, manches à air, banderoles, arbres et skieurs prennent le même vent ; prise au vent propre à
  chaque véhicule ; réglage « ignorer le vent » ; neige soufflée au ras du sol et sur les arêtes ; vent de tempête
  en deux bandes sonores.
- **Dameuse** : vitres transparentes de dehors, sièges, commandes et conducteur au poste.
- **Nuit** : les structures reçoivent la même lumière que le relief ; une cabine ou une gare n'éclaire plus que son
  abri.
- **Téléskis** : les perches ne sautent plus en ligne ni au loin.
- **Chargement avec le décor haute définition** : environ moitié moins long et plusieurs Go de moins en mémoire ;
  l'écran d'attente avance.
- **Pistes** : piste fermée liée à l'état du jeu, bords de crête, banderoles, panneau lumineux du plan des pistes.
- **Villages** : toits, façades, teintes par lieu, fenêtres éclairées le soir, églises.
- **Câbles** dessinés par morceaux de 600 m, visibles dès la gare ; sons du bon côté du câble dans les courbes.
- **Sons** : boucles du Panoramic refaites à vitesse constante, deux nouvelles prises de glisse ; prises réelles de
  trains et annonce de bord venues avec le moteur commun, crédits dans le README.
- **Vérifié** : 116 bancs 3D (réseau et fils rejoués seuls ; le banc de nuit, en échec depuis longtemps, passe),
  192 scripts et 29 modèles chargés, fils 67/67, empreinte du Funival inchangée, 7 chemins de nuanceurs ; tests
  Python 252 réussis et 1 ignoré (sortie audio absente), sur 253 ; test de confidentialité.

## 1.92.7 — 25 décembre 2026

- **Même moteur que Cimes 0.2.30.**
- **Télécabines** : quais relevés à 60 cm aux gares des télécabines débrayables modernes (les cabines de 6 places
  et moins gardent leur quai bas) ; intérieur des cabines récentes de 8 et 10 places d'après photos ; aux gares
  intermédiaires, on monte du côté de la cabine qui part dans le bon sens.
- **Téléskis à perches débrayables** : guide du bas et potence à chaînes, perches qui se redressent au magasin,
  panneaux du départ sur le tube de guidage.
- **Sons** : vent à rafales qui suit la météo à l'altitude du skieur ; glisse sur neige en grains l'après-midi.
- **Gares** : sols qui ne clignotent plus ; dalles de quai des téléphériques au-dessus du sol affiché.
- **Remontées en plusieurs versions**, au choix du joueur, quand une ligne a connu plusieurs appareils.
- **Météo** relevée au bas, au milieu et au sommet du domaine.
- **README** : crédit des sons de train à crémaillère, venus avec le moteur commun.
- **Vérifié** : 116 bancs 3D (relief et fils rejoués seuls), 178 scripts et 29 modèles chargés, fils 67/67,
  empreinte du Funival inchangée ; tests Python 252 réussis et 1 ignoré (sortie audio absente), sur 253 ; test de
  confidentialité.

## 1.92.6 — 24 décembre 2026

- **Même moteur que Cimes 0.2.29.**
- **Chalet d'opérateur contemporain** pour les remontées construites depuis 2005 : bardage clair, toit plat, grandes
  vitres ; il remplace aussi le grand chalet aux deux gares des télécabines récentes.
- **Profil de la ligne** au pupitre : même échelle en longueur et en altitude, les pentes y sont vraies.
- **Fiches des remontées** générées de la même façon pour tous les domaines.
- **Tests Python réparés** : depuis le 1er décembre, la fenêtre du poste arme en se fermant un filet de sortie qui
  tue le processus 4 s plus tard ; dans la suite de tests, il arrêtait pytest au milieu, avec le code 0 et sans
  résumé. Une partie des tests ne tournait donc pas, et les « tests Python » annoncés de la 1.85.2 à la 1.92.5
  étaient faux. Les minuteurs sont maintenant annulés après chaque test, et l'horloge figée par certains modules
  est rétablie à leur fin.
- **Vérifié** : 116 bancs 3D, 172 scripts et 29 modèles chargés, fils 67/67, empreinte du Funival inchangée ;
  tests Python 252 réussis et 1 ignoré (sortie audio absente), sur 253, comptés test par test ; test de
  confidentialité.

## 1.92.5 — 23 décembre 2026

- **Même moteur que Cimes 0.2.28.**
- **Aide dans le jeu** : bouton AIDE, avec ses rubriques en français et en anglais ; infobulles complétées.
- **Pause** : la pause par P se lève de nouveau, et P à ski ne fige plus le jeu ; V agit aussi dans la dameuse
  des stations sans funiculaire.
- **Roues de demi-tour** d'après photos : roue rouge ajourée à dix fenêtres sur les télésièges et télécabines,
  roue à rayons plats en V sur les téléskis débrayables, roue galvanisée à huit rayons sur les téléskis à
  enrouleurs.
- **Télécabines** : vantaux des cabines rondes qui s'écartent de la caisse ; pince des œufs avec ses leviers et la
  rampe de gare qui les soulève ; deux rampes de portes articulées par gare.
- **Téléphérique** : câble tracteur en chaînette depuis le milieu du chariot.
- **Téléskis** : corde de la perche des enrouleurs jusqu'à la poignée ; pylônes de Raffort et des Contrebandiers
  replacés.
- **Sons** : chocs des galets calés sur le passage des pylônes ; son réel du téléski à enrouleurs ; plus de son de
  synthèse au croisement des téléphériques.
- **Jeu à plusieurs** : le relais limite les créations de salon par adresse, coupe un client qui ne lit plus, et
  sépare les salons par station.
- **Rapports d'erreurs** : plus de gel de l'interface en lisant le nom du processeur sous Windows ; une exception
  que Windows rattrape ou un glisser-déposer ne sont plus pris pour un plantage ou un gel ; la version Web ne
  signale plus les coupures de réseau comme des plantages.
- **Vérifié** : 116 bancs 3D (dont les commandes en réseau, rejouées au calme), 172 scripts et 29 modèles chargés,
  fils 67/67, empreinte du Funival inchangée, test de confidentialité (tests Python interrompus en
  cours de route sans le dire : voir 1.92.6).

## 1.92.4 — 22 décembre 2026

- **Moteur de Cimes 0.2.27** (les 0.2.25 et 0.2.26 sont comprises).
- **Poste du Perce-Neige** : le bouton ARRÊT du pupitre coupe de nouveau la consigne (il remettait seulement le
  zoom de la coupe à 1) ; bouton « SERVICE [X] » au lieu de « EXPLOIT. [X] », comme dans la 3D.
- **Téléskis** : gares de départ et de retour refaites d'après photos, pylônes à caisson effilé, pylônes de virage,
  traction calculée, tracé qui suit les virages ; la perche atteint toujours le skieur tiré, et la trace damée tient
  compte de tous les pylônes.
- **Arrêt d'urgence en haut des téléskis** : un bouton (touche E ou STOP) arrête la ligne une minute, aussi pour les
  autres joueurs d'un salon.
- **Sons** : vrais sons des télécabines modernes, du 3S, des télésièges à tapis, des téléphériques (dont la Grande
  Motte) et du ski (glisse, virage, dérapage, chasse-neige, freinage).
- **Dameuse** : passagers à bord et échange du volant ; canons et perches à neige ; altitude affichée.
- **Remontées** : sortie de gare horizontale, pylônes de télécabine à passerelle, télécabine 10 places, siège fixe à
  grand arceau, tapis d'embarquement des télésièges fixes ; Bollin et Fresse s'échangent leurs sièges sans heurt.
- **Skieurs assis** sur tous les sièges et sortie de cabine à quai ; éclairage de nuit dans les véhicules.
- **Signalétique** : plaques sur les pylônes et aux gares, panneau de forte pente, matelas de protection.
- **Vitesses des remontées** d'après la fiche de l'appareil en service ; télécabine œuf au complet, sièges selon le
  constructeur et l'époque, câble porteur des téléphériques sans cassure, plus d'obstacle invisible dans les gares.
- **Documentation** : manuel du joueur refait (français et anglais, 38 pages : domaine skiable, remontées, dameuse,
  jeu à plusieurs, heure et météo, décor HD, version Web ; touches relevées dans le code) ; README avec cinq
  captures d'écran, touches corrigées et touches de la dameuse.
- **Vérifié** : 116 bancs 3D, 171 scripts et 29 modèles chargés, sons privés chargés, nuanceurs sur les 7 chemins
  de rendu, tests Python, test de confidentialité.

## 1.92.3 — 19 décembre 2026

- **Même moteur que Cimes 0.2.24.**
- **Télécabine œuf** : coques avant et arrière qui pivotent pour s'ouvrir.
- **Midi** : galets du chariot dessinés par le moteur, qui tournent à la vitesse réelle du câble.
- **Gares et pylônes** : batteries de galets des nez de gare et pylônes coudés recalés sur la ligne.
- **Carte** : elle couvre aussi les arrêts de train voisins.
- **Vérifié** : 116 bancs 3D, 150 scripts et 28 modèles chargés, tests Python, test de confidentialité.

## 1.92.2 — 19 décembre 2026

- **Même moteur que Cimes 0.2.22.**
- **Pinces débrayables** : suspente sous le bras du galet de guidage, ressorts recentrés, ressorts en hélice même
  dans la version légère.
- **Sièges goutte 2 et 3 places** : suspente du côté de l'oreille de la pince.
- **3S** : galets du chariot redessinés, qui tournent à la vitesse du câble.
- **PWA** : versions légères plus fidèles des cabines et chariots du 3S et du Midi.
- **Vérifié** : 116 bancs 3D, 150 scripts et 28 modèles chargés, tests Python, test de confidentialité.

## 1.92.1 — 19 décembre 2026

- **Même moteur que Cimes 0.2.21.**
- **Portes** : celles du 3S ferment bord contre bord (il restait 43 cm de jour) ; vantaux du Midi mobiles, inscriptions
  comprises.
- **Télésièges** : garde-corps à l'échelle du siège, barre en trop retirée du siège 4 places, siège goutte 2 places
  resserré ; tête des pylônes à 15 cm au-dessus du câble.
- **Galets ronds** sur les pinces et le chariot du 3S.
- **Dameuse pilotée** : jusqu'à 40 km/h, arrêt la nuit, une pente raide n'est plus prise pour un obstacle, et de
  nouvelles piques quand on heurte un arbre, un chalet ou une autre dameuse.
- **Vérifié** : 116 bancs 3D, 150 scripts et 28 modèles chargés, tests Python, test de confidentialité.

## 1.92.0 — 17 décembre 2026

- **Même moteur que Cimes** : le simulateur tourne désormais sur le moteur commun de Cimes (0.2.20), recopié à
  l'identique. La station de Tignes / Val d'Isère est la même dans les deux programmes.
- **Véhicules et remontées en vrais modèles 3D** : cabines du 3S, du Midi, Omega V, œuf et 8/10 places, sièges goutte
  2 et 3 places et 4 places avec leurs garde-corps, suspentes, pinces débrayables et fixes pièce par pièce, chariots du
  3S et du Midi, pylônes de télésiège et de télécabine, dameuse articulée. Tous à leurs vraies dimensions (porte
  de 1,50 m pour le 3S, de 0,90 m pour l'Omega V). La version PC prend les modèles complets, la PWA les légers.
- **Câbles et balancement** : câble élastique sur toutes les remontées, onde le long du câble, freinage selon la
  charge, balancement amorti avec la résistance de l'air, secousse de la pince débrayable à l'entrée et à la sortie
  des gares.
- **Gares** : portes, garde-corps et bulles commandés depuis la gare ; « Aller à » vous dépose sur le quai, à côté du
  terrassement des gares voisines.
- **Téléskis** : perches qui pendent selon la vraie verticale, prise progressive et rail de lâcher en gare amont.
- **Funival** : on ne peut plus sortir de la caisse en marchant pendant le trajet ; la rame ne dépend plus de la
  charge de la machine (attente de correspondance comptée en temps de jeu).
- **Pistes** : itinéraires balisés (jaune à bords en tirets) et voies de haute montagne (flèche orange), sans
  dameuses ni skieurs simulés.
- **Chargement plus rapide sur PC** : relief fin et décor construits sur plusieurs cœurs.
- **Sons** : enregistrements de la ligne du Gornergrat (commande privée, utilisés avec autorisation).
- **Vérifié** : 116 bancs 3D (dont galets du 3S à 8 mm du câble porteur, roues des pylônes, Funival sous charge),
  150 scripts et 28 modèles chargés, tests Python, test de confidentialité.

## 1.91.0 — 15 décembre 2026

- **Plantages possibles au chargement, sur PC** (repris de l'audit de Cimes, même moteur) : la construction des
  remontées tourne sur plusieurs cœurs, et des données communes y étaient écrites sans protection. L'une d'elles a fait
  planter Cimes (« double free », 5 chargements sur 30). Toutes sont maintenant protégées, et le module C++ ne garde
  plus d'adresse d'objet d'une image à l'autre.
- **Animaux** (retour d'utilisateur : « les marmottes sont invisibles même en bonne saison, le dahu aussi ») :
  marmottes plus nombreuses et plus proches, qui se dressent à votre approche et sifflent (enregistrement réel), ne
  rentrant au terrier qu'à 9 m ; chamois plus près ; dahu bien plus fréquent ; nouveaux bouquetins, qui ne fuient pas
  et vous regardent passer ; pattes, sabots et pelage plus détaillés.
- **Animaux en couleur sur la PWA** : en rendu OpenGL (PWA, certains PC), ils sortaient tout noirs.
- **Vérifié** : nouveau banc des 67 remontées construites sur plusieurs cœurs, 5 chargements sans erreur ; captures
  de chaque espèce ; 37 fichiers de tests ; test de confidentialité.

## 1.90.0 — 11 décembre 2026

- **Ciel clair sans voile** (repris de Cimes, consigne « laisse le contraste à fond ») : par beau temps, visibilité
  120 km et plus de brume au loin, les montagnes lointaines gardent tout leur contraste ; au bord du décor, le relief
  s'efface en fondu sur 4 km. Neige et brouillard : voile inchangé.
- **Pupitre du PC en salon réseau** : quand un autre joueur mène le funiculaire, le pupitre suit sa rame au lieu de
  rouler de son côté (exploitation automatique en pause) ; un geste au pupitre en demande la main. Avant, le pupitre
  montrait une autre rame et ses commandes restaient sans effet sur la 3D (pupitre ouvert depuis Cimes).
- **Vérifié** : captures du sommet de la Grande Motte avant/après ; nouveau test du suivi réseau ; 35 fichiers de
  tests ; test de confidentialité.

## 1.89.1 — 11 décembre 2026

- **Appli web, lenteurs sur iPad** (retour d'utilisateur, relevés de la 1.89.0) : chaque remontée qui apparaissait
  gelait l'image 0,4 à 1,3 s. À la première entrée à ski, l'écran de chargement attend maintenant les remontées à
  moins de 500 m (skieur immobile, 60 s au plus), ces gels se font derrière lui.
- **Remontées** : les pneus des convoyeurs ne tournent qu'à la gare proche du joueur (3,71 ms au lieu de 4,15 au pied
  du Perce-Neige, version web).
- **Vérifié** : sonde sous Xvfb sur le chemin web (mesure par système, étapes de l'écran de chargement) ; test de
  confidentialité.

## 1.89.0 — 8 décembre 2026

- **Écran de chargement plein écran** (PC et appli web) : soir d'hiver, téléphérique dont la cabine monte avec
  l'avancement, étape en cours et pourcentage. Il s'affiche au lancement jusqu'au relief posé, puis à la première
  entrée à ski jusqu'aux pistes, remontées et bâtiments du PC ; la préparation va plus vite derrière lui (relief prêt
  en 7,8 s sur PC simulé). Il s'efface de toute façon au bout de 3 minutes.
- **Appli web, iOS 27** : décalage du haut ajusté à 38 pt, mesuré sur une capture d'iPad 13 pouces (au lieu de 40).
- **Installeur Windows** : bilingue français/anglais selon la langue de Windows ; à la désinstallation, il propose
  d'effacer aussi les données, pack haute définition compris (non par défaut, rien d'effacé en désinstallation
  silencieuse).
- **Vérifié** : écran de chargement sous Xvfb (captures et temps des deux écrans) ; installeur identique au gabarit
  commun ; test de confidentialité.

## 1.88.0 — 8 décembre 2026

- **Galets des pylônes supports (télésièges, télécabines)** : au passage d'une pince, ils restaient figés environ 2 s,
  le câble allégé décollait puis retombait d'un coup ; ils suivent maintenant le câble en continu, comme sur les
  pylônes de compression (écart galets/câble nul sur 26 257 mesures).
- **Bas de Bollin–Fresse** : portillons reculés de 3,6 m, les sièges de Fresse ne les traversent plus dans leur
  demi-tour ; pneus des convoyeurs dessinés gare par gare et vidés quand la ligne est démontée (ils pouvaient
  disparaître sur iPad après une reconstruction de la ligne).
- **Décor** : bâtiments et routes préparés hors du fil principal, axes de pistes rangés par cases (moins d'à-coups).
- **Appli web, iPad** :
  - son débloqué après une relance en mode allégé (Safari laissait le son « interrompu ») ; l'état du son est
    envoyé dans un rapport pour vérification ;
  - iOS 27, appli installée : le jeu commence 40 pt plus bas, sous la bande floue que le système dessine en haut
    de l'écran.
- **Vérifié** : bancs jumelage, Bollin–Fresse, exploitation séparée, réseau, empreinte (fusion C++) ; correctifs web
  essayés sur un contexte audio et une fenêtre simulés.

## 1.87.9 — 8 décembre 2026

- **3S plus léger** : la hauteur du câble porteur et la pente sous les cavaliers sont gardées en mémoire au lieu d'être
  recalculées une soixantaine de fois par cabine et par image (placement d'une cabine de 1,48 à 0,20 ms) ; maillages
  identiques.
- **Mise en ligne de l'appli web** : le script rebranche le module C++ du projet après l'export (il restait débranché
  pour les essais suivants ; versions publiées non concernées).
- **Vérifié** : bancs 3S, 3S descente, galets du 3S (GDScript et C++), Funival, monter ensemble, réseau, sol sans trou,
  fenêtre du relief réussis ; empreinte des maillages identique avant et après.

## 1.87.8 — 7 décembre 2026

- **Gare haute du Funival sur Safari** (retour d'essai PWA, iPad) : à l'arrivée en Funival, le terrain traversait la
  salle. La découpe du terrain dans les volumes de la gare (salle, portail, viaduc) ne passe plus par une boucle sur
  un tableau, mal traduite vers Metal ; seize tests écrits un à un, la salle en tête.
- **Jeu à plusieurs, « monter ensemble »** (retour d'essai à deux iPad) : plus de rembarquement forcé à l'arrivée
  d'une cabine ou d'un siège ; on ne rejoint qu'un compagnon qui vient de monter, et les joueurs montés ensemble sont
  dessinés dans le même véhicule même quand les deux appareils sont un peu décalés.
- **Vérifié** : bancs Funival, fenêtre du relief, sol sans trou, monter ensemble et réseau réussis ; gare haute
  propre en rendu OpenGL (montée complète, de jour et de nuit). Pas vu sur Safari.

## 1.87.7 — 7 décembre 2026

- **Température selon l'altitude** (retour d'essai) : le bandeau donne la température à l'altitude de la vue, depuis le
  relevé de Tignes à 2 100 m (6,5 °C de moins par kilomètre par beau temps, 5,5 sous la neige) ; ressenti au vent.
- **Piques du temps** : 80 piques selon le temps et l'abri du moment (dehors, siège, bulle, cabine, toit), en français
  et en anglais.
- **Funival, galets de l'évitement** (retour d'essai) : inclinés là où le câble tourne réellement (n° 95 à 98 et 105
  à 108) ; voie du Perce-Neige inchangée.
- **Souris** : le premier déplacement d'un glisser est ignoré, et la vue ne tourne pas pendant 0,4 s au retour de la
  fenêtre (un saut du curseur la faisait plonger à la verticale).
- **Vérifié** : bancs météo, Funival, galets, voie du Funival, piques, skieur, ergonomie, direction du skieur réussis ;
  empreinte de la voie du Perce-Neige identique avant et après. Rien de vu à l'écran.

## 1.87.6 — 6 décembre 2026

- **Hall de la gare aval du funiculaire** (PC, réglage le plus haut) : la neige ne traverse plus le plancher (grille
  fine du relief percée sous les pièces des gares ; défaut apparu en 1.87.5).
- **Téléphériques à quai** (essai PC) : la file d'attente se range le long du quai, vers le fond de la gare ; à la
  Grande Motte, elle partait vers le dehors et les passagers marchaient dans le vide. Ceux qui descendent s'arrêtent au
  fond du quai.
- **Carte** : un clic sur une gare du funiculaire y dépose le skieur (une gare de remontée plus proche du clic
  l'emporte). Bouton SE HISSER sans clignotement.
- **Fluidité** : skieurs des pistes hors du champ de vision non calculés ; plus d'erreur au chargement des rames.
  Heure et météo lisibles de jour sur la neige.
- **PWA** : le son est réveillé au premier toucher, aussi après une relance en mode allégé (à confirmer sur iPad).
- **Vérifié** : bancs relief, relief fin, sol sans trou, skieur, carte, aller à une remontée, se hisser, salle des
  machines, quai, téléphérique, attente des va-et-vient, quais ; captures du hall et de la gare aval en relief fin ;
  relevé des passagers hors des quais (Grande Motte aval : 5 754 sur 8 484 avant, 0 après).

## 1.87.5 — 5 décembre 2026

- **Terrain des gares du glacier** : au chargement, le déblai des gares attend les aménagements du funiculaire ; la
  forme du TSD de la Vanoise, du Panoramic, de Grattalu et du départ du téléphérique de la Grande Motte ne dépend plus
  de la vitesse de la machine.
- **Skieur resté dans une télécabine** : déposé par la carte (ou la ligne déchargée au loin), il n'est plus bloqué
  (physique coupée, aucune remontée ne le prenait).
- **Fluidité** : le bandeau heure/météo ne parcourt plus toute la scène chaque seconde (à-coup d'une image par
  seconde ; 15 ms → 0,14 ms ici, 55 ms sur PC).
- **Pièces des remontées** : une même barre a toujours la même forme, quel que soit l'ordre de chargement des lignes
  (écart de moins de 0,1 mm).
- **Vérifié** : bancs relief, sol sans trou, skieur, quai, secours, conduite, téléphérique, galets, garde-fous,
  téléski, câble immobile, retour en cabine réussis ; sonde de la cabine suivie.

## 1.87.4 — 5 décembre 2026

- **Téléphérique de la Grande Motte** (retour d'essai PWA) : en gare amont, les deux roues de renvoi du bas sont à la
  même hauteur (25 cm d'écart, chacune calée sur le terrain sous elle) ; le brin de retour du câble tracteur, entre
  elles, est droit.
- **Vérifié** : extrémités du brin confondues ; bancs du téléphérique, du câble immobile et des véhicules au retour
  réussis. Bancs complets non relancés.

## 1.87.3 — 5 décembre 2026

- **Tunnel de la piste du 3000** (retour d'essai PC/PWA, repères sur l'image aérienne) : les bouches sont aux points
  relevés (l'est avait 5 m d'écart) ; le tube va d'une bouche à l'autre, sur 61 m, et dépasse de la neige à l'ouest,
  devant l'arrivée du TKD ; sol presque plat, calé sur la neige affichée (la bouche est finissait 4,6 m au-dessus).
- **Vérifié** : bancs du tunnel, du sol sans trou, des garde-fous, des téléskis, de la charge et du skieur réussis ;
  vues en images. Bancs complets non relancés.

## 1.87.2 — 4 décembre 2026

- **Sons du Funival** (retour d'essai PC/PWA) : sur la rampe extérieure, la boucle contenait encore une accélération,
  entendue à chaque tour ; reprise plus loin, à vitesse constante. À la descente, le début du freinage est retiré et
  le croisement reprend le bruit de la montée, presque stable.
- **Vérifié** : boucles contrôlées par spectrogramme jusqu'à 1200 Hz ; bancs des sons et du Funival réussis. Bancs
  complets non relancés ; sons mesurés, pas écoutés.

## 1.87.1 — 3 décembre 2026

- **Sons du Funival** (retour d'essai PC/PWA) : plus d'accélération ni de freinage entendus à vitesse constante ; les
  boucles sont prises à vitesse constante et suivent la vitesse vraie. Le bruit du croisement suit la place du véhicule.
- **Salle des machines du Funival** : le treuil suit la vitesse (hauteur et force), la ventilation reste constante.
- **Câble des remontées** : le dessin des torons ne glisse plus par rapport à la pince, vu du siège.
- **Vérifié** : bancs des sons, de la salle des machines, du Funival, du câble et des remontées réussis ; câble comparé
  en images, caméra liée à la pince (écart nul). Bancs complets non relancés ; sons mesurés, pas écoutés.

## 1.87.0 — 3 décembre 2026

- **À plusieurs** : on monte dans le même siège, la même télécabine, la même cabine de 3S ou de téléphérique (64 m
  autour au 3S, 30 m ailleurs) ; à une place par perche, chacun la sienne. Il reste toujours autant de places que de
  joueurs, et les véhicules sont privatisés quand le groupe est à la gare. Testé avec un compagnon simulé.
- **Funival** : pupitre complet et schéma de position, sons et allures tirés d'une vidéo, éclairage du tunnel.
- **Remontées** : durée d'arrivée en minutes et secondes, vue de profil de chaque ligne, fil neige utilisable, bras des
  TKD, pince ronde, rattrape-câbles, galets en compression, câble du 3S en haut, lanceurs et aiguillage de
  Bollin–Fresse, téléskis à pleine vitesse en 8 s. Téléphériques : trappe, on peut monter sur le toit sans tomber.
- **Nuit** : fenêtres éclairées, guirlandes qui clignotent, toits et pylônes sombres, stade de Bellevarde éclairé
  (mâts et horaires estimés). Maison de départ de Coupe du monde refaite (dimensions estimées).
- **Piques** : triées, une toutes les 15 s au plus ; nouvelles sur le toit et la remontée privatisée.
- **Performances** : maillages des bâtiments allégés en mémoire, détails plus courts sur machine lente.
- **Vérifié** : 110 bancs 3D sur 111 en série ; le dernier (galets), qui attendait l’ancien mouvement, corrigé puis
  réussi seul ; 35 fichiers de tests Python réussis un par un. Pas essayé à deux en vraie partie, ni sur carte graphique.

## 1.86.0 — 3 décembre 2026

- **Jeu à deux, retour de partie réelle** (« il me voit plus bas que lui », « une panne chez lui et pas chez moi »,
  « treuillé sous terre », « tous les deux sur la même perche ») : chaque joueur est posé sur la neige de celui qui
  regarde (le relief diffère selon la qualité : 14 m mesurés à Leissières) ; pannes, mode, secours, éclairage, phares,
  klaxon, heure et météo communs ; un joueur par perche à une place ; la corde s'arrête au sol solide ; après une chute
  dans le vide, retour à côté d'un autre joueur, sur sa propre neige ; Bollin–Fresse recalés ensemble ; messages jamais
  trop gros. Affichage adapté à la connexion, ping affiché, journal de connexion. Testé sans écran, pas encore en
  partie réelle.
- **Quais** : file, montée et descente une personne à la fois aux télésièges, téléskis, télécabines, 3S, téléphériques
  et au Funival, skis à la main. Skieurs redessinés.
- **Câbles et pylônes** : galets par brin, angle partagé entre pylônes voisins (Cugnai, Fresse, Tovière, Datcha…).
  Restent 75 passages au-dessus de 2° par galet, hors téléskis : les hauteurs des fiches ne permettent pas mieux.
  TKD du 3000 : fûts à l'intérieur de la ligne, 2e virage relevé, pylône de descente retiré. Pylônes lointains calés
  sur le câble ; sièges d'une ligne au repos plus figés au loin.
- **Bollin – Fresse** : gares tête-bêche, toit continu, modes mixé et séparé, pneus du contour.
- **Bâtiments** : charpente, planches, pierre, balcons, cheminées ; routes redessinées ; animaux qui marchent.
- **Funival** : câble visible sur les poulies, freinage et distance revus. Bouton SE HISSER ; escalier de la gare.
- **Piques** : 825 de plus (physique, comptoir, pistes, animaux, pannes), soit le double.
- **PC, plein écran** (« le pupitre part complètement à gauche ») : même place en conduite et en skieur.
- **Vérifié** : 110 bancs 3D sur 111 en série, le dernier (skieur) réussi relancé seul, sur le code 3D publié ;
  34 fichiers de tests Python réussis un par un.

## 1.85.4 — 2 décembre 2026

- **Coupe du monde, coureurs** (« 5 c'est pas beaucoup, mets les 30 premiers » ; « ils apparaissent comme des
  fantômes et déjà à pleine vitesse ») : les 30 premiers dossards de chaque édition (12 sur le Web). Ils attendent en
  file derrière la cabane, y entrent, s'élancent à travers la baguette du chrono et s'arrêtent après l'arrivée.
  Étiquette dossard · nom lisible de loin, sur les deux premiers de la file seulement.
- **Altitudes réelles des tracés** (« je ne suis pas sûr que le départ du géant soit aussi haut ») : départ et arrivée
  pris dans les résultats FIS de chaque édition (géant de la Face 2 264 à 2 300 m, slalom 2 043 à 2 070 m, descente
  2 550 à 2 580 m, super-G 2 408 m). Le tracé se refait quand l'édition change, jamais pendant la manche du joueur.
- **Cabane de départ** : fond ouvert par une porte, baguette de chrono pivotante qui s'ouvre au passage. **Teinture
  bleue officielle** au sol (« tu peux rajouter du bleu par terre de manière officielle ») : lignes de porte et
  pointillés avant le piquet tournant en slalom et géant, lignes de bord en super-G et descente.
- **Pistes de course fermées** (« plein de bédouins sur la piste de compet ») : la foule n'y descend plus pendant les
  courses. Élèves ESF : plus jamais retirés en route, ils suivent vraiment leur moniteur.
- **Carving** (« je n'arrive pas à prendre 4 G dans les virages de géant, renseigne-toi ») : rayon du virage coupé
  R = R_taille · cos(angle de carre), ski de géant FIS à 30 m de rayon de taille, carre jusqu'à 72°, accélération
  latérale plafonnée à 38 m/s² (~4 g de charge, mesures de Gilgien et Spörri en géant de Coupe du monde). Le virage
  coupé garde la vitesse ; charge affichée au-delà de 1,3 g. Vérifié : 3,6 g à 67 km/h.
- **Funival** (« je ne vois absolument pas sa machinerie ; chaque quai sort de son côté, la machinerie entre les
  deux ») : fosse ouverte sur la machinerie au milieu du bâtiment de Bellevarde, dalle percée, deux couloirs vitrés
  depuis chaque quai avec garde-corps en verre, panneau, portillons déplacés.
- **3S** : joues des sabots de nez amincies par le bas (le haut gardé) ; imposte de la gare aval au-dessus des
  poulies bleues, qui tournaient dans le plafond.
- **TPH Grande Motte, gare amont** : roues de tête et roues du demi-tour de même taille (Ø 3 m), qui tournent avec
  le tracteur ; roues du bas sorties du quai, derrière lui le long des tours. Chariot : pièces en lévitation ou
  inutiles retirées (axes de balanciers, vérin, projecteur, feu, blocs d'attache des bouts).
- **TKD Col du Palet** : raccord du brin de retour depuis un pylône à 30 m au moins de l'arrivée (P14 symétrique).
- **Bollin – Fresse** (croquis de l'utilisateur) : convoyeurs à pneus sur le contour de la gare du bas et sur la
  traversée de l'intermédiaire, aiguillages à lames et moteur, charpente couverte continue ; pneus qui tournent.
- **Flux réel des skieurs** : ils sortent à l'arrivée des remontées qui tournent, selon leur débit ; en bas, ils
  patinent jusqu'à la gare et embarquent, ou font la queue si elle est arrêtée. Leur nombre sur les pistes suit la
  part du débit en marche (vérifié : 60 → 41 voulus à l'arrêt des Marmottes, file qui se forme).
- **Faune** : marmottes (mai à septembre, sentinelle debout, terrier), hardes de chamois en pente raide qui fuient,
  chocards autour des gares, gypaète barbu au-dessus des crêtes, dahu très rare (pattes gauches plus courtes).
  Corps lissés et détaillés (« fais des trucs beaucoup plus jolis et détaillés » ; « drôle de tronche ton dahu ») ;
  piques dédiées.
- **Décors du PC** : 2 092 bâtiments 3D de la BD TOPO de l'IGN (chalets pierre et mélèze, immeubles et hôtels,
  fenêtres par étage, toits enneigés), 1 264 tronçons de route déneigés, barrage du Chevril. **Horizon lointain**
  réel jusqu'à ~75 km (mont Blanc, Grand Paradis, Vanoise), brume cuite (Terrain Tiles, aussi sur le Web).
- **Évacuation à la corde** (« si on est sous la corde et que ça redémarre, t'attends qu'on soit au sol, t'enlèves
  la corde puis tu redémarres ») : relancée pendant la descente, la ligne attend que l'évacué soit au sol et la corde
  retirée, puis repart d'elle-même ; en réseau, aussi quand c'est un autre joueur qui descend. La corde se finit au
  sol à 5 cm près (elle restait affichée). bench_evacuation_corde : repart 4,6 s après la pose.
- **PC plein écran** : heure réelle, heure de jeu et météo aussi dans le bandeau du mode client.
- **Piques** : chasse-neige expliqué en clair (plus de « pizza » ni de « frites »).
- **README** refondu : du funiculaire au domaine complet.

## 1.85.3 — 1er décembre 2026

- **TPH, câbles dans les sabots de nez** (« Grande Motte et Fornet, haut et bas, même problème qu'au 3S ») : même
  cause qu'au 3S. La première portée partait du nez de la gare, alors que le sabot cintré s'avance de plusieurs mètres
  au-delà. Sous la cabine, la flèche commençait donc au nez et creusait porteurs et tracteur dans le sabot. Les appuis
  partent maintenant du bout du sabot, aux quatre gares.
- **TPH Grande Motte, gare amont** (photos de l'utilisateur : « à la fin du support, deux poulies pour descendre le
  tracteur, pas complètement à la verticale, puis deux poulies en bas pour lui faire son demi-tour ; les porteurs
  passent par-dessus et vont s'ancrer derrière ») : au bout de chaque support, une tour d'acier (échelle,
  plate-forme, sabot cintré des porteurs) ; le tracteur quitte la poulie de tête, descend en reculant un peu jusqu'à
  une grande roue à rayons à moitié dans la dalle et file en travers vers la roue de l'autre voie (demi-tour) ; les
  porteurs passent sur le sabot et redescendent vers deux tambours d'ancrage couchés à plat sur un massif de béton.
- **Vrais coureurs** (« les temps réels avec les coureurs réels qui s'élancent avec leur vrai dossard et une étiquette
  avec leur nom, avec les résultats FIS des dernières années ») : résultats FIS de 15 courses de Val d'Isère
  2021-2025 (géant et slalom messieurs, descente et super-G dames ; tools_courses_fis.py → courses_fis.gd). Les
  coureurs partent dans l'ordre des dossards et mettent leur vrai temps de 1re manche ; les abandonnés sortent en
  route ; étiquette « dossard · NOM (nation) chrono ». Une édition par période de deux jours, à tour de rôle. À
  l'arrivée de ta manche : écart au meilleur temps réel de l'édition.
- **PC, fermeture** (« la 3D est partie mais la fenêtre Python est restée, impossible à fermer ») : sortie forcée 4 s
  après le début de la fermeture si le simulateur ne s'est pas arrêté. Fenêtre 3D cherchée jusqu'à 2 min (au lieu
  de 20 s) pour l'intégrer dès qu'elle paraît ; deux nouveaux essais si Windows refuse le rattachement.
- **Tracés de Coupe du monde** (« rajouter les tracés slalom, géant, super-G sur les pistes adéquates, portes au bon
  écartement, compétiteurs en combinaison avec dossards » ; « cabanes de départ, lignes d'arrivée, filets rouges »).
  Face de Bellevarde : géant de 2 300 à 1 850 m (58 portes, 17,6 m) les jours pairs, slalom de 2 053 à 1 850 m
  (65 portes, 7 m) les jours impairs ; OK : super-G de 2 408 à 1 810 m (42 portes, 46 m) et descente dames de 2 580 à 1 810 m (38 portes, 73 m,
  coureuses), en alternance. Nombre de portes selon le
  règlement FIS (30–35 % du dénivelé en slalom, 11–15 % en géant, 6 % au moins en super-G). Piquets rouges et bleus,
  toiles en géant et super-G, cabane de départ avec portillon, arche et ligne d'arrivée, filets rouges des deux côtés.
  Deux coureurs à dossard par tracé, dans la trajectoire des portes, penchés selon la courbure.
- **Manche du joueur** : départ par la cabane, chrono lancé au portillon, chaque porte contrôlée, abandon si l'on sort
  du tracé, remonte ou s'arrête ; piques au départ, aux portes manquées, à l'abandon, à l'arrivée (chrono, écart aux
  coureurs, disqualification).
- **TKD 3000, câble de montée** (« à un moment le câble à la montée est trop bas et touche par terre ») : depuis le retour
  droit, le calcul des têtes mesurait le sol sur l'axe, jusqu'à 18 m de la montée — câble à 0,5 m de la trace. Sol pris
  sous le brin lui-même, pylône de montée ajouté au milieu de la portée de 183 m : câble entre 3,1 et 5 m de la trace.
- **TKD 3000, arrivée** (« en haut le câble rentre dans le sol, faut rajouter un pylône ») : le talus de la plate-forme
  d'accès au tunnel (16 m sur 10 m) devient une rampe de 58 m, pylône ajouté avant la gare.
- **TKD 3000, retour** (« enlève le pylône au milieu ») : le pylône de retour près du départ est retiré, le retour va droit
  de la poulie de renvoi au pylône suivant.
- **TKD, poulie de renvoi du départ** (« écarte et oriente la poulie verticale retour… moins de 180° sur la poulie
  motrice ») : écartée de 1 m, dans le plan du brin retour qui file vers son premier pylône ; le câble quitte la roue
  tangent vers ce pylône.
- **TKD, poulies verticales du départ** (« ne tourne pas et doit être plus grosse ; mets le design poulie pylône ») :
  dessin des poulies de pylône (rayons, jante, moyeu) ; celle du nez passe de Ø 0,6 à Ø 1 m.
- **TKD, perches** (« dans la gare de départ la perche qui part est à 10 cm du sol ») : fût allongé de 0,63 m (3,65 m au
  repos), assiette à 0,10 m du quai au nez ; brin retour relevé d'autant, skieurs tirés plus en arrière sous un câble bas.
- **Vallon de l'Iseran, sortie de gare** (« les galets de compression du pylône 1 sont quasi à plat… ça doit être mieux
  réparti ; le support des galets départ est trop bas et ne sert à rien ») : 12,2° à la batterie du nez, 12,2° à P1 ; les
  batteries de compression des nez de gare sont accrochées comme en ligne (montant jusqu'au-dessus du câble), toutes
  lignes.
- **Audit de tous les câbles** (notes du 01/12 : « pas d'angle fantôme, pas de câble qui colle aux galets, qu'il y ait
  bien des angles aux passages des pylônes » ; « TSD Marais, pylône 5 compression, en fait le câble est plat ») : sonde
  sur les 63 lignes, chaque pylône, chaque brin. Les têtes précalculées sautaient le contrôle support saillant /
  compression creuse : 13 brins avaient des galets en lévitation (Vallon P3, Datcha P10, Lanches P22 et P27, Cascade,
  Rogoney…). Désormais un train de n galets dévie le câble d'au moins n × 0,55° en support et n × 0,45° en compression,
  sur les deux brins : 88 têtes recalées (±4 m au plus ; Marais P5 abaissée de 1,5 m, 3,8° et 5,3° au lieu de 2,4°) ;
  là où la fiche fixe la hauteur, les galets du brin passent du bon côté (support ↔ compression). Défauts relevés :
  129 → 54, tous des supports un peu plats à hauteur imposée ; plus aucun galet en lévitation hors Daille P3 (têtes
  imposées).
- **3S, tracteur en gare** (« angle fantôme ; après débrayage le tracteur remonte au-dessus du rail des chariots et va en
  ligne droite vers les grosses poulies de machinerie ») : il quitte la voie des cabines au sortir des galets de
  déviation, sur une poulie suspendue, et monte droit aux renvois (aval) ou aux renvois inclinés, remontés sous le
  plafond (amont) ; il cassait sans poulie au centre du demi-tour.
- **Funival, machinerie amont** (vidéo de visite de la salle des machines et croquis) : deux poulies de déviation
  verticales non motorisées, câble à la verticale, deux poulies motrices verticales à 45° en V, deux poulies motrices
  horizontales reliées par le fond de la salle ; bleu à cinq rayons et garniture cuivre, réducteurs bleu marine,
  moteurs bleu clair, freins rouges, sol vert, murs blancs à soubassement rouge ; les poulies tournent avec le câble.
  Vue par une vitre au bout de la salle amont (trumeau du pignon ouvert sous le plancher). Remplace la roue unique.
- **Fantômes partout** (« t'as mis un fantôme que sur la descente du funi Perce-Neige, avec mes traces GPS tu peux en
  mettre presque partout ») : 96 descentes de plus, découpées dans les trois journées GPS entre deux remontées (l'altitude
  ne sert qu'au découpage), coupées aux arrêts d'une minute ; 101 en tout. Le fantôme part quand on passe à son départ
  dans le sens de sa trace, et l'arrivée est au bout de sa trace (Val Claret pour les cinq du glacier).
- **TPH de la Grande Motte** (« le pylône est trop bas, la cabine rase le sol ») : câble à 29,4 m au pylône (19,6 m
  avant) ; bas de cabine à 21 m au droit du pylône, plus de 23 m au-delà.
- **Skieurs des pistes** (« fais des filles et des garçons, des compétiteurs, des moniteurs ESF rouges avec des élèves
  qui suivent en serpent, des gens pas très doués en chasse-neige ou tombés par terre déchaussés ; les phrases
  sarcastiques quand on les croise ») : filles (queue de cheval, mèches) et garçons ; compétiteurs en combinaison
  d'une couleur, épaules blanches, rapides et très inclinés (pistes rouges et noires) ; moniteurs ESF tout en rouge
  suivis de 3 à 6 élèves, plus petits, dossard jaune, à 5 m l'un de l'autre dans sa trace ; débutants en
  chasse-neige, lents ; skieurs à terre, couchés sur le flanc, skis posés à côté. 26 piques (fr/en) quand on en croise
  un à moins de 16 m, une toutes les 25 s au plus.
- **TKE du Lavachet** : 2,5 m/s (fiche RM.net), pas 3. Les autres vitesses des remontées sont celles des fiches.
- **TCD de Tovière, départ** (« au départ en bas les cabines traînent par terre ») : bas des cabines 0,1 à 0,3 m SOUS le
  sol sur les 10 premiers mètres (le terrain de la gare, au niveau du quai, remontait devant le nez). Devant le nez de
  chaque gare de télécabine, le terrain est rasé 1,2 m sous le quai sur 10 m (les cabines roulent en gare entre des
  quais surélevés) : au moins 0,64 m sous les cabines.
- **Numéros des véhicules** (« ils se suivent dans l'ordre croissant, sauf Bollin–Fresse qui mélange tout, et Lanches et
  Vanoise qui les rangent dans un ordre aléatoire ») : 1, 2, 3… dans l'ordre où ils passent en gare ; mélangés à
  Bollin, Fresse, aux Lanches et à la Vanoise. Le numéro n'est plus dans le modèle partagé (huit numéros tirés au
  hasard par type) : il est posé véhicule par véhicule.
- **Sons des gares des Boisses** (« mets la même ambiance sonore de gare qu'aux Brévières, aux Boisses c'est
  merdique ») : ambiance de gare, freinage et lanceur des Brévières ; la ligne et les pylônes gardent leurs prises.
- **PC, deux fenêtres** (« quand on ferme la première, qui est Godot, impossible de fermer la deuxième ») : fermer la
  fenêtre 3D ferme le simulateur. (La 3D devrait être intégrée à la fenêtre du simulateur : quand elle reste à part,
  le journal %TEMP%\perce_neige_3d.log dit pourquoi.)
- **PWA, arrivée du 3S** (plantage signalé) : banc du 3S en mode PWA jusqu'au bout sans erreur de script ; erreur répétée
  des phares du Funival hors de l'arbre corrigée (main.gd) ; mémoire +200 Mo à l'approche de l'arrivée, à suivre.

## 1.85.2 — 30 novembre 2026

- **TCD du Vallon de l'Iseran, P2 remonté** (« c'était le pylône 2 Vallon ») : entre P1 et P2, les cabines passaient
  jusqu'à 2,1 m sous le sol à la descente. P2 à 11,9 m (tête +7,1 m, galets passés en support), P1 +0,8 m : garde au
  sol d'au moins 3,4 m sur la portée (mesuré en jeu, montée et descente).
- **TCD de la Daille** : retouche de P1/P2 de la 1.85.1 annulée (c'était le Vallon qui était visé).

## 1.85.1 — 30 novembre 2026

- **TKD 3000, retour en ligne droite** (point 24-bis ; « fini retour tkd3000 ») : la montée suit le virage, le retour
  va droit de gare à gare, porté par ses propres pylônes (plus d'axe coudé que les deux brins suivaient) : à chaque
  emplacement, un pylône de montée (galets de virage) et un pylône de retour. Bancs des téléskis, du tunnel, des
  charges, des garde-fous, de l'escalier, des profils, des galets et du réseau au vert.
- **TCD de la Daille, P2 remonté** (« ça rentre dans le sol à la descente entre 2 et 1 ») : P2 à 19 m (+5 m), P1
  +0,5 m ; trois compressions conservées (7,3°, 1,0°, 6,6°).

## 1.85.0 — 30 novembre 2026

- **TKD 3000, accès à plat au tunnel** (« il lui manque 5 m » ; « accès à plat au tunnel ») : l'arrivée était 3,2 m sous
  le seuil de la bouche ouest. Sol remis au niveau du seuil, mesuré en jeu (le même avec tous les reliefs), sur
  l'emprise de l'arrivée et jusqu'à la tête du tunnel, raccord de 8 m ; tranchée ouest au même niveau. Bancs du tunnel,
  des charges, des garde-fous, du sol sans trou, des téléskis, des profils et de l'escalier des TKD au vert.
- **Palafour, P15** (« c'était le pylône en compression avec le câble au-dessus des poulies ») : juste avant
  l'arrivée, le câble redescend de la bosse et repasse à plat sous P15 (10,6° en creux) ; les données lui donnaient
  des galets support, le câble passait dessus. Galets de compression (12 en montée, 10 en descente :
  RemonteesDomaine.COMPOS_IMPOSEES). P14 reste le sommet (porteur).
- **TCD de la Daille, P1 à P3** (« le lancement doit déjà avoir la même courbe, trois compressions qui se suivent ») :
  la garde des traces GPS perchait P3 à 30 m en porteur. Profil en creux régulier : 5,7° au nez de gare, puis à P1, P2
  et P3, tous trois en compression (P3 porteur dans les données : RemonteesDomaine.COMPOS_IMPOSEES), P4 inchangé.
- **Pinces qui montent et descendent sur le câble, PC** (« à 1 Hz ») : le module C++ posait encore les pinces sur
  le segment entre sommets FIXES du câble dessiné (règle du 19/11), alors que le nuanceur fait glisser depuis le 24/11
  le sommet le plus proche sous chaque charge — la PWA (GDScript) avait la bonne règle depuis le 27/11, pas le PC.
  Même calcul dans les deux (NoyauRemontee.fleche_affichee) ; sonde au Grattalu : écart pince / câble dessiné de
  2,8 cm en dents de scie avant, 0 après.
- **Retour de perche en gare aval des TKD** (retour d'essai PWA : « on dirait un xylophone ») : le claquement
  synthétisé est remplacé par l'enregistrement réel, extrait d'une des vidéos fournies, débruité (0,85 s).
- **Glisse des skis sous une perche** : l'enregistrement réel aussi (6 s en boucle raccordée, coupé sous 150 Hz).
- **Guides du demi-tour des TKD** (« le guide du demi-tour ne marche pas, les perches dépassent ») : les guides en U
  de la gare motrice n'étaient qu'un dessin ; la perche que la centrifuge pousse dehors s'appuie maintenant sur le
  tube du bas (au plus 0,195 rad, 11°).
- **PWA, perches et sièges lointains** (« la perche quitte le câble et y revient d'un coup ») : la pose allégée
  (au-delà de 60 m) ne mettait pas en miroir les véhicules des lignes montées à gauche ni les perches du magasin sur
  leur glissière ; elle suit la pose complète.
- **Jour de neige** : visibilité 2 km ; brouillard à 1 % de contraste à la visibilité (au lieu de 5 %), couleur de
  l'horizon gris pour le relief comme pour le brouillard, ciel voilé — les crêtes lointaines ne se découpent plus sur le
  ciel ; flocons qui tombent jusqu'au sol (nés plus haut, durée de vie 14 s au lieu de 6).
- **Bandeau heure et météo** : il descend sous les boutons et panneaux qu'il chevaucherait (PWA tactile).
- **Langue** : piques, défis et pannes toujours en français, comme le reste de l'interface (ils suivaient la langue
  de l'appareil et se mélangeaient aux boutons français). Les annonces sonores gardent la langue de l'appareil.
- **Tunnel de la piste, sortie est** (retour d'essai PWA : « côté est je tombe ») : la grille de la pièce de terrain
  (2 m) montait de la tranchée au toit de l'arête en un seul pas, juste devant la bouche — un pan raide sous lequel on
  sortait « sous terre », et un ressaut de 2 m au seuil ; et la tranchée, arrêtée à 10 m, finissait contre une bosse de
  4 m (relief à 25 m). Les tranchées commencent 3 m sous chaque tête et vont jusqu'à ce que le terrain retombe au niveau
  du sol du tube (84 m à l'est) : sonde sans module C++ au cran 6, skieur à moins de 0,15 m du sol de bout en bout ;
  bancs du tunnel, des charges, des garde-fous et du sol sans trou au vert.

## 1.84.1 — 29 novembre 2026

- **Pas d'arbres en pleine piste** (retour d'essai PC du 29/11/2026 : « enlève les arbres en plein milieu des pistes
  en bas, que je skie entre les arbres et pas dedans ») : la forêt du pack HD écarte les arbres là où le masque des
  pistes damées (OSM) dit piste — 2 831 arbres de moins sur 199 927 (ReliefHD.foret).

## 1.84.0 — 29 novembre 2026

Retours d'essai sur le PC (29/11/2026, après la 1.83.0) :

- **Sièges fantômes en gare** (« des sièges fantômes immobiles en gare basse qu'on voit pas et qui empêchent
  d'avancer jusqu'à la marque stop ») : avec le module C++, le corps de collision d'un véhicule n'était posé qu'à
  moins de 60 m du point de vue et restait actif, invisible, à sa dernière place au-delà. Il est maintenant retiré
  de la physique dès qu'il n'est plus posé (`NoyauRemontee.corps_veh`, `oublier_corps`). Nouveau banc
  `bench_corps_fantomes_3d` : 276 corps fantômes relevés avant, 0 après.
- **Câble dans les poulies de demi-tour** (« on voit pas le câble, il disparaît dans la roue ») : la garniture de la
  gorge l'enfermait ; elle passe sous le câble, entre deux joues plus basses que lui (`_gorge_poulie`).
- **TKD, gare de départ** : les poulies verticales tournent, entraînées par le câble ; l'escalier se monte (45° au
  lieu de 55°, collisions des marches, du palier, de la passerelle et des garde-corps ; la perche ne se « prend »
  plus depuis l'escalier) — banc `bench_escalier_tkd_3d`.
- **Perches des TKD** : magasin plein au départ et, en plus, les perches de la ligne au débit nominal (Palet 48,
  Chardonnet 38, Combe Folle 24 par brin) ; au retour, la file se serre sur la glissière.
- **Pylônes** : TKD, fût au milieu des deux brins ; télésièges et télécabines, plus de second étage de passerelles
  pendu sous la tête, trains de compression accrochés au bout de la traverse comme les porteurs (plus suspendus au
  portique) ; 3S, une joue sous chaque porteur, les galets du tracteur tournent entre les deux (comme au TPH).
- **Croisement Paquis / Tovière** : pylône à deux étages, comme Pyramides / Vallon (voir plus bas) ; à un croisement, l'échelle
  prise est celle qui monte le plus haut.
- **Doubles sols des traces de TKD sur PC** (relief fin à 5 m) : la grille fine, dessinée comme une pièce, n'était
  pas percée sous les traces damées ; elle l'est (`perce_tkd`).
- **Carving** : bassin jusqu'à 30 % plus bas, virages plus serrés (8,5 m/s², expert 20 m/s², inclinaison
  d'équilibre atan(a/g)).
- **Sauts** (« si j'arrive trop vite sur une bosse, ça décolle avec les lois physiques ») : quand le point balistique
  passe au-dessus du sol d'arrivée, le skieur décolle avec sa vitesse ; chute libre et freinage de l'air ; à
  l'atterrissage, la composante normale à la pente est absorbée. Sonde : rupture de pente de rayon ~60 m, rien
  sous 25 m/s (v² < g R), à 30 m/s un saut de 0,6 s et 1,2 m.
- **Sons des téléskis** (calés sur deux vidéos désignées, analyse du signal, `tools_sons_perche.py`) : crissement
  des skis sur la neige quand une perche tire, selon la vitesse ; claquements de la douille à chaque retour de
  perche sur la glissière de la gare aval d'un TKD, en 3D.
- **Vent** : le souffle à bord suit la vitesse de l'air par rapport au véhicule (vent du moment, rafales comprises,
  moins le déplacement) ; rafales entendues même à l'arrêt.
- **Quais des télécabines** au niveau du plancher des cabines (0,15 m, mesuré), nez jaune vertical, dalles de
  caoutchouc noir à pastilles, collisions.
- **TKD 3000** : plus de petits galets de virage de TKE au dernier pylône (la grande poulie dans le plan du câble
  prend le virage).
- **Perche des TKD redessinée** d'après la documentation Poma (remontees-mecaniques.net, vue éclatée de l'attache,
  coupe de la perche, photos) : douille courte sur le câble, support plus long avec son téton, levier plat à lumière,
  trois anneaux ; ressort freiné ; le FÛT, gros tube, est en BAS et la tige fine sort par son HAUT ; crosse en S
  avant la sellette noire, horizontale.
- **TKD 3000** : l'arrivée, posée sur l'arête que traverse le tunnel de la piste (16 m au-dessus de sa bouche : on
  basculait sur l'autre versant), est déplacée devant la bouche ouest, côté montée, sur le côté pour ne pas la
  boucher ; ligne de 308 m, deux pylônes (les deux du haut tombaient au-delà de la gare). Bancs du tunnel, de la charge
  et des garde-fous au vert.
- **Doubles sols à pied** (maille à 50 m avec le module C++) : le bord des pièces de collision (gares, traces des TKD)
  était triangulé à 50 m là où le sol du ski est à 25 m (sous les lignes, autour des gares) — jusqu'à 2,6 m d'écart
  sous un TKE et 3,7 m sur une trace de TKD ; recalculé sur le sol du ski (sonde : < 0,3 m presque partout).
- **Croisement Paquis / Tovière** : Tovière passe au-dessus (dans l'autre sens, les pylônes voisins cassaient le
  câble à l'envers, bench_profil_lignes).
- **À pied** : accélération ramenée de 7 à 2,5 m/s² (16 km/h en 1,8 s), freinage à 4 m/s², direction qui suit vite
  la commande ; l'allure est gardée en montant une marche.
- **Magasin des TKD** : la file se serre sur la glissière quand il y a plus de perches que de places.
- **Heure et météo** (demande d'un utilisateur : « affiche en permanence l'heure réelle, l'heure du jeu et la météo
  réelle, et simule tout avec ») : bandeau permanent en haut de l'écran (heure réelle à Tignes, heure de jeu, ciel,
  température, vent et rafales, mode) ; trois modes au panneau HEURE (MÉTÉO RÉELLE, GRAND BEAU, JOUR DE NEIGE),
  `--meteo=` en ligne de commande. Météo réelle : Open-Meteo (service libre, sans clé, la requête ne porte que les
  coordonnées du domaine), relevée toutes les 15 min. Elle commande le vent des remontées (balancement, souffle à
  bord), la couche nuageuse (soleil voilé, ciel gris), la visibilité (brouillard des remontées et brume du relief,
  3 / visibilité), les flocons autour de la caméra, et l'exploitation : au-delà des seuils de rafales, vent fort
  (petite vitesse) puis arrêt. Bancs sans écran : inchangés (vent d'avant, pas d'effets).
- **Guides des perches** à la gare motrice des TKD (schéma Poma) : deux tubes d'acier en U sous la roue, à 0,7 et
  1,4 m, qui contournent le demi-tour juste en dehors des perches et se prolongent le long des brins.
- **Perches qui redescendent** : pendule rigide de 3 m sous l'articulation (ω² = 3g/2L, période ~2,8 s, amortissement
  faible), mené par les guides des pylônes et poussé dehors par la centrifuge dans les demi-tours ; lâché, il oscille
  et s'amortit (sonde : 0,41 rad à la sortie d'un pylône, 0,34 puis 0,27, 0,23, 0,19 rad…).
- **Arrivées des TKD sans angle fantôme** (photos et schéma Poma de la poulie flottante) : le câble garde dans la
  gare la pente qu'il a en y arrivant (moyenne des deux brins), la roue d'arrivée est inclinée dans ce plan, mât,
  jambe, contrepoids, anneau de guidage et collisions suivent sa hauteur.
- **TKD 3000, gare de départ dans l'axe de la montée** : la gare (nœud, boucle du câble, glissière du magasin,
  collisions, point de départ) tourne autour de son nez dans l'axe de la première portée (12°) : les brins en sortent
  sans angle.
- Vitesses des TKD : celles des fiches (Palet et Chardonnet 4 m/s, Pays Désert 3,5, Combe Folle 2,8).

## 1.83.0 — 28 novembre 2026

Retours d'essai sur la PWA (28/11/2026, après la 1.82.0) :

- **Skieurs des pistes comme le joueur** (« le ski c'est beaucoup mieux, les skieurs auto peuvent faire pareil ») :
  l'attitude en virage (skis sur la carre, chaussures dans les fixations, angle au bassin, buste droit, cinématique
  inverse des jambes) passe dans `SkieurMesh.poser_carve`, commune au joueur et aux skieurs automatiques. Ces
  derniers ont désormais corps sans jambes, skis, cuisses et tibias en MultiMesh, couleur du pantalon reprise de la
  graine du corps, et suivent la normale de la neige (relevée tous les 3 m). Vérifié en capture.
- **Doubles sols des TKD sur la PWA** (« avec tes doubles sols on skie quasiment en haut du pylône sur le TKD de la
  Combe Folle ») : la trace damée (couloir) était calée sur le relief à 50 m du chargement. La fenêtre fine à 25 m,
  une fois passée, la laissait en tranchée jusqu'à 7 m sous P1 de la Combe Folle, et les têtes de pylônes du
  Chardonnet à 1,1 m de la neige. Désormais la trace et ses talus sont toujours redécoupés à 25 m (comme autour des
  gares), et couloir comme ligne sont calculés sur ce sol. Sonde avec fenêtre à 800 m sur 4 TKD : toutes les
  têtes à leur hauteur calculée (4,6 m), câble à 5,3 m des hanches au plus à la Combe Folle (8,8 m avant).
- **Poulie du brin descendant au premier pylône aval de la Combe Folle penchée du mauvais côté** : le câble y fait
  un léger creux sur une poulie porteuse, et le plan tiré du coude penchait l'axe de 26°. Dans ce cas, le plan
  contient désormais le câble et la verticale, penché seulement par le coude latéral, vers l'intérieur.

## 1.82.0 — 28 novembre 2026

Retours d'essai sur la PWA (28/11/2026) :

- **Poulies des TKD qui ne tournaient pas** (« tes nouvelles poulies de TKD ne tournent pas ») : les roues des
  pylônes ne tournaient que vues de loin — à bord (perche en main), la ligne se croyait « vue de l'intérieur » et
  sautait leur rotation. Elles tournent maintenant aussi à bord (sonde : 4 poulies sur 4 du pylône le plus proche).
- **Perche : douille, ressort, fût, piston** (« le bout ne dépasse pas par le ressort en haut ») : l'élément
  coulissant de 3,20 m remontait au repos au-dessus de l'articulation, à travers le ressort. Ressort freiné, fût gris
  de 1,90 m, tube puis piston emboîtés, chacun plus court que son logement : rentré, rien ne dépasse. 3,02 m au
  repos, 5,75 m tirée (5,97 m ressort étiré), d'après la vue éclatée Poma de remontees-mecaniques.net.
- **Câble des TKD recalé** : sur la trace damée, la ligne prenait le relief à 25 m, jusqu'à 5 m au-dessus de la
  neige affichée ; ces bosses fantômes relevaient des pylônes à 6,5 m et le câble passait à 8-9 m des hanches
  (Chardonnet, Combe Folle). Elle prend désormais le sol affiché ; la trace de la Combe Folle part du nez de la gare.
  Câble à 5 m au plus des hanches sur les 7 TKD, 6,1 m à deux sorties de gare.
- **Skis sur la carre, chaussures dans les fixations, jambes articulées** (« ton ski reste à plat dans les virages
  et la fixation a l'air articulée », puis « quand on carve, le buste reste droit, l'angle se fait au niveau du
  bassin ; il faut que la carre du ski extérieur touche aussi, donc que la jambe extérieure se fléchisse moins ») :
  l'inclinaison du virage (vitesse × rotation : nulle au changement de carres, la plus forte au milieu) incline les
  jambes et le bassin ; le buste n'en garde qu'un quart, l'angle se casse aux hanches. Chaque ski est posé sur la
  neige, sur sa carre, chaussure prise dans la fixation ; cuisse et tibia de chaque jambe vont de la hanche au haut
  de la chaussure (cinématique inverse à deux segments, genou vers l'avant et rentré dans le virage) : le bassin
  incliné met la hanche intérieure plus bas, la jambe intérieure plie davantage, l'extérieure reste plus tendue, et
  les deux carres touchent. Les bâtons suivent les mains.
- **3S : oscillation câble/cabine** (vidéo PWA, Olympique à 27 km/h : les câbles montaient et descendaient de
  ~2,5 px toutes les 0,55 s autour de la cabine suivie) : depuis le 24/11, le nuanceur fait glisser le sommet du
  porteur le plus proche jusque sous chaque cabine, mais le chariot restait posé sur le segment entre sommets fixes,
  une dent de scie tous les 4 m. Le chariot suit désormais le porteur tel qu'il est dessiné, sommets glissés compris
  (même règle que la pince des monocâbles le 27/11). Mesure image par image, caméra accrochée à la cabine comme dans
  la vidéo : écart haute fréquence des câbles de 3,7 à 1,0 px, plus de pic à 1,5-2 Hz.
- **Fornet : câble tracteur inférieur (lest) en chaînette** (« le câble tracteur en aval des cabines prend des formes
  bizarres ») : c'était une corde à 2 % de flèche quelle que soit la portée, retracée d'un bloc tous les 4 m. C'est
  désormais une chaînette à tension horizontale constante, celle du contrepoids de la gare aval : 29 mm, 3,28 kg/m,
  H = 100 kN (~10 t, à peu près 1/12 de la tension d'une voie de porteurs ; la fiche ne donne pas la tension) —
  flèche 0,4 m sur 100 m, 10 m sur 500 m, 37 m sur 960 m (calcul SageMath), retracée tous les 0,5 m. Garde au sol
  vérifiée sur toute la course : plus de 10 m.
- **3S : câbles dans les sabots de nez** (« le câble du 3S a tendance à rentrer à l'intérieur des supports qui sont
  en sortie des gares ») : deux causes. La première portée partait du nez de la gare : le porteur prenait sa flèche
  le long des 13 m où il repose sur le sabot et s'y enfonçait. Elle part maintenant du bout du sabot (porteur
  dessiné = axe du sabot à 0,000 m près). Et le caisson plein, centré sur la voie, englobait le tracteur (0,42 m sous
  les porteurs) : deux joues, une sous chaque porteur, gorge garnie au ras du câble, le tracteur file dans la fente
  sur ses galets — comme aux gares du Fornet.
- **Quais des télécabines** (« aux gares des TCD, il y a des quais à l'extérieur du virage des cabines ») : d'après
  les photos du TCD10 du Vallon (« la zone d'embarquement se situe tout le long du contour »), quai en béton au
  niveau du plancher, à l'extérieur du chemin des cabines (côté portes), de la fin du freinage au lanceur, demi-tour
  compris, nez jaune côté cabines.

## 1.81.0 — 27 novembre 2026

Retours d'essai sur la PWA (27/11/2026) :

- **TKD : rien que de grandes poulies** (« les TKD n'ont pas les petits galets des TKE sur les pylônes, que des
  grosses poulies ») : là où la montée fait un creux, une poulie de compression au-dessus du câble, dans l'axe de
  la potence comme les poulies porteuses, sans guides (la perche pend dessous, loin d'elle). Plus aucun train de
  petits galets sur un TKD.
- **Brin retour sans compression** (« sur la ligne de descente il n'y a pas de poulie de compression ; si besoin il
  n'y a pas de poulie du tout et le câble de descente passe très haut ») : le retour ne s'appuie qu'aux sommets de son
  profil (enveloppe des têtes de pylône, chaînette comprise : un pylône sous lequel le câble pendrait reprend sa
  poulie) ; aux creux, ni poulie ni bras, le câble passe au-dessus — jusqu'à 16 m au-dessus de la tête à la Combe
  Folle. Pylônes survolés : 3000 aucun, Chardonnet 3, Col du Palet 4, Combe Folle 4, Pays Désert 1, Signal 1 et 2 : 2.
- **Vraies poulies de téléski** (« fais le design d'une vraie poulie de téléski »), d'après les photos de pylônes Poma
  de remontees-mecaniques.net : Ø 1 m en support, 0,80 m en compression ; jante en U à garniture caoutchouc et joues
  évasées, six rayons plats rivés, moyeu boulonné à flasques, chapeau de roulement ; en sortie de chaque poulie
  porteuse, le petit galet jaune détecteur de déraillement posé sur le câble au bout de son levier, contacteur au
  pivot ; en compression, la tige rouge du contacteur au-dessus du câble. Les rails anti-déraillement qui écartent la
  perche sont galvanisés comme sur les photos. On voit maintenant la poulie tourner (avant : flasque plein à six
  jours identiques, qui semblait figé à 30 images/s — « rien ne tourne »), le galet détecteur aussi.
- **Perche qui quitte le skieur sous un câble haut** : depuis le relief LiDAR, le câble repasse par endroits à 6-10 m
  au-dessus des hanches (creux entre deux pylônes) et la perche s'arrêtait à 5 m. Elle se tire maintenant jusqu'à
  10,5 m, en attendant de recaler ces portées (le câble d'un TKD reste d'ordinaire vers 5 m de la neige).

## 1.80.0 — 27 novembre 2026

- **Câble qui ondule sous la cabine (PWA)** (retour d'utilisateur, vidéo iPad du 27/11/2026 au Vallon de l'Iseran) : le
  câble montait et descendait de quelques millimètres sous la pince, une dent toutes les 0,42 s à 25 km/h — un
  sommet du câble tous les 3 m. Deux corrections se contredisaient : depuis le 24/11, le nuanceur fait glisser le
  sommet le plus proche jusque sous chaque véhicule (pointe de la flèche à sa place exacte), mais la pince restait
  posée sur le segment entre deux sommets fixes (règle du 19/11). La pince suit maintenant la pointe dessinée :
  base du sommet glissé prolongée par sa pente, moins la flèche.
- **Descente à la corde en réseau** : l'hôte en descente envoyait jusqu'à 20 messages par seconde (corde à 10 Hz,
  état, remontées, file) ; sur une machine qui rattrape des images, davantage par seconde réelle, et le relais le
  coupait. Revenu sous un autre identifiant, il disparaissait pour son voisin, qui descendait en même temps que lui.
  Le jeu tient désormais le même compte que le relais, sur l'horloge réelle, un peu en dessous : la position et
  l'état des remontées cèdent la place, les messages de la corde, des commandes et de la file gardent une réserve.
- **Skis sur la pente, chevilles fléchies** (retour d'utilisateur du 27/11/2026 : « les skis ne suivent pas la pente,
  les chevilles devraient faire un truc ? ») : les skis prennent la pente du sol (jusqu'à 35° par rapport au corps),
  le corps n'en suit qu'un tiers et reste à peu près d'aplomb ; aussi en attendant la perche et tiré par le téléski,
  où les skis restaient à plat.
- **Perche de TKD refaite** (retour d'utilisateur du 27/11/2026, d'après la documentation Poma reprise par
  remontees-mecaniques.net) : douille sur le câble avec son support, son téton et son levier ajouré, trois anneaux,
  ressort freiné apparent (spires noires, tringles, frein caoutchouc) qui s'étire quand la canne est tirée à fond,
  canne télescopique grise au bout cintré, sellette noire.
- **Guides des poulies de pylône des TKD** : la perche les traversait. Les deux lisses jaunes sont à la hauteur du
  levier de l'attache et s'écartent de la jante vers le pylône ; l'attache pivote autour du câble pour passer
  dehors, comme sur la ligne.
- **Poulies et galets des pylônes de téléski qui tournent** : fusionnés avec le pylône à sa construction, ils
  restaient figés (les nœuds tournaient à vide) ; les galets des trains de compression tournent aussi.
- **Poulies « en lévitation » sur la PWA** : les pylônes allégés et les lignes lointaines de la PWA dataient d'avant
  les hauteurs de pylônes refaites le 26/11 et les nouvelles poulies des TKD. Recuits.

## 1.79.0 — 26 novembre 2026

- **Trou après le P2 des Boisses (PWA)** (retour d'utilisateur, iPad du 26/11/2026) : la fenêtre de relief fin autour
  du point de vue (PWA, maille à 50 m) refait le sol à 25 m ; le bord des pièces fines des gares, posé sur l'ancien sol,
  se décollait — fente le long du palier Brévières – Boisses. Les sommets des pièces qui dépendent du sol affiché le
  suivent maintenant, recalés par tranches avec les tuiles et posés au même échange (les jalons gardent le sol d'origine
  des pièces comme référence). Vérifié en capture (OpenGL, cran 3, fenêtre de 800 m) et au banc de la fenêtre.
- **Marais : P2 à P4 trop hauts** (« les pylônes 2, 3, 4 du Marais sont trop hauts ») : 12, 14 et 17 m au lieu de 26,
  31 et 35 m (P5 20 m au lieu de 33). Le relevage pour la garde au sol ne dépasse plus la hauteur mesurée d'un pylône,
  et le calcul des têtes ramène dans ses bornes une tête qui en sort ; l'angle au nez de gare tombe de 21 à 14°.
- **Hauteur des pylônes bornée par type d'appareil** (demande d'utilisateur du 26/11/2026 : « borne hauteur max/min
  des pylônes en fonction de chaque type de remontée, de la réglementation et de la réalité ») : téléski 4–9 m,
  télésiège fixe 5–18 m, débrayable 6–25 m (évacuation à la corde : siège à 15 m du sol en règle générale, 25 m par
  exception), télécabine 7–35 m ; une hauteur mesurée l'emporte, les pylônes de nez restent calés sur la gare. Toutes
  les lignes recalculées : Merles, Marais, Pyramides, Marmottes, Loyes, Aiguille Rouge et Percée de 30–36 m à 25 m,
  Col des Ves et Grand Pré de 23–25 m à 18 m ; aucune de ces lignes ne passe sous la garde au sol.
- **Skis posés sur la pente** (« le skieur garde ses skis horizontaux quel que soit le terrain ») : le skieur s'incline
  sur la normale du sol, lissée — en plein dans le sens des skis, à moitié en travers, 40° au plus.
- **Traces des TKD trouées (PWA)** (« les lignes sous les TKD sont bourrées de trous ») : même cause que le palier des
  Boisses ; les traces damées sont recalées de même sur le sol de la fenêtre. Vérifié en capture au Chardonnet.
- **Poulies des pylônes de TKD** (« la roue est reliée au pylône par une potence et un axe horizontal, pas un
  mécanisme de roue de puits ; des guides écartent la perche à l'extérieur de la roue ») : roue à flasque plein en
  porte-à-faux sur un axe horizontal dans l'axe de la potence (« la poulie est dans l'axe de la potence, pas en
  dessous ») : le bras arrive à la hauteur du moyeu, côté fût, le fût s'arrête au-dessus ; côté extérieur, deux
  guides cintrés tenus par une traverse sous la roue.
- **Poulies des TKD qui tournent** (« les roues des pylônes des TKD ne tournent pas ») : chaque roue tourne avec la
  ligne près du point de vue, dans le sens du câble.
- **Départ des TKD : poulie de compression au nez** (« il manque une poulie verticale au départ du TKD, sinon l'angle
  du câble est fantôme ») : le brin montée descend de la roue le long du magasin puis remonte vers le premier pylône ;
  une poulie verticale le tient par-dessus au nez, sur une potence au sol côté extérieur.
- **Téléphérique du Fornet, gare aval : on entre par le hall** (« il faut passer à travers les murs du bâtiment ») :
  le bâtiment de la machinerie fermait tout le fond du quai ; l'entrée de la façade arrière ouvre maintenant sur un hall
  qui le traverse jusqu'au quai.
- **Fornet : câble lest** (« en aval d'une des cabines, le câble tracteur descend trop bas ») : il suivait la hauteur
  du chariot point par point, flèche du porteur comprise, plus la sienne ; il est tendu en cordes de la poulie de
  tension aux pylônes puis au chariot (2 % de flèche par portée).
- **Funival, gare aval : bâtiment posé au sol** (« un bâtiment en bas du Funival est en lévitation ») : soubassement
  de béton jusqu'au terrain le plus bas sous son emprise.
- **Funival, sons** (« quand tu fermes les portes, tu lances le buzzer de 2 s puis tu fermes ; quand tu pars, le
  buzzer de départ puis tu pars ; la boucle sonore a des trous et des silences — inspire-toi du Perce-Neige ») : le
  buzzer juste avant que les portes bougent, la prise des portes avec elles, portes closes 7,5 s avant le départ
  (13 avant), le buzzer de départ jusqu'au départ. La boucle de roulement reste en fond sous les longues prises
  (départ, ralentissements, croisement), baissée comme sous tout coup, au lieu d'être effacée ; ces prises, 10 à 17 dB
  sous le roulement, sont remises à niveau (gain suivant l'enveloppe, sans écrêtage), la boucle de la gare du haut
  (−35 dB) aussi ; les boucles de quai ne sont plus éteintes à l'arrêt.
- Funival, gare du haut : le relief qui entre dans la salle n'a pas été reproduit, ni sur PC ni en rendu PWA
  (fenêtre de relief comprise) ; la correction de la fenêtre ci-dessus touche aussi la pièce de cette gare.

## 1.78.1 — 25 novembre 2026

- **Funival : sons à bord** (retour d'utilisateur du 25/11/2026 : « aucun son du Funival ») : ils ne jouaient que pour
  un skieur assis (télésièges, cabines) ; debout dans la rame, jamais. Ils suivent maintenant le véhicule où l'on est.
- **Skieur en gare** (« quand on commence à avancer, il part à la vitesse de la lumière puis ralentit ») : au départ,
  le sol est relu sous les pieds ; il gardait celui d'avant (dehors : 16 km/h) jusqu'au premier contact du quai.
- **Marcher dans les grandes cabines** (« on ne peut pas se déplacer à l'intérieur du 3S ni des téléphériques ») :
  téléphériques et 3S, on marche dans la caisse (au 3S, on se lève de la banquette), borné aux parois.
- **Tovière, arrivée** (« la barre horizontale du pylône est trop basse et ne porte rien ») : le P14 relevé à 28 m, le
  câble n'y fait plus de creux et repose sur ses galets.

## 1.78.0 — 25 novembre 2026

- **Boutons du PC harmonisés** (retour d'utilisateur du 24/11/2026 : « rajoute entre parenthèses le raccourci, mais
  que sur la version PC ; un bouton pour quitter le plein écran ; boutons en haut à gauche et en bas à droite pas du
  même style, fais le ménage ») : sur le PC seulement, chaque bouton porte son raccourci entre parenthèses
  (« COURIR (Maj) », « POSTE PN (F12) ») ; barre du haut et colonne de la 3D en Liberation Sans grasse, blanc, même
  largeur (236). Nouveau bouton FENÊTRE / PLEIN ÉCRAN (F11, aussi menu Affichage) : la vue 3D reste, hors du plein
  écran, jusqu'au retour au poste (F12). Doublons déjà retirés sur le PC : PUPITRE et MODE CONDUITE de la colonne.
- **Guide rapide** (`guide-rapide.pdf`, demande d'utilisateur du 24/11/2026 : « refais les captures et un guide
  rapide d'utilisation, pour config modeste ») : 5 pages illustrées, captures neuves en qualité Basse sans décor HD.
- Test de la fenêtre mémorisée : Qt ramène la fenêtre à la pleine largeur de l'écran virtuel de la CI (800 au lieu
  de 798).
- **Lignes posées sur le relief LiDAR** : la grille à 5 m reprend le relevé LiDAR HD (glacier fondu de 5 à 30 m
  depuis le RGE ALTI) ; hauteurs des pylônes recalculées sur ce sol.
- **Pylônes, angles et gardes au sol** (retours d'utilisateur du 25/11/2026 : « pylône 2 TCD Boisses à 45 m, trop
  haut », « Tovière en haut et TSD Tufs, angle fantôme avant la gare », « Vallon : le câble sort de la gare en angle,
  la ligne retour touche par terre au pylône 2 », « check tes pylônes bizarres, tes gardes au sol, tes angles en
  entrée et sortie de gare ») : relevé de toutes les lignes (angle du câble à chaque pylône contre la capacité de ses
  galets, garde sous chaque brin, angles aux nez des gares) ; palier commun Brévières / Boisses remonté de 1755 à
  1768 m (le sol du LiDAR et les fiches : 1766 et 1769 m ; le P2 des Boisses passe de 48 à 9 m) ; précalcul :
  l'angle pèse 10 fois plus qu'avant face à la garde, la garde est tenue sous les deux brins (sur le vrai sol, plus
  sous l'axe seul), les hauteurs ne bougent que de 4 m au plus autour des précédentes (repris de zéro, des pylônes
  montaient à 36 m) ; Leissières et Borsat ne gardent plus leurs hauteurs posées à la main sur l'ancien sol (câble
  plié de 68° au P7 des Leissières) ; batterie de galets au nez de gare dès que le câble y sort en pente, sur toutes
  les lignes (Vallon : 18° sans galet au départ). Dépassements nets : 91 → 60.
- **Funival : sons réels de la montée** (vidéo vue de l'arrière, minutages d'un utilisateur) : intérieur à quai en
  bas, buzzer et fermeture des portes (claquements désynchronisés), buzzer de départ, démarrage, croisière dehors,
  entrée du tunnel, croisière dans le tunnel, ralentissement avant l'évitement, croisement et reprise, ralentissement
  final calé pour finir à l'arrêt, gare du haut, compresseurs puis ouverture des portes. Les portes s'ouvrent 3 s
  après l'arrêt et sont closes 13 s avant le départ, au rythme de la vidéo.
- **Funival : viaduc** : poutre étroite de la largeur des rails, sans passerelle ni main courante (comme sur la
  vidéo) ; en bas, le terrain qui affleurait entre les rails est percé sous la poutre.
- **Funival : PHARES et TUNNEL** : au Funival (voisin du Perce-Neige à Val Claret), PHARES commande ses phares, plus
  ceux de la rame ; couper l'éclairage du tunnel du Perce-Neige n'éteint plus le ciel quand le skieur est ailleurs.
- **Téléphériques : sons de gare** (retour d'utilisateur : « sur le quai on entend une décélération en boucle ») :
  à vitesse constante, la marche en boucle ; au freinage, la prise du ralentissement du Fornet, calée pour finir à
  l'arrêt. Grande Motte : sa propre prise en ligne, choisie sans voix sur sa vidéo.
- **Dameuses** (retours d'utilisateur du 25/11/2026 : « le râteau devant est pas bien fait, fais des chenilles qui
  tournent », « une dameuse moderne rouge, que ce soit joli », « la fraise à l'arrière, normalement il y a une partie
  jaune ») : silhouette moderne (poste vitré à pare-brise penché, toit à rampe de phares, capot en gradins) ; lame
  noire bombée à ailes repliées, grille, couteau, bras de poussée et vérins ; chenilles larges à crampons d'acier qui
  défilent, barbotin, poulie et galets qui tournent (dans le nuanceur) ; fraise à capot et joues jaunes ; bras de
  treuil en arc.
- **Pupitre du PC** : ÉVACUER n'apparaît que lorsqu'il y a de quoi évacuer (panne grave, installation arrêtée) ;
  SERVICE AUTO quitte la colonne de la 3D quand le pupitre du Perce-Neige (EXPL. AUTO) est affiché.

## 1.77.2 — 24 novembre 2026

- **Plus d'onde sur les câbles** (retour d'utilisateur du 24/11/2026 : « sur tous les câbles je vois une onde qui se
  propage ») : la cassure sous chaque véhicule sautait d'un anneau du tube à l'autre (3 à 4 m). L'anneau le plus
  proche se cale maintenant sous le véhicule (nuanceur du câble, UV2 par anneau) : monocâbles et porteurs du 3S.
- **Galets du chariot des téléphériques** (« on ne les voit pas tourner, leur diamètre est trop grand, ils se
  touchent ») : Ø 0,31 m au Fornet, 0,26 m à la Grande Motte, et ils tournent avec la cabine.
- **Décor HD** (« une grosse zone en élévation sous le tracé du TPH de la Grande Motte », « des trous et bosses
  partout sur la piste ») : le sol de l'ancienne grille à 5 m, gardé sous chaque ligne, dépassait le relevé LiDAR de
  6 à 16 m sur le glacier fondu. Téléphériques et 3S : ce sol ne reste qu'aux gares et aux pieds des pylônes ;
  autres lignes : couloir par tronçons de 40 m, raccordé au relevé en pente douce selon l'écart (4 m par mètre, 140 m
  au plus) ; téléskis : la seule trace hors des gares. Pistes damées : relevé lissé sur ± 4 m (ornières, blocs,
  crevasses du relevé d'été), au niveau actuel du glacier. Vérifié en captures HD sous la Grande Motte, le Signal,
  le Montet et Termignon.

## 1.77.1 — 24 novembre 2026

- **Garde-corps des sièges vides relevé** (retour d'utilisateur du 24/11/2026 : « sur les TSD sans bulle et les TSF,
  ce sont les usagers qui ferment le garde-corps ; les sièges vides montent et descendent garde-corps ouvert »). Siège
  sans bulle et sans passager (ni le joueur) : garde-corps relevé tout le tour ; siège occupé : baissé en ligne comme
  avant ; sièges à bulle inchangés. GDScript et module C++ (set_sieges_vides). Corrigé au passage : un siège copié d'un
  modèle pouvait garder en cache un garde-corps « relevé » alors que la pièce était baissée, et ne plus le bouger.
- **Piques d'exploitation seulement si l'on est concerné** (« j'ai des phrases d'arrêt de remontée alors que je ne
  suis pas dessus ni en gare, je skie juste à côté ») : pannes, reprises, secours… piquaient le skieur dès qu'il était
  à 400 m d'une gare (ligne suivie). Il faut maintenant être à bord, ou dans la gare ou sa file (40 m).
- **Nouvelles piques pour toutes les phases** (« réseau ou pas, les pannes et tout le reste ; De Funès, Raymond Devos,
  le planté du bâton, le vin chaud, et le dépanneur qui a dit à distance qu'il ne fallait pas tout démonter ») :
  banque scripts/piques_bonus.gd (arrêts, resquille, embarquement, arrivée, pannes, reprise, secours, dépannage,
  évacuation, corde, réseau, nuit), et piques du funiculaire dans piques_avis.py (PC et PWA). Pastiches, pas de
  citations.
- Bancs bench_cable_immobile (GDScript et C++) : le câble des monocâbles bouge désormais au passage des véhicules ; le
  banc exige un mouvement physique (non nul près du point de vue, dans l'enveloppe P·e/8H + ΔP·x(L−x)/(L·H)) au lieu
  d'un câble immobile. Mesuré : 24 cm (TSD Grattalu), 68 cm (TCD Daille, cabines espacées de ~100 m), 22 cm (TSF).

- **Câble cassé sous chaque véhicule selon son poids réel** (retour d'utilisateur du 24/11/2026 : « la cassure sous
  le poids d'une cabine, d'un siège, selon le poids réel et la tension, me paraît faible, surtout la différence
  chargé / vide » ; « physique parfaite, recherches et calculs SageMath »). Sur les télésièges et télécabines, chaque
  véhicule portait depuis le 19/11 le poids MOYEN de son brin : même cassure pour un siège plein ou vide. Le poids
  réel de chacun (passagers dessinés compris) est rétabli. Calcul (audit_physique/physique_cables.sage, H = 300 kN) :
  cassure de 1,2° (siège de 6 vide) à 2,1° (plein), de 1,6° à 3,1° pour une cabine de 10. En un point fixe, le câble
  monte et redescend de 3 à 20 cm au passage de chaque véhicule : c'est la physique, pas un défaut.
- **Chariot des téléphériques articulé** (même retour : « le chariot doit suivre l'arrondi du câble, il est rigide ;
  les galets sont deux à deux comme aux pylônes »). Les 6 paires de galets de chaque porteur sont sur leur balancier
  et se posent une à une sur le porteur. Le poids de la cabine passe par les balanciers (une charge égale par paire)
  au lieu d'un seul point au milieu : sous une cabine pleine, le porteur décrit un arc de ~35 m de rayon (6 cm de
  flèche sur le chariot). Paires de bout inclinées de ±2,1° sous 94 passagers à la Grande Motte, ±0,75° à vide
  (calcul : 2,5° et 0,9°), arrondi inversé au passage du sabot du pylône. Porteurs dessinés avec un sommet par mètre
  (5 m avant : la carte graphique tirait l'arc en ligne droite ; écart au vrai câble < 5 mm).
- Vérifications de la physique : tension du Fornet confirmée par ses contrepoids (4 × 108 t sur moufle : 1,06 MN par
  voie, modèle 1,1 MN calé sur les traces GPS) ; 3S Olympique (porteurs de 57 mm, rupture 3 789 kN ; cabine 2 950 kg
  à vide, 5 350 kg pleine) conforme. Balancement : amortissement relevé dans la littérature ζ ≈ 0,0035 pour une
  télécabine, plus faible encore que le modèle (0,03 à 0,1) — le balancement qui dure est physique.

- **PWA : barre du haut qui se chevauchait sur iPad** (capture iPad du 24/11/2026 : « les boutons sont trop gros et
  se chevauchent »). Plus longue depuis les noms clarifiés de la 1.77.0, elle passait sous PANNE sur un écran 4:3, et
  MODE SKIEUR sur deux lignes la faisait descendre sur le panneau de la salle des machines. MODE SKIEUR tient sur une
  ligne, et la barre se réduit d'elle-même à la place qui reste entre PANNE et le bord droit (rendu 1668×1194 vérifié).

## 1.77.0 — 24 novembre 2026

- **Câbles qui « oscillent » en vue orbitale** (vidéo iPad du 24/11/2026, Olympique 3S : « on avait réglé
  l'oscillation des câbles, c'est revenu ») : mesuré sur la vidéo, le câble montait et descendait de ~50 px à
  l'écran, le chariot restant posé dessus et la cabine immobile dans l'image — c'est la cabine qui balançait sous
  son chariot, et la caméra orbitale, qui visait le skieur assis, suivait ce balancement : tout le décor bougeait.
  Elle vise désormais sa place, cabine AU REPOS (`VehiculeRemontee.vers_monde_repos`) : le monde reste fixe, c'est
  la cabine qu'on voit balancer.
- **Téléportation dans un mur ou sur un toit** : dernier contrôle une fois la gare et ses voisines construites — si
  le skieur est enfermé dans le décor ou perché à plus de 2,5 m au-dessus du relief, il est reposé à la place libre
  la plus proche au niveau du sol (30 m au plus). Banc `bench_depose_3d.gd` : toutes les remontées.
- **Course ralentie aux endroits critiques et à leur approche** : 16 km/h sur la neige ; dès qu'un ouvrage (mur,
  escalier, quai, gare, pylône) est à ~5 m devant, ou sur un sol bâti, 3,3 m/s.
- **Un seul jeu cohérent (audit d'intégration du 24/11/2026)** — « c'est encore trop split entre le pilotage du
  Perce-Neige et tout le reste » :
  - **commandes du véhicule où l'on est** : PHARES, ÉCLAIRAGE, KLAXON (touches H, C, K ; boutons au pupitre de la
    remontée, à bord seulement) agissent sur le Funival, la cabine ou le téléphérique où l'on est, et sur le
    Perce-Neige seulement si l'on y est. Ce qui a un sens : Funival phares + éclairage + klaxon (le sien) ;
    téléphériques, télécabines et 3S éclairage intérieur ; télésièges et téléskis rien (refus expliqué). Allumé ou
    éteint à la main, sinon automatique la nuit ;
  - **PILOTER** (ex-S'ASSEOIR, peu clair) : au poste du Perce-Neige on s'assoit et on conduit ; à bord du Funival ou
    d'un téléphérique, son pupitre passe en manuel et s'ouvre ;
  - **touches des jeux** : E = agir (lâcher la perche, piloter, corde, évacuer, échelle, chausser, selon l'endroit ;
    G et U restent), M = carte, V = caméra, Tab = pupitre, F9 = mode skieur / conduite ;
  - **courir par défaut à 16 km/h** dehors, sur le relief (3,3 m/s avant ; Maj pour marcher) ; sur un sol bâti
    (gares, quais, escaliers) on court à 3,3 m/s comme avant — lancé à 16 km/h contre le limon d'un escalier, il
    glissait à côté (bench_conduite) ; le pas de physique est découpé à la course ; à ski, le schuss reste à part
    (bouton SCHUSS ou Maj tenue) ;
  - **PC : la vue 3D plein écran est la vue par défaut**, en conduite comme en skieur ; le poste complet du
    Perce-Neige (vue en plan, profil, machinerie, journal) s'ouvre par F12 ou POSTE PN et se referme par F12,
    Échap ou VUE 3D ;
  - **PWA alignée** : MODE SKIEUR, ÉCLAIRAGE (ex-CABINE), CAMÉRA (ex-VUE), PUPITRE (ex-POSTE), PARTIE NORMALE /
    DÉFI / PANNES (ex-MODE …, « mode » désignant désormais skieur / conduite) ;
  - bancs : `bench_commandes_vehicule_3d.gd` ; tests : `tests/test_integration_jeu.py`.
- **Boutons du PC, audit du 24/11/2026** (« en haut à gauche ils n'ont pas la même forme qu'à droite, les noms
  ne sont pas clairs ») :
  - la barre du PC (haut gauche) est dessinée exactement comme la colonne de la 3D (170 × 64, liseré bleu,
    police 20, un seul libellé ; le raccourci est dans l'info-bulle) ;
  - **F11 et PLEIN ÉCRAN retirés** : la vue 3D plein cadre est toujours en plein écran ; F12 (ou le nouveau bouton
    **VUE 3D ⤢** du poste, qui manquait : seul le retour avait un bouton) y entre, F12 ou Échap en sort ;
  - noms : ÉCRANS → POSTE PN, SKIEUR / CONDUIRE (F9) → MODE SKIEUR / MODE CONDUITE, CONDUIRE (rame) → S'ASSEOIR,
    EXPLOIT. → SERVICE AUTO (aussi au tableau de bord de la PWA), RÉSEAU → MULTIJOUEUR, HEURE → HEURE DU JEU,
    1re / 3e PERS. → CAMÉRA (l'info-bulle dit laquelle), QUITTER (PWA) → MODE CONDUITE ; info-bulles réécrites ;
  - BOUCLE retirée de l'écran (le code et la touche B restent) ;
  - relevés de fluidité automatiques : 5 par jour au plus au lieu de 5 par version (réguliers).
- **PC, interface de la vue 3D à la taille de l'écran** (« sur un 4K 32" les boutons sont énormes ») : la toile de
  1600 × 900 étirée donnait des boutons de près de 3 cm. Le PC calcule, d'après la densité physique de l'écran, un
  facteur (0,5 à 1) pour qu'un bouton du HUD fasse ~12 mm ; la 3D l'applique (`content_scale_factor`), la barre de
  boutons et le pupitre Qt le suivent. Inchangé sur un portable ou une petite vue 3D.
- **Colonne de boutons du skieur** (« CORDE dépasse en haut ») : une seule colonne grandissait vers le haut et
  sortait de l'écran ; elle passe désormais sur une 2e colonne, à gauche, quand la hauteur manque.
- **Décor HD, première installation** : fenêtre de progression (Mo, débit, temps restant ; on joue pendant ce temps),
  puis REDÉMARRER / PLUS TARD une fois installé ; téléchargement interrompu : reprise au lancement suivant.
- **PC, plus de joystick à la souris** : affiché seulement sur écran tactile (ou au premier toucher).
- **PC, un seul poste de remontée** : le bouton POSTE de la 3D (version PWA) faisait doublon avec le pupitre du PC,
  plus complet (cadrans, pannes au choix, évacuation, acquittement). Il n'apparaît plus sur le PC ; son seul plus,
  le trajet (parcouru, reste), passe dans la télémesure et s'affiche au pupitre du PC.
- **Pupitre replié** : le nom de la remontée chevauchait la vitesse ; il est raccourci (…), comme le titre du
  pupitre déplié sous le bouton AUTO.
- **Aiguilles et valeurs du pupitre fluides** : il n'était repeint que 5 fois par seconde, et la 3D n'envoyait la
  vitesse que 5 fois par seconde. Repeint désormais à chaque image où quelque chose change (le dessin coûte 1 à
  2 ms en 4K ; 30 ou 10 images/s seulement si une machine y passe plus de 4 ou 8 ms) ; la 3D envoie en plus un
  paquet léger 30 fois par seconde (vitesse, puissance, positions du va-et-vient), interpolé au PC avec 70 ms de
  différé. Test : `tests/test_pupitre_fluide.py`.

- **Audit mémoire du module C++** : module recompilé avec les détecteurs d'erreurs mémoire (AddressSanitizer,
  UBSan), 101 bancs passés sans aucune alerte, empreintes identiques. Lecteurs du pack HD (relief, images,
  forêt) soumis à 5 000 fichiers corrompus au hasard : aucune lecture ni écriture hors limites. Seul défaut
  trouvé : `ReliefHD.decoder` acceptait un niveau négatif (décalage négatif, division par zéro) ; il le
  refuse désormais. Le pack HD reste vérifié par son empreinte SHA-256 avant toute lecture.
- **PWA, faux plantages « Error in input stream »** (Firefox, 7 rapports, un par mise à jour) : le
  rechargement qui suit une mise à jour coupait un téléchargement en cours. Le rapporteur se tait désormais
  dès que la page se recharge ou se ferme.

## 1.76.6 — 23 novembre 2026

Retours d'un essai à deux (Linux, Windows, iPad) :

- **Funiculaire en réseau, rame 1 ou rame 2** (« suivant qu'on choisit la rame 1 ou 2 à l'écran initial, on monte
  ensemble mais l'un dans la 1 et l'autre dans la 2 »). Chacun mène sa rame et son abscisse est celle de cette
  rame : l'état du funiculaire et la place des joueurs à bord partaient tels quels, sans dire de quelle rame il
  s'agissait. Tout s'échange maintenant dans le repère de la rame 1 (abscisse, vitesse, sens, numéro de rame) et
  chacun le ramène à la sienne. Le numéro de rame est aussi retenu au PC, où le simulateur l'envoie à la vue 3D.
- **Skieur laissé dans la rame** (« si l'un quitte le mode skieur pour conduire alors qu'on est tous les deux dedans,
  il devient immobile dans le tunnel et le funi part sans lui ») : hors mode skieur, le jeu ne publiait plus rien.
  Le skieur resté à bord est maintenant publié à sa place dans sa rame.
- **Phares, éclairage de la cabine et du tunnel partagés** (« si l'un éteint les phares ou le tunnel, ça doit être
  synchro chez l'autre ») : chacun publie l'état de ces trois commandes avec un compteur de changements ; le dernier
  geste l'emporte, l'hôte départage, et en arrivant dans un salon on prend l'état de l'hôte. N'importe quel joueur
  peut s'en servir, pas seulement celui qui mène le funiculaire. Au PC, la commande passe par le simulateur
  (touches H, C, J). Rien à changer au relais : l'état passe dans les messages des remontées.
- **TSF : pylône de compression à la sortie de la gare** (« le premier pylône n'était pas compression mais support,
  et trop loin : un angle fantôme après le départ »). Cause : un pylône à moins de 45 m d'une gare devient pylône de
  nez (le câble sort de la gare à l'horizontale jusqu'à lui, sans batterie de galets) ; sur un sol qui monte, ce
  porteur était rapproché de la gare puis relevé pour la garde au sol, et le câble quittait la gare en pente de 5 à
  9° sans un galet (Rogoney, Grand Pré, Cugnaï, Village). Maintenant, quand la ligne monte en quittant la gare, une
  compression tient le câble à 15 m de la gare, à sa hauteur ; le porteur des données reste à sa place et à sa
  hauteur (le changer lui-même en compression basse laissait une longue portée en creux : le pylône suivant,
  relevé pour la garde, prenait jusqu'à 32° de déviation). Un porteur collé à la gare (moins de 25 m) devient la
  compression. Même règle en haut quand la ligne plonge dans la gare (Cugnaï). Et si un pylône de nez n'a pas pu
  rester à hauteur de gare, la batterie de galets du nez de gare prend le raccord (arrivée de Rogoney, 5,4°). Lignes
  au premier pylône plus loin que 45 m (Panoramic, Col des Vés) : inchangées, la batterie de nez, en compression,
  faisait déjà le raccord. Pylônes allégés de la PWA et lignes lointaines des 11 TSF recuits.
- **Téléskis : plus de skieurs tirés sur le brin qui redescend** (« des skieurs en descente de TKE et TKD, pas
  possible de descendre avec ça »). Le brin était reconnu au signe de la position latérale de la perche, qui
  bascule là où l'axe de la ligne est décalé ou la poulie excentrée (TKD). Il l'est maintenant au sens de marche le
  long de la boucle.
- **Sonnerie avant la remise en route** (« un buzzer dans les deux gares avant la remise en route, audible autour de
  la gare et qui s'atténue en s'éloignant ; au milieu de la ligne on n'entend rien ») : télésièges, télécabines et
  téléskis à l'arrêt ne repartent qu'après 5 s de sonnerie, au poste comme en redémarrage automatique. Buzzers du
  Perce-Neige (gare basse, gare haute), joués en 3D aux deux gares, éteints au-delà de 160 m. En réseau, chacun
  sonne chez lui et la ligne part à la fin de sa propre sonnerie. Les va-et-vient gardent leur buzzer de quai.
- Funival plus lent à accélérer en réseau : pas reproduit. Le banc réseau mène maintenant un départ du Funival chez
  l'hôte : chez l'autre joueur, la vitesse suit à 0,01 m/s près (p95) pendant l'accélération, avant comme après
  cette version. Code inchangé.
- Vérifié :
  - `bench_tsf_nez_3d` (nouveau) : les 11 TSF aux deux gares, câble horizontal en sortie de gare avec pylône de nez
    (compression à 12-15 m en angle creux, ou porteur en angle saillant), sinon batterie de nez ; il échoue sur
    l'ancien code (pente de sortie 8,7 à 9,5° à Rogoney, Grand Pré, Cugnaï) ;
  - `bench_profil_lignes_3d` : plus aucune ligne à angle fantôme ; pylônes de mauvais signe 4 au lieu de 5 (le
    dernier pylône de la Cugnaï est passé en compression) ; « creux » 9 au plus (Village P3 entre, à 0,7°) ;
  - `bench_teleski_sonnerie_3d` (nouveau) : les 17 TKE et TKD, skieurs tirés tous sur le brin montant (le TKD 3000
    en avait 4 sur 9 en descente avant) ; départ 5,0 s après l'ordre, buzzer joué à la gare ;
  - `bench_reseau_rame_rangee_3d` (nouveau) : rame commune et skieur rangé dans chaque rame, rame 1 ou 2 menée ;
  - `bench_reseau_3d` : B mène la rame 2, A la 1 ; funiculaire calé à 0,00 m (p95) dans le repère commun ; tunnel
    et phares coupés par A vus par B en 0,5 s ; vitesse du Funival au départ ;
  - `bench_reseau_commandes_3d` : arrêt puis départ partagés, cabines calées à 0,5 m en 5,4 s avec la sonnerie.

## 1.76.5 — 22 novembre 2026

- **Rejoindre un salon sans clavier** (« ça ne marche toujours pas le clavier, ni sous PWA Android, ni iPad, ni
  Firefox au PC, ni dans l'appli PC : impossible de rentrer le code. Change de méthode, fais un truc simple »). Le
  panneau RÉSEAU n'a plus besoin de rien taper : un gros bouton CRÉER UN SALON, puis un bouton par salon ouvert
  (« Rejoindre <hôte> (n joueurs) »), liste redemandée au relais toutes les 3 s tant que le panneau est ouvert. La
  couleur se choisit aux boutons, le nom est facultatif (« Skieur »). Le code reste affiché et peut encore être tapé,
  en secours.
- Relais : nouvelle demande `liste`, permise seulement avant d'entrer dans un salon (au débit du seau, 400 par
  connexion au plus). Elle rend au plus 20 salons non vides et non pleins, les plus récents d'abord, avec seulement
  le code, le nom choisi par l'hôte et le nombre de joueurs. N'importe qui ayant le jeu voit donc les salons ouverts
  et peut y entrer (8 joueurs au plus par salon, comme avant). Les clients 1.76.4 entrent toujours au code. Relais
  redéployé avec les mêmes options.
- Sur tablette, un doigt posé sur un panneau plein écran (RÉSEAU, heure) ne fait plus naître le joystick : sur la
  moitié gauche de l'écran, le bouton ou le champ dessous ne recevait rien.
- Pourquoi le clavier ne marchait pas : sur iPad et Android, l'export web n'ouvre pas le clavier à l'écran
  (`html/experimental_virtual_keyboard` désactivé) ; dans le jeu Godot natif, avec souris et clavier, la saisie
  marche (sonde en rendu réel) ; sous Firefox au PC, pas reproduit ici.
- Vérifié :
  - `test_reseau_relais.py` : liste, ordre, salons pleins ou vides absents, entrée depuis la liste sur la même
    connexion, liste refusée une fois dans un salon ;
  - `bench_reseau_commandes_3d` : B, en GDScript seul comme la PWA, entre dans le salon de A par la liste, sans
    code ;
  - sonde en rendu réel (Vulkan 1400×900, OpenGL au format iPad) : bouton du salon touché au doigt sur la moitié
    gauche de l'écran, salon rejoint, FERMER au clic ;
  - relais public : liste, entrée par la liste, entrée au code d'un ancien client.

## 1.76.4 — 21 novembre 2026

- **Mode réseau : l'arrêt d'une remontée par un joueur est vu de tous** (« mon frère a demandé un arrêt que je n'ai
  pas eu, et du coup on est désynchronisés sur la télécabine de la Daille »). Reproduit avant correction
  (`bench_reseau_commandes_3d`) : l'hôte venait de toucher au poste et gardait la main une minute, l'arrêt de l'autre
  n'était exécuté que chez lui et défait 3,4 s plus tard par l'état du pilote ; loin de la Daille (pas construite
  chez lui), l'hôte la trouvait en marche en y arrivant, et la ligne repartait chez l'autre. Désormais les commandes
  du poste (démarrer, arrêter, arrêt d'urgence, réarmer, cran) partent à tout le salon (`cmd`, `a` = 2, ordre et
  cran validés par le relais) et chacun les exécute, pilote ou pas ; l'état publié par le pilote s'applique aussi à
  une ligne pas encore construite (elle naît arrêtée, sans freiner depuis la pleine vitesse) ; les véhicules sont
  calés aussi au démarrage et au freinage, et posés d'un coup à la place de ceux du pilote à la première fois après
  la construction (ligne arrêtée, ou loin de sa place : `LigneRemontee.decaler_phase`).
- **Deux sur la même perche en réseau : côte à côte** (téléski du Montet : l'autre était dessiné dans le joueur, au
  milieu de l'archet, « devant moi au lieu d'à côté »). Les perches biplaces ont deux places, de part et d'autre du
  manche (0,35 m) ; on prend l'autre place si un joueur est déjà sur la perche, et de deux partis ensemble à la même
  place, celui de plus grand identifiant change de côté. Le véhicule où l'on dessine l'autre est revu à chaque
  image (choisi une fois pour toutes, il restait faux si les véhicules n'étaient pas encore calés quand il était
  monté).
- Vérifié : `bench_reseau_commandes_3d` (A en C++, B en GDScript comme la PWA) — arrêt de B vu par A en 0,4 s, rien
  ne repart pendant l'arrêt, cabines calées à 0,5 m près 0,4 s après le redémarrage (écart final 0,03 m) ; A arrivé
  74 s après l'arrêt trouve la Daille arrêtée (40 relevés, 0 en marche), B ne la voit pas repartir ; perche
  partagée : chacun voit l'autre à sa place à 0,02 m (p95), 0,70 m en travers, sur la même perche. Relais
  redéployé (même configuration), 426 / 101 / 403 vérifiés.
- **PWA, à pied hors piste : plus de chute à travers le sol** (« au col au nord de la piste du Montet, vers les
  gorges du Malpasset, on a fini à pied, il est passé au travers et s'est retrouvé satellisé ailleurs »). Le col
  (vers 3 000 m, x ≈ 12 050, z ≈ 2 600 à 2 850 du repère du jeu) a été retrouvé sur le relief : col le plus bas
  entre la piste du Montet et le vallon du nord. Cause : sur la PWA (maille à 50 m), la fenêtre fine à 25 m suit le
  joueur et change le sol affiché, mais le sol de collision du piéton, posé avant son arrivée, restait celui d'avant
  — jusqu'à 37 m sous la neige affichée dans le secteur (sonde sur 407 000 points : 42 500 à plus de 0,7 m d'écart).
  Un joueur à pied restait alors sous la neige (vu « au travers » par l'autre), ou, quand le sol montait sous ses
  pieds, tombait : rattrapé au dernier sol sûr, retombé, puis renvoyé à la gare de départ au troisième rattrapage.
  Les formes du relief sont maintenant rangées par bloc et refaites quand le sol affiché change
  (`ReliefBuilder.sol_modifie` → `CollisionsJeu._sur_sol_modifie`) : celles à moins de 120 m du joueur dans la même
  image, en remplaçant les anciennes sans trou, les autres par tâches, les plus proches d'abord ; un joueur à pied
  dehors que le sol nouveau a laissé dessous est reposé dessus.
- Vérifié : `bench_col_malpasset_3d` (configuration de la PWA, 20 images/s, collisions étalées comme en jeu, fenêtre
  qui arrive pendant la marche) — sans la correction, 19,8 s sous la neige affichée ; avec, 0 rattrapage, 0 s sous
  le sol, sol de collision à 0,00 m du sol affiché sur 300 m autour du joueur. Sonde de tout le secteur après le
  déplacement de la fenêtre : 0 point à plus de 0,7 m (42 500 avant).

## 1.76.3 — 21 novembre 2026

- **Mode réseau sur le PC : on peut taper le code du salon** (« sur l'app PC mon frère ne peut pas taper le code de
  la session, ça fait les raccourcis à la place »). Sous Windows la vue 3D est une fenêtre enfant d'un autre
  processus : le clavier restait au pupitre, qui en faisait des commandes du skieur. Quand un champ de texte de la 3D
  a le focus, la 3D le dit au pupitre (`saisie_active`), qui lui relaie la frappe (texte, retour arrière,
  suppression, flèches, début / fin, Entrée, Échap, Ctrl+V) dans le paquet d'état ; le skieur s'arrête pendant la
  saisie. `StateReceiver.saisir` la prend dans chaque paquet reçu, pas seulement le dernier.
- **Adresse du relais remplie d'office sur le PC** (« mon frère a mis le code et a rejoint mais je ne le vois pas ») :
  le champ « Relais » était vide hors navigateur, la connexion ne partait nulle part. Par défaut : le relais public
  de la PWA (`wss://…/reseau`) ; le réglage et `--reseau=` gardent la main.
- Vérifié : banc `bench_saisie_relayee` (frappe, retour arrière, longueur maximale, Entrée, Échap), test
  `test_saisie_relayee.py` (touches relayées côté pupitre), client Godot natif connecté au relais public (salon
  créé). Non essayé sur un vrai Windows.

## 1.76.2 — 21 novembre 2026

- **Descente à la corde en réseau, chacun son tour** (« si on doit descendre à la corde en réseau, c'est chacun son
  tour, avec les commentaires qui font bien »). Celui qui doit descendre (évacuation de la ligne ou CORDE à la
  demande) se signale au salon ; l'hôte range les demandes d'une même ligne dont les véhicules sont voisins (60 m, une
  même équipe de secouristes) en files (`FileCorde` : celui qui descend en tête, puis par ordre de demande, puis
  d'arrivée au salon) et les publie. On ne part que premier de sa file et personne du groupe en descente ; en
  attendant, « Évacuation à la corde : X d'abord — à toi dans ~N s ». Un joueur parti ou coupé (muet depuis 4 s) sort
  de la file, qui passe au suivant. Sans file de l'hôte au bout de 3 s, ordre par identifiant.
- **La descente de l'autre en direct** : son pendule (ancrage, position, rotation sur soi, longueur de corde) part à
  10 Hz ; on le voit au bout de sa corde (brin porteur et brin libre jusqu'au sol), interpolé. Pendant la descente,
  l'état du joueur ne part plus qu'à 2 Hz (le relais coupe au-delà de 20 messages par seconde — c'est ce qui coupait
  le premier essai) et sans place dans le véhicule (bornée à ±40 m par le relais).
- **Piques à plusieurs** (`PiquesReseau`, `GuetReseau`, 4 s entre deux piques de corde) : la file se forme (« à vous
  l'honneur » ou « X passe d'abord »), l'autre descend pendant qu'on attend, il tourne ou balance fort (seuils sur
  son pendule : 0,5 rad/s, 7°), il touche le sol, c'est notre tour (ou on est le dernier dans le siège), la tête de
  file traîne (8 s), et au sol la comparaison des descentes (tours sur soi, balancement).
- **Relais** : messages `corde` (de tous : ligne, abscisse, phase ; en descente ancrage, position, rotation,
  longueur ≤ 400 m ; au sol tours et balancement) et `file` (de l'hôte seul, 8 joueurs au plus), schéma strict et
  bornes, essais étendus (`tests/test_reseau_relais.py`).
- **Caméra pendant la descente à la corde** (« la caméra reste derrière le skieur en 3e personne et solidaire de la
  tête en 1re ; tout le décor tourne quand on fait la toupie, et on a le vertige si on regarde en bas ») : le corps
  suspendu est incliné le long de la corde et tourné par sa torsion ; la vue prend le lacet du corps tel quel (le
  regard du joueur reste relatif) et le balancement (repère incliné le long de la corde, lissé à 12/s, sans
  tremblement), en 3e comme en 1re personne (yeux inclinés avec le corps) ; au sol, retour en douceur (3/s). Sonde,
  toupie forcée à 1,8 rad/s : écart de lacet caméra/corps, OpenGL format iPad 3e 0,35° (max 0,94°), 1re 0,51°
  (max 1,35°) ; Vulkan 3e 0,17° (max 0,48°), 1re 0,10° (max 0,35°) ; regard vers le bas : ses jambes et le sol.
- **Remontées la nuit, une fois construites** (« quand la remontée se construit c'est pas blafard mais ensuite c'est
  blafard de nuit »). Pendant la construction, la PWA montre la version cuite (lumière du jour cuite dans la
  couleur, teinte de nuit de la 1.76.1) ; ensuite, la ligne construite, et deux défauts que la 1.76.1 ne touchait
  pas, vus côte à côte au format iPad sous OpenGL (Bollin, Bellevarde, Marmottes, 23 h) : les métaux (pylônes
  galvanisés à 0,75, jantes, pinces) n'avaient plus que le ciel noir à refléter et passaient au noir — ligne
  monochrome ; les sièges allégés prenaient la lueur chaude des cabines éclairées et viraient au beige pâle, leurs
  assises bleues comprises. Désormais la part métallique des pièces des remontées baisse avec la nuit (×0,2 en
  pleine nuit, rendue le jour) et les véhicules ouverts (sièges, perches) et les pylônes allégés ont leur propre
  matériau, à la teinte des pylônes, sans lueur ; les cabines la gardent. Banc `bench_nuit_construite_3d` :
  pylône éclairé à 113 % de sa version cuite (43 % avant), assise bleue saturée comme de jour, matériaux des
  sièges et des cabines, métaux rendus à midi.
- **Bancs** : `bench_reseau_corde_3d` (relais réel, A avec le module C++ hôte, B en GDScript seul, à bord du même
  siège de Grattalu arrêté en urgence : A puis B, jamais les deux à la fois ; corde de A vue par B à 0,006 m p95 ;
  A se déconnecte en pleine descente, B part aussitôt), `bench_piques_reseau` (files, ordre, oubli, piques de corde
  à plusieurs).

## 1.76.1 — 21 novembre 2026

- **Piques du mode réseau** (« rajoute des phrases sarcastiques pour le réseau ») : nouvelle banque bilingue
  (`piques_reseau.gd`, 14 genres, plus de 45 piques, « {nom} » remplacé par l'autre joueur) — arrivée, départ,
  coupure, reconnexion, forte latence, l'autre très loin ou qui vous frôle, même siège ou même cabine, l'autre qui
  pilote votre remontée ou déclenche un arrêt d'urgence, l'autre beaucoup plus rapide, seul trop longtemps,
  changement d'hôte. `GuetReseau` décide (logique pure) : événements en file, déclencheurs sur passage de seuil et non
  tant qu'il dure, 10 s au moins entre deux piques réseau, répit propre à chaque genre ; tirage sans redite
  rapprochée (PNQuips).
- **Piques de la descente à la corde** sur la physique réelle du pendule : balancement (corde à plus de 5° de la
  verticale), tournoiement (plus de 0,3 rad/s), rebond au palier (tension au-delà de 1,3 fois le poids), vent
  (plus de 7 m/s), temps passé suspendu (plus d'une minute) ; une fois chacune par descente, 8 s entre deux, rien
  pendant les 3 premières secondes.
- **Le skieur du réseau se reconnaît** parmi les skieurs automatiques (« on identifie bien l'autre skieur du réseau
  vs les skieurs auto ? ») : tenue à sa couleur (veste et casque unis, empiècements blancs en dossard, veste un peu
  lumineuse — nuanceur des skieurs, graine à alpha négatif), étiquette nom + distance de taille fixe à l'écran,
  chevron à sa couleur au-dessus de la tête (vu à travers le décor, grossi avec la distance), balise verticale au-delà
  de 80 m, anneau au sol à ski, et hors champ une flèche au bord de l'écran avec son nom et sa distance.
- **Carte** (« rajoute position autres skieurs sur la carte ») : les joueurs du réseau y sont dessinés par-dessus
  tout, flèche à leur couleur dans leur direction et nom, avec un repère sur le bord quand ils sont hors cadre ; les
  skieurs automatiques des pistes y paraissent en petits points discrets (relus 3 fois par seconde, 60 au plus).
- **Remontées la nuit sur la PWA** (« les sièges sont monochromes, les pneus et tout, les pylônes aussi ») : les
  matériaux non éclairés des remontées (lignes cuites, véhicules et pylônes allégés) prenaient la teinte bleue et très
  sombre du décor nocturne, qui éteignait rouges et jaunes ; leur teinte est maintenant neutralisée la nuit et relevée
  à un plancher de luminosité (`CycleJour.teinte_remontees`). Vérifié en capture OpenGL au format iPad et en Vulkan ;
  l'effet exact sur l'iPad reste à confirmer.
- **Bancs** : `bench_piques_reseau` (banques, déclencheurs, seuils, écarts, file, piques de la corde sur une descente
  simulée, identification : étiquette, chevron, balise, anneau, indicateur hors champ seulement hors champ) ;
  `bench_carte_joueurs_3d` (points des skieurs des pistes plafonnés, joueurs avec leur cap).

## 1.76.0 — 21 novembre 2026 — Mode réseau

- **Toutes les remontées calées entre joueurs** (« cale tout », 21/11/2026). Chaque remontée a un **pilote**, l'hôte
  du salon par défaut ; il publie deux fois par seconde l'état de celles qui tournent chez lui, et chacun ne retient
  que celui du pilote :
  - état d'exploitation (marche, arrêt, arrêt d'urgence — avec l'onde du câble —, réarmement), cran, plafond des
    pannes, pour toutes ;
  - débrayables, pinces fixes, téléskis : marche du temps ajustée jusqu'aux mêmes places ; **tronçons jumelés Bollin /
    Fresse** compris, calés sur le tronçon haut (calés sur le bas, les sièges du haut pouvaient rester décalés d'un
    siège du bas, l'autre solution du jumelage : 30 m d'écart mesurés) ;
  - **téléphériques et Funival** : état complet (position, vitesse, sens, quai ou route, temps de quai, portes) ;
  - **funiculaire Perce-Neige** : position de la rame, sens, portes, urgence ; chez les autres joueurs, la rame suit,
    sa physique locale suspendue.
  - Passager à bord : même véhicule et même place chez l'autre — par son numéro pour les va-et-vient, par la rame
    (même place dans la rame) au funiculaire.
- **Pilotage partagé** : une commande au poste ou au pupitre (ExploitationRemontee.commande), ou mener le
  funiculaire, demande la main sur la remontée ; l'hôte l'accorde si personne d'autre n'y a touché depuis une minute
  et publie les pilotes ; le geste n'est pas défait le temps de la réponse (1,5 s). Relais : nouveaux messages `cmd`
  (relayés à tous ; seul l'hôte arbitre) et `pilotes` (de l'hôte seulement) ; état des remontées accepté de tout
  joueur du salon, schéma strict (8 champs bornés, 16 remontées par message, 8 nombres propres au genre de ligne),
  place dans un véhicule jusqu'à ±40 m (rames). Relais redéployé, mêmes options de sécurité.
- **Banc** `bench_reseau` étendu (A avec le module C++, hôte ; B en GDScript comme la PWA), relevés sur une grille de
  temps commun après 20 s de mise en route : funiculaire 0,00 m, Funival p95 0,13 m, TPH Grande Motte p95 0,12 m,
  Bollin p95 0,55 m, Fresse p95 0,35 m, Grattalu p95 0,08 m ; arrêt d'urgence de Grattalu par A vu par B en 1 s ;
  arrêt du TPH par B (pilote accordé par l'hôte) vu par A en 1 s. Essais du relais : `cmd`, `pilotes`, nouvelles
  bornes.

- **Skier à plusieurs, PC et tablette dans le même salon** (demande d'utilisateur du 21/11/2026 : « un mode réseau
  que je puisse skier avec mon frère, intercompatible PWA / PC », « de n'importe où sur terre », « sécu max »).
  Bouton **RÉSEAU** du skieur : nom, couleur, **CRÉER** (un code de 8 caractères, affiché XXXX-XXXX, à donner) ou
  **REJOINDRE** (saisir le code), QUITTER LE SALON. Au PC, l'adresse du relais se règle dans le panneau (gardée dans
  les réglages de l'utilisateur, hors du dépôt) ou par `--reseau=URL` ; dans le navigateur, `/reseau` de l'origine
  de la page (wss:// en https).
- **Relais** (`reseau/relais/`, Python asyncio + `websockets` figé) : il ne calcule rien du jeu, il redistribue
  l'état de chaque joueur aux autres du salon et donne l'heure commune. Sécurité : salons à code aléatoire (alphabet
  sans ambiguïté), jeton HMAC de l'hôte (reprise après coupure), 8 joueurs par salon, 200 salons au plus, salons vides
  expirés après 10 min ; schéma strict (chaque champ typé et borné, message reconstruit, rien d'autre relayé), 1 Ko
  par message, 20 messages/s (rafale 30) puis coupure, 8 connexions par adresse, 400 au total, origine web vérifiée,
  entrée exigée dans les 10 s, ping 20 s ; ne journalise que des compteurs (aucune adresse, aucun nom, aucun code).
  Conteneur : utilisateur sans droits, système de fichiers en lecture seule, aucune capacité, pas de nouveaux
  privilèges, 128 Mo, ½ cœur, 64 processus.
- **Jeu** (GDScript seul, PWA comme PC : `ReseauClient`, `SkieursDistants`, `PanneauReseau`) : état envoyé
  10 fois par seconde (position, cap, vitesse, posture ; à bord : ligne, véhicule, abscisse, place) en temps commun
  (décalage pris sur l'échange d'horloge au plus court aller-retour) ; les autres sont dessinés 0,12 s en retard,
  interpolés (extrapolés 0,3 s au plus), habillés à leur couleur, leur nom au-dessus, en point sur la carte ; à bord,
  posés dans le véhicule de NOTRE ligne le plus proche de leur abscisse. **Remontées calées** : l'hôte diffuse
  chaque seconde l'abscisse d'un véhicule en ligne des lignes proches de lui, chacun ajuste de ±25 % au plus la
  marche du temps de la même ligne (`LigneRemontee.facteur_temps`) — mêmes véhicules aux mêmes places (modulo
  l'espacement ; lignes jumelées et va-et-vient exclues). Hors réseau : rien de créé, coût nul.
- **Mesuré** : `bench_reseau` lance le relais et deux jeux sans écran en temps réel (A avec le module C++, hôte ;
  B en GDScript seul, comme la PWA). A skie 14 s à 10 m/s puis s'assied sur un siège du TSD de Grattalu : B le
  dessine à 0,03 m (médiane), 0,05 m (p95) à ski ; à bord, 0,03 m (médiane), 0,12 m (p95), toujours dans un de ses
  sièges. `tests/test_reseau_relais.py` : schéma, bornes, débits, salons, expiration, et un échange réel (deux
  clients, mauvais code, message trop gros, débit dépassé).

## 1.75.5 — 21 novembre 2026

- **Funival : le « bloc » qui bouchait la vue à bord** (vidéo iPad du 21/11/2026, départ de La Daille : grands
  aplats gris, marron, roses devant la caméra). C'étaient les **passagers dessinés** de la rame : on y entre à pied
  et ils occupent leurs places, y compris celle du skieur — un blouson, des skis, un visage vus à 10 cm remplissaient
  l'écran. Les passagers à moins de 1,1 m de la caméra ou du skieur sont désormais repliés (rames du Funival et
  cabines des téléphériques, `VehiculeRemontee.degager_passagers`), les autres restent à leur place. Sonde
  `_sonde_funi_pax` (GDScript seul, OpenGL, format iPad) : 15 passagers écartés par maillage autour du point de vue,
  la vue vers l'aval dégagée du départ à 43 km/h. De nuit, les vitres de la rame ne luisent plus vues de l'intérieur
  (la lueur des vitres éclairées ne s'éteignait que dans une cabine où l'on est « à bord », jamais dans le Funival où
  l'on entre à pied).
- **Sièges figés au milieu de sièges qui marchent, PWA** (vidéo iPad du 21/11/2026, gare aval de Bellevarde : une
  pile de sièges immobiles à la sortie de la gare, les sièges en marche passant au travers). Les sièges vus de loin
  sont des instances allégées tassées au début d'un tampon, avec une table place → véhicule ; écrite
  `(_lod_qui[k] as PackedInt32Array)[place] = i`, la conversion modifiait une COPIE du tableau compact : la table
  restait à zéro, et chaque retrait d'un allégé déplaçait les données du dernier dans la place libérée sans prévenir
  son véhicule — l'instance déplacée restait dessinée, figée. Aussi au PC sans carte dédiée (mode allégé). Sonde
  `_sonde_bellevarde` : 8 instances figées à 63-133 m du skieur avant, 0 après (chacune à 0,0 m de son siège).
  `bench_vehicules_lointains` passe maintenant par les niveaux allégés comme la PWA (`LigneRemontee.lod_force`) et
  vérifie la table : il échoue sur l'ancien code (Grattalu, Tichot, Col des Ves) et passe sur le nouveau.
- **Intérieurs des gares la nuit, PWA** (photo iPad, gare du 3S : « blafard »). Une gare ouverte n'est pas un
  bâtiment pour le relief : le skieur y était « dehors », sous la lumière grise de la nuit. Sous le toit d'une gare
  de remontée (emprise du quai, `EclairagesNuit.sous_un_toit`), c'est un abri : lumière intérieure chaude (plus
  saturée sur la PWA), vitres de la gare non luisantes vues de dedans, et des réglettes lumineuses aux plafonniers des
  quais (allumées la nuit, sans vraie lumière).
- **Descente à la corde : vraie physique** (`PenduleCorde`). L'évacué est une masse de 80 kg au bout d'une corde
  statique (3 % d'allongement sous son poids, raideur EA/L) qui se dévide au descendeur : balancement dans les deux
  plans (période 2π√(L/g)), lancé par le départ du siège et entretenu par le vent, amorti par l'air et la corde ;
  tournoiement sur soi-même (corde vrillée, rappel GJ/L, amorti) ; secouriste qui tient la corde le temps que le mou
  se tende, file à 0,9 m/s, marque un arrêt à 1,2 m du sol (petit rebond) puis pose. Euler semi-implicite à pas fixe
  de 1/240 s, en GDScript (la PWA n'a pas le module). Brin porteur incliné de l'ancrage à l'évacué, brin libre jusqu'au
  sac à corde. Banc `bench_pendule_corde` : période 6,44 s mesurée pour 6,44 s théorique à 30 et 60 i/s, amplitude
  0,39 → 0,09 m en 60 s, tournoiement ≤ 1,2 rad, balancement ≤ 7° sous le vent, rebond à 1 140 N pour 785 N amorti
  en 8 s, aucune divergence au pas de 1/15 s (×4) ; `bench_evacuation_corde` repasse (0,78 m/s de moyenne).
- **Carte bornée au domaine** (demande du 21/11/2026) : on ne la fait plus glisser hors de l'emprise des remontées
  (plus 600 m de marge), à la souris comme au doigt, et le dézoom s'arrête quand la carte couvre le domaine dans son
  sens le plus court. Banc `bench_carte_bornee`.
- **PC : choix de la carte graphique** (menu Affichage → Carte graphique : automatique, intégrée, dédiée), pour un PC
  dont la carte dédiée plante : « intégrée » lance la 3D sur le circuit graphique du processeur (`--gpu-index` de
  l'adaptateur intégré lu par `vulkaninfo`, sinon repli OpenGL), et la 3D se règle comme sur une puce intégrée ;
  jamais de rendu logiciel. Retenu dans les réglages, pris au prochain lancement. Tests `tests/test_carte_gpu.py`.

## 1.75.4 — 21 novembre 2026

- **Funival, rame : rambarde en travers de la porte ouverte** (retour d'essai PWA du 21/11/2026, gare amont). Deux
  pièces barraient les baies : la lisse rouge en long, à 1 m du plancher, courait d'un bout à l'autre de la caisse à
  travers chaque porte, et l'arceau rouge de chaque baie était posé DANS l'ouverture, à 0,34 m du flanc, sur sa
  moitié aval. La lisse est coupée au droit de chaque porte ; l'arceau devient un montant contre le jambage aval,
  hors du passage.
- **Funival, bout amont : barres rouges et tête du skieur à travers la vitre** (même essai, en marche). Le nez fuit de
  1 m vers l'intérieur en montant : le cadre de barres du dernier palier amont (poteaux de 2,25 m) était posé
  au-delà du haut du nez, et les parois de bout de la collision, à mi-recul, laissaient la tête et la caméra sortir
  par le pare-brise. Plus de cadre au dernier palier (son bord amont est le nez) ; parois de bout au droit du haut
  du nez.
- **Relief : un Shader par code source** (même essai : contexte WebGL perdu après 22 min, 922 programmes ; gels de
  3,9 s aux Tufs et 3,1 s près du Funival, « après le script »). Sur la PWA, chaque pièce fine des gares, posée à
  l'arrivée du skieur, recevait un Shader neuf au code identique : un programme de plus à compiler (plusieurs
  secondes sur iPad) et à garder. Les pièces partagent maintenant le Shader du relief. Export web sous WebKit,
  skieur posé à une remontée toutes les 25 s : 723 programmes après 30 min avant, 364 après.
- **PC : masque des gares retenu par les pièces** : copié du matériau du relief, chaque pièce gardait en vie le
  masque des gares (2048², 4 Mo) du moment, remplacé à chaque pièce posée ensuite. Sonde de mémoire (OpenGL,
  cran 5, une remontée toutes les 25 s) : +5 Mo de textures par gare visitée sans plafond (132 → 527 Mo en
  20 min) ; après, stable (250 Mo) passé les premières gares. Une pièce ne lit pas ce masque : il n'y est plus.
- Banc `bench_relief_programmes` : deux pièces de la PWA partagent leur Shader, aucune pièce ne tient de masque.
- Pack lointain web recuit pour l'Olympique (galets de sabot relevés).
- Reste : sous WebKit, le nombre de tampons croît encore avec les remontées visitées (7 000 → 26 600 en 30 min,
  160 Mo) — caches de modèles et de textes par ligne ; non traité.
- **3S : galets du chariot sur les porteurs DESSINÉS** (retour d'essai PWA du 21/11/2026, vidéo de l'Olympique :
  « tu vois bien le câble qui bouge sous les galets »). Le nuanceur creuse les porteurs sous chaque cabine en ne
  déplaçant que les sommets du tube (tous les 4 m en ligne) et la carte graphique trace un segment droit entre eux,
  alors que le chariot, droit, était posé sur la flèche du tracteur (sommets tous les 3 m) et incliné à la pente du
  câble non chargé : au fil du passage du creux d'un sommet à l'autre, les galets passaient de 7,5 cm sous le
  porteur à 5 cm au-dessus. Chaque demi-chariot est maintenant posé en ligne sur le porteur dessiné, à sa place et
  dans sa pente (`y_porteur_dessine`, `point_porteur`), à toute distance où la cabine est posée : écart galet ↔
  porteur 0,5 cm au plus (mesuré perpendiculairement au porteur, 30 s, cabines à moins de 250 m).
- **3S : tracteur posé sur ses galets de pylône** (même vidéo : « t'as vu le décollement des galets du pylône du câble
  tracteur, pas réaliste »). Deux défauts : les appuis de la flèche étaient centrés sur le pylône alors que la poutre
  de sabot de l'ouvrage (P3) est décentrée — un bout du sabot restait dans la portée, porteurs et tracteur creusés
  jusqu'à 0,39 m sous lui (bouts réels `bouts_sabot_3s` pour les appuis, les appuis du tracteur et le pas fin des
  porteurs) ; et la pince levait le tracteur de 0,28 m au-dessus des galets du sabot, en S raide sur un mètre. Les
  galets du sabot sont maintenant à la hauteur de la pince moins 4 cm (`LEVEE_SABOT_3S`), que la pince franchit
  en ne levant le câble que de ces 4 cm, et le tracteur redescend en douceur sur 8 m de part et d'autre jusqu'à la
  hauteur des cavaliers (`surhausse_tracteur_3s`). Tracteur ↔ galets de sabot : 0,39 m → 0 hors pince,
  0,28 → 0,04 m au passage d'une pince.
- Bancs `bench_galets_3s` et `bench_galets_3s_noyau` (Olympique, 30 s en marche) : galets du chariot ↔ porteur
  dessiné ≤ 2 cm ; tracteur ↔ galets de sabot ≤ 3 cm hors du passage d'une pince, ≤ 5 cm à son passage.
  Non vérifié à l'image : en vrai rendu, l'Olympique n'a pas fini sa construction pendant les essais.
- **Funival et téléphériques : rame et cabines disparues** (retours d'essai PC du 20/11/2026 : en gare amont du
  Funival, « il est où le wagon ? » ; au Fornet, « la cabine est invisible »). La 1.75.3 cachait les véhicules d'une
  ligne mise au repos (skieur loin) et seule l'étape GDScript des lignes à câble les remontrait. Le Funival et les
  deux téléphériques (Fornet, Grande Motte) ont leur propre boucle et n'y passaient jamais : une fois la ligne mise
  au repos, rame et cabines restaient cachées pour de bon, à quai comme en ligne, avec et sans le module C++. Ces
  lignes ne cachent plus leurs véhicules au repos et remontrent d'un coup ceux qui l'avaient été.
- **Télécabines avec le module C++** : une ligne mise au repos pendant que son noyau n'était pas encore prêt
  (construction) cachait ses véhicules, que l'étape du noyau ne remontrait pas — la Daille entièrement invisible au
  retour du skieur. Ils sont remontrés dès que le noyau reprend.
- Banc `bench_vehicules_retour` : le skieur va loin (Solaise, Lac de Tignes), puis au Funival, aux deux
  téléphériques (mise au repos forcée à l'arrivée) et à une télécabine ; aucun véhicule ne doit rester caché
  « parce que loin » près du skieur. Il échouait sur la 1.75.3 (rame du Funival et cabines du Fornet et de la Grande
  Motte invisibles ; avec le module, la Daille aussi).
- **Écran très défini (plus de 2560×1600) sur carte dédiée modeste** (relevés du portable 4K : GTX 1050 Ti Max-Q,
  écran 4K, parti au cran 5, 30 i/s) : la résolution du rendu 3D baisse avant les effets — rendu 85 %, puis 70 %
  (FSR 1), puis seulement l'éclairage indirect, le MSAA, le brouillard, le halo, la cadence à 30 i/s. Départ à 70 %
  avec tous les effets pour une carte de 4 Go, à 85 % pour 6 Go. Les écrans jusqu'à 2560×1600 gardent l'ordre
  habituel (jamais sous 85 % avant le cran 6), une carte puissante en 4K reste au cran 0 à 100 %. Banc
  `bench_ordre_4k` (machines simulées : portable 4K, PC fixe 4K, 1440p, PWA simulées).
- **Relevé de fluidité : état du décor** — relief fin et son pas (5 m, 2,5 m, 1 m), pack HD (niveau), repli du
  relief fin en cours, échelle du rendu 3D (FSR). « Mon relief est-il au détail max ? » a maintenant sa réponse dans
  le relevé.
- **Sièges figés au loin avec le module C++ (PC)** : sur une ligne mise au repos, les nœuds visibles au moment du
  repos — et ceux que `set_lointains` remontrait après, ou la fin de construction — restaient dessinés, figés (les
  60 sièges de Bollin, une partie sur deux). Le repos cache maintenant les véhicules dans les deux chemins, un tronçon
  jumelé qui attend son jumeau aussi, et les lignes au repos sont repassées une à la fois toutes les 2 s. Nouveau
  banc `bench_vehicules_lointains_noyau` (même banc, avec le module) ; les deux passent.
- **Chariot du 3S articulé** (retour d'essai du 20/11/2026 : « le chariot du 3S s'articule longitudinalement pour
  que les galets roulent dans le support courbe du demi-tour de la gare ») : deux demi-chariots, avant et arrière,
  portent chacun les balanciers de leur bout ; en gare, chacun suit le rail à sa place et dans sa tangente, le corps
  et la pince restent au milieu. Écart galet ↔ rail dans le demi-tour : 14,3 cm avec le chariot rigide, 2,2 cm
  maintenant (sonde `_sonde_3s_rail`, 2 282 mesures).
- **Câbles en ligne immobiles** (retour d'essai PC 1.75.3 : « oscillation de 1 Hz d'environ 10 cm de tous les câbles
  en ligne ») : mesuré sur la 1.75.4, rien ne bouge — câble dessiné filmé d'une caméra fixe en milieu de portée
  (TCD, TSD, TSF, avec et sans module) : 0,5 mm crête à crête, rien vers 1 Hz ; vu d'un siège à bord, câble 20 et
  60 m devant : ≤ 2 cm, balancement du siège à 0,3 Hz seulement. Nouveau banc `bench_cable_immobile` (et
  `_noyau`) : flèche dessinée en six points fixes, deux brins, 20 s en marche, sur Grattalu, la Daille, les Almes,
  l'Olympique et la Grande Motte — monocâbles 0,0 mm, 3S et téléphérique sans aller-retour rapide (porteurs creusés
  lentement sous chaque cabine qui passe). Si l'oscillation se voit encore, une capture vidéo dira où.

## 1.75.3 — 20 novembre 2026

**Plein écran du PC, mode skieur** (retour d'essai, écran 4K : « adapte tes boutons à la résolution de l'écran, tu me mets deux postes de conduite, les fenêtres je peux pas les déplacer ») :
- **Boutons du PC à l'échelle de la 3D** : la colonne PLEIN ÉCRAN, PUPITRE, ÉCRANS, CONDUIRE, VUES, PAUSE, AIDE recouvrait le poste du skieur. Elle devient une rangée en haut à gauche, dans la bande libre au-dessus du compteur, du poste et de la carte. Sa taille suit l'échelle de l'interface de la vue 3D (toile de 1600 × 900 étirée à l'écran), pour garder les mêmes proportions en 4K, 1440p et 1080p.
- **Un seul poste de conduite à la fois** : ouvrir le POSTE du skieur cache le pupitre en surimpression du PC, et déplier le pupitre (Tab, bouton PUPITRE) ferme le POSTE. En skieur, le pupitre se place à gauche, à la place du poste : à droite, il recouvrait la carte des pistes.
- **Fenêtres déplaçables** : le POSTE du skieur se tire par son fond ou son titre, à la souris comme au doigt (`GlisserPanneau`). Le pupitre en surimpression se tire par son en-tête ; un toucher sans glisser le replie ou le déplie toujours. Les deux restent dans l'écran. Le POSTE rétrécit s'il est plus haut que l'écran : une panne l'allongeait sous le bas de l'écran.
- Sur la PWA, un doigt posé sur le POSTE ne fait plus naître le joystick.
- Vérifié par captures en vrai rendu à 3840 × 2160, 2560 × 1440 et 1920 × 1080 (Vulkan), et à 1668 × 2388 (OpenGL, format iPad). Les rectangles des fenêtres du PC sont calculés comme le client et ne chevauchent rien.

**Plus d'oscillation verticale des câbles à ~1 Hz** (retour d'essai : « c'est relou ton oscillation verticale de 1 Hz de tous les câbles, enlève ce truc ») : la flèche locale par véhicule des monocâbles, ajoutée en 1.74.2 (`zone_locale`), est coupée. Le câble se cassait à chaque pince et se relevait entre deux pinces. En un point fixe, il montait et descendait à chaque passage de véhicule. Le câble ne porte plus que le poids réparti, immobile en marche normale. Le code reste en place, éteint, et le noyau C++ suit par le même indicateur, sans recompilation. L'onde d'arrêt d'urgence reste. Sonde sur la TCD10 de la Daille et le TSD6 Grattalu, avec le noyau C++ comme en GDScript seul : au milieu d'une portée, le câble avait une amplitude de 0,78 m, il n'en a plus aucune. L'écart pince − câble est nul, et l'accélération verticale des pinces tombe de 17 m/s² à 0,02 m/s² (99e centile).

**Trous dans le relief de la PWA** (retour d'essai sur tablette Android, autour de Borsat et des Marmottes : « des trous partout ») : autour de la caméra, la PWA redécoupe le relief à 25 m sur 800 m. Elle refaisait les tuiles touchées une à une, chacune affichée dès qu'elle était prête, et changeait aussitôt les altitudes, qui sont aussi le sol du skieur. Pendant la reprise, une tuile refaite et sa voisine pas encore refaite n'avaient plus les mêmes hauteurs sur leur bord commun : des fentes jusqu'à 1,7 m de haut, à chaque reprise (tous les ~270 m), d'autant plus longues que l'appareil est lent. Maintenant les nouvelles altitudes vont dans des copies, les tuiles sont bâties dessus et gardées à part, et tout est échangé dans la même image. Une sonde à 10 m/s, de l'arrivée de Tovière à Borsat puis aux Marmottes et retour, mesurait 15 relevés avec fente, jusqu'à 4,6 m : il n'y en a plus aucun. `bench_relief_fenetre` se relance lui-même au cran 5 avec la fenêtre de la PWA, et vérifie à chaque image de reprise qu'aucune fente n'apparaît et que le sol du skieur ne bouge pas avant l'échange. Avec l'ancien code, il échoue : fente de 11,3 m, sol décalé de 23 m.

**Skieurs des pistes penchés du bon côté** (retour d'essai : « tes skieurs automatiques ne s'inclinent pas du bon côté dans les virages ») : l'inclinaison avait le mauvais signe, ils penchaient vers l'extérieur. Nouveau banc `bench_skieurs_virage` : il compare, image par image, l'axe du corps et l'accélération en virage. Résultat : 99,3 % des relevés penchés vers l'intérieur, contre 0,7 % avant.

**Véhicules au loin sur la PWA** (« les sièges et les cabines s'empilent, certains avancent, d'autres restent figés en milieu de ligne ») : c'est le chemin GDScript, celui de la PWA sans module, qui était en cause.
- Au-delà de la portée des véhicules, un véhicule n'était plus posé mais restait affiché à sa dernière place. Tous ceux qui passaient la limite s'y empilaient : à Tichot, Grattalu ou au Col des Ves, des paires de sièges à moins de 2 m.
- Une ligne trop loin pour être avancée gardait ses véhicules visibles et figés, même quand elle n'avait jamais roulé depuis sa construction.
- Maintenant les deux cas sont cachés et reparaissent à leur place. Nouveau banc `bench_vehicules_lointains`, en GDScript seul, 90 s : aucun véhicule figé, aucun empilé, comme avec le noyau C++.

**Bollin et Fresse couplés** : les deux tronçons jumelés s'échangent leurs sièges à la gare intermédiaire, où leurs brins se croisent. Ils ont maintenant un seul régime :
- même cible, la plus basse des deux ;
- même montée en vitesse au démarrage ;
- au freinage, celui qui freine le moins prend le régime de l'autre.

Un arrêt d'urgence, un arrêt normal, une consigne ou une panne sur l'un arrête l'autre au même régime, en C++ comme en GDScript. Avant, un arrêt d'urgence de Fresse laissait Bollin à pleine vitesse. Nouveau banc `bench_jumelage` :
- arrêt d'urgence de Fresse ;
- réarmement et redémarrage ;
- arrêt de Bollin ;
- à chaque image, au plus 0,5 % d'écart de régime et 3,6 m au moins entre deux sièges.

**Retours PC** :
- **Boutons en double** : VUES est retiré de la barre de la fenêtre, la 3D a VUE LIGNE. QUITTER est retiré de la 3D sur le PC, la barre a CONDUIRE.
- **Pupitre du funiculaire** : en skieur, loin du Perce-Neige et de toute remontée, le pupitre en surimpression du funiculaire (INVERSER, PHARES, CABINE, TUNNEL…) et son bouton PUPITRE ne s'affichent plus.
- **POSTE** : un seul poste de conduite à la fois, comme décrit plus haut.
- **Plein écran en conduite** : quand le clavier est dans la fenêtre 3D, F11, F12 et Tab passent maintenant aussi au PC en conduite, pas seulement en skieur.
- **Ciel de nuit** : plus de nuages du crépuscule civil à la nuit, le ciel est dégagé pour les étoiles.
- **Lune** : terminateur net, un peu dentelé. Mers placées comme sur la face visible, avec un grain de cratères, Tycho et Copernic. Léger assombrissement du bord. Lumière cendrée bleutée, plus visible au croissant.
- **Funival** : on y monte à pied, sans être « assis à bord », donc les vues de la ligne ne s'ouvraient jamais (« je suis enfermé dedans »). Maintenant VUE LIGNE y propose orbite, tunnel (sur la voie, 30 m devant la rame), gare (sur le quai d'arrivée), et dehors travelling et drone. Sous terre, la caméra reste dans le tube, au lieu d'être remontée au-dessus du relief.
- **1re personne** : debout, le corps est coupé aux hanches. En glisse, en schuss ou en chasse-neige, le buste penché passait sous l'ancienne coupe et la tête apparaissait, énorme, devant la caméra.

## 1.75.2 — 19 novembre 2026

**Film blanc dans la gare amont du Funival** (retour d'essai PWA, capture de l'iPad) : une nappe de neige traversait la salle sur les 14 m du haut du quai, jusqu'à 1,5 m au-dessus des marches. Le véhicule y était coupé à mi-hauteur. Cette neige venait de la grille fine du relief, autour de la caméra. Cette grille ne voit pas les trous des pièces fines. Elle gardait donc le terrain d'origine, remonté au niveau du plancher du bâtiment sur 10 m de fondu. L'intérieur de la salle est maintenant percé dans toutes les surfaces du relief : tuiles, pièces, grille fine et anneaux. C'est fait par 4 volumes qui suivent la pente (`ReliefBuilder.percer_volume`, comme la tranchée du portail), et la limite passe de 8 à 12 volumes. Vérifié par captures en OpenGL et en Vulkan : quai, escalier, bouche du tube, bâtiment et terrain dehors.

## 1.75.1 — 19 novembre 2026

Retours d'essai de la 1.75.0 sur la PWA (iPad) et relevé de fluidité.

**Gels à la tombée de la nuit sur la PWA** (relevé : 4,2 s puis 3,4 s, « après le script ») : sur la PWA, plus aucune vraie lumière de nuit (frontales, phares des dameuses, candélabres, plafonniers). Dans le rendu de compatibilité, chaque type de lumière nouveau fait compiler une variante de nuanceur pour tout ce qu'il éclaire. La neige reste éclairée par le nuanceur du sol (LampesDecor). À l'entrée en vue skieur, de jour comme de nuit, les nuanceurs de la nuit sont préchauffés : dameuses, câble, ancrage, lentilles, points lumineux, voûte étoilée, et émission des vitres activée à 0. Ainsi, une nuit qui tombe en cours de partie, même en heure accélérée, ne compile plus rien.

**Nuit « blanc blafard »** : la lumière dépend maintenant du lieu de la caméra du skieur.
- Dehors : la nuit.
- Dans une gare ou une cabine de remontée : une lumière intérieure chaude, au lieu du gris du jour.
- Sous terre (tube et salle amont du Funival, tunnel et gares du Perce-Neige) : l'éclairage propre du lieu, le même à toute heure. Le soleil n'entre plus dans la salle amont du Funival, le ciel ne s'y reflète plus, et ses parois de roche ne s'assombrissent plus la nuit.

**Cabines éclairées** : vitres lumineuses vues de dehors, éteintes vues de dedans pour qu'on voie le paysage. Le plafonnier est posé au plafond de la caisse ; il était mal placé et la cabine restait noire. Sur la PWA, la cabine où l'on est assis est éclairée par une lumière ambiante chaude. Les cabines en version allégée prennent une lueur chaude la nuit, mais plus les pylônes, qui ont maintenant leur propre matériau.

**Intérieurs des gares la nuit** : plafonniers au-dessus des quais, aval et amont, en plus des candélabres, candidats aux vraies lumières sur PC. Vitres et vitrages des gares éclairés. Les véhicules du Funival ont une lumière intérieure (PC) et des vitres lumineuses.

**Phares du Funival** : 8 au lieu de 3,5, portée 100 m. Sur la PWA, le tube du Funival les reçoit enfin, par son nuanceur (lampes du décor), de jour comme de nuit.

**Dameuses** :
- autour de la caméra : quatre sur PC, deux sur machine allégée et sur la PWA ;
- sur tout le domaine : les feux de 36 dameuses lointaines (phares blancs, gyrophare orange qui clignote) sur les pistes les plus longues, en points lumineux de taille constante à l'écran.

**Lumières des villages et des chalets** : 4 769 fenêtres éclairées sur les 2 572 bâtiments d'OpenStreetMap (tools_bati.py), à Tignes le Lac, Val Claret, Le Lavachet, Les Boisses, Les Brévières, Tignes 1800, Val d'Isère, La Daille, Le Fornet et Le Laisinant, ainsi que sur les chalets isolés. Elles s'éteignent peu à peu entre 21 h et 1 h, puis se rallument au matin. Une seule passe de dessin, aucune vraie lumière.

**Heure de jeu en jeu** : bouton HEURE du skieur (heure réelle ou choisie, −1 h / +1 h, APPLIQUER). Sur le PC, menu Affichage → Heure de jeu…, appliqué tout de suite à la vue 3D par le flux d'état et retenu dans les réglages.

**Piques de panne et d'arrêt** : elles sortent quand la remontée est arrêtée (vitesse nulle), et non plus dès qu'elle ralentit.

**Étoiles en couleur** (retour d'essai : « toutes blanches » sur l'iPad) : la couleur tirée de l'indice B−V est plus saturée et n'est plus blanchie par l'éclat ; en Vulkan, une saturation de plus compense la courbe de tons. Les étoiles les plus brillantes sont plus grosses, avec un cœur de 2 à 4 px et un halo coloré. Bételgeuse est orangée, Rigel bleutée, en Vulkan comme sur la PWA (capture serrée d'Orion, 16 février, 21 h 30).

Vérifié : bench_nuit_3d.gd complété (villages, feux lointains, préchauffe, bouton HEURE) ; les 77 bancs ; banc des nuanceurs en vrai rendu ; tests du programme PC (pytest, 166 passés) ; captures de jour et de nuit en Vulkan et en OpenGL.

## 1.75.0 — 19 novembre 2026

Demande d'un utilisateur : régler l'heure et la date du jeu, avoir le vrai soleil, la nuit, le ciel étoilé, les dameuses.

**Heure de jeu** (HeureJeu) : l'heure réelle de Tignes par défaut (fuseau Europe/Paris, heure d'été comprise, où que soit l'appareil), ou une date et une heure choisies sur l'écran de choix du scénario, qui avancent ensuite à ×1, ×10, ×60 ou ×360. Le choix est gardé (user://heure_jeu.cfg). Page haut / Page bas : une heure de plus ou de moins. Affluence des pistes et des remontées, exploitation du Perce-Neige, horloges (cabine, écran du pupitre, gare, portiques) suivent cette heure. Bancs sans écran : 15 février 2026, 11 h, quelle que soit l'heure à laquelle on les lance.

**Soleil et Lune réels** (AstroCiel) : position calculée pour le site (formules basse précision de l'Astronomical Almanac, temps sidéral IAU 1982). Contre l'éphéméride JPL DE421 (skyfield) sur 14 dates : Soleil à 0,009° au plus, Lune à 0,18° au plus (parallaxe comprise), phase à 0,01 près ; étoiles à 0,01° (précession appliquée).

**Jour, aube, crépuscule, nuit** (CycleJour) : au-dessus de +10°, couleurs et intensités d'avant, seule la direction du soleil change ; en dessous, la lumière jaunit puis s'éteint, le ciel passe par la lueur du couchant (du côté du soleil couché), le bleu de l'heure bleue, puis la nuit ; le décor dessiné sans éclairage (relief, forêt, gare du haut, panorama, véhicules lointains) suit par deux paramètres globaux de nuanceur (pn_soleil, pn_jour). La nuit, la Lune éclaire selon sa phase et sa hauteur.

**Ciel étoilé** (VouteCeleste) : les 5 080 étoiles du catalogue BSC5 jusqu'à la magnitude 6, couleur selon l'indice B−V, placées par le temps sidéral local ; extinction près de l'horizon, fondu au crépuscule ; la Lune avec sa phase. Un seul maillage de points, caché de jour ; même rendu en Vulkan et sur la PWA.

**Ombres portées** : orientées par le vrai soleil, ou par la Lune assez pleine et assez haute. Toujours au cran 0 du PC seulement ; sur puce intégrée, 2 tranches sur 350 m et une carte d'ombres de 2 048 px au lieu de 4 tranches sur 600 m.

**La nuit** : candélabres aux gares des remontées (têtes émissives, quelques vraies lumières près de la caméra selon la machine), vitres des cabines et des gares éclairées, plafonnier de la cabine où l'on est assis, frontale du skieur, un ou deux skieurs nocturnes rares avec la leur. Le relief n'étant pas éclairé par le moteur, frontales, phares et candélabres éclairent la neige par le nuanceur du sol (LampesDecor, 8 lampes au plus).

**Dameuses** (Dameuses) : de 17 h 30 au matin, une ou deux autour de la caméra (une sur machine allégée et sur la PWA), qui dament les pistes en bandes ; engin dessiné pour le jeu (chenilles, lame, fraise et peigne, cabine éclairée, gyrophares, phares, treuil). Sur pente raide, câble de treuil tendu vers un ancrage en amont : le toucher fait tomber. Moteur diesel de synthèse.

**Câble dans la pince (PC)** : comme la PWA depuis la 1.74.2, le module C++ pose maintenant les véhicules sur le câble tel qu'il est dessiné (un sommet tous les 3 m), et non sur la courbe exacte. Le câble ne monte et ne descend plus dans la pince, vers 1 Hz.

**Piques de nuit** : piste fermée, dameuse, câble de treuil (proche, touché), dameuse percutée.

Vérifié : bench_nuit_3d.gd (heure de jeu, astronomie contre l'éphéméride, jour et nuit, éclairages, frontales, dameuse treuillée, chute sur le câble, skieurs nocturnes, retour du jour)  ; les 77 bancs (76 + celui-ci) ; banc des nuanceurs en vrai rendu (Vulkan, et OpenGL de nuit au cran 4 allégé) ; temps d'image de jour inchangé (vue fixe, Radeon 740M : Vulkan 20,3 et 20,6 ms avant, 19,6 et 20,2 après ; OpenGL 10,7 avant, 9,8 après) ; captures de jour, d'aube, de crépuscule et de nuit en Vulkan et en OpenGL.

## 1.74.2 — 19 novembre 2026

Retours d'essai sur la PWA : galets, téléphériques, gares, carte, sons, télécabines.

**Galets des pylônes** : de près, un galet sur deux manquait sur tous les balanciers de télésiège (à moins de 25 m sur la PWA, de 45 m sur PC). Un écart toujours négatif ne posait qu'une roue au milieu de chaque paire.

**Téléphériques sur la PWA** : on passait à travers le plancher en sortant de la cabine de la Grande Motte en gare amont. Sur la PWA, la ligne est construite à l'abri de sa version précalculée, et les corps des cabines y restaient sans collision jusqu'au bout.

**Véhicules invisibles qui bloquent** : un siège ou une cabine dessiné en version allégée gardait parfois un corps actif là où il était passé. Le skieur pouvait s'y cogner sans rien voir, par exemple sur le tapis d'embarquement d'un télésiège. Seuls les véhicules dessinés en entier ont maintenant un corps.

**Câble et pince** : la pince est posée sur le câble tel qu'il est dessiné (un sommet tous les 3 m), et non sur la courbe exacte. Le câble ne monte et ne descend plus dans la pince immobile.

**Gares de niveau** : l'arrivée du TCD Brévières et le départ du TCD Boisses, dos à dos, sont sur un même palier. Avant, une rampe à 35 % séparait les deux quais, à 7,8 m d'écart. Même chose pour les départs voisins des TSD Marais et Aiguille Rouge, qui avaient 1,4 m d'écart. Les pylônes de ces quatre lignes sont recalculés pour leurs nouvelles gares.

**Télécabines** :
- arche d'accueil derrière chaque gare, côté embarquement, comme aux télésièges ;
- le bâtiment de départ devient un chalet : soubassement de pierre, mélèze, balcon, volets, toit débordant, cheminée. Il est écarté des cabines de 4,5 m au lieu de 1,2.

**Téléphérique de la Grande Motte** : le câble tracteur est tenu par une attache au milieu du chariot. Il passait 0,45 m sous les porteurs, sans attache ; il est maintenant à 0,32 m.

**Sons** :
- le passage d'un pylône est déclenché au temps réel d'arrivée, calculé sur le profil de vitesse, dès le lanceur. La compression qui suit la sortie de gare se faisait entendre bien après le pylône ;
- au télésiège, plus de saut de son en s'asseyant : en gare, on entend la gare seule, et l'ambiance de bord monte une fois en ligne.

**Carte** : les tapis Pim et Pam y figurent. Leissières, où l'on embarque aux deux bouts, a une gare de départ à chaque extrémité.

**Noms des sommets** : visibles aussi pour le skieur, avec leur altitude. Ils sont cachés par ce qui est devant eux.

**Poste** : distance parcourue et restante, le long du câble, d'après la position du véhicule à bord, ou celle du skieur.

Vérifié : 76 bancs.

## 1.74.1 — 18 novembre 2026

**Mises à jour signées** : chaque version publie un manifeste (numéro de version et empreinte SHA-256 de chaque
archive de mise à jour) signé par une clé Ed25519 qui n'est pas sur GitHub. Le simulateur n'installe plus une
mise à jour que si son archive figure dans un manifeste signé par cette clé : un accès GitHub volé ne peut plus
pousser de code sur les postes installés. Vérification en Python pur (`signature_maj.py`, kit commun) ; l'adresse
atteinte après les redirections est vérifiée elle aussi. Rien d'autre ne change.

## 1.74.0 — 18 novembre 2026

Douze retours d'essai : physique des câbles, téléphériques, Funival, téléskis, cabines en gare.

**Câbles fléchis sous chaque véhicule** : sur les télésièges et télécabines, le câble se casse sous chaque siège ou cabine proche du joueur, selon son poids réel (vide ou chargé de ses passagers). Plus loin, la flèche moyenne est gardée. Le calcul est fait dans le module C++, le nuanceur et le GDScript de secours, avec les mêmes résultats : la cassure mesurée sous chaque véhicule vaut son poids divisé par la tension, à 0,13 % près.

**Téléphériques** :
- les cabines arrivent en gare en même temps et ne sont plus recalées de 3,45 m juste après l'arrêt. La cabine d'en face est placée à la même longueur de câble, et non plus à la même distance horizontale ;
- l'approche au pas est raccourcie : 6 m au lieu de 20 à la Grande Motte, 4 m au lieu de 8 au Fornet ;
- les cabines sont mises à jour à chaque image, ce qui supprime l'oscillation des câbles à distance ;
- les barres qui n'existent pas au-dessus des galets du chariot sont retirées (Fornet, Grande Motte) ;
- Grande Motte : l'échelle du pylône monte jusqu'aux passerelles de la tête, avec un palier.

**Funival** :
- la rame d'en face est suivie à chaque image, et non plus une fois par seconde, au croisement ;
- le passage de l'extérieur au tunnel est une tranchée couverte percée dans le relief : on ne traverse plus rien ;
- l'arrêt final est adouci (à-coup borné).

**Téléskis** :
- les galets des pylônes suivent le câble qui arrive et celui qui repart. Chaque train est tout support (dessous) ou tout compression (dessus), selon le coude du câble au pylône ;
- les pylônes ajoutés des TKD sont retirés. La trace terrassée suit la même chaînette que le câble, et le sol est pris sous l'axe coudé réel : au 3000, il était 21 m à côté ;
- le brin retour des TKD part droit du premier pylône et vient s'enrouler sur la grande poulie de renvoi de la gare aval.

**Cabines en gare d'arrivée** : on se lève face aux portes et on n'est plus rassis tant que la cabine est à quai. Au 3S, en gare haute, on était rassis au bout de 8 s et l'on ne pouvait pas sortir. On n'est rassis que si l'on est encore à bord quand la cabine repart.

Vérifié : 76 bancs, dont un nouvel essai de la cassure du câble sous chaque véhicule, et bancs des nuanceurs en vrai rendu.

## 1.73.0 — 17 novembre 2026

Retours d'essai sur les téléskis débrayables, plantage à la fermeture sous Windows, à-coups relevés en jeu.

**Téléskis débrayables à la bonne hauteur** : chaque TKD a sa trace damée de 4 m sous le brin de montée, terrassée en déblai et en remblai jusqu'à 3 m avec des talus doux. Le câble passe à 4 à 5 m de la neige sur les pylônes réels. Il ne reste que 9 pylônes ajoutés, là où le terrassement ne suffit pas, contre 26. Perche fidèle : un seul élément qui coulisse, 5 m au plus. Le boîtier et l'assiette gardent leur taille, et l'assiette touche le skieur tiré, plus ou moins penché selon la hauteur du câble. Les TKD lancent leurs perches selon l'affluence : on voit des skieurs tirés même sans y monter.

**Fermeture sous Windows** : le jeu pouvait planter en se fermant, environ une fois sur quatre si l'on quittait peu après l'entrée en skieur. Une construction de remontée, de relief ou de panneaux, interrompue par la fermeture, laissait des tâches en suspens que Windows ne savait pas détruire. Elles se terminent maintenant proprement. Vérifié sur l'exécutable exporté : 15 fermetures sur 15 sans erreur.

**Moins d'à-coups** (relevé en jeu, carte dédiée en 4K) :
- départ de la descente : pire image de 98 à 22 ms. Le graphe des pistes est préparé pendant le chargement au lieu d'être refait à chaque itinéraire ;
- approche d'un téléski : les skieurs tirés partagent leurs maillages, faits pendant l'écran de préparation (15 à 38 ms d'une image auparavant). Les passagers des véhicules apparaissent sur plusieurs images au lieu d'une ;
- au ski, pire image du programme de 18 à 8 ms ; à bord, de 25 à 14 ms ;
- hauteur du sol trois fois plus rapide, résultat identique sur 200 000 points ;
- skieurs des pistes un tiers moins coûteux.

Vérifié : 76 bancs, et bancs des nuanceurs en vrai rendu sans erreur.

## 1.72.0 — 17 novembre 2026

Retours d'essai : téléphérique de la Grande Motte, descente à la corde, téléskis débrayables, conduite du skieur ; et du monde sur toutes les remontées et les pistes.

**Téléphérique de la Grande Motte** : au départ, 7,4 m/s jusqu'à ce que la cabine descendante ait quitté le pylône, puis reprise immédiate vers 10 m/s ; la cabine montante passe le pylône à 7,4 m/s (et non plus 6,7). Le ralenti suit la position réelle des cabines sur le sabot.

**Descente à la corde** : la corde va jusqu'au sol dès le début ; on descend sous son siège ou sa cabine même s'il bouge ; la ligne ne repart plus tant que l'évacué n'a pas touché le sol.

**Téléskis débrayables** : pylônes à fût entre les deux brins, un bras de chaque côté ; brin retour 1,5 m plus haut que la montée sur toute la ligne ; poulies de pylône dans le plan du câble ; une seule perche lancée par skieur (une deuxième partait dans son dos).

**Perce-Neige** : en gare haute, le poste n'est plus celui du TSD Vanoise voisin.

**Skieur** : on ne traverse plus un mur quand on entre dans une gare juste après y avoir été déposé.

**Pupitre (PC)** : le bouton PRÊT affiche « à quai » après l'arrivée.

**Conduite du skieur, refaite** : gauche et droite font tourner à vitesse constante tant qu'on les tient (à ski, environ 57 °/s, bornée par l'adhérence des carres au-delà de 16 m/s) ; au neutre, le cap ne bouge plus ; la vue suit exactement, sans ressort ni virage à l'envers ; à pied, on avance là où l'on regarde. Le joystick tactile devient un volant. Vue qui restait figée après un changement de mode avec un doigt posé : corrigée. La vue tournée juste après une dépose n'est plus remise d'office.

**Funival** : deux recoins des escaliers de la gare haute où le skieur restait coincé, fermés.

**Vue figée** : la vue ne se bloque plus quand on lève un doigt pendant un changement de mode (sortie du skieur, carte, vue, conduite), cas rencontré en marchant dans le Perce-Neige.

**Du monde partout, et son poids** : les remontées se remplissent selon l'heure et le sens (pointe vers 10 h 15 à la montée, reprise vers 14 h, rien avant 8 h 45 ni après 16 h 45 ; descente presque vide ; piétons qui redescendent en fin de journée par les téléphériques, le 3S et le Funival). La charge entre dans la puissance, le balancement des véhicules, le freinage d'urgence et la flèche du câble (garde au sol respectée). Passagers dessinés sur les véhicules proches : assis en télésiège, face à face en télécabine, debout en téléphérique, au 3S et dans les compartiments du Funival (272 places, corrigé). Skieurs tirés par les perches des téléskis, au sol sous le brin de montée ; la perche du TKD s'allonge jusqu'à ~10 m pour les atteindre. Skieurs sur les pistes autour de soi (de 9 h à 17 h, creux au déjeuner, rien au-delà de 300 m).

## 1.71.0 — 16 novembre 2026

Téléskis débrayables refaits sur photos, lignes recalées sur l'orthophoto, gares mieux posées, et un jeu plus fluide.

**Téléskis débrayables** : gare de départ refaite (charpente à deux portiques au milieu de la gare, passerelle en caillebotis au niveau du rail du magasin, escalier vers l'amont, roue motrice en porte-à-faux avec son arceau et sa plate-forme d'entretien) ; le brin retour arrive haut du premier pylône et passe sous une grande poulie de renvoi 1 m avant la roue ; pylônes en potence, fût sur le côté de la piste. La file d'attente passe à côté du rideau des perches, plus dessous. Le téléski du 3000 suit son tracé coudé.

**Lignes recalées sur l'orthophoto et les traces GPS** : la Daille, la Madeleine et Cugnaï montent du bon côté ; pylônes replacés à la Grande Motte (1 335 m), à la Madeleine, à Tovière, à la Datcha, aux Merles et sur les téléskis du Signal, du Lavachet, de Legettaz et de la Savonnette (trois pylônes).

**Gares** : remblais encore réduits ; dès 0,6 m de dévers sous une gare, le terrain monte en pente douce jusqu'au quai (bas de l'Aiguille Percée : plus de plateau au rebord franc) ; sur PC, le dessus des terrassements prend la neige du relief (plus de dalles blanches au pied d'une quinzaine de gares) ; cabine du conducteur posée sur le sol à l'arrivée de l'Aiguille Percée ; garde-fous du Funival dessinés.

**Fluidité** : sur PC, relief allégé sur les petites machines (environ −20 % de temps de carte graphique sur puce intégrée) ; rames et tunnel du funiculaire non dessinés quand on skie à plus de 60 m des gares ; ombres portées coupées pour les petites pièces qui n'en donnaient pas de visible ; véhicules lointains regroupés par matériau (au sommet de Tovière, 3 037 → 2 232 appels de dessin).

**Tapis de Solaise** : refaits d'après la fiche du constructeur et les photos : deux bandes droites à pente continue (15,4 %, 1,2 m/s), chacune sous son tube translucide, portail noir à l'embarquement, gare haute fermée commune ; le terrain est mis à la pente sous elles.

**Plus de chute sans fin** : un banc balaie le sol autour des 137 gares et ne trouve plus aucun trou ; corrigés : pied du téléphérique de la Grande Motte, restaurant du Panoramic (plancher), tête du tunnel de piste du 3000, pied du hall de Val Claret, salle de la gare haute du Funival (sol sur toute la largeur, escaliers jusqu'en bas, murs) ; on n'est plus posé sur un toit ou le haut d'un mur en arrivant à une remontée (départ de Solaise, porte du Funival) ; on ne peut plus escalader les garde-corps des quais du Funival.

**Pupitre des remontées (PC)** : la phrase du moment s'affiche en bas du pupitre, dans la langue du PC, et au journal.

**PC** : texte du bouton COMMENCER centré ; la vue 3D s'intègre de nouveau dans la fenêtre quand le simulateur est lancé avec sa sortie redirigée (elle restait noire, la 3D partant dans une fenêtre séparée).

## 1.70.0 — 16 novembre 2026

Retours d'essai sur iPad : pannes, évacuation, portes et quais des téléphériques, garde-fous, conduite du skieur.

**Pannes des autres remontées** : au poste de chaque ligne, un bouton « TOUT RÉPARER ET REPARTIR » remet la ligne en service d'un geste (réarmement, remise, redémarrage).

**Descente à la corde** : à bord d'une cabine ou d'un siège arrêté (panne ou arrêt demandé), le bouton CORDE fait descendre le skieur jusqu'au sol sous son véhicule.

**Skieur** : la caméra suit le corps quand on pivote à l'arrêt et quand on marche ; on ne part plus de travers.

**Téléphériques** : portes des deux côtés de la cabine, portillons de quai des deux côtés, main courante hors du passage ; à la Grande Motte, le portique qui barrait la bande de roulement est retiré, la tête du pylône suit la pente du câble, porte sa couronne (poteaux, traverses, mât, échelle) et ses galets tournent au passage.

**Funival** : la voie porte le skieur de la gare aval au fond de la salle amont (on ne tombe plus sous le tunnel) ; la rame garde ses portes ouvertes pour celui qui entre ; fosse fermée aux deux bouts.

**Garde-fous** : une sonde parcourt les quais et plates-formes des 136 gares (dont celles du Perce-Neige) et cherche les bords d'où l'on peut tomber ; corrigés : escaliers de la Grande Motte, escalier et pied de façade de la terrasse du haut du Perce-Neige (on tombait dans une fente de 2 à 9 m le long du mur), escaliers et bouts de voie du Funival, quais du Fornet. Plus aucun bord ouvert.

**Restaurant Le Panoramic** : emprise relevée sur l'orthophoto, façade collée à la terrasse (plus de vide entre les deux), toit à facettes.

**PC** : pupitre Qt allégé (23 → 14 % d'un cœur), bouton de réparation au pupitre, relais des versions allégées des véhicules sur puce intégrée.

**Gares de plain-pied** : le terrain est nivelé sous les gares posées sur un versant (35 gares) : on arrive au niveau de la neige au lieu de monter sur un remblai ; les gares en creux ont leurs abords raccordés en pente douce.

**PWA, relief plus détaillé autour de soi** : le sol est redécoupé deux fois plus fin dans un rayon de 800 m autour du point de vue, au fil du déplacement (jalons et panneaux reposés sur ce sol).

**Piques** : 162 phrases de plus pour les pannes de chaque type de remontée, la reprise, le moteur de secours, l'évacuation, la descente à la corde, le dépannage d'un bouton, le départ refusé et la cabine qui attend.

**Téléphérique du Fornet** : plus de sol sous les baies des cabines.

## 1.69.1 — 15 novembre 2026

**Carte des pistes sur iPad** : toucher une remontée y redépose de nouveau le skieur. Depuis la 1.68, seul le premier doigt « numéro 0 » était pris en compte, alors que Safari numérote les doigts autrement : la carte ne réagissait plus au doigt sur la PWA.

**Téléphériques et Funival** : en exploitation automatique, le véhicule attend le skieur qui arrive (en mouvement à moins de 60 m d'un quai, ou qui marche sur les quais du Funival) : portes ouvertes au-delà de l'attente normale, jusqu'à 2 min 30 ; départ quelques secondes après qu'il s'est arrêté.

## 1.69.0 — 15 novembre 2026

Pupitre de conduite pour toutes les remontées, exploitation automatique par défaut, pannes et évacuation, plein écran immersif au PC, et allègements pour les petites machines.

**Exploitation de toutes les remontées** : chaque ligne a son mode AUTO (par défaut : reprise seule après une panne d'arrêt, moteur de secours à 30 % sur coupure du réseau, remise en service après une panne grave) et son mode MANUEL (démarrer, arrêter, réarmer, crans de vitesse, secours à la main). Catalogue de pannes par famille (télésièges fixes et débrayables, télécabines, téléskis, téléphériques, 3S ; le Funival reprend celles du Perce-Neige) avec leurs effets sur la vitesse et le départ, ce qu'il faut faire et ce qui est interdit. Poste 3D enrichi (AUTO/MANUEL, PANNE, SECOURS, REMISE EN SERVICE).

**Portes des va-et-vient** : au téléphérique et au Funival, en manuel, le bouton PORTES ouvre et ferme à quai ; départ refusé portes ouvertes.

**Déraillement** : sur un télésiège, une télécabine, un téléphérique ou le 3S, arrêt d'urgence puis évacuation verticale : les secouristes arrivent, le skieur à bord est descendu à la corde, assis dans le triangle, à la vitesse d'un descendeur, jusqu'au sol sous son véhicule ; la ligne reste hors service. Sur un téléski, la perche est lâchée et l'on redescend à ski.

**PC, pupitre de chaque remontée** : le pupitre s'adapte à la remontée où l'on se trouve (voyants, pannes, portes, secours, évacuation en cours) ; plein écran immersif = la vue 3D sur tout l'écran, le pupitre en surimpression repliable (Tab) et une barre de boutons (FENÊTRE, PUPITRE, ÉCRANS, SKIEUR, VUES, PAUSE, AIDE).

**Sons** : les passages de pylône sont des prises entières, calées sur le choc.

**Petites machines** : fusion des maillages en C++, relief découpé plus fin, sièges lointains simplifiés, véhicules lointains des lignes à l'arrêt masqués, anti-crénelage léger avant de couper le brouillard ; sur puce intégrée, forêt moyenne limitée à 1,2 km (−19 % de temps de rendu en moyenne, mesuré sur Radeon 740M en 1080p : 60 i/s tenus).

## 1.68.1 — 14 novembre 2026

La 1.68.0 n'a pas pu produire ses paquets (contrôle de confidentialité de la CI sur un exemple de chemin en commentaire) : elle est reprise ici, avec les pylônes des téléskis débrayables refaits.

**Pylônes des TKD** (photos du Chardonnet) : fût rond qui dépasse au-dessus du bras, entre les deux brins quand il les porte tous les deux, bras en treillis de chaque côté avec sa jambe de force, une grande poulie verticale (Ø 0,80 m) par brin, pendue sous le bras dans sa chape ; mousse orange au pied. Au premier pylône, la poulie du brin retour est inclinée pour le rentrer vers la poulie motrice. Versions allégées des pylônes recalculées (PWA).

## 1.68.0 — 14 novembre 2026

Audit complet du simulateur, retours d'essai sur le PC et l'iPad, gare de départ des téléskis débrayables refaite.

**Carte des pistes** : on la fait glisser au doigt ou à la souris ; le bouton ◎ (ou clic droit) ramène au skieur, un repère rouge au bord indique où il est quand il sort du cadre.

**Vues de la remontée** (bouton VUE LIGNE, touche T au PC) : sur n'importe quelle remontée où l'on est assis, vues orbite, pylône, gare, travelling et drone, comme au funiculaire.

**PC** : la vue 3D passe en plein cadre quand le skieur est loin du Perce-Neige (F12 pour basculer) ; décor HD décidé selon la machine (puce intégrée 16 Go comprise : anneaux allégés, MSAA ×2 ou SMAA), case Décor HD au menu ; régulateur qui tient compte de la mémoire vidéo, 30 i/s seulement en vraie lenteur, 3D bridée en arrière-plan ; viewer planté ou figé : rapport puis relance allégée ; mise à jour refusée sans sommes de contrôle ; nom du poste haché dans les rapports.

**Téléskis débrayables, gare de départ** (description d'un utilisateur et photos du Chardonnet) : la roue motrice, petite (1,8 m) et décalée côté montée, est en haut, au niveau du magasin, inclinée vers l'avant dans l'axe du câble ; le brin montée en descend le long du magasin jusqu'au skieur, à l'extérieur de la gare. Les perches débrayées glissent serrées dans le rail fendu ; la première attend seule au bout, détachée du paquet. Au nez, une grande poulie verticale de même taille remet le brin retour en pente montante vers la roue ; ce brin est rentré au dernier pylône par des galets inclinés. Un seul fût rond, en arrière de la roue, porte tout (poutre et haubans). Perche refaite (douille, lame cintrée, ressort et assiette noirs).

**Physique des remontées** : flèche des téléphériques appuyée aux bouts des sabots, élasticité du câble tracteur, charges ponctuelles du 3S, tension variable des monocâbles, freinage des lanceurs à décélération constante, sièges fixes libres en gare, vent avec rafales ; le Funival ne balance pas (câble inférieur).

**Skieur** : bouton CHAUSSER toujours à jour ; à la première personne, on voit ses jambes, ses mains et ses skis.

**Fluidité** : fils de travail mieux partagés, fin de construction d'une ligne en tranches, fermeture sans blocage.

## 1.67.0 — 13 novembre 2026

Retours d'essai de la 1.66 : téléphériques, 3S, Fornet, Funival, Solaise.

**Double tapis de Solaise** (nouveau) : deux bandes jumelles de 232,8 m montent à la gare amont de la TCD de Solaise, à 1,0 m/s, à pied ou à skis. Tracé et vitesse relevés sur deux montées enregistrées au GPS (une sur chaque bande). À pied, on peut marcher dessus pour aller plus vite ; au bout, on est déposé sur la neige.

**3S** : galets des cavaliers et des pylônes revenus à leur hauteur d'avant ; levée du tracteur presque droite de la pince au galet.

**Téléphériques** : les cabines avancent à vitesse constante le long du câble, et plus à l'horizontale ; la cassure de pente au pylône relance le balancement (±3° environ). Grande Motte : marche selon la montre (10 m/s au plus, 6,7 m/s au pylône, arrivée en gare à 1 m/s). Cavaliers du 3S sur les porteurs fléchis sous la cabine ; main courante intérieure coupée devant les portes. Fornet : châssis rouge sous la cabine retiré, sortie sur la neige au fond du quai amont.

**Fornet et Vallon de plain-pied** : arrivée du téléphérique et départ de la TCD du Vallon sur un palier commun à 2322,9 m (le quai du Fornet était 6,3 m plus bas, le Vallon enfermé sur son socle). Terrain fin à 2 m ; devant le nez du Fornet, la pente d'origine reste, les cabines en sortent avec plus de 20 m de vide.

**Funival** : l'habillage de la salle amont (murs, toit) est refait quand la ligne est reconstruite après avoir été démolie au loin. Sans lui, on voyait le talus du terrain traverser la gare du haut (surtout sur la PWA, où les lignes sont démolies dès 650 m).

Vérifié : 61 bancs (nouveau : double tapis, à pied et à skis), empreintes du funiculaire et du Funival inchangées, trajet à pied du Fornet au Vallon, démolition puis reconstruction du Funival, LOD des pylônes recuits.

## 1.66.0 — 12 novembre 2026

Grimper partout, construction plus douce.

**Échelles** : on grimpe maintenant aussi aux pylônes en treillis (touche G ou bouton GRIMPER, déchaussé, au pied) : 3S de l'Olympique (échelle au milieu du fût de P1 et P2, le long de l'escalier de l'ouvrage du haut), téléphérique de la Grande Motte (échelle du fût, 23 m). On reprend pied à la hauteur d'où l'on est parti. Le Fornet n'a pas de pylône (une seule portée).

**Moins d'à-coups pendant que les remontées se construisent** (surtout sur la PWA, où tout se fait sur le fil principal) : bruits des textures du Funival calculés une fois pour toutes (10 à 17 ms d'un bloc chacun, désormais lus d'un fichier de 450 Ko), véhicule du Funival et pièce de relief de sa gare amont posés par tranches (14 et 28 ms d'un bloc), têtes des pylônes des téléskis et tracé de la boucle avec pauses (19 ms au Col du Palet), gare du Fornet découpée (15,7 → 8,5 ms). Pire tranche de construction au NAS : 19-25 → 12 ms. Le bouton GRIMPER, testé à chaque image, ne parcourt plus les pylônes des lignes lointaines.

Vérifié : 60 bancs OK (nouveau : échelles des pylônes en treillis, monter et redescendre sur quatre pylônes), empreintes du funiculaire et du Funival inchangées (textures au pixel), LOD des pylônes recuits.

## 1.65.0 — 12 novembre 2026

Câbles et galets, d'après les essais de la 1.64.

**Funival** : le poste de conduite et la vitesse du HUD suivent la rame quand on est dedans ou sous terre (on y monte à pied : le poste montrait une autre remontée, la vitesse restait à 0). Le câble inférieur, plus fin, reste dans la gorge des galets jusqu'à la rame ; il suivait le tracteur jusqu'à la poulie motrice, sous le plafond de la gare amont (2,3 m au-dessus des rails).

**3S** : le tracteur est posé sur les galets juste sous la pince, qui ne le soulève plus que de l'épaisseur de ses mâchoires (4 cm au lieu de 28) : il ne décolle plus de chaque galet à l'approche de la cabine.

**Pylônes de compression** : la tête est recalée une fois les nez des gares posés, pour que le câble y fasse un angle creux et appuie vraiment sur les galets (P2 de la Daille : +1° sur le brin montant, câble collé sous des galets qu'il aurait quittés ; tête abaissée de 1,2 m).

**Galets de ligne des télécabines et télésièges** : joues zinguées qui dépassent, caoutchouc au fond de la gorge seulement, comme ceux du funiculaire ; 18 cm de joue à joue au lieu de 11,6 ; 48 pans de près au lieu de 24.

**Téléphériques** : sabots ouverts au pylône et en gare, une joue sous chaque porteur ; le tracteur roule dans la fente sur ses galets (il traversait un caisson plein) et s'enroule en gare sur la poulie de renvoi, à sa hauteur, avant de plonger sous le quai.

Vérifié : sondes de hauteur du câble du Funival sur tout le trajet, déviations des pylônes de la Daille, captures des pylônes (Daille, Grande Motte, Olympique) ; 59 bancs OK, empreintes du funiculaire et du Funival inchangées ; LOD des pylônes recuits.

## 1.64.0 — 12 novembre 2026

Téléphériques refaits : physique, suspentes, chariots, pylône et quais de la Grande Motte et du Fornet.

**Les cabines ne flottent plus** : le chariot roule sur le câble chargé, comme le câble dessiné (il pouvait passer jusqu'à 24 m au-dessus). Deux porteurs par voie, tensions recalées sur des traces GPS barométriques de montées réelles : Grande Motte 1,3 MN (4 montées, 2,7 m d'écart moyen sur le profil en long), Fornet 1,1 MN ; le pylône de la Grande Motte est avancé de 28 m vers l'amont, là où les traces cassent de pente.

**Marche** : 10 m/s sur les deux lignes, démarrage et freinage plus francs, seulement les derniers mètres au pas.

**Suspentes** : un Λ accroché au flanc extérieur du chariot, hors de la paire de porteurs (entre les deux câbles, il ne passerait pas le pylône) ; jambes droites rivetées et échelle à la Grande Motte, jambes qui s'évasent vers un caisson de toit au Fornet. **Chariots** : 12 galets par porteur, par paires sur balanciers ; balanciers rouges et corps cylindrique gris au Fornet.

**Pylône de la Grande Motte**, aux cotes des photos : fût en treillis presque droit (10 m au pied le long de la ligne), étroit en travers entre les deux passages de cabine, tête plate avec sabots cintrés de 16 m, passerelles, mâts et poutres de levage au-dessus des câbles, guides anti-collision le long du passage des cabines. Écartement des voies porté à 9 m.

**Quais** : baies à la taille de la cabine (4 cm de jeu), barrières le long des baies et portillons qui coulissent avec les portes ; plus de trous ni de bords sans garde-corps, y compris en haut des escaliers latéraux. Sabots de gare sous les deux porteurs, côté extérieur dégagé pour la suspente.

**Grande Motte, gare aval** : façade d'entrée d'après photo, grand escalier central, kiosques vitrés, auvent, bandeau de fenêtres, enseigne « TELEPHERIQUE / DE LA GRANDE MOTTE ».

Vérifié au NAS : 59 bancs sur 59, empreintes du Perce-Neige et du Funival inchangées ; sonde des quais (sol porteur partout, pourtour fermé) ; trajet complet à la Grande Motte sous WebKit en signature tablette, 60 à 71 Mo de tampons, aucune perte du contexte graphique.

## 1.63.0 — 11 novembre 2026

Téléphérique du Fornet : façade de la gare aval actuelle.

**Fornet, gare aval** : la façade côté route reprend le bâtiment d'aujourd'hui : bardage noir à lames horizontales, bandeau vitré sur socle de pierre, treillis de mélèze, entrée en retrait, enseigne « Téléphérique du Fornet » et plaque « Val d'Isère », barrières en rondins, lampadaire et mât. Les portiques du quai passent en gris anthracite.

**Fornet, gare amont** : l'annexe est bardée de bois gris, avec une grille de fenêtres, un toit noir et un garde-corps rouge ; une bande vitrée et un panneau noir sur la tour.

**Cabines des téléphériques** : main courante tout autour, plinthes, sol en tapis sombre, plafonnier.

Vérifié au NAS : 59 bancs sur 59, empreintes du Perce-Neige et du Funival inchangées.

## 1.62.0 — 11 novembre 2026

Funival redessiné d'après les photos et les vidéos, sons des pylônes au galet près, chariot du 3S.

**Funival, gare amont** : depuis le quai, on voit maintenant le tunnel et la voie au-delà de la bouche (un mur de neige la fermait : le relief traversait la salle). Escaliers ombrés à nez de marche, jupes rouges dans la pente, plafond à poutres blanches et tubes lumineux, poteaux noirs, main courante rouge, mur de pierre sombre, bannière « Respirez » sous le plafond ; les 9 derniers mètres côté nez en caillebotis galvanisé à rampe rouge.

**Funival, bâtiment de Bellevarde** : on traverse maintenant une vraie gare pour sortir : bandeaux vitrés, charpente noire à lampes, portillons à voyant vert, panneaux SORTIE et DESCENTE, logo et « Rocher de Bellevarde · 2690 m », râteliers à skis, bancs, extincteurs, portes vitrées. Dehors : marquises, enseignes « DESCENTE · WAY DOWN », volume de pierre à toit à deux pans, neige et rives blanches sur les toits, skis contre la façade.

**Funival, rames** : dessous à deux bogies à roues Abt, différentes d'une rame à l'autre (double boudin du côté guidé), qui tournent avec la marche, et attache du câble ; les paliers intérieurs ne traversent plus le fond de la caisse. Portes ouvertes vers l'aval, sans dépasser des nez ; arrière refait (aigle net, butée basse noire).

**Funival, voie et gare aval** : longrines de béton sous les rails du viaduc, traverses seulement dans le tube, câbles de paroi et passerelle bornés au tunnel ; quai aval en caillebotis galvanisé à nez de marche clairs.

**Funival, sons** : bips et fermeture des portes, roulement sur le viaduc et dans le tunnel, croisement, ralentissement et salle des machines de Bellevarde sont tirés des vidéos de la montée et de la descente (et non plus empruntés au Perce-Neige).

**Pylônes, sons des galets** : les prises de compression étaient décalées (le train de chocs tombait 1,5 s après le passage) et se doublaient. Chaque passage joue maintenant un choc réel par galet du balancier, au rythme du pas des galets divisé par la vitesse ; les ambiances des gares des télésièges, télécabines, téléskis et du 3S suivent la vitesse réelle de l'installation.

**3S, chariot** : le bras de la cabine s'articule au niveau des galets, entre les deux de devant et les deux de derrière ; la pince du câble tracteur remonte (bras du V raccourcis de 2/5) et passe au-dessus des galets ; après la cabine, le tracteur se repose sur les galets en chaînette.

Vérifié au NAS : 59 bancs sur 59, empreinte du Perce-Neige inchangée, banc des sons (8 chocs à 0,095 s), garde du 3S à 3,00 m.

## 1.61.0 — 10 novembre 2026

Fluidité sur PC, garde au sol des téléskis et du 3S.

**Téléskis, câble trop bas** : le câble était calé sur le profil au milieu de la trace, vérifié en 16 points par portée ; à côté, sous les brins, il passait à 2,1 m de la neige à la Legettaz et à 2,6 m au Col du Palet, et les perches qui redescendent traînaient au sol. Il est maintenant calé sur le sol réel sous les deux brins, vérifié tous les 3 m, à 3,8 m au moins. Là où des pylônes de 9 m ne suffisent pas (au-delà, la perche n'atteindrait plus le skieur), un pylône est intercalé, aussi sur les lignes relevées : Chardonnet, Col du Palet, Legettaz et Termignon 1 en gagnent un à trois. Sur le relief fin, les couloirs des téléskis sont rabotés à 1 m au plus au-dessus du sol à 25 m (crête du Col du Palet).

**PWA, 3S** : le sol dessiné à mailles de 50 m passait au-dessus de la ligne, calée sur la grille à 25 m ; une cabine frôlait le sol à 1,70 m à 300 m de la gare amont. Le relief est maintenant redécoupé à 25 m sous les lignes, là où les deux mailles s'écartent de plus de 0,5 m : 3,36 m de garde.

**PC, à-coups pendant la construction des lignes** : une image sur quatre ou cinq durait 48 ms pendant que les remontées se construisaient en fond. Cause : des maillages déjà envoyés à la carte graphique étaient relus, ce qui attend les images en cours. Les textes et les tubes sont construits dans le module C++ et les copies gardées ; véhicules, portique, Funival (voie, tunnel, câbles), 3S, téléphérique de la Grande Motte et Zeta se construisent par étapes plus fines. Pire image par ligne : 47 → 20 ms en médiane ; images de plus de 25 ms sur un parcours de référence : 224 → 33.

**Entrée en skieur** : domaine et remontées posés sur plusieurs images, skieur, fantôme et sons préparés en fond ; l'image d'entrée passe de 130-160 ms à 35 ms.

Vérifié : 61 bancs sans écran au NAS, avec et sans le module C++ ; empreintes du Perce-Neige et du Funival inchangées ; banc du 3S en réglages PWA ; mémoire de la PWA sous WebKit inchangée (3S 100 Mo, Lanches 119 Mo, aucune perte). Mesures de fluidité faites au PC avec écran. Non vérifié : iPad, petites machines.

## 1.60.1 — 10 novembre 2026

Retours d'essai de la 1.60 sur la PWA.

**3S, téléportation** : sur la PWA, une cabine éloignée est dessinée en version allégée et sa vraie cabine, cachée, restait figée là où elle était, parfois sur le quai aval ; on pouvait y monter et se retrouver aussitôt à sa vraie place, au début du quai de la gare amont. On n'embarque plus que dans une cabine à jour, une cabine figée ne bloque ni n'emporte plus, et les vraies cabines remplacent les allégées en gare dès qu'on s'en approche.

**PWA, sol des gares** : le relief y est dessiné à mailles de 50 m, les gares et les lignes sont réglées sur la grille à 25 m ; le sol bombait de plusieurs mètres dans les gares (sol dans la gare aval du 3S, sièges et cabines sous terre, terrassements absurdes). Autour de chaque gare, le relief est redécoupé à 25 m, sans fente avec le reste : sur les 132 gares, le sol ne dépasse plus le quai de plus de 0,27 m (2 m avant, 14 gares au-delà de 0,5 m).

**Funival, rame** : les lisses rouges sous les vitres, posées de niveau sur 29 m, sortaient par le toit (longs traits rouges jusqu'au ciel, en gare amont comme en gare aval) ; l'allège blanche de bout montait au-dessus du toit. Les deux suivent la caisse.

Vérifié : 57 bancs sans écran au NAS, empreinte du Perce-Neige inchangée, embarquements tardifs rejoués en réglages PWA sans saut. Non vérifié : iPad et PC. Connu : en réglages PWA, une cabine du 3S passe à 1,70 m du sol à 300 m de la gare amont (banc du 3S en échec, déjà avant).

## 1.60.0 — 10 novembre 2026

Retours d'essai de la 1.59.

**Funival, marche** : 12 m/s en ligne, ralenti pour attaquer le croisement à 8 m/s, maintenu jusqu'à la sortie des aiguillages, retour à 12 m/s, puis ralenti pour arriver à 1 m/s au début du quai. Départ retenu, jusqu'à 2 min 30 à quai au total, tant que le skieur marche en gare (on a le temps d'aller jusqu'en tête).

**Funival, à bord** : on marche librement dans la rame, à quai comme en roulant, et elle porte le skieur (dérive corrigée à grande distance de l'origine). On ne passe plus à travers le plancher.

**Funival, véhicules refaits d'après les photos** : flancs rentrants, gouttière inox, dos arrondi, nez bombé avec le grand aigle ; portes extérieures coulissantes avec traverses, « Val d'Isère » et bas noir à vagues ; intérieur à arceaux rouges, plafond rouge, bandeau lumineux, nez de marche inox, extincteurs et banquettes de bout. Caisse ramenée à 3,65 m de haut.

**Funival, tunnel et gare amont** : tube porté à 2,65 m de rayon (la caisse perçait la voûte). Plus de plaque grise dans la salle (la gare voisine du Marmottes Express y entrait, masquée quand on est dedans) ; le décor reste affiché en haut des escaliers.

**3S, gare aval** : le terrain ne dépasse plus dans la salle (replat et dalle de béton autour de la fosse).

Vérifié : bancs sans écran au NAS sur la 7dcef86 pour le Funival et ses gradins (vitesses 12, 8, 12 et 1 m/s, marche à bord, sortie à pied), sur la be43eb7 pour les autres ; empreinte du Perce-Neige inchangée. Non vérifié : iPad, WebKit et PC. La téléportation signalée à bord du 3S n'a pas été reproduite (18 cabines essayées) et n'est donc pas corrigée.

## 1.59.0 — 9 novembre 2026

Retours d'essai sur iPad de la 1.58.

**Funival, véhicules refaits d'après les photos** : section en arche (et non plus en V), nez incliné entièrement vitré (on voit devant depuis l'intérieur), grandes portes vitrées à cadre noir avec la virgule rouge et blanche ; intérieur sans cloison, en paliers et volées de marches, cadres de barres rouges, plafond blanc. Plancher épaissi ; le skieur resté dans la rame est remis à bord quand elle ferme ses portes ou roule (on pouvait passer au travers du plancher).

**Funival, marche** : arrivée au début du quai à 0,75 m/s, comme le Perce-Neige (3,96 m/s avant). Évitement raccourci d'après la vidéo de la montée : 99 m entre aiguillages (290 m avant), raccords en S, 6 m/s tant qu'une partie du véhicule est sur les aiguillages. Trajet : début du quai à 4 min 41 (vidéo : 4 min 42), arrêt à 5 min 28.

**Funival, câble inférieur** : posé dans la gorge des galets, avec une chaînette jusqu'à l'attache sous le véhicule ; les galets qu'il porte tournent.

**Funival, gare amont** : plus de plaque grise dans la salle ni de bâtiment en lévitation ; terrain raboté sous la salle là où elle sort du versant, remonté au plancher autour du bâtiment ; partie émergée habillée de bardage.

**Sommet de Bellevarde** : arrivées du 3S et du TSD Fontaine Froide de plain-pied sur un replat à 2689,5 m (le 3S reposait sur un remblai blanc, Fontaine Froide était creusée 11 m trop bas).

**PWA** : bardages et bois presque noirs à l'ombre quand la rame du Perce-Neige était à quai (éclairage d'ambiance de gare appliqué à tout le domaine) ; corrigé, rendu proche du PC. Construction du Funival découpée en tranches plus courtes (pire tranche 76 → 29 ms au NAS), construction identique au maillage près.

Vérifié : 54 bancs sans écran au NAS, dont Funival (vitesse d'entrée au quai, évitement, à bord jusqu'en haut) ; bancs avec écran 3S, 3S en descente, coincé, téléskis, effets et toutes lignes au NAS. Non vérifié sur cette version : les 7 chemins de nuanceurs et les bancs au PC, l'iPad réel, le replat avec le pack HD.

## 1.58.1 — 8 novembre 2026

Republication de la 1.58.0, au contenu identique : la fabrication des paquets s'était arrêtée sur le contrôle de confidentialité (chemins de machine dans trois commentaires du Funival, retirés). La 1.58.0 n'a pas eu de paquets.

## 1.58.0 — 8 novembre 2026

**Funival** (La Daille → Bellevarde, 1987), nouvelle ligne du domaine : funiculaire à deux véhicules de 272 places, d'après la fiche technique, le tracé OpenStreetMap, des photos, des vidéos de la montée et une trace GPS d'un passage réel.
- Profil : rampe extérieure en courbe régulière (parabole calée sur la trace GPS, 21 → 30 %) sur une poutre en U de béton banché et des chevalets en A ; portail dans sa boîte de béton là où la voie entre dans la pente ; tunnel rectiligne qui monte à 53 %, puis la même variation de pente que le haut du Perce-Neige jusqu'à 30 % en gare amont.
- Voie, tunnel et éclairage du Perce-Neige, sur le tracé du Funival : dalle, blochets, rails profilés, galets numérotés sur leurs supports, câble toronné qui suit les véhicules, escalier de service, joints d'anneaux ; évitement en une seule chambre, sans mur entre les voies (entraxe 2,35 m) ; hublots chauds tous les 20 m.
- Véhicules noirs vitrés en gradins (neuf compartiments à plancher de niveau, portes des deux côtés, aigle sur le nez), phares. Démarrage et freinage doux (0,18 m/s², trace GPS), ralentissement dans l'évitement : trajet de 4 min 49.
- Gare aval à l'air libre, gradins de caillebotis ; gare amont sous le rocher, quai en escalier de béton, « WELCOME TO BELLEVARDE », bâtiment de surface en bac acier, ouvert au haut des escaliers, avec portes et perrons vers les pistes. On y monte à pied, debout dans un compartiment, et l'on peut en ressortir avant le départ.
- Supports numérotés comme au Perce-Neige : 003 au bout du quai aval, 200 à l'entrée du quai amont, 204 avant la roue motrice.
- Matières de béton banché, bois et acier sur les gares, le viaduc et le portail. Sons repris du funiculaire (roulement, portes, croisement).

**Téléphériques** (Grande Motte, Fornet) : deux porteurs par voie, chariots à deux rangées de galets, cavaliers ; gares du Fornet refaites d'après photos, cabine à bouts à trois pans, câble de lest ; portillons de quai (on tombait par la baie, cabine absente) et trou de 0,9 m comblé à la gare aval de la Grande Motte. Enseigne du Fornet corrigée.

**Téléskis** : gares de départ de tous les TKD en charpente à garage droit (plus de tour en hélice), chalet du préposé, filets orange ; arrivées à jambe de force et contrepoids, « lâcher sous poulie » au Col du Palet et au Pays Désert ; TKE Montaval au départ sur trois fûts et à l'arrivée sur deux colonnes. Moteur au départ partout.

**Corrections** : socle de la gare aval du Vallon (talus de 20 m remplacé par un soubassement de pierre).

**Technique** : tunnel, voie et éclairage du Perce-Neige rendus paramétrables (un tracé par ligne) ; Perce-Neige vérifié identique au sommet près (empreinte de chaque maillage). Rails de la voie en C++ sur PC, repli identique ailleurs.

Vérifié : tous les bancs sans écran (dont Funival, gradins et portes à pied, empreintes du Perce-Neige et du Funival), PWA sous WebKit ; au PC, protocole de lumière du tunnel, tranches de construction et sortie propre. Les 7 chemins de nuanceurs et les bancs PC avec écran n'ont pas été repassés sur cette version finale.

## 1.57.1 — 8 novembre 2026

**Olympique (3S), pylônes P1 et P3 invisibles** dans le programme PC : vus de loin, les pylônes d'une ligne sont réunis en un seul maillage. Quand le niveau de détail changeait en jeu, ce maillage n'était pas reconnu comme un pylône et repassait à une portée de 250 m au plus, mesurée depuis son centre (près de P2) : P2 restait visible, P1 et P3 s'éteignaient. Il garde maintenant la portée des pylônes (3 km). Nouveau banc : chaque pylône de chaque ligne doit être visible de près, à la construction puis aux détails 2 et 0 (66 lignes, avec et sans pack HD).

**Embarquement en gare amont** des remontées de plus de 250 m de dénivelé (PC et PWA) : la gare du haut était cherchée à l'altitude de la gare du bas, donc jamais « proche ». En 3S (858 m de dénivelé), on entrait dans la cabine pour descendre sans être assis ni emporté. La distance aux gares se mesure maintenant en plan. Nouveau banc : descente complète en 3S, assis d'office en gare amont.

Vérifié : 50 bancs sans écran (dont les deux nouveaux, en échec sur la 1.57.0).

## 1.57.0 — 7 novembre 2026

**Réécriture du cœur, deuxième vague** : plus d'à-coup en jeu pendant la construction des remontées. Chaque ligne se construit maintenant par petites tranches, sans dépasser quelques millisecondes sur le fil principal : têtes des pylônes (80 → 3 ms), boucle, câble, table de parcours, calage des galets (156 → 7 ms), lanceurs, rails d'ouverture, portillons, téléphériques, 3S. Pylônes et véhicules ne sont plus construits deux fois. Les textes (STOP des portillons, noms de gare, numéros) et les petites pièces sont calculés sur le fil de construction : ils renvoyaient jusqu'ici leur mise en forme au fil principal, d'un bloc (images de 35 à 60 ms supprimées). Il ne reste que quelques pics isolés, une fois par ligne (24 ms au pire).

**Plus léger à chaque image** : pneus des lanceurs tournés par le module C++, rames du funiculaire hors de vue sans pose ni animation, musique de gare chargée sur un autre fil (plus d'à-coup de 16 ms à l'arrivée en gare), numéros de balise posés près du skieur seulement. Sur une puce graphique intégrée, à ski : fil principal médian 2,5 → 2,0 ms, 1 % des pires images 4,2 → 3,4 ms ; à bord du funiculaire 3,3 → 2,8 ms.

**Pylônes 2026** des télécabines et télésièges débrayables et fixes, d'après des photos : fût continu à embase raidie, échelle étroite à paliers, passerelles sans cage, galets à jante zinguée et bandage noir, selles en V, cornes et rattrape-câbles sur les pylônes de compression ; entonnoir de gare plein. Pylônes allégés et pylônes proches de la PWA recuits.

**Olympique (3S)** : sabot des pylônes P1, P2 et P3 en arc de cercle, galets au pas régulier ; machinerie amont croisée en 8.

**Corrections** : lecture hors bornes de l'embarquement sur un téléphérique encore vide (plantage possible en version publiée) ; pylônes du 3S fusionnés sans relire la carte graphique.

Vérifié : 7 chemins de nuanceurs, bancs au PC, 48 bancs sans écran, PWA sous WebKit (3S et Lanches : aucune perte, tampons 100 et 120 Mo).

## 1.56.1 — 7 novembre 2026 (PWA seule)

**Val Claret, porte 2** : sur iPad, passé la porte vitrée de droite, on tombait sur le sol du tunnel, à mi-hauteur de la fosse. Les pièces fixes des quais, fusionnées pour la PWA, réunissaient les deux gares en maillages de 3,3 km, que les collisions écartent comme les panoramas : le palier n'avait plus de sol. Elles sont maintenant fusionnées gare par gare. Vérifié sous WebKit : le skieur passe la porte et monte sur le quai sans tomber.

## 1.56.0 — 6 novembre 2026

**Réécriture du cœur, première vague** : les calculs refaits à chaque image passent en C++ (module du simulateur), avec le même résultat au bit près ou à quelques centièmes de millimètre, et l'ancien code en repli quand le module manque (PWA). Funiculaire : tracé de la voie (3 fois plus rapide), pose des rames et de leurs voitures (11 fois), bout de câble libre au culot (4 fois). Remontées : calage des galets des pylônes (70 fois), tables préparées à la construction de la ligne au lieu de la première visite (images de 40 à 150 ms supprimées). Sur une puce graphique intégrée, à bord du funiculaire : fil principal médian 4,5 → 3,2 ms.

**Moins d'objets à dessiner** : pièces des pylônes vues de loin fusionnées une fois par ligne et par matériau (−17 % d'appels de dessin à ski), véhicules au-delà de 700 m confiés à un seul maillage par ligne, salle des machines et funiculaire souterrain cachés quand on ne peut pas les voir (devant Val Claret, de 3 600 à 1 600 appels). Au cran 3 et au-delà : un néon de quai sur deux, à double énergie, et pare-brise sans calcul de lumière (−17 % et −19 % de temps de carte au quai sur puce intégrée).

**Entrée du skieur sans à-coup** : les collisions du décor se préparent par morceaux de 3 000 triangles, une tâche par image ; la plus longue passe de 41 à 4 ms.

**Val Claret** : garde-corps au bout du palier, derrière la porte du personnel en haut des quais. Tout droit après la porte, on tombait de 1,2 m dans le tunnel.

**Télésièges** : tapis d'embarquement des portillons à l'arrêt, une voie par place et grand STOP au bout ; plus de bande jaune. Zone d'embarquement élargie (3 m avant, 2,5 m après), chaque siège de la fenêtre essayé : on n'est plus traversé ni poussé par un siège qui n'embarque pas.

**Olympique (3S)** : pince remontée au-dessus du câble tracteur ; rail de débrayage et d'embrayage à chaque bout du lanceur des gares ; galets des cavaliers qui tournent sous le tracteur, libérés au passage d'une pince puis ralentis comme ceux du funiculaire.

**PWA, pylônes proches** : entre 150 et 200 m d'une ligne construite, pylônes au niveau intermédiaire (environ 1 200 triangles, galets visibles), téléchargé à la demande par pylône compressé, en mode normal seulement. Mémoire mesurée sous WebKit au pied de Tovière : tampons +2 Mo, tas inchangé.

**Corrections** : le skieur ne garde plus de référence à un véhicule démonté (erreurs en série au cran 4 allégé avec le décor haute définition) ; la boucle AUTO reprend son itinéraire d'une boucle à l'autre.

Vérifié : 7 chemins de nuanceurs, 61 bancs au PC, 48 bancs sans écran, PWA sous WebKit en secours 0, 1 et 2.

## 1.55.1 — 5 novembre 2026

Même contenu que la 1.55.0, dont la publication a été arrêtée par le contrôle de confidentialité de la CI (chemin absolu dans un banc). Seul le banc du 3S change.

## 1.55.0 — 5 novembre 2026

**Olympique (3S), cabine et relief** : la cabine ne traverse plus le sol à l'approche du grand pylône, à tous les crans. Le haut de la ligne est relevé de 3,3 m au-dessus des altitudes du document (3A 2718,35 m, 3B 2724,8 m) pour garder au moins 3 m sous la cabine balancée, hors abords des gares ; sur la grille à 25 m, une butte qui n'existe pas sur le relevé fin est abaissée localement.

**Installation du décor haute définition** : le pupitre affiche la progression du téléchargement, puis dit quand relancer le simulateur.

**Véhicules des lignes lointaines** (PWA) : ils s'arrêtaient net au-delà de 500 m ; ils avancent maintenant à tour de rôle, 3 lignes par pas.

**Siège fantôme en gare** (PWA) : une ligne en construction montrait déjà ses sièges immobiles et leurs collisions, traversés par les sièges de la version préparée d'avance, et bloquait le skieur. Elle se construit maintenant cachée, plus vite quand il est tout près, avec un message s'il arrive trop tôt.

**F10 pendant un relevé automatique** : le relevé automatique s'annule sans rien envoyer et le vrai démarre.

**Port occupé** : le pupitre prend à chaque lancement la première paire de ports libre ; un ancien viewer n'entend plus rien et se ferme seul en 30 s.

**Relevé automatique et vue cachée** : le délai s'arrête tant que la vue est cachée, et un relevé en cours s'annule sans envoi.

**Escalier de la terrasse à maille 50 m** (crans 3 et plus, PWA comprise) : il s'arrêtait 3,90 m au-dessus de la neige, le déblai des gares creusant ~4 m de trop. Les pièces des gares lisent un sol creusé comme à 25 m, agrandies de 25 m avec un fondu de 15 m. PWA : +8 à 11 k primitives, +6 Mo.

**Début de relevé** : la recherche des lecteurs audio est étalée, l'à-coup de 47 ms au départ tombe à l'image normale. Le compte des sons sous-estime les premières secondes du relevé.

**Câbles et galets** : paires de galets posées au point réel du câble (écart médian 8 → 0 mm au repos, 66 lignes), sabot du 3S au câble lissé (2,3 m → moins de 8 cm), profil des lignes calculé sur la grille à 25 m à tous les crans (Fontaine Froide : entrée en gare 21,3° → 4,2° ; Loyes : crête régulière ; pylônes de mauvais signe 26 → 6 au cran 4). Restent 6 pylônes de mauvais signe. La PWA ne le verra qu'après recuisson.

**Pince et charge** : bras articulé à la hauteur du mors, tige et roulement derrière ; guide d'entrée de gare (longueur et jeux estimés) ; un skieur seul au bout penche le véhicule (siège 6 places 2,5°, cabine 10 places 1,7°).

**Galets** : ceux de ligne tournent à leur vitesse réelle de près (45 m, 25 m sur le web, pas en profil allégé).

**L'Olympique** : chariot à 4 balanciers de 2 galets, porteurs à 0,80 m, rail de gare sur couronne rouge, motrice verticale, poulies bleues sur chevalet rouge, ouvrage à deux poutres cintrées, P1 et P2 d'après photos ; câble calé sur les relevés GPS et les altitudes connues. Valeurs estimées sur photo.

**Ciel** (PC en Vulkan) : le ciel physique gris terne est remplacé par un nuanceur, bleu d'altitude, horizon clair, soleil, nuages immobiles coupés au cran 3 et au-delà et en profil allégé ; coût dans le bruit. PWA et OpenGL inchangés.

**Crêtes et rochers sans le pack** (PC) : normales de la grille à 5 m posées en texture sur le maillage habituel, dès que le relief fin n'est pas affiché ; +82 Mo de mémoire vidéo, GPU presque inchangé sur 5070 Ti. Collisions et sol inchangés. `--sans-normales` le coupe.

**Parois raides** (pack) : sur les pentes très raides, la photo verticale étirée en traînées est remplacée par sa couleur moyenne et un grain projeté sur les plans verticaux ; +0,1 à +0,27 ms de carte en 4K. Motif fin à 9 m parfois visible sur grande paroi claire.

## 1.54.1 — 5 novembre 2026

**Pack haute définition installé tout seul** : le simulateur télécharge le pack (819 Mo) en arrière-plan au lancement, le vérifie et le pose dans le dossier de données de l'utilisateur, où les mises à jour ne le touchent pas. Un téléchargement coupé reprend au lancement suivant ; le pack sert au lancement suivant du viewer 3D une fois complet. Le viewer dit d'abord si la machine s'en servirait : pas de téléchargement sans carte dédiée assez fournie, ni sans 1,8 Go de place libre. Aucune barre de progression. Le pack reste hors de la PWA.

**Départ selon la machine** : le cran de départ tient compte de la mémoire vidéo et de la résolution (carte dédiée de plus de 7,5 Go : 0 ; 5 à 7,5 Go : 1, ou 3 sur écran plus défini que 2560×1600 ; moins de 5 Go : 3 ou 4 ; puce intégrée : 4). Sur puce intégrée ou rendu logiciel, profil allégé repris de la PWA : à carte égale au cran 4, appels de dessin 490-1394 → 383-1056, primitives 1,2-3,0 M → 0,5-1,2 M. Le relief fin et le pack passent au cran 1 sur carte dédiée. Simulé seulement, sur une seule carte : aucune mesure sur une vraie petite machine (rapport du 24/10 : 1 à 20 s par image sur puce intégrée en 1.31.1).

**À-coups** : entrée en skieur ~280 → 35-41 ms ; fin de chargement 430-450 → 88-91 ms et ~255 → 101-110 ms. Repli automatique refait : les effets passent d'abord, FSR 1 au lieu de FSR 2 aux crans 6 et 7. Reste 210-216 ms au début de la préparation du skieur. PWA inchangée sur l'entrée en skieur.

**Détail de neige et de roche sans le pack** : PC seulement, à tous les crans, à moins de 200 m ; +0,04-0,05 ms de carte sur 5070 Ti. `--sans-detail` le coupe.

**Relevé de fluidité automatique** (PC) : une minute de mesure après 30 s à 4 min dans la rame ou à ski, sans rien afficher ; au plus 5 par version, un par situation et par séance. Envoyé comme un relevé F10, et seulement si l'envoi des rapports a été accepté.

**Forêt** : sur machine au sol au mètre, conifères détaillés jusqu'à 1 km au lieu de 400 m, cônes jusqu'à 5 km au lieu de 2,5 km ; environ +0,85 ms de carte en 4K en forêt.

**Pupitre** : tableau de bord redessiné à 10 Hz quand la 3D est affichée, repeint médian 9,7 → 5,4 ms.

**Compteur en bas du pupitre** : il affichait la cadence du pupitre (minuterie de 16 ms, 62 fps fixes), jamais celle de la 3D. Il montre maintenant `3D n i/s` quand le viewer tourne, et `pupitre n fps` sinon.

## 1.54.0 — 5 novembre 2026

**Pack haute définition** (PC, facultatif, environ 780 Mo à poser dans `pack_hd/` à côté de l'exécutable ; sans lui, rien ne change, et la PWA ne le charge jamais). Sol au mètre sur tout le domaine depuis le LiDAR HD de l'IGN, photo aérienne IGN au mètre, 113 376 arbres relevés au LiDAR et retirés des emprises de bâtiments (BD TOPO), détail de neige et de roche à bout de ski, données sous Licence Ouverte Etalab 2.0. Construit par `tools_relief_hd.py`, décodé en C++ sur tous les cœurs au chargement. Le niveau est choisi d'après la mémoire de la machine : sol au mètre (1,45 Go de grille, 1,1 Go de mémoire vidéo), sol à 2,50 m (230 Mo, 300 Mo) ou grille du dépôt. Sous les ouvrages et le long des voies, le sol reste celui de la grille à 5 m : pylônes et câbles n'ont pas bougé.

**Coût mesuré** (5070 Ti, 5900X, release, sans vsync) : en 4K à ski 5,0 ms par image au médian, 10,1 ms au 99e centile, 2 images au-dessus de 25 ms sur 39 151 ; à bord 5,0 et 8,5 ms ; en 2388×1668 à ski 4,1 et 9,9 ms. Mémoire vidéo du système au plus 5,3 Go, mémoire vive du jeu au plus 4,6 Go. Mode `--client` mené par un émetteur d'essai, pas par le vrai programme PC : 4,4 ms en 4K. Non vérifié sur une vraie machine moyenne : le niveau à 2,50 m et ses seuils n'ont été forcés que sur cette carte. Pas de collisions avec les arbres de la forêt.

**Pack abîmé** : 13 cas essayés sans plantage en chargement. Relief absent, tronqué ou faux : retour à la grille à 5 m. Photo ou arbres abîmés : le relief au mètre reste. Limite connue : quelques Ko corrompus au milieu de la photo ne sont pas détectés et peuvent donner une tuile fausse.

**Sortie de chargement** : quitter pendant le chargement ne fige plus le processus (défaut du fil de préparation avec le pack).

**Skieur coincé dans un ouvrage** : le filet de sécurité voit maintenant un corps enfoncé dans le décor, où ses anciens essais passaient alors que la marche restait bloquée. Touche tous les rendus, PWA comprise.

**Saut à pied hors de la zone du sol au mètre** (avec le pack) : le sol n'était posé qu'à la vérification suivante, jusqu'à 1,3 s plus tard ; le skieur passait dessous, chutait 2,5 s puis revenait à son dernier sol sûr. Il est maintenant posé à l'image suivante.

**Galerie de secours** : remblai par pas de 4 m au lieu d'un seul palier par tronçon, qui faisait de grands trapèzes sombres dans le versant avec le pack. Sur la PWA, aucune différence aux deux vues comparées : les dents de scie sombres au-dessus du portail, sur le relief à 25 m, étaient déjà là et restent.

**Pilote automatique à ski** : la descente auto du banc passe de 9 min 07 à 11 min sur le sol au mètre. Écart gardé, cause non établie.

**PWA** : à regard fixe sur 8 caps sous WebKit, Tovière 548 k primitives et 412 appels, Leissières 393 k et 195, 321 Mo écrits, aucune perte WebGL : identique à la 1.53.13 (548 k/410, 394 k/196).

**Reste ouvert** : à-coups de 426-456 ms et 219-233 ms au chargement, entrée en skieur jusqu'à 278 ms ; repli automatique peu efficace (0,2 ms environ) ; `bench_coince` passe sur 7 graines sur 8 avec le pack et 8 sur 8 sans : un filet de 0,92 m vers (-544 ; 3028 ; 3116), zone déjà connue, jamais de vrai blocage ; plantage en quittant dans les 10 s environ après l'entrée en skieur, pendant la construction d'une remontée, antérieur au pack, relevé sans écran, cause inconnue.

**Relief fin à 5 m sur tout le domaine** (PC partis au cran 0 ; ni le web ni les crans suivants, relief à 25 m inchangé, vérifié ligne à ligne sur le câble et le sol). Altitude IGN RGE ALTI (`tools_relief_fin.py`), 15,5 Mo, fusion en C++ ; sans le module, repli sur 25 m avec un message au journal. Le choix est fait au chargement et ne suit pas le régulateur : changer de cran ne bouge ni le sol ni le câble (banc du relief fin).

**Pylônes réajustés sur ce sol** (`data/remontees/geometrie_fin.json`, 45 lignes) : hauteurs seules, jamais plus de 4 m au-dessus de celles à 25 m ni au-delà des bornes mesurées ; Leissières et deux pylônes de Borsat posés à la main. Sur 63 lignes : dépassement des galets 629° → 628°, pylônes au-delà de 1° 174 → 169. Écarts connus : Rogoney, Vallon de l'Iseran et Borsat perdent en galets ; la mesure de contact (`bench_sol_lignes_3d.gd`, prudente) voit encore 10 lignes contre 17 à 25 m où un véhicule pourrait toucher, dont la perche du Col du Palet.

**Coût** : 7,4-7,7 s au lieu de 7,3-7,5 s jusqu'à la fin du chargement, 55 Mo de plus ; images au-dessus de 25 ms 29 et 28 contre 29 et 27 sur deux boucles, mais environ 80 images de plus entre 20 et 25 ms, cause non trouvée. Collisions du sol fin à 2 ms par image.

**Ombres portées sur la neige** (PC, cran 0 seulement ; ni le web ni les crans suivants). Le relief n'est pas éclairé et ne recevait donc aucune ombre : un soleil
dédié, pour lui seul, assombrit la neige là où pylônes, véhicules et bâtiments font de l'ombre ; ailleurs le rendu ne change pas. Boucle de 16 min en 4K : GPU p95 8,14 → 9,83 ms,
16 images sur 42 991 au-dessus de 14 ms (max 15,46), fil de rendu p95 2,57 → 3,01 ms, aucune descente de cran.

**Fil principal à ski.** Collisions du tunnel construites pour un skieur sur la neige, pièces fines des gares refaites en double à chaque carré de relief (26 à 54 ms), portées de toutes
les lignes réglées d'un bloc à chaque changement de détail (72 à 103 ms). Boucle de 11 min en 4K : images de plus de 25 ms à ski 20 → 2.

## 1.53.13 — 4 novembre 2026 (PWA seule)

**Beaucoup moins à dessiner.** Au pied de Tovière sous WebKit, regard du saut : 2,33 M de triangles et 1 563 appels de dessin en 1.53.12, 0,71 M et 673 avec les véhicules, pylônes, panneaux et lignes lointaines allégés. Puis, à position fixe sur 8 caps : 410 appels en moyenne à Tovière (689 avant les lanceurs et portillons), 196 à Leissières (396). Gain réel sur iPad encore à relever.

**Véhicules et pylônes de loin** : versions allégées à lumière cuite au-delà de 60 et 150 m, véhicules cachés retirés du tampon (ils comptaient tous leurs triangles). **Panneaux de piste** : simple disque au-delà de 350 à 700 m, sans nom ni liseré ; jalons à 12 triangles. **Lanceurs et portillons** : fourches fusionnées, pneus immobiles au-delà de 45 m, portillons immobiles et fermés au-delà de 60 m. **Gares du funiculaire** : masquées au-delà de 4 à 5 km.

**Corrigé** : galets de compression à hauteur de la tête horizontale ; véhicules collés au départ (dernier écart de la boucle trop court) ; sortie de cabine au joystick ; saut vers une remontée qui posait la caméra dans un bâtiment (skieur écarté jusqu'à 20 m de plus). Mémoire : 320 Mo de pages écrites contre 298 à 305, à surveiller.

## 1.53.12 — 4 novembre 2026 (PWA seule)

**Moins de programmes graphiques.** Shaders des façades de gare et des catadioptres partagés au lieu d'être recompilés par matériau, pré-passe de profondeur coupée : 534 → 346 sur un tour Olympique + Lanches sous WebKit. Effet sur les plantages iPad à vérifier.

**Hauteurs de pylônes justes sur la PWA.** L'exporteur mêlait celles du relief fin à celles du relief à 25 m (bug du 3 novembre). Hauteurs recalculées ensuite sur le sol affiché, positions inchangées.

**Sortie des gares.** Le pylône voisin d'une gare reçoit le câble à l'horizontale et se rapproche si le sol monte ; un pylône de compression en tête de ligne remplace la batterie sans numéro. Poteaux des batteries restantes jusqu'au sol réel.

## 1.53.11 — 4 novembre 2026 (PWA seule)

**Leissières : pylônes refaits.** Positions tirées de la description de l'utilisateur, d'OSM, de la vidéo image par image et de 6 passages GPS : P13 à 126 m, replat P11-P10, crête P8 à P4 en arrondi sur un replat de 30 m. Reste P8 très sollicité (25°) et un replat en facettes sur le relief à 25 m.

**Gares et pylônes.** Pneus dans le bon sens selon le côté de la montée. Un pylône tombé dans une gare déplacée n'est plus supprimé (Vallon : tout glissait d'un cran). Plus de galets en lévitation : un pylône à moins de 45 m du nez fait le raccord, les autres batteries ont un poteau. Gare amont des Brévières sortie de celle des Boisses. Croisement Vallon/Pyramides sur un fût droit à deux étages. Chalets de bois près des gares. Plinthes de rambarde dans le bon sens.

**Véhicules sous la neige.** Hauteurs recalculées sur le sol réel sous les deux brins, 4,8 m de garde visés ; quelques passages restent en dessous.

**Fornet.** Suspente en cadre en A centré, châssis rouge, toit sans garde-corps ; forme des bouts et baies pas encore refaites.

**Caméra du skieur.** Zoom en pinçant et recul plus grand, regard vertical en 1re personne, vue qui garde son angle dans les virages.

**Salle des machines.** Rayons des poulies et repère du câble tournent à chaque image.

## 1.53.10 — 4 novembre 2026 (PWA seule)

**Lignes vues de loin sur la PWA.** Une version très allégée de chaque remontée, téléchargée à la demande, s'affiche au loin puis cède la place à la ligne construite en approchant (66 lignes, 30 Mo sur le serveur ; sans réseau, seuils habituels). Sous WebKit au pied de Tovière, niveaux normal, allégé 1 et 2 : 100/80/66 Mo de tampons, contre 109/81/65 Mo, avec 6, 3 et 6 lignes de plus à l'écran. Vu de près, le rendu reste grossier : teintes des sièges, gares incomplètes. Essai sur iPad à faire.

**Données des remontées en binaire** (`data/remontees/lignes.bin`, contenu identique octet par octet) : 7 Mo de mémoire écrite en moins en jeu sur la PWA (305 → 298 Mo), et une compilation des scripts moins gourmande.

**Télésièges : bras de suspente relié au siège.** Il s'arrêtait 8 cm devant l'attache de la poutre de tête, sans la toucher (retour d'essai sur iPad) ; son bas revient maintenant jusqu'à elle, sur tous les sièges.

**Télésièges 3 places : repose-skis refaits.** Une seule tige décentrée de 25 cm, rien pour la 3e place : ce sont maintenant deux T noirs séparés de 0,45 m, symétriques, aux limites entre places. Nombre, position et largeur relevés sur photos, relevée seulement ; hauteur et avancée en position baissée non vues, inchangées.

## 1.53.9 — 3 novembre 2026 (PWA seule)

**Modes allégés de la PWA : plus nets, moins lourds.** Densité d'écran limitée à 1,5 et photo du relief à 1 024 px. La 3D passe de 60 % à 100 % de cette densité en allégé 1, anti-crénelage rétabli, et de 50 % à 80 % en allégé 2 : l'image n'est plus pixelisée après un plantage. En mode normal, le rendu ne descend plus sous 70 %. Sous WebKit, au pied de Tovière : allégé 1 à 123 Mo de textures et 51 Mo de tampons de rendu, allégé 2 à 117 et 17 Mo.

**Télésiège des Leissières** : pylônes numérotés dans l'ordre d'exploitation, P14 au départ et P1 à l'arrivée ; compositions de galets inchangées, conformes au relevé.

## 1.53.8 — 3 novembre 2026 (PWA seule)

**Tampon 2D réduit sur la PWA** : `gl_compatibility/item_buffer_size` de 16 384 à 2 048 éléments (web seulement) ; il réservait 28 tampons de 2 Mo. Plafonds tablette abaissés à 100, 75 et 60 Mo. Sous WebKit : menu 90 → 43 Mo ; au pied de Tovière, 109 Mo et 16 315 tampons en mode normal, 81 Mo et 13 236 en allégé 1, 65 Mo et 10 973 en allégé 2. Plantages réels à 265, 199 et 160 Mo. Effet sur l'iPad à vérifier, carte des pistes comprise.

**Matériau palette sur la PWA** : couleur des matériaux unis passée dans les sommets, 16 matériaux partagés au lieu de centaines (web seulement ; banc : `--palette`). Au pied de Tovière en allégé 2, sous WebKit : 10 830 tampons contre 12 093 ; 112 Mo contre 114. Les programmes graphiques ne baissent pas (316 mesurés).

## 1.53.7 — 3 novembre 2026 (PWA seule)

**Mémoire de la PWA sur iPad** (web seulement ; plantage à la montée dans le TCD10 Tovière en 1.53.6). Numéros de balise posés en flux autour du joueur au lieu de 1 669 textes permanents, Val Claret et Grande Motte fusionnées, câble du funiculaire en segments de 30 m au lieu de 15, rayon de construction de 120 m en mode allégé 2. Mesuré sous WebKit avec la signature tactile d'un iPad, au pied de Tovière : 209 Mo et 15 747 tampons en mode normal, 192 Mo et 14 088 en allégé 1, 168 Mo et 11 496 en allégé 2. Les plantages réels avaient eu lieu à 265, 199 et 160 Mo (31 265, 25 104 et 23 849 tampons) : le nombre de tampons baisse de moitié environ, moins la mémoire. La perte de contexte ne se reproduit pas sous Linux : l'effet sur l'iPad reste à vérifier sur l'appareil.

**Sommets soudés sur la PWA.** Les maillages sans index répétaient chaque sommet à chaque triangle : ils sont soudés à la construction, et les fusions identiques des rames et de leurs voitures partagent une seule géométrie. Plafonds de tampons de la tablette abaissés à 150, 120 et 105 Mo. Au pied de Tovière, sous WebKit : 152 Mo et 17 463 tampons en mode normal (8 lignes), 132 Mo et 14 969 en allégé 1 (4 lignes), 114 Mo et 12 093 en allégé 2 (1 ligne). La soudure ne prend que 240 à 270 ms au total. Les chiffres de tampons remontent un peu (un tampon d'index par maillage). PC inchangé, sauf avec les options de banc `--indexer` et `--partage-rames`.

**Télésiège des Leissières** : pylônes repositionnés d'après le relevé GPS (P11 à 130 m, hauteurs de P10 et P11 revues).

## 1.53.6 — 3 novembre 2026

Paquet Windows : pip est posé depuis sa roue, le script d'installation habituel refusant désormais de s'exécuter ; la Release 1.53.5 n'a pas pu être construite. Contenu du jeu identique à la 1.53.5.

## 1.53.5 — 2 novembre 2026

**Gares creusées dans la pente.** Elles étaient posées au plus haut du terrain sous leur emprise, jusqu'à 18 m au-dessus du sol côté aval. Le relief est abaissé sous l'emprise, avec un talus autour : hauteur au-dessus du point le plus bas, médiane 2,9 → 1,6 m, 90 % des gares sous 7,4 → 4,6 m (Lanches amont 8,3 → 3,4 m). Grille à 25 m : le déblai se fait donc sur des mailles entières.

**Géométrie recalculée.** Précalcul complet (effort 400) des 45 lignes concernées sur les nouveaux profils creusés : dépassement cumulé 1 055° → 663° entre le calcul de départ et le résultat, portées sous la garde 15 → 12. Le pire : Grand Huit 29,3°, Datcha 19,3°, Mont Blanc 16,2°. Crête de Leissières conservée, réglée à la main.

**Lanches près de la Vanoise.** Le câble passait dans le sol à d = 2 046 m. P19 à P22 relevés (hauteurs estimées, au-delà des mesures vidéo) : garde 4,6 m au pire, plus aucune portée sous la garde, dépassement de la ligne 42°.

**Câble immobile.** Il fléchissait sous chaque véhicule, par deux calculs différents pour le câble dessiné et pour la pince : celle-ci passait au-dessus ou en dessous, et le câble ondulait en permanence. Plus de flèche locale ; seule reste l'onde des arrêts d'urgence.

**Câble sur les galets.** Il cassait en un point au droit du pylône, et le pas de 3 m décalait la cassure avant les galets. Il suit maintenant un arc sur la longueur du train, tous les 0,5 m, et les galets se calent dessus partout, batteries de gare et téléskis compris : écart maximal de repos 0,71 → 0,40 m.

**Brévières.** Constructeur corrigé : Poma.

**Pince débrayable refaite d'après les photos, sur le modèle de l'A-108.** Toutes les lignes débrayables (ressorts bleus sur Tommeuses, Bollin, Fresse) : corps court qui ne descend pas sous le câble ; pièce articulée en bas du corps, mors d'un côté, bras de l'autre, poussé vers le haut par deux ressorts bleus derrière le corps (ils le traversaient) ; galets de roulement plus petits, sous les ressorts ; roue cylindrique au sommet ; patin noir au-dessus de la pince, décalé hors des galets de compression, sous les pneus du lanceur, qui suivent. Rail d'ouverture aux deux bouts du lanceur seulement : le mors s'ouvre jusqu'au débrayage, puis se referme à vide ; même chose à l'embrayage.

**Rester dans la cabine.** Sans bouger à l'arrivée, on suit maintenant la cabine et l'on se rassoit pour le retour ; au premier pas, on est libre de sortir. Elle repartait sans soi, ou l'on restait debout. Nouveau banc `cabine_retour` : aller-retour complet.

**Piques « resté à bord ».** Nouvelle série, adaptée à la télécabine, au téléphérique et au 3S, et au télésiège repris dans les 90 s après l'arrivée. Arrivée en bas : ses propres piques, au lieu de « vous êtes en haut ».

**Carte des pistes.** Elle s'ouvre à gauche de la colonne de boutons, qu'elle recouvrait, y compris le sien : une fois ouverte, on ne pouvait plus la fermer.

**Galets.** Au moins 4 sous le câble et 4 au-dessus sur chaque pylône (un « 4 SC » faisait 2 + 2), sur les télécabines et les télésièges, sauf les télésièges fixes pour débutants (Rosset, Panoramic, Village, Almes, Cema), d'après un retour d'utilisateur. Leissières P11 passe à 12 galets. Téléskis non concernés.

**Véhicules.** Pince A-108 aux cotes relevées sur les sièges des Tommeuses (11 436 → 9 548 triangles). Sièges Études de Transports : tôle pleine percée de 4 trous au lieu du treillis. Poulies des Tommeuses : Ø 7,20 m en aval, Ø 6,10 m en amont, câble et galets de déviation suivent ; en aval, la pince mord la jante de 3 cm dans le demi-tour. Logos des télécabines : le panneau passait sous la caisse sur Omega, Diamond et Symphony ; « TIGNES » ajouté (lettrage du jeu), encre claire sur les caisses noires.

**Relevés de pylônes.** Legettaz : 5 pylônes (P4 estimé). Col du Palet P3 et Combe Folle P8 : compressions, d'après les reportages. Positions confirmées en vidéo : Col du Palet, Chardonnet (brin montant), Fontaine Froide.

**Crête de Leissières.** Quatre pylônes centrés sur le sommet, deux de chaque côté (547, 561, 575, 589 m), au lieu de trois d'un côté et un de l'autre : déviation du câble de 17 à 18° sur chacun, au lieu de 33° sur deux d'entre eux. Positions et hauteurs **estimées** pour obtenir cette courbe : le premier côté est passe à 18,6 m, la vidéo donnait 5 à 8 m sur la crête.

**Construction des lignes allégée.** Chaque petite pièce d'une ligne (boîte, cylindre) partait à la carte graphique dès sa pose, puis la fusion la jetait : 40 000 par ligne. Les pièces identiques partagent maintenant le même envoi le temps de la construction : 2,6 millions → 100 000 sur les 66 lignes du banc, lignes avec une image de plus de 40 ms 11-12 → 6 (1 essai sous Linux, sans écran). PWA à 824×384 dans WebKit, entrée en skieur à l'arrêt : tampons créés 196 000 → 47 000, vivants 29 936 → 22 367, mémoire 210 → 207 Mo. Non mesuré sur PC avec écran ni sur téléphone.

## 1.53.4 — 2 novembre 2026

**Mémoire des remontées divisée.** Sur un téléphone Android, WebGL s'est perdu après 368 s, à 325 Mo de tampons (47 775). Chaque ligne pesait 40 Mo : chaque paire de galets et chaque pneu de lanceur avait son propre maillage, soit la moitié des sommets de la ligne (Lanches : 788 000 sur 1,6 million) et 800 de ses 1 300 maillages. Ils sont maintenant partagés, sans changement à l'image. Mesuré dans WebKit à 824×384, au même endroit, à l'arrêt : 285 → 210 Mo, 45 182 → 29 936 tampons. Non essayé sur le téléphone lui-même : la limite exacte de l'appareil reste inconnue.

**Plafond de tampons sur la PWA.** 200 Mo sur téléphone, 350 Mo ailleurs, 180 et 140 Mo après une perte de WebGL. Au plafond, on ne construit plus que la ligne à moins de 400 m, en démontant d'abord la plus lointaine. Ce démontage n'a pas été déclenché en essai : à l'arrêt, le plafond arrête seulement les constructions.

**Ancien moteur en cache.** Un moteur gardé d'une version plus ancienne pouvait démarrer avec les fichiers neufs (« need dylink section »). La page vide alors son cache et se recharge, une seule fois.

**Bulle des Lanches.** Fermée, la face avant est verticale au lieu de déverser, s'avance de 0,85 m depuis le moyeu au lieu de 1,05 m, et le toit passe à 1,15 m au-dessus de l'assise (0,90 m avant, sous le casque à 0,94 m).

## 1.53.3 — 2 novembre 2026

**Sur le toit de la gare en une image.** Pendant les 10 s qui suivent une dépose par la carte, le skieur était reposé à chaque image sur
le premier sol trouvé en partant de 40 m au-dessus de lui : passer sous un auvent le mettait sur le toit (+6,27 m à Leissières, reproduit 3 fois sur 3),
refuge compris. Cela ne joue plus que s'il ne touche plus le sol, le cas prévu (talus d'une ligne voisine construit autour de lui). Nouveau banc `mur`, vraies touches
contre les murs trouvés au rayon sur 3 lignes : 11 murs, plus grand saut 1,04 m, filet jamais déclenché.

**Son de ligne des télécabines.** `tcd_ligne` passe de 1,5 s à 18,5 s, pris sur le passage désigné par l'utilisateur et coupé à 0:53 au lieu de 0:54 :
le raccord tombe à +0,3 dB (−2,0 dB jusqu'à 0:54), avec le même spectre de part et d'autre (<100 Hz 72 et 69 %, 100-300 Hz 25 et 28 %), et le
pylône qui approche reste dehors. La source garde un saut d'environ 5 dB à 0:44. Niveau moyen −27,8 dB contre −20,6 : même gain que les autres sons
`tcd_*`, ce passage est simplement plus calme. Mesuré seulement : l'écoute reste à faire.

**Sons des télésièges débrayables.** Les compressions et les support-compression ont leur propre prise, au lieu du son de pylône porteur. Vérifié par banc, écoute à faire.

**Pylônes inclinés.** Sur les fortes pentes, le fût penche et la tête lui reste perpendiculaire ; le câble ne bouge pas.
Règle **estimée** : 0,9 × pente locale du câble, plafond 25°, tirée d'une seule vue de côté (arête d'une ligne Garaventa, 3 pylônes)
et étendue sans mesure à tous les fûts tubulaires. Non concernés : treillis du 3S, téléskis, pylônes de nez des gares.
Le massif en béton s'incline avec le fût (retour d'utilisateur) et sa collision aussi. Le pied se cale sur le relief affiché, plus sur le
profil de la ligne : il flottait jusqu'à 1,31 m (Cugnaï) ou s'enterrait jusqu'à 1,70 m (Merles) ; écart mesuré désormais nul sur les
595 pylônes inclinés (721 pylônes vus). Sur un dévers, un coin du massif se décolle encore du sol de 1,09 m au pire : le béton descend donc
à 1,75 m sous le pied. La plaque de la passerelle, qui se voyait de loin comme un rectangle gris, devient une passerelle ajourée, avec
garde-corps refermé et échelle courte jusqu'à la traverse.
Coût en triangles par ligne : Leissières 237 272 → 255 904 (+7,9 %), Tovière 291 576 → 312 532 (+7,2 %), Grand Huit 180 928 → 196 716 (+8,7 %),
même nombre de nœuds. Vue fixe : Tovière +0,3 à +1,2 % de primitives, Grand Huit +0,9 à +3,5 % ; les appels de dessin varient d'un essai à l'autre
(Tovière 281 avant, 281 à 312 après) et ne permettent pas de conclure. Leissières non comparable. Bancs : 37 sur 37 sous Windows au commit final.
La marge baisse : images de plus de 16,7 ms au banc sans synchro écran, tournée de 6 lignes 144-172 → 223-224, Fresse 79-96 → 121-138, à cause des petites pièces de tête (sans elles 150-172 ; l'inclinaison ne coûte presque rien). En jeu à 60 Hz sur RTX 5070 Ti, image moyenne inchangée ; écran 120 Hz et machines plus faibles non mesurés.

**Régulateur sur PC.** Relevé d'une RTX 5070 Ti en 4K : les remontées passaient au détail réduit à l'entrée en mode
skieur et n'en revenaient jamais. Le temps du fil principal comptait aussi le dessin et l'attente de l'écran, soit au moins
16 ms à 60 Hz, alors que le retour au détail exige moins de 8,3 ms. Il mesure désormais les scripts et la physique.
Vérifié sur PC en 4K (16 min, train puis ski) : le détail revient à 0 en ~100 s et y reste ; temps du fil principal à 2-3 ms en médiane.

**Vue de dos dans la rame.** La caméra traversait le plafond : écran beige à quai, brun à rayures dans le tunnel, sur
tout le trajet. La caméra s'arrête maintenant sous le plafond (y 1,57 → 1,33 pour un plafond à 1,45, vérification ajoutée
au banc `skieur`, qui échoue sans le correctif). Le corps du skieur n'est pas concerné.
À quai, elle sortait aussi par les portes ouvertes et sautait dehors (1,7 m en une image) : les flancs de la caisse
l'arrêtent maintenant quand on est à bord (16 facettes qui épousent le tube de la caisse, écart à l'axe 3,08 → 1,25 m, ce qui fait disparaître l'aplat noir
à l'entrée du tunnel). Il reste un saut de caméra d'environ 0,8 m au droit des portes.

**Skieur qui coince.** Nouveau banc `coince` : marche aléatoire enchaînée dans les gares, chaque segment droit étant prouvé
praticable au préalable (sol, marches ≤ 30 cm, place pour le corps). Sur 1 200 segments : 9 arrêts avant correction, 4 après,
aucun blocage complet dans les deux cas. **Le problème n'est pas réglé partout** : sur un essai plus long (18 000 segments, 12 graines, avant le correctif du
toit), 22 arrêts, 13 reprises par le filet et 2 vrais blocages, l'un à l'entrée du tunnel haut de la gare amont, l'autre contre un objet mobile non identifié.
- La montée de marche et le contournement ne dépendent plus d'un contact « mur » détecté : la tête qui touche, qui n'en est
  pas un, arrêtait le skieur net. Hauteur de marche essayée de 40 à 8 cm.
- Filet : commande tenue, moins de 10 cm parcourus en 1,2 s et aucune des 8 directions libre (corps pris dans le décor) → reposé
  à la place libre la plus proche, à pied comme à ski. Contre un simple mur, rien ne se passe. Repli limité à 5 m ; refuge seulement après 6 s.

**Fermeture pendant une construction de remontée.** Fermer la fenêtre 3 à 10 s après l'entrée en mode skieur la bloquait
parfois plus de 60 s (2 essais sur 6 sur PC). L'attente du fil de construction est maintenant bornée à 1,5 s, en vidant les
ordres de rendu ; au-delà, le processus se termine. La cause exacte du blocage reste une hypothèse.

**Véhicules.** Suspentes aux longueurs mesurées en vidéo : télécabines 1,15 → 1,50 m, 3S 2,15 → 2,65 m, téléphériques 4,6 → 5,2 m,
sièges 8 places 3,4 → 3,9 m de la pince à l'assise. Le skieur assis balance avec son siège ou sa cabine (sa tête entrait dans
la vitre). Vérifié par les bancs, et à l'écran sur captures : cabine et sièges au passage d'un pylône ; 3S et téléphériques de loin seulement.

**Fosse de la gare basse.** En descendant l'escalier du personnel, on marchait sur le plancher du tunnel à −2,65 m, à
mi-hauteur. Son flanc est maintenant fermé le long de l'escalier, et l'on descend jusqu'au fond.

**Pylônes d'après les vidéos de la ligne et les plaques.** Listes de pylônes revues sur trois lignes, hauteurs bornées
pylône par pylône :
- Grand Huit : numéros lus sur les plaques ; deux pylônes à 484 et 607 m retirés, galets replacés (support-compression en
  P5-P6). P1 et P12-P14 estimés.
- Tovière : passages recomptés en vidéo ; pylônes de 305 et 906 m retirés, P15-P16 ajoutés contre la gare, estimés.
- Leissières : P2 de 65 à 32 m (estimé : aucun pylône vu à 65 m).

Géométrie recalculée (effort 400), dépassement des galets sur ces trois lignes : 171° → 108° (Tovière 2,5°, Leissières 53°,
Grand Huit 53°). Sept autres lignes dont les suspentes ont changé, recalculées : 51° → 28° au total, 2 portées sous la garde au lieu de 3. Rogoney : pylône de 240 m retiré, un ajouté vers 524 m, 9,5°.

**Bancs.**
- `skieur` et `ski` repassent au vert. Ski : 0,000 m d'écart hors des gares ; 6,8 cm dans leurs pièces fines, où la
  collision (triangles de 2 m) et `hauteur_sol` (bilinéaire) diffèrent, tolérés désormais jusqu'à 10 cm.
- `auto` et `voyages` rendent un verdict au lieu d'un simple relevé.
- `salle_machines`, `train_mesh` et `aiguillage` écrivent dans le dossier temporaire du système : sous Windows,
  ils tournaient sans fin.

## 1.53.2 — 1er novembre 2026

**PWA : entrée en mode skieur sur iPad.** Essai sur iPad 11 pouces en 1.53.1 : contexte WebGL perdu 24 s après
le lancement, en mode skieur, avec 368 Mo de mémoire vidéo seulement, et même au niveau de secours 1.

- **Faces des panneaux de piste en atlas** (`textures/web/panneaux_atlas.png`, `bake_panneaux_web.gd`) : une
  SubViewport et une relecture par piste créaient une rafale à l'entrée. Mesure WebKit : textures créées 2 329 → 126,
  vivantes 410 → 97, 207 → 159 Mo. Faces en 128 px au lieu de 192 sur le web.
- **Message du moteur supprimé** : son `alert()` bloquait la relance allégée jusqu'à « Fermer ».
- **Rapport de perte plus précis** : programmes de shaders, temps depuis le dernier, textures, tampons et
  FBO vivants, état publié toutes les 2 s.

Vérifié sur iPad 11 pouces (Safari 26.5.2) : plus de perte du contexte en mode skieur, plus aucun rapport.
La perte survenait à 368 Mo de mémoire vidéo seulement : c'est la rafale d'entrée qui était en cause, pas le volume.

Bancs sur le NAS : 33 sur 35 au vert. Les deux échecs (écart au sol de 6,8 cm pour 5 cm tolérés dans le banc ski,
escalier de la fosse du banc skieur) sont identiques sur la 1.52.0.

## 1.53.1 — 1er novembre 2026

**PC à carte intégrée.** Non essayé sur le PC concerné (5700G, Vega 8) : à confirmer par son relevé.

- **Nouveau dernier cran (7)** : rendu à 70 %, 30 i/s, portées des remontées de la PWA et détail minimal.
  Les ombres étaient déjà coupées partout : ce levier-là n'existait pas.
- **Fermeture sur une 3D figée** : `SetParent` attendait la réponse de la fenêtre Godot, et le simulateur
  restait bloqué avec elle (rapport du 24 octobre). Fenêtre sans réponse à 200 ms : Godot est tué d'abord.

## 1.53.0 — 1er novembre 2026

**PWA : pertes du contexte WebGL sur iPad.** Les rapports du 29 octobre montrent `createProgram`
qui renvoie null quelques dizaines de secondes après le lancement : le contexte WebGL est perdu.
Mesures dans WebKit (compteurs posés sur les appels WebGL), au lancement puis relief chargé, avant le mode skieur :

| | avant | après |
|---|---|---|
| tas wasm | 286 → 412 Mo | 199 → 239 Mo |
| textures | 189 Mo | 138 Mo |
| tampons de rendu (MSAA) | 60 Mo | 30 Mo |
| moteur JS + wasm | 5,5 + 42,6 Mo | 0,3 + 37,7 Mo |
| tampons graphiques créés par dessin des instruments | 145 | 52, aucun à l'arrêt |

- **Perte du contexte rattrapée** : rapport avec l'état du jeu, puis relance automatique en mode
  allégé (2 niveaux gardés pour cette version sur cet appareil : crans, anti-crénelage, portée des
  remontées) ; si elle se reproduit au niveau 2, un écran explicite remplace la relance en boucle.
  Page cachée : relance au retour, sans changer de niveau.
- **Moteur web sans modules** : le moteur « dlink » était livré alors que le module C++ n'est pas
  déployé (`MODULE_WEB=1` le remet pour un essai).
- **Textures web** déjà réduites (`textures/web/`, `tools_textures_web.py`) : les originaux ne sont
  plus envoyés à la carte puis relus. Originaux exclus de l'export Web.
- **Anti-crénelage web** ×4 → ×2, coupé au cran 6 et en mode allégé.
- **Instruments** : redessinés seulement si une valeur affichée change et jamais quand ils sont cachés (leur cache se
  rendait aussi en vue skieur), salle des machines à 7,5 Hz sur le web, mini-carte à 15 Hz au lieu de
  chaque image. `HUD.disque/segment/contour` remplacent `draw_circle/line/rect` : en OpenGL, ces
  derniers recréent leurs tampons à chaque dessin. Rendu identique à la capture.
- `tests/web/` : scripts Playwright de mesure mémoire, de tampons et de perte simulée.

En mode skieur, 3 min après l'entrée : tas 344 Mo (412 avant), textures 207 Mo, 26 000 tampons pour 224 Mo, qui montent encore,
et 279 programmes de shaders. C'est le prochain levier.

Non vérifié sur un vrai iPad : la cause de la perte n'est pas reproductible dans WebKit sous Linux.

## 1.52.0 — 28 octobre 2026

**Les remontées se construisent sur un autre cœur du processeur.** Relevés du PC (5900X,
RTX 5070 Ti, vrai rendu) pendant la tournée de six remontées du banc de fluidité :
images de plus de 33 ms 536 → 3, de plus de 16,7 ms 1 975 → 321, pire image 157 → 54 ms ;
assis dans un télésiège, images de plus de 16,7 ms 322 → 20.

- **Construction sur un autre fil** (`WorkerThreadPool`) : le contenu d'une ligne (gares,
  pylônes, câbles, véhicules, collisions, noyau C++ et véhicules lointains, portées et
  couche de rendu) se construit hors de la scène, puis le fil principal le rattache par
  paquets de 2 ms. Téléphériques compris. Sans fils (PWA) et dans les bancs sans écran :
  par tranches, comme avant.
- **Fil de construction freiné** à 4 ms de travail par image : les ordres de rendu qu'il
  crée sont exécutés par le fil principal au début de l'image suivante (des images de
  80 ms sans script ni physique sinon).
- **Caches partagés sous verrou** (copies des maillages, matériaux, coussins, galets).
- **Entrée en mode skieur** : domaine (jalons, panneaux), remontées et skieur posés pendant
  la préparation du décor, une chose par image — l'image de 460 ms à l'entrée disparaît
  (script d'entrée : 1 ms).
- **Lignes à l'arrêt** : paires de galets déjà posées non réécrites, vitesse des pneus gardée
  — script des remontées au pied des pistes ≈ 2,8 → 2,2 ms par image (NAS), PWA comprise.
- **Mesures** : la ligne `[Gel3D]` donne les pipelines de rendu compilés, le temps de
  script, de physique et de préparation du rendu ; le banc de fluidité détaille chaque
  à-coup ; le journal donne la durée du script d'entrée en mode skieur.
- Corrigé : véhicules lointains libérés deux fois après un démontage ; lecture des piques
  tolérante à un fichier vide.
- Bancs : tous verts sur le PC (sauf l'escalier de la fosse du banc skieur, échec connu).

## 1.51.0 — 27 octobre 2026

**La construction des remontées ne fige presque plus l'image.** Relevés du PC (27/10/2026) :
60 i/s en jeu, mais 53 des 54 images de plus de 50 ms tombaient pendant la construction d'une
remontée à l'approche du skieur. Banc de fluidité, pire tranche de construction d'un seul
tenant : 151 ms → 42 ms.

- **Câbles porteurs du 3S** (151 → 5 ms) : abscisses et hauteurs calculées une fois pour les
  deux câbles d'une voie, une pause entre chaque câble.
- **Câbles et tubes** (câble de l'Olympique 67 → 17 ms) : maillage écrit directement en
  tableaux au lieu de SurfaceTool sommet par sommet — 5 à 6 fois plus rapide, maillages
  identiques.
- **Têtes des pylônes** (Leissières 99 → 42 ms, toutes les lignes 1 276 → 372 ms) : terrain et
  mesures GPS lus par dichotomie, chaînette calculée une fois par portée, câble évalué sans
  recopier la liste des appuis — hauteurs identiques sur les 66 lignes.
- **Fusion des maillages en C++** (classe `OutilsMaillage` du module) : un appel par groupe,
  2 fois plus rapide (un pylône 38 → 22 ms) ; maillages identiques au GDScript, qui reste
  utilisé sans le module (PWA).
- **Calage de la période** (Fresse 28 → 4 ms par tranche) et **batteries de galets des gares**
  séparées par des pauses.
- Bancs : tous verts (sauf l'escalier de la fosse du banc skieur, échec connu).

## 1.50.1 — 27 octobre 2026

**Encore moins d'objets à dessiner.** Au pied des pistes, avec le vrai rendu : objets
3 405 → 2 482, appels de dessin 2 362 → 1 439 (PWA comme PC).

- **Tunnel, voie et salle des machines cachés dès 30 m d'une gare** (60 m auparavant) quand on
  est dehors : le point de départ du skieur, à 44 m de la gare de Val Claret, les dessinait
  encore. Captures comparées devant l'entrée : identiques (les portes sont opaques).
- **Pièces de pylône à portée réduite** selon leur matière : plaques 200 m, caillebotis et
  mousses 300 m, béton et acier 500 m (environ 130 objets de moins).
- Bancs : tous verts (sauf l'escalier de la fosse du banc skieur, échec connu).

## 1.50.0 — 27 octobre 2026

**Moins d'objets à dessiner.** Relevés de l'iPad (27/10/2026) : le dessin y coûte ~20 ms pour
4 000 appels et 9 500 objets. Inventaire au pied des pistes : les paires de galets des pylônes
(un objet chacune, pour s'animer au passage des pinces) représentaient 7 800 objets, visibles
jusqu'à 3 km.

- **Galets des pylônes visibles à 150 m** (au-delà, un galet ne se distingue plus) : au pied
  des pistes, avec le vrai rendu, appels de dessin 3 430 → 2 360, objets 4 470 → 3 400 —
  pour la PWA comme pour le PC.
- **Véhicules lointains en MultiMesh** (noyau C++, donc PC) : au-delà de 120 m du skieur, le
  nœud du véhicule est caché et le noyau pose une instance par véhicule dans un MultiMesh par
  maillage du modèle (un appel de dessin par maillage et par ligne, au lieu d'un par véhicule).
  Sans les pièces de détail ni le balancement, invisibles à cette distance. Lignes en miroir :
  maillage retourné une fois. Boîte englobante fixe sur toute la ligne (celle que Godot calcule
  ne suit pas les positions envoyées par le noyau) ; les instances cachées sont mises à
  l'échelle nulle sur place. Rendus comparés, vrai rendu : identiques.

## 1.49.0 — 27 octobre 2026

**Ce que le moteur dessine pour rien ; relevés de l'iPad.** Relevés MESURE de l'iPad (27/10/2026,
PWA en service et PWA d'essai avec le module C++) : nos scripts n'y font que 5 ms sur ~37, le
module C++ n'y change presque rien ; le dessin coûte 12 à 13 ms (2 000 à 3 000 appels).

- **Le souterrain n'est plus dessiné dehors** : Godot ne masque pas ce qui est derrière la
  montagne. Dehors, à plus de 60 m d'une gare du funiculaire, les lampes du tunnel, la voie et la
  salle des machines sont cachées, et chaque rame à plus de 150 m d'elle (façades vitrées) :
  ~950 objets et autant d'appels de dessin en moins à 500 m de la gare.
- **Relevé MESURE** : temps de physique, objets physiques actifs, sons qui jouent, nombre de
  nœuds, et si le noyau C++ est actif.
- **Noyau C++** : passages des véhicules devant les portillons (la boucle GDScript, pour chaque
  gare à chaque image, coûtait 0,2 ms par ligne) ; vantaux posés seulement quand ils bougent.
- **PWA** : le module C++ se compile pour le web (CI, Emscripten 4.0.20 comme les modèles de
  Godot 4.6.1) et fonctionne (vérifié dans WebKit) ; la PWA en service reste sans module
  (`MODULE_WEB=1` pour une PWA d'essai), le moteur web à modules n'apportant rien de mesurable
  sur iPad.
- Déploiement : un dossier donné à la commande l'emporte sur le réglage local (une PWA d'essai
  partait en service), dossier d'export nettoyé avant chaque export.

## 1.48.0 — 27 octobre 2026

**Un noyau C++ pour les remontées.** Demande d'un utilisateur, 27/10/2026 : « va falloir te
pencher sur le C++, on n'a pas les perfs pour augmenter le décor ». Le relevé par système l'avait
montré : au pied des pistes, la simulation des remontées faisait 6 à 8 ms d'une logique de 8 à 9.

- **Module GDExtension** (`gdextension/`, classe `NoyauRemontee`, godot-cpp 4.5) : pour toute une
  ligne et en un seul appel par image, l'avance des véhicules (profil des lanceurs), les charges
  ponctuelles et la flèche du câble par portée (avec l'onde des arrêts), la pose de chaque
  véhicule (position, cap, inclinaison de la pince), le balancement en pendule, les corps de
  collision, les pièces animées en gare (appelées seulement quand la valeur change) et la
  recherche des galets au droit des pylônes. Mêmes formules que le GDScript : poses identiques
  au millionième sur onze lignes.
- Tronçons jumelés (Bollin–Fresse) : le noyau, puis le GDScript repose les véhicules en gare
  (contour extérieur, traversée de l'intermédiaire). 3S, téléphériques et téléskis à magasin
  restent en GDScript.
- **Sans le module** (PWA, plate-forme non compilée) : la boucle GDScript, inchangée ; la PWA
  l'exclut de son export.
- **CI** : le module est compilé pour Linux, Windows et macOS (universel) avant l'export, et
  copié à côté du programme dans les paquets (`kit.json`).
- Banc sans écran, au pied des pistes : 10 → 4,6 ms par image ; tournée de six remontées 8,8 →
  5,7 ms, à-coups de plus de 33 ms 198 → 111. À confirmer sur PC avec le vrai rendu (bouton
  MESURE).

## 1.47.2 — 27 octobre 2026

**Retours d'essai sur iPad (27/10/2026) : sons des remontées, gares du 3S, terrassements.**

- **Sons** :
  - le vent de dehors s'efface sous l'ambiance d'une remontée (à bord, au pied d'une gare),
    comme au funiculaire (`SonsRemontees.couverture`) ;
  - ambiances des remontées plus fortes (+6 dB) ;
  - TSD : les compressions de sortie de gare passaient avant le début de la zone « ligne », leur
    prise arrivait trop tard — les pylônes sont suivis dès la gare.
- **3S** :
  - les béquilles des sabots de nez étaient posées de part et d'autre de chaque voie (on les
    traversait en cabine et à pied) : poteaux droits entre les deux voies, hors du gabarit
    des cabines, bras horizontal sous chaque caisson ;
  - les cabines se suivaient à 7 m en gare (0,25 m/s) et se rentraient dedans dans le
    demi-tour : 0,5 m/s, 14 m.
- **Fontaine Froide** : la gare du haut était dans le bâtiment de l'Olympique à Bellevarde ;
  reculée de 28 m (`RECULS_AMONT`).
- **Terrassements** : la hauteur d'une gare se prend sous le quai et la poulie seulement (avec
  12 m d'aire d'attente et 5 m de chaque côté, une gare sur un versant était perchée sur un
  terrassement immense) ; un talus ne dépasse plus 20 m, au-delà un mur raide jusqu'au sol
  (au lieu d'un plateau en porte-à-faux).

## 1.47.1 — 26 octobre 2026

**Le relevé MESURE dit qui prend le temps.** Relevés du programme installé sur PC (26/10/2026) :
~37 i/s en jeu, la logique à 25-35 ms par image, contre 15 au banc — il fallait savoir qui, sur
la vraie machine.

- Chaque `_process` du jeu passe par une enveloppe qui, relevé en cours, chronomètre son corps
  (`Prof`) ; le relevé (bouton MESURE, touche F10) donne le temps par système en ms par image,
  et le reste (physique, rendu, moteur). Hors relevé : un test de booléen.
- Le programme exporté porte sa version (titre, relevés) : il se présentait comme « dev ».
- Première mesure au banc, au pied des pistes : les remontées (sièges, galets, flèche du câble)
  font 7,6 ms sur ~9 de logique.

## 1.47.0 — 26 octobre 2026

**Fluidité mesurée sur un vrai PC ; bouton MESURE.** Relevés pris avec le vrai rendu sur un
PC (Ryzen 9 5900X, RTX 5070 Ti, écran 4K) par le banc de fluidité, quatre passes à chaque
étape : la carte graphique travaillait moins de 2 ms par image et le fil de rendu 3 ms — tout le
coût était sur le fil principal, et surtout dans les constructions des remontées.

- **Plus de relecture de la carte graphique.** Fusionner des maillages (MeshMerge) ou en faire
  une forme de collision relisait leurs données dans la mémoire de la carte, ce qui synchronise
  le rendu : invisible sur les bancs sans écran, des à-coups de 100 à 360 ms sur PC. Désormais :
  - les maillages créés par le jeu gardent une copie côté processeur tant qu'ils existent
    (`MeshMerge.valider`, `tableaux`) — les pièces partagées (galets des pylônes, coussins)
    étaient relues à chaque pylône, 24 000 fois sur un banc ;
  - boîtes et cylindres sont calculés par le jeu (mêmes faces, même orientation que les
    primitives de Godot) ; `get_mesh_arrays()` passait aussi par la carte ;
  - collisions des gares : triangles lus côté processeur (`MeshMerge.faces`) ;
  - lectures restées sur la carte pendant le banc de fluidité : ~30 000 → ~460 (compteur
    affiché par le banc, par fusion d'origine).
- **Constructions en tranches** : têtes des pylônes (0,15 s d'un bloc aux Leissières), talus
  des gares, gare (terrassement, carénage, poulie), câble du 3S, calage de période de Fresse.
- **Régulateur** : un écran 4K avec une carte dédiée ne démarre plus au cran 3 (sans éclairage
  indirect ni anti-crénelage) ; saccades venues du fil principal → on n'enlève plus d'effets
  (sans effet sur la cause). Sur ce PC : qualité maximale, 88 à 103 i/s.
- **Mémoire** : copies côté processeur libérées avec leur maillage (un essai les gardait toutes :
  5 Go au banc des 66 lignes ; 0,9 Go maintenant).
- **Bouton MESURE** (mode skieur, PWA et PC ; touche F10) : une minute de relevé (images,
  fil principal, rendu, carte graphique, appels de dessin), envoyé au point de collecte des
  rapports — pour mesurer la PWA sur iPad, où l'on ne peut pas récupérer de fichier.
- Banc de fluidité : fenêtre réduite ou sans focus, sans synchronisation verticale ; mesures du
  rendu quand il y a un écran ; résultat écrit dans le dossier utilisateur.
- Fil de rendu séparé : essayé, abandonné (expérimental dans Godot 4.6 ; 27 i/s et des gels de
  4 s, chaque lecture du serveur de rendu le synchronisant).
- Potence de téléski de hauteur nulle : plus de cylindre de collision de hauteur négative.

Sur ce PC, passe normale, assis dans un télésiège : 1 % des pires images 92 → 15 ms, pire image
227 → 26 ms ; tournée de six remontées : 1 % des pires images 113 → 53 ms, pire image 249 → 155
ms. Restent, une fois par construction : les porteurs du 3S (~0,14 s) et les têtes des
pylônes des Leissières (~0,11 s).

## 1.46.0 — 26 octobre 2026

**Le bon levier selon le goulot ; relevé de fluidité en jeu.** Retour d'utilisateur, 26/10/2026 :
« qu'il utilise à fond la carte graphique selon sa présence et ses performances, et tous les
cœurs, et qu'il s'adapte à toutes les configs ». Inventaire au pied des pistes : les remontées
représentaient 36 000 objets à dessiner, 58 000 appels de dessin et 46 millions de sommets —
c'est le fil de rendu (processeur) qui sature sur un PC puissant, pas la carte graphique.

- **Fil de rendu séparé** : pas encore activé. Sans écran (bancs), il coûte un peu au lieu de
  rapporter (moyenne 10,0 → 11,4 ms, rien à paralléliser) ; à mesurer sur un vrai PC avec
  `--render-thread separate` avant de l'imposer.
- **Trois chronomètres** dans le PerfManager : fil principal, fil de rendu, carte graphique (90e
  centile de chaque fenêtre de 2 s). Aux saccades, le goulot est le plus chargé des trois :
  - carte graphique → effets, puis résolution (comme avant) ;
  - fil de rendu ou fil principal → **niveau de détail des remontées** (`niveau_detail` 0–2 :
    portées des véhicules et des détails, cadence des lignes lointaines), puis les effets, mais
    jamais le plafond à 30 i/s ni la résolution, sans effet sur ces causes ;
  - marge durable → le détail revient d'abord, les effets ensuite.
  Avant, GPU sous 40 % du budget → rien ; au-dessus, on retirait des effets même quand le
  processeur était la cause (et l'on finissait plafonné à 30 i/s, rendu à 85 %).
- **Pièces de détail des véhicules** (ressorts, mâchoire, levier, garde-corps, galets, skis :
  7 objets sur 10 par siège) et plaques des pylônes : visibles à moins de 250 m seulement.
- **Pylônes du 3S** : ils n'étaient visibles qu'à 250 m (pas de la classe des autres pylônes) —
  « le pylône qui se matérialise 20 s avant d'y arriver ». Comme les autres : 3 km.
- **Relevé en jeu, touche F10** : une minute, image par image (les quatre temps, appels de
  dessin, objets, primitives, cran, détail, position, ligne en construction) en CSV dans le
  dossier utilisateur, résumé dans le journal — pour dimensionner la suite sur des chiffres
  réels (instanciation des véhicules, décor plus fin sur PC).

## 1.45.0 — 26 octobre 2026

**Fluidité du mode skieur ; lâcher la perche en pleine ligne.** Retours d'utilisateur, 26/10/2026 :
audit de performance du mode skieur, et « on fait comment pour descendre en pleine ligne d'un
tk ? ».

- **Lâcher la perche** : sur une perche de téléski, la touche E (ou le bouton CHAUSSER, devenu
  LÂCHER) la lâche en pleine ligne ; un pas de côté hors de la trace, skis en travers, chasse-neige.
- **Banc de fluidité** `bench_fluidite_skieur_3d` : coût CPU de chaque image (sans rendu) à l'arrêt
  au pied des pistes, part de chaque système, assis dans un télésiège, tournée de six remontées
  avec les à-coups et la plus longue tranche de construction par étape
  (`LigneRemontee.mesurer_tranches`).
- **Régime établi** : 15,7 → 10-11,5 ms par image au pied des pistes (images de plus de 16,7 ms :
  427 sur 1 200 → 0 à 21 ; deux passes, la charge de la machine varie).
  - sons des remontées : les portiques étaient cherchés dans tout l'arbre de chaque gare à chaque
    image (3 ms) — ils passent par le cache du domaine ;
  - galets des pylônes recalés à moins de 100 m (au lieu de 250 : 1,6 ms par ligne proche), pneus
    des gares animés à moins de 90 m (268 à Bollin : 0,7 ms) ;
  - placement des véhicules : une seule recherche de zone, tangente directe en ligne.
- **Constructions à l'approche** : un siège ou une cabine coûtait ~33 ms à fabriquer — une image
  entière, et des centaines par ligne. Chaque type a désormais 8 modèles (numéros tirés au
  hasard, comme avant), fabriqués une fois ; les autres véhicules en sont des copies qui
  partagent les maillages : ~2,5 ms. Gares, câble (porteurs, cavaliers et machinerie du 3S) et
  calage de période de Fresse découpés en tranches ; période gardée d'une construction à l'autre.
  - tournée de six remontées : 20 → 9-11 ms par image en moyenne, à-coups de plus de 33 ms
    2 398 → 195-329 ; assis dans un télésiège, images de plus de 16,7 ms 750 → 135-172 ;
  - mémoire : 1,85 → 1,04 Go (maillages partagés).
- Reste, une fois par construction : le talus de la gare des Leissières (~0,18 s d'un bloc) et
  les porteurs du 3S (~0,15 s) ; la part du rendu (carte graphique) ne se mesure pas sans écran.

## 1.44.0 — 25 octobre 2026

**Piques des remontées : la station a son mot à dire.** Retour d'utilisateur, 25/10/2026 : « une
grosse liste de messages sarcastiques adaptés à chaque type de remontée […] une bonne base pour ne
pas avoir tout le temps les mêmes ». `PiquesRemontees` (`scripts/piques_remontees.gd`) : 159
piques, en français et en anglais, sur leur propre ligne d'affichage.

- **Huit situations**, chacune avec une liste commune et des listes par famille (télésiège,
  télécabine, téléski, téléphérique et 3S) :
  - arrêt en pleine ligne : la vue, le siège qui grince, et les raisons qu'on devine — un ski
    perdu au départ, une chute au débarquement, un garde-corps resté levé, un snowboarder qui a
    pris la perche à l'envers ;
  - portique contourné, forfait non validé : la file qu'on vient de griller **hue** (« whouuu »,
    nouveau son `file_huees`, synthétisé par `tools_sons_remontees.py`), et la mamie au bonnet
    à pompon le dit en savoyard, traduction comprise (« Taborniau ! », « Eh, bobet ! ») ;
  - monter chaussé en cabine, arriver à pied au télésiège ou au téléski ;
  - siège ou cabine loupé (il est passé, vous êtes resté) ;
  - quitter la remontée en pleine ligne ;
  - reprendre une remontée vers le bas (sauf les Leissières, qui se prennent dans les deux sens) ;
  - et, une fois sur trois, un mot à l'arrivée.
- **Pas de redite** : les deux tiers des dernières piques d'une liste ne ressortent pas, même
  d'une partie à l'autre (`user://piques_remontees.json`).
- **Pas de pique injuste** : déposé au pied d'une remontée depuis la carte, on n'a choisi ni
  l'endroit ni d'être à pied — ni « fraude » ni « à pied » pendant deux minutes ; en sortant
  d'une cabine, celles qui repartent ne sont pas « loupées ».
- Banc `bench_piques_remontees` : la banque (deux langues, chaque situation pour chaque
  famille, pas de redite récente), puis au jeu — portique contourné à la Madeleine (pique,
  affichage, huées), siège quitté en ligne, Leissières prises à l'amont sans pique.

## 1.43.0 — 25 octobre 2026

**Vrais sons pour toutes les familles de remontées ; téléskis à enrouleur refaits ; données
corrigées.** Prises choisies par un utilisateur dans des vidéos de remontées (enregistrées depuis
la cabine, le siège ou la perche), avec l'accord de leur auteur ; `tools_sons_reels.py`.

- **Télécabines** (Saulire Express 2) : gare, lanceurs au départ et à l'arrivée, ligne ; un passage
  par type de pylône — porteur, compression (avec l'approche où la cabine vibre de plus en plus),
  les deux, deux compressions rapprochées ; l'ambiance monte de 5 dB dans les 2 s avant chaque
  pylône. **Boisses** : ses propres prises, repérées à l'image dans une vidéo de la ligne.
- **Télésièges débrayables** (Altiport) : gare de départ et d'arrivée, portillons et tapis roulant,
  embarquement et lanceur, pylônes, ligne sans vent, arrêt en ligne puis silence de la ligne
  arrêtée, redémarrage, entrée en gare, débarquement.
- **Télésièges à pinces fixes** (les Souffles) : motrice, arrivée sans moteur, embarquement, arrêt
  normal et redémarrage au klaxon, pylônes porteur et compression, ligne presque silencieuse.
- **Ruisseaux** : sous dix télésièges, un ruisseau cartographié (OpenStreetMap) s'entend à
  l'approche et s'éteint 40 m après.
- **Téléskis** : débrayables (Tête de Torraz) et à enrouleur (TKE2 du Montet) séparés — gare, départ,
  ligne, pylônes porteur et compression, lâcher et retour de la perche, arrivée.
- **Téléphériques** (Fornet) : quai où la cabine arrive et freine, ligne, croisement des cabines,
  approche de la gare du haut.
- **Forfait** : bip de validation sous le portique d'entrée de toutes les remontées.
- **Démarrage lent** : environ 50 s de l'arrêt à la vitesse nominale (vidéo d'un TSD qui redémarre
  en ligne), au lieu de 20 s.
- **Téléskis à enrouleur** (vidéo du Montet) : le skieur est tracté 2,2 m derrière la pince, corde et
  perche EN BIAIS du câble jusqu'à lui, archet sous les fesses (il était presque sous le câble,
  perche verticale, archet devant lui) ; gare refaite — deux colonnes-caissons, poutre portant la
  poulie, plate-forme à garde-corps, local blanc de la motrice, mousses rouges.
- **Données** : espacement à pleine charge quand la fiche donne les deux (Boisses : 63 m, une
  cabine toutes les 12 s au lieu de 13 cabines en tout ; Merles, Tufs) ; plus aucun pylône au
  téléphérique du Fornet, qui n'en a pas (une seule portée).

## 1.42.0 — 25 octobre 2026

**L'Olympique avec de vrais sons.** Prises tirées d'une vidéo d'un 3S Doppelmayr de la même
génération (téléphérique des Prodains, Avoriaz), enregistrée depuis l'intérieur d'une cabine —
extraits choisis par un utilisateur, avec l'accord de l'auteur de la vidéo (`tools_sons_reels.py`).

- **Ambiances** : gare aval portes ouvertes, gare motrice (amont) portes fermées, en ligne ;
  elles se fondent l'une dans l'autre quand la cabine change de zone. De l'extérieur, les gares du
  3S s'entendent avec la même prise.
- **Lanceurs** : freinage joué en entrant en gare, accélération au début du lanceur de sortie ;
  l'ambiance s'efface pendant ce temps.
- **Pylônes** : la prise du passage démarre 1,6 s avant chaque pylône, à la vitesse du moment,
  pour que ses chocs tombent au droit du pylône.
- Banc du 3S : vérifie que les quatre prises (accélération, ligne, pylône, freinage) sont jouées
  pendant le trajet.

## 1.41.0 — 25 octobre 2026

**Les remontées s'entendent ; le tunnel de la piste du Tunnel refait.** Retour d'utilisateur du 25/10/2026 : « le bruit du trajet sur un
télésiège, à l'intérieur d'une TC, du TPH, du 3S ; le bruit autour des gares et quand on le prend ;
l'accélération et la décélération du lanceur ; le passage sur un pylône selon la vitesse, le nombre
de galets, porteur ou compression, pas le même son en télésiège et en TC ; l'arrêt ; le son de la
gare qui monte quand on s'approche et diminue quand on s'éloigne ».

- **Gares** : son positionné de chaque gare proche (les quatre plus proches dans 220 m) :
  réducteur, moteur, pneus des lanceurs et pinces pour les débrayables ; poulie et moteur pour les
  pinces fixes et les téléphériques. Il monte en s'approchant, baisse en s'éloignant, descend au
  ralenti et se tait à l'arrêt.
- **À bord** : vent du télésiège, intérieur de télécabine, roulement grave d'une grande cabine
  (3S, téléphérique), frottement d'un téléski ; la force suit la vitesse, le vent est abrité en gare.
- **Lanceur** : ronflement des pneus dont la hauteur suit la vitesse du véhicule, au freinage
  comme au départ.
- **Pylônes** : à chaque balancier franchi, un choc par galet, espacés du pas des galets à la
  vitesse du câble ; grave sur un porteur, sec en compression ; étouffé et plus grave en cabine. À
  pied ou à ski près d'un pylône, on entend passer les autres véhicules.
- **Arrêt d'urgence** : claquement du frein de poulie et câble qui vibre.
- **Tunnel de la piste du Tunnel refait** d'après une vidéo de la piste : un tube étroit et rond
  (≈ 3,2 m) au lieu d'un tunnel routier de 5 m, cerclé d'acier rouillé tous les 80 cm, tôles
  ondulées près des bouches, roche nue au milieu ; entrée en haut (bouche est, à l'arrivée du TKD
  du 3000) par un cadre d'acier à deux portes ouvertes ; sortie en bas (bouche ouest) dans une
  tranchée de neige, sous une bâche orange tendue sur les dernières cerces ; éclairage faible.
- **Lâcher de la perche** (retour d'utilisateur, 25/10/2026 : « le TKD du 3000 lâche le skieur trop
  loin, il passe la crête et se pète la gueule dans la vallée de l'Iseran sans pouvoir passer le
  tunnel ») : plus d'élan de 2 m/s vers l'avant ; le skieur s'arrête, skis en travers de la pente
  (les carres le retiennent), tourné du côté de la sortie, en chasse-neige tant qu'on ne commande
  rien. Au 3000, il reste sur l'arrivée, à côté de l'entrée du tunnel. Banc des téléskis : il doit
  rester dans les 30 m de l'arrivée, pas plus de 6 m plus bas.
- **Dépose au pied d'un téléski** : au bout du couloir de départ (à côté de la gare, on tombait
  dans la tour du téléski voisin aux Signal) ; pendant 10 s après une dépose, le skieur est remonté
  sur ce qui se construit sous lui (talus de la gare d'arrivée des Pyramides, au départ des Signal).
- Banc `aller_remontee` : attente portée à 6 s (la collision du relief se construit en tâche de
  fond ; à 3 s elle manquait parfois).
- Sons synthétisés (`tools_sons_remontees.py`), calés sur l'analyse de vidéos de lignes du
  domaine (raie du réducteur vers 290 Hz, souffle en ligne 250–1 000 Hz) ; ils seront remplacés
  par des prises réelles. Nouveau banc `bench_sons_remontees_3d`.

## 1.40.0 — 25 octobre 2026

**Gare de départ des téléskis débrayables refaite de zéro** (retour d'utilisateur, 25/10/2026),
d'après des vidéos des départs du Chardonnet, du Col du Palet, de la Combe Folle, du 3000, du
Signal et du Pays Désert.

- **Tour en treillis** galvanisé (au lieu d'un mât rond) : la poulie horizontale est au
  sommet, sous une plate-forme à garde-corps qui porte le moteur, le réducteur et l'armoire ;
  échelle à crinoline côté arrière.
- **Magasin en hélice** autour de la tour : les perches débrayées sur le brin descente
  rejoignent un rail qui fait un tour et demi en descendant, perches pendues serrées en rideau,
  jusqu'au lanceur sur le brin montée ; bras de suspension depuis le haut de la tour.
- **Départ** : feu vert / rouge et coup-de-poing d'arrêt sur un poteau au bord de la trace.
- Pas de contrepoids au départ (le moteur est sur la tour).

## 1.39.0 — 25 octobre 2026

**Olympique : supports de l'arrondi des câbles et quai d'embarquement ; téléskis d'après les
vidéos de la ligne.** Retours d'utilisateur du 25/10/2026.

- **Sabots de nez de l'Olympique** (« faut faire les supports métalliques qui permettent
  l'arrondi du câble à l'entrée des gares ») : de chaque côté, un long caisson gris sort du
  bâtiment en porte-à-faux sous les porteurs et suit leur arrondi jusqu'à la ligne, porté au bout
  par des béquilles en V posées devant la gare, entretoisées entre les deux voies (remplace le
  portique de sortie).
- **Quai d'embarquement de l'Olympique** : seulement le long de la partie lente, autour du
  demi-tour (il commence après le freinage et s'arrête avant le lanceur) ; plancher bas le long
  des lanceurs.
- **Pylônes de téléski en T** (fût entre les deux brins, traverse des deux côtés) pour les
  téléskis qui ne sont pas des Poma — les Poma gardent leur potence ; mousse de protection rouge
  au pied de tous les fûts.
- **Perches en T** : manche orange, barre noire. **Magasin des TKD** : perches serrées en rideau
  (entraxe 25 cm).

## 1.38.0 — 25 octobre 2026

**Les gares de l'Olympique d'après des vidéos de la ligne.**

- **Gare aval** : chalet à deux pignons — toits bruns à deux pans, pignons et bandeau en bois
  foncé au-dessus des verrières, piliers et soubassement en pierre.
- **Gare amont** : toit plat sombre couvert de panneaux solaires en sheds.
- **Demi-tour** : un gros pilier rond sous l'anneau rouge (anthracite en bas, blanc à bande grise
  en haut) remplace le poteau rouge.
- **Portique de sortie** en acier devant chaque nez de gare, sous les porteurs.
- **Cabines** : vitrage bleuté clair.

## 1.37.0 — 25 octobre 2026

**Galets en porte-à-faux sur les pylônes des télésièges et télécabines ; pylônes recalés sur les
mesures là où ils montaient au plafond.** Retours d'utilisateur du 25/10/2026.

- **Tête des pylônes** (« les galets sont à l'extérieur des pylônes ; raccourcir la structure pour
  les dégager », photo Commons d'un TSD prise dans l'axe) : la traverse s'arrête 45 cm en dedans
  des câbles, platine en bout ; chaque train de galets pend au-delà, sous une console en équerre.
- **Hauteurs (fin du lot B)** : sur les lignes relevées au GPS, chaque tête part de la hauteur
  mesurée du câble ; une compression que le relief empêche d'abaisser reste plus faible au lieu
  de faire monter ses voisins en cascade, et un porteur ne dépasse plus la mesure de plus de 4 m
  pour rester convexe. Merles et Tommeuses : écart jeu − mesure ramené de +20…+30 m à 0…+5 m sur
  presque toute la ligne ; Leissières de même, sauf autour de sa compression du km 0,63 (sièges
  mesurés à 17 m du sol de part et d'autre).

## 1.36.0 — 25 octobre 2026

**Gares qui se chevauchaient, croisement à deux étages, embarquement en haut des Leissières,
talus des gares adoucis.** Retours d'utilisateur du 25/10/2026 (lots A et E).

- **Fornet → Vallon de l'Iseran** : la gare du TCD10 du Vallon se confondait avec l'arrivée du
  téléphérique du Fornet ; elle part maintenant APRÈS lui, 42 m plus loin sur son axe (d'après des
  traces GPS : on descend du Fornet au nez de la gare OSM du Vallon, on embarque au Vallon 22 à
  36 m plus loin).
- **Pyramides × Vallon** : au point de croisement, chaque ligne a son pylône au même endroit — le
  Vallon en bas (câble à 12 m au plus), les Pyramides au moins 7 m au-dessus : un pylône à deux
  étages ; les sièges des Pyramides passent au-dessus des cabines.
- **Embarquer en haut (Leissières, qui se prend dans les deux sens)** : chausser posait le skieur
  sur le relief, SOUS un quai surélevé, et le siège passait au-dessus de lui. On chausse sur le sol
  réel sous les pieds, quai compris. Nouveau banc `bench_descente_3d` (embarquement à l'amont,
  descente, levé à l'aval).
- **Lanches près de la Vanoise** : mesurés contre le relief, les quais et les talus de la Vanoise
  construits, les sièges passent à 2,4 m au moins au-dessus du sol (réglé par le recalage GPS de
  la 1.33).
- **Talus des gares** : pente douce (≈ 16°) au lieu de 32°, raccordée à la neige — les gares ne
  sont plus posées sur des troncs de pyramide.

## 1.35.0 — 25 octobre 2026

**L'Olympique (3S) : salles des machines, quais, cabines, pylônes ; galets et rebonds sur toutes
les lignes.** Retours d'utilisateur du 25/10/2026 (lots A, C et F). Références : photos libres de
Wikimedia Commons (l'Olympique vue de la Tête du Solaise et de la Tête de l'Arollay), fiche
technique publique (motrice amont, deux moteurs à courant continu de 887 kW, poulies Ø 4,80 m,
tension aval par contrepoids), description d'un usager pour la disposition des renvois.

- **Câbles raccordés** (« regarde l'angle du câble à la sortie du pylône, pareil aux entrées en
  gare ») : les chaînettes se coupaient en pointe ; le porteur se couche maintenant sur toute la
  longueur du sabot cintré (raccord tangent, sans flèche sur le sabot) et entre en gare tangent
  au rail sur 12 m. Sabots cintrés de toute la déviation.
- **Livrée Val d'Isère** sur les cabines des télécabines de Val d'Isère et du 3S (photo d'une
  cabine de l'Olympique) : aigle héraldique et nom sous les vitres. Plus de numéros sur les
  pinces ni sur les chariots (ils flottaient à côté).
- **Tension (aval)**, derrière la salle d'embarquement : le tracteur file derrière le
  demi-tour, monte au sommet d'une poulie rouge verticale (Ø 3 m, juste sous le plafond) qui le
  renvoie vers le bas, les deux poulies du chariot
  de contrepoids (plan tourné de 90°) le font passer sur l'autre voie, une seconde poulie rouge le
  remet à l'horizontale. Le bloc pend dans une fosse ouverte (le relief y est percé), garde-corps.
- **Motrice (amont)**, derrière la salle d'embarquement : deux poulies de renvoi inclinées (vers
  45° vers l'intérieur) font plonger le câble ; les brins se croisent et s'enroulent sur plus de 180° autour de la poulie
  motrice horizontale, sous le plancher, avec réducteur et moteurs. Toutes les poulies tournent à
  la vitesse du câble. Plus de poulie au demi-tour : les cabines y tournent sur leur rail.
- **Gares** : salle arrière bardée derrière une cloison ; quais à 25 cm, au niveau du plancher
  des cabines, qui passent dans une tranchée (leur jupe traversait le sol) ; une porte de 3 m dans
  chaque mur latéral, murs, fond et cloison pleins pour la collision.
- **Cabines** agrandies de 12 % (≈ 3,1 × 3,0 × 2,8 m ; 30 places dont 24 assises), intérieur et
  collisions à la même échelle.
- **Pylônes** : la tête (caisson) reste entre les deux files de cabines, les sabots sont portés par
  des consoles au-dessus du toit des cabines (elles passaient au travers), fûts plus massifs ; le
  pylône de crête est fait de trois tours accolées sous de longs sabots cintrés.
- **Chariots** : leurs galets tournent en roulant sur les porteurs. **Cavaliers** recalés à chaque
  image sur les porteurs affichés (flèche sous les cabines), le tracteur sur leur galet.
- **Galets des télésièges et télécabines** : chaque paire se cale sur le câble tel qu'affiché
  (flèche sous les véhicules) ; il rentrait dans les galets au bout des balanciers.
- **Arrêts** : à l'arrêt d'urgence (un peu à l'arrêt normal), une onde amortie parcourt chaque
  portée — fréquence propre de la portée, amortie en ~5 s — : sièges et cabines rebondissent avec
  le câble (pas au 3S ni aux téléphériques).

## 1.34.0 — 25 octobre 2026

**Téléskis refaits : deux familles, une vraie prise de perche, des pylônes en potence.**
Retours d'utilisateur du 25/10/2026 : « téléskis impossibles à prendre — à ski on traverse le
socle, à pied rien ne se passe », « deux familles, débrayables avec garage des perches, pinces
fixes à enrouleur, refaire tout le système, pylônes compris ». Références : photos libres de
Wikimedia Commons (gares Poma, enrouleurs, portiques en treillis).

- **Prendre une perche** : on entre dans le couloir de départ, à pied ou à ski (à pied, on
  chausse d'office) ; le skieur glisse jusqu'au tapis vert et attend la perche, qui l'emmène
  skis sur la trace. Après un trajet en remontée, la dépose depuis la carte se fait à pied
  (chaussé, il glissait loin de la gare).
- **Plus de quai ni de socle** aux téléskis : la gare est posée sur la neige.
- **Débrayables (TKD, Poma)** : mât rond sous la poulie, potence au-dessus du départ et
  MAGASIN — les perches qui redescendent se débrayent juste après le nez, glissent en file sur le
  rail autour de la poulie, et le lanceur en envoie une dès que le skieur est en place ;
  contrepoids de tension pendu au bout de la gare aval ; en amont, plate-forme et anneau de
  guidage autour de la poulie.
- **Pinces fixes à enrouleur et perches en T** : portique en treillis (vert chez Doppelmayr),
  boîtier à tambour tenu sur le câble par un étrier en C, perche orange à rondelle ou barre en T.
- **Abords** : couloir entre filets bleus, portillon, panneaux « DÉPART » et « LÂCHEZ LA
  PERCHE », cabane du perchman.
- **Pylônes en potence** : fût hors de la trace (côté descente), bras au-dessus des deux brins
  avec jambe de force, trains de galets pendus dessous.
- **Hauteur du câble** : ~6 m aux pylônes (il passait à 12 m, la perche n'atteignait pas le
  skieur), jamais moins de 3,4 m au-dessus de la trace, 9 m au plus aux pylônes ; là où les
  pylônes sont estimés et le câble touchait encore (cassure de pente sous une gare sur un
  replat : Signal, Combe Folle, Col du Palet), un pylône est intercalé.

## 1.33.0 — 25 octobre 2026

**Hauteur des câbles calée sur des traces GPS réelles ; Bollin–Fresse séparés au coude.**
Retours d'utilisateur du 25/10/2026 : « cale tous les pylônes sur les GPS », « Bollin et Fresse,
les deux poulies sont collées ».

- **Hauteurs mesurées** : sur 25 télésièges et télécabines, des montées enregistrées (altitude
  barométrique, recalée sur les quais de départ et d'arrivée) donnent la hauteur du siège
  au-dessus du sol tous les 20 m. Elle est exportée sans la trace elle-même (champ `gps` : distance,
  hauteur) et sert de garde au sol là où elle existe. Les porteurs dont les deux portées ont de la
  marge sont ensuite abaissés pour ne pas dépasser la réalité. Écart jeu − mesure : médiane
  ramenée de +2…+14 m à +1…+3 m sur la plupart des lignes ; minimum autour de −1/−3 m (il était
  vers −18 m). Exceptions : Tovière, Lanches, Leissières (câble encore trop bas par endroits) ;
  Leissières, Merles et Tommeuses restent trop hautes en médiane (pylônes reconstitués).
- **Bollin–Fresse** : chaque tronçon a sa vitesse (Bollin 4,6 m/s, Fresse 5 m/s) ; les deux
  poulies sont à 7 m de part et d'autre du coude, reliées par un rail de traversée ; le contour
  extérieur rejoint l'autre tronçon avant le lanceur.
- **TKE2 Montet** : archet remis dans le bon sens.

## 1.32.0 — 25 octobre 2026

**Pylônes : place, nombre, balanciers et hauteurs vérifiés sur tout le domaine.** Retours
d'utilisateur du 25/10/2026 : « t'es sûr que le 13e pylône de Fresse, l'altitude est la bonne ? »,
puis « vérifie toutes les altitudes partout ».

- **Pylônes à leur place** : quand une gare est reportée (Fresse avancé à la gare intermédiaire,
  Bollin raccourci, téléphérique sur sa gare existante), chaque pylône garde sa position au sol
  et est projeté sur la ligne posée (avant, sa distance était mise à l'échelle : il glissait
  jusqu'à 24 m, sur un terrain d'une autre altitude).
- **Pylônes manquants reconstitués** : 28 lignes ont moins de pylônes positionnés dans
  OpenStreetMap que le relevé remontees-mecaniques.net n'en compte (Fresse 17 sur 19, Lanches 22
  sur 27, Leissières 7 sur 14…). Les manquants sont intercalés là où le terrain s'accorde à leur
  balancier (compression dans un creux, support sur une bosse) avec des portées régulières, et
  les vrais balanciers sont attachés à tous (marqués « reconstitue » dans les données). Bollin
  et Fresse reçoivent leurs balanciers relevés (reportage commun aux deux tronçons).
- **Hauteurs des pylônes** : garde au sol du câble chargé, compressions en creux et porteurs
  saillants sont ajustés ensemble jusqu'à tenir tous les trois (abaisser une compression faisait
  raser le sol à la portée voisine) ; les pylônes de compression peuvent descendre à 4 m (ceux
  de sortie de gare sont bas).
- **Relevé des altitudes** (relief du jeu contre l'IGN aux pylônes, gares contre les altitudes
  déclarées) : pylônes à ±9 m au plus (relief du jeu lissé), gares à ±10 m sauf conflits entre
  sources (TK Slalom et Snow Park, TKF Lanche, Bellevarde).
- Vérifié : tous les bancs des remontées.

## 1.31.1 — 24 octobre 2026

**Téléphérique : la charpente des gares porte les câbles.** Retour d'utilisateur du 24/10/2026 :
« la structure métallique au-dessus du câble en gare sert à porter le câble en gare, mets-la
sous le câble ».

- Aux deux gares, sous chaque porteur, une poutre en treillis de la façade (ou des sabots) au
  fond, avec un rail-sabot en tête sur lequel repose le câble ; poteaux plantés sur le quai du
  côté opposé à la suspente des cabines, une seule entretoise côté façade (devant, les
  suspentes passent). La charpente qui passait au-dessus du câble est supprimée ; la flèche de
  levage part du toit du bâtiment.
- Vérifié : banc tph.

## 1.31.0 — 24 octobre 2026

**Téléphérique de la Grande Motte refait de zéro**, d'après la fiche et les photos du reportage
remontees-mecaniques.net (retour d'utilisateur du 24/10/2026 : « reprends-le de zéro, refais tout
le design consciencieusement »). Bicâble va-et-vient Von Roll 1975, 1 696 m, un pylône, 8
cavaliers par voie, deux cabines de 115 + 1 places.

- **Gare aval** (`TphGrandeMotte`) : le bâtiment existant de la gare du funiculaire, étage vitré
  au niveau du quai (portes côté ligne et côté funiculaire, plancher), grand escalier extérieur le
  long de la façade côté funiculaire ; côté ligne, la tête en acier sur poteaux : quai surélevé en
  caillebotis, deux baies où accostent les cabines, escaliers métalliques vers la neige, un
  portique en Λ par voie portant le sabot du porteur et la poulie de déviation du tracteur,
  cornes de guidage de la suspente, charpente en treillis et flèche de levage. La ligne part de
  l'avant du quai ; la seconde gare construite au point OSM est supprimée.
- **Gare amont** : ouverte au sommet — quai en caillebotis sur poteaux, chevalets des sabots,
  portique de retour du tracteur (deux tours en A, poulies en tête), tambours d'ancrage des
  porteurs côte à côte sur un rampant incliné, câble enroulé, poste de vigie.
- **Cavaliers** en V (sabot sur le porteur, galet du tracteur à la pointe).
- **Deux cabines différentes** : la Swoboda de 1993 (liseré bleu, vitrage bleuté) et la CWA Varos
  de 2003 (liseré gris, vitrage sombre).
- Vérifié : bancs tph, embarquement, aller_remontee.

## 1.30.0 — 24 octobre 2026

**Bollin–Fresse dans sa configuration d'avant 2019, pylônes vérifiés, un portillon par place,
mêmes sièges partout, mémoire et fluidité sur iPad.** Retours d'utilisateur du 24/10/2026.

- **Bollin–Fresse** (« je veux l'ancienne config ») : deux tronçons jumelés, chacun son câble et
  sa poulie ; un siège sur deux de Bollin est un siège de Fresse. Gare du bas deux fois plus
  large : double contour (Bollin à gauche, Fresse à droite), deux files, deux groupes de
  portillons qui s'ouvrent chacun pour ses sièges, un seul lanceur ; un portique « Bollin –
  Fresse » sur les deux files, un panneau par file. Gare intermédiaire : un seul bâtiment coudé,
  les deux poulies au coude ; les sièges de Bollin y font demi-tour, ceux de Fresse filent du
  lanceur de Bollin à celui de Fresse par l'aiguillage et le virage, garde-corps baissé (et de
  même à la descente). Les deux tronçons ont la même vitesse, Fresse le double de la période,
  chaque boucle un nombre entier de périodes (pair sur Bollin), les sièges du haut recalés sur
  ceux du bas : à la sortie de l'intermédiaire, un siège de chaque tronçon échange sa place au
  même instant. Assis dans un siège de Fresse, on traverse l'intermédiaire et l'on arrive en
  haut ; dans un siège de Bollin, on descend à l'intermédiaire. Banc `bench_bollin_fresse_3d`.
- **Pylônes de nez des télésièges** : un fût central et une traverse portent les deux trains de
  galets, comme en ligne (avant : un poteau sous chaque train, que les sièges traversaient).
- **Vérification physique des pylônes** : un pylône porteur doit faire un angle saillant, flèche
  des portées comprise (le brin descente, moins chargé, décide) — sinon le câble décollerait des
  galets ; trop bas, il est relevé. Balanciers estimés (pas de relevé RM.net, Bollin par
  exemple) : compression là où la ligne est creuse, support là où elle est saillante.
- **Un portillon par place**, par paires (une borne tous les deux vantaux, l'un pivote à gauche,
  l'autre à droite).
- **Mêmes sièges partout** : celui mis au point sur le Marmottes Express (assise, dossier,
  poutre de tête, garde-corps) ; seules les couleurs, le nombre de places et la bulle des
  Lanches changent.
- **Téléphérique de la Grande Motte** : il part de la gare existante (bâtiment de la gare du
  funiculaire) au lieu d'une seconde gare construite au point OSM ; porte côté funiculaire, seuil
  dégagé, quai intérieur. (Refonte complète du téléphérique à suivre.)
- **Mémoire (iPad)** : une ligne à plus de 2,2 km (3,5 km sur PC) est démontée et se reconstruit
  à l'approche — la PWA était tuée et rechargée après une longue montée (Fresse) ; le poste borne
  les valeurs qu'il affiche.
- **Fluidité (PWA)** : sous terre (trajet en funiculaire), les remontées sont cachées et figées ;
  construction à 1,2 km au lieu de 2, véhicules à 450 m au lieu de 700, construction plus étalée
  (2,5 ms par image), niveaux de détail plus serrés.
- Vérifié : tous les bancs des remontées, du skieur et du funiculaire.

## 1.29.1 — 24 octobre 2026

**Téléskis en virage, vrais pylônes de téléski, lignes qui roulent tout de suite.** Retours
d'utilisateur du 24/10/2026 : « la ligne de descente des perches du TK 3000 n'est pas la même que
celle de la montée, elle est plus directe et coupe le virage — tu sais faire des pylônes de
virage de TK ? » ; « quand le skieur est devant le funi, Bollin fonctionne mais Lanches est
arrêté ».

- **TKD du 3000 en virage** : le brin montée suit le tracé réel (pylônes de l'OpenStreetMap,
  jusqu'à 39 m à côté de la droite gare–gare), la descente va droit. Pylônes de virage : potence
  d'un seul côté, galets à axe vertical côté corde (le câble tiré veut couper le virage) ; la
  descente a ses propres potences.
- **Pylônes de téléski** : tous les téléskis ont enfin leur pylône (fût fin, échelons, potence en
  T, petits trains de galets) au lieu de celui des télésièges.
- **Lignes figées pendant leur construction** : les véhicules roulent dès qu'ils sont posés,
  avant les corps de collision posés par tranches (une longue ligne restait arrêtée de longues
  secondes sur iPad).
- Bollin–Fresse : configuration actuelle conservée (depuis 2019, tout le monde débarque à la gare
  intermédiaire et rembarque pour Fresse ; l'aiguillage et le double embarquement d'avant ne
  servent plus, remontees-mecaniques.net).
- Vérifié : bancs teleski (Legettaz et TKD du 3000 en virage), toutes_lignes (66), embarquement,
  aller_remontee, remontee_dynamique, quai, skieur, poste_remontee, 3s, tph, tunnel_piste.

## 1.29.0 — 24 octobre 2026

**Remontées : téléskis, tunnel de la piste du Tunnel, télésièges fixes sans lanceurs, gares
Leitner, bâtiments des télécabines.** Retours d'utilisateur du 24/10/2026 : « fais les 3 » (gares Leitner, bâtiment des
télécabines, téléskis), « TSF ça veut dire télésiège fixe, pas débrayable, pas de lanceur » et
« sur le glacier du Pissaillas il reste un seul téléski, à pince fixe, à enrouleur, biplace, type
pioche ou archet ».

- **Télésièges fixes** : plus de lanceurs, de pneus ni de galets de déviation ; les sièges font
  le tour de la poulie à la vitesse de la ligne (poulie au diamètre de la voie) ; gare réduite
  au nez et à la poulie (8 m au lieu de 24) ; on embarque juste après le demi-tour, on se lève
  avant la poulie ; garde-corps relevé et baissé à ces deux points.
- **Téléskis** : les 18 téléskis du domaine posés (perches à enrouleur, perches rigides des
  TKD, archets des biplaces — barre cintrée, bouts garnis de caoutchouc, comme au TKE2 du
  Montet, seul téléski du glacier du Pissaillas ; pylônes estimés tous les 70 m quand ils ne sont pas
  relevés ; une perche toutes les 4 à 10 s). Gare : poulie à l'air sur un portique galvanisé,
  motoréducteur sous capot. **On les prend** : chaussé, au départ juste après la poulie, la
  perche qui passe emmène le skieur, skis sur la trace, la corde se déroulant jusqu'à lui ; en
  haut il lâche la perche avant la poulie et repart à ski. Nouveau banc `bench_teleski_3d`.
- **TKD du 3000 et tunnel de la piste noire du Tunnel** (retours d'utilisateur du 24/10/2026 : « le
  téléski qui va à la piste noire du Tunnel, avec un tunnel dans la montagne » ; « ben creuse ») :
  le TKD du 3000 (Ingélo/Montagner, 2018), écarté à tort comme historique, est rétabli (18
  téléskis). Le tunnel (`TunnelPiste`, tracé OpenStreetMap) traverse l'arête d'ouest en est sur
  63 m : têtes de béton là où l'arête couvre la voûte, tranchées d'accès rabotées, relief retiré
  au-dessus du tube près des têtes, voûte en plein cintre éclairée, sol en collision. À ski, le
  sol d'un tunnel l'emporte sur le relief qui passe au-dessus des skis (le skieur grimpait sur
  l'arête). Nouveau banc `bench_tunnel_piste_3d`.
- Téléski : la perche se prend chaussé (à pied, on passe à côté) ; « aller à une remontée »
  depuis la carte fait d'abord lâcher la perche ou se lever du siège (tracté, le skieur restait
  accroché) ; dépôt au pied d'un téléski 7 m à l'écart de la trace.
- Carte : plusieurs remontées sous le doigt (gares voisines, téléskis jumeaux, carte dézoomée) —
  toucher de nouveau au même endroit passe à la suivante ; les petits téléskis au pied des
  grandes lignes étaient impossibles à choisir.
- Construction à l'approche : la ligne la plus proche est choisie par la distance à son tracé
  (avant : au milieu, moins la demi-longueur — les longues lignes voisines passaient avant le
  petit téléski au pied duquel on est).
- **Gare Leitner** (photos de l'Aiguille Percée) : caisse blanche en baignoire aux flancs évasés
  et aux bouts arrondis, couverture noire bombée à nervures, grand nom bleu.
- **Télécabines** : bâtiment de gare à côté du quai (soubassement de pierre, étage en mélèze,
  baies vitrées sur le quai, toit à deux pans) à la place de la cabine du conducteur ;
  carénages bardés de mélèze aux télécabines de Tignes (Tovière, Brévières) ; Solaise garde
  l'UNI-G (le D-Line est réservé aux télésièges récents).
- Vérifié : bancs teleski, tunnel_piste, toutes_lignes (66 lignes), aller_remontee, passage,
  boucle_salle, embarquement, aller_remontee, remontee_dynamique, quai,
  skieur, poste_remontee, 3s, tph ; captures au studio comparées aux photos.

## 1.28.0 — 24 octobre 2026

**Remontées : gares par constructeur, portiques d'information, portillons STOP.** Retour
d'utilisateur du 24/10/2026 : « attaque » (gares différenciées par constructeur), puis
« regarde une photo des portillons stop, et une photo des arches rectangulaires […] où il y a les
infos de la remontée, le nom et les horaires d'ouverture et une pendule ».

- **Carénages par constructeur et par époque** (`GareCarenage`, d'après les photos des gares du
  domaine) : Doppelmayr UNI-G (front en arc bordé d'un jonc, voûte sombre, ailerons, échelle),
  Doppelmayr D-Line (dôme vitré sur bandeau noir, liseré rouge), Doppelmayr des années 1990
  (capot à pans coupés, jupe grise, bout arrondi vitré), Poma classique (lanterne vitrée en
  berceau, entonnoir sous la poulie, poteaux carrés), Poma / Ingélo récent (voûte noire, grande
  verrière au bout), Garaventa (dôme à facettes, liseré rouge), télésièges fixes (poulie à
  l'air, bâti noir, local blanc de la motrice). Le Marmottes et la Fontaine Froide gardent la
  gare BMF. Livrée selon la station : bleu à Tignes, noir et rouge à Val d'Isère ; mousse
  rouge au pied des poteaux.
- **Portique d'information** à l'entrée de la file (`PortiqueEntree`) : à Val d'Isère, poteau
  noir au nom du secteur, poteau rouge avec pendule lumineuse et plan des pistes, bandeau blanc
  au nom de la ligne avec altitudes, débit, vitesse et horaires ; à Tignes, bandeau noir
  (altitudes, horaires, pendule rouge, nom en grand) et totem « maîtrisez votre vitesse ». La
  pendule donne l'heure de l'appareil ; les horaires sont indicatifs.
- **Portillons** : plaque rouge « STOP » sur chaque vantail.
- Données exportées : station, secteur, altitude et débit de chaque ligne ; nom court (sans le
  type) sur les carénages et les portiques.
- Vérifié : bancs toutes_lignes (48 OK), embarquement, aller_remontee, remontee_dynamique, quai,
  skieur, poste_remontee, 3s, tph ; captures au studio des huit familles comparées aux photos.

## 1.27.0 — 24 octobre 2026

**Remontées : tout le domaine posé (48 lignes), allègement, accès des télésièges.** Retour
d'utilisateur du 23/10/2026 : « go » pour poser les autres lignes, et « améliore grandement tes
designs ».
- 48 remontées posées à leur place, avec leurs pylônes, leurs balanciers et leurs véhicules :
  - tous les télésièges débrayables et fixes, toutes les télécabines ;
  - le 3S de l'Olympique, les téléphériques de la Grande Motte et du Fornet ;
  - les téléskis attendent leur mécanique d'embarquement.
- Nouveau banc toutes_lignes : on va au pied de chaque ligne, elle se construit, véhicules en
  place, skieur debout ; les 48 passent.
- Allègement (des centaines de véhicules en mouvement autour de Val d'Isère) :
  - mesuré au pied de Solaise, cinq lignes actives : de 25 ms à 8 ms par image pour les
    remontées ;
  - une ligne dont les véhicules sont hors de vue (plus de 750 m) est figée ; plus loin que 150 m,
    mise à jour une image sur deux ou sur quatre ;
  - par véhicule : pas déplacé au-delà de 700 m (invisible), une image sur quatre entre 250 et
    700 m ;
  - corps de collision mis à jour seulement près du skieur ; pneus des lanceurs animés seulement
    à moins de 250 m ; animations recalculées seulement si elles changent ; flèche du câble
    calculée portée par portée ;
  - numéros des véhicules en maillages de texte fusionnés au lieu d'étiquettes ; chaque véhicule
    fusionné en une seule instance à plusieurs surfaces (11 instances par siège Doppelmayr au lieu
    de 29) ;
  - banc toutes_lignes : 21 lignes avec une image de plus de 40 ms au lieu de 47.
- Accès des télésièges, d'après les photos de Palafour et du Paquis : bornes de contrôle grises
  arrondies avec lecteur de forfait et écran, vantaux en tube inox, portique d'entrée en bois au nom
  de la ligne.
- Exporteur : un espacement de moins de 4 s entre véhicules est rejeté (on repart du débit) ; la
  TSD4 des Pyramides avait 8 m entre sièges.
- Vérifié : bancs toutes_lignes, embarquement, tph, 3s, poste_remontee, remontee_dynamique, quai
  et skieur.

## 1.26.0 — 23 octobre 2026

**Remontées : pylône du téléphérique, sièges des autres constructeurs.** Suite du retour
d'utilisateur du 23/10/2026 (« le design spécifique des autres types de sièges », « la structure
porteuse du pylône »).
- Pylône du téléphérique de la Grande Motte, d'après les photos : fût carré élancé (la base ne fait
  plus que 15 % de la hauteur), évasement en tête jusqu'à la voie, poutre de tête en caissons, un
  sabot court par voie avec ses galets de tracteur, portique de levage au-dessus des sabots,
  plate-forme, garde-corps et échelle.
- Sièges Doppelmayr (E98, D-Line), Poma (OCR, Arceau), Garaventa (SK6), Leitner et à pince fixe,
  d'après les photos des lignes du domaine (reportages remontees-mecaniques.net : Palafour,
  Marais, Laisinant, Almes) :
  - poutre de tête en caisson sur toute la largeur, plaque du numéro des deux côtés ;
  - cadres latéraux en boucle arrondie : ils descendent derrière le dossier, passent sous
    l'assise, remontent à l'avant jusqu'à l'accoudoir garni ;
  - assise rembourrée sur un bac, lèvre avant en carénage aluminium chez Doppelmayr et
    Garaventa ;
  - dossiers en coques individuelles ajourées chez Doppelmayr, pleins ailleurs, hauts et blancs
    sur les sièges fixes, bas sur les Poma OCR.
- Ces sièges serviront aux autres lignes du domaine (10 lignes en Doppelmayr 6 places).
- Vérifié : bancs embarquement, remontee_dynamique, tph, 3s et aller_remontee ; studios des sièges
  et de la ligne du téléphérique.

## 1.25.1 — 23 octobre 2026

**Remontées : cabine et suspente du téléphérique refaites, suspentes lisses.** Retour d'utilisateur
du 23/10/2026 : « il faut améliorer grandement le design de la cabine, de sa structure porteuse, du
pylône ».
- Cabine du téléphérique de la Grande Motte, d'après les photos Wikimedia Commons (« 2017-01 Grande
  Motte Tignes », 2017) et le reportage :
  - caisse blanche presque parallélépipédique de 5,6 × 3,0 m, toit plat blanc ;
  - très grand vitrage bleuté sur toute la hauteur utile, meneaux blancs ;
  - soubassement blanc portant l'inscription « CAPITALE DU SKI D'ÉTÉ » sur les quatre faces ;
  - plate-forme de service sur le toit, avec garde-corps et trappe.
- Structure porteuse :
  - grande suspente en caisson lisse, qui monte d'un côté du toit en s'élargissant et se recourbe
    au-dessus du centre de la cabine jusqu'au chariot, comme sur les photos ;
  - chariot en poutre-caisson, deux bogies de 4 galets entre joues latérales, attaches du
    tracteur aux deux bouts.
- Suspentes du 3S : même caisson lisse, au lieu de tronçons de poutre en escalier
  (`RemonteeKit.caisson`).
- Vérifié : bancs tph, 3s, embarquement et aller_remontee ; studio `shot_3s.gd`.

## 1.25.0 — 23 octobre 2026

**Remontées : le téléphérique de la Grande Motte (va-et-vient).** Retour d'utilisateur du
23/10/2026 : « tu peux t'attaquer au TPH de la Grande Motte ».
- Références : la fiche technique et les 47 photos du reportage de remontees-mecaniques.net
  (consultées comme référence).
- Ligne : 1 649 m, de 3 034 à 3 456 m, un pylône en treillis, 8 cavaliers par voie, jusqu'à
  152 m de survol.
- Fonctionnement en va-et-vient (nouvelle classe `Telepherique`) :
  - deux cabines de 115 + 1 places, une par voie, qui se croisent à mi-ligne ;
  - quai de 45 s portes ouvertes, départ, 10 m/s, freinage anticipé pour passer le pylône à
    5,2 m/s comme sur la fiche, arrivée en douceur ;
  - le poste de commande s'y applique (marche, arrêt, arrêt d'urgence, vitesses).
- Câbles : un porteur lisse par voie, qui fléchit sous la cabine ; le tracteur à torons dessous.
- Cabine (Swoboda 1993, photos) : grande caisse blanche, toit bleu, bandeau de vitres, poste du
  conducteur, barres de maintien ; chariot de 8 galets en deux bogies, suspente en coin. On y monte
  à pied et l'on voyage debout. Le design sera repris en détail dans la version suivante.
- Gares : quai de béton sur remblai, portique en A au-dessus des baies ; en bas, bâtiment à bardage
  gris ; en haut, tambours d'ancrage des porteurs et poste de vigie.
- Bandeau de la vue skieur : « piste bleue » quand la piste n'a pas de nom (il affichait
  « (bleue) » seul).
- Vérifié : nouveau banc tph (deux cabines, à bord debout, 10 m/s en ligne et 5,20 m/s au pylône,
  424 m de montée, sortie portes ouvertes) ; bancs 3s, embarquement, aller_remontee (les quatre
  lignes), poste_remontee, quai, remontee_dynamique, skieur et boucle_salle.

## 1.24.0 — 23 octobre 2026

**Remontées : le 3S de l'Olympique (Val d'Isère).** Retour d'utilisateur du 23/10/2026 : « le 3S,
qui est un gros morceau… tu cherches des photos, des reportages, tu modélises tout ».
- Références : la fiche technique et les 184 photos du reportage de remontees-mecaniques.net
  (consultées comme référence, aucune image reprise).
- Ligne : 1 979 m, de 1 835 à 2 688 m, à 7,5 m/s, 3 pylônes, voie de 10 m. Elle est posée à sa place
  au pied de la Face de Bellevarde, se construit à l'approche et figure sur la carte.
- Cabines CWA Zeta de 30 places :
  - angles très arrondis, grand vitrage panoramique, bandeau noir, jupe de tôle perforée ;
  - portes coulissantes ; deux banquettes de 6 places, rouge et gris, face à face ;
  - suspente en caisson gris anthracite, coudée ;
  - chariot de 2×4 galets sur balanciers bleus, qui roule sur les deux porteurs ; seules la
    suspente et la cabine balancent ;
  - numéro (1 à 24) sur les quatre faces et sur le chariot.
- Câbles :
  - deux porteurs lisses et immobiles par voie, qui fléchissent sous chaque cabine ;
  - le tracteur à torons, 0,42 m sous eux, qui défile ;
  - 10 cavaliers par voie, serrés sur les porteurs, qui portent le tracteur sur un galet
    (retour d'utilisateur : « des trucs fixés régulièrement aux câbles porteurs qui portent le
    tracteur avec un galet »).
- Pylônes en treillis : fût à quatre membrures, tête en caisson treillis ; à chaque voie, un long
  sabot en porte-à-faux, incliné sur la pente et cintré selon la déviation (plus long au P3,
  40 galets), avec passerelle et garde-corps.
- Gares : bâtiment de pierre et de verre, toit sombre, bandeau noir « Téléphérique de l'Olympique » ;
  dedans, la charpente rouge qui porte rails et lanceurs.
- On y monte à pied comme dans une télécabine (assis d'office, skis au porte-skis si chaussé) ;
  le poste de commande s'y applique.
- Exporteur des fiches : la vitesse de la fiche technique est prise en compte, et un espacement
  donné en secondes est converti en mètres.
- Vérifié : nouveau banc 3s (ligne construite, 30 cabines dont 20 en ligne, assis d'office,
  emporté de 860 m jusqu'en haut, sorti portes ouvertes) ; bancs embarquement, aller_remontee
  (les trois lignes), poste_remontee, quai, remontee_dynamique et skieur ; captures en jeu.

## 1.23.0 — 23 octobre 2026

**Remontées : poste de commande par remontée ; funiculaire allégé quand on est loin.** Retour
d'utilisateur du 23/10/2026 : « pour l'instant toute l'app est centrée sur le funi avec son poste de
conduite ; il faudrait un poste de conduite spécifique à chaque remontée, qui change quand on en
change, avec des arrêts et redémarrages possibles, réglage petite, moyenne, grande vitesse, avec
grande vitesse par défaut… renseigne-toi. Faire tourner le funi avec le minimum de ressources quand
on en est loin. »
- Poste de commande, d'après les pupitres réels (vitesse du câble, puissance, freins, marche,
  arrêt, arrêt d'urgence, réarmement, référence de vitesse) :
  - bouton POSTE en vue skieur, près d'une remontée ou à bord ; le pupitre suit la remontée où
    l'on est, sinon la plus proche ;
  - affichage : vitesse du câble, jauge, état, consigne, puissance au câble (kW), freins de
    service et de poulie ;
  - référence de vitesse PETITE (40 %), MOYENNE (70 %), GRANDE (100 %, par défaut) ;
  - DÉMARRER (0,25 m/s²), ARRÊT sur le frein de service (0,4 m/s², 14 s au Marmottes Express),
    ARRÊT D'URGENCE sur le frein de poulie (1,5 m/s² : les sièges balancent), RÉARMER une fois la
    ligne arrêtée ;
  - tout suit la vitesse réelle du câble : véhicules, pneus, poulies, torons, portillons.
- Funiculaire, quand le skieur est à l'air libre à plus de 900 m des deux gares : tunnel, voie,
  éclairage du tunnel, machinerie et rames (souterrains, invisibles de là) sont masqués et leur
  animation suspendue, soit environ 2 700 objets et 190 lumières de moins à afficher. La physique
  des rames continue ; tout réapparaît en s'approchant.
- Vérifié :
  - nouveau banc poste_remontee : grande vitesse par défaut, arrêt à 0,40 m/s², immobile à
    l'arrêt, petite vitesse à 40 %, retour à grande vitesse, réarmement refusé en mouvement, arrêt
    d'urgence avec balancement de 0,29 rad, réarmement à l'arrêt, pupitre qui passe aux Boisses ;
  - bancs aller_remontee, embarquement, quai, boucle_salle, skieur, passage, issues et secours.

## 1.22.23 — 23 octobre 2026

**Remontées : poids ponctuel des véhicules sur le câble, déviation convexe, caméra en cabine.**
Retour d'utilisateur du 23/10/2026.
- « Pour la courbe du câble en cosh, c'est très bien, mais il faut tenir compte du poids ponctuel et
  local de chaque siège et cabine » :
  - en ligne, chaque véhicule abaisse le câble de la flèche d'un câble tendu sous une charge
    ponctuelle, entre ses deux appuis (nez des gares, têtes de pylônes) ;
  - on retranche la charge moyenne déjà comprise dans la chaînette : l'allure moyenne ne change
    pas, le câble fait un coude sous chaque véhicule, et le coude se déplace avec lui ;
  - le câble est plié dans son shader (appuis et charges transmis à chaque image) ; chaque
    véhicule est abaissé de la même flèche et reste sur le câble ;
  - mesuré : jusqu'à 1,41 m sous une cabine pleine des Boisses, 0,50 m sous un siège des Marmottes.
- « Les galets qui redirigent le câble vers les poulies devraient lui faire faire un truc convexe,
  pas concave » : le câble entrait en S, et sa seconde courbure était concave contre des galets du
  mauvais côté. Il arrive maintenant droit, s'enroule sur les galets de déviation côté intérieur
  (convexe), puis file en ligne droite, tangente à la poulie (tangente commune aux deux cercles).
- « Portes fermées, je suis enfermé dans la cabine en vue 3e personne » : en remontée, la caméra de
  dos traverse les parois du véhicule ; dans le funiculaire, elle reste dans la rame.
- Vérifié : bancs embarquement, remontee_dynamique, aller_remontee et quai ; relevé des flèches ;
  vues rapprochées d'une cabine et d'un siège en pleine portée.

## 1.22.22 — 23 octobre 2026

**Remontées : terrassement des gares, télécabine à pied, télésiège chaussé.** Retours
d'utilisateur du 23/10/2026 : « tu me lèves à l'ouverture des portes et je sors en marchant ; tu
m'empêches de monter dans une cabine chaussé et tu mets les skis dans le porte-skis accroché à
l'extérieur des portes ; et inversement, le TS je dois le prendre chaussé ; si une fois assis je
chausse et déchausse, le skieur se retrouve debout » ; « le soubassement de toutes tes gares,
c'est n'importe quoi ».
- Soubassement des gares :
  - c'étaient des troncs de pyramide de 6,4 m de profondeur fixe : quand le terrain plongeait, ils
    sortaient en surplomb, comme la grande dalle sous la gare amont des Marmottes ;
  - c'est maintenant un terrassement : le dessus du quai et de la rampe d'accès, et, le long de
    chaque bord, un talus qui descend jusqu'au terrain réel (relief affiché, échantillonné tous
    les 50 cm) et s'y enfonce de 40 cm ;
  - la descente de débarquement des télésièges est douce sur 4 m, puis rejoint le talus normal ;
  - la collision suit exactement la même surface.
- Télécabine :
  - elle se prend à pied : chaussé, on déchausse en entrant et les skis vont au porte-skis, sur le
    vantail de la porte, à l'extérieur ;
  - en haut, on se lève à l'ouverture des portes, debout dans la cabine qui vous porte, et l'on
    sort en marchant ; les skis sont rendus, à la main.
- Télésiège : il se prend chaussé ; arrivé à pied au portillon, on chausse.
- En remontée, chausser et déchausser sont refusés (« Pas pendant la remontée ») : le skieur se
  retrouvait debout sur le siège.
- Aller à une remontée par la carte : une fois la gare construite, le skieur est posé sur son quai
  (aux Boisses, il se retrouvait dans le remblai de la gare aval).
- Vérifié :
  - bancs embarquement (télésiège chaussé ; télécabine : assis, emporté, levé portes ouvertes,
    debout et porté par la cabine 4 s plus tard), aller_remontee, quai, skieur et
    remontee_dynamique ;
  - captures en jeu des quatre gares ; studio du porte-skis.

## 1.22.21 — 23 octobre 2026

**Télécabine : demi-tour fluide, sortie portes ouvertes, numéros.** Retour d'utilisateur du
23/10/2026 : « mêmes problèmes de première personne et de numéro fantôme sur la pince, pas de
numéro sur les cabines ; je suis éjecté de la cabine en haut avant même que les portes s'ouvrent ;
lors du demi-tour en gare, les variations angulaires sont en saccades pour la cabine ».
- Demi-tour en gare :
  - le véhicule prenait le cap du segment de la boucle où il se trouvait ; autour de la poulie, la
    boucle est un polygone de 24 côtés, d'où un cran de 7,5° à chaque sommet, bien visible sur
    une cabine de 2,46 m ;
  - le cap suit maintenant la corde de 3 m centrée sur le véhicule, qui est la tangente exacte sur
    l'arc de la poulie ;
  - en gare, l'accélération qui fait balancer le véhicule est davantage lissée ;
  - mesuré sur un demi-tour des Boisses (4 218 images) : à-coup maximal du cap de 0,0002 rad, au
    lieu d'un cran de 0,13 rad à chaque sommet.
- Sortie de cabine : on sort seulement une fois les portes ouvertes, 2,3 à 5 m après le freinage.
  Avant, on était déposé sur le quai dès la fin du freinage, portes encore fermées.
- Numéros : chaque cabine porte son numéro, le même que sur sa pince, en blanc dans le cadre noir
  sous le toit, sur les quatre faces (au-dessus des portes côté portes).
- Première personne en cabine : couverte par la correction de la 1.22.20 (corps masqué, vue aux
  yeux du passager assis) ; vérifiée par une capture à bord.
- Vérifié : bancs embarquement, remontee_dynamique et aller_remontee ; relevé du cap et du roulis
  pendant un demi-tour ; captures à bord et de l'extérieur.

## 1.22.20 — 23 octobre 2026

**Vue skieur : première personne sur le télésiège.** Retour d'utilisateur (capture iPad) du
23/10/2026 : « à la première personne sur le TS, je me vois quand même ».
- En première personne, le corps est masqué partout : à pied, à ski et en remontée. Avant, il
  n'était masqué qu'en marchant et en glissant.
- Assis, la vue est aux yeux du passager : 1,25 m au-dessus des pieds, au-dessus du bassin. Avant,
  elle était à hauteur d'un skieur debout, au droit des pieds, donc dans la tête du personnage.
- En s'asseyant, la vue se tourne face à la marche, le regard légèrement relevé vers l'amont.
- Vérifié : banc embarquement ; capture en première personne sur le Marmottes Express.

## 1.22.19 — 23 octobre 2026

**Vue skieur : bandeau vitesse et altitude lisible.** Retour d'utilisateur (capture iPad) du
23/10/2026 : le bandeau « 20 km/h · 2453 m · TSD6 Marmottes Express » s'affichait par-dessus la barre
de boutons du haut et se mélangeait à leurs libellés.
- Le bandeau descend sous la barre de boutons et s'affiche sur un fond sombre arrondi,
  semi-transparent. Il disparaît quand il n'y a rien à afficher.
- Vérifié : capture de la vue skieur.

## 1.22.18 — 23 octobre 2026

**Remontées : gaines sur toutes les pinces.** Retour d'utilisateur du 23/10/2026 : « c'est parfait
pour les gaines, fais-le pour toutes les pinces, fixes et débrayables ».
- Pinces débrayables (sièges et cabines de tous les constructeurs) : elles ont toutes les demi-cônes
  retournés de la 1.22.17, la pince étant commune.
- Pince fixe (télésièges à pince fixe) : mêmes demi-cônes ouverts par-dessous, grand diamètre
  contre la pince (50 mm), pointe au diamètre du câble, à sa taille (26 cm).
- Vérifié : banc embarquement ; studio des sièges (pince fixe).

## 1.22.17 — 23 octobre 2026

**Remontées : gaines de pince retournées.** Retour d'utilisateur du 23/10/2026 : « chaque gaine,
une rotation horizontale de 180° pour que ce soit le grand diamètre du demi-cône qui soit accroché
à la pince, et ça passera bien mieux sous les pylônes ».
- Les deux demi-cônes ont maintenant leur grand diamètre (55 mm) contre la pince et leur pointe
  (24,5 mm, le câble) vers l'extérieur ; longueur et ouverture par-dessous inchangées.
- Vérifié : bancs embarquement et remontee_dynamique ; studio de la pince.

## 1.22.16 — 23 octobre 2026

**Remontées : arrivée en glissant, rail d'ouverture des pinces, câble à torons ; panneaux et
affichage.** Retours d'utilisateur (iPad, v1.22.14) du 23/10/2026.
- Arrivée au télésiège (« je passe sous la gare au lieu de me lever et glisser avec la petite
  descente ») :
  - à ski, le skieur ne suivait que le relief : debout sur une plate-forme de gare, il retombait
    sous elle. Le sol à ski est maintenant le relief ou, plus haut (0,6 m au plus), une
    plate-forme de gare : quai, talus, rampes ;
  - chaussé, il se lève à sa place et glisse en avant vers l'extérieur ;
  - côté arrivée, le quai s'arrête 1,6 m après le couloir des sièges et descend en pente douce
    (1 pour 6), hors du chemin du siège ;
  - mesuré : 7,9 m parcourus en 3 s, 0,6 m de descente, sur la plate-forme de la gare.
- Assis chaussé (« je suis debout ») : les skis pendaient 27 cm sous le repose-pieds et
  allongeaient les jambes. Le repose-pieds est maintenant à hauteur des pieds et les skis
  reposent dessus.
- Numéro fantôme : la pince portait un autre numéro que le siège (104 sur le siège 54). Un seul
  numéro par véhicule désormais.
- Rail d'ouverture des pinces : un fer plat au-dessus du galet du levier, sur toute la gare. Il
  descend en rampe sur les 2,5 premiers mètres : il appuie sur le levier, comprime les ressorts et
  ouvre la mâchoire, et la pince lâche le câble au début de la décélération. Il remonte de même à
  la sortie. Galet et rail restent alignés à 3,4 cm près.
- Gaines de la pince : demi-cônes ouverts par-dessous, évasés vers l'extérieur, de même
  longueur.
- Câble tracteur : le câble à torons du funiculaire, au diamètre de la ligne ; ses torons défilent
  à la vitesse du câble. Les câbles porteurs (3S, téléphérique) restent lisses et immobiles.
- Panneaux de piste (« on voit le numéro, pas le nom de la piste ni la station ; le bleu paraît
  noir ») :
  - face non ombrée, comme le numéro : le bleu reste bleu à contre-jour ;
  - nom de la piste en capitales et station plus grands, cernés d'un trait sombre ;
  - numéro un peu plus petit pour leur laisser la place.
- Vue skieur : vitesse et altitude toujours affichées, à pied, à ski et en remontée. En remontée,
  le nom de la remontée remplace celui de la piste.
- Sens des lignes : les véhicules d'une ligne qui monte à gauche sont la copie symétrique de ceux
  de droite ; les chiffres sont à l'endroit depuis la 1.22.15. Gares, portillons et cabine du
  conducteur suivent déjà le sens de la ligne.
- Vérifié : bancs embarquement (chaussé : levé, glissade, sol de gare), remontee_dynamique,
  aller_remontee, quai, skieur et ski_expert ; relevé galet / rail ; studios des sièges et des
  panneaux.

## 1.22.15 — 23 octobre 2026

**Remontées : la poulie tourne, numéros à l'endroit.** Retour d'utilisateur (iPad, v1.22.14) du
23/10/2026 : « il faut faire tourner la grande poulie à la bonne vitesse du câble en ligne, et les
chiffres des numéros de siège, c'est toujours lisible, écrit à l'endroit ».
- Poulie :
  - elle tourne à la vitesse du câble en ligne, à son rayon de gorge : 5,5 m/s, soit 2,16 rad/s
    sur la poulie de 2,55 m des Marmottes ;
  - elle tourne dans le sens de la boucle, aux deux gares ;
  - seule la roue tourne : l'arbre, le bâti, le moteur et le chariot de tension restent fixes.
- Numéros des sièges et des pinces :
  - vu de dos, le numéro s'affichait en miroir (« 54 » écrit à l'envers) : chaque face a
    maintenant sa propre étiquette, lisible d'un seul côté ;
  - sur les lignes qui montent à gauche, le véhicule est posé en miroir : ses étiquettes sont
    contre-inversées ;
  - la plaque du numéro est posée des deux côtés de la poutre de tête.
- Vérifié :
  - relevé de la poulie sur 1 s : 5,50 m/s au rayon de gorge, dans le sens du câble ;
  - studio : numéros lisibles de face et de dos, siège normal et en miroir ;
  - bancs embarquement, remontee_dynamique et aller_remontee.

## 1.22.14 — 23 octobre 2026

**Remontées : arrivée de plain-pied côté portillons.** Retour d'utilisateur du 23/10/2026 : « pour
l'arrivée en gare côté portillons, il faut que ce soit level avec la piste ».
- La gare est posée au plus haut du terrain sous son emprise : côté portillons, le quai dominait
  la piste et il fallait monter un talus.
- Une rampe de neige damée à 10 % part désormais du bout du quai, côté portillons, et rejoint la
  piste :
  - sa longueur est mesurée sur le relief, sur toute la largeur de la rampe (le terrain le plus
    bas décide), 40 m au plus ;
  - sa collision suit la pente ;
  - télésièges seulement : en télécabine on entre à pied, sans portillons.
- Marmottes Express, gare aval : rampe de 24 m. De la piste aux portillons, le sol ne fait plus
  de marche (16 cm au plus par demi-mètre, la pente de la piste elle-même).
- Neige damée éclaircie, du ton de la piste.
- Vérifié : bancs embarquement et quai ; relevé du sol au rayon tous les 50 cm, de la piste aux
  portillons, aux deux gares.

## 1.22.13 — 23 octobre 2026

**Remontées : gares refaites d'après les gares BMF, portillons.** Retour d'utilisateur du
23/10/2026 : « tu peux t'attaquer aux gares, et les portillons s'ouvrent dans l'autre sens, vers
l'avant ».
- Portillons : ils s'ouvrent maintenant vers l'avant, vers la ligne d'arrêt.
- Gares, d'après les photos des deux gares du Marmottes Express (reportage
  remontees-mecaniques.net, consulté comme référence) :
  - carénage blanc en gélule au lieu de la charpente à quatre poteaux et toit plat ;
  - bout arrondi côté poulie avec une grande verrière sombre ;
  - hublots et bandeau au nom de la ligne sur les flancs ;
  - dessous plat avec la fente des suspentes ; les suspentes du lanceur s'y accrochent ;
  - deux colonnes rondes évasées, sous la poulie et au milieu du quai ;
  - cabine du conducteur en pierre à côté du quai d'embarquement.
- Plate-forme : le socle de béton, qui faisait un gros bloc sombre sur les versants, devient un
  talus de neige damée en pente douce. Sa collision suit la pente.
- Vérifié : bancs embarquement, aller_remontee et quai ; captures en jeu des quatre gares.

## 1.22.12 — 23 octobre 2026

**Remontées : poutre de tête et garde-corps du siège BMF.** Retour d'utilisateur du 23/10/2026 :
« le treillis qui fait la structure en haut, tu peux revoir sa forme ; le garde-corps est trop
grand ; les repose-skis sont tenus par un bout de métal, pas deux ».
- Poutre de tête, d'après les gros plans de la ligne :
  - une seule tôle verticale au lieu d'un treillis en caisson ;
  - pleine au milieu (suspente, plaque du numéro) et aux deux bouts, ajourée de triangles entre
    les deux ;
  - posée sur un longeron inférieur en caisson ; les cadres latéraux en tube rond sortent
    horizontalement sous ses bouts (avec un collier), puis plongent en grand rayon.
- Garde-corps compact :
  - bras plus courts au-dessus des accoudoirs, barre ventrale plus près du ventre ;
  - trois repose-skis en T, un pour deux places, chacun tenu par une seule tige ; les cadres en V
    sont supprimés ;
  - relevé, il se range devant la poutre de tête.
- Vérifié : banc embarquement ; studio `shot_sieges.gd` (face, profil relevé et baissé).

## 1.22.11 — 23 octobre 2026

**Remontées : axe du garde-corps BMF.** Retour d'utilisateur du 23/10/2026 : « le garde-corps est
fixé juste au-dessus du dossier du siège et derrière, et il bascule vers le haut ».
- L'axe du garde-corps est maintenant au ras du haut du dossier, en arrière, sur deux chapes
  boulonnées à la coque. Il était sur la poutre de tête, 50 cm plus haut.
- Baissé, les bras passent au-dessus des accoudoirs jusqu'à la barre ventrale. Relevé, il bascule
  vers le haut, au-dessus du dossier (angle de relevage propre au BMF).
- Vérifié : banc embarquement ; profils relevé et baissé dans le studio `shot_sieges.gd`.

## 1.22.10 — 23 octobre 2026

**Remontées : garde-corps du siège BMF d'après les photos, numéro des sièges.** Retour d'utilisateur
du 23/10/2026 : « on peut grandement améliorer, cherche photos encore et impression 3D ».
- Références :
  - photos du Marmottes Express (gros plans, garde-corps baissé et en gare) ;
  - deux modèles d'impression 3D de sièges Doppelmayr D-Line trouvés sur Printables, étudiés pour
    la structure (poutre de tête porteuse, cadres cintrés, un repose-pieds par place). Ils ne sont
    pas repris dans le dépôt.
- Garde-corps BMF :
  - barre ventrale tenue par deux bras ;
  - trois cadres en V, un pour deux places, qui descendent au repose-pieds ;
  - repose-pieds juste sous le nez de l'assise, avec un patin de caoutchouc par place.
  Avant, il y avait six tenons en piquets et un repose-pieds 50 cm trop bas.
- Numéro du siège lisible sur la plaque de la poutre de tête (81 sièges sur la ligne).
- La 1.22.9 n'a pas été publiée : un téléchargement a expiré sur le constructeur macOS de la CI.
  Cette version la remplace.
- Vérifié : banc embarquement ; studio `shot_sieges.gd` (garde-corps relevé et baissé).

## 1.22.9 — 23 octobre 2026

**Remontées : siège du Marmottes Express refait d'après la vraie ligne.** Retour d'utilisateur du
23/10/2026 : « même chose en profondeur pour les sièges ».
- Références :
  - photos du TSD6 Marmottes Express (BMF, 2008) dans le reportage de remontees-mecaniques.net,
    consultées comme référence visuelle (aucune image reprise dans le dépôt) ;
  - photos de télésièges débrayables sur Wikimedia Commons (garage de Villard-Corrençon, Pla del
    Mir).
- Siège BMF :
  - poutre de tête en treillis sur toute la largeur, avec la plaque du numéro, où tombe la
    suspente ;
  - gros cadres tubulaires derrière le dossier, cintrés en grand rayon sous l'assise ;
  - dossier bas et peu incliné, la particularité des sièges BMF ;
  - six coussins noirs sur un grand carénage aluminium.
- Pince BMF : un seul gros ressort rouge par bout, comme sur les photos, au lieu de deux ressorts
  jaunes.
- Vérifié : bancs embarquement et remontee_dynamique ; studio `shot_sieges.gd` (vues de face, de
  dessous, pince).

## 1.22.8 — 23 octobre 2026

**Remontées : cabine refaite d'après les plans CWA.** Retour d'utilisateur du 23/10/2026 : « on y est
pas encore pour les cabines, prends des photos des modèles ».
- Références : plans de l'Omega V (vues de face et de côté, Wikimedia Commons, CC BY-SA) et photos
  de cabines à Méribel et Orelle. Aucun fichier 3D libre d'Omega n'a été trouvé : les plans
  servent de cotes.
- Proportions réelles : 2,46 m en travers du câble, 1,68 m dans le sens du câble, 2,25 m de haut.
  Les deux banquettes de 5 places de 46 cm se font face. La cabine précédente faisait 1,90 × 2,00 m,
  à peu près carrée.
- Forme : face des portes en œuf (étroite au toit et au fond), faces longues en trapèze arrondi.
- Vitrage :
  - grand vitrage gris teinté de 0,30 à 1,35 m sous le toit, plus bas sur les Sigma ;
  - cadre noir sur les arêtes, liseré de couleur sous le toit, tampons de caoutchouc aux angles.
- Porte de 0,90 m en deux vantaux qui suivent la forme en œuf ; poignées.
- Suspente terminée par une poutre posée sur le toit par deux pieds.
- Assise d'office, collisions et entrée dans la cabine recalées sur les nouvelles cotes.
- Vérifié : banc embarquement (assis, face à l'amont, emporté, levé en haut), passage au pylône,
  studio `shot_cabines.gd`.

## 1.22.7 — 23 octobre 2026

**Remontées : nouveau design de la cabine et du siège.** Retour d'utilisateur du 23/10/2026 :
« fais-moi un beau design de cabine puis de siège ».
- Cabine (Omega IV, Diamond, Symphony) : caisse lissée au lieu de boîtes :
  - rectangle à coins arrondis, fond en baignoire, flancs bombés, bourrelet pare-chocs ;
  - vitrage panoramique en bandeau, joints noirs, montants d'angle fins ;
  - toit en dôme (blanc sur l'Omega IV) avec grilles d'aération ;
  - portes à deux vantaux qui suivent le galbe et coulissent par-dessus les panneaux fixes,
    avec poignées ;
  - intérieur : plancher strié, banquettes rembourrées, plafonnier ;
  - suspente cintrée avec rotule de toit.
  Les maillages sont partagés par famille.
- Siège : coussins d'assise et de dossier rembourrés aux arêtes arrondies, place par place, sur un
  bac d'assise et une coque de dossier, accoudoirs garnis, attaches du dossier sous l'arceau.
  Garniture satinée : sur iPad, les sièges noirs apparaissaient en aplat noir.
- Studios de captures `shot_cabines.gd` et `shot_sieges.gd`.
- Vérifié : bancs embarquement (télésiège et télécabine), remontee_dynamique et aller_remontee ;
  captures des trois cabines (portes ouvertes, intérieur) et de quatre sièges.

## 1.22.6 — 23 octobre 2026

**Remontées : cabine, nez de gare, pylônes, garde-corps.** Retours d'utilisateur (iPad, v1.22.5)
des 22 et 23/10/2026.
- Télécabine : « dès que la cabine quitte la gare je passe au travers ». Le skieur entré dans
  une cabine à quai est maintenant assis d'office sur la banquette, face à l'amont, et porté par
  la cabine comme sur un siège. Il se lève sur le quai d'arrivée, skis rangés pendant le trajet.
- « Le câble passe au milieu des galets » au nez des gares. Le câble y faisait un angle alors que
  la batterie suit un arc. La batterie est désormais centrée côté ligne, là où se croisent
  l'horizontale de la gare et la pente de la ligne, et le câble suit le même arc (raccord
  parabolique). Les galets de déviation en gare suivent la même courbe que le câble.
- « La cabine rentre dans un bout du pylône trop bas » : sur les télécabines, la traverse est
  remontée de 0,33 m, au pivot du train support. Elle passe environ 30 cm au-dessus du toit.
- Marmottes Express : « le dernier pylône est immense » (32 m, la butée). La garde au sol de
  6,5 m était exigée jusqu'au nez de la gare, où le câble redescend à hauteur du quai. Elle
  décroît maintenant sur les 40 derniers mètres, et le pylône fait 9 m.
- « La gare du haut est sous terre » : le versant monte en travers. Chaque gare est posée au plus
  haut du terrain sous son emprise, sur un socle ; la dalle est élargie pour que le skieur qui se
  lève à l'arrivée reste dessus.
- « Mes skis disparaissent sur le TS » : assis chaussé, les skis restent aux pieds.
- Garde-corps automatique : relevé à la fin du freinage en gare, baissé au début du lanceur de
  départ (avant : relevé dans toute la gare et baissé 40 m après la sortie).
- Vérifié :
  - banc d'embarquement : télésiège, puis télécabine (assis, face à l'amont, emporté, levé en
    haut) ;
  - bancs aller_remontee, remontee_dynamique et quai ;
  - captures du passage d'une cabine au pylône, des batteries des nez, de la gare amont et du
    dernier pylône des Marmottes, du skieur assis avec ses skis.

## 1.22.5 — 22 octobre 2026

**PWA : plus de blocage au premier passage en vue skieur.** Retour d'utilisateur (iPad)
du 23/10/2026 : « bloqué sur cette vue en chargeant pour la première fois le mode
skieur ».
- Cause : les deux remontées de démonstration se construisaient d'un bloc au premier
  passage en vue skieur : 2,9 s sur le NAS, beaucoup plus sur iPad, avec 6 500 objets à
  afficher. Chaque pylône et chaque véhicule était en outre construit DEUX fois (à
  l'entrée dans la scène, puis par l'appel explicite), et des paires de galets effacées
  restaient dans les listes.
- Correction :
  - une ligne n'est construite que quand le skieur arrive à moins de 2 km, une à la
    fois ;
  - la construction est étalée sur plusieurs images (`LigneRemontee.progressif`, environ
    6 ms par image) ;
  - pylônes et véhicules ne se construisent plus qu'une fois ;
  - pneus, rails et portillons ne sont affichés qu'à moins de 250 m.
- Mesuré :
  - entrée en vue skieur à Val Claret : 0,4 s au lieu de 2,9 s, aucune ligne construite
    tant qu'on en est loin, image la plus longue 7,6 ms sur 10 s ;
  - au pied d'une remontée : construite en 1,4 s, image la plus longue 34 ms.
- Mode `--skiertest` (vue skieur au pied d'une remontée), pour mesurer la fluidité de la
  PWA.
- Bancs : embarquement (attend la construction), aller_remontee, remontee_dynamique,
  ski_expert, boucle_salle et quai verts.
  - `bench_skieur` (porte du personnel, escalier de la fosse) est instable d'un passage
    à l'autre, déjà en 1.22.4 : il dépend du découpage dans le temps des collisions de
    la gare basse.

## 1.22.4 — 22 octobre 2026

**Remontées : rail de gare à plat, poulie plus petite, portillons à leur place.** Retours
d'utilisateur du 22/10/2026 :
- « pourquoi au TS le rail remonte autour de la poulie ? il reste au même niveau, et le
  diamètre de la roue qui fait faire demi-tour au câble est un peu plus petit pour ne pas
  gêner » ;
- « le portillon est plus loin, il n'est pas sous les sièges » ;
- « [les portillons] sont dans la gare aval, dans l'axe de la ligne qui monte, 2 m en
  retrait de l'extrémité extérieure du siège qui fait demi-tour ».

Ce qui change :
- Plus de « plongée » des sièges : le rail des pinces débrayées reste au même niveau sur
  toute la gare, poulie comprise (écart mesuré 0 mm).
- La poulie a un rayon de 0,45 m de moins que la demi-voie (Ø 5,10 m pour une voie de
  6 m). Le câble est rentré juste après le nez de la gare par des galets de déviation à
  axe vertical, et les pinces débrayées passent autour sur leur rail sans la toucher.
- Portillons : dans l'axe du brin de départ, derrière la poulie, à 2 m au-delà de
  l'extrémité extérieure du siège qui tourne. Ils s'ouvrent quand un siège termine son
  demi-tour ; on traverse derrière lui jusqu'à la ligne d'arrêt. La dalle de la gare est
  prolongée sous l'aire d'attente.
- Bancs remontee_dynamique (rail à niveau, poulie) et embarquement verts.

## 1.22.3 — 22 octobre 2026

**Remontées : gares et galets.** Retours d'utilisateur du 22/10/2026 :
- « pour les Boisses, il y a un angle entre la gare et le câble, et pas de pylône de
  compression pour changer la pente » ;
- « tes galets, c'est strictement les mêmes que le funiculaire, tu ajustes juste le
  diamètre en gardant les proportions, et pareil pour les contacts galets-câble » ;
- « au moins 2 véhicules dans la partie lente du demi-tour, plus ceux qui arrivent et
  partent dans les lanceurs » ;
- « une vraie grosse poulie de demi-tour » ; « ça, c'est pour un TS à pince fixe » ;
- « les pneus des lanceurs tournent chacun à une vitesse différente selon leur position ;
  ils sont verticaux et au-dessus de la pince ; la pince roule sur le rail, propulsée
  par les pneus au-dessus » ; « descends les pneus ».

Ce qui change :
- **Galets** : ce sont ceux du funiculaire (`RollerMesh` : joues évasées, bande de
  roulement au fond de la gorge, moyeu à bras), mis à l'échelle sans changer leurs
  proportions. Le rayon au fond de la gorge est celui où appuie le câble, comme au
  funiculaire. Les flasques des paires sont écartées comme les fourches du funiculaire.
- **Changements de pente** :
  - batteries de galets au nez de chaque gare : le câble y passe de l'horizontale de la
    gare à la pente de la ligne (compression si la ligne monte en sortant, support
    sinon ; nombre de galets selon l'angle) ;
  - pylônes de compression (balancier en C côté montée) toujours placés sous la corde
    de leurs voisins (câble concave). Si le terrain empêche d'abaisser la tête, le
    voisin est relevé.
- **Embarquement aux cabines à 0,25 m/s** : les véhicules se resserrent dans la partie
  lente (2 cabines au moins aux Boisses, 3 sièges plus 2 dans les lanceurs aux
  Marmottes). Les Boisses tournent réellement avec peu de cabines : 12 cabines,
  835 p/h, 225 m d'espacement selon la fiche, depuis que 26 cabines sont parties aux
  Brévières. Le débit retenu à l'export est la médiane des sources, sauf si la fiche
  donne l'espacement.
- **Poulie de demi-tour** :
  - gare débrayable : disque plein en deux flasques avec trous d'allègement, jante à
    gorge garnie, gros moyeu, bâti avec chariot de tension (aval) ou réducteur et
    moteur (amont) ;
  - télésiège à pince fixe : la grande roue jaune à huit rayons en caisson, d'après
    photo (Commons).
- **Lanceurs** : rail sous les galets de roulement de la pince et, au-dessus, une rangée
  de pneus verticaux (axe en travers, au pas de 0,62 m) qui appuient sur la plaque de
  friction, désormais à plat sur le dessus de la pince.
  - Chaque pneu tourne à la vitesse du véhicule à SA place : de 5,5 m/s à l'entrée
    jusqu'à 1 m/s au milieu (0,25 aux cabines).
  - Ressorts de pince raccourcis : la plaque, et donc les pneus, sont descendus à
    0,40 m au-dessus du câble.
- Bancs : remontee_dynamique (pneus, gares, pentes), embarquement (trajet en cabine
  porté à 240 s : embarquement plus lent), aller_remontee, skieur.

## 1.22.2 — 22 octobre 2026

**Remontées : galets mobiles, gaines effilées, lanceur sans à-coup, balancement.** Retour
d'utilisateur du 22/10/2026 : « les galets mobiles en fonction de la courbe du câble et
du passage siège ou cabine ; de part et d'autre de la pince, les supports noirs dont
l'épaisseur diminue jusqu'à 0 au bout, pour passer sous les galets de compression ;
l'accélération et la décélération continues et régulières, transition douce sur toute la
longueur du lanceur ; la cabine ou le siège qui se balance et s'amortit en fonction de
sa masse et des variations de vitesse et/ou de pente ».
- **Galets mobiles** (`PyloneRemontee.passage` / `repos`) :
  - chaque paire de galets pivote sur son axe de palonnier ;
  - au repos, les paires épousent l'arc du câble (courbure = déviation au pylône /
    longueur du train) ;
  - au passage d'une pince, chaque paire descend (support) ou monte (compression) selon
    la surépaisseur sous ses deux galets, puis revient au repos (30 mm au maximum).
- **Gaines de la pince** : coniques, de 55 mm jusqu'au diamètre du câble au bout (épaisseur
  nulle), centrées sur le câble.
- **Lanceur** : 18 m. La vitesse suit une courbe « smootherstep » sur l'énergie cinétique,
  avec une accélération nulle à l'entrée et à la sortie, continue entre les deux.
  - Mesuré : 1,53 m/s² au plus (siège), 1,39 (cabine), saut d'accélération inférieur à
    0,025 m/s² par image.
  - Gares rallongées en conséquence (24 m du nez à la poulie).
- **Balancement** (`VehiculeRemontee.balancer`) : la partie suspendue est un pendule
  articulé sous la pince, longitudinal et transversal.
  - Moteur : l'accélération mesurée de la pince (lanceur, pente qui change aux pylônes,
    demi-tour sur la poulie).
  - Amortissement : réduit, proportionnel à 1/masse (siège 650 kg à vide, avec passagers
    sur le brin montée ; cabine 850 kg) ; fortement amorti en gare, où le véhicule est
    guidé.
  - La pince suit la pente du câble ; le corps de collision et le skieur assis suivent
    le balancement.
  - Mesuré : siège 7,6° à la sortie du lanceur puis 0,5° après 20 s ; cabine 6,1° puis
    0,6°.
- **Banc `bench_remontee_dynamique_3d.gd`** (lanceur, balancement, galets) ; bancs
  embarquement, aller_remontee, skieur, quai et ergonomie verts.

## 1.22.1 — 22 octobre 2026

**Design, élément par élément : le pylône et la pince.** Retour d'utilisateur du
22/10/2026 : « pour le design, tu prends chaque élément un par un et tu le designes à
mort, puis tu passes au suivant ».

Pylône (`pylone_remontee.gd`), refait d'après des photos de lignes Doppelmayr
(Wikimedia Commons, Bürserberg 2024) :
- fût galvanisé brut, plus fin ;
- échelle droite avec rail antichute ;
- chaise de tête et traverse en deux poutres en I avec entretoises et jambes de force ;
- caillebotis et garde-corps ;
- trains de galets : galets par paires entre flasques boulonnées, palonniers
  articulés jusqu'à la poutre maîtresse et son pivot ; console sur la traverse en
  support, pendus au portique en compression ;
- galets à garniture claire et jante alu ; ramasse-câbles échancrés ;
- portique de levage avec œil ;
- plaque bleue du numéro et panneau de consigne.

Pince débrayable, refaite d'après les maquettes à l'échelle 1 des pinces Doppelmayr
D-Line (Commons) :
- corps alu qui enserre le câble, gaines noires coniques aux deux bouts ;
- deux paquets de ressorts (gris chez Doppelmayr, jaunes chez Bartholet, bleus chez
  Garaventa) ;
- levier et son galet de came, galets de roulement en polyuréthane, galet de guidage ;
- plaque de friction noire crantée avec le numéro du véhicule.
- En gare, le rail et les pneus sont recalés sous les galets et contre la plaque.

Bancs embarquement, aller_remontee et skieur verts.

## 1.22.0 — 22 octobre 2026

**Remontées : monter à bord, collisions, câble en chaînette.** Retours d'utilisateur du
22/10/2026 :
- « j'ai pas réussi à monter dedans et je suis passé à travers tout » ;
- « les pinces sont vers l'intérieur » (sur les cabines) ;
- « faut faire un cosh pour le câble » ;
- « on monte en marchant comme le funi » ;
- « pour les sièges, l'embarquement avec les portillons : on avance jusqu'au stop et ça
  s'assoit tout seul quand le siège arrive ».

Ce qui change :
- **Suspente du bon côté** : elle est toujours à l'extérieur de la boucle. Les deux lignes
  de démonstration montent à gauche (fiches : « Sens de montée : Gauche ») ; leurs
  véhicules étaient construits pour une ligne qui monte à droite, la suspente passait donc
  côté pylône, dans les balanciers. Ils sont maintenant mis en miroir sur ces lignes.
- **Câble en chaînette** (cosinus hyperbolique) :
  - paramètre = tension horizontale / poids linéique ;
  - poids : câble (diamètre réel exporté), véhicules et passagers répartis à
    l'espacement ;
  - tension : environ 300 kN pour 47 mm ;
  - le brin montée, chargé, a plus de flèche que le brin descente ;
  - la hauteur des pylônes est calculée sur cette courbe.
- **Traverse des pylônes** : elle s'arrête au droit du câble (+ 15 cm). Elle dépassait de
  65 cm, en plein dans le chemin de la pince et de la suspente.
- **Collisions** : massif, fût et traverse des pylônes ; dalle, poteaux et bâti des gares ;
  pour chaque véhicule, un corps de collision à part (le véhicule peut être en miroir, ce
  que la physique ne supporte pas) : assise et dossier d'un siège, plancher, toit et
  parois d'une cabine. La paroi côté portes est active portes fermées.
- **Télécabine** : on y entre à pied, portes ouvertes. Le corps de collision porte le
  skieur comme une rame du funiculaire, et on ressort à pied à l'arrivée.
- **Télésiège** :
  - on attend derrière les **portillons** jaunes, qui s'ouvrent après le passage de
    chaque siège ;
  - on avance jusqu'à la **ligne d'arrêt**, et le siège qui arrive par derrière nous
    assoit tout seul, skis aux pieds ou non ;
  - le siège contourne la poulie 0,85 m plus haut et « plonge » à hauteur d'assise après
    les portillons ;
  - à l'arrivée, on se lève hors du couloir des sièges ; pas de nouvel embarquement
    pendant 6 s.
- **Économie** : la distance des lignes se mesure depuis le skieur (sa caméra le suit).
  En test, la caméra courante restait au funiculaire et la ligne des Boisses était arrêtée.
- **Banc `bench_embarquement_3d.gd`** :
  - Marmottes Express : portillons ouverts, assis après 6,4 s à la ligne d'arrêt, 236 s
    de trajet (+306 m), debout à l'arrivée ;
  - Boisses : entré dans une cabine, porté par elle et emporté de 224 m sans passer à
    travers.
- Autres bancs verts : aller_remontee, skieur, quai, ski_expert, boucle_salle, ergonomie.

## 1.21.1 — 22 octobre 2026

**Aller à une remontée depuis la carte.** Retour d'utilisateur du 22/10/2026 : « mais j'y
vais comment, à ces deux remontées de démo ? ». Elles sont à 3,2 et 5 km de Val Claret,
sans rien pour y monter.
- La carte des pistes montre les remontées posées : un trait noir, la gare aval en rouge
  et le nom. Un toucher ou un clic dessus dépose le skieur sur la neige à côté de la gare
  aval, tourné vers l'amont (`main.aller_a_remontee`). La BOUCLE s'arrête si elle
  tournait.
- La carte s'ouvre aussi à pied : le bouton CARTE est toujours là, et à pied la carte ne
  s'affiche que si on la demande.
- Les collisions du relief sont construites autour du point d'arrivée, et le « dernier sol
  sûr » est mis à jour. Sinon, le rattrapage de chute renvoyait le skieur à Val Claret 3 s
  plus tard.
- Banc `bench_aller_remontee_3d.gd` : à pied, carte ouverte et dézoomée, un toucher sur
  chaque remontée. Le skieur est déposé à 10 m de la gare aval et reste debout sur la
  neige.

## 1.21.0 — 22 octobre 2026

**Remontées mécaniques : l'échantillon.** Retour d'utilisateur du 22/10/2026 : « continuer à développer les
remontées du domaine : un modèle de pylône très réaliste à adapter partout, un modèle de
siège et de cabine par constructeur avec pince débrayable réaliste et fonctionnelle,
garde-corps et bulle pour les sièges, portes de cabines qui marchent ; un échantillon de
chaque, qu'on peut ensuite mettre partout ». Voir `REMONTEES.md`.
- Modèles : pylône paramétrable aux balanciers réels (`pylone_remontee.gd`, styles
  débrayable et téléski), pylône en treillis du 3S et du téléphérique (`pylone_treillis.gd`),
  véhicules par famille de constructeur (`vehicule_remontee.gd`) :
  - sièges : Doppelmayr E98 4/6, à bulle, Poma OCR et Arceau, Garaventa SK6, Bartholet,
    Leitner, sièges fixes ;
  - cabines : Omega IV, Diamond EVO, Symphony, 3S, téléphérique ;
  - perches : à enrouleur, en T, à assiette.
- Pièces animées : pince débrayable (mâchoire, levier de came, ressorts comprimés),
  garde-corps, bulle, portes coulissantes des cabines, corde de l'enrouleur.
- Ligne complète (`ligne_remontee.gd`) : gares avec poulie, rail, pneus et came ; câble en
  boucle avec sa flèche ; hauteur des pylônes calculée pour garder le câble à au moins
  6,5 m du terrain. Les véhicules débrayent en gare, freinent à 1 m/s, contournent la
  poulie, sont relancés et rembrayent. Assise à 0,48 m du quai, plancher des cabines au
  niveau du quai.
- Dans le jeu (`remontees_domaine.gd`, `remontees_donnees.gd` généré), en vue skieur, à leur
  place réelle sur le relief :
  - TSD6 Marmottes Express (Bartholet, 11 pylônes, 66 sièges) ;
  - TCD10 des Boisses (Omega IV, 11 pylônes, 12 cabines : 26 sont parties aux Brévières).
  Véhicules visibles jusqu'à 700 m ; une ligne lointaine (> 2,5 km) s'arrête.
- Contrôle : `shot_vitrine_remontees.gd`, `shot_ligne_remontee.gd`,
  `shot_remontees_jeu.gd` ; bancs skieur, ski_expert, ergonomie et quai verts avec les
  remontées.
- Reprend la 1.19.31, publiée pour la PWA seulement (sa construction a buté sur le format
  du journal du nouveau standard) : au clavier, le skieur avance là où regarde la vue ; le
  repère figé est réservé au joystick tactile.

## 1.20.0 — 14 octobre 2026

Passage au standard commun des applications (kit `_kit_windows`).

- **Trois systèmes, une seule chaîne de publication** : installeur Windows,
  `.dmg` macOS (Apple Silicon et Intel), `.tar.gz` Linux (x86_64 et, nouveau,
  ARM64, avec son viewer 3D exporté pour ARM64), tous construits par le
  workflow commun `release.yml` (appelé par `build.yml` après l'export du
  viewer). Fin de PyInstaller : `.spec`, `packaging/` et AppImage retirés.
- **Mise à jour automatique sur les trois systèmes** : archive de mise à
  jour PROPRE à chaque système (`perce-neige-sim-maj-<système>-<arch>-X.zip`,
  avec le viewer 3D du système) ; l'archive `perce-neige-sim-app-X.zip` reste
  celle de Windows, que les paquets Windows déjà installés (Setup 1.15.3 à
  1.19.30) prennent toujours. Anciens paquets Linux : la mise à jour d'un
  dossier `.tar.gz` y trouve son lanceur `PerceNeigeSimulator` ; une
  AppImage reçoit `…-linux.AppImage`, une passerelle qui installe le paquet
  dans le profil puis le lance. `SHA256SUMS` publié à chaque version.
- **Données hors du dossier d'installation** : accord et file des rapports,
  trace du dernier crash natif, rapports de plantage vont dans le profil ;
  ce que les versions précédentes avaient laissé dans `app/` y est
  DÉPLACÉ au premier démarrage (renommage, réessai si le fichier est tenu,
  rien d'écrasé : une version différente est gardée en `.ancien`).
- **Bilingue complet** : langue choisie retenue d'un lancement à l'autre
  (touche L, nouveau menu Affichage → Langue), menus retraduits aussitôt ;
  derniers textes en dur traduits (fenêtre des pannes, vue 3D, préparation
  du décor du skieur) ; notes de version affichées dans la langue de
  l'interface. Test `tests/test_textes_en_dur.py`.
- **Style figé** : Fusion, palette bleu nuit complète et polices embarquées
  (Selawik, aux métriques de Segoe UI, et Cascadia Mono, licences OFL dans
  `polices/`) : même rendu sous Windows, macOS et Linux, quel que soit le
  thème du système.
- **Manuel** : un PDF par langue (`manuel-fr.pdf`, `manuel-en.pdf`), ouvert
  depuis Aide → Manuel du conducteur ou F6 dans la langue de l'interface,
  sections installation et mise à jour réécrites pour les trois systèmes.
- **Logo** : une seule source vectorielle, `logo.svg` (`make_logo.py`), d'où
  sortent l'icône Windows, l'icône macOS, les PNG Linux, les icônes Web et
  le logo de la fenêtre « À propos » et du manuel.
- Certificats : la cascade TLS (magasin du système, racines des
  distributions, puis certifi et les racines ISRG embarquées) est désormais
  celle du kit commun (`reporting.ouvrir_url`), que `contexte_tls.py` reprend.
- `--check` : le programme, son style, ses polices et le viewer 3D de son
  système sont vérifiés dans chaque paquet construit.
- **Plus de plafond de taille aux téléchargements de mise à jour** (200 Mo
  jusqu'à la 1.19.30) : une archive se juge à la taille annoncée par GitHub et
  à `SHA256SUMS`, dans `updater.py` (kit) comme dans `autoupdate.py` (viewer).
  Les installations Linux 1.19.x gardent leur ancien plafond : le paquet de
  migration qu'elles téléchargent reste en dessous.
- Publication possible en brouillon : `gh workflow run build.yml -f
  version=X.Y.Z -f brouillon=true`, puis `gh release edit vX.Y.Z
  --draft=false --latest` une fois la Release vérifiée.

## Non publié — 9 octobre 2026

- Retrait des mentions personnelles : les retours d'essai sont désormais
  cités comme « retour d'utilisateur » ; éditeur de l'installeur et en-tête
  de `reporting.py` : ARP273-ROSE ; le fantôme du skieur s'appelle
  « Fantôme — descente n » ; scripts de déploiement sans chemin de serveur
  (`GODOT_BIN`, `WEB_ROOT`, fichier local `deploy_web.local` non versé).
  Manuel et audit des voyages recompilés.
- Garde-fou `tests/test_confidentialite.py` (fichiers, texte et métadonnées
  des PDF, PNG, chaînes des binaires), lancé par la CI.

## v1.13 → v1.15 (septembre 2026)

**v1.19.31** — retour d'utilisateur du 15/10/2026 : « ça marche mieux sur la PWA pour
diriger le skieur, mais du coup moins bien sur le programme PC : c'est la
galère entre les touches, la souris et la vue, le skieur ne va pas où il
faut ».
- Le repère figé de la 1.19.16 (direction lue sur la vue au moment où l'on
  pose le pouce, gardée tant qu'on tient) est réservé au joystick tactile.
  Il s'appliquait aussi au clavier : Z tenu, la vue tournée à la souris,
  le skieur gardait l'ancienne direction. Au clavier, Z avance maintenant
  là où regarde la vue et la souris dirige, comme dans les jeux PC.
- Banc `bench_ergonomie_3d` : nouveau cas « PC : Z tenu, vue tournée de 90°
  à la souris — il suit la vue » (90°) ; les cas du joystick restent
  inchangés (cap gardé).

**v1.19.30** — retour d'utilisateur du 13/10/2026 : « en haut, skieur activé sur la
terrasse, je le mets en BOUCLE : il prend l'escalier, chausse et part en
marche arrière dans un trou d'où il ne sort pas ».
- Au pied de l'escalier de la terrasse, il chausse et prend la piste
  devant lui (itinéraire calculé de là). Avant, il chaussait puis tentait de
  contourner le restaurant à ski, en remontée.
- Le « trou » est l'emprise de la gare du haut : le relief y est évidé sous
  le bâtiment, et les pistes, Rabotch comprise, commencent dedans.
  L'itinéraire à ski évite désormais cette emprise
  (`DomaineSkiable.zones_interdites`, posée par main ; nœuds et liaisons).
  Avant, il y tombait trois fois et finissait rattrapé à la gare d'en bas.
- La fin d'itinéraire à pied (1.19.29) ne sert plus que s'il est au début
  de ce reste. Rattrapé ailleurs, il refaisait tout le parcours à pied.
- Vérifié : sonde terrasse (descente continue jusqu'à 90 km/h, sans arrêt),
  bancs skieur_auto (boucle en 11 min 59 s), ski_expert, boucle_salle
  (± --pistes).

**v1.19.29** — retours d'utilisateur du 13/10/2026 (BOUCLE) : « il pédale dans la
choucroute infiniment » (sur Rabotch, à 0 km/h) ; « en sortant par la porte
Génépy, il ne peut pas continuer tout droit sur une des pistes devant lui
au lieu de revenir par-dessus la butte ? ».
- Cause du sur-place : lancée à moins de 150 m de la gare du glacier, la
  BOUCLE l'envoyait au départ de la trace, qui est parfois plus haut. Il
  rechaussait aussitôt et tentait de remonter à ski, ce qui est impossible.
  Lancée sur la neige sous le départ, elle descend directement
  (`_sous_depart`). Planté 6 s skis aux pieds en allant au départ, il
  déchausse et finit à pied. Planté 8 s en descente loin de la gare (creux,
  contre-pente), il déchausse, marche 6 s le long de son itinéraire et
  rechausse. Sonde : 15 départs le long de Rabotch et 20 autour de la gare
  du glacier, arrêt maximal 8 s (avant : planté sans fin à 44 m de la gare).
- Sorti par la porte Génépy, il chausse au pied de la porte et prend la
  piste devant lui (itinéraire calculé de là). Avant, il repassait la butte
  au-dessus du tunnel pour gagner le départ de la trace.
- Arrêté sur le plat avant la fin de son itinéraire, il le finit à pied
  jusqu'à la gare au lieu d'y aller tout droit (il butait 3 min, révélé par
  le nouveau chemin).
- Vérifié : bancs skieur_auto (boucle bouclée en 12 min), ski_expert,
  boucle_salle (± --pistes), skieur.

**v1.19.28** — retour d'utilisateur du 13/10/2026 (capture) : « en BOUCLE, il
n'arrive pas à s'asseoir sur le banc quand il rentre dans la gare, il rentre
dedans et repart ».
- Le chemin tient le skieur pour arrivé à 35 cm du point devant le banc ;
  arrêté plus en avant, il s'asseyait dans le vide devant la planche, à
  moitié dedans. Il est maintenant calé pile au point avant de s'asseoir :
  bassin au milieu de la planche.
- Banc `bench_boucle_salle_3d` : assis à moins de 15 cm du point et relevé
  une seule fois avant de monter (pour la rame).

**v1.19.27** — retour d'utilisateur du 13/10/2026 : « le gars est passé à
travers la cloison du funi de l'intérieur vers l'extérieur alors que les
portes n'étaient pas ouvertes, et il est coincé dans le quai ».
- Cause : des trous dans le plancher de collision des voitures. Le skieur y
  tombait sous la rame, puis il était soit repris par le rattrapage de chute
  (posé sur le dernier sol fixe, le quai), soit « percuté » et renvoyé en
  gare. Sonde : skieur qui marche au hasard dans la rame en fin de trajet et
  à l'arrivée, portes fermées → sorti de la caisse 12 fois sur 16 avant,
  0 à 1 fois sur 16 après.
- Seuil des portes fermées d'un seul tenant, du bord du plancher (1,20 m)
  au vantail (1,68 m), sur toute la baie. Avant, il restait deux fentes de
  18 cm (plancher-seuil, et seuil-vantail depuis que le vantail est au nu de
  la caisse en 1.19.21), plus 8 cm sans sol à chaque bout de baie.
- Plancher des bouts de voiture côté soufflet : il manquait 38 cm entre le
  dernier palier et la cloison.
- Pans bas des flancs, devant les issues de secours de la face : fermés hors
  évacuation, ôtés avec les D (`pans_issues`).
- Au droit d'une porte, le rayon sous les pieds touchait la rampe du quai,
  qui est au niveau du plancher, et le skieur perdait la rame comme support.
  La voiture juste sous ses pieds reste maintenant son support tant qu'il
  est dans sa caisse.
- Filet de sécurité : portes fermées, un skieur glissé sous le plancher
  jusqu'au vantail est reposé dans la voiture au lieu d'être « percuté ».
- Vérifié : bancs quai, skieur, issues, passage, portes, secours, skieur_auto
  et boucle_salle.

**v1.19.26** — rapports de gel d'un poste Windows 11 : 4 gels de 10 à 14 s
en 24 h, encore présents en 1.19.22, la pile du fil graphique arrêtée dans
`app.exec()` — blocage dans du code natif, que la pile Python ne montre pas.
Version de diagnostic : elle ne corrige pas encore le gel, elle dit d'où il vient.
- Le rapport de gel joint désormais un contexte relevé par la vigie elle-même
  (`Vigie.contexte`, `GameWidget._contexte_gel`) : mode, vue, fenêtre 3D
  embarquée ou non, sa réponse à WM_NULL (délai 1 s) et `IsHungAppWindow`,
  fenêtre au premier plan, et les 30 dernières lignes du journal de la 3D.
  Hypothèse à confirmer : la fenêtre 3D, enfant d'un autre processus, lie
  sa file de messages à celle du simulateur — quand la 3D cale, le
  simulateur cale avec elle.
- La 3D note dans son journal chacune de ses images de plus d'une seconde,
  avec l'heure (`[Gel3D]`), pour croiser avec l'horodatage des rapports.
- Vérifié : tests PC 125 (nouveau `test_vigie_gel.py`).

**v1.19.25** — retour d'utilisateur du 13/10/2026 : « réintègre-moi la vue 3D dans le
logiciel ».
- La vue 3D est de nouveau EMBARQUÉE sous Wayland (XWayland), pilote
  NVIDIA compris : la cause du 1 i/s était le V-Sync — la présentation
  synchronisée de la fenêtre reparentée attendait sans fin, carte saturée
  à 100 %. Embarquée sous XWayland, la 3D tourne désormais sans V-Sync,
  plafonnée à 60 i/s (`--disable-vsync --max-fps 60`) : essai sur le PC
  de l'utilisateur, fluide, pupitre visible, son normal, carte à ~14 %.
- Le gestionnaire de performances respecte ce plafond (il le remettait à
  « illimité » au démarrage).
- La fenêtre séparée par défaut de la 1.19.24 est retirée ;
  `PERCE_NEIGE_KEEP_WAYLAND=1` la garde au choix.

**v1.19.24** — mesures faites sur le PC Manjaro de l'utilisateur, 13/10/2026 (KDE Wayland,
RTX 5070 Ti, pilote NVIDIA 610) : « 1 image/s, ça fait ramer tout le PC ».
- Cause : la vue 3D EMBARQUÉE sous XWayland. Seule, la 3D tient 60 i/s
  (carte à 10 %) en Wayland, X11, Vulkan ou OpenGL ; embarquée en Vulkan,
  la carte est saturée à 100 % pour 73 W (une attente à chaque image, pas
  du calcul) et tout le bureau rame, même vue cachée ; embarquée en
  OpenGL, la fenêtre 3D recouvre le pupitre et un son parasite apparaît.
- Avec le pilote NVIDIA sous Wayland, la vue 3D s'ouvre désormais en
  fenêtre séparée, en Wayland natif (60 i/s, carte à 20 %) ;
  `PERCE_NEIGE_EMBED=1` force l'ancien embarquement.
- Vue 3D cachée par le PC (F4, aide, pause) : la 3D cesse de dessiner.
- Son muet sous Manjaro (même jour) : ce n'était pas le simulateur —
  WirePlumber avait mémorisé le flux « Perce-Neige Simulator » coupé
  (`~/.local/state/wireplumber/stream-properties`) ; réglé chez
  l'utilisateur.

**v1.19.23** — retour d'utilisateur du 13/10/2026 : « toujours pas de son autre que
l'ambiance sous Manjaro : pas de buzzer, de portes, d'annonces, de klaxon ».
- Tous ces sons passent par des lecteurs QMediaPlayer (l'ambiance, elle,
  par QSoundEffect). Avant chaque son ponctuel, le lecteur est remis sur
  la sortie par défaut du système s'il n'y est pas (le dernier diagnostic
  reçu de Manjaro, en 1.19.10, montrait des lecteurs sur une sortie vide).
- Diagnostic son enrichi et envoyé aussi 3 s après le premier son
  ponctuel de la session : pour chaque lecteur, état, statut, erreur,
  sortie réelle et son identifiant ; les sorties vues par Qt ; le backend
  audio. Banc sur le NAS : PulseAudio puis PipeWire 1.6.2 avec sortie
  virtuelle — buzzer, annonce, portes et ambiance enregistrés.

**v1.19.22** — rapports de gel du 12/10/2026 (poste Windows).
- **Gels de 10 s au lancement de la vue 3D (Windows)** : la fenêtre Godot,
  enfant d'un autre processus, lie sa file de messages à celle du sim ;
  pendant son chargement, `SetParent` puis `ShowWindow` attendaient
  qu'elle réponde (piles remontées par la vigie). Désormais la fenêtre 3D
  n'est embarquée qu'une fois Godot réactif (trois réponses à WM_NULL en
  moins de 50 ms, échéance repoussée jusqu'à 90 s tant qu'elle charge),
  et les appels qui la visent sont asynchrones (`ShowWindowAsync`,
  `SetWindowPos` + `SWP_ASYNCWINDOWPOS`). Le gel signalé pendant la
  fenêtre « mise à jour disponible » avait la même cause.

**v1.19.21** — retours d'utilisateur du 12/10/2026 (troisième lot).
- **BOUCLE à ski, refaite** :
  - il chausse dès la neige (sortie de la porte Génépy ou bas de
    l'escalier de la terrasse) au lieu de marcher jusqu'au départ d'une
    trace fantôme ;
  - pilote EXPERT : virages coupés jusqu'à 1,6 g, carres qui tiennent,
    vitesse choisie d'après les courbes à venir jusqu'à ~100 km/h,
    freinage en dérapage, posture de glisse inclinée ou de schuss —
    jamais le chasse-neige ; il vise un point à une distance qui croît
    avec la vitesse ;
  - il suit les PISTES balisées : itinéraire calculé sur le réseau des
    pistes (axes reliés entre eux, montées très pénalisées, Dijkstra) — les
    traces GPS réelles sortent de nos pistes de 34 à 58 % du temps ;
  - il skie jusqu'au pied de l'escalier de la gare de Val Claret, ralentit
    pour s'y arrêter, déchausse et court au lieu de marcher à 2 km/h.
  - Banc `bench_ski_expert_3d.gd` : maxi 102 km/h, moyenne 73 km/h,
    descente 3 min 10, 4 % du temps hors piste (53 % avant), jamais en
    chasse-neige, déchaussé à 12 m de la gare.
- **Annonce d'accueil en haut** : elle passait seulement quand la rame
  pilotée montait — passager de la rame d'en face qui montait, on ne
  l'entendait pas. Elle part pour la rame qui monte (et pas pour le
  skieur qui descend dans l'autre).
- **Carte des pistes** : le vrai tracé du funiculaire (courbe, jusqu'à
  522 m de la ligne droite) au lieu d'un trait entre les gares, et les deux
  rames en direct.
- **Panneau des départs de Val Claret** : vraie attente — trajet restant
  (d/v + 81 s de freinage et d'approche), 70 s de l'arrivée en haut au
  départ, 95 s en bas, attente de l'automate et séquence de départ ;
  « Départ imminent » sous 45 s, « Embarquement » quand c'est le
  conducteur qui décide. Prédit à moins de 2 s du départ réel.
- **Skieur coincé contre la rame sur le quai** : trois causes.
  (1) Les pans de collision de la coque étaient posés de travers (des
  ailettes radiales qui dépassaient jusqu'à 1,88 m de l'axe) → coque
  tangente. (2) Les marches du quai (7 cm) se montaient en soulevant le
  skieur de 40 cm : contre la rame, sa tête heurtait le flanc bombé de la
  caisse → rampe lisse de collision sous les marches (hors de l'escalier
  de la fosse). (3) Porte fermée en retrait et plus étroite que la baie →
  au nu de la caisse, sur toute la baie. Aide au contournement des angles.
  Banc `bench_quai_3d.gd` : 9 m en 8 s le long de la rame (1,4 m avant).

**v1.19.20** — retour d'utilisateur du 12/10/2026 : « mode normal, impossible
d'appuyer sur PRÊT car consigne à 0 ».
- Changer de mode ne touchait pas à la consigne : revenu du Défi (0 %),
  on restait à 0 en Normal ; une urgence ou un arrêt électrique la
  ramènent aussi à 0. Désormais, en Normal et en Pannes, PRÊT remonte la
  consigne à 100 % au lieu de refuser, et passer en Normal / Pannes à
  quai la remet à 100 % (0 % en passant en Défi). En Défi, refus
  inchangé : c'est au conducteur. PWA et PC.
- Vérifié : sonde (Défi → Normal → PRÊT → Défi), test PC
  `test_pret_remonte_la_consigne_hors_defi` (qui échoue sans le
  correctif), tests PC 123, bancs 3D.

**v1.19.19** — retour d'utilisateur du 12/10/2026 : « sur la PWA la consigne est
repassée à 0 % par défaut ».
- À l'arrivée en gare, la consigne tombait à 0 % jusqu'au demi-tour (la
  stabilisation du câble : jusqu'à 45 s en gare basse). Hors Défi, elle
  reste à 100 % dès l'arrivée — sans effet tant que le voyage n'est pas
  lancé, le frein tambour tient la rame. En Défi, toujours 0 % : c'est au
  conducteur.
- Vérifié : trajet complet sans exploitation auto (consigne à 100 %
  avant, pendant et après l'arrivée), bancs 3D.

**v1.19.18** — retour d'utilisateur du 12/10/2026 (« change les marches si tu veux » ;
les barrières restent bleues, c'est plus joli).
- **Marches du quai comme sur les photos** (095433, 095438, 095511) :
  revêtement gris foncé, nez en tôle damier alu ; en gare haute, la bande
  rouge de 0,30 m court le long du bord du quai côté rame sur chaque
  marche — avant, elle traversait toute la marche derrière le nez et
  rayait le quai de rouge.
- Vérifié : capture `shot_quai_haut.gd` comparée à la photo 095438, bancs.

**v1.19.17** — retour d'utilisateur du 12/10/2026 (capture iPad, gare haute).
- **Garde-corps bleu hors de la rame** : depuis que le bord du quai a été
  avancé à 1,40 m de l'axe (1.19.12), la barrière posée au bord entrait
  dans la calotte (rayon 1,72 m). Elle reste à 1,91 m de l'axe, comme
  avant, dans les deux gares.
- **Bouche du tunnel de la gare haute remontée** : garde mesurée au
  passage de la rame 0,16 m → linteau à l'axe + 2,25 m, garde 0,46 m ; le
  caisson des miroirs garde 0,35 m.
- **Plafond de la gare haute remonté** comme sur les photos du quai
  (095433 à 095520) : à l'axe + 3,80 m — 2 m au-dessus de la rame au lieu
  de 0,9 m —, juste sous la charpente du toit du bâtiment (LiDAR : dessus
  du toit à l'axe + 4,25 m côté tête) ; sous-face sombre bleu nuit,
  poutres et poteaux en acier bleu, néons en bandes claires. La dalle du
  plafond suit la voie par tronçons (d'un seul tenant, elle passait
  au-dessus de la voûte aux deux bouts).
- Vérifié : sonde de garde, captures `shot_quai_haut.gd` comparées à la
  photo 095520, bancs 3D.

**v1.19.16** — retour d'utilisateur du 12/10/2026 : « c'est infernal de diriger le
skieur, avec en plus une vue qui bouge à chaque mouvement de joystick ou de
virage ; fais des recherches et des tests d'ergonomie ».
- 🔴 **Cause principale (iPad)** : le glissé du pouce du JOYSTICK arrivait
  aussi en « souris » (Safari en tire des événements souris) et tournait la
  vue : pouce vers l'avant = caméra par terre en 3e personne, regard au ciel
  en 1re ; à ski, la vue tournait sous le pouce à chaque correction.
  Désormais, tant qu'un doigt touche l'écran (et 0,6 s après), la souris est
  ignorée ; seul un doigt posé hors du joystick tourne la vue. Reproduit au
  banc (vue levée de 30°), corrigé (0°).
- **Regard vers le haut borné** : 14° en 3e personne (au-delà la caméra
  rase le sol), 35° en 1re ; en marchant, l'horizon revient doucement 3 s
  après qu'on a tourné la vue.
- **Autre cause** : à ski, le joystick visait un cap par rapport à la caméra, et
  la caméra suivait la trajectoire — chaque virage déplaçait la cible du
  pouce (on poursuivait une cible mobile) ; au clavier, la caméra tournait
  à près de 90 °/s (p95) à chaque virage ; à pied, tourner la vue sans
  lâcher le pouce faisait dévier la marche de 90°.
- **Repère du pouce figé** (pratique classique des caméras à la troisième
  personne) : la direction du joystick ou des touches se lit dans la vue
  du moment où l'on pose le pouce et le reste tant qu'on tient ; relâché
  0,2 s, il reprend la vue courante. À pied et à ski, PWA et PC.
- **Caméra de poursuite à ski** : derrière les skis (le cap commandé, pas
  la trajectoire), ressort critique, au plus 50 °/s, immobile à l'arrêt,
  suspendue 2 s après une rotation de la vue à la main ; relèvement contre
  le relief lissé (il pompait par à-coups).
- **Banc d'ergonomie** `bench_ergonomie_3d.gd` (joueur simulé) — avant →
  après : visée de 15° tenue : erreur 22° → 0° ; clavier : vue p95 89 →
  50 °/s, maxi 120 → 50 °/s ; à pied, vue tournée pouce tenu : marche
  déviée de 90° → 0° ; slalom au pouce : erreur 0°, vue p95 20 °/s ; iPad,
  pouce du joystick vers l'avant (tactile + souris de Safari) : vue levée
  de 30° → 0°, il avance.

**v1.19.15** — retour d'utilisateur du 12/10/2026 : « c'est un va-et-vient, la
rame ne se retourne pas, elle repart dans l'autre sens ; un poste de
conduite de chaque côté », « les deux postes sont actifs et affichent en
permanence ».
- **Plus de demi-tour** : la caisse garde toujours la voiture 1 vers
  l'amont. Avant, la rame (et celle d'en face) pivotait de 180° pour
  descendre — c'était la vraie cause des marches penchées de la 1.19.14,
  dont le double jeu de gradins est retiré.
- **Poste de conduite arrière** dans la calotte de la voiture 2 : pupitre,
  siège, horloge, moniteur, comme à l'avant (rame symétrique). Les deux
  pupitres sont sous tension et affichent en permanence ; chacun sa clé.
- **Poste de tête** : caméra du conducteur, projecteur et phares passent
  au poste arrière à la descente, à l'avant à la montée ; les commandes
  cliquées vont au pupitre de tête ; CONDUIRE (skieur) mène au poste de
  tête. Les feux de l'autre bout restent éteints.
- Pas de passagers ni de bancs dans le poste arrière ; collisions du
  pupitre et du siège aux deux bouts ; plancher et plafond symétriques.
- 🔴 La fusion des maillages libérait la tablette de l'horloge du poste et
  l'heure qu'elle porte : tablettes gardées à part.
- Vérifié : sonde (nez vers l'amont, paliers à ±1,3 % de l'horizontale
  dans les deux sens, caméra et phare vers l'aval à la descente), captures
  `shot_postes.gd`, tous les bancs 3D.

**v1.19.14** — retour d'utilisateur du 12/10/2026.
- **Marches de la rame horizontales dans les deux sens** : la rame est
  retournée de 180° quand elle descend (et la rame d'en face quand la
  pilotée monte) ; ses paliers, inclinés pour compenser la pente des gares,
  penchaient alors du double — 16 à 18 % au lieu de l'horizontale. Deux
  jeux de gradins (dalles, contremarches, bancs, porte-skis, collisions),
  celui du sens courant affiché ; les voyageurs suivent. Mesuré : paliers à
  ±1,3 % de l'horizontale dans les quatre cas (rame pilotée et d'en face,
  montée et descente), comme les marches du quai — même pas (un palier par
  panneau) et mêmes joints que les marches du quai, calées sur les portes
  depuis la 1.19.12.
- Vérifié : sonde de pente des paliers, tous les bancs 3D.

**v1.19.13** — retours d'utilisateur du 11/10/2026 (troisième lot).
- **Carte des pistes** : bouton CARTE quand on a chaussé ; plan
  semi-transparent centré sur le skieur, nord en haut — pistes dans leur
  couleur avec leur nom, gares et tracé du funiculaire, échelle ; zoom par
  boutons, molette, pincement ou touches +/−.
- **BOUCLE du skieur** refaite :
  - lancée dans la salle d'attente (ou sur le quai), il y reste — il ne
    ressort plus sur la place pour rentrer ;
  - porte du quai fermée : il s'assoit sur un banc et attend, au lieu de
    faire des allers-retours devant la porte ;
  - il **court** à la rame dès que l'embarquement s'ouvre ;
  - il monte à bord : les points visés suivent la voiture, qui recule
    jusqu'à 1 m en gare basse pendant l'embarquement (ils tombaient sur le
    montant de la porte) ;
  - embarquement manqué : retour au banc ;
  - lancée sur les pistes : il chausse et descend ; en haut il chausse
    même là où le relief semblait « couvert » (il repartait à pied sans
    fin) ; parti de la gare haute hors rame, il ne file plus vers une rame
    lointaine.
- **Exploitation auto** (PWA et PC) : la rame d'en face n'ouvre qu'à la
  stabilisation de son brin (jusqu'à 45 s en bas) ; l'automate repartait
  parfois avant — ses portes ne s'ouvraient jamais. Il attend désormais
  qu'elle ait ouvert. La porte du quai de Val Claret suit les portes de la
  rame qui est en bas.
- Vérifié : banc `bench_boucle_salle_3d` (départ de la salle, rame en
  ligne : assis, court, monte au premier passage, aucun déblocage ;
  `--pistes`), tous les bancs 3D, tests PC.

**v1.19.12** — retours d'utilisateur du 11/10/2026 (deuxième lot).
- **Quai au ras de la rame** : bord avancé de 1,85 à 1,40 m de l'axe — au
  niveau du plancher la caisse est à 1,28 m, le ventre passe au-dessus du
  quai ; plus de grand vide au seuil des portes. Au droit de la fosse de la
  gare basse et de ses escaliers, le bord reste à 1,85 m (`BORD_FOSSE`).
- **Marches calées sur les portes** : une marche par panneau, joint de
  marche au droit du joint entre deux panneaux de la rame arrêtée (rame
  symétrique : même grille en haut et en bas) — chaque porte a sa marche.
- **Sons depuis le quai** : sur le quai d'une gare où une rame est à quai,
  on entend ses bruits, ses portes et sa sono, atténués (PC et PWA).
- **Machinerie de la gare haute** : décroissance de gare réverbérante,
  −3 dB par doublement au-delà de 6 m, plancher −15 dB ; audible aussi
  dans le couloir et devant la porte Génépy (−6 dB, jusqu'à 45 m) —
  `audit_physique/son_gare_haute.sage`.
- **Skieur laissé sur le quai** : en quittant le mode skieur, il reste
  visible là où on l'a laissé (à pied) ; à bord, il se fond dans les
  passagers.
- **Câble élastique** : l'oscillation de la rame se propage le long de son
  brin en s'amortissant — entière à l'attache, nulle à la poulie motrice.
- **Écran Pro-face** (vue 3D du PC) : même vitesse que le pupitre (vitesse
  des roues = machinerie + oscillation élastique, désormais transmise).

**v1.19.11** — retours d'utilisateur du 11/10/2026 (premier lot).
- **Son sous Linux** (ambiance OK, mais ni portes, ni buzzer, ni annonces,
  ni musiques de gare) : le diagnostic envoyé par le PC montrait ces
  lecteurs « en lecture » sur le périphérique « (défaut) », nul — Windows le
  prend pour la sortie par défaut, Linux ne joue rien dessus. Chaque sortie
  audio reçoit maintenant la sortie système dès sa création.
- **Musique sous Windows** (certificat) : le repli TLS charge des racines
  ISRG X1/X2 embarquées (`racines_isrg.pem`), sans dépendre de certifi.
- **Le skieur ne marche plus tout seul** : un clic sur un bouton du pupitre
  PC (A, D…) ou un appui de l'automate restait compté comme touche de marche
  tenue. Seules les vraies touches du clavier font marcher le skieur ; elles
  se relâchent si la fenêtre perd le clavier.
- **Défi** : ouvrir les portes en roulant ne serre plus le frein de
  stationnement du PC (la rame continue, comme sur la PWA).
- **Rame d'en face** : elle ne repart plus portes ouvertes quand la rame
  pilotée repart sans avoir ouvert les siennes (PC et PWA).
- **Champignons du pupitre 3D** (vue 3D du PC) : URGENCE et ARRÊT ÉLEC
  s'enfoncent chacun pour leur compte.
- **Trait orange du tunnel** : construit en tâche de fond, il naissait
  visible même déjà masqué (skieur) ; il naît maintenant masqué.
- **Gare haute** : la bouche du tunnel sous les miroirs était trop basse
  (linteau à l'axe + 1,55 m, sommet de la caisse à + 1,77 m) : linteau à
  + 1,95 m, le caisson des miroirs garde le haut jusqu'au plafond.
- **Panneaux de piste** : disques et faces étaient regroupés à l'échelle du
  domaine, avec une portée d'affichage mesurée au centre du groupe — ils
  disparaissaient par moments, et de dos. Plus de portée sur ces groupes.

**v1.19.10** — retour d'utilisateur du 09/10/2026 (photos de la porte).
- **Porte de la piste Génépy** (gare haute, en bas à gauche) refaite
  d'après les photos : volet roulant bleu à lames horizontales et trois
  hublots ovales cerclés de noir, qui monte en s'enroulant au sommet de
  l'ouverture (coffre côté passage) ; encadrement de tôle blanche en
  retrait, palier en caillebotis devant (les marches d'un bon mètre
  dessous sont enfouies l'hiver), boîtier « appuyer sur le bouton pour
  ouvrir la porte » à droite, projecteur au-dessus ; plus large que haute
  (2,40 m × 2,25 m, `StationsBuilder.PORTE_GENEPY`).

**v1.19.9** — retours d'utilisateur du 09/10/2026 (nuit, suite).
- **Musique sous Windows** : « certificate verify failed: certificate has
  expired » alors que toute la chaîne du serveur est valide (Let's Encrypt
  YE2 → Root YE → ISRG Root X2) — le magasin de Windows proposait un chemin
  par un certificat périmé. Tous les téléchargements (musique, mises à jour,
  rapports) réessaient avec le seul magasin certifi embarqué, jamais sans
  vérification (`contexte_tls.urlopen`, `test_tls_repli.py`).
- **R (nouveau voyage) en mode skieur**, au PC comme dans la vue 3D ; plus
  besoin de quitter le skieur après un accident.
- **Trait orange du tunnel et noms des lieux** : plus visibles en mode
  skieur (vue extérieure de conduite seulement).
- **Défi** : PRÊT armé portes ouvertes donne le départ sauvage (le bouton
  DÉPART n'est plus sur le pupitre) ; ouverture des portes en pleine voie
  confirmée (`test_defi_portes.py`).
- **Nouvelles piques** : départ sauvage portes ouvertes, portes ouvertes en
  pleine voie, survitesse en ligne (à chaque palier), arrivée trop rapide en
  gare (s'il faut plus de 0,9 m/s² pour s'arrêter au repère, une fois par
  trajet ; aucune à une arrivée normale, vérifié sous pilote automatique).

**v1.19.8** — retours du 09/10/2026 (nuit).
- **Passer d'une voiture à l'autre en marchant** (« sans passer par une
  faille spatio-temporelle ») : baie d'intercirculation de 0,90 × 2,00 m
  dans les cloisons d'attelage (visuel et collisions), plancher et parois
  du soufflet dans l'intervalle. Arrivé à la cloison, le jeu le disait
  « percuté par la rame » et le renvoyait en gare : un skieur sans support
  mais DANS une voiture y est rattaché, ce n'est plus un choc
  (`bench_passage_3d.gd`).
- **Panneaux de piste** : un disque opaque texturé au lieu d'un carré
  découpé par transparence — de loin, les mipmaps faisaient passer l'alpha
  sous le seuil et le panneau devenait transparent.
- **Issues de secours vues de l'intérieur** : gris-bleu comme l'habillage
  (photos du poste), plus jaunes.
- **Piques du skieur** : leur propre ligne à l'écran (les messages d'état
  les effaçaient) ; hors-piste détecté plus strictement (bord de piste
  + 1 m, au lieu de la marge de 6 m de l'affichage) ; évacuation toujours
  saluée ; nouvelle pique à la sortie de la galerie de secours.

**v1.19.7** — retours du 09/10/2026 (soir, suite).
- **Exploitation auto et mode skieur** : X = exploitation auto partout, y
  compris en skieur (fenêtre 3D et PC) ; la BOUCLE du skieur passe sur B
  (« il y a un problème entre la touche X et le bouton EXPLOIT. du mode
  skieur »). CONDUIRE ne coupe plus l'exploitation auto (« quand je suis
  passé en mode conduite, l'exploitation auto s'est désactivée ») ; quand on
  la coupe à quai, la consigne revient à 100 % (« A refusé car la consigne
  était tombée à 0 »).
- **Rames** : milieu des vitres sur la tangente verticale de la paroi
  (hauteur de l'axe du tube, `hublots_photo.sage`) ; face (pare-brise et
  issues en D) relevée sur la photo frontale d'un utilisateur et contrôlée par
  superposition orthographique (`face_photo.sage`, `shot_face_ortho.gd`) :
  pare-brise 1,36 × 1,92 m aux coins hauts très arrondis, D à bord intérieur
  droit, arche haute près du pare-brise et flanc qui suit la caisse.
- **Intérieur d'après les photos** : panneaux beige à fines lames au-dessus
  des vitres, parois bleu-gris pâle autour, encadrements noirs épais, grille
  de ventilation gris foncé au milieu du plafond avec spots ronds, barres
  orange au-dessus des vitres (plus de rampes chromées au plafond).
- **Écran Pro-face** : date et heure nettes — les textes MSDF étaient
  filtrés avec mipmaps, ce qui floutait les plus petits ; filtrage linéaire
  pour tous les textes 3D.
- **Sons** : pas en chaussures de ski = vrai claquement (deux impacts de
  bruit, plus aucune note) ; musique de la gare basse plus forte.
- **Piques du skieur** : au plus une toutes les 40 s, au moment de
  l'événement (hors-piste dès 4 s) ; plus de variantes (funiculaire raté,
  hors-piste, évacuation, voie), sans répétition.
- **Skieur** : poussée simultanée sur les bâtons animée (4 images, bâtons
  plantés devant puis tendus derrière) au lieu du schuss.
- **Salle des machines** : la caméra glisse dans une boîte unique du sol de
  la salle au plafond du hall (plus de recul brutal contre le plancher de
  la gare).
- **Panneau des départs de la gare aval** : en rouge « FUNICULAIRE FERMÉ —
  Incident technique grave — Aucun départ jusqu'à nouvel ordre » (et en
  anglais) après une rupture de câble, une collision, une panne
  catastrophique ou pendant une évacuation ; textes nets (même filtrage).
- Noms des lieux du domaine : ils ne se dessinent plus qu'en vue extérieure
  (ils pouvaient traverser les parois de la rame).

**v1.19.6** — retours du 09/10/2026 (soir).
- « Quand l'exploitation auto a été déclenchée en mode skieur et que je
  repasse en mode conduite, tout est figé : je ne peux pas couper
  l'exploitation auto, ni klaxonner, ni allumer les phares » → le clavier
  restait dans la fenêtre 3D (clic pour regarder en mode skieur), qui ne
  passait au PC que J et C. Toutes les touches de conduite y sont maintenant
  relayées au PC (appui et relâché). Sous exploitation auto, klaxon (K),
  phares (H), éclairages (J, C) restent permis ; la conduite reste verrouillée.
- Rames : 18 fenêtres par côté et par voiture, une porte toutes les trois à
  partir de la 2e en partant du haut (symétrique dans l'autre voiture), plus
  de liseré jaune autour de la première fenêtre ; bancs et porte-skis
  replacés. Hublots mesurés sur les photos du quai puis calés par
  superposition (`audit_physique/hublots_photo.sage`,
  `hublots_superposition.py`) : 43 cm de large, du plancher + 0,28 m à
  + 1,68 m, super-ellipse aux flancs légèrement bombés, plus ronde en haut.
  La tôle est découpée au contour exact (plus de crénelage par cases de
  10 cm) : liseré noir fin et régulier.
- « Les panneaux d'évac n'ont plus la même couleur et ne réagissent pas
  pareil à l'éclairage » (iPad) → le rendu Web choisit ses lampes objet par
  objet ; les D jaunes étaient des objets séparés. Ce sont maintenant des
  surfaces de la caisse, masquées à l'évacuation.
- Mise à jour automatique sous Linux : « celle de Coupole marche, celle du
  funi dit qu'elle ne trouve pas GitHub » → l'erreur réseau réelle est
  affichée, et l'AppImage (ou le dossier du .tar.gz) se remplace toute seule
  après vérification SHA-256, puis relance — comme Coupole. ⚠ Une copie
  antérieure doit être remplacée UNE fois à la main.
- Piques et avis : banque commune PC/PWA (`piques_avis.py`, PWA générée par
  `tools_piques.py`) : 92 piques et 60 avis de plus, piques selon la vitesse
  du choc au butoir, tirage sans répétition rapprochée. En mode skieur,
  piques rares (au plus une toutes les 4 min, 40 s depuis la 1.19.7) : hors-piste prolongé,
  funiculaire raté sur le quai, évacuation, promenade sur la voie.
- Banc d'évacuation : il attend que la rame ait fini de s'affaisser sous la
  charge avant d'aligner la porte (la rame glissait de 3 cm/s à l'image).

**v1.19.5** — « En mode skieur, dans la rame opposée à celle choisie au
départ, on entend les sons de l'autre rame : l'ouverture des portes, c'est le
timing de l'autre rame, pareil pour les sons de l'évitement » (09/10/2026).
- La rame d'en face a maintenant SES portes à l'arrivée : elles s'ouvrent
  quand SON brin de câble est stabilisé (en haut presque tout de suite, en
  bas après le rebond), plus à l'heure de la rame pilotée. Web :
  `TrainPhysics.ghost_doors_open()` ; PC : `_suivre_portes_en_face`, état
  relayé à la 3D (`ghost_portes`) pour les vantaux.
- Skieur à bord de la rame d'en face : le son des portes part à l'ouverture
  de SES portes, et le son de l'évitement suit SON passage (position et sens
  de cette rame), sur le Web comme sur le PC (7e champ de `skieur_etat`).

**v1.19.4** — retours du 09/10/2026 (après-midi).
- « Quand je marche sur les escaliers le long du quai sans les skis, rajoute
  un claquement sec à chaque pas, à cause des chaussures de ski » → un
  claquement de coque plastique à chaque pas sur sol dur (quais, escaliers,
  rames, terrasse, gares ; pas dans la neige) : trois variantes synthétisées
  (`tools_sons_skieur.py` → `sounds/pas_chaussure_1..3.wav` : clic de talon,
  résonance de coque 1,1 / 3,2 kHz, petit choc sourd), hauteur légèrement
  variée, son positionnel.
- « Si les pistes sont sur le domaine de Val d'Isère, tu mets Val d'Isère
  sur tes panneaux, pas Tignes » → chaque piste prend la station du tronçon
  OpenSkiMap le plus proche (`tools_stations_pistes.py` →
  `stations_pistes.gd` : 198 pistes sur 420 à Val d'Isère — six noms
  existent dans les deux stations : Face, Glacier, Génépy, Signal…).
- « En mode skieur, les données sur les écrans de conduite sont figées » →
  l'écran Pro-face n'était mis à jour qu'en vue cabine de la rame pilotée ;
  il vit aussi quand le skieur est à bord, dans l'une ou l'autre rame (la
  rame d'en face affiche SA distance).
- « Le câble s'enlève avant la rame devant, quand on est en mode skieur dans
  la rame opposée » → l'attache et le bout de câble jusqu'au premier galet
  ne sont redessinés qu'à 250 m de la caméra, et cette caméra était toujours
  la cabine pilotée : en skieur, c'est maintenant là où est le skieur.

**v1.19.3** — « Les panneaux de piste, c'est décroissant vers le bas, et ça ne
flotte pas en lévitation : sur les piquets de bord de piste, tous les 3
piquets un panneau au sommet, décroissant vers la plaine » (09/10/2026). Les
panneaux ronds sont maintenant posés AU SOMMET d'un piquet de bord de piste
sur trois (≈ 120 m), du côté droit en descendant, sans poteau à part ; leurs
numéros DÉCROISSENT vers la plaine (le plus grand en haut, 1 en bas). Le sens
d'un tracé OpenStreetMap n'étant pas garanti, la descente se lit à
l'altitude de ses deux bouts. 1 669 panneaux sur le domaine ; capture de
contrôle `shot_panneau.gd`.

**v1.19.2** — textes en vectoriel, Manjaro, réglages graphiques (09/10/2026).
- « Tout passer en vectoriel pour que ça gère tous les types d'affichage et
  de zoom » → tous les textes en 3D (étiquettes du pupitre, panneaux de
  piste et numéros de balise, noms des lieux, plaques, horloge) utilisent une
  police VECTORIELLE (Liberation Sans, SIL OFL 1.1, importée en MSDF —
  champ de distance multicanal) : la forme des lettres est décrite, pas une
  image figée, et le texte reste net à toutes les distances, dans la loupe et
  sur tous les écrans. Les textes de l'écran Pro-face ne sont plus dessinés
  dans son image : ils sont posés en textes 3D sur la dalle (l'image ne garde
  que les formes, en 2×). Le suréchantillonnage ×6 des étiquettes devient
  inutile. Seuls restent en pixels les photos (orthophoto IGN, textures) et
  les arcs des panneaux ronds.
- Manjaro (et toute distribution qui range ses certificats ailleurs que la
  machine de construction) : « téléchargement impossible — CERTIFICATE_VERIFY_
  FAILED » → nouveau `contexte_tls.py` : magasin par défaut, puis les
  emplacements d'Arch/Manjaro, Fedora, openSUSE, Debian, puis certifi
  (désormais embarqué). Sert au téléchargement des musiques ET à la mise à
  jour automatique, qui échouait sans doute aussi sur ce PC.
- « Manjaro est sur le PC de la mort et il n'y a pas les graphismes au max ? »
  → le journal disait « réglages 2/6 (saccades) … GPU 2,1 ms » : les
  saccades venaient du PROCESSEUR (chargement du décor du skieur,
  téléchargement), la carte graphique avait une marge énorme. Quand le temps
  GPU reste sous 40 % du budget d'une image, une saccade ne retire plus aucun
  effet (« saccades processeur, effets gardés » dans le journal).
- Pupitre du PC : « vire le bouton veille et aide, rajoute exploitation auto
  X et mode M, et réorganise le panneau » → cinq rangées thématiques :
  sécurité (ARRÊT ÉLEC., URGENCE, KLAXON), éclairage (PHARES, CABINE,
  TUNNEL), exploitation (PORTES, PILOTE, EXPLOIT. [X]), vues (VUE 3D, VUE
  EXT., SKIEUR), système (SON, volume, MODE [M] avec le mode en cours). La
  veille et l'aide restent au clavier (G / W, F1).

**v1.19.1** — « T'as augmenté la résolution du panneau de commande ? Parce
que c'est pas visible sur la PWA » (09/10/2026). Sur la PWA, deux freins
restaient : l'écran Pro-face n'était rendu qu'en 2× (contre 4× sur PC), et
la 3D ne pouvait jamais remonter au-dessus de 70 % de rendu (cran 4
plancher, réglage mesuré sur iPad). Maintenant l'écran est en 4× partout, et
la PWA démarre toujours au réglage prudent mais REMONTE jusqu'au rendu à
100 % quand l'appareil a de la marge (mesurée en direct ; elle redescend
seule à la moindre saccade). Le bouton LOUPE (vue cabine) reste là pour lire
l'écran en grand.

**v1.19.0** — le domaine Tignes – Val d'Isère (09/10/2026).
- **Carte élargie** : « faire la zone de jeu qui couvre tout, de Tignes les
  Brévières au glacier du Pissaillas en passant par le Fornet, plus une
  marge autour pour le paysage ». Le relief détaillé (IGN RGE ALTI, maille
  25 m) passe de 8,6 × 10,2 km à **21,1 × 17,3 km** (45,375–45,530 °N,
  6,820–7,090 °E) ; au-delà de la frontière italienne, où l'IGN n'a pas de
  valeurs (2 392 nœuds sur 583 204, autour de la Tsanteleina), le relief
  vient des Terrain Tiles (SRTM / EU-DEM). Fonds de vallée à 1 411 m :
  l'altitude codée part désormais de 1 300 m. Orthophoto IGN 4096 px
  (5,1 m/px) sur PC, 2048 px sur le web. Lieux nommés ajoutés : les
  Brévières, le Lavachet, Val d'Isère, la Daille, le Fornet, Rocher de
  Bellevarde, Tête du Solaise, col et signal de l'Iseran, glacier du
  Pissaillas, Pointe de la Sana, Grande Sassière, Tsanteleina.
- **Toutes les pistes du domaine** (OpenStreetMap, comme OpenSkiMap) :
  420 tracés et 63 surfaces damées, avec leurs noms et leurs couleurs,
  jalons et panneaux ronds sur chacune.
- La collecte des remontées mécaniques (Lumiplan, OSM, reportages, départs,
  arrivées, pylônes) est faite à part, hors du programme, pour la suite.
- Rame d'en face : « si j'ai choisi de piloter la rame 2 mais que le skieur
  monte dans la 1, l'exploitation auto et la boucle ne marchent pas, et les
  annonces ne s'entendent pas » → la BOUCLE prend la rame qui est à quai en
  bas, pilotée ou non (côté du quai calculé dans le repère de CETTE
  voiture), et en descend en haut ; la sono s'entend dans les deux rames.
  Banc `bench_skieur_auto_3d --rame-en-haut` : départ de la terrasse, rame
  d'en face prise en bas, montée, sortie Génépy.
- BOUCLE partie de la terrasse : elle coupait l'échancrure de la terrasse et
  tombait sous le plancher, puis butait sur le chalet (allers-retours deux
  minutes) → le long du bord ouest entre garde-corps et tables, l'escalier
  du bout, puis à l'est du restaurant jusqu'au départ de la trace.
- **Joystick de la PWA refondu**, comme dans les jeux : à ski, on POINTE le
  joystick là où l'on veut aller par rapport à l'écran (haut = tout droit
  dans l'axe de la caméra) et la caméra ne bouge pas tant qu'on vise de
  côté — avant, le joystick était un volant et la caméra suivait : tenu à
  droite, on tournait en rond ; tiré vers soi = chasse-neige ; à l'arrêt,
  poussé vers le haut = on pousse sur les bâtons. Base « dynamique » qui
  suit le pouce au-delà du cercle, zone morte de 12 %.
- Pilote à ski (boucle, bancs) : sur le relief rééchantillonné, un point de
  passage en contre-haut le laissait osciller dans un creux jusqu'à la fin
  du délai → sans progrès pendant 6 s, il vise le point suivant.
- Vérifié : six bancs du skieur verts sur la carte élargie, plus la boucle
  « rame d'en face » (`--rame-en-haut`) ; vue d'ensemble du domaine
  (`shot_domaine.gd`).

**v1.18.10** — retours du 09/10/2026.
- BOUCLE : « une fois sorti de la gare supérieure, il ne fait que marcher,
  demi-tour tout le temps, allers-retours sans fin, ne chausse jamais » →
  hors de la vue skieur (boucle en coulisse), CHAUSSER était refusé : l'étape
  SKI retombait sur « aller au départ de la trace », sans fin. Le fantôme n'y
  était pour rien. Vérifié au banc : chaussé, descente skis dans le sens de
  la marche.
- Panneaux de bord de piste : « ça ressemble à ça en vrai » (photo
  « Chamois 2 LES GRANDS MONTETS ») → face ronde de la couleur de la piste,
  liseré blanc, NOM de la piste en arc en haut, TIGNES en arc en bas, numéro
  de balise au centre (1, 2, 3… en descendant). Face dessinée une fois par
  piste dans une texture (`PanneauPiste`).
- Chasse-neige : « les skis le font mais pas les pieds et les jambes » → les
  skis pivotaient autour de leur spatule et s'écartaient de 34 cm de plus que
  les pieds ; ils pivotent maintenant autour des chaussures (18°), pieds à
  ±30 cm, jambes en A, genoux rentrés.
- Schuss : « les bâtons, c'est pas ça » → poignées dans les mains devant le
  visage, bâtons serrés sous les bras, pointes vers l'arrière.
- Son : « dehors, quand la décélération passe 1 m/s, j'entends très
  brièvement l'ambiance de la rame » → le clip de freinage d'approche
  démarrait à plein volume une image avant le fondu de cabine ; il part
  maintenant directement au niveau de la cabine (nul pour un skieur dehors).

**v1.18.9** — « Même ici, ton panneau de conduite est pixélisé et pas net ;
un truc vectoriel et plus précis ? Pourtant j'ai une config de la mort et
ce n'est pas un jeu de l'espace » (09/10/2026, 32″ 4K). Exact, et ça ne
dépend pas de la carte : les étiquettes du pupitre sont des textures
rendues à 12-20 pixels de haut puis étirées sur 6-10 mm et filtrées en
biais ; l'écran Pro-face était rendu en 960 pixels de large. Maintenant :
étiquettes rendues 6 fois plus fin (même taille sur le pupitre), filtrage
anisotrope, écran Pro-face rendu en 4× (1920 pixels ; 2× sur le web),
filtrage anisotrope du projet à 8×. Coût nul en pratique.
- Musiques des gares sur PC : « la première fois, tu mets que tu la
  récupères mais elle ne se joue pas, il faut ressortir et rerentrer » → le
  flux direct ne démarrait pas sur le PC ; on ne joue plus que le fichier
  local, lancé automatiquement dès que le téléchargement est complet (le
  journal dit « téléchargement de gare_basse.mp3 (jouée dès qu'elle est
  là) », puis le chemin local). « Je suis sorti et rentré, toujours rien » :
  l'échec du téléchargement était silencieux ; il est maintenant écrit dans
  le journal (« Musique : téléchargement de … impossible — <raison> »),
  avec le contexte TLS de la mise à jour automatique. Gare basse un peu
  plus fort (0,30 au lieu de 0,22).
- « Le mode boucle que j'active en skieur se désactive si je quitte le mode
  skieur pour changer de vue, il ne faudrait pas » → la BOUCLE continue en
  coulisse : en quittant la vue skieur, le skieur reste actif et visible
  (on peut le regarder depuis la vue extérieure), les portes automatiques,
  l'attente de l'exploitation et les garde-fous continuent ; seuls la vue,
  le HUD et l'écoute reviennent à la cabine. En revenant, on le retrouve où
  il en est. CONDUIRE ou BOUCLE à nouveau l'arrêtent. Sur le PC, la 3D
  signale la boucle en coulisse (6e champ de `skieur_etat`) pour que
  l'exploitation continue de l'attendre. Vérifié : les six bancs du skieur
  verts, dont la boucle avec sortie puis retour de la vue en plein trajet ;
  tests PC 106 ; captures 1440p du pupitre.

**v1.18.8** — Diagnostic de la session distante sur le PC du père (Ryzen 7
5700G, Vega intégrée, Acer 27″ 1080p) : rendu natif, pas d'étirement,
textes de 3 à 5 pixels (d'où la LOUPE de la 1.18.7), mais aussi « crénelage
net aux bords en biais au réglage haute ». Le MSAA ×4 est maintenant
imposé aux crans 0-2 sur PC au lieu d'être relu sur la fenêtre, et chaque
ligne « réglages graphiques » du journal dit l'anticrénelage et l'échelle
réellement en service (« MSAA ×4 ; rendu 100 % ») : si le crénelage
persiste, on le saura.

**v1.18.7** — « Ton réglage ne change rien, c'est toujours aussi moche »
(08/10/2026). Les captures agrandies le montrent : les textes du pupitre
sont nets mais minuscules — en 1080p, à 78° de champ, l'écran Pro-face ne
fait que 230 pixels de large (texture de 960), et le lissage finit de les
noyer ; rien à voir avec les performances. Remède de jeu : la **LOUPE** sur
le pupitre — molette ou pincement en vue cabine, bouton LOUPE au tactile :
la caméra pivote vers l'écran Pro-face et le champ se resserre de 78° à
32° en douceur (`Cabin.loupe`, trois crans de molette) ; on relit tout, on
clique les boutons agrandis, et on revient d'un coup de molette. Vérifié
par capture (`shot_loupe.gd`) : date, heure, « VOITURE AVAL », vitesse,
distance et noms des boutons lisibles en 1080p. Tests PC 106, banc skieur.

**v1.18.6** — « Sur le PC du père, avec tes calculs d'optimisation des
perfs, c'est super pixélisé : on ne peut pas lire les noms des boutons ni
les chiffres de l'écran du cockpit » (08/10/2026). L'adaptation en direct
réduisait la résolution du rendu 3D dès le troisième cran (85, 70 puis
60 %). Nouvel ordre : éclairage indirect, brouillard et reflets,
anti-crénelage, halo, cadence verrouillée à 30 i/s, et seulement en
dernier recours le rendu à 85 % — jamais moins sur PC. Sous Vulkan
(Forward+) ce dernier cran passe en FSR 2, qui garde les textes nets. La
PWA garde ses réglages mesurés sur iPad. Chaque changement de cran est
écrit dans le journal de bord du PC (« Vue 3D : réglages graphiques 3/6 —
sans anti-crénelage (saccades) — 48 i/s… »), et le menu Affichage →
Qualité 3D permet toujours d'imposer haute, moyenne ou basse.

**v1.18.5** — retours PC et Web du 08/10/2026 (soir).
- « Dans la vraie vie l'issue de secours part à 90° du tunnel et monte
  direct dehors, c'est pas tout ton cirque » → la galerie de secours est
  refaite : droite, perpendiculaire à la paroi droite de la chambre du
  galet 145, en rampe de 36 % jusqu'à ce que son sol rejoigne la surface
  (le relief n'est qu'à 11 m au-dessus et descend vers la droite : elle
  débouche après ~13 m). Même tube circulaire, même mur de tête percé d'un
  cercle, aire plane devant le portail. L'ancienne galerie de 114 m en
  descente vers un point Google Earth est abandonnée.
- « Dans la PWA on ne peut pas sortir dehors à l'issue de secours, t'as mis
  une merde par terre » → le portail est contrôlé au banc (sortie par la
  galerie, puis à ski jusqu'à Val Claret) et à l'image.
- « Dans la PWA, quand on n'est pas en mode auto la consigne de vitesse est
  à 0 et du coup ça ne part jamais, mets-la à 100 % » → consigne à 100 %
  dès le départ et après chaque demi-tour en gare (hors Défi, où le
  conducteur la règle) ; PRÊT/DÉPART part donc sans toucher à +VITESSE.
- « Dans le programme PC, enlève le bouton DÉPART du pupitre : dans la
  vraie vie on met PRÊT et ça part quand tout est bon, comme pour la PWA »
  → plus de bouton DÉPART ; PRÊT (V) armé, l'autre rame prête (2-4 s),
  portes fermées et aucun verrou de traction (urgence, arrêt électrique,
  veille, panne, consigne à 0) : le départ part tout seul (`_depart_si_pret`,
  le chemin de la touche Z sans la touche). Le bouton PRÊT dit où l'on en
  est (« … autre rame », « ✓✓ départ », « en route »). Z reste le départ
  FORCÉ (Défi : portes ouvertes = départ sauvage). Pilote auto et
  exploitation AUTO gardent leur propre séquence.
- « Quand t'as ouvert les issues de secours il reste deux trucs noirs au
  milieu en lévitation, qui étaient sur les portes avant » → poignée et
  serrure de chaque D jaune étaient des boîtes fusionnées dans la caisse ;
  elles sont maintenant accrochées au panneau d'issue et s'en vont avec lui.
- « Le chasse-neige, les skis le font mais pas les pieds » → les chaussures
  pivotent de 22° comme les skis (pointes rentrées), boucles comprises.
- « Les panneaux avec le nom des pistes, c'est un truc qui flotte dans
  l'air » → le poteau (12 cm, 8 pans) descend 1,2 m sous le sol calculé
  (le sol affiché à 25 m de maille s'en écarte, d'où le panneau en l'air)
  et le disque est cerclé de blanc.
- « En mode skieur dehors on entend quand même l'annonce de fermeture des
  portes alors qu'on est loin » → la sono de la rame s'entend dans cette
  rame, atténuée (−8 dB) sur le quai de la gare où elle est, nulle part
  ailleurs (Web : `Announcements.set_ecoute_skieur` ; PC : les annonces
  suivent le fondu du son de cabine, `set_facteur`).
- « À chaque fois que je skie et que ça passe au travers de la montagne,
  le truc dit que je suis dans le tunnel et arrête le funi » → « dans le
  tunnel » n'est plus « sous la surface » mais à moins de 4,5 m de l'axe
  du tunnel ou de 3 m de la galerie, à pied (jamais à ski).
- « C'est la galère de marcher dans le funi, permets de passer au travers
  des porte-skis orange » → les porte-skis n'ont plus de collision.
- « En sortant de la gare du haut, à la porte de la terrasse, il croit que
  je suis dans le tunnel et arrête le funi » → les 80 m aux deux bouts de la
  ligne (quais, salles, terrasse) ne comptent jamais comme « tunnel ».
- Le seuil de porte de la 1.18.4 (1,18-1,64 m) barrait la PASSERELLE à qui
  longeait une rame arrêtée : réduit à 10 cm (1,38-1,50), la fente restante
  de 20 cm ne laisse plus passer les 28 cm du skieur.
- Galerie de secours, au banc : le terrain naturel traverse forcément le
  tube là où il passe du dessus du toit au dessous du plancher ; un rabot
  seul faisait une falaise en travers de la galerie, un trou seul laissait
  le dernier carreau de 2 m rentrer dans le tube. Désormais : trou dans
  l'emprise du tube depuis 2,5 m avant le point où le relief passe sous le
  toit, et rabot 30 cm sous le plancher au-delà. Banc `bench_secours_3d` :
  sortie en 15 s, à ski jusqu'à Val Claret en 3 min.
- « Pour la PWA, améliore ce joystick en mode skieur : ça fait tourner la
  vue en même temps, c'est le bazar, fais comme ceux qui font des jeux » →
  joystick **flottant** : il apparaît là où le pouce se pose dans la moitié
  gauche de l'écran (plus de zone à viser), poussé à fond il fait courir ;
  tout glissé sur la moitié droite tourne la vue ; un doigt sur un bouton
  ne fait ni l'un ni l'autre.
- « Les modes autos, c'est un bazar intergalactique » → trois automatismes,
  trois noms, partout : **PILOTE AUTO** (PC, `A`, bouton PILOTE : un
  voyage), **EXPLOITATION AUTO** (PC `X`, Web `F3` / bouton EXPLOIT., au
  tableau de bord et dans la barre du skieur : tout le service) et
  **BOUCLE** du skieur (`X`, bouton BOUCLE : il fait la boucle seul). Le
  bouton de la PWA passe de AUTO à EXPLOIT., celui du skieur de AUTO à
  BOUCLE, le pad du PC de AUTO à PILOTE ; l'« Auto-scheduler » du choix des
  pannes s'appelle « Pannes aléatoires ». Tableau dans le README et le manuel.
- Vérifié : les six bancs du skieur (secours, issues, ski, skieur, écoute,
  boucle) verts sur le code final, tests PC 106, captures de contrôle du
  portail, de la face évacuée et du ski.

**v1.18.4** — « dès que je passe en mode skieur ça repasse en exploitation
auto, du coup pendant l'évacuation le funi redémarre et m'écrase ; quand
je change de mode skieur ou pas, tu restes en mode d'avant, exploitation
auto ou pas ». Passer en skieur, ou en sortir, ne touche plus jamais à
l'exploitation automatique (PC et Web) : elle reste comme elle était. Seul
le mode AUTO du skieur (sa boucle) l'enclenche, puisqu'il en a besoin. À
quai, portes fermées hors voyage, elles s'ouvrent pour monter. CONDUIRE
(au poste) l'arrête toujours : on reprend la main.
- « En marchant dans la cabine pendant le trajet je suis retourné au
  poste de conduite, et en repassant en mode skieur à l'arrivée le skieur
  est tout seul au milieu du tunnel » → on se relève du siège DANS la
  voiture de tête, où qu'elle soit rendue (le nœud du siège, fusionné
  avec l'intérieur, n'existait plus : on retombait sur l'ancienne
  position) ; le bouton CONDUIRE se fonde sur la même position du poste.
- « Je déchausse tout le temps, désactive ce truc » → les chutes sont
  éteintes (le critère « roche, pente > 37° » tombait sur toute piste
  raide) ; le code reste, `SkieurJoueur.CHUTES_ACTIVES`.
- « La position schuss : la tête va en arrière au lieu d'en avant » →
  tête et buste vers l'avant (le signe de l'axe était inversé).
- « Je passe quasi partout au travers de la montagne, du coup il croit que
  je suis dedans et m'empêche de chausser » → le relief n'avait de
  collision qu'à 250 m des gares ; il en reçoit maintenant partout où l'on
  marche (carrés de 400 m construits à la demande, comme le tunnel). Et si
  l'on est tout de même sous la surface, CHAUSSER remonte sur la neige au
  lieu de refuser (le refus ne vaut plus que dans un bâtiment ou une rame).
- « Je n'entends aucune musique d'ambiance dans la salle du bas ou la gare
  du haut » → sur le PC, les enregistrements n'étant ni dans le dépôt ni
  dans les paquets (« mets les sons en local avec le programme PC »), ils
  sont rapatriés une fois depuis le serveur de la PWA dans le profil
  (`%APPDATA%\PerceNeigeSimulator\musique\`) — joués en direct la
  première fois, en local ensuite ; `sons/musique/` à côté du programme est
  lu en priorité ; le journal indique la source. (Cloudflare refuse l'agent
  `Python-urllib` : le téléchargement se présente en `PerceNeigeSimulator/x`.)
- « Le funi ne devrait pas pouvoir repartir une fois l'évacuation lancée ;
  là il est reparti, je me suis pris l'autre rame en pleine tête » → tant
  que le skieur est à pied sur la voie (tunnel, galerie), la rame est
  **immobilisée sans limite** : le régulateur tient (`TrainPhysics.
  voie_occupee`, PC `state.voie_occupee`), tout départ est refusé
  (« Skieur sur la voie »), l'exploitation automatique attend (le plafond
  de 45 s ne vaut que sur le quai). Messages « Skieur sur la voie : la
  rame est immobilisée » / « Voie libre ». Et si une rame en marche
  l'atteint quand même, il est percuté et renvoyé en gare — plus
  « embarqué » par la caisse.
- « Coincé entre les deux rails, faudrait pouvoir remonter sur l'escalier
  à côté » → à pied hors des gares (tunnel, galerie, dehors), il se hisse
  sur un rebord jusqu'à 1,25 m (`SkieurJoueur.GRIMPE_MAX`, `grimpe`) : du
  fond de la fosse centrale (70 cm sous la dalle) il enjambe le rail (1,04 m
  au-dessus du fond) et rejoint la dalle puis l'escalier de service. Dans
  une rame et dans les gares, les marches restent à 40 cm. Et une chute
  sans sol sûr connu ramène là où elle a commencé (avant : à l'origine du
  monde, la gare basse).
- « Qu'on ne voie plus les roues depuis l'intérieur de la rame » → le
  plancher n'est qu'à 13 cm du rail : roues (⌀ 60 cm), essieux et boîtes
  dépassaient dans la voiture. Le châssis de chaque bogie est un nœud à
  part (`Bogie1…4`, fusionné seul) ; roues et bogies de la rame où le
  skieur se trouve sont cachés (`Cabin.set_bogies_visibles`), rétablis
  quand il en sort.
- « Rendre le plancher et les cloisons étanches partout dans le wagon pour
  ne pas passer dans une faille spatio-temporelle » → la fente trouvée :
  au droit des portes, le palier s'arrête à 1,20 m de l'axe et le vantail
  fermé est à 1,50 : en s'appuyant sur une porte fermée en tunnel, on
  tombait sous la rame par 30 cm de vide (la largeur du skieur). Des seuils
  en collision (1,18-1,64 m) existent portes fermées
  (`CollisionsJeu.set_seuils`) ; portes ouvertes ils s'effacent (on descend
  sur la passerelle ou le quai). Filet en plus : à bord, passé sous le
  plancher pour toute autre raison, il y est reposé (`main._securite_skieur`).
  Banc `bench_issues_3d.gd` : AUTO enclenché pendant qu'il est sur la voie →
  rame immobile ; fosse entre les rails → il se hisse jusqu'à l'escalier.
  Bancs adaptés : `bench_skieur_3d` demande lui-même le départ (la bascule
  skieur n'enclenche plus l'AUTO) ; `bench_ecoute_3d` rafraîchit la
  transformée du support quand il pose le skieur dans une voiture. Les six
  bancs du skieur sont verts ; tests PC : 106.

**v1.18.3** — retours du quatrième essai sur PC.
- « En mode exploitation auto tu repasses tout seul en mode normal, sinon
  ça fait n'importe quoi » → activer l'exploitation automatique (X, bouton
  AUTO, EXPLOIT. du skieur, montée du skieur) ramène au mode NORMAL (le
  Défi n'a plus de sécurités, le mode Pannes tire des pannes). PC et Web.
- « La première fois qu'on active le skieur sur le PC ça prend plus de
  10 s, on ne sait pas si ça marche, il n'y a pas de message » → le temps
  de préparer le décor (collisions des gares, par tranches sans gel), le
  bouton SKIEUR du PC affiche « décor 45 % (6 s) », le journal note le
  début et « décor 3D prêt en N s » ; dans la vue 3D le message reste
  affiché avec l'avancement. La vue 3D du PC construit deux fois plus par
  image (14 ms au lieu de 7 : le PC dessine à part).

**v1.18.2** — retours du troisième essai sur PC.
- « En haut et en bas de la rame je suis bloqué par les derniers
  porte-skis, je ne peux pas accéder à l'avant ni évacuer » → trois
  causes. (1) La caisse penche avec la pente (16,7° à mi-tunnel) et les
  porte-skis, fixés au plancher, penchent avec elle ; le skieur, lui,
  était vertical dans le monde : son haut, décalé de 50 cm, accrochait le
  haut des porte-skis — sa capsule prend maintenant l'inclinaison de la
  voiture qui le porte. (2) Abordé presque de face, un mur arrêtait net
  (Godot ne glisse pas sous 15° de la normale) : on glisse maintenant le
  long de tout mur. (3) Collisions plus justes : bancs à leur assise (plus
  la lèvre), porte-skis 7 cm plus étroits, bancs d'extrémité raccourcis,
  pupitre et siège enfin à leur place (ils étaient posés 16 m derrière la
  voiture). Le passage reste un slalom : le couloir libre est à droite aux
  paliers pairs, à gauche aux impairs, comme dans la vraie rame.
- « Ton menu d'aide dit que c'est la touche I mais elle est déjà
  attribuée à Inverser le sens » → l'évacuation est sur **U** (issUe de
  secours), partout (aide F1, manuel, README).
- « Rajoute la possibilité d'activer / désactiver le mode auto même en
  mode skieur » → bouton **EXPLOIT.** dans le HUD du skieur (Web :
  l'automate local, aussi F3 ; PC : relayé au PC, comme son bouton AUTO),
  état affiché dans les deux sens.
- Musiques d'ambiance des gares (les fichiers d'un utilisateur) : l'ouverture
  d'orchestre en attente gare du bas, la chanson du Toréador en gare du
  haut, en boucle à bas niveau quand le skieur y est (Web et PC).
  Enregistrements hors du dépôt public : `sons/musique/` (ignoré) sur le
  PC et le NAS, servis à côté de la PWA (`musique/`), chargés à la demande.

**v1.18.1** — correctif de construction : les paquets Linux et macOS de la
1.18.0 ne se construisaient pas (`wave` utilisé sans import dans l'écriture
atomique des WAV — l'application plantait à la synthèse des sons au
premier lancement ; les tests ne synthétisent pas de son). Import ajouté,
synthèse vérifiée.

**v1.18.0** — audit complet (plantages, gels, fluidité, PC multiplateforme,
cohérence), sortie de secours du tunnel jusqu'à la piste, skieur en AUTO.
- Retour d'utilisateur : « fais un audit complet physique, anti crash, freeze,
  adaptabilité, perfo, fonction PC multiplateforme, parallélisme,
  fluidité, fonctionnalité, réalisme… et finis ce qui reste à faire :
  sortie de secours, piste, skieur ».
- **Audit** : trois passes de lecture du code (version Web/3D, application
  PC, cohérence PC ↔ Web et réalisme), par zones. Aucun plantage franc
  trouvé ; les défauts réels, tous corrigés :
  - **Gels et à-coups (3D)** : la physique ne rattrape plus son retard en
    rafale après des images longues (rame à 4×, buzzers décalés) ;
    l'orthophoto du relief est préparée hors du fil principal ; les
    collisions du skieur se construisent par tranches de 7 ms sur
    quelques images au lieu d'une seule (gel d'une à plusieurs secondes
    sur iPad, son coupé), avec « Préparation du décor… » ; les réglettes
    de l'évitement ont deux matériaux prêts (un changement de matériau
    compilait un nuanceur à chaud).
  - **Coût par image (3D)** : l'écran Pro-face de la rame d'en face
    (invisible) n'est plus recomposé 30 fois par seconde ; le tronçon
    libre du câble au culot n'est refait que si la rame a bougé (à quai :
    plus rien) ; le panneau de panne ne se remet en forme que si la panne
    change ; les passagers ne sont repositionnés que si l'inclinaison a
    changé ; plus de chaînes formatées ni de recherches de nœuds à chaque
    image (pupitre, trait du tunnel, skieur).
  - **Commandes** : entrer en skieur en tenant FREIN ou +VITESSE ne les
    laisse plus « tenus » ; dans la vue 3D du PC, J et C passent au PC
    (une bascule locale était écrasée au paquet suivant).
  - **PC, pertes de données** : le programme installé par le Setup
    gardait ses données (journal d'exploitation, réglages, meilleurs
    scores) dans un dossier que le Setup efface à chaque passage ; elles
    vivent maintenant dans le profil (reprise automatique des anciennes).
    La trace d'un crash natif était vidée avant d'être lue : relevée
    d'abord. Les WAV synthétisés sont écrits en entier puis posés (un
    fichier tronqué n'« existait » plus à moitié).
  - **PC, gels** : téléchargement des PDF (F6) hors du fil de
    l'interface ; arrêt du viewer 3D sans attendre jusqu'à 2,5 s ;
    recherche de la fenêtre X11 (Linux) dans le fil de lancement ; plus
    d'appels disque à chaque image pour vérifier que les sons existent.
  - **PC, robustesse** : un mp3 indécodable ne bloque plus PRÊT pour
    toujours ; le journal SQLite n'est plus une exception à chaque tick si
    la base est pleine ou verrouillée ; une exception qui revient à
    chaque image n'est signalée qu'une fois par minute (60 rapports par
    seconde avant) ; la file des rapports est purgée même sans accord
    d'envoi ; un seul viewer 3D lancé à la fois ; les lecteurs audio sont
    arrêtés avant la pose d'une mise à jour ; journaux bornés à 1 Mo.
  - **PC, multiplateforme** : polices de repli sur Linux et macOS (Segoe
    UI → Noto Sans, DejaVu Sans, Helvetica ; Consolas → DejaVu Sans Mono,
    Menlo) ; le spec Windows embarque VERSION et kit.json (sinon mise à
    jour proposée à chaque lancement).
  - **Cohérence** : buzzer de départ en haut à 6,0 s des deux côtés (= le
    clip ; le PC disait 6,5) ; horaires d'exploitation rétablis à toute
    sortie du mode skieur ; constantes mortes de la version Web mises au
    vrai (fermeture des portes 5,3 s, amortissement 0,15).
- **Sortie de secours** (`scripts/sortie_secours.gd`) : « tu peux percer la
  sortie de secours dans le tunnel, et sortir sur la piste ; sur la piste
  la sortie est circulaire comme le tunnel, je t'ai mis sa position ».
  - Le débouché est posé sur le relief du jeu à la position donnée
    (45°26′04,26″ N 6°54′02,60″ E, `audit_physique/sortie_secours.sage`).
    Google Earth y donne 2 655,89 m, le relief IGN du jeu 2 643,5 m : la
    galerie descend donc de la chambre (sol à 2 661 m).
  - La paroi est vraiment percée à la chambre du galet 145 (plus un fond
    sombre). Galerie circulaire de 3 m, sol plat, 8 m perpendiculaires
    puis tout droit vers le portail (114 m), le sol 4,3 m sous le relief
    en rampe de 36 % au plus ; là où le relief ne couvre plus le tube, un
    remblai ; lampes tous les 12 m ; mur de tête en béton percé d'un
    cercle, aire plane devant.
  - Pour y aller : rame arrêtée à la chambre, portes ouvertes (mode Défi
    ou panne) ; de la porte on descend sur la passerelle (les paliers de
    quai des portes ne sont actifs qu'en gare), puis l'ouverture. Dehors,
    la trace n° 1 d'un utilisateur passe à 88 m : on chausse et l'on descend.
- **Skieur en AUTO** (bouton AUTO, touche X ; `scripts/skieur_auto.gd`) :
  « il peut boucler la boucle et remonter ». La boucle entière toute
  seule : place → salle → rame (il attend la rame à quai), trajet, sortie
  par la porte Génépy, à pied jusqu'au départ de la trace n° 4 (au pied
  de la gare), chausser, descente sur la trace, déchausser à Val Claret,
  retour à la gare, et on recommence. La rame l'attend aussi quand il
  descend à l'arrivée. Bloqué trop longtemps : reposé à l'étape suivante.
  En haut, il descend par la porte où il est monté (les porte-skis barrent
  l'allée : on ne traverse pas la voiture).
- **Porte du personnel et escalier de la fosse** (gare basse,
  `scripts/porte_personnel.gd`) : « faut un escalier pour descendre dans
  la fosse dans la gare aval au niveau des portes en haut du quai réservé
  personnel ; au moment où on pousse la porte ça sonne avec le son du
  klaxon puis ça s'arrête ». En haut de chaque quai, la porte du
  garde-corps pivote quand on la pousse et sonne une fois (le klaxon) ;
  derrière, un palier et un escalier descendent au fond de la fosse.
- **Issues de secours de la face** (bouton ÉVACUER, touche U — relayée par
  le PC) : « de part et d'autre de la vitre frontale, les parties jaunes
  cerclées de noir sont des issues de secours et ça s'en va en cas
  d'évacuation. Donc en cas d'arrêt dans le tunnel, rajoute la
  possibilité d'enlever ces parties, de marcher sur l'escalier en partie
  droite du tunnel quand on regarde vers le haut et ensuite de retourner
  en gare à pied ou de sortir par la sortie de secours au milieu ».
  - Les quatre D jaunes (deux par calotte) sont des panneaux à part,
    découpés dans la calotte et dans sa doublure, liseré noir conservé.
  - Dans une rame **arrêtée en tunnel** seulement : les panneaux
    s'effacent (maillages et collisions), on passe par le trou, on descend
    sur la voie, l'escalier de service (à droite en montant) ramène en
    gare ou à la galerie de secours. Les collisions du tunnel, de la voie
    et de l'escalier se construisent au fur et à mesure autour du marcheur
    (zones de ± 80 m) : rien n'est payé tant qu'on ne descend pas.
  - Tant que quelqu'un est à pied dans le tunnel, la rame est retenue ;
    les panneaux sont remis à l'arrêt suivant à quai, portes ouvertes.
- **Ce qu'on entend, selon l'endroit** : « le bruit du souffle dans le
  tunnel ne s'entend qu'en gare du bas sur les quais et dans la salle
  d'attente ; quand on attend en gare du haut on entend strictement le
  même son que celui de la vue machinerie, que tu modules en fonction de
  la distance à la machinerie ; et si on est dehors on entend l'air. Vue
  machinerie ou en gare du haut sur les quais, même si on pilote la rame
  du bas on entend le buzzer du haut ; les buzzers sonnent leurs sons
  respectifs dans les gares du bas et du haut et on les entend si on y
  est, même si ça redémarre au milieu du tunnel ; par contre si on est
  dans la rame, en vue extérieure ou à l'intérieur, on n'entend pas les
  buzzers des gares ».
  - Gare basse : les bouffées d'air et les silences. Gare haute : la
    salle des machines, à −6 dB par doublement de la distance à la
    machinerie au-delà de 4 m, plancher −24 dB
    (`audit_physique/son_gare_haute.sage`). Dehors : le vent. À pied
    dans le tunnel : les bouffées. Dans une rame : la cabine.
  - Buzzers : celui de chaque gare sonne dans sa gare à chaque départ —
    on l'entend des quais, de la salle d'attente, de la vue salle des
    machines, d'une rame à quai — y compris quand la rame repart du
    milieu du tunnel ; jamais d'une rame en tunnel ni dehors. Mêmes
    règles sur le PC (le 4ᵉ champ de `skieur_etat` porte le gain de la
    machinerie).
- **Souffle plus aigu** (`tools_sons_skieur.py`) : « le souffle du vent
  est trop grave, faut monter un peu pour que ça siffle un peu comme un
  fil, plus de grave ». Bruit rose 300-3 000 Hz (au lieu de brun
  150-1 500) et un sifflement de fil, deux bandes étroites qui glissent
  de 1 500 à 1 900 Hz ; le vent de dehors monte aussi (180-2 500 Hz) avec
  un fil qui siffle faiblement.
- **Retours du deuxième essai sur PC** (v1.17.0) :
  - « En vue skieur le mode auto est forcé et se déclenche alors que je
    suis encore dehors, pas le temps d'embarquer » → une rame à quai,
    prête à l'embarquement, n'est plus mise en exploitation automatique à
    l'activation du skieur : elle attend qu'on monte (portes ouvertes au
    besoin) ; l'exploitation s'enclenche quand on est dedans et part 1,5 s
    plus tard. Si la rame est en ligne, l'exploitation tourne pour qu'elle
    vienne. PC et Web.
  - « La séquence reste bloquée à embarquement 6 s… elle devrait se
    poursuivre toute seule » → la rame n'attend pas un skieur resté sur
    le quai plus de 45 s : passé ce délai elle ferme et part. PC et Web.
  - « Un micmac de vues : en skieur je peux changer de vue cockpit,
    externe, machinerie, le son n'est plus cohérent » → sur le PC, O et
    le bouton VUE sont refusés en skieur (message), et le son de la salle
    des machines ne suit plus cette vue fantôme.
  - « En haut les portes de la rame peuvent s'ouvrir après l'arrêt car il
    n'y a pas d'oscillation, en bas il faut attendre » → l'ouverture des
    portes attend la stabilisation de LA rame concernée, plus de
    l'installation entière : en haut (brin court, millimètres) elles
    s'ouvrent 3 s après l'arrêt ; en bas, à la fin du rebond. PC et Web.
  - « Une fois les portes cabine ouvertes, les portes d'accès au quai
    doivent s'ouvrir » → les portes coulissantes de la salle d'attente
    s'ouvrent dès les portes de la rame ouvertes à quai (sur le PC, le
    voyage restait « commencé » jusqu'au demi-tour de l'automate, bien
    après).
  - « Les skis sont cachés sous la neige ; le skieur devrait se mettre en
    schuss ou en chasse-neige ; dans les décors trop vite on devrait
    déchausser et s'exploser, plus qu'à rechausser » → skis posés 10 cm
    au-dessus du sol calculé (les tuiles du relief, maillées autrement,
    les cachaient) ; **postures** : recroquevillé en schuss (bâtons sous
    les bras), jambes écartées et skis en V (22°) en chasse-neige ;
    **chute** contre un mur à plus de 6 m/s ou sur la roche (pente > 37°)
    à plus de 8 m/s : skis déchaussés, 2,5 s à terre, « Chute ! CHAUSSER
    (E) pour rechausser ».
  - « Rajoute les panneaux ronds des bords de piste de la couleur
    adéquate avec Tignes et le nom de la piste, sinon je suis perdu » →
    500 panneaux : un disque de la couleur de la piste sur un poteau, à
    droite en descendant, au départ et tous les 250 m, « TIGNES » et le
    nom en lettres blanches, face au skieur qui descend.
  - « Les néons, les câbles et ce qui est accroché dans le tunnel défilent
    à l'intérieur de la cabine côté gauche en montant » → ils étaient dans
    le gabarit de la caisse (néons à 1,40 m de l'axe, câbles à 1,55 ;
    la caisse fait 1,72 de rayon) : posés sur la paroi (1,68 et 1,84 m).
- **Audit fonctionnel PC ↔ Web** (deuxième passe : pannes, départs,
  exploitation automatique, manuel). Appliqué :
  - **Pannes (Web)** : l'annonce d'une panne stoppante attend l'arrêt
    (plus d'« évacuation » pendant le freinage) ; une panne
    catastrophique enchaîne incident technique à l'arrêt → lumières
    baissées → évacuation → cabine vidée (R rallume). « Défaut porte » et
    « Inondation tunnel » ne stoppent plus la rame (plafond 4 m/s pour
    l'inondation, comme le PC) ; le défaut porte verrouille le départ
    tant que les portes n'ont pas été cyclées. Perte 400 V et tambour
    bloqué coupent vraiment la traction (tambour tenu, la rame ne recule
    pas). Surchauffe et moteur HS déclassent la puissance (0,55 et 2/3,
    valeurs du PC) ; pic de tension (+6 500 daN) et mou (8 000 daN) se
    voient sur la jauge, le mou déclenche l'urgence sous un coup de
    frein, le seuil rouge 35 000 daN aussi (hors Défi). Aiguillage Abt :
    50 s ; les pannes « jusqu'à la fin du voyage » sont levées à
    l'arrivée. Une catastrophe ne se lève plus d'un tap (PANNE, F2,
    LEVER, MODE) : seul NOUVEAU VOYAGE. Pas d'empilement de pannes.
    « PA + radio perdus » bloque les annonces en ligne (PC et Web), pas
    celles de quai.
  - **Départs (Web)** : la consigne n'est plus effacée pendant la
    séquence de départ (la rame part à la consigne affichée dès la fin
    du buzzer) ; PRÊT/DÉPART refuse consigne à 0, urgence engagée ou
    panne catastrophique, avec le message du PC ; confirmation simulée de
    l'autre rame 2–4 s entre la fin de la fermeture et le buzzer, voyant
    PRÊT VÉHICULE allumé au buzzer seulement. FREIN tenu abaisse la
    consigne (0,8/s). Défi : PRÊT/DÉPART portes ouvertes part au buzzer
    seul, portes ouvertes (départ « sauvage » enfin possible).
  - **Survitesse et collisions (Web)** : cascade +10 % urgence, +12 %,
    +20 % parachute 3,6 m/s² dans tous les modes ; collision butoir et
    collision entre rames dans tous les modes (hors Défi : HUD
    « COLLISION — nouveau voyage (R) » et bouton NOUVEAU VOYAGE) ; le
    déraillement reste au Défi.
  - **Exploitation automatique (Web)** : pointe 9–12 h / 14–16 h à
    12 m/s, 10,3 m/s en creuse ; charge de passagers selon l'heure et la
    saison, formule exacte du PC, contrepoids en sens inverse ; l'arrivée
    est laissée à l'enveloppe du régulateur ; sur catastrophe l'AUTO se
    désactive ; journal avec passagers, croisière, pointe.
  - **PC** : touche 4 = « frein de sécurité poulie, verrouillé
    (1,25 m/s²) » (plus de « 5 m/s² ») ; au demi-tour, confort et
    drapeaux du Défi repartent de zéro ; après « Perte 400 V », « Tambour
    bloqué » ou « Aiguillage Abt », le chrono ne court qu'à l'arrêt et
    vaut « reprise du secours » : PRÊT lève la panne, DÉPART repart à
    3 m/s jusqu'à la gare ; le planificateur ne tire plus de panne à
    quai.
  - **Manuel** (FR et EN) : consigne continue à la flèche haut (plus de
    W ni de paliers) ; séquence PC D → PRÊT → 2–4 s → DÉPART, premier
    PRÊT après l'arrivée = demi-tour ; portes sous 0,2 m/s, consigne
    toujours réglable, 15 m/s en Défi, rampe 0,32 m/s² ; charges d'hiver
    et d'été ; l'autre rame s'immobilise là où elle était à la rupture ;
    encadré « Différences avec le PC » (ouverture et inversion
    automatiques à l'arrivée, veille PC seulement) ; 4 = le même frein
    que Maj, verrouillé.
  - Laissé tel quel, à dessein : l'arrêt d'urgence commandé modélisé en
    frein de voie (choix de la v1.15.52), la rame d'en face figée à la
    rupture, l'arrêt anormal en tunnel de la version Web.
- Vérifié :
  - nouveaux bancs `bench_secours_3d.gd` (de la voiture à la piste par la
    galerie, puis à ski jusqu'à Val Claret), `bench_skieur_auto_3d.gd`
    (la boucle bouclée, 22 min), `bench_issues_3d.gd` (ÉVACUER : par le
    trou, sur la voie, 26 m d'escalier ; refusé à quai, issues remises)
    et `bench_ecoute_3d.gd` (12 points : écoute et buzzers selon
    l'endroit) ; `bench_skieur_3d.gd` passe par la porte du personnel et
    l'escalier de la fosse ;
  - `bench_ski_3d.gd` : panneaux nommés, chute contre la façade de Val
    Claret à 9 m/s puis E pour rechausser ; tests PC du skieur adaptés
    (rame à quai qui attend, retenue plafonnée, portes du haut sans
    attendre le contrepoids) ;
  - `bench_pannes_3d.gd` : 13 cas de plus (effets des pannes) ;
    `bench_portes_3d.gd` et `bench_pupitre_3d.gd` suivent la nouvelle
    séquence de départ ;
  - 20 bancs Godot, 104 tests PC ; rendus de la galerie, du portail, des
    issues de secours et de la porte du personnel.

**v1.17.0** — le ski : chausser en haut, descendre les pistes balisées
jusqu'à Val Claret, contre le fantôme des descentes d'un utilisateur (suivi :
SKIEUR.md).
- Retour d'utilisateur : « arrivé en haut, il est capable de skier sur le décor pour
  redescendre ; tu as les trajectoires de pistes sur les plans des pistes ;
  tu me mets de la neige sur la piste » ; « tu as balisé les pistes ? » ;
  « je t'ai mis mes trajectoires GPX, si jamais ça peut t'aider ».
- **L'hiver** (en mode skieur) : la photographie aérienne de l'IGN est
  d'été. Le relief passe sous la neige, sauf la roche des pentes de plus de
  37° environ et les fonds sous 1 800 m.
  - Relief ombré par le soleil des gares, pour lire les pentes.
  - Pistes damées d'un blanc net, hors-piste gris bleuté, grain de neige
    près de l'œil.
  - Horizon clair, skieur éclairé par le soleil (il était à contre-jour).
- **Pistes d'OpenStreetMap** (`tools_pistes.py`) : 248 tracés et 45
  surfaces de piste sur toute l'emprise du relief ; les itinéraires
  hors-piste ne sont ni damés ni balisés.
  - Neige damée sur 30 m de large autour de l'axe des pistes.
  - **5 667 jalons**, un de chaque côté tous les 40 m, de la couleur de la
    piste (verte, bleue, rouge, noire).
  - En haut de l'écran : vitesse et piste sous les skis (« 54 km/h ·
    Double M (rouge) »).
- **Chausser** : bouton CHAUSSER, touche E (aussi sur le PC), dehors sur la
  neige. Refusé dans une gare ou une rame.
- **La glisse**, posée exactement sur le relief affiché :
  - la pesanteur le long de la pente ; les carres absorbent ce qui part en
    travers des skis ;
  - frottement de la neige damée (μ = 0,05), traînée de l'air (moindre en
    schuss) ;
  - virages d'autant plus larges que l'on va vite (6,5 m/s² au plus) ;
  - chasse-neige, pas de patineur (3 m/s sur le plat), montée en canard ;
  - arrêt par les murs des gares.
  - Commandes : Q / D (ou joystick) pour tourner, Z pour pousser, S pour
    le chasse-neige, Maj ou SCHUSS pour le schuss. La caméra se place
    derrière les skis.
- **Le fantôme** (`tools_fantomes.py`) : ses 5 descentes réelles
  du 26 au 28/04/2026, de la gare du glacier à Val Claret, de 4 min 45 à
  10 min 15.
  - Le dépôt n'en garde que les positions lissées, une par seconde, et le
    temps relatif : ni date, ni heure, ni altitude GPS.
  - Les traces qui montent d'abord au glacier partent du point le plus
    proche de la gare après le haut.
  - Le fantôme, un skieur bleu translucide, part quand on s'élance de son
    point de départ. À l'arrivée, à 200 m de la gare de Val Claret :
    « Arrivée : 9 min 04 s — fantôme 7 min 39 s (+85 s) ».
- **La boucle** : en bas, on déchausse, on marche jusqu'à la gare, et
  l'on remonte en funiculaire.
- Vérifié :
  - nouveau banc `bench_ski_3d.gd` : refus dans la rame ; hiver et
    jalons ; descente complète sur la trace n° 4, toujours au sol, 54 km/h
    au plus ; course contre le fantôme ; déchaussé, il marche ;
  - 16 bancs Godot, 104 tests PC ;
  - rendus `shot_ski.gd`.

**v1.16.5** — documentation à jour de tout ce qui est arrivé depuis
septembre : manuel, aide F1, menu Aide, README.
- Retour d'utilisateur : « je pense que tu peux compléter manuel, menu aide, menu F1,
  readme… avec tous les nouveaux ajouts qu'on a faits depuis ».
- **Manuel** (`manuel_perce_neige.pdf`, FR et EN, 54 pages au lieu de
  45) ; il s'arrêtait à la v1.15.34 :
  - nouveautés d'octobre (v1.15.35 à v1.16.5) ;
  - installation Windows (Setup), Linux, macOS et version Web ;
  - tables des touches corrigées et complétées : ↑ / ↓ seuls (W est la
    veille, S ne fait rien), PRÊT, DÉPART, inverser, veille, éclairage du
    tunnel, Retour arrière, Début, F7 / F8, F9, F11, menus Aide et
    Affichage ;
  - nouvelles sections : les vues 3D et le pupitre (chaque bouton, son
    rôle, sa touche), la version Web (boutons à l'écran), le skieur ;
  - FAQ : passer en skieur, pupitre 3D sur PC, taille de la fenêtre, 3D
    qui saccade ; mise à jour et rapports d'incident décrits comme ils
    marchent aujourd'hui ;
  - longueur : 3 474 m, comme le README et le compteur.
- **Aide F1** : F9 (skieur) ; conseils sur le pupitre 3D cliquable et le
  skieur.
- **Correction** : l'aide F1 et le README annonçaient un arrêt d'urgence à
  5 m/s². Le simulateur freine à 1,25 m/s² (arrêt d'urgence commandé) et
  à 3,6 m/s² (parachute, sur survitesse ou rupture du câble) ; 5 m/s²
  n'est que le plafond réglementaire. Le manuel le disait déjà.
- **Menu Aide** : raccourcis (F1), manuel et guide PDF (F6), la vraie
  machine (F3), skieur (F9), nouveautés (journal des versions en ligne),
  puis mise à jour, signalement, à propos (avec le lien de la version
  Web).
- **README** : gares, relief, pupitre, skieur, sons ; commandes du skieur
  et de la version Web. Le README de la version Web (`godot_project/`),
  resté à la v0.1.0, est réécrit.
- **Version Web** : K (skieur) dans la barre d'aide du clavier.
- PC : clé EN MARCHE du pupitre 3D sur arrêt, la MONTÉE est refusée,
  comme dans la PWA.
- Vérifié : 104 tests PC, banc du pupitre, manuel compilé sans erreur.

**v1.16.4** — pupitre : cadres et boîte ARRÊTS comme sur la photo ;
escalier au bout de la terrasse du haut.
- **Pupitre**, d'après la photo envoyée par un utilisateur :
  - « le trait du cerclage s'interrompt pour le titre du box » : le trait
    du haut des cadres PORTES 1 à 6, PORTES 7 à 12 et ÉCLAIRAGE est coupé
    à la largeur du titre ;
  - à gauche, cadre **ARRÊTS** : le gros coup-de-poing au milieu,
    **URGENCE** ; le petit à droite, **ÉLECTRIQUE** ; à gauche d'URGENCE,
    l'emplacement d'un bouton qui n'est pas monté (obturateur gris, qui ne
    s'appuie plus).
  - Les deux libellés sont placés au haut du cadre : vus du siège, les
    champignons les cachaient.
- **Escalier de la terrasse** : « au bout de la terrasse au sud en haut,
  faut un escalier pour rejoindre le sol ».
  - Sur le petit côté de la pointe sud-ouest, là où la neige est la plus
    proche du plancher : 2,85 m dessous, contre 4 à 11 m le long du grand
    côté sud.
  - 16 contremarches de 17,8 cm, giron de 29 cm, 1,4 m de large ; marches
    en caillebotis, limons galvanisés, mains courantes noires ; le
    garde-corps s'ouvre en haut ; la neige est mise à niveau au pied.
- Vérifié :
  - banc du skieur, 14 étapes : il descend l'escalier jusqu'à la neige ;
  - 15 bancs Godot ; rendus du pupitre et de l'escalier.

**v1.16.3** — PC : les boutons du pupitre 3D agissent, et le mode skieur
arrive sur le simulateur PC.
- Retour d'utilisateur : « sur le PC, les boutons marchent mais il ne se passe rien
  ensuite, le bouton éclairage cabine ne marche pas, alors que dans la PWA
  ça fonctionne ; là je fais fermer les portes et rien ne se passe » ;
  « comment je passe en mode skieur sur le PC ? ».
- Cause : sur PC, la rame est pilotée par le simulateur et la vue 3D ne
  fait que l'afficher. La liaison n'allait que du PC vers la 3D : un clic
  sur le pupitre 3D montrait le geste, et le PC n'en savait rien.
- **Retour de la 3D vers le PC** (UDP, port 7778) :
  - chaque bouton du pupitre 3D appuie la touche du PC qui fait la même
    chose, avec les mêmes verrous :
    - PORTES 1 à 6 / 7 à 12 (ouverture, fermeture) → D ;
    - ÉCLAIRAGE CABINE et COMPARTIMENT → C ;
    - KLAXON → K (tenu) ;
    - − VITE / + VITE → flèches (tenues) ;
    - MONTÉE → PRÊT (V), puis DÉPART (Z) ;
    - URGENCE → 4 ; ARRÊT ÉLEC → 3 ;
  - en exploitation AUTO, la rame reste à l'automate, comme au clavier.
- **Mode skieur sur PC** : touche **F9** ou bouton **SKIEUR**, en vue 3D
  (F4).
  - ZQSD / WASD ou flèches pour marcher, Maj pour courir, V pour la 1re /
    3e personne, glisser dans la 3D pour regarder.
  - Le funiculaire passe en exploitation AUTO, 24 h/24, avec la même
    règle que la PWA : il attend le skieur resté en gare et ferme les
    portes dès qu'il est dans la voiture.
  - Hors de la rame, le son de la cabine s'efface ; la 3D joue les
    bouffées d'air du quai et le vent dehors.
  - CONDUIRE (près du poste) : fin du mode skieur et de l'AUTO. F9 ou
    QUITTER : retour à la conduite, l'AUTO continue.
- Vérifié :
  - tests PC : 104, dont le pupitre 3D (éclairage, portes, klaxon,
    vitesse) et le skieur (attente sur le quai, fermeture à bord,
    CONDUIRE) ;
  - vue 3D lancée en mode PC, pilotée par UDP : elle renvoie l'état du
    skieur ;
  - 15 bancs Godot.

**v1.16.2** — en AUTO, les portes se ferment dès que le skieur est dans la
voiture.
- Retour d'utilisateur : « je veux qu'il ferme les portes de la rame une fois qu'il a
  détecté que j'étais à l'intérieur du funi ».
- Monté pendant l'arrêt et passé la ligne des portes, le skieur déclenche
  la séquence de départ 1,5 s plus tard : annonce, fermeture des portes,
  buzzer, départ (environ 30 s en tout).
- Debout dans l'embrasure d'une porte, il compte encore comme « sur le
  quai » : les portes restent ouvertes.
- Déjà à bord à l'arrivée : arrêt habituel de 30 s, le temps de
  descendre.
- Vérifié : banc du skieur, 13 étapes (dont l'embrasure).

**v1.16.1** — le skieur, retours du premier essai : départ manqué, son du
quai, fosse, chute au retour, frites, klaxon.
- **Départ manqué** : « la fermeture auto et le départ ont été déclenchés
  quand j'ai passé les portes du quai, donc j'ai loupé le départ ».
  - Tant que le skieur est entre la salle et la voiture, l'AUTO attend
    (au moins 6 s de plus).
  - Une fois monté, le départ vient 8 s plus tard au plus.
- **Son sur le quai** : « j'entends le son comme si j'étais dedans, alors
  qu'en vrai en bas on n'entend rien, à part des souffles d'air réguliers /
  vent sifflements suivis de silences dus aux surpressions dans le
  tunnel ».
  - Hors de la voiture, le son de la cabine est coupé.
  - En gare, rame en marche : une bouffée d'air toutes les 9 à 18 s, plus
    forte quand la rame va vite, puis le silence.
  - Dehors : un vent léger.
  - Sons synthétisés (`tools_sons_skieur.py`) : aucune prise de son du
    quai.
- **Fosse de Val Claret** : « plus profonde pour que la tête soit sous les
  rails, et un escalier pour remonter au bout ».
  - 1,95 m sous le quai.
  - Escalier de 15 marches côté droit, au bout de la fosse vers la
    cloison, hors de l'axe des butoirs.
  - Poteaux sous les longrines tous les 2,5 m.
- **Chute au retour du poste** : « j'étais au milieu de tout le monde, j'ai
  changé de vue pour aller au poste de pilotage, je suis revenu au skieur
  et je suis tombé sous le tunnel ».
  - Le skieur retrouve sa place dans la voiture, même si elle a roulé
    entre-temps.
  - Les paliers de collision de la voiture ne débordent plus sous la
    caisse.
- **Départ d'en haut** : « en sens descente, le skieur devrait être en haut
  sur la terrasse avec une assiette de frites ». Il y est, à côté d'une
  table, face à son assiette.
- **Klaxon** : « le buzzer à 1:56, tu le récupères à un moment où il n'y a
  pas de bruit de fond et tu t'en sers comme klaxon ».
  - Une seconde du vrai buzzer de la rame (385,6 Hz), prise là où il sonne
    seul, filtrée sur ses harmoniques et bouclée sans raccord
    (`tools_klaxon.py`).
  - Même son sur PC et PWA, au niveau de l'ancien.
- Vérifié :
  - banc du skieur, 12 étapes : AUTO retenu, chute au retour, fosse,
    départ d'en haut ;
  - 15 bancs Godot, 101 tests PC.

**v1.16.0** — le skieur jouable, étape 1 : marcher dans les gares, prendre
le funiculaire, sortir en haut (suivi : SKIEUR.md).
- Retour d'utilisateur : « un skieur capable de monter les escaliers des gares et de
  marcher à l'intérieur sans passer au travers du plancher, des murs, des
  portes ou du wagon, qui peut marcher dans le wagon, voyager dans le
  funiculaire et aller au poste de pilotage ».
- **Bouton SKIEUR** (touche K) : on incarne un skieur, skis à la main.
  - Vue de dos, ou à la 1re personne.
  - Joystick à l'écran ; un doigt glissé ailleurs tourne la vue. Au
    clavier : ZQSD / flèches, Maj pour courir, souris.
  - CONDUIRE près du poste de la rame pilotée ; QUITTER pour revenir à la
    conduite.
  - Le funiculaire tourne en AUTO pendant qu'on marche.
- **Collisions**, construites au premier passage (~170 000 triangles,
  ~0,2 s) :
  - gares : leurs vrais maillages, dont les marches des quais ;
  - rames : collisions simplifiées (parois, paliers, bancs, porte-skis,
    pupitre, seuils de porte), plus un panneau par porte qui suit son
    vantail ;
  - relief : les triangles du bloc, et la pièce fine de 2 m autour des
    gares, sans les bâtiments.
- **Le skieur** monte les marches (40 cm au plus) et glisse le long des
  murs. Dans une voiture, il est emporté avec elle, y compris au
  retournement de la rame en gare. S'il tombe dans un trou, il revient au
  dernier sol sûr.
- **Portes automatiques**, qui s'ouvrent quand on approche :
  - entrée de la gare de Val Claret (les deux baies du milieu) ;
  - baies du mur de tête en haut, vers la terrasse ;
  - **porte de la piste Génépy** : « au bout en bas du quai gauche en
    regardant vers le haut ; tu me montes le terrain jusque-là ». Le mur de
    la salle du quai et le mur sud-est sont percés, un couloir les relie,
    et la neige est remontée au niveau du seuil.
- **Corrections trouvées en marchant** :
  - une paroi de lames de bois courait derrière la façade vitrée de la
    salle d'attente : de l'intérieur, on voyait du bois au lieu des
    vitres ;
  - palier ajouté entre la porte de la cloison et la première marche du
    quai (3 m de vide) ;
  - barre noire en travers des deux ouvertures de la façade de tête,
    retirée.
- Outils :
  - `shot_skieur.gd` : vues du skieur aux endroits clés ;
  - `bench_skieur_3d.gd` : banc à six étapes, de la place de Val Claret à la
    neige de la Génépy.
- À venir (SKIEUR.md) :
  - la neige sur les pistes (OpenStreetMap) et la glisse jusqu'à Val
    Claret ;
  - le fantôme des descentes GPS d'un utilisateur ;
  - la sortie de secours du tunnel.
- Vérifié : 15 bancs Godot, dont le nouveau.

**v1.15.91** — portes de la salle d'attente : le vantail libère tout le
passage.
- Retour d'utilisateur : « c'est un seul vantail qui glisse complètement à gauche pour
  laisser tout le passage, pas que la moitié ; vérifie la vidéo ».
- La v1.15.90 gardait un panneau fixe côté milieu et ne faisait glisser
  que la vitre extérieure. Or, sur la vidéo, les deux vitres sont dans un
  même cadre et partent ensemble.
- Chaque porte est maintenant un seul vantail de toute la baie (2,1 m).
  Il glisse de 2,15 m vers le milieu de la salle, en retrait côté quai,
  derrière le montant et la vitrine.
- Banc du pupitre : passage entièrement libre (course > 2 m), vers le
  milieu, fermé avant le départ.

**v1.15.90** — portes de la salle d'attente de Val Claret : un seul
vantail, qui coulisse vers le milieu.
- Retour d'utilisateur : « les portes de la salle du bas, c'est un seul battant qui
  coulisse vers le milieu de la salle : la porte de droite en regardant
  vers le haut coulisse à gauche, celle du quai gauche à droite », avec la
  vidéo « [FUNI284] Funiculaire Perce-Neige | Tignes (montée) » (chaîne
  Transports câblés, 0:55-0:58).
- Chaque baie garde ses deux panneaux vitrés :
  - le panneau côté milieu est fixe, au nu de la salle ;
  - le vantail côté extérieur, en retrait côté quai, glisse derrière lui
    en ≈ 2 s (1,5 s avant), comme sur la vidéo.
- Avant : deux vantaux par porte qui s'écartaient (supposé).
- L'affichette « PORTES AUTOMATIQUES / AUTOMATIC DOORS » est collée sur le
  vantail mobile de la porte ouest (photo 093500, vidéo) et part avec lui.
- Banc du pupitre : un vantail par porte, chacun vers le milieu, fermé
  avant le départ (`GareAval.course_vantail`). SOURCES.md, ligne 24g.

**v1.15.89** — plus de micro-coupures du son sur iPad ; bancs et paliers
de niveau à quai.
- **« En marche, sur la PWA de l'iPad, le son a des micro-coupures tout le
  temps maintenant »**.
  - Cause : sur l'iPad (Safari), le son est mixé sur le fil principal,
    entre deux images, dans un tampon de 43 ms. Une image plus longue
    vide le tampon et fait un trou.
  - Les versions récentes avaient alourdi chaque image. Mesuré sur la
    PWA réelle (Chromium sur le GPU du NAS, définition iPad, conduite
    d'essai) : 6,46 ms par image en moyenne, contre 5,39 ms en v1.15.78.
  - Deux postes :
    - l'**écran Pro-face** du pupitre, redessiné en entier 30 fois par
      seconde : ~170 appels de dessin à chaque fois ;
    - les **66 pièces du pupitre**, jamais fusionnées : 66 appels par
      image.
  - Correctifs :
    - l'écran est en deux couches. Le fond (cadres, libellés, voyants)
      n'est redessiné que s'il change. Les valeurs (date, heure à la
      seconde, vitesse, distance) se posent par-dessus, jusqu'à 30 fois
      par seconde, en une dizaine d'appels ;
    - les pièces fixes du pupitre sont fusionnées par matériau. Seules
      les commandes (enfoncées, tournées, allumées) et l'écran restent à
      part.
  - En marche : 739 → 579 appels de dessin par image ; 5,28 ms par image
    (p99 8,7 ms au lieu de 10,7).
  - Tampon du son de la PWA porté de 50 à 100 ms
    (`audio/driver/output_latency.web`). Une image lente jusqu'à ~85 ms
    ne coupe plus le son ; le retard ajouté, ~45 ms, est imperceptible.
- **« Tu as incliné les sièges dans le mauvais sens » ; « les bancs sont
  horizontaux lorsque la pente du wagon est celle des gares »** (retour d'utilisateur).
  - Les paliers étaient construits pour la pente moyenne de la ligne
    (26,5 %). À quai, ils penchaient donc de 10°, l'arrière en l'air.
  - Paliers, bancs et porte-skis sont maintenant de niveau quand la
    voiture est à la pente des gares : 8,57 %, moyenne des 4 voitures
    rame arrêtée (`audit_physique/pente_paliers.sage`, écart à quai
    ≤ 0,73°).
  - En pleine ligne (30 %), l'avant est 11,8° plus haut. Les
    contremarches font 12 cm.
- Outils :
  - `shot_bancs.gd` : vues des bancs depuis un palier, caméra de niveau ;
  - `sonde_couts.gd` : appels de dessin, objets et triangles de chaque
    branche de la scène, masquée à tour de rôle.
- Vérifié : 14 bancs Godot ; performance mesurée sur la PWA exportée.

**v1.15.88** — intérieur des voitures d'après les photos : paliers en
caoutchouc, bancs bleus, porte-skis orange.
- Retour d'utilisateur : « un palier au travers de chaque vitre, recouvert d'un matelas
  noir en caoutchouc ; sur chaque palier deux porte-skis orange, décalés
  d'un palier sur deux ; le long des parois courbes sous les fenêtres, un
  banc bleu clair sauf à la porte », puis « affine la forme des
  porte-skis ». Photos FUNI-334 : « L'intérieur », « Les sièges »,
  « Détail d'un couloir ».
  - **Paliers** : tapis de caoutchouc noir alvéolé, trous ronds en
    quinconce au pas de 4 cm.
  - **Bancs** moulés bleu clair contre la paroi, sous chaque hublot :
    assise à 0,45 m, lèvre avant arrondie, jupe en retrait, dossier
    jusqu'au bas du hublot. Aucun au droit des portes : deux bancs pour
    trois cerceaux de chaque côté, en escalier comme les paliers.
  - **Porte-skis** en tube orange cintré (un maillage balayé par
    porte-skis) :
    - deux arceaux en ∩ à coins arrondis, reliés en haut ;
    - pieds à décrochement en baïonnette vers mi-hauteur, embouts gris ;
    - deux par palier, en quinconce d'un palier sur deux.
  - Les rouges « sièges » génériques et les poteaux du milieu du couloir,
    absents des photos, sont retirés. Les passagers assis sont sur les
    bancs ; au droit des portes, ils sont debout ; personne n'est debout
    dans les porte-skis.
- Plan des cerceaux exposé (`TrainBodyBuilder.KINDS`). SOURCES.md, ligne
  24i.
- Vérifié : 14 bancs Godot (dont la rame), 99 tests PC, parité PWA.

**v1.15.87** — relief 3D juste ; bouche du tunnel en gare amont d'après
les photos.
- **« Normalement il est souterrain tout le temps, donc c'est une
  imprécision de carte ? »** — Non : la carte IGN est juste, c'était
  notre relief 3D (audit_physique/tunnel_amont_relief.sage).
  - Selon l'altitude IGN ponctuelle (RGE ALTI), notre tunnel est
    souterrain partout avant la gare amont : 21 m de roche à s = 3 210 m,
    environ 1 m à s = 3 426 m. Le LiDAR 0,5 m concorde à 2-4 m près.
  - Notre grille de 25 m était en moyenne 10,7 m trop basse le long de
    la fin de ligne, jusqu'à 36 m dans les barres rocheuses. La cause :
    demandé directement à 25 m, le service IGN renvoie un relief GROSSIER
    (17 m d'écart quadratique, 51 m au pire). À 5 m l'écart tombe à
    3,5 m, à 2 m à 0,8 m.
  - `tools_relief3d.py` télécharge maintenant à 4 m, par tuiles, et lit
    la valeur à chaque nœud. Écart le long de la fin de ligne : 1,6 m
    (contre 14,4 m). Au pied de la voie : 2 108,3 m au lieu de 2 114,3 m,
    ce qui colle au LiDAR de la gare aval.
- **Bouche du tunnel en gare amont** (« le mur aval de la gare ferme
  l'entrée du tunnel ») :
  - la salle des quais commence maintenant AU PIGNON aval du bâtiment, par
    un mur droit (`station_high_start` 3 478,82, fondu de 0,5 m en haut
    au lieu de 6 m). Le pignon est percé de la bouche ; la queue de la
    rame arrêtée y arrive, comme sur la photo 095520 ;
  - côté quai, d'après les photos du forum (« un petit zoom sur la sortie
    du tunnel ») :
    - mur bleu nuit, ouverture rectangulaire bordée de cornières
      galvanisées, linteau à l'axe + 1,55 m ;
    - gros caisson en saillie jusqu'au plafond, avec **deux miroirs
      convexes** tournés chacun vers un quai (retour d'utilisateur : « ce sont des
      miroirs pour surveiller les deux quais ») ;
    - pilier à gauche, portillons blancs au pied des quais, sens
      interdit à droite.
- **« Enlève le tas de neige côté est du bâtiment »** : le relèvement du
  terrain ne couvre plus que le tunnel, avant le pignon, avec un raccord
  de 4 m. La façade sud-est est dégagée.
- **Gare aval** : la dalle de la place, qui dépassait du terrain corrigé,
  est retirée : la place est le terrain aplani. Les portes coulissantes de
  la salle d'attente se ferment avant le départ et s'ouvrent après
  l'arrivée : banc sur une vraie séquence (fermées 21 s avant la
  traction).
- Vérifié : 14 bancs Godot, 99 tests PC, parité PWA.

**v1.15.86** — le relief ne traverse plus les gares ; gare amont (Grande
Motte) refaite d'après le réel.
- **« Le relief rentre dans le bâtiment et les quais »** : le relief IGN
  maillé à 25 m traversait le hall de Val Claret et la salle des quais.
  Celle-ci n'avait que 0,3 à 0,9 m de terre au-dessus d'elle, et
  dépassait même de 3,4 m plus haut.
  - Autour de chaque gare, une pièce de terrain plus fine (maille de 2 m)
    remplace le bloc. Elle s'y raccorde sans marche sur les mêmes
    triangles, et :
    - retire le terrain dans les bâtiments (masque à 25 cm) ;
    - aplanit la place, l'escalier et l'auvent en bas ;
    - rase le terrain sous la terrasse en haut ;
    - recouvre les quais souterrains d'au moins 1,2 m.
  - Les marches de l'escalier aval sont pleines jusqu'à la place.
- **Gare amont** (« maintenant tu fais pareil pour le haut ») : nouveau
  `GareAmont` (scripts/gare_amont.gd) pour l'extérieur, d'après l'IGN
  (BD TOPO, LiDAR HD, orthophoto), les photos d'un utilisateur, le reportage du
  forum (2017) et Wikimedia Commons (2023) :
  - **hall des quais** de 14 × 44,5 m dans l'axe de la voie, toit
    monopente blanc :
    - côté sud-est : socle béton, tôle nervurée blanche, bande de baies
      bleues ;
    - pignon aval à deux fenêtres bleues ;
  - **façade de tête** (état 2017, seul photographié) :
    - bardage bois en deux registres ;
    - enseignes « TIGNES », « ALT 3032 M », « FUNICULAIRE / Glacier de la
      Grande Motte » ;
    - porte « DESCENTE », mur en pierre, sortie entre deux sens
      interdits, fenêtre bleue d'angle ;
  - **terrasse** sur pilotis au niveau du palier : caillebotis, garde-corps
    noir, tables, transats, porte-skis, parasols ;
  - **restaurant Le Panoramic** (chalet de bois brun, toits gris) et
    annexes bleu nuit ;
  - **gare aval du téléphérique de la Grande Motte**, à 107 m : bardage
    gris, étage vitré, socle en pierre, « TELEPHERIQUE DE LA GRANDE
    MOTTE », « GRANDE MOTTE » ;
  - éclairage « plein jour » propre à ces matériaux (le jeu n'a pas de
    soleil). Un maillage par matériau.
- **Mur de tête du hall**, d'après les photos du 26/04/2026 :
  - lames de bois ;
  - **deux baies vitrées symétriques** sur la terrasse ;
  - **kiosque à écran** (FUNICULAIRE · TP DE GRANDE MOTTE · TSD DE LA
    VANOISE · TSD DES LANCHES) ;
  - bandeau rouge « ALTITUDE EXPERIENCES ... » ;
  - lettres rétroéclairées « DESTINATION / GLACIER » ;
  - plafond sombre à spots, 5 m au-dessus du palier. Il remplace la
    verrière et le mur entièrement vitré du 06/10, que les photos ne
    montrent pas. Le tablier de neige est remplacé par la terrasse.
- Relevé : SOURCES.md, ligne 24h. Signalé, non corrigé : entre s =
  3 260 et 3 440 m, le relief IGN passe jusqu'à 19 m sous le tunnel du jeu.
- Vérifié :
  - `bench_relief_3d` : quais recouverts en bas et en haut, couverture
    minimale 1,16 m ; terrain retiré dans les deux halls ;
  - 14 bancs Godot, 99 tests PC, parité PWA ;
  - rendus Vulkan et Compatibility.

**v1.15.85** — gare aval (Val Claret) refaite d'après le réel.
- « Refais complètement le design extérieur de la gare aval, à l'aide des
  vidéos, des photos, du forum, de Google Earth… et modélise la salle
  d'attente et les portes coulissantes vers le quai » :
  - nouveau `GareAval` (scripts/gare_aval.gd), qui remplace le hall en béton
    générique et sa cage d'escalier vers la surface ;
  - état d'après le réaménagement de 2018 (ICM Architectures), relevé sur
    l'IGN (BD TOPO, LiDAR HD, orthophoto 2024), les photos d'un utilisateur du
    26/04/2026 et celles de l'architecte.
- **Extérieur** :
  - bâtiment semi-enterré à toit en herbe, emprise et hauteur IGN ;
  - façade en lames de bois « DESTINATION GLACIER », avec le bandeau rouge
    « ECOLES DE SKI / ALTITUDE EXPERIENCES... / SORTIE » ;
  - auvent sur deux poteaux, escalier métallique depuis la place, avec
    garde-corps galvanisés en 5 files ;
  - **arches** (retour d'utilisateur : « rondes, pas ovales, un grand diamètre devant et
    un plus petit derrière, alignées côté droit en regardant dans le sens
    de la montée ») :
    - la rouge et 3 en lamellé-collé, en **cercles** de rayon 7,76 m
      (LiDAR : sommet à 2119,75 m, 12,8 m entre les pieds) ;
    - 3 plus petites derrière (rayon 6,2 m) ;
    - toutes tangentes à la même ligne côté droit, reliées par des pannes
      noires.
- **Salle d'attente** : plafond « origami » à facettes et LED, colonnes en
  bois avec anneau lumineux, suspensions en étoile, murs en lames de bois,
  sol bleu nuit, bancs, porte-skis, 3 écrans, comptoir, quelques skieurs.
- **Cloison vers le quai** (photos 093457 à 093500) :
  - menuiseries bleu marine ;
  - **2 portes coulissantes automatiques à 2 vantaux**, au pied de chaque
    quai. Elles s'ouvrent pendant l'embarquement en gare aval et se
    referment au départ ;
  - vitrine centrale face à la fosse, enrouleur incendie rouge, bandeau
    « ALTITUDE EXPERIENCES... » et vitrage haut ;
  - **panneau des départs vivant** : date et heure locales, FR / EN en
    alternance, prochain départ ;
  - balustrade courbe en lames de bois, affichette « PORTES
    AUTOMATIQUES… », « 2 » sur le montant droit.
- Fusionnée par matériau : 548 objets → 53 appels de dessin ; éclairée sur
  la PWA comme les autres gares.
- Vérifié :
  - `bench_pupitre_3d` : 4 vantaux, ouverts à l'embarquement puis fermés
    au départ ; panneau renseigné ;
  - 14 bancs Godot, 99 tests PC, parité PWA ;
  - rendus Vulkan et Compatibility.

**v1.15.84** — l'écran du pupitre et l'horloge de la cabine à l'heure
locale de l'appareil.
- « Affiche la vraie date et heure que tu récupères du PC, de l'iPad ou
  du téléphone, au lieu d'un truc figé » : dans le navigateur, l'heure
  « système » de Godot est en UTC, d'où 2 h de retard en été.
  - `PNConstants.heure_locale()` lit le décalage du fuseau dans le
    navigateur, relu chaque minute pour suivre le passage à l'heure
    d'hiver ; sur PC, c'est l'heure locale du système.
  - L'écran Pro-face affiche la date et l'heure à la seconde ; la
    tablette-horloge du montant gauche suit aussi.

**v1.15.83** — plus aucune silhouette jaune sur les rames.
- « Enlève complètement cette silhouette jaune partout, ça laisse des
  traces » : la silhouette des rames est supprimée en vue extérieure. Le
  tunnel reste visible à travers le relief grâce à son trait ambre.
- Vérifié : `bench_relief_3d` (aucun recouvrement sur les rames), 14 bancs
  Godot, 99 tests PC, parité PWA.

**v1.15.82** — rames vues à travers le relief seulement là où il les
cache ; écran du pupitre agrandi et fluide.
- **« En vue externe, la rame est devenue toute jaune »** : la silhouette
  jaune était dessinée par-dessus toute la coque, même à découvert.
  - Elle compare maintenant sa profondeur à celle de la scène, en Vulkan
    comme en Compatibility.
  - Elle n'apparaît que sur les parties cachées par le relief ; à
    découvert, la rame garde ses couleurs.
- **Écran Pro-face** (« agrandis-le pour qu'il prenne quasi tout l'espace
  noir, et augmente la fréquence de rafraîchissement ») :
  - dalle de 0,272 × 0,161 m au lieu de 0,17 × 0,10, au rapport de
    l'écran ;
  - rendu à deux fois sa résolution, pour rester net ;
  - rafraîchi 30 fois par seconde au lieu de 4.
- Vérifié : 14 bancs Godot, 99 tests PC, parité PWA ; rendus Vulkan et
  Compatibility.

**v1.15.81** — inversion en gare silencieuse ; vue extérieure sans zone
marron ; gares éclairées sur la PWA ; titres du pupitre dans la plaque.
- **Inversion du sens** (« quand j'inverse en gare après un trajet normal,
  j'ai l'annonce anormale ») : l'annonce « retour en gare » ne part plus
  qu'en plein tunnel. Comme sur le PC, le demi-tour à quai est silencieux
  et coupe l'annonce en cours.
- **Vue extérieure** (« la zone marron qui entoure le trajet, c'est moche ;
  on ne voit pas les sommets à côté et au-dessus ») :
  - le relief redevient **opaque** partout : les sommets se voient ;
  - c'est le tunnel qui se dessine à travers la montagne. Le trait ambre
    a deux passes : plein à découvert, 45 % à travers le relief. Il est
    interrompu à la place des rames et fin, même de près ;
  - **les deux rames se voient à travers le relief**, en silhouette
    jaune translucide ;
  - caméra toujours libre sous la voie ; sous la montagne, le vide est
    gris roche.
- **« Il fait toujours nuit dans la gare du haut »** (PWA) :
  - le ciel du rendu Compatibility sortait NOIR, à travers la verrière et
    les baies. Un ciel procédural le remplace partout sur la PWA ;
    l'ambiante reste à son niveau d'avant, donc le tunnel ne change pas ;
  - les néons des gares sont 2,5 fois plus forts sur le web.
    L'intérieur de la cabine passe sur sa propre couche de rendu, que ces
    néons n'éclairent pas : le pupitre n'est plus surexposé ;
  - mesures sans phares : hall du haut 36 → 67, gare du bas 75 ;
    pupitre 118.
- **Pupitre** : titres PORTES 1 à 6, PORTES 7 à 12 et ÉCLAIRAGE
  redescendus dans la plaque (« ils sont dehors »). Les rangées sont
  resserrées et la plaque gagne 5 mm.
- **PWA** : le numéro de version s'affiche dans le titre en haut à gauche,
  pour savoir quelle version tourne.
- Vérifié :
  - `bench_pupitre_3d` : inversion à quai silencieuse, annoncée en
    tunnel ;
  - `bench_relief_3d` : trait « rayons X », silhouettes des deux rames ;
  - 14 bancs Godot, 99 tests PC, parité PWA ;
  - rendus Vulkan et Compatibility.

**v1.15.80** — vue extérieure en « rayons X » ; pupitre couché et
complet ; instruments dans la colonne de droite ; gares éclairées sur la
PWA.
- **Vue extérieure** (« au lieu d'un éclaté, diminue l'opacité du sol
  autour du tunnel pour le voir au travers de la montagne et en entier ;
  et je n'arrive plus à passer sous la voie ») :
  - l'écorché est remplacé par un **couloir translucide**. Le sol est à
    25 % d'opacité jusqu'à 120 m de l'axe du tunnel, en plan, et
    redevient opaque à 450 m ;
  - deux passes : opaque hors du couloir, translucide et sans profondeur
    dedans. Le tunnel, les rames et les gares se voient à travers ;
  - le **tunnel entier** est tracé d'un trait ambre, d'un bout à l'autre.
    Sa largeur est constante à l'écran ; il s'efface près de la caméra,
    où l'on voit le vrai tube ;
  - **la caméra passe sous la voie** (site jusqu'à −1,2 rad) et sous la
    montagne :
    - le dessous du relief s'affiche assombri ;
    - sous l'horizon, le « ciel » prend la couleur de la roche ;
    - les flancs du bloc de relief ne se voient plus de l'intérieur ;
  - PWA : le ciel physique sortait noir en rendu Compatibility. En vue
    extérieure, un ciel procédural (dégradé bleu, roche sous l'horizon)
    le remplace.
- **Pupitre** :
  - « trop étiré en hauteur, abaisse la limite haute » : face couchée à
    28° (au lieu de perpendiculaire au regard), plus basse, recentrée.
    Proportions proches du vrai, voie dégagée ;
  - **PORTES 1 à 6 = côté gauche en regardant vers le haut, 7 à 12 =
    côté droit** :
    - chaque groupe n'ouvre et ne ferme que son côté, dans les deux sens
      de marche ;
    - le dernier côté fermé lance la vraie séquence (annonce, buzzer,
      clip) ;
    - l'arrivée en gare et le bouton PORTES ouvrent les deux ;
  - **coups-de-poing** : le gros à gauche = URGENCE, le petit à droite =
    ARRÊT ÉLEC. Ils restent enfoncés tant que l'arrêt dure, et un nouvel
    appui les relâche ;
  - **arrêt électrique** dans la PWA (port de `electric_stop` du PC) :
    consigne ramenée à 0 sur la rampe régénérative de 0,45 m/s² (de
    12 m/s : arrêt doux en 27 s, sans frein de voie), départ refusé tant
    qu'il est engagé.
- **Interface PWA** (« la planche de commande est masquée par le bandeau
  du bas ; déplace-le à droite, vire ÉTATS ») :
  - les instruments passent dans la colonne de droite, sous la salle des
    machines : vitesse + E-STOP + puissance, tension câble, consigne,
    profil de ligne ;
  - le panneau ÉTATS est supprimé ;
  - le profil ne dépasse plus 0,65 × sa largeur (« trop vertical, trop
    déformé » sur iPad) ;
  - sur un écran de 900 de haut, tout est réduit d'un même facteur ;
  - PORTES et PRÊT/DÉPART descendent dans la colonne de gauche : au
    centre, ils masquaient l'écran du pupitre.
- **Gares dans le noir sur la PWA** (iPad, phares éteints) : le rendu
  Compatibility n'a ni éclairage indirect ni plus de 8 lampes par objet.
  - Les matériaux des gares reçoivent une luminosité propre (0,4 × leur
    couleur), qui n'éclaire pas la cabine.
  - Les néons des quais et du hall sont doublés.
  - Une lumière ambiante plus forte s'applique quand la caméra cabine est
    en gare.
  - Hall du haut : luminosité moyenne 36 → 56 ; gare du bas : 68.
- Vérifié :
  - `bench_pupitre_3d` : portes par côté, rame montante et descendante ;
    coups-de-poing ; arrêt électrique en ligne ; départ refusé ;
  - `bench_relief_3d` : sol translucide à l'aplomb du tunnel de bout en
    bout, opaque à 2 km ; trait du tunnel complet ; caméra sous la voie ;
  - 14 bancs Godot, 99 tests PC, parité PWA ;
  - rendus Vulkan et Compatibility, en 4:3 et 16:9.

**v1.15.79** — vue extérieure refondue en écorché de la montagne ; pupitre
redressé face au regard, commandes actionnables.
- **Vue extérieure** (« 3 m après le départ du bas, ça passe à la vue
  panoramique du haut, statique, en lévitation totale ; faut tout
  refondre ») :
  - la cause : le relief n'était affiché que si la caméra était
    au-dessus de la surface. En orbite rapprochée, elle est presque
    toujours sous la montagne ; il ne restait alors que la photo
    panoramique de la gare du haut, posée à 10 km ;
  - le relief est maintenant **toujours** affiché, et **jusqu'à
    l'horizon** :
    - bloc IGN détaillé (25 m) ;
    - anneau lointain de 44 × 44 km à 200 m (Terrain Tiles, orthophoto
      IGN, rotondité de la Terre), avec une brume de distance ;
    - plus aucune photo panoramique en vue extérieure ; le ciel reste
      bleu et allumé, même tunnel éteint ;
  - **écorché** : du côté de la caméra, la montagne est ouverte dans un
    demi-disque centré sur la rame, jusqu'au niveau du tunnel :
    - le fond suit le profil de la voie, juste sous le tube ;
    - les parois montrent la roche à strates, l'épaisseur de montagne
      au-dessus du tunnel jusqu'au liseré clair de la surface, et l'entrée
      du tunnel dans la roche, un trou bordé de béton ;
    - l'entaille a juste la taille qu'il faut pour que la visée
      caméra → rame ne traverse jamais la montagne : elle grandit tout de
      suite et rapetisse en douceur ;
    - la caméra ne descend jamais sous son fond ; en très grand recul,
      elle reste au-dessus du relief ;
  - le tracé orange en surface est posé sur les triangles du relief
    (il flottait 8 m au-dessus).
- **Pupitre** :
  - « incline ce panneau perpendiculaire à la ligne du regard » : la face
    est tournée vers l'œil du conducteur (≈ 62°) ;
  - « descends-le sur le truc blanc, ça masque la vue de la voie » : elle
    est posée devant le tube, plus bas. La voie reste dégagée ;
  - « faudrait pouvoir appuyer sur ces boutons » : au clic ou au doigt,
    en vue cabine. Les boutons de l'écran passent avant :
    - OUVERTURE et FERMETURE commandent les portes ;
    - **MONTÉE** (le bouton noir, réponse d'un utilisateur) lance le départ ; le
      voyant **PRÊT** s'allume alors, et ce n'est plus un bouton ;
    - **−VITE / +VITE** : sélecteur à rappel, vertical au repos ; tenu à
      gauche ou à droite, il baisse ou monte la consigne de vitesse ;
    - **EN MARCHE** : commutateur général à clé. Sur arrêt, le pupitre
      s'éteint et le départ est refusé ; il est impossible de le couper
      rame en marche ;
    - KLAXON sonne tant qu'on le tient (même son que le PC) ;
    - CABINE et COMPARTIMENT allument ou éteignent la cabine ;
    - un appui sur l'écran change de page ;
  - **coups-de-poing rouges** à gauche de l'écran, d'après la photo
    095119 : plaque grise, un poussoir clair et deux coups-de-poing dans
    un cadre, une clé à étiquette rouge. Les anciens, sur le tube, sont
    supprimés. Leur fonction n'est pas encore connue : ils s'enfoncent
    seulement ;
  - embarqué dans le PC, le pupitre ne fait que le geste, car le PC
    pilote la rame.
- Vérifié :
  - nouveaux bancs `bench_pupitre_3d` (face à 0,0° du regard ; 16
    commandes et l'écran trouvés au clic là où on les voit ; actions) et
    `bench_relief_3d` (6 positions × 5 cadrages : visée toujours dégagée,
    relief affiché, fond sous le tube) ;
  - 14 bancs Godot, 99 tests PC, parité PWA ;
  - rendus Vulkan et Compatibility (web).

**v1.15.78** — pupitre de conduite reproduit d'après les photos, écran
Pro-face vivant.
- **« Le poste de conduite avec les commandes, les boutons et l'écran
  fidèles »** : le pupitre de la cabine 3D (PWA et vue 3D du PC) est
  refait d'après les photos d'un utilisateur du 26/04/2026 (094300, 094305,
  094308, 094402) et la vidéo de descente de 2013.
  - Caisson gris sur le tube transversal. À gauche, l'écran tactile
    Pro-face sur son cadre noir ; à droite, la plaque à boutons disposée
    comme sur la photo :
    - PORTES 1 à 6 et PORTES 7 à 12, chacune avec OUVERTURE et FERMETURE ;
    - PRÊT, un bouton noir, un sélecteur, un commutateur à clé ;
    - KLAXON, et le groupe ÉCLAIRAGE : sélecteur CABINE 0/1, COMPARTIMENT,
      SECOURS.
  - Les libellés du bouton noir, du sélecteur et du commutateur à clé de
    la deuxième rangée sont illisibles sur les photos. Ils sont laissés
    sans texte plutôt qu'inventés.
  - Voyants et commandes suivent l'état réel de la rame :
    - FERMETURE vert, portes fermées ; OUVERTURE blanc, portes ouvertes ;
    - PRÊT vert, rame prête ;
    - COMPARTIMENT allumé avec l'éclairage de la cabine, et le sélecteur
      CABINE sur 0 ou 1 ;
    - SECOURS toujours allumé ;
    - KLAXON enfoncé pendant le klaxon (PC).
  - **L'écran est vivant**, rafraîchi 4 fois par seconde, dessiné seulement
    en vue cabine :
    - en-tête : date et heure réelles, voyants ARRÊT FREIN DE SERVICE,
      ARRÊT ÉLEC. et Alarmes ;
    - en marche, la page « CONDUITE VÉHICULE n » : PRÊT MOTRICE, PRÊT
      VÉHICULE n, TEST EN COURS, MARCHE, AUTORISATION OUVERTURE PORTES,
      PUPITRE AVANT ; FREIN DE VOIE LEVÉ, RALENTISSEUR LEVÉ, PORTES
      FERMÉES, PORTES SECOURS FERMÉES, VITESSE RÉDUITE ;
    - à l'arrêt en gare, la page « VOITURE AVAL », avec les six portes de
      la voiture (vert fermées, rouge ouvertes) ;
    - en bas : VITESSE VÉHICULE au centième, DISTANCE, et DÉFAUTS (rouge
      en cas de panne).
  - Le PC transmet maintenant à la 3D le klaxon, l'arrêt électrique, l'état
    « prêt » des deux rames et les freins, pour l'écran et les voyants.
- Vérifié : 99 tests PC, 12 bancs PWA, parité PC/PWA OK, rendus Vulkan et
  web.

**v1.15.77** — relief 3D réel du massif en vue extérieure, graphismes plus
économes.
- **« Prolonger le paysage 3D jusqu'au tunnel et jusqu'en bas, jusqu'au lac
  de Tignes, et dans le rayon autour »** (vue extérieure de la PWA) :
  - le massif réel est modélisé en 3D, sur 8,6 × 10,2 km, du sommet de la
    Grande Motte au lac du Chevril. Le relief vient de l'IGN (RGE ALTI),
    la texture de l'orthophotographie IGN (`tools_relief3d.py`) ;
  - lacs, villages et sommets portent leur nom (OpenStreetMap) ;
  - le tracé du tunnel est dessiné en surface (ruban orange) ;
  - autour de la rame, la montagne s'ouvre comme une maquette découpée. Le
    puits grandit avec le recul de la caméra : on y voit la rame dans son
    tube, et le tunnel à sa vraie profondeur ;
  - la caméra extérieure recule jusqu'à 6 km, et le brouillard du tunnel
    s'efface avec le recul. Au-delà de 10 km, le panorama des montagnes
    lointaines prend le relais ;
  - en orbite rapprochée, la caméra est sous la montagne : la vue
    habituelle du tunnel est inchangée.
- **Optimisation selon la machine** (« un beau truc qui ne consomme pas
  énormément de ressources ») :
  - 3D : le relief est construit en tâche de fond. Sur PC, il est préparé
    dans un fil parallèle ; dans la PWA (sans fils), par tranches de 3 ms
    par image. Il ne coûte plus que 8 ms au démarrage, contre 216.
  - Sa finesse suit la machine détectée : maille de 25 m et orthophoto de
    2 048 px pour une bonne carte graphique ; maille de 50 m (quatre fois
    moins de triangles) et 1 024 px sur iPad, carte intégrée modeste ou
    rendu logiciel. Le panorama de la gare amont passe aussi à
    demi-résolution sur ces machines (25 → 6 Mo de mémoire graphique).
  - Version autonome : quand la fenêtre est réduite, la 3D tombe à
    5 images/s ; en arrière-plan, à 20. Le réglage automatique de qualité
    suspend alors ses mesures, pour ne pas baisser la qualité à tort.
  - PC, vue en coupe : le décor (crêtes, massif, neige, glacier, tunnel,
    gare aval, bornes) est rendu une fois dans une image en cache, avec
    30 % de marge autour de la vue. Il n'est refait que quand la caméra en
    sort, environ toutes les 20 s à 12 m/s. Le ciel a aussi son image en
    cache. Temps de dessin par image : 12,4 → 6,2 ms au zoom normal,
    13,5 → 7,1 ms au zoom large. L'image est identique.
- Corrigé : la fenêtre « Signaler un problème » du PC plantait à
  l'ouverture (`QCheckBox` non importé).
- Vérifié : 99 tests PC, 12 bancs PWA, parité PC/PWA OK, rendus Vulkan et
  web aux deux finesses.

**v1.15.76** — roues de la machinerie lisibles à toute vitesse, pylône du
téléphérique mesuré sur photo.
- **« Les roues ne tournent pas à la bonne vitesse en fonction de la
  vitesse, et pas dans le bon sens »** (vue en coupe du PC) : c'était un
  effet stroboscopique. À 12 m/s, une roue de 4,16 m tourne de 11 à 17°
  entre deux images de la vue. Ses 12 ouvertures sont espacées de 30° :
  dès que le pas dépasse 15°, l'œil les voit tourner lentement à
  l'envers. Corrections :
  - chaque roue porte un repère rouge unique ;
  - quand elle tourne de plus de 6° entre deux images, les ouvertures se
    fondent en un voile et le repère laisse une traînée ;
  - les deux brins de la voie sont dessinés et défilent en sens
    contraires. Le brin de la rame 1 entre au sommet de la roue aval ;
    celui de la rame 2 passe au-dessus d'elle sur ses galets et rejoint la
    roue amont. Le brin de la rame qui monte entre toujours dans la gare.
- **Pylône du téléphérique** : le reportage remontees-mecaniques
  confirme que le survol de 152 m est « sur la partie située en aval du
  pylône », sans donner la hauteur du pylône.
  - Mesuré sur une de ses photos, où une cabine passe juste à côté
    (caisse ≈ 3 m), le pylône fait environ 30 m, et non 61.
  - Avec le survol de 152 m, la tension des porteurs est d'environ 52 t
    (porteur de 13 kg/m, estimé). La pente du câble à vide atteint 45 %.
  - Cabine pleine au ras du pylône, la pente monte à 57-62 % : c'est le
    « 55 % » de la fiche (`audit_physique/telepherique.sage`).
  - La tête du pylône est dessinée en longue poutre inclinée, comme sur la
    photo.
- Vérifié : 99 tests PC.

**v1.15.75** — téléphérique de la Grande Motte, axes lisibles, roues
animées ; salle des machines : phares et tunnel qui s'allument à
l'approche.
- **Vue salle des machines (PWA) : « je ne vois plus rien »**. Sa caméra
  par défaut se retrouvait enfermée dans les marches et le palier ajoutés
  au hall en 1.15.67. Ils comptent maintenant comme des obstacles.
- **« De la machinerie, j'attendais la rame qui arrive, quelle qu'elle
  soit, et je voyais le faisceau des phares éclairer progressivement les
  parois du tunnel »** : la rame d'en face a désormais ses phares. Ils
  suivent le même interrupteur (touche H) et éclairent le tunnel en
  approchant.
- **« Le tunnel vu de la machinerie, s'il est allumé, ne s'allume que
  progressivement à l'approche de la rame »** : les néons ne s'allument
  que dans une zone de 300 m autour des rames, tube après tube, à mesure
  qu'elles avancent. Avant, tous les tubes restaient allumés de bout en
  bout. En web, en vue salle des machines, l'éclairage suit la rame qui
  approche de la gare, pilotée ou non.
- **« On n'arrive pas à comprendre la légende et les axes entre la
  distance parcourue et l'altitude »** (vue en coupe du PC) :
  - les altitudes passent dans une bande d'axe à gauche (« ALTITUDE ») ;
  - la distance parcourue est donnée par des bornes kilométriques jaunes
    posées sur la voie, au compteur du pupitre : « km 0 » au départ de
    Val Claret, « km 3,474 » à l'arrivée ;
  - une légende rappelle les deux.
- **« Animer de manière réaliste les roues en haut de la machinerie, en
  transposant le schéma fonctionnel »** : sous la gare amont, la salle des
  machines montre les deux roues alignées le long de la voie, jante rouge
  et voile jaune à douze ouvertures. Elles tournent à la vitesse de la
  poulie en sens contraires, avec le câble en huit et des repères qui
  défilent sur le brin.
- **« Le haut de la gare supérieure est à l'extérieur »** : la correction
  de +10 m du relief et la couverture forcée autour de la gare amont sont
  retirées. Le terrain IGN y est à 3 028 m pour un rail à 3 032 m, et le
  hall et la verrière sortent du glacier.
- **Téléphérique de la Grande Motte, « qui part dans la foulée du funi »**
  (bicâble à va-et-vient Von Roll 1975, 115 + 1 places, fiche
  remontees-mecaniques.net) :
  - la coupe suit maintenant sa ligne (OpenStreetMap), puis le sommet ;
  - gare aval à 3 034 m contre la sortie du funiculaire, gare amont à
    3 456 m sur l'arête, un pylône en treillis ;
  - porteurs en chaînette (cosh) et deux cabines qui se croisent (5 min de
    trajet, 1 min en gare) ;
  - la hauteur du pylône et la tension ne sont pas publiées. Elles sont
    déduites des deux chiffres de la fiche (survol maximal 152 m, pente
    maximale 55 %) sur le relief IGN : pylône d'environ 61 m, tension
    d'environ 37 t pour un porteur de 50 mm. La longueur développée
    calculée est de 1 721 m pour 1 696 m annoncés
    (`audit_physique/telepherique.sage`).
- Vérifié : 99 tests PC, 12 bancs PWA, parité PC/PWA OK, rendus Vulkan et
  web.

**v1.15.74** — rames de la vue en coupe affinées, relief IGN, vitesse au
centième.
- **« Deux chiffres après la virgule dans l'affichage digital de la
  vitesse »** : le cadran du pupitre affiche 10,37 m/s au lieu de 10,4,
  sur PC et dans la PWA.
- **« Tu peux vraiment affiner le design des rames dans la vue en
  coupe »** : rames redessinées d'après le modèle 3D. Caisse gris argent
  avec reflet de toit et joints entre les baies, bande de bas de caisse,
  nez jaunes à pare-brise ovale, hublots ovales à cadre sombre, trois
  portes vitrées par voiture, soufflet d'intercirculation, culot d'attache
  du câble, bogies cachés derrière le tube comme en vrai. On voit les
  passagers (habits, visages, bonnets) derrière les vitres selon la
  charge. La rame fait au moins 160 px de long à l'écran.
- **« C'est bizarre que dans la partie supérieure le relief au-dessus du
  tunnel soit si plat et si près »** : c'est bien réel. Vérifié sur le
  relief au mètre de l'IGN (RGE ALTI), il y a 150 à 190 m de roche
  au-dessus de la voie entre 870 et 1 750 m, mais seulement 17 à 70 m sur
  le dernier tiers. Le haut de la ligne passe sous la pente régulière du
  glacier, presque parallèle à la voie, et la gare amont débouche à son
  niveau (3 028 m). Vers 2 105 m il ne reste qu'une vingtaine de mètres :
  c'est là qu'est la sortie de secours.
- La coupe utilise maintenant le relief IGN RGE ALTI (service
  d'altimétrie de la Géoplateforme). Les tuiles SRTM/EU-DEM étaient
  lissées de ~10 m en moyenne, jusqu'à 59 m par endroits. L'épaisseur de
  roche au-dessus de la rame s'affiche en haut à droite de la vue.
- Vérifié : 99 tests PC.

**v1.15.73** — calage sur la vidéo de descente, tunnel débouché sous la gare
amont.
- **« Entre les galets 213 et 214 tu as mis un truc qui ferme le tunnel »**
  : c'était le dôme du panorama, une sphère de 400 m de rayon autour de la
  gare amont. Le tunnel qui descend la traverse justement là, et elle
  formait un disque en travers du tube. Le dôme est maintenant ouvert au
  passage du tunnel. En vue cabine, il n'est affiché qu'à moins de 450 m
  de la gare.
- **Calage sur la descente en cabine** (vidéo « Transports câblés » de
  2013, 12 m/s), demandé par un utilisateur
  (`tools_calage_descente.py`, `audit_physique/calage_descente.sage`) :
  - **néons** : en croisière, un néon allumé passe toutes les 1,630 s, à
    0,026 s près sur 56 intervalles. Ils sont donc allumés tous les 20 m :
    un tube tous les 10 m, un sur deux allumé, au lieu de 12 m (PWA, vue
    cabine et vue en coupe du PC) ;
  - **accélération au départ** : 0,296 m/s², mesurée sur le resserrement
    des néons de 6 à 11,7 m/s. Le simulateur utilise 0,30 : confirmé ;
  - **section carrée sous la gare amont** : avec ce départ, la cabine entre
    dans le tube rond 34 à 42 m sous son point de départ. Le tube rond
    s'arrête donc vers 3 443 m, et un caisson carré d'une trentaine de
    mètres le relie à la salle de gare (avant, le tube allait jusqu'à la
    salle) ;
  - **approche du bas**, lue sur l'écran du pupitre : environ 0,64 m/s de
    moyenne, la vitesse véhicule oscillant de 0,05 à 1,56 m/s avec une
    période d'environ 7 s (élasticité de 3,45 km de câble). Gardé pour
    plus tard.
- L'écran du pupitre est identifié (terminal Pro-face « CONDUITE VÉHICULE
  1 ») : il servira à la reproduction du pupitre.
- Vérifié : 99 tests PC, 12 bancs PWA, parité PC/PWA OK.

**v1.15.72** — correctif : la 1.15.71 ne démarrait plus sur PC.
- **« La version 71 après mise à jour sur PC, ça ne démarre plus, rien ne
  se passe »** : la nouvelle vue en coupe lit le relief dans un nouveau
  module, `profil_coupe.py`. Il manquait dans la liste des fichiers du
  paquet Windows (`kit.json`, « modules »). L'import échouait dès le
  lancement, sans aucun message, puisque l'application n'a pas de console.
- Le module est ajouté au paquet. L'import est désormais facultatif :
  sans les données, la vue profil dessine un relief simplifié au lieu
  d'empêcher le démarrage.
- **Garde-fous** : la CI importe maintenant le programme principal dans le
  paquet construit (`verification_import`, qui était vide). Un nouveau test,
  `tests/test_paquet.py`, vérifie que tout module local importé figure bien
  dans le kit.
- Une 1.15.71 installée ne démarre pas, donc ne peut pas se mettre à jour
  seule : il faut réinstaller une fois à la main.
- Vérifié : 99 tests PC (+2).

**v1.15.71** — vue profil du PC refaite : une vraie coupe du terrain.
- **« Dans cette vue-là on peut redesigner complètement les rames et le
  reste »**. Avant, les montagnes étaient des sinusoïdes, le dessus du
  relief une ligne à 160 m au-dessus de la voie, il y avait des sapins
  (Val Claret est au-dessus de la limite des arbres) et les rames étaient
  deux tonneaux jaunes grossis.
- **Relief réel** : le terrain au-dessus de la ligne est tiré du modèle
  numérique de terrain le long du tracé IGN. Il se prolonge vers le lac en
  aval, et en amont par le glacier jusqu'au sommet de la Grande Motte.
  L'outil `tools_profil_coupe.py` génère `profil_coupe.py`. Le modèle lisse
  le glacier d'environ 20 m : il est recalé sur l'altitude de la gare
  amont.
- **Crêtes de fond réelles**, voilées par l'atmosphère et blanchies avec
  l'altitude : la vue regarde vers l'est, l'amont étant à droite. Pour
  chaque point, c'est l'altitude maximale sur une bande de 0,8 à 4 km,
  puis de 4 à 18 km.
- **Coupe du massif** : roche à strates, manteau neigeux, glace bleutée du
  glacier avec ses crevasses. L'échelle est isotrope : la pente apparente
  est la vraie.
- **Tunnel** à ses cotes (Ø 3,9 m, rail à 1,24 m sous l'axe), avec la
  chambre de l'évitement, les néons (un sur deux) et la voie.
- **Sortie de secours** au galet 145 : la galerie monte jusqu'à la surface
  et débouche au bord de la piste rouge (fait d'un utilisateur). C'est là que le
  tube passe le plus près de la surface.
- **Gares** : Val Claret (hall béton, bandeau « ALTITUDE EXPERIENCE »,
  quai) et Grande Motte (hall bleu nuit, verrière qui sort sur le glacier,
  les deux roues jaunes de la salle des machines, butoirs bleus).
- **Rames aux vraies proportions** : deux voitures de 15,8 m, caisse
  Ø 3,6 m qui remplit le tube. Carrosserie argent, nez jaunes avec
  pare-brise, grandes baies où l'on voit les passagers selon la charge,
  trois portes par voiture (noires et voyant vert ouvertes, ambre en
  mouvement), bogies, phares avec leur faisceau. Quand le zoom les rendrait
  illisibles, rames, tube et gares sont grossis sans déformation. Les
  câbles partent du milieu de la voiture amont et montent jusqu'à la
  poulie.
- Le dessin de la vue prend environ 9 ms par image sur le NAS (6 ms avant).
- Vérifié : 97 tests PC.

**v1.15.70** — annonce d'arrivée entière, pente continue, paysage dans
toutes les vues.
- **« L'annonce d'arrivée en haut se déclenche trop tard et est coupée par
  l'arrêt »** : elle dure 54,24 s. Elle partait au début du rampement à
  0,75 m/s, qui ne commence plus qu'au galet 238, soit 49,2 s avant
  l'arrêt. Elle part maintenant à 51 m de l'arrêt, quelle que soit la
  vitesse, et finit 3 s avant (`audit_physique/annonce_arrivee.sage`, PC
  et PWA ; test sur une rame pleine et une rame vide).
- **« La variation de la pente en haut avant l'entrée en gare n'est pas
  continue alors qu'elle l'est dans la réalité »** : la pente suit
  désormais une courbe cubique monotone (Fritsch-Carlson) passant par les
  points du profil. La pente et sa variation sont continues, sans jamais
  dépasser les valeurs relevées. Avant, la variation changeait d'un coup à
  chaque point du profil : ×22 à 3 368,52 m. La physique, la voie
  dessinée et le PC suivent la même courbe
  (`audit_physique/pente_continue.sage`, identique à scipy à 2·10⁻¹⁶
  près). La pente reste de 10 % au galet 238.
- **« En vue extérieure et en vue salle des machines on ne voit pas le
  paysage »** : le panorama couvre maintenant le tour complet (6 144 ×
  1 024, de −25° à +35°). Il s'affiche en vue cabine, et dans les autres
  vues dès que la caméra est à moins de 150 m de la gare amont.
- Vérifié : 97 tests PC (+1), 12 bancs PWA, parité PC/PWA OK.

**v1.15.69** — la sortie de secours dessinée d'après la vidéo.
- **« Regarde comment c'est foutu la sortie de secours à 0:54 »** (vidéo
  de montée 20260426_094649.mp4, 0:54-0:55, au galet 145) :
  - le tube s'élargit sur quelques mètres et l'on voit tout autour le
    rebord circulaire de la chambre (deux anneaux sombres) ;
  - à droite, l'ouverture est sombre et haute, depuis la passerelle, avec
    un bord de béton clair, un petit panneau vert « SORTIE » et une
    étiquette blanche juste après ;
  - en face, sur la paroi gauche, juste avant l'anneau et sous les câbles :
    un boîtier orange, un coffret blanc et sa gaine jusqu'au sol.
- La porte plaquée et le grand panneau « SORTIE DE SECOURS » de la 1.15.68
  sont retirés. **Pas de gyrophare** (retour d'un utilisateur) : l'objet orange est
  un boîtier, pas un feu.

**v1.15.68** — courbes, galets et sortie de secours aux positions lues au
compteur de la cabine.
- **Relevés d'un utilisateur dans la vidéo de montée** (compteur 0 au départ, nez
  de la rame montante à s = compteur + 38,56 m) :
  - premier et dernier galet incliné de chaque courbe : n° 81 à 1 274 m et
    n° 98 à 1 510 m, puis n° 126 à 1 857 m et n° 163 à 2 351 m ;
  - dernier galet de l'évitement, le n° 121, à 1 790 m ;
  - sortie de secours au n° 145, à 2 112 m.
- **Courbes** : leurs positions chronométrées sur la vidéo étaient
  décalées de 15 à 30 m (la seconde commençait 29 m trop tard). Elles vont
  maintenant exactement du premier au dernier galet incliné. Les angles,
  recalés sur l'IGN avec ces positions, font 15,9° et 28,5° ; l'écart
  moyen à la ligne IGN est de 2,5 m (10 m au pire, la précision de l'IGN).
- **Les galets ne sont plus au pas constant** : ils sont serrés dans les
  courbes (13,3 à 13,9 m) et plus espacés en ligne droite (14,5 à 15,9 m).
  Les n° 81, 98, 126, 145 et 163 sont à moins de 0,7 m des relevés.
  L'ancienne grille plaçait le n° 81 à 79 m trop bas. Le n° 121, posé par
  la géométrie des aiguillages, tombe à 0,2 m du relevé : cela confirme la
  correspondance entre compteur et position. Les galets inclinés sont
  exactement les n° 81 à 98 et 126 à 163.
- **Courbes en arcs de cercle dans la PWA**, comme sur PC. Le cap était
  lissé par demi-courbe, ce qui annulait la courbure au début, au milieu
  et à la fin : le premier galet incliné restait presque droit.
- **Sortie de secours** : une porte métallique dans la paroi droite en
  montant, au galet 145, avec cadre, barre anti-panique et panneau vert
  « SORTIE DE SECOURS » éclairé au-dessus. Rien ne dépasse de la paroi, le
  gabarit de la rame ne laisse que 15 cm.
- Panorama de la gare amont recentré sur le nouveau cap d'arrivée
  (214,2°).
- Vérifié : 96 tests PC, 12 bancs PWA, parité PC/PWA OK.

**v1.15.67** — gare amont ouverte sur le glacier, tracé vérifié sur l'IGN,
approche au galet 238.
- **Gare amont refaite (retours d'un utilisateur) : « la sortie est vers le
  haut »**. Les marches des quais se prolongent dans le hall de la salle
  des machines jusqu'à un palier plat, de chaque côté de la fosse des
  roues. Le mur du fond devient une façade vitrée sur toute la largeur,
  avec une porte coulissante à deux vantaux en face de chaque palier
  (« SORTIE EXIT »). Le plafond monte à 6 m sur les 7,6 derniers mètres
  (verrière) : le sommet de la Grande Motte, à 14° au-dessus de
  l'horizon et à 2,3 km, se voit dès la cabine, rame à quai. L'enseigne
  « DESTINATION GLACIER » passe sur un panneau bois au-dessus des portes.
  L'ancien hall de 14 × 28 m, qui aurait bouché la vue, est supprimé.
- **La vue est le vrai paysage** : panorama calculé sur le relief réel
  (Terrain Tiles : SRTM, EU-DEM) depuis la gare amont de l'IGN, centré sur
  le cap réel de la voie (214,5°) — la Grande Motte à 2,3 km, la Grande
  Casse à droite. Habillage d'hiver (neige sous 37°, roche au-delà), ombres
  du soleil, voile atmosphérique, courbure terrestre. `tools_panorama.py`
  le régénère. Il n'est affiché qu'en vue cabine. En rendu web (iPad), une
  correction de gamma garde un ciel de plein jour : le rendu Compatibility
  assombrissait le ciel jusqu'au bleu nuit.
- **Garde-corps en tube rond bleu, angles cintrés, dans les deux gares**
  (« la structure des barrières est bleue, pas grise, c'est un tube rond et
  les angles sont arrondis »). En haut, la barrière ne ferme plus le
  quai. Elle part 1 m sous le nez de la rame arrêtée (« pas d'espace vide
  entre le haut du funi et le début des barrières ») et longe le palier
  jusqu'au mur du fond, pour qu'on ne tombe pas dans la fosse. En bas, le
  tracé ne change pas (retour en travers et porte « réservé au personnel »).
- **Tracé en plan vérifié de bas en haut sur l'IGN et OpenStreetMap**
  (`audit_physique/trace_ign.sage`). Les positions des courbes (vidéo
  cabine) étaient justes, pas leurs angles : 20° + 28° deviennent 16,5° +
  28,3°. L'écart à la ligne IGN (précision 10 m) passe de 18 m en moyenne
  et 38 m au pire à 2 m en moyenne et 11 m au pire. Les caps sont
  maintenant géographiques : 169,7° au départ, 214,5° à l'arrivée. Les
  coordonnées GPS notées dans le code étaient fausses (le point « gare
  amont » tombait sur l'évitement) : remplacées par celles de l'IGN.
- **« La vitesse de 0,7 m/s est atteinte quand on arrive au galet 238 et
  pas avant »** : la vitesse d'approche (0,75 m/s) est atteinte quand le
  nez de la rame montante passe le galet n° 238, à l'entrée du quai haut,
  et non plus 20 m plus tôt (`CREEP_DIST` de 55 à 35,03 m, PC et PWA). Un
  test le vérifie dans les deux sens de conduite.
- **Le boîtier blanc en lévitation en gare basse** était un boîtier
  électrique du tunnel posé dans la salle de la gare, loin de tout mur, et
  les deux câbles muraux du tunnel traversaient les salles des gares dans
  le vide. Les deux s'arrêtent maintenant à l'entrée du tube, dans les
  deux gares.
- Vérifié : 96 tests PC (+1), 12 bancs PWA, parité PC/PWA OK, rendus
  Vulkan et Compatibility.

**v1.15.66** — la rame pleine recule de plus d'un mètre en gare basse.
- **« Je suis sûr du mètre » : la rame pleine recule d'au moins 1 m pendant
  l'embarquement en gare basse**. Avec un câble de 1 250 mm² d'acier à
  100 GPa (EA = 1,25·10⁸ N, une estimation et non une donnée constructeur,
  Fatzer ne publiant pas le module de ses câbles à torons), le recul
  n'était que de 0,60 m. EA est maintenant la raideur effective de toute
  la chaîne (câble, tassement, poulies, machinerie), calée sur cette
  observation : 7,0·10⁷ N, soit 1,07 m de recul pour 334 passagers
  (`audit_physique/recul_embarquement.sage`). Même valeur sur PC et dans
  la PWA.
- Conséquences, chiffrées par Sage :
  - l'oscillation à l'arrêt en bas est plus lente et plus ample :
    11,7 s par aller-retour pour une rame pleine au bout de 3 450 m de
    câble, au lieu de 8,7 s ;
  - la stabilisation sous 2 cm prend 35 s pour une rame pleine en bas, au
    lieu de 26 s. Le garde-fou d'ouverture des portes passe de 30 à 45 s
    (exploitation automatique, pilote auto, demi-tour de la PWA), sinon
    les portes s'ouvraient en pleine oscillation ;
  - la marge de 4,5 m au butoir bas garde au moins 3 m dans le pire cas
    (recul de 1,07 m plus oscillation).
- **« La barrière doit descendre jusqu'au point bas de l'allongement du
  câble, cabine pleine en bas »** : en gare basse, le garde-corps part de
  la position du nez quand la rame pleine a reculé au maximum
  (`TrainPhysics.recul_embarquement_max`, 1,07 m sous le nez à l'arrêt).
  En gare haute, l'allongement n'est que de 5 mm.
- Tests : les valeurs attendues ont été mises à jour depuis Sage (période
  11,68 s, recul de 1,0 à 1,2 m, rebond en bas jusqu'à 80 cm). 95 tests
  PC, 12 bancs PWA, parité PC/PWA OK.

**v1.15.65** — chaque trajet fait vraiment 3 474 m : voie rallongée de
40,52 m.
- **« La distance parcourue réelle de chaque trajet, c'est 3 474 m »** :
  la voie faisait 3 474 m d'un butoir à l'autre, si bien qu'entre les
  deux points d'arrêt la rame ne parcourait que 3 433,48 m. La v1.15.64
  ramenait seulement le compteur à 3 474.
- **« Tu rallonges des sections neutres de part et d'autre de
  l'évitement, où il n'y a ni changement de pente ni virage, et tu
  ajustes la répartition des galets pour garder le même nombre »** :
  - deux tronçons de 20,26 m sont insérés à 1 571 m (entre la fin de la
    courbe 1 et l'entrée de l'évitement) et à 1 853,5 m (entre la sortie
    de l'évitement et la courbe 2), à pente constante (29,5 %) et en ligne
    droite. Tout ce qui est au-delà recule d'autant : tables de pente, de
    cap, de zones sombres et de sections du tunnel, évitement (1 631,26 à
    1 833,26 m, même longueur), salle de la gare haute, arrêts, quais,
    butoirs. Le changement est fait sur PC et dans la PWA ;
  - la voie fait 3 514,52 m (`LENGTH`), et le trajet d'arrêt à arrêt
    3 474 m (`PARCOURS` = `STOP_S` − `START_S`). En haut, l'arrêt est à
    3 496,56 m ; l'autre rame est au miroir 3 519,12 − s. Les rames se
    croisent à 27 m en aval du centre de l'évitement, contre 25 m avant ;
  - les galets restent 238, au pas de 14,71 m au lieu de 14,54. Le n° 238
    est à 3 477,53 m, à l'entrée du quai haut, où la pente de la gare
    (10 %) est atteinte. Les galets non numérotés de la gare haute sont
    comptés depuis le bout de la voie : le dernier, qui raccorde la salle
    des machines, est à −6,79 m au lieu de −7,04 ;
  - le compteur du pupitre affiche la distance réellement parcourue, sans
    mise à l'échelle.
- Audit : `audit_physique/arrets_gares.sage` (voie, arrêts, galet 238,
  et recul de la rame pleine à l'embarquement : 0,57 m avec 334 × 75 kg,
  0,65 m avec 85 kg ; 1 m demanderait un câble de module 57 GPa).
- Tests :
  - deux bancs avaient en dur l'ancienne position de l'évitement et un
    tirage de panne. Le planificateur pouvait tirer une rupture de câble,
    qui ne se « lève » pas en ligne et se comptait alors à chaque image ;
    il y a maintenant une remise en service complète entre deux pannes ;
  - 12 bancs PWA, 95 tests PC ;
  - parité PC/PWA OK (0,1 kW au 95e percentile).

**v1.15.64** — garde-corps de haut de quai, compteur et indicateur de
vitesse du pupitre, roues qui suivent la rame.
- **« En haut des deux rames, en gare aval comme amont, des barrières le
  long du quai avec bordure bleue, qui commencent où la tête de rame
  s'arrête, et vont à angle droit pour fermer le quai en haut avec une
  porte réservée au personnel »**, d'après la vidéo d'arrivée en gare
  haute et les photos 095443 / 095511 :
  - un garde-corps galvanisé (montants verticaux, main courante et deux
    lisses parallèles à la pente, plinthe bleue qui suit les marches) longe
    la voie sur chaque quai, du nez de la rame arrêtée au haut du quai ;
  - au haut du quai, un garde-corps en travers le ferme du bord de voie au
    mur, avec un portillon bleu « RÉSERVÉ AU PERSONNEL ».
- **« Quand on part, le compteur indique 0 m, quand on arrive 3 474 m,
  quel que soit le sens ou la rame »** : la PWA affichait l'abscisse brute
  (23 m au départ, 3 456 m à l'arrivée en haut), et le petit écran du
  pupitre du PC aussi. Les deux affichent maintenant la distance du trajet
  (`distance_compteur`, même calcul sur PC et PWA).
- **« L'indicateur de vitesse prend la vitesse des roues du train, pas
  celle de la machinerie »** : les cadrans du PC et de la PWA lisent la
  vitesse de la poulie plus l'oscillation élastique de la rame
  (`vitesse_roues`). C'est la même en régime établi ; elle s'en écarte
  dans les transitoires et pendant le rebond à l'arrêt. Le panneau de la
  salle des machines garde la vitesse du câble.
- **« Quand la rame du bas recule pendant l'embarquement, les roues n'ont
  pas l'air de tourner »** : elles tournaient à la vitesse de la poulie,
  nulle à quai. Elles tournent maintenant selon le déplacement réel de la
  rame dessinée : 1,035 rad pour 31 cm de recul, soit d/R.
- Vérifié : 2 tests PC (compteur, vitesse des roues), contrôle du compteur
  à 3 474 m à l'arrivée dans le banc des portes, 12 bancs PWA, 95 tests
  PC, vues des garde-corps aux deux gares.

**v1.15.63** — quais à la bonne longueur, rame d'en face complète, boutons
dans le navigateur du PC.
- **« Les quais sont trop longs : en bas le quai se prolonge de 4 m après
  le haut de la rame, en haut de 3 m après le bas de la rame ; le galet
  238 doit arriver en entrée de quai, et la pente de la gare du haut doit
  y être atteinte comme maintenant »** :
  - les quais s'étendent maintenant de 3 à 42,56 m en bas, et de 3 437,04
    à 3 473 m en haut. Avant, c'était 3 à 51 m et 3 425 à 3 473 m
    (`PNConstants.QUAI_*`) ;
  - le galet n° 1 est à 43,79 m, à 1,23 m de la fin du quai bas ; le
    n° 238 est à 3 436,76 m, à 0,28 m de l'entrée du quai haut. Ils
    restent entre deux traverses, et la grille garde ses 238 supports ;
  - la pente de la gare haute (10 %) est atteinte au n° 238, sur PC comme
    dans la PWA. La vidéo la plaçait à 3 420 m, où le tunnel redevient
    carré, et le tunnel ne change pas. Parité PC/PWA vérifiée.
- **« Vue salle des machines : l'autre rame à quai en haut ne contient pas
  de passagers et la vitre du cockpit est opaque »** : la rame d'en face
  était dessinée simplifiée (sans intérieur, disque sombre derrière des
  vitres teintées). Elle a maintenant le même pare-brise clair, le même
  intérieur et ses passagers, à moins de 150 m seulement (comme ses roues),
  et sans lampe de poste pour ne pas entamer le quota de lumières de la
  PWA. En descente, elle porte 0 à 16 passagers : les skieurs redescendent
  à ski.
- **Navigateur du PC** : les boutons à l'écran (PORTES, PRÊT/DÉPART…)
  n'apparaissaient que sur écran tactile. Ils sont maintenant là dans tout
  navigateur et se cliquent à la souris. La ligne des raccourcis clavier
  ajoute « D Portes » et passe sous le bouton MODE.
- Vérifié :
  - banc des galets avec un nouveau contrôle, la pente atteinte au n° 238 ;
  - pas de saut du câble jusqu'à 10 mm. Sur un galet incliné de −8° en
    courbe, le câble soulevé de 1,6 mm glisse de 13 mm dans la gorge,
    selon la loi physique du jeu en √h ;
  - 12 bancs de la PWA, 93 tests du PC, parité PC/PWA ;
  - vues des bouts de quai et du pare-brise de l'autre rame
    (`shot_orbite.gd quai` / `fantome`).

**v1.15.62** — arrêts calés sur les butoirs, bouton PORTES, débarquement à
l'arrivée.
- **« En haut on s'arrête à 1,5 m du butoir, en bas à 4 ou 5 m, pour la
  marge d'oscillation et d'allongement »** (fait d'un utilisateur) :
  - **avant**, le PC s'arrêtait à 9,5 m du butoir en haut et à 7,9 m en
    bas, la PWA à 0,6 m et à 1,9 m. Surtout, dans la PWA, la rame d'en
    face était placée en miroir à 3 474 − s, alors que ses points
    d'arrêt n'étaient pas symétriques. Quand on arrivait en haut, l'autre
    rame finissait donc 1 m **dans** le butoir bas, et l'arrêt dépendait
    de la rame et du sens ;
  - **maintenant**, les points d'arrêt sont comptés depuis la face des
    têtes en bois des butoirs : 1,5 m en haut (`STOP_S` = 3 456,04), 4,5 m
    en bas (`START_S` = 22,56), et les mêmes sur PC et dans la PWA. La
    rame d'en face est au miroir de ces deux arrêts : `MIROIR_S` = 3 478,6.
    Le câble entre les deux rames fait donc 4,6 m de moins que la voie.
    `audit_physique/arrets_gares.sage` donne l'allongement du brin de la
    rame en bas : 2,2 m vide, 2,8 m pleine ;
  - **mesuré** dans la PWA, l'arrêt se fait à 1,53 m en haut quelle que
    soit la charge, et entre 4,1 et 4,7 m en bas selon l'oscillation et
    l'affaissement d'embarquement. En Défi, la collision a lieu nez
    contre la tête du butoir ; avant, elle était 3,5 m dans le mur en
    haut.
- **« Un bouton pour les portes dans la PWA »** : un bouton tactile
  PORTES à gauche de PRÊT/DÉPART, vert quand les portes sont ouvertes (et
  la touche D au clavier). Il reprend les mêmes verrous que la touche D
  du PC : rame immobile, ouverture à quai seulement, aucun verrou en Défi.
  - La fermeture joue la vraie séquence (annonce, buzzer, clip) sans
    partir.
  - PRÊT/DÉPART, portes déjà fermées, ne lance que le buzzer de quai.
    Pendant une fermeture au bouton, il enchaîne directement sur le
    départ.
  - Un refus s'affiche dans le bandeau d'état.
- **« En mode auto sur le PC, à l'arrivée, aller jusqu'à l'ouverture des
  portes et le débarquement des passagers »** :
  - le pilote auto (A) attend la fin des oscillations du câble (comme
    l'exploitation automatique), ouvre les portes, laisse descendre tout
    le monde, puis rend la main. Au départ, il ne ferme les portes
    qu'une fois l'embarquement fini ;
  - à l'ouverture des portes à l'arrivée, sur PC (touche D, X, A) comme
    dans la PWA, les passagers des deux rames **descendent** d'abord,
    environ 12 s pour 150 personnes par voiture. La nouvelle charge
    monte ensuite, au demi-tour. Avant, les effectifs glissaient
    directement de l'ancienne charge à la nouvelle ; l'exploitation
    automatique attend maintenant que tout le monde soit descendu.
- Tests :
  - deux tests du PC avaient en dur l'ancien miroir et l'ancien pilote ;
  - celui de la boucle de croisière échouait depuis le volume général de
    la v1.15.56, car il lisait le niveau demandé et non celui envoyé à
    Qt.
  - Bancs de la PWA : 12 au vert, dont 10 nouveaux contrôles des portes.
  - Parité PC/PWA : 0,1 kW au 95e percentile.

**v1.15.61** — câble continu au galet de contact, décollage sans angle.
- **« Au point de contact avec le galet, le câble semble s'interrompre »**.
  Deux causes :
  - **un vrai trou en marche.** Le câble posé est fait de segments de
    15 m, et leur affichage n'était recalculé que quand la rame changeait
    de tranche de 15 m. Or depuis la v1.15.59, le câble commence au
    premier galet touché, devant la rame, et ce point avance par sauts :
    il recule d'une rame à l'autre. Le segment juste après le galet
    restait donc masqué, jusqu'à 15 m de câble manquant. Cela arrivait
    dans 25 % des positions, en montée comme en descente, puisque l'une
    des deux rames descend toujours. L'affichage suit maintenant la
    position de cette coupe elle-même ;
  - **une couture.** Les anneaux du tronçon libre comptaient leur angle
    depuis la gauche de la voie, ceux du câble posé depuis la droite.
    L'hélice des torons s'inversait donc au raccord. Ils ont maintenant
    le même repère.
- **« Le décollement est toujours brusque avec un angle »** :
  - **coude vers le haut.** Dans 15 % des positions, le câble pliait
    vers le haut sur le premier galet, jusqu'à 0,8° : un « V » qu'aucun
    galet ne peut faire, puisqu'un galet porte et ne retient pas. Le
    critère D·(D + L) ≥ 2ah supposait une voie droite. Surtout, le
    tronçon libre prenait la tension de la jauge, et les portées celle du
    câble à l'altitude, jusqu'à 239 kN en haut. Les deux ont maintenant
    la même tension, puisque la tension est continue le long du câble.
    Le premier galet est désormais celui sous lequel passerait la
    chaînette qui irait plus loin, ce qui équivaut à un coude vers le
    bas (`audit_physique/decollage_galet.sage` : hauteur / coude =
    D·L/(D + L) > 0). Quand la rame avance, le câble quitte chaque galet
    à 0 mm et tangentiellement. Il reste au plus +0,000° au premier
    galet. Le coude normal, vers le bas, vaut 0,4 à 0,7°, comme sur
    n'importe quel galet de la ligne (L/a) ;
  - **sauts sur le côté.** En courbe et dans l'évitement, le tronçon
    libre sautait jusqu'à 3,3 cm de côté. Au-dessus d'un galet, le
    câble était ramené au centre de la gorge en dessous de 7 cm, et
    laissé libre au-dessus. Il a maintenant le vrai jeu de la gorge,
    mesuré dans le repère du galet incliné : 0 au fond, puis 3,2 cm·√(h/6
    mm) dans le creux, puis 3,3 cm + 0,78·h le long des joues. Le tronçon
    suit la ligne tendue (la plus courte) à travers ce jeu, qui varie
    sans saut. Les poulies de déviation de l'aiguillage le retiennent du
    côté intérieur du coude jusqu'à ce qu'il passe au-dessus de leur
    jante, sur un chanfrein de pente 0,5. Avec une arête vive, il
    sautait de 3,6 cm, et une pente doit rester sous cotan 30° = 1,73
    pour que sa position soit unique. Il reste des pas de 4,5 mm au
    plus, au changement de galet près des gares.
- Plus léger : le tube du tronçon libre se reconstruit en 0,04 ms au
  lieu de 1,1 ms, et celui de la rame lointaine (à plus de 250 m) n'est
  plus refait. Le câble coûte 0,29 ms par image au lieu de 1,37 ms.
- Vérifié :
  - banc des galets à 26 contrôles, avec six nouveaux sur toute la ligne
    dans les deux sens : coude au premier galet, câble continu en marche,
    sens des torons, joues et poulies jamais traversées, pas de saut d'un
    pas de 0,5 m au suivant ;
  - le test de rupture, instable une fois sur trois (le bout suit la
    position affichée de la rame, en retard d'un pas), a maintenant une
    tolérance d'un pas ;
  - bancs aiguillage, salle des machines, rame, portes, son et
    performance ;
  - vues au contact du galet (`shot_orbite.gd plongee descente=20`).

**v1.15.60** — câble sous la rame : virages, évitement et arrivée en gare
amont.
- **« Vérifie la pose du câble à la descente, dans les virages et
  l'évitement »** : le câble part toujours du culot vers l'amont, en
  montée comme en descente. Mais dans la v1.15.59, son tronçon libre
  suivait la corde droite du culot au premier galet touché. Balayage de
  toute la ligne, dans les deux sens :
  - en courbe (1 300 à 2 300 m), cette corde s'écartait jusqu'à 18 cm de
    la gorge des galets qu'elle survolait, et passait dans leurs joues ;
  - dans l'aiguillage, elle sautait 75 fois un galet de déviation ;
  - en arrivant en gare amont, elle traversait de 2,5 cm le dernier
    galet du tunnel ;
  - sur une bosse du profil en long, la corde pouvait passer sous le
    sommet d'un galet intermédiaire.
- Le tronçon libre est maintenant découplé :
  - **en hauteur**, c'est la chaînette jusqu'au premier galet sur lequel
    elle appuie, à 10-26 m, et la courbe reste douce. La hauteur est
    comptée au-dessus du sommet de chaque galet, profil en long compris.
    Un galet qui dépasse de la chaînette devient l'appui, y compris en
    arrivant en gare amont ;
  - **sur le côté**, là où le câble passe bas au-dessus d'un galet (moins
    de 7 cm, joues et rayon du câble), il est dans la gorge : le galet,
    incliné en courbe, le guide par sa joue et le câble suit l'axe de la
    gorge. Galets de déviation compris. Plus haut, il passe au-dessus
    sans le toucher.
  Résultat : 2 mm d'écart au plus avec l'axe des gorges survolées, aucun
  galet traversé, galets de déviation suivis.
- Tracés réels du jeu (courbe, évitement, courbe haute) :
  `audit_physique/plan_chainette.png`.
- Vérifié : 3 contrôles ajoutés au banc des galets, qui balaie toute la
  ligne dans les deux sens. Bancs aiguillage, rupture, 3D, salle des
  machines et Défi.

**v1.15.59** — le câble pend en chaînette, sous la rame et entre les galets.
- **« Sous la rame, le câble semble collé au sommet des galets et s'en
  décolle au dernier moment ; il vaudrait mieux respecter la courbure
  en cosh, qu'il se décolle du galet un peu avant l'attache et sans
  angle »** :
  - avant, le câble restait posé jusqu'au premier galet en amont du
    culot, puis montait tout droit vers lui, avec un coude ;
  - maintenant, du culot (12 cm au-dessus de la ligne des galets), il
    décrit une chaînette (forme exacte en cosh) jusqu'au premier galet
    qu'il touche vraiment, R1. La pente au culot est dans l'axe du culot.
    Les galets d'avant sont survolés : ils sont libérés et ralentissent ;
  - R1 est le premier galet, à la distance D, sur lequel la chaînette
    appuie : D·(D + L) ≥ 2·a·h, avec a = T/(w cos α) entre 1 200 et
    2 700 m selon la tension, et L la portée suivante. Il est à 17-30 m
    du culot (`audit_physique/chainette_attache.sage` : 17 à 25 m pour un
    appui continu). Sur R1, le galet dévie le câble d'environ 0,5°, autour
    de 25 cm de rayon : invisible.
- **« Le cosh dans chaque section de câble entre ses points d'appui »** :
  chaque portée pend en chaînette entre deux galets, a(cosh(L/2a) −
  cosh((x − L/2)/a)). La tension croît vers le haut avec le poids du
  câble, d'environ 140 kN en bas à 240 kN en haut. La flèche fait 1,2 à
  2 cm sur 14,5 m. Après une rupture, le câble retombe toujours jusqu'à
  la longrine.
- Profil réel du jeu (échelle verticale amplifiée) :
  `audit_physique/profil_chainette.png`.
- Salle des machines : le raccord du brin visait encore l'ancien dernier
  galet du tunnel (−6,865 m). Depuis le recalage entre les traverses
  (v1.15.56), ce galet est à −7,04 m ; le câble faisait un petit coude de
  17 cm. C'est corrigé.
- Vérifié : banc des galets (20 contrôles, dont R1, la chaînette, le
  coude sur R1, la flèche et les galets survolés), bancs de la salle des
  machines, rupture, aiguillage, 3D, Défi et portes ; vue dans l'axe du
  câble sous la rame (`shot_galets.gd vue=chainette`).

**v1.15.58** — passagers redessinés : de vrais skieurs.
- **« Redesign complètement les passagers pour qu'ils soient bien
  réalistes, mes skieurs »** : les silhouettes en capsules sont
  remplacées par des skieurs modélisés (`scripts/skieur_mesh.gd`), aux
  proportions d'un adulte de 1,75 m :
  - **corps** : veste et pantalon de ski bouffants. La veste a une
    fermeture éclair, des poches et un col montant, parfois un
    empiècement d'épaules d'une autre couleur. Le pantalon recouvre des
    chaussures de ski rigides (coque, tige inclinée, boucles, strap).
    Gants à manchette, visage ;
  - **tête** : casque à oreillettes avec masque (écran miroir, monture,
    sangle), ou bonnet à revers et pompon avec cheveux et lunettes de
    soleil. Tour de cou porté sur le menton chez certains ;
  - **sac à dos** pour un quart d'entre eux, bretelles posées sur la
    veste ;
  - **attitudes** : debout qui tient ses skis, mains libres, sur son
    téléphone (tête penchée), enfant, et assis sur les perchoirs ;
  - **matériel** : skis cintrés à spatules relevées, avec fixations,
    freins, semelle noire et carres ; bâtons avec poignée, dragonne et
    rondelle ; snowboard avec fixations à spoiler ;
  - **couleurs** : chacun s'habille dans des palettes de vêtements de ski
    actuels (`scripts/skieur.gdshader`). Veste unie ou bicolore, pantalon
    souvent sombre, casque mat ou brillant, écran miroir orange, bleu,
    argent… Peau, cheveux, gants et chaussures varient aussi. Les tailles
    varient de ±6 %.
- Les skieurs qui attendent dans les halls des gares (une boîte et une
  sphère jusqu'ici) sont les mêmes : assis sur les bancs, ou debout
  avec leurs skis ou leur surf.
- Performance : deux niveaux de détail dans le même maillage. Les
  passagers de la rame pilotée ne sont plus dessinés en vue cabine, où
  ils sont derrière la caméra. PWA mesurée sur GPU : 3,0 à 3,7 ms par
  image en vue cabine (au lieu de 3,4 à 4,2), 60 images/s en vue
  extérieure. La première bascule en vue extérieure fige l'image environ
  0,9 s, comme avant (compilation des shaders) ; les skieurs y ajoutent
  environ 0,2 s.
- Outils : `shot_skieurs.gd` (studio des attitudes), `shot_pax.gd` (vues
  dans la rame et en orbite), arguments `--vue=1` et `--sans-pax` pour
  les mesures. Bancs 3D, portes, rame et galets passent.

**v1.15.57** — tunnel de nouveau éclairé dans la PWA.
- **« Dans la PWA l'éclairage du tunnel n'est plus comme avant, c'est
  tout sombre »**, au moins dans la seconde moitié de la montée, en
  coupant puis en rallumant le tunnel (capture iPad du 05/10, 2 830 m) :
  - cause : le rendu web (Compatibility) ne dessine qu'un nombre limité
    de lampes par image (32 par défaut) et laisse tomber les autres dans
    un ordre arbitraire. Autour des deux rames, il y avait déjà 32 néons,
    plus les lampes des gares, de la salle des machines et de la cabine.
    En seconde moitié de montée, les néons de l'autre rame, plus bas,
    prenaient la place de ceux de la cabine ;
  - mesure dans la PWA (Chromium sur GPU), phares coupés et tunnel
    allumé : 15/255 de luminance à 2 730 m, contre 50 à 80 maintenant.
    Les phares masquaient le défaut dans les essais précédents ;
  - le web garde maintenant les néons autour de la rame pilotée
    seulement (l'autre rame est à plus d'un kilomètre). Le quota passe à
    128 lampes (`limits/opengl/max_renderable_lights`), ce qui sert aussi
    aux PC en rendu OpenGL. Image un peu plus légère : 3,4 à 4,2 ms en
    médiane, au lieu de 4,0 à 4,8 ms ;
  - interrupteur J : les lampes restent en place à énergie nulle et les
    tubes prennent le matériau des tubes éteints. On ne cache plus les
    lampes et on ne change plus le mode d'ombrage, ce qui obligeait le
    rendu web à recompiler des shaders à chaud. Le ciel s'éteint par son
    énergie, au lieu de désactiver la source des reflets. Le noir total
    est conservé : 2,2/255 sur PC avec tout éteint, 45 tunnel allumé.
- Vérifié : coupé puis rallumé à 1 300 et 2 700 m dans Chromium et WebKit
  (moteur de Safari), bancs 3D, galets, Défi, rupture, aiguillage, perf.

**v1.15.56** — galets de ligne fidèles et qui tournent, supports redessinés
entre les traverses, câble accroché au milieu de la voiture amont par un
culot, volume général.
- **« Dessine bien les galets comme en vrai : leurs bords qui remontent,
  le bon diamètre, la bande de roulement en caoutchouc, leur structure »**.
  Mesures prises sur la photo d'un galet posé à plat (reportage
  remontees-mecaniques.net, O. Lakatos 2015), avec le câble de 52 mm et
  le culot posés à côté comme étalon :
  - deux joues évasées en alliage Ø 640 qui forment une gorge en V ;
  - une bande de roulement en caoutchouc noir Ø 500 au fond de la gorge,
    où repose le câble ;
  - un moyeu à cinq bras, visible par l'ouverture des joues.
  Avant, c'était un cylindre blanc de 300 mm. Vus de la cabine, on
  retrouve les deux joues claires et la gorge sombre de la vidéo du 26/04.
  En courbe et dans l'évitement, les galets inclinés montrent leur face.
- **« Leur bonne vitesse de rotation selon la vitesse du câble, et leur
  ralentissement progressif une fois que le câble est parti »** :
  - un galet sous le câble tourne à v/R, soit 458 tr/min à 12 m/s ;
  - quand le culot de sa rame le dépasse, il est libéré et ralentit seul :
    environ 111 s pour s'arrêter, freiné surtout par les joints de ses
    roulements (`audit_physique/galets_ligne.sage`) ;
  - il n'y a pas de câble lest (fiche du reportage) : les galets en aval
    d'une rame sont immobiles ou en train de ralentir ;
  - seuls les galets proches de la caméra sont animés. Au-delà de 70 m,
    un modèle allégé prend le relais sans que rien disparaisse.
- **« Redessine les supports des galets pour qu'ils soient fidèles »,
  « mets-les entre deux traverses, tu auras plus de place en largeur »** :
  - chaque galet tourne dans une fourche galvanisée : deux flasques, une
    semelle, deux paliers boulonnés et l'axe. La fourche s'incline avec
    le galet en courbe ;
  - la fourche repose par un pied sur une traverse en U, large de 1,40 m,
    qui enjambe la fosse sur deux cornières ;
  - chaque support est calé au milieu de l'intervalle entre deux rangées
    de plots, avec au moins 22 cm entre une joue et un plot. Le n° 1 reste
    juste après le quai aval, le n° 238 juste avant le quai amont ;
  - la plaque de numéro est décalée (36 cm de l'axe, 15 cm en avant du
    support) pour dégager les paliers.
- **« Le câble s'accroche au milieu de la voiture amont de chaque rame,
  avec le dispositif qu'il y a en photo »** : un culot (cône coulé sur le
  bout du câble, « attaches culot » de la fiche technique) est tenu par
  une chape sous la voiture amont, plus haut que les joues des galets. Le
  câble redescend de lui jusqu'au premier galet en amont, puis repart de
  galet en galet. Auparavant, il s'arrêtait au centre de la rame.
- **Galets inclinés autour du câble** : en courbe, le galet s'incline pour
  recevoir le câble sur sa ligne. Avec les galets Ø 500, pivoter autour
  de leur centre aurait déporté le câble de 15 cm, jusqu'à toucher les
  rails de l'aiguillage Abt.
- **« Un bouton à côté du son pour régler le volume général »** : entre
  SON et AIDE, une jauge − / + (pas de 10 %), aussi sur F7 / F8 et à la
  molette au-dessus de la jauge. Le réglage est retenu d'une session à
  l'autre et s'applique aussi au son de la vue 3D. Chaque son garde son
  niveau propre (fondus, ambiances) ; le volume général s'y ajoute.
- PWA mesurée sur le GPU du NAS : toujours 60 images/s stables, 4,8 ms de
  calcul par image en médiane, au lieu de 3,7 ms.
- Vérifié :
  - banc `bench_galets_3d.gd` (16 contrôles) : v/R, sens opposé sur le
    brin de la rame descendante, pas de câble sous la rame, libération au
    passage du culot, ralentissement conforme à l'audit, arrêt en moins
    de 2 min, culot entre les joues et la caisse, supports entre les
    traverses, numéros 1 et 238 ;
  - aiguillage Abt sans conflit, bancs 3D, rupture, salle des machines,
    Défi et voyages ;
  - captures Forward+ de la voie droite, d'une courbe, de l'évitement et
    du culot ;
  - deux tests du volume ; les 94 tests PC passent.

**v1.15.55** — l'interface se règle sur l'écran détecté ; plein écran F11.
- **« Tu peux t'adapter auto à l'affichage détecté ? »** : l'échelle ne
  dépendait que de la taille de la fenêtre. Elle lit maintenant l'écran
  où se trouve la fenêtre : diagonale réelle, définition et mise à
  l'échelle du système (Windows 125 %…).
  - De la diagonale, elle déduit la distance de lecture probable :
    portable ≈ 50 cm, 24" ≈ 73 cm, 27" ≈ 80 cm, téléviseur ≈ 2 m. Elle
    agrandit alors le pupitre pour que le texte garde la même taille
    apparente qu'un 24" 1080p à 100 %. Exemples : 27" 1440p ×1,36,
    34" 21:9 ×1,73, téléviseur 55" ×2,5.
  - Elle ne descend jamais sous la mise à l'échelle choisie dans le
    système. Si la taille physique est absente ou fantaisiste (machine
    virtuelle, projecteur), l'ancienne règle s'applique.
  - Changer d'écran en glissant la fenêtre, de définition ou de mise à
    l'échelle est pris en compte tout de suite, vue 3D comprise.
  - Le journal de bord affiche au premier départ l'écran détecté et
    l'échelle retenue, par exemple « Écran 14″, 1920 × 1080, mise à
    l'échelle 125 % → interface à 76 % (limitée par la place — F11 :
    plein écran) ». Le rapport de problème contient aussi cette ligne.
  - Menu Affichage → Taille de l'interface : « Automatique (selon l'écran
    et la fenêtre) » ; plus petite ou plus grande restent possibles.
- **F11 : plein écran** (aussi dans le menu Affichage), retenu d'une
  session à l'autre. Sur un portable, la barre des tâches et la barre de
  titre reviennent au pupitre et à la vue : environ 14 % de hauteur en
  plus.
- Vérifié : facteurs calculés par `audit_physique/echelle_ecran.sage`
  (.txt) pour neuf écrans de référence, et repris dans
  `tests/test_echelle_interface.py`. On y contrôle aussi la taille
  physique absente, la ligne du journal, le changement d'écran en direct
  et F11. Les 92 tests PC passent.

**v1.15.54** — la fenêtre s'adapte à tous les formats d'écran.
- **« La fenêtre s'adapte mal aux différents formats d'écran »** : le
  pupitre, le journal et les écrans d'aide sont dessinés en pixels fixes,
  et l'interface exigeait au moins 1280 × 900. Un portable 1080p réglé à
  125 % n'offre que 1536 × 760 : la fenêtre sortait de l'écran (journal
  coupé), et le bas du pupitre (Temps, Confort) passait sous les voyants.
  - toute l'interface est maintenant dessinée à l'échelle de la fenêtre,
    d'un seul bloc. Elle rétrécit quand la place manque et grandit sur
    les très grands écrans. La vue (3D ou profil) prend la largeur en
    plus : 16:10, 16:9, 21:9 ultra-large ;
  - les clics, les infobulles et la fenêtre 3D embarquée suivent la même
    échelle ;
  - la fenêtre démarre à une taille qui tient sur l'écran, ou agrandie si
    l'écran est petit. Elle retrouve ensuite sa taille et sa place d'une
    session à l'autre ;
  - nouveau menu **Affichage → Taille de l'interface** : plus petite (plus
    de place pour la vue), normale, plus grande, très grande ;
  - pupitre : les libellés Consigne, Frein et Puissance ne sont plus
    rognés par leurs barres. L'allongement du câble passe dans le cadran,
    sous « daN », au lieu de déborder du cercle.
- Vérifié : `tests/test_echelle_interface.py` (13 tests) contrôle que tout
  tient à sept formats, du 1024 × 700 au 4K, ainsi que les clics, la
  place de la 3D, le menu et la mémoire de la fenêtre. Captures relues
  aux formats portable, petit écran et 21:9. Les 79 tests PC passent.

**v1.15.53** — la 3D se règle sur la machine et s'ajuste en direct
contre les saccades.
- **« Détecter la config du PC, CPU, cœurs, GPU, RAM… et adapter les
  réglages pour que ça reste fluide »** : au lancement, la vue 3D lit le
  processeur et son nombre de cœurs, la mémoire, la carte graphique et
  son pilote, la définition et la fréquence de l'écran, sous Windows,
  macOS et Linux. Elle en déduit un profil de départ :
  - carte dédiée (NVIDIA, Radeon RX) : tout activé ;
  - Mac Apple Silicon : sans l'éclairage indirect (SDFGI) ;
  - puce intégrée : un ou deux crans plus bas selon la mémoire et le
    nombre de cœurs ;
  - rendu logiciel (llvmpipe) : très bas ;
  - écran de plus de 2560 × 1600 : rendu 3D réduit d'office.
- **« Détecter les saccades en direct pour t'adapter en live »** :
  - toutes les 2 s, la durée de chaque image est mesurée : images par
    seconde, part d'à-coups (images au moins deux fois trop longues),
    1 % des pires images, et temps GPU quand le pilote le donne ;
  - la 3D descend d'un cran sous 83 % de la fréquence de l'écran, au-delà
    de 3 % d'à-coups, ou si les pires images dépassent trois fois le
    budget. Ordre des crans : éclairage indirect, puis brouillard
    volumétrique et reflets, puis anticrénelage et rendu à 85 %, puis
    70 %, puis 60 % sans halo, et enfin 30 images/s régulières plutôt
    que 45 saccadées ;
  - elle remonte quand c'est fluide : après 20 s si le GPU a de la marge,
    après 40 s sinon. Un cran qui saccade de nouveau dans les 20 s
    suivant une remontée est écarté pendant 3 min : pas de va-et-vient.
- **Menu Affichage → Qualité 3D** : Automatique, Haute, Moyenne, Basse.
  Le choix est retenu d'une session à l'autre et s'applique sans
  relancer la 3D. Les modes fixes ne s'adaptent pas.
- **Rapport de problème** : il contient la machine détectée et les
  derniers changements de cran avec leur raison.
- La PWA garde son réglage mesuré sur iPad : 60 images/s stables sur le
  banc GPU, rendu identique.
- Le rendu sur un fil séparé (`--render-thread separate`) n'est pas
  activé : Godot 4.6 le donne encore pour expérimental.
- Vérifié : banc `bench_perf_3d.gd` (19 contrôles : profils, écran 4K,
  descente sur à-coups et sur lenteur, remontée, interdiction de 3 min,
  modes fixes, plafond à 30 images/s), essai en fenêtre réelle, mesure
  de la PWA, test du menu, et tous les bancs 3D et tests PC.

**v1.15.52** — urgence sans oscillation, fluidité sur PC modeste, câble
rompu non réparable en ligne.
- **« Quand la rame monte et que je serre le frein d'urgence, elle oscille
  comme une dingue, avec le câble non cassé »** : jusqu'ici, l'urgence
  freinait toute l'installation par la poulie, et la coupure du moteur
  faisait osciller une rame pleine de 2,7 m au bout de 3 km de câble. Or
  l'urgence et le parachute sont des **freins de voie** : chaque rame
  serre ses pinces sur les rails et y est tenue. Tant qu'ils sont serrés,
  le câble ne fait plus osciller les rames, et un écart en cours s'éteint
  sans rebond. Mesuré à 500, 1 700 et 3 000 m : moins de 3 cm, contre
  273 cm. L'oscillation normale reprend au desserrage. Test
  `test_urgence_en_montee_pas_d_oscillation`.
- **« Sur un PC moins puissant ça saccade »** :
  - **vue 3D, mouvement lissé** : avec le PC, la rame avançait par sauts
    quand le PC, chargé, envoyait ses positions à rythme irrégulier. Elle
    avance maintenant entre deux paquets avec la vitesse reçue, puis se
    recale en douceur sur la position envoyée ;
  - **qualité adaptative** : la 3D du PC partait toujours en qualité
    haute. Sous 45 images/s, elle retire un effet toutes les 3 s, du plus
    coûteux au moins visible : éclairage indirect (SDFGI), puis
    brouillard volumétrique, reflets (SSR) et anticrénelage, puis rendu à
    75 % puis 60 % de la résolution, puis le halo (glow). Le journal
    indique « [Perf] … qualité réduite (cran n/5) » ;
  - **côté PC** : quand la 3D intégrée recouvre la vue, la fenêtre ne
    dessine plus la vue 2D en dessous, et le reste (pupitre, jauges,
    journal) se redessine à 30 Hz au lieu de 60.
- **Câble rompu** : dans la PWA, le bouton LEVER, F2 ou un changement de
  mode « réparaient » le câble en pleine ligne, et le contrepoids, figé
  dans le tunnel, sautait en miroir de la rame (en gare haute si elle
  avait glissé en bas). Comme au PC, seul un nouveau voyage (bouton
  NOUVEAU VOYAGE ou R) remet maintenant l'installation en service.
- Vérifié : 65 tests PC, parité PC ↔ PWA, bancs défi (dont la levée
  refusée en ligne), pannes, portes, aiguillage, salle des machines,
  rupture.

**v1.15.51** — élasticité du câble en marche.
- **Ta question** : « est-ce que tu es capable de reproduire la physique de
  l'élasticité du câble en fonction de la longueur déroulée, de la masse
  de la rame et des variations de vitesse ? » ; et ton observation : « la
  rame oscille déjà au ralenti quand elle rentre, pas juste après
  l'arrêt, et quand elle part du bas elle oscille aussi à
  l'accélération ».
- **Modèle** (PC et PWA, identiques) :
  - le mouvement calculé jusqu'ici devient celui du câble **à la poulie
    motrice**, celui que mesure le codeur et que pilote le régulateur ;
  - chaque rame pend au bout de son brin, comme à un ressort dont la
    raideur dépend du câble déroulé jusqu'à la poulie : k = EA/L ;
  - elle s'en écarte quand la poulie accélère :
    m·x″ = −k·x − c·x′ − m·a_poulie, avec m = rame + 1/3 de la masse du
    brin, et un amortissement de 0,15.
  - Le contrepoids a son propre ressort.
  - Chiffres (`audit_physique/elasticite_cable.sage`) :
    - 3 450 m de câble en bas : période de 7,0 s (rame vide) à 8,7 s
      (rame pleine) ;
    - 25 m en haut : moins d'une seconde, quelques millimètres ;
    - à 0,30 m/s², la rame pleine en bas traîne de 58 cm derrière la
      poulie.
- **Ce qu'on voit maintenant** :
  - **départ du bas** : la rame traîne d'une soixantaine de centimètres
    et oscille de ±10 cm pendant l'accélération, puis rattrape la poulie
    en fin d'accélération ;
  - **entrée en gare basse** : quand le freinage cesse et que la rame
    passe au ralenti, elle oscille de ±35 cm environ, avant même
    l'arrêt ;
  - **en haut** : pratiquement rien.
  - Le rebond après l'arrêt n'est plus une formule posée : c'est la même
    oscillation, quand le tambour bloque la poulie. Le mode auto attend
    toujours que les deux rames soient stabilisées (< 2 cm) avant
    d'ouvrir les portes.
  - La jauge de tension inclut l'effort élastique (la rame en retard
    tire plus).
  - La vue 3D (PC et PWA) et la vue cabine 2D montrent la position
    réelle de la rame ; la machinerie tourne avec la poulie, régulière.
  - À la rupture du câble, la rame libérée part de sa position et de sa
    vitesse réelles.
- **Corrigé au passage** : tambour serré, la poulie glissait de
  ~1 mm/s sous la pente (sa position était intégrée avant le tambour). Le
  rebond, qui réécrivait la position, masquait ce glissement.
- Vérifié : 64 tests PC, dont 5 nouveaux (`tests/test_elasticite_cable.py`
  et la période d'oscillation conforme au calcul SageMath) ; parité PC ↔
  PWA (5 voyages types, tension à quelques dizaines de daN près) ; bancs
  pannes, portes, défi, auto, aiguillage, salle des machines. Le banc de
  rupture échoue de temps en temps sur la position du bout de câble à
  0,1-0,3 m près, comme avant ce changement.

**v1.15.50** — numéros des supports dégagés du câble et des plots.
- **« Le câble masque les chiffres maintenant quand il est présent »** :
  à 19 cm de l'axe (v1.15.49), la plaque était juste derrière le second
  brin, qui passe à 12 cm. Elle revient au bout droit de la traverse,
  à 29 cm de l'axe (« juste avant le bord »), à droite du brin et de son
  galet. Pour que les plots ne la masquent plus (v1.15.48), elle est
  **surélevée sur un potelet** : son bas 2 cm au-dessus du dessus des
  plots, son haut sous le champignon du rail. Vue du poste, ni les plots
  ni le câble ne passent plus devant. Même règle pour les deux voies de
  l'évitement, et toujours à gauche dans les virages à droite.
- Seule la face tournée vers le lecteur est bleue et réfléchissante ; le
  dos est en métal nu (le dos des plaques de l'autre sens ressemblait à
  un numéro sans chiffres). Chiffres de 10 cm sur une plaque de
  25 × 14 cm.
- Vérifié sur captures depuis le poste (avec et sans le second brin, en
  ligne droite et en virage à droite) et en vue plongeante ; aucun trou ;
  bancs aiguillage, salle des machines, portes, rupture.

**v1.15.49** — numéros des supports plus gros, visibles et réfléchissants.
- **Plus gros et rentrés vers l'intérieur** (« faudrait les faire plus
  gros, et un peu décalés vers l'intérieur car ils sont masqués par les
  traverses ») : chiffres de 11 cm (7 avant) sur une plaque de
  30 × 15 cm, à 19 cm de l'axe (29 avant). La plaque est maintenant dans
  le couloir libre entre les deux rangées de plots, sous les galets, son
  haut au ras de la traverse.
- **Vraiment rétroréfléchissants** (« pas franchement réfléchissants
  quand éclairés par les phares ») : reflet beaucoup plus fort et qui
  porte plus loin (×1 à 80 m, ×20 de près). Le fond bleu est plafonné
  pour rester bleu, sinon la plaque devenait blanche et les chiffres
  illisibles. Les plaques restent visibles jusqu'à 300 m : on voit au
  fond du tunnel une file de points bleus qui brillent dans les phares.
- Vérifié sur captures depuis le poste (phares seuls, tunnel éteint) et
  en vue plongeante ; bancs aiguillage, salle des machines, portes,
  rupture.

**v1.15.48** — la voie comme sur la vidéo : fosse centrale, hauts plots,
supports numérotés réfléchissants.
- **« Le plancher entre les traverses au milieu de la voie, faudrait le
  baisser de 70 cm »**, d'après ta vidéo 4K de la montée du 26/04 (vue
  plongeante depuis le nez) : les rails reposent sur de hauts plots en
  béton. Le fond, entre les deux rangées de plots et entre les plots
  eux-mêmes, est maintenant 70 cm sous l'ancienne dalle, et la longrine
  est au fond. La fosse suit chaque voie dans l'évitement, et remonte au
  niveau de la dalle juste avant la roue aval de la gare haute. Le bas du
  tube du tunnel et les joints annulaires s'arrêtent à la dalle (ils
  traversaient la fosse comme un faux plancher).
- **Plots tous les 1,51 m** (0,95 m estimés avant) : mesuré sur la
  vidéo, ils défilent à 5,25 Hz à 7,95 m/s.
- **Supports de galets** : cadres en acier galvanisé blanc qui enjambent
  la fosse (traverse sous les galets, pieds jusqu'au fond).
  - Positions (faits d'un utilisateur) : aucun support en gare aval ; le n° 1
    est au bout du quai aval, le n° 238 (dernier numéroté) au début du
    quai amont, soit 238 supports au pas de 14,54 m, plus ceux de
    l'aiguillage. La gare amont garde trois supports non numérotés.
  - Numéros blancs sur plaque bleue, **rétroréfléchissants** : invisibles
    dans le noir, ils s'allument dans les phares (vue cabine).
  - En montant : numéros pairs (2 → 238), sur la face tournée vers la
    rame montante, à droite juste avant le bout de la traverse, à gauche
    dans les virages à droite.
  - En descendant : numéros impairs (237 → 1), même règle vue de la rame
    descendante.
- **Le pas est vérifié sur la vidéo** (question d'un utilisateur : « la vitesse
  de croisière de 10,1 m/s corrobore-t-elle cet écartement ? ») :
  - l'écran du pupitre indique 1 910 m à 30 s et 2 387 m à 90 s, soit
    7,95 m/s (il affiche 7,9 m/s) : ce jour-là, la croisière était de
    8 m/s ;
  - les supports défilent à 0,55–0,57 Hz (analyse de fréquence sur 60 s,
    harmonique à 1,13 Hz, coupe temporelle), soit 14,0 à 14,5 m ;
  - la plaque n° 174 passe à ~2 516 m, et 51,5 + 173 × 14,2 ≈ 2 508 m.
  À 10,1 m/s, le même rythme donnerait 18 m et seulement ~190 supports.
- Coût de rendu : chiffres plats à contours simplifiés (59 triangles par
  chiffre au lieu de 1 864 : 44 000 triangles par image sinon), effacés
  au-delà de 120 m.
- Outils : `shot_voie.gd` (vue plongeante sur la voie depuis le nez,
  fond magenta pour révéler les trous).
- Vérifié : bancs aiguillage, salle des machines, rupture, son salle,
  portes, pannes, rame ; aucun trou (fond magenta) en gare aval, en
  pleine ligne, dans l'évitement et en gare amont ; 60 tests PC.

**v1.15.47** — évitement : plus de lueur fantôme, même habillage que le
reste du tunnel ; arrêt électrique actif jusqu'au quai.
- **« Une deuxième rangée de néons qui font une lumière fantomatique dans
  le noir »** : les réglettes de l'évitement (tous les 8 m de chaque
  côté, à 1,15 m) avaient leur propre matériau lumineux, que la touche J
  ne coupait pas. Elles s'éteignent désormais avec l'éclairage du
  tunnel. Vérifié : tout éteint à l'entrée de l'évitement, le 99e
  centile de luminance passe de 93 à 0.
- **« La section de l'évitement, l'habillage du tunnel est différent »** :
  les joints annulaires et la canalisation de voûte s'arrêtaient 60 m
  avant l'évitement et ne reprenaient que 60 m après, soit 320 m de
  paroi nue. Ils continuent maintenant partout :
  - les joints suivent chaque tube, y compris là où les deux tubes se
    rejoignent (seul l'arc qui borde le vide est dessiné) ;
  - la canalisation suit la voûte droite du tube droit.
- **« En mode normal, au ralenti en entrant en gare, l'arrêt électrique
  est inopérant »** : sur les 55 derniers mètres, le régulateur imposait
  la vitesse de rampement (0,75 m/s) sans regarder la consigne. L'arrêt
  électrique ramenait bien la consigne à 0, mais la rame rampait jusqu'au
  quai. L'arrêt électrique (et la veille) prime maintenant : arrêt en
  ~1 m, puis tambour serré comme ailleurs en ligne. Tests
  `tests/test_arret_electrique.py` : échouent sur la v1.15.46 (la rame
  roule encore à 0,75 m/s dix secondes après), passent maintenant ; le
  quai est toujours atteint à 0,5 m près sans arrêt électrique.
- Vérifié : 60 tests PC, bancs aiguillage, son salle, portes, pannes,
  rame, salle des machines et rupture ; captures de l'évitement.

**v1.15.46** — noir total pour de vrai, phares de « pleins phares »,
pupitre éteint avec la cabine.
- **« Noir, ça veut dire qu'on ne voit rien du tout, même à 1 m »** :
  quatre sources de lumière restaient, trouvées sur captures en rendu
  PWA (Chromium sur le GPU du NAS) et en rendu PC (Forward+) :
  1. un **soleil** (lumière directionnelle sans ombres) éclairait parois,
     voie et pupitre dans tout le tunnel (« y a pas de soleil, c'est un
     tunnel ») → supprimé. Il ne reste qu'une lumière propre à la vue
     extérieure, qui n'éclaire que les rames et la voie ;
  2. 🔴 **le pare-brise de la voiture de tête n'était pas sur la bonne
     surface** depuis le 27/09 : il avait été posé sur la cloison du
     soufflet. Le conducteur regardait donc à travers la vitre des
     fenêtres, teintée et lumineuse, ce qui faisait un voile brun sur
     toute la vue en rendu PC. Le pare-brise est maintenant à sa place,
     avec la même teinte, mais sans lumière propre ;
  3. la petite lampe du pupitre restait allumée en permanence ;
  4. la lumière de la cabine éclairait aussi le tunnel autour de la
     rame. Désormais, les lumières de la cabine n'éclairent que la rame
     (couche de rendu dédiée), et les reflets du ciel sont coupés avec
     l'éclairage du tunnel.
  Tout éteint, l'image fait 1/255 de luminance moyenne dans la PWA,
  contre 101 avec tout allumé.
- **Pupitre et éclairage cabine** (« le pupitre est éclairé par la
  cabine sauf si l'éclairage cabine est off, alors on ne voit que les
  écrans et les boutons allumés ») :
  - en 3D, un plafonnier du poste et la lampe du pupitre suivent la
    touche C, ainsi que la lueur des fenêtres vue de l'extérieur ;
  - dans la vue cabine 2D du PC, l'habillage s'assombrit et ne laisse
    que les écrans et les voyants.
- **Phares** (« plus de puissance, mais pas de halo central plus
  brillant que le reste, comme des pleins phares de voiture ») : le
  cône de 32° dessinait un rond lumineux net au bout du tunnel. Le
  faisceau fait maintenant 75° (plus large que la vue par le
  pare-brise), il est homogène, porte loin et éclaire presque à
  l'horizontale ; énergie 12. Il éclaire peu le brouillard de la vue PC.
- **Vue 2D du PC** : avec l'éclairage du tunnel coupé, le fond est noir
  et les parois ne sont plus dessinées ; si les phares sont aussi
  éteints, plus rien n'est tracé (sauf en gare). La fenêtre latérale
  devient noire.
- Outils : `shot_noir.gd` (captures et liste des lumières et vitres
  devant la caméra) ; la PWA d'essai accepte `--s=<m>` avec
  `--drivetest`.
- Vérifié : 57 tests PC, bancs son salle, portes, pannes, rame, salle
  des machines et rupture ; captures PWA, PC Forward+ et vue 2D.

**v1.15.45** — tout le son sur la même sortie, tunnel dans le noir total.
- **Son partagé entre haut-parleurs et casque** (« l'ambiance est dans les
  haut-parleurs, les annonces et le reste dans le casque ») : sous Qt, les
  boucles d'ambiance et de machinerie (QSoundEffect) restent sur la sortie
  audio trouvée au lancement, alors que les annonces (QMediaPlayer)
  suivent la sortie par défaut du système. Brancher ou choisir le casque
  après le lancement coupait donc le son en deux, et le bruit de la
  machinerie qui accélère partait dans les haut-parleurs. Désormais, tous
  les lecteurs suivent la sortie par défaut : réalignement immédiat sur
  changement de périphérique, et contrôle toutes les 2 s. Le diagnostic
  liste les sorties utilisées (`sorties_lecteurs`). Test :
  `test_tous_les_lecteurs_sur_la_meme_sortie`.
- **Éclairage coupé = noir total** (« le tunnel doit être dans le noir
  total, là on le voit ») : lumière ambiante et teinte du brouillard à 0
  (au lieu de 0,03 et 0,05). Le ciel ne se reflète plus sur les parois.
  En qualité haute (vue 3D du PC), l'illumination globale SDFGI et le
  brouillard volumétrique sont éteints aussi. Il ne reste que les phares,
  l'éclairage cabine (C) et les gares. Vue cabine dessinée du PC : sans
  néons ni phares, plus rien n'est tracé au-delà de 2,5 m.
- Vérifié : 57 tests PC, bancs 3D son salle, portes, pannes et rupture ;
  PWA dans Chromium sur GPU.

**v1.15.44** — couper l'éclairage du tunnel, boutons rangés par thème,
séquence auto corrigée.
- **Couper l'éclairage du tunnel** (touche **J**, bouton ÉCL. TUNNEL au
  pupitre PC, bouton TUNNEL sur la PWA) : « rajoute l'option de couper
  tous les éclairages du tunnel ». En 3D, les néons s'éteignent (sources
  et tubes). La lumière ambiante descend de 0,40 à 0,03 et la teinte du
  brouillard de 1 à 0,05, sans quoi le fond du tunnel restait gris. Il ne
  reste que les phares, l'éclairage des gares, de la salle des machines et
  de la cabine. Vérifié dans la PWA (Chromium sur GPU) : le tunnel est
  noir, seul le faisceau des phares éclaire la voie. Sur le PC, la vue
  cabine dessinée n'a plus ses tubes, et l'état est transmis à la vue 3D
  (`tunnel_lights`).
- **Boutons rangés par thème** (« mets tout ce qui se rapporte aux
  lumières ensemble, fais un tri des boutons pour que tout soit
  cohérent ») :
  - pupitre PC en cinq rangées : sécurité (arrêt électrique, urgence,
    veille), éclairage (phares, cabine, tunnel), exploitation (portes,
    pilote auto, klaxon), vues (vue 3D, cycle des vues), système (son,
    aide) ;
  - « CABINE [C] » (lumière) et « CABINE [O] » (vue) se confondaient :
    ils deviennent « ÉCL. CABINE » et « VUE CABINE » ;
  - PWA : rangée du haut en trois blocs, conduite (INVERSER, AUTO),
    lumières (PHARES, CABINE, TUNNEL) et affichage (VUE, ANNONCES). Le
    bouton CABINE est nouveau, avec la touche C. Les trois boutons de
    lumière s'allument en vert quand la lumière est allumée. La rangée est
    ancrée par son bord droit, et ANNONCES ne déborde plus de l'écran.
  - Aides clavier (PC F1, bandeau PWA) : H, C et J regroupés.
- **Séquence auto** (« bug dans la séquence auto — c'est quand on passe
  du mode manuel à auto après un trajet ; au deuxième cycle ça marche ») :
  au passage en auto, la rame était encore tournée vers la gare où elle
  venait d'arriver. L'automate l'y « renvoyait » : fermeture des portes,
  buzzer, « Départ », arrivée instantanée, puis seulement le demi-tour. Il
  la retourne maintenant avant tout embarquement
  (`AutoOps._begin_boarding`). Un test reproduit le cas : il échoue sur
  l'ancien code (départ dans le sens +1 depuis le haut) et passe
  désormais. La PWA n'était pas touchée, car sa physique fait elle-même
  le demi-tour à chaque arrivée.

**v1.15.43** — plus de feux rouges, « TIGNES » lisible en entier.
- « Enlève-moi le feu rouge à l'arrière des rames et le reflet/halo rouge
  qui va avec. » Trois sources ont été retirées :
  - le projecteur rouge de la rame pilotée (énergie 3, portée 80 m), qui
    teintait cerceaux et rails derrière elle ;
  - la lumière rouge placée au centre de la rame d'en face (portée 12 m) ;
  - les feux arrière rouges émissifs, à l'origine du halo par effet de
    lueur. Les feux arrière sont désormais des lentilles éteintes, comme
    sur la rame pilotée.
- « Écris bien TIGNES, le haut des lettres du milieu est un peu mangé. »
  Le mot était un seul panneau vertical posé devant le nez. Sous le
  centre de la calotte bombée, la tôle avance au-dessus du lettrage, et le
  haut du « G » et du « N » passait derrière. Chaque lettre est maintenant
  posée tangente à la calotte, à sa place, 1,2 cm devant
  (`_build_lettering`, `cap_surface_normal`). La calotte étant convexe,
  aucune lettre ne passe dessous, et le mot suit la courbure comme des
  lettres peintes. Captures avant/après : `shot_nez.gd` (avant et
  arrière).

**v1.15.42** — le simulateur PC pour Linux et macOS.
- Demande d'un utilisateur : « sur GitHub, tu peux me builder les exécutables pour
  Linux toutes distributions et Mac ? » Chaque release publie désormais,
  à côté de l'installeur Windows :
  - `PerceNeigeSimulator-X-linux.AppImage`, avec en secours la même
    application en `…-linux-x86_64.tar.gz` ;
  - `…-macos-apple-silicon.dmg` et `…-macos-intel.dmg` ;
  - `SHA256SUMS`.
- **Linux** : PyInstaller en dossier autonome, construit dans `almalinux:9`
  (glibc 2.34). C'est le plancher des roues PyQt6 ≥ 6.10, et Linux garde
  ainsi la même version de Qt (6.11) que Windows. Les distributions
  couvertes sont toutes celles encore suivies : Ubuntu ≥ 22.04,
  Debian ≥ 12, Fedora, RHEL ≥ 9, Mint ≥ 21, Arch, openSUSE. Les
  bibliothèques que Qt réclame sans qu'elles soient toujours installées
  (libxcb-cursor, absente d'une Ubuntu de base) sont embarquées. L'AppImage
  utilise le runtime statique, qui fonctionne sans libfuse2. À chaque
  version, le job `essai-linux` la lance sur Ubuntu 22.04 et 24.04,
  Debian 12, Fedora 41, Arch et openSUSE Tumbleweed : le démarrage est
  vérifié sous un serveur X virtuel, sans plugin Qt manquant, et les
  bibliothèques du viewer 3D aussi. La vue 3D a été vérifiée à l'image
  sous Ubuntu 24.04.
- **macOS** : application `.app` (PyInstaller) dans un `.dmg`, construite
  sur les runners `macos-15` (Apple Silicon) et `macos-15-intel`. Le viewer
  3D est le nouvel export Godot « macOS » : binaire universel, signature ad
  hoc, recopié avec ditto. Tout le paquet est signé ad hoc, ce qui est
  obligatoire sur Apple Silicon. Essais sur le runner : le simulateur
  démarre, le viewer s'exécute (`--headless --quit`), et une capture de la
  vraie fenêtre Cocoa est publiée en artefact. Non signé par un développeur
  Apple : au premier lancement, clic droit → Ouvrir.
- **Viewer 3D depuis l'AppImage** : il plantait au démarrage (signal 11).
  Le lanceur de PyInstaller place ses propres bibliothèques dans
  `LD_LIBRARY_PATH`, et le viewer en héritait, ce qui le faisait charger
  la libstdc++ et la libX11 d'AlmaLinux au lieu de celles qui vont avec le
  Mesa du système. `godot_bridge` lui rend l'environnement d'origine
  (`*_ORIG`).
- AppImage et `.app` sont en lecture seule : sous Linux et macOS, les
  fichiers temporaires vont dans `~/.cache` ou `~/Library/Caches`. Le
  message « nouvelle version » indique le fichier à télécharger pour la
  plateforme.
- Godot : le projet importe aussi les textures ETC2/ASTC, une condition de
  l'export macOS universel. Le projet n'a que 5 textures, et l'export Web
  n'est pas concerné.
- Scripts réutilisables en local : `packaging/build_linux.sh`,
  `build_macos.sh`, `essai_distributions.sh`, `perce_neige_unix.spec`.

**v1.15.41** — rupture : le câble se détend aussi dans la salle des
machines, et le tronçon de la rame la suit.
- Retour d'un utilisateur sur la 1.15.40 : « il reste tendu dans la salle des
  machines, et le bout cassé attaché à la rame emballée devrait avancer
  avec elle, alors que là tout reste à l'arrêt ».
- **Salle des machines** : le câble autour des roues avait sa propre
  géométrie, restée tendue. Il se détend désormais avec celui du tunnel.
  Il ne reste porté que là où quelque chose le tient : la moitié haute des
  jantes (il repose dans la gorge), les galets du brin de sortie et la fin
  de voie. Les brins croisés entre les deux roues retombent, ainsi que les
  tours sous les roues. Chaque point descend jusqu'à 1,2 m, au plus
  jusqu'au sol de la fosse ou jusqu'au haut d'une roue (il ne traverse
  rien). Les portées droites sont redécoupées tous les 40 cm pour pouvoir
  retomber.
- **Le tronçon accroché à la rame la suit dans les deux sens.** La 1.15.40
  ne le faisait que lorsque la rame tirait dessus en reculant. Si la rame
  file encore sur son élan, elle pousse le tronçon, qui bute à 60 cm du
  bout haut ; les deux bouts à vif restent visibles, et la brèche se
  rouvre dès qu'elle repart en arrière. (En réalité, un câble poussé
  s'entasse devant la rame : sans cette butée, le tronçon rattrapait le
  bout haut en 0,3 s et la cassure disparaissait.)
- Les ondulations du câble lâche appartiennent au câble : elles avancent
  avec le tronçon que la rame entraîne au lieu de rester fixes sur la voie,
  qui donnaient l'impression que « tout reste à l'arrêt ».
- Banc `bench_rupture_3d.gd` : salle des machines détendue puis rétablie ;
  tronçon poussé, sans jamais passer le bout haut ; tronçon tiré qui suit
  la rame. `shot_rupture.gd` capture aussi la salle vue de côté.

**v1.15.40** — rupture du câble : il casse, se détend, la machinerie
s'arrête.
- Retour d'un utilisateur : « quand le câble casse, il doit se détendre, casser
  quelque part et la machinerie doit s'arrêter, là elle s'emballe ». Les
  roues de la salle des machines, le panneau du HUD et le son de la
  machinerie suivaient la vitesse de la rame pilotée, câble rompu ou non.
  La rame décrochée dévale en accélérant, donc la machinerie
  « s'emballait » avec elle. Le câble, lui, restait entier et tendu.
- **Machinerie** : nouvelle grandeur `machine_v`, la vitesse du câble à
  la poulie motrice. Câble intact, elle suit la rame. Câble rompu, la
  chaîne de sécurité coupe l'entraînement et les freins des roues
  l'arrêtent à 2 m/s² (`A_DRIVE_TRIP`) : 6 s depuis 12 m/s, 7,2 s depuis
  14,4 m/s, la survitesse du mode Défi. La règle vaut pour la 3D, le
  panneau du HUD, le son de la machinerie, et sur le PC pour les poulies
  2D, le régime affiché et le son. Les panneaux affichent « CÂBLE ROMPU —
  freinage des roues », puis « … machinerie à l'arrêt ».
- **Le câble casse quelque part** : sur le brin de la rame pilotée,
  25 à 80 m devant elle quand elle monte (en vue du conducteur), 20 à
  50 m derrière quand elle descend. Les deux bouts se rétractent de leur
  allongement élastique ε·L, à la vitesse ε·c de l'onde de détente
  (c = √(EA/ρ) ≈ 3 400 m/s). En haut, c'est quelques mètres, sur 2 km de
  câble. Les fils d'acier sont à vif (clairs et brillants) sur 25 cm à
  chaque bout. Le bout bas suit sa rame quand elle tire dessus en
  reculant ; un câble ne se pousse pas, donc si la rame continue de
  monter sur son élan, le bout reste où il est.
- **Le câble se détend** : toute la longueur retombe des galets sur la
  longrine en 0,18 s (chute libre de 16,4 cm). Elle s'y pose en
  serpentant doucement, avec des boucles plus larges près des bouts
  fouettés. Le tube du câble a maintenant un anneau tous les 2 m (avant,
  il était droit d'un galet à l'autre) ; descente et ondulation sont
  calculées dans le shader.
- **L'autre rame reste clouée** par son parachute, et son brin ne défile
  plus. Côté PC, la rupture n'était même pas transmise à la vue 3D : la
  rame d'en face continuait en miroir, le câble restait intact. Le PC
  envoie maintenant `cable_rupture` et la position figée de l'autre rame
  (`ghost_s`).
- Chiffres vérifiés dans `audit_physique/rupture_cable.sage` (onde de
  détente, chute, rétraction, arrêt de la machinerie). Nouveau banc
  `bench_rupture_3d.gd`, avec deux cas : panne avec parachute (rame
  retenue), et Défi sans urgence (la rame redescend et traîne son bout de
  câble, la machinerie reste arrêtée). Le banc son vérifie que la
  machinerie se tait. Côté PC, un test vérifie l'arrêt de la machinerie
  dans le temps prévu et l'envoi à la 3D. Captures : `shot_rupture.gd`.

**v1.15.39** — le son de la salle des machines arrive enfin sur le PC.
- « Sur la PWA il y a le son d'ambiance de la salle des machines, mais pas
  sur l'app PC : on entend les annonces, pas l'ambiance. » La cause : la
  mise à jour automatique du PC télécharge une archive allégée, et le kit
  en retirait le dossier `sons/` (`exclus_de_la_maj`), parce qu'il était
  censé ne jamais changer. Les deux boucles de la salle des machines,
  ajoutées en 1.15.34, ne sont donc jamais arrivées sur un PC mis à jour
  par l'application. En vue salle des machines, le son de cabine s'effaçait
  quand même, devant des lecteurs qui ne pouvaient pas démarrer : il ne
  restait que les annonces.
- L'archive de mise à jour contient de nouveau tout le dossier `sons/`
  (46 Mo de plus). Le programme de mise à jour remplace ce dossier en
  entier, annonces comprises, si bien que tout fichier ajouté depuis
  l'installation arrive cette fois.
- Garde-fou : si les sons de la salle manquent, la vue salle des machines
  garde le son de cabine au lieu de tout couper. Le diagnostic son signale
  `fichiers_presents`. Un test vérifie que la cabine reste audible quand
  un fichier manque.

**v1.15.38** — la rame ne tremble plus, phares sans éblouissement, roues
régulières au ralenti.
- « Tremblements excessifs de la rame quand elle roule. » Pour comprendre,
  la caméra de cabine a été relevée image par image, à 12 m/s, sur toute la
  ligne. La trajectoire elle-même ondulait : `Curve3D.sample_baked`
  interpole entre des points précuits tous les 0,5 m, et leur espacement
  est retouché à chaque segment de la courbe. Il en restait une ondulation
  de quelques millimètres. Elle donnait une accélération apparente de
  18 m/s² en médiane, alors que la vraie, dans les courbes, vaut environ
  0,1 m/s², avec des secousses de tangage entre 14 et 30 Hz. La caméra
  était accrochée au centre de la rame, à 15 m de là, et ce bras de levier
  amplifiait chaque écart d'orientation.
- `transform_at` lit maintenant une B-spline cubique uniforme. Elle est
  construite sur des points pris tous les 1 m, chacun moyenné sur 0,4 m
  pour gommer l'ondulation des points précuits. La courbe obtenue est
  continue jusqu'à l'accélération. Résultat : accélération apparente de la
  trajectoire 18 → 1,2 m/s² (le reste est l'arrondi des flottants
  32 bits à 3 km de l'origine), tangage parasite 0,36 → 0,04 °/s. Tous
  les bancs 3D passent.
- La caméra, les phares et le poste de conduite sont maintenant portés par
  la voiture de tête, comme la coque. La caméra se déplaçait jusqu'à 39 cm
  en travers et 9 cm en hauteur par rapport à la caisse dans les courbes.
  Elle est désormais fixe au millimètre.
- « Le halo central des phares fait un reflet aveuglant. » Le phare avait
  une énergie de 14, un cône de 38° concentré sur l'axe et une atténuation
  de 0,4, soit presque aucune perte avec la distance. Il surexposait le fond
  du tunnel pile au point de fuite. Captures à l'appui (`shot_phares.gd`,
  qui accepte des réglages en argument), le nouveau réglage est : énergie 5,
  faisceau plus homogène, atténuation 0,8, cône de 32°, phare braqué 6°
  vers la voie. La luminance au centre de l'image baisse de 65 % et la voie
  reste éclairée.
- « Au ralenti à l'arrivée, la rotation n'est pas complètement fluide. »
  La vitesse physique est parfaitement régulière : 0,75 m/s constants, sans
  à-coup. La cause est ailleurs. L'angle des roues et la phase du câble
  s'accumulaient sans fin, environ 1 700 rad et 3,5 km par trajet, et
  passaient au processeur graphique en flottants 32 bits. À 3 000 rad, le
  pas de ces flottants vaut 15 % du pas d'une image à 0,2 m/s. Ils sont
  désormais ramenés dans leur période, 2π pour les roues et 0,45 m (le pas
  du toronnage) pour le câble, ce qui ne change rien à l'image. Le banc
  vérifie qu'ils restent bornés après 4 km.
- La caméra de la salle des machines refaisait à chaque image son lancer de
  rayon (jusqu'à 500 pas) et l'écorché, même immobile. Ils ne sont refaits
  que si la vue bouge. Dans Chromium, la vue salle des machines passe de
  4,7 à 3,2 ms par image.

**v1.15.37** — la PWA coûte deux fois moins par image, roues dans le bon
sens, cabine dézoomée.
- « Ça saccade toujours le défilement du tunnel. » Pour mesurer au lieu de
  deviner, la PWA tourne maintenant dans Chromium sur le vrai processeur
  graphique du NAS (Radeon 740M), à la définition de l'iPad (2752 × 2064)
  et avec son agent utilisateur : conduite d'essai, durée de chaque image,
  profil du processeur. Une image coûtait 6,6 ms sur le fil principal
  (9,6 ms au 99ᵉ centile). Sur l'iPad, Safari est plus lent : on frôlait
  les 16,7 ms, d'où une image en retard de temps en temps.
- Cause n° 1, 13 % du temps : le moteur Web de Godot dessine dans un
  tampon hors écran puis le recopie dans la page à chaque image. La copie
  commence par deux lectures d'état qui attendent le processeur graphique,
  et elle oblige le navigateur à conserver l'image (`preserveDrawingBuffer`).
  `web_patch.py` retouche l'export pour dessiner directement dans la page.
  Le rendu est identique : cabine, vue extérieure et salle des machines
  ont été vérifiées sur captures.
- Cause n° 2 : les deux grands panneaux du HUD (console du bas et salle des
  machines) représentaient environ 220 appels de dessin et 1 500 éléments
  2D à chaque image, pour un contenu qui ne change que 15 fois par seconde.
  Ils sont maintenant rendus dans une image intermédiaire, à la définition
  réelle de l'écran pour que le texte reste net. Celle-ci n'est redessinée
  qu'à leur cadence, avec un décalage entre les deux panneaux.
- Cause n° 3 : la rame comptait 403 objets 3D (456 surfaces). Les pièces
  fixes de chaque voiture sont fusionnées par matériau (`MeshMerge`) ; les
  roues, les vantaux et les feux restent animés. On passe à 169 surfaces
  pour la rame pilotée et de 286 à 137 pour la rame d'en face. Les vitres
  ne sont pas fusionnées, pour que le tri de la transparence reste juste.
- Résultat dans Chromium : 3,2 ms par image au lieu de 6,6 (5,2 ms au
  99ᵉ centile au lieu de 9,6). Reste à surveiller : un à-coup unique de
  50 à 100 ms quand un matériau apparaît pour la première fois (compilation
  de son shader par le navigateur).
- Roues de la salle des machines : elles tournaient avec v × sens de
  marche, une valeur toujours positive en marche. Elles tournaient donc
  toujours dans le même sens, qu'on monte ou qu'on descende, avec la
  rame 1 ou avec la rame 2. Le sens suit maintenant la rame 1 : son brin
  entre par le haut de la roue aval quand elle monte (`v_rame1`). La règle
  s'applique à la 3D, au panneau du HUD et aux poulies du PC. Le banc
  vérifie les quatre cas (rame 1 ou 2, montée ou descente).
- Vue cabine : champ de vision porté de 70 à 78° (« on dirait que t'as
  zoomé »).
- Outils : `tests/web_perf_export.sh` (export instrumenté, option
  `--masquer=hud,cabin,…` pour mesurer un groupe), `tests/web_perf.py` et
  `web_perf_stats.py`, `tests/web_profile*.py`, et `shot_cabine.gd`
  (captures avec ou sans fusion, `--sans-fusion`). `perf_groupes.gd`
  compte maintenant aussi les appels de dessin, les objets et le HUD.

**v1.15.36** — le son revient dans la PWA sur Android.
- Retour d'un utilisateur : « 0 son sur la PWA sur Android ». Reproduit dans
  Chromium, avec l'agent utilisateur d'Android et la sortie son enregistrée
  sur un serveur audio virtuel. La 1.15.35 donnait un silence numérique
  total, la 1.15.33 jouait normalement (ambiance −44 dB, buzzer −23 dB).
  La cause : le bus audio « Cabine », créé à l'exécution par la 1.15.34
  pour effacer le son de cabine en vue salle des machines. Sur Chrome, la
  PWA joue ses sons en échantillons Web Audio, et ce bus ajouté en cours
  de route rendait toute la sortie muette. Le Safari de l'iPad, qui mixe
  lui-même, n'était pas touché.
- Plus aucun bus n'est créé. Le fondu cabine ↔ salle des machines passe
  par une atténuation ajoutée au volume de chaque son de cabine (boucles,
  ventilation, croisement). Après correction, dans Chromium : ambiance
  −44 dB, buzzer −27 dB, salle des machines −24 dB en vue O. Le banc
  vérifie qu'aucun bus n'est créé.
- Au passage, le script de rapports d'erreur de la PWA ne s'exécutait plus.
  Sa parenthèse « abort\( » perdait son antislash à l'export, ce qui
  rendait l'expression régulière invalide. Elle est remplacée par
  « abort[(] », et les rapports d'erreur de la PWA fonctionnent de nouveau.
- Outil : `tests/pwa_son_chromium.py` ouvre la PWA dans Chromium, clique,
  appuie sur des touches et laisse enregistrer la sortie son.

**v1.15.35** — fluidité de la 3D, roue aval dégagée, frein à bande.
- « Le défilement du tunnel saccade » dans la PWA, ainsi que la rotation en
  vue salle des machines. La vidéo d'écran de l'iPad (120 Hz) montre qu'une
  image sur neuf arrive en retard : 25, 33 ou 42 ms au lieu de 16,7 ms. Le
  script n'est pas en cause : sans rendu, la scène tourne à plus de 4 000
  images par seconde. Le dessin, lui, l'était : 1,72 million de triangles
  par image en vue cabine.
- La cause : les éléments répétés le long de la ligne (joints annulaires du
  tunnel, escalier de service, blochets, galets) formaient chacun UN bloc
  couvrant 3,5 km. Godot ne peut pas écarter un tel bloc, donc la carte
  graphique traitait à chaque image toute la ligne, derrière la caméra
  comprise. Les seuls joints pesaient 936 000 triangles.
- La correction : ces éléments sont découpés en tronçons de 100 m, que
  Godot écarte hors champ. Les petits détails s'effacent au-delà de 150 à
  500 m. Les joints passent de 480 à 192 triangles, et les roues de la rame
  d'en face ne sont plus dessinées au-delà de 150 m. Au même endroit (vers
  1 450 m, à 12 m/s), l'image passe de 1,72 million à 357 000 triangles,
  soit 79 % de moins.
- « Dans la roue aval, une sorte de mur en béton ». Trois éléments
  traversaient la roue : la fin du caisson de la gare haute, la dalle de
  voie et la longrine du câble. Le caisson de la gare, dont le sol est à
  −2,65 m, s'étendait jusqu'au bout de la voie, au-dessus des 2,6 premiers
  mètres de la salle des machines. Désormais, ses derniers anneaux
  s'arrêtent sous la dalle ; la dalle de voie et la longrine s'arrêtent au
  bord de la fosse ; la dalle du hall et le plafond de la salle sont
  découpés autour de la roue. Le banc vérifie maintenant, sur toute la
  surface des triangles, que rien ne traverse la roue. Il détecte bien
  l'ancien défaut.
- Frein de roue : les étriers entraient dans la jante. Une première
  correction avait ajouté un disque déporté, mais l'utilisateur a précisé que c'est
  « une bande métallique sur laquelle les freins appuient, pas une
  excroissance ». La photo DSCN3579 le confirme. La joue extérieure de
  chaque roue est donc une bande d'acier affleurante. Deux étriers à vérin
  appuient dessus sous la roue, depuis l'extérieur, sur leur bâti vert, et
  le carter rouge s'interrompt à leur droit.
- Vérifié : tous les bancs passent, 53 tests aussi. Le rendu réel des freins
  et de la roue aval a été contrôlé.

**v1.15.34** — son de la salle des machines, fin du silence d'ambiance PC.
- Demande d'un utilisateur : le son de la vue salle des machines doit venir de la
  vidéo « [FUNI284] Funiculaire du Perce-Neige, Tignes (marche complète à
  12 m/s) ». Elle a été filmée en août 2013, caméra fixe en gare haute sur
  la roue aval, et publiée par la chaîne « Transports câblés ». Sa machinerie
  donne une raie très nette, proportionnelle à la vitesse : 196 Hz à 12 m/s,
  soit 9,8 fois la rotation du moteur. Deux boucles sans couture en sont
  extraites : la salle au repos (22 s) et la machinerie à 12 m/s (16 s).
- La machinerie est jouée à la hauteur v/12, avec la loi de niveau mesurée
  sur l'enregistrement (`son_salle_machines.sage`) : amplitude ∝ (v/12)^0,42,
  +4,7 dB sur la salle au repos à 12 m/s. La hauteur est bornée à 3 m/s,
  parce que le lecteur de Qt décroche sous un débit de 0,22. En dessous, la
  machinerie passe 6 dB sous la salle au repos, donc l'écart ne s'entend
  pas. En vue salle des machines, le son de la cabine s'efface en 0,35 s.
  Le bus « Cabine » de la PWA sert à ce fondu.
- **Vraie cause du « silence total entre 0,2 et 1 m/s en décélération »**
  sur PC, enfin trouvée. C'est un bogue de Qt 6.11, reproduit sur un vrai
  serveur son : dès qu'un QSoundEffect joue à volume EXACTEMENT nul, tous
  les autres deviennent muets (−140 dB). Sous 1 m/s, la boucle de croisière
  jouait à volume 0 jusqu'à son arrêt à 0,2 m/s. Les rapports de diagnostic
  du PC d'un utilisateur l'affichaient déjà : « croisière : joue, volume 0 » à
  0,74 m/s. Tous les QSoundEffect passent par une sous-classe qui garde un
  plancher de 0,0001, soit −80 dB, inaudible. La correction de la 1.15.30
  reste valable : elle atténue selon le niveau réel du clip de freinage.
- Au passage, on lit sur l'enregistrement réel une accélération de
  0,24 m/s² entre 6 et 11 m/s et un freinage de 0,43 m/s² entre 11 et
  3 m/s. Le simulateur utilise 0,30 m/s² en accélération. Rien n'est
  modifié, c'est noté pour information.
- Vérifié :
  - PC, sur une vraie sortie son : la raie enregistrée suit la vitesse à
    1,5 % près (médiane), la salle au repos reste audible, aucun trou ;
    +4,3 dB à 12 m/s (réel : +4,7).
  - PWA : banc `bench_son_salle_3d.gd`.
  - 53 tests, dont la non-régression du volume nul.

**v1.15.33** — parcours du câble dans la salle des machines, câble animé.
- Parcours décrit par un utilisateur, appliqué tel quel. Les deux roues sont
  ALIGNÉES latéralement, chacune avec une gorge gauche et une gorge droite,
  aux mêmes x que les deux brins de la voie. Vu vers l'amont :
  1. Le câble de la rame 1 entre sur le haut de la roue aval, gorge gauche.
  2. Il descend en bas de la roue amont, s'y enroule côté gauche et sort
     par le haut.
  3. Il descend en bas de la roue aval, s'enroule côté droit et sort par le
     haut.
  4. Il redescend en bas de la roue amont, s'enroule côté droit et sort en
     haut.
  5. Il passe sur deux galets au-dessus du sommet de la roue aval, entre les
     butoirs bleus, et file vers la rame 2.
- Mesures, calculées dans `salle_machines_cable.sage` :
  - l'enroulement total vaut 773° ;
  - aucun brin ne se décale latéralement, sauf le passage de la gorge
    gauche amont à la gorge droite aval (2,7°) ;
  - au croisement, 68 mm séparent les câbles ;
  - le brin de sortie passe 34 mm au-dessus des joues de la roue aval ;
  - ses galets gardent 23 mm de jeu avec la roue ;
  - il redescend ensuite à 1° jusqu'au dernier galet du tunnel.
  Dans le tunnel, le brin de la rame 2 remonte donc de 12 cm à la fin de
  voie pour rejoindre ces galets.
- « Les câbles ont l'air figés dans la salle des machines alors que ça
  tourne ». Le câble de la salle reçoit le même shader à torons que celui
  du tunnel, et il défile au pas de la jante. Le sens de rotation des roues
  était inversé quand on conduisait la rame 2 ; il suit désormais toujours
  la rame 1.
- Vérifié par le banc `bench_salle_machines_3d.gd`. Il contrôle les roues
  alignées, le jeu du brin au-dessus de la roue aval et celui des galets. Il
  contrôle aussi la position du dernier galet du tunnel, le raccord du brin
  de la rame 2 et le défilement du câble. Tous les bancs passent, 49 tests
  aussi.

**v1.15.32** — lacunes de l'aiguillage d'après les photos, roue amont
remontée.
- Retour d'essai sur le rendu de la 1.15.31 : les deux lacunes entourées
  étaient « à améliorer au vu des photos ». Les gros plans d'Hakone et de
  la photo d'un utilisateur montrent que les deux bouts de rail sont PLIÉS pour
  courir côte à côte, parallèlement au câble, qui file droit dans le couloir
  entre eux. Dans la 1.15.31, les bouts suivaient la ligne de la roue et le
  câble les coupait en biais. Désormais, chaque bout arrive par un coude
  franc (3,6°) depuis la ligne de la roue, puis longe le câble à 8 cm sur
  1 m de chevauchement. Les bouts sont coupés francs avec un chanfrein,
  posés sur des plaques d'appui boulonnées, et une tôle de glissement sombre
  court sous le câble d'un coude à l'autre, 12 mm sous lui.
- Salle des machines, demande d'un utilisateur : « remonter la roue motrice amont
  pour que la pente entre le sommet de la roue amont et celui de la roue
  aval soit celle de la voie en gare amont ». La roue amont est remontée
  d'1 m : les deux sommets sont alignés sur la pente de la voie. Le brin de
  sortie quitte désormais la roue amont par son sommet, au niveau de la
  voie, et file droit jusqu'à la voie. La batterie de galets en courbe
  disparaît, remplacée par deux galets porteurs. La roue amont dépasse de
  30 cm du sol du hall derrière les butoirs, dans la fosse prolongée, et un
  garde-corps jaune l'entoure. La salle perd 1 m de hauteur, et
  l'enroulement total passe de 780° à 774° (`salle_machines_cable.sage`).
- Vérifié. Le banc `bench_aiguillage_3d.gd` contrôle les bouts parallèles
  au câble (écart nul), la roue portée partout et le câble dégagé. Le banc
  `bench_salle_machines_3d.gd` contrôle la pente A→B, nulle dans le repère
  de la voie, le brin de sortie au niveau de la voie, et la roue amont dans
  la fosse. Tous les bancs passent, 49 tests aussi.

**v1.15.31** — aiguillage Abt : les bouts de rail qui manquaient.
- Retour d'essai : « il manque des bouts de rail dans l'Abt, renseigne-toi
  et regarde bien les photos ». Sources : Wikipédia DE « Abtsche Weiche »
  (rails extérieurs sans lacune ; rails intérieurs à langues fixes, avec des
  lacunes pour les boudins, pour le câble et pour la pince du frein de voie)
  et photos Wikimedia d'Hakone, de la Polybahn de Zurich et d'Oberweißbach.
- Chaque rail intérieur commence désormais par une **langue** qui naît dans
  la voie unique, 4 m avant la fourche, contre le rail extérieur opposé (le
  boudin de l'autre rame passe entre les deux), puis s'écarte avec la voie.
  Là où le câble de la rame opposée traverse, le rail est **coupé** : la
  langue finit en lame d'un côté du câble, un second bout décalé repart de
  l'autre côté, et les deux se chevauchent sur 1,1 m ; la roue plate (24 cm)
  porte sur l'un puis sur l'autre. Ce second bout revient sur la ligne de
  la roue, croise l'autre rail intérieur sur le cœur en X à 27,5 m, et court
  tout l'évitement. La v1.15.29 ne dessinait qu'un rail continu troué sous
  la tête, qui n'existe pas.
- Blochets et socles suivent les nouveaux bouts ; les galets de déviation
  à 4,5 m, qui gênaient les langues, sont retirés. La lacune pour la pince
  du frein de voie n'est pas dessinée : sa position sur le Perce-Neige est
  inconnue.
- Vérifié par le banc `bench_aiguillage_3d.gd`. La roue plate est portée
  partout, l'ornière du boudin reste libre, le câble ne touche aucun bout de
  rail, et aucun galet n'est posé sur un rail. Tous les bancs passent,
  49 tests aussi.

**v1.15.30** — ambiance PC : fin du « silence » sous 1 m/s en décélération.
- Les deux rapports de diagnostic arrivés du PC d'un utilisateur le 30/09 (Windows 10,
  Qt 6.11) ont tranché : les boucles d'ambiance jouaient bien (Qt : en
  lecture, aucune relance du chien de garde), mais à 0,136 de volume, soit
  plancher de fluage 0,45 × atténuation sous le clip de freinage réel 0,55
  × atténuation sous l'annonce 0,55. Or ce clip de freinage (20 s) est fort
  pendant 4 s puis quasi muet (−29 dBFS, contre −12 pour l'ambiance) : on
  étouffait l'ambiance sous un clip qu'on n'entendait plus.
- L'atténuation sous un clip réel suit désormais le niveau RÉEL du clip,
  mesuré par tranches de 250 ms au lancement : pleine à −20 dBFS et
  au-dessus (le clip porte le bruit moteur, on ne l'entend pas en double),
  nulle à −30 dBFS et en dessous. Au point relevé sur le PC (0,74 m/s,
  clip à 16 s), l'ambiance repasse de 0,136 à 0,25 sous l'annonce, 0,45
  sans annonce. Le rapport de diagnostic donne aussi le niveau du clip.
- Tests : `tests/test_son.py` plantait sur la CI depuis la 1.15.25
  (QtMultimedia absent du runner) ; les tests du lecteur s'y sautent, ceux
  qui lisent les WAV y tournent. Trois tests rejouent le relevé du 30/09.
  49 tests.

**v1.15.29** — aiguillage Abt dessiné, câble tendu entre les galets, vue
salle des machines.
- Demande d'un utilisateur, photo d'un aiguillage Abt de funiculaire à l'appui (« ce
  n'est pas celui du funiculaire mais le principe est le même ») :
  l'intérieur des deux aiguillages de l'évitement est dessiné. Rails
  extérieurs continus ; chaque rail intérieur naît 9 m après la fourche,
  contre le rail extérieur opposé, là où la lacune laisse passer le boudin
  de l'autre rame (nez en rampe, pointe écartée) ; les deux rails intérieurs
  se croisent en X à 27,5 m sur un cœur coulé (semelle sombre, déplacée :
  elle était 8 m trop tôt et à mi-hauteur des rails) ; à 17 m, le câble de
  la rame opposée traverse le rail intérieur par une fenêtre (âme et patin
  découpés sur 1,6 et 3,7 m, tête renforcée au-dessus du câble, 3 cm de jeu).
  Galets de l'aiguillage placés à l'écart des fenêtres ; galets de déviation
  inclinés à moyeu rouge du côté intérieur du coude du câble. Les blochets
  des deux voies ne se superposent plus : socles étroits sous les rails
  intérieurs dans l'aiguillage.
- « Normalement en courbe, le câble va en ligne droite entre les galets » :
  le câble n'épouse plus la courbe de la voie. Il est tendu d'un galet au
  suivant et ne change de direction qu'aux galets ; dans la grande courbe
  (R ≈ 460 m), la corde passe 4,9 cm à l'intérieur de l'arc à mi-portée.
  Le câble repose exactement dans la gorge de chaque galet, et l'inclinaison
  des galets en courbe découle de l'effort (tension contre poids : 73 à 78°
  requis, plafonnée à 32° pour que les deux galets d'une paire ne se
  touchent pas).
- Nouvelle vue 3D, demande d'un utilisateur : la **salle des machines**, caméra fixe
  par rapport à la gare amont (elle ne suit pas le train), qui tourne dans
  tous les sens autour des deux roues, zoome, et se déplace (clic droit, ou
  deux doigts). Elle reste dans la salle et le hall, recule si elle finirait
  dans une machine, et efface la dalle quand on passe au-dessus. La touche
  `O` et le bouton VUE font le tour cabine → extérieure → salle des machines.
- Les 16 photos de visite d'un utilisateur n'ont pas donné l'écart entre les deux
  roues, car aucune ne les montre ensemble. La plaque du réducteur confirme
  la vitesse maxi : 55 tr/min × π × 4,16 m = 11,98 m/s. Le secours
  hydraulique entraîne le câble à 2,0 ou 1,3 m/s. Le pupitre donne les
  contrôles d'entrée en gare, 8 m/s puis 1,4 m/s, et le simulateur les
  respecte. Tout est consigné dans `SOURCES.md`, lignes 23f à 23i.
- Vérifié : banc `bench_aiguillage_3d.gd` (aucun contact câble-rail hors
  des 4 fenêtres, aucun galet sur un rail, 16 galets de déviation), captures
  en vrai rendu Godot sans GPU (`shot_aiguillage.gd`,
  `shot_salle_machines.gd` sous Xvfb + Mesa), tous les autres bancs, 46 tests.

**v1.15.28** — carter rouge fixe autour des roues, ouvertures plus arrondies.
- Précision d'un utilisateur : « le truc rouge autour de la poulie ne tourne pas, il
  protège le câble ; le câble doit être dedans, et il faut l'interrompre pour
  laisser sortir le câble ». Le rouge est désormais un **carter fixe** (tôle
  extérieure et deux flasques, sur deux pieds) qui coiffe la jante ; la roue,
  jante et joues comprises, est jaune et tourne seule. Le carter est ouvert
  là où le câble entre et sort, calculé depuis les points de tangence (le
  brin quitte le rayon du carter à environ 22° du point de contact) : tout
  le dessus de la roue aval entre les butoirs, son retour depuis la roue
  amont, et côté roue amont les arrivées, le départ vers la roue aval et la
  sortie vers la batterie.
- Ouvertures du voile aux coins nettement plus arrondis (bout extérieur en
  arche, bout intérieur en ogive), comme sur la vidéo de 2011.
- Écart entre les deux roues **non mesuré** : aucune photo trouvée ne les
  montre ensemble (visite de 2011, reportage de 2015, vidéo) ; la position
  reste celle du tracé calculé (entraxe 6,7 m, roue amont 1 m plus bas).

**v1.15.27** — roues d'entraînement redessinées d'après les photos de flanc.
- Retour d'essai : « tu n'as pas trouvé des photos des roues vues de flanc,
  pour avoir le bon design des ouvertures ? ». Trouvées : la visite de la
  salle des machines du 20 juin 2011 sur le forum remontees-mecaniques.net
  (récupérée par la Wayback Machine, le forum bloque les accès
  automatiques), et la vidéo YouTube de la poulie motrice qui l'accompagne.
- Les roues ont une **jante rouge épaisse** (joues comprises) et un **voile
  jaune évidé de douze ouvertures en pétales** : arrondies côté jante,
  pointues côté moyeu, séparées par des bras larges. Les quatre trous ronds
  de la v1.15.26 étaient une invention. Piste de frein en acier juste sous
  la jante, comme sur la photo des freins.
- Voile construit par secteurs (moitiés sans trou triangulées par
  `Geometry2D`), parois des ouvertures extrudées.

**v1.15.26** — salle des machines de la gare amont refaite (3D, PC et PWA).
- **Deux roues d'entraînement** ∅ 4 160 mm, jaunes, voile plein, gorges
  garnies de rouge, piste de frein et étriers rouge et turquoise sur bâti vert,
  comme sur les photos du reportage remontees-mecaniques.net.
- **La roue aval affleure au niveau de la voie entre les deux bras bleus des
  butoirs** (précision d'un utilisateur). Son sommet est à −1,30 m, sous la table de
  roulement, et elle sort de la dalle de s = −0,14 à 2,04 m, les bras allant
  de −0,25 à 2,15 m. La roue amont est sous la dalle.
- **Passage du câble** : le brin gauche de la voie se pose sur le sommet de la
  roue aval, fait un huit entre les deux roues (qui tournent en sens
  inverses, deux passes par roue, 780° d'enroulement, désaxements ≤ 2,6°),
  remonte à 8,5° dans la fosse et retrouve la voie droite par une batterie de
  quatre galets entre les butoirs. Tracé déduit du principe classique (roue à
  deux gorges et seconde roue) et vérifié par SageMath :
  `audit_physique/salle_machines_cable.sage`.
- **Salle sous la dalle** : murs carrelés blancs, trois moteurs à courant
  continu bleus avec leur ventilateur, arbres sous carter grillagé jaune,
  réducteurs jaunes, paliers, centrale hydraulique des freins, armoires
  électriques, néons. Caillebotis sur la fosse derrière la roue. En vue
  extérieure, la salle devient transparente comme le tunnel.
- Banc `godot_project/bench_salle_machines_3d.gd` (cotes : affleurement,
  position entre les bras, pente du brin) et rendu hors Godot
  `tests/rendu_salle_machines.py`.

**v1.15.25** — son d'ambiance PC : chien de garde et diagnostic.
- Retour d'essai : « à la décélération, sous 1 m/s, aucun son d'ambiance,
  c'est net sur le PC ». Non reproduit sous Linux : joué sur un vrai serveur
  son et enregistré, le simulateur garde −12 à −28 dBFS pendant toute
  l'arrivée. Qt 6.11 mélange pourtant les sons de la même façon sous Windows.
- Fragilité trouvée : les deux boucles d'ambiance se fiaient à un drapeau
  « ça joue » jamais vérifié auprès de Qt. Si Windows coupe une voix
  (changement ou réveil du périphérique audio, session réinitialisée), la
  boucle de croisière est relancée au prochain arrêt, mais la boucle lente,
  seule à jouer sous 1 m/s, ne l'était jamais. Un chien de garde vérifie
  toutes les 0,5 s et relance une boucle coupée (le sifflement moteur le
  faisait déjà).
- Diagnostic : au premier passage sous 1 m/s en décélération, deux relevés
  de l'état réel de chaque lecteur (lecture, statut, volume, ducks, version
  de Qt, sortie audio) partent au point de collecte du NAS, une fois par
  session, et aussitôt si une boucle a dû être relancée. Genre
  `diagnostic_son` ajouté au collecteur.
- Tests : `tests/test_son.py` (3).

**v1.15.24** — mode Défi et son d'ambiance (PC + PWA), retours d'essai du 28/09 :
- **Consigne 0 en fin de montée** : « je mets la consigne à 0 et il accélère
  pour se jeter dans le butoir ». La consigne effective touchait 0 alors que
  la rame roulait encore à ~2 m/s, et le variateur lâchait tout (ancienne
  « roue libre à 0 » de juillet). Or depuis l'audit du 26/09, le poids du
  câble est dans la dynamique : sans câble lest, les 3,4 km de câble du
  contrepoids tirent ≈ 99 kN vers la gare haute. La rame réaccélérait donc
  jusqu'au butoir. Désormais la consigne 0 est une consigne comme une autre :
  le variateur arrête la rame et la tient, sans ramper (l'anticipation ne
  compte plus roulement et traînée à l'arrêt). Couper trop tard finit
  toujours au butoir : c'est le piège du Défi.
- **Boutons + et −** « brusques et violents » : en Défi le moteur est
  surrégimé ×1,8 mais le régulateur calculait sa commande pour le moteur
  nominal. Au-dessus de ~8 m/s la rame dépassait la consigne de 0,9 m/s (et y
  restait) et freinait à 1,1 m/s² au lieu de 0,7. Le régulateur voit
  maintenant la vraie force disponible ; côté PC, le plafond de décélération
  de confort est levé en Défi comme dans la PWA (son relâchement donnait un
  à-coup de 48 m/s³). Mesuré : 0,31 m/s² au +, 0,73 m/s² au −, à-coups
  ≈ 3 m/s³, plus aucun dépassement.
- **Rupture du câble en montée** : « la voiture ralentit et s'arrête alors
  qu'on n'a serré aucun frein ». Sur PC, la séquence d'incident prenait le
  passage par v = 0 au sommet de la course pour un arrêt et serrait le
  tambour de la gare haute, qui agit par le câble rompu. Désormais le tambour
  et l'affaissement du câble sont inopérants câble rompu, la séquence attend
  une rame vraiment tenue, et la rame redescend. Maj (parachute) l'arrête et
  la tient ; relâcher l'urgence la laisse repartir (parité PWA).
- **Son d'ambiance à basse vitesse (PWA)** : entre 0,1 et 0,4 m/s la PWA
  retirait encore 22 à 35 dB à l'ambiance, alors qu'elle devait suivre la loi
  du PC. Elle garde maintenant un plancher à −10 dB tant que le voyage est en
  cours. Sur PC, la mesure ne montre pas de coupure (boucle lente entre 0,25
  et 0,45, 8 à 13 dB sous la croisière, comme les enregistrements réels).
- Tests : `tests/test_defi.py` (4), 2 tests Défi dans `tests/test_physics.py`,
  banc `bench_defi_3d.gd` étendu (tenue à 0, fin de montée, rupture avec et
  sans urgence, boutons + et −). Manuel 1.15.24.


**v1.15.23** — les vantaux s'ouvrent toujours vers le BAS de la pente et se
ferment vers le HAUT (3D, PC + PWA). Retour d'essai : « le sens d'ouverture
n'est pas cohérent entre l'arrivée et le départ ». Les vantaux glissaient
« vers l'arrière de la caisse », or la caisse est retournée quand elle
descend (le nez mène toujours) : à la montée ils s'ouvraient vers le bas,
à la descente vers le haut, et au demi-tour ils changeaient de côté. Le
signe du glissement suit maintenant la même règle que le retournement
(`Cabin.door_slide_sign`). Le banc `bench_portes_3d.gd` vérifie les quatre
cas (rame 1/2 × montée/descente) : déplacement −1,20 m le long de la montée.

**v1.15.22** — la vue extérieure (O) reste accessible en exploitation
automatique : « je ne peux pas changer de vue avec O, c'est bloqué, mais F4
marche ». Le verrou de l'automate (qui ignore les touches de conduite) avait
deux listes blanches dupliquées, clavier et boutons du pupitre, et O manquait
aux deux. Une seule liste `AUTO_OPS_META_KEYS` (X, Échap, P, L, N, Retour,
F1–F6, O, +/−) sert désormais aux deux chemins. Test ajouté.

**v1.15.21** — exploitation automatique : les portes attendent la fin des
oscillations, le demi-tour attend la descente (PC + PWA) :
- retour d'essai : « il inverse le sens du voyage trop vite, en bas on n'a pas
  le temps de voir l'oscillation ; il faut attendre la fin des oscillations
  avant d'ouvrir les portes ». Nouvelle phase **STABILISATION** de l'automate
  PC : les portes ne s'ouvrent que lorsque l'enveloppe du rebond du câble
  A·e^(−ζωt) passe sous **2 cm** — pour la rame pilotée ET le contrepoids
  (quand on arrive en haut, c'est lui qui oscille en bas). Bornes 3 s / 30 s.
  Chiffré par SageMath (`audit_physique/stabilisation_rebond.sage`) : 17 s
  rame vide en bas, 26 s pleine, 0 s en haut. Puis **12 s** portes ouvertes
  (descente des passagers) avant le demi-tour, au lieu de 5 s. Le panneau
  d'exploitation affiche l'amplitude résiduelle (« STABILISATION ±12 cm »,
  « CP » quand c'est le contrepoids).
- PWA : le délai fixe de 15 s avant portes + demi-tour devient le même
  critère physique (< 2 cm, 3 s mini, 30 s maxi) — en bas 17 s avec une
  oscillation de 25 cm visible, en haut 3 s.
- Tests : `tests/test_exploitation_auto.py` (3), `tests/conftest.py` (charge
  `ssl` avant Qt : deux tests de mise à jour dépendaient de l'ordre des
  fichiers dans python-lab), banc `godot_project/bench_auto_3d.gd` dans les
  deux sens.

**v1.15.20** — icône partout et dry run de l'exploitation automatique :
- la nouvelle icône devient aussi l'icône du projet Godot (`icon.png`) et le
  favicon / icône Apple de la PWA (export de l'icône réactivé).
- **Dry runs** (PC avec lecteur d'annonces simulé aux vraies durées, PWA en
  headless) : arrivée puis départ en exploitation automatique, dans les deux
  sens — la séquence est cohérente (ouverture à l'arrivée, annonce, buzzer,
  vantaux 1,3 s après le début du clip, interlock à la butée, buzzer de quai,
  traction). Une incohérence corrigée au passage : sur PC l'exploitation
  automatique ouvrait les portes d'un coup à l'arrivée, sans clip ni délai,
  avant l'arrêt complet ; elle passe par la commande normale (clip, vantaux
  à 1,3 s, interlock à 2 s). Bancs : `godot_project/bench_auto_3d.gd`,
  `tests/dryrun_auto_pc.py`.

**v1.15.19** — en vue extérieure, les deux gares redeviennent
translucides : l'habillage de la v1.15.14 (parois, plafonds, poutres, fond
de la gare haute) suit maintenant la paroi du tunnel (alpha 0,22, faces
avant coupées) au lieu de cacher la rame à quai.

**v1.15.18** — le bouton « ORBITE [O] » s'appelle **VUE EXT. [O]**, comme la
vue qu'il commande (aide et README alignés).

**v1.15.17** — rapports d'incident automatiques, comme MusicOthèque :
- **PC** : au premier lancement, le programme demande l'accord pour signaler
  tout seul ses problèmes ; ensuite plantage Python, crash natif Qt, gel de
  l'interface (vigie) et preuve de vie quotidienne partent au point de
  collecte du NAS. Aide → **Signaler un problème…** envoie un signalement
  écrit avec les derniers événements du journal de bord (copie .zip sur le
  Bureau) ; Aide → case à cocher pour l'envoi automatique. Plus de ticket
  GitHub proposé au lancement.
- **PWA** : les erreurs JavaScript et les erreurs de script Godot (au plus
  trois par session) partent au même point de collecte sous le nom
  `funiculaire-pwa/<version>`.
- **Pupitre** : troisième rangée de boutons **VUE 3D [F4]**, **VUE EXT. [O]**,
  **AIDE [F1]** (rangées resserrées de 36 à 32 px pour la loger).
- **Écran d'aide en cours de voyage** : deux boutons, **REPRENDRE** (ferme
  l'aide) et **RAME / SENS…** (abandonne le voyage et revient à l'écran
  titre) — on pouvait ne plus retrouver la sélection après avoir démarré.
- **Icône refaite** d'après le vrai design : la face avant de la rame
  (calotte jaune, grand pare-brise, portes en D, TIGNES, deux phares ronds,
  tampons) dans le rond du tunnel ; `make_logo.py` produit logo.png/.ico,
  logo_64.png et les icônes PWA.

**v1.15.16** — lien de téléchargement permanent : chaque release publie
aussi l'installeur sous le nom stable `PerceNeigeSimulator-Setup.exe`, si
bien que
<https://github.com/ARP273-ROSE/perce-neige-sim/releases/latest/download/PerceNeigeSimulator-Setup.exe>
pointe toujours vers la dernière version (page : <https://github.com/ARP273-ROSE/perce-neige-sim/releases/latest>).

**v1.15.15** — écran d'accueil : bouton **COMMENCER ▶** cliquable en bas à
droite (équivaut à F1) ; tant que l'écran d'accueil est affiché, un clic
ailleurs n'atteint plus les zones de l'écran titre cachées dessous.

**v1.15.14** — gares refaites d'après les photos (les deux se ressemblent) :
parois **bleu nuit**, plafond **clair** porté par des **poutres acier
sombres** en travers tous les 2,8 m et deux pannes en long, **poteaux**
sombres le long des murs, **appliques bleues** ; quais en **caillebotis
noir** à nez de marche en tôle damier alu, avec la **bande rouge** de la gare
haute ; néons entre les poutres. Même traitement pour le fond de la gare
haute (mur « DESTINATION GLACIER ») ; hall de Val Claret en bardage bois.

**v1.15.13** — la vue 3D lancée au démarrage passait par-dessus l'écran
titre (« Godot passe au premier plan, on ne voit plus rien »). La fenêtre
native est masquée sous chaque overlay Qt par un mécanisme qui n'agit que
sur les changements d'état : quand la 3D finissait de s'embarquer pendant
l'écran titre, elle était montrée sans que le masquage soit réappliqué. Il
l'est maintenant dès la fin de l'embarquement ; la 3D apparaît au DÉMARRER.

**v1.15.12** — deux manques signalés :
- **PWA : NOUVEAU VOYAGE après une catastrophe.** Sans clavier, rien ne
  permettait de relancer un voyage après une panne catastrophique (la touche
  R existait, pas de bouton). Un bouton rouge « NOUVEAU VOYAGE » apparaît au
  centre dès que la rame est immobilisée par la panne ; il repart de la gare
  vers laquelle on allait, dans l'autre sens (comme R). Après une collision
  en Défi, l'écran de fin gardait déjà le sien.
- **PC : la vue 3D d'entrée de jeu.** Le viewer Godot démarre en arrière-plan
  au lancement quand il est disponible ; en refermant l'écran d'accueil (F1)
  on tombe directement sur la vue cabine 3D. F4 garde son cycle.

**v1.15.11** — le bouton AUTO [A] du PC fait enfin quelque chose. Il ne
faisait que basculer un drapeau que rien ne lisait. C'est maintenant le
**pilote automatique du voyage** promis par le manuel : engagé par le
conducteur, il ferme les portes après un court arrêt, arme PRÊT, donne le
DÉPART, tient 100 % de consigne et laisse l'enveloppe d'arrêt poser la rame,
puis se désengage à l'arrivée. Il appuie les touches comme le conducteur
(tous les verrous et annonces s'appliquent) et rend la main dès qu'on touche
la consigne ou un frein, sur panne, ou si l'exploitation automatique (X)
prend la ligne ; engagé après une arrivée, il inverse le sens et repart.
Plus engagé par défaut au nouveau voyage. Test `tests/test_pilote_auto.py`.

**Note physique (27/09)** — « RÉGEN » à l'arrivée en haut avec une rame
pleine : c'est le poids du câble (38 t, pas de câble lest sur le Perce-Neige)
qui, en haut, tire le contrepoids de 99 kN et l'emporte sur les 16–45 kN de
la rame pleine ; à 12 m/s constant 126–410 kW de régénération, et jusqu'à
1 MW pendant la décélération des 128 t en mouvement. Calcul Sage dans
`audit_physique/regen_arrivee_haut.sage`, détail dans
`AUDIT_PHYSIQUE_VOYAGES.md`.

**v1.15.10** — PWA : salle des machines refondue comme celle du PC. Vue en
coupe de la machinerie de la gare amont : 3 moteurs DC teintés par la
charge, réducteur, arbre, **deux poulies jaunes Von Roll** (motrice et
déviation) qui tournent à ω = v / r et s'inversent à la descente, câble en
huit qui les enlace avec un repère qui défile, LED de puissance, lectures
∅ / tr/min / vitesse câble ; en dessous les trois groupes moteurs et leurs
barres de puissance.

**v1.15.9** — historique corrigé (F3) : le funiculaire n'a pas remplacé un
téléphérique mais les **deux télécabines 4 places Grande Motte A (1968) et
B (1969)**, Transtélé / PHB ; le téléphérique de la Grande Motte (sommet
3 456 m) existe toujours au-dessus (source remontees-mecaniques.net).

**v1.15.8** — R après un arrêt en tunnel repart bien d'une gare (PC) :
- « Quand tout est cassé au milieu, R repart parfois de l'endroit où il
  est. » Cause : l'affaissement d'embarquement (v1.13) s'ancre dès que la
  rame est immobilisée hors voyage — donc aussi après l'arrêt sur panne
  catastrophique en tunnel — et `new_trip()` ne le désarmait pas : le
  premier pas de physique ramenait la rame à l'ancrage. Désarmé au nouveau
  voyage ; test de régression `tests/test_nouveau_voyage.py`.
- R relance un voyage neuf dès que la rame est **immobilisée** par une panne
  catastrophique (plus besoin d'attendre la fin des annonces d'évacuation).

**v1.15.7** — écran d'accueil refondu, passagers modélisés, phares ronds :
- **Écran d'accueil / aide (F1)** : les conseils de conduite recouvraient
  la fin de la colonne des raccourcis. Refonte : trois colonnes (Conduite,
  Cabine, Système) à une ligne par touche, description repliée si besoin,
  et les conseils dans la place qui reste — mesurée, jamais par-dessus.
  Toutes les touches y sont (PRÊT `V`, DÉPART `Z`, inversion `I`, `Début`).
- **Passagers et matériel modélisés** : silhouettes articulées (bottes,
  jambes, veste, bras, gants, sac, casque, lunettes), assises sur les
  perchoirs ou debout ; skis à spatules et fixations, bâtons à poignées et
  rondelles, surfs aux bouts arrondis. Un shader à masques colore chaque
  pièce différemment par instance, toujours en MultiMesh.
- **Phares halogènes ronds** (pas rectangulaires) dans la bande sombre
  sous « TIGNES », avec leur cerclage.
- **Roues du système Abt** : d'un côté des roues à **double boudin** qui
  enserrent le rail extérieur et guident la rame (côté gauche pour la rame 1
  en regardant vers le haut, côté droit pour la rame 2), de l'autre des
  **cylindres larges sans boudin** qui passent sur tout l'appareil de
  l'aiguillage. Le côté suit la rame et le sens de marche.
- **Roues sur le rail dans les changements de pente** : chaque voiture repose
  sur ses deux bogies (corde entre les appuis) au lieu d'être posée sur la
  tangente en son milieu — les roues décollaient sur les crêtes convexes.
- Manuel PDF et README mis à jour (nouveautés 1.15, touches).

**v1.15.6** — cabine et faces d'après les photos (retours du 27/09) :
- **Pare-brise** ramené à 1,52 × 1,78 m (mesuré sur la photo 094104).
- **Plancher en marches** : le bord bas de chaque palier affleure le
  plancher de la caisse, la contremarche de 37 cm est entière (avant, la
  moitié de chaque palier passait sous le plancher : on ne voyait que des
  biseaux). Sièges et passagers suivent.
- **Passagers selon le remplissage** : 2 assis (perchoirs) + 12 debout par
  cerceau, 126 places par voiture, le nombre affiché suit le remplissage
  déclaré (PWA et PC — le PC envoie maintenant ses effectifs au viewer,
  rame d'en face comprise). Casques, manteaux variés, **skis et bâtons
  (55 %), surfs (20 %)** tenus debout à côté. Tout en MultiMesh.
- **Phares** : la bande sombre sous « TIGNES » est en fait les deux phares
  halogènes — deux lentilles rectangulaires par face, allumage qui chauffe
  (≈ 0,3 s, passe par l'orange) et extinction qui refroidit (≈ 0,6 s) ;
  les disques des coins bas sont des tampons. Seule la face de tête est
  allumée.
- **Plaque** du bas du pare-brise : « FUNICULAIRE / PERCE NEIGE 1 » ou
  « 2 » selon la rame pilotée (l'autre rame porte l'autre numéro).

**v1.15.5** — câble et galets descendus, galets inclinés dans l'évitement :
- le câble était à −0,99 m (table de roulement −1,24, fond de caisse −1,16) :
  câble et galets entraient dans le dessous des rames. Le câble est
  maintenant au niveau des blochets (4 cm au-dessus de leur dessus), les
  galets s'enfoncent dans la longrine, les équerres ne dépassent que de
  quelques centimètres ; la roue aval de la gare haute suit.
- dans l'évitement, chaque voie s'écarte de l'axe : sa courbure propre
  incline maintenant les galets, dans le même sens qu'en ligne — vers
  l'extérieur à l'entrée, contre-courbe au milieu, retour à la réunion.

**v1.15.4** — retours d'essai du 27/09 :
- **Paroi du tunnel** : ce n'étaient pas des dalles de béton. Revêtement
  lisse, clair, légèrement brillant comme sur la vidéo cabine ; les joints
  en quinconce disparaissent, il ne reste que de fines lignes circulaires.
- **Gare haute** : la machinerie est sous terre. De la gare on ne voit plus
  que le sommet de la grande roue aval qui émerge d'une fente du sol au bout
  de la voie (les deux brins passent dessus et plongent) ; la salle des
  machines (poulie motrice, moteurs) est construite sous la dalle, et la
  salle de gare se termine par le mur en bardage bois « DESTINATION
  GLACIER » de la photo 095119.
- **Vue cockpit** : plus de tache blanche de reflet sur le pare-brise (la
  vitre n'est plus éclairée, c'est une teinte).
- **Évitement Abt** : les deux ronds orange aux fourchements sont retirés.

**v1.15.3** — mise à jour automatique, portes, poste :
- **Mise à jour automatique (PC)** : elle ne marchait « pas du tout ». Le
  paquet installé par le Setup passait encore par l'ancien mécanisme (échange
  d'un .exe PyInstaller vérifié par SHA256SUMS), dont les releases ne
  publient plus les fichiers ; en repli il recopiait quelques .py depuis le
  dépôt sans le fichier VERSION ni le viewer 3D. Le programme se met
  maintenant à jour comme MusicOthèque : archive ZIP téléchargée et extraite
  par lui-même (pas de SmartScreen), **viewer 3D compris** (~30 Mo par
  version, les sons restent en place), redémarrage proposé. Verrou
  `PerceNeigeSimulatorEnCours` lu par l'installeur. **Une installation du
  Setup 1.15.3 est nécessaire une fois** ; ensuite tout est automatique.
- **Portes calées sur le son (PC + PWA)** : séquence en série annonce →
  buzzer (7 s) → clip de fermeture (7 s), et les vantaux partent 1,3 s après
  le début du clip pour buter à 5,3 s (le « clac » de fin de course, lu dans
  l'enveloppe du son). Sur PC, l'interlock basculait 3 s après la commande,
  en pleine annonce, et le viewer fermait 11 s avant le bruit ; dans la PWA,
  buzzer et clip jouaient ensemble. Le PC envoie au viewer l'état des
  vantaux, pas l'interlock.
- **Porte ouverte** : un joint de hublot flottait dans la baie (la doublure
  y est ouverte, le vantail est une pièce à part).
- **Poste** : le pare-brise est sur la calotte, presque au nez — la caméra
  restait à 2,1 m de la vitre. Elle passe à ~1 m, pupitre contre la doublure,
  champ 70° ; pare-brise élargi à 1,64 m (≈ 47 % de la face sur la photo
  094104) et rehaussé. Plancher, plafond, siège, moniteur et équipements du
  montant gauche suivent sans sortir de la calotte.

**v1.15.2** — champ de vision du cockpit : la caméra était à 2,3 m
derrière un pare-brise de 1,4 m (22° de champ, « la vitre est trop
petite ») ; elle passe à ~1,8 m de la vitre avec le pupitre contre son bas
comme sur la photo 095119 (moniteur, siège, plancher, plafond, mains
courantes suivent), champ vertical 78°. **Joints noirs intérieurs** sur la
doublure autour du pare-brise et des hublots : ils recouvrent le crénelage
des découpes, vu de près (« c'est pixelisé le bord »).

**v1.15.1** — pas de fosse en haut, seulement en bas (retour d'essai) : la
dalle, les blochets et l'escalier vont jusqu'au bout à Grande Motte,
butoirs bleus seuls.

**v1.15.0** — le tunnel d'après les vidéos cabine (2026-04-26 et HD) :
- **Anneaux de voussoirs** de la section au tunnelier (257 → 3 420 m) :
  joints circulaires tous les 1,4 m et joints longitudinaux en quinconce,
  comme les bagues visibles sur toute la vidéo.
- **Galets blancs** : les galets du câble sont en polymère clair, la chose
  la plus visible du tunnel — ils étaient en fonte sombre.
- **Canalisation grise en voûte, côté droit**, et **joints horizontaux des
  banches** dans la galerie carrée de Val Claret.
- **Évitement Abt** : grandes **poulies horizontales orange** de renvoi du
  câble aux deux fourchements (hd_278), plaques de cœur de croisement (les
  roues extérieures à double boudin guident, les intérieures sont plates
  et franchissent le cœur ; le câble du véhicule opposé passe dans un trou
  de la voie intérieure — dossier remontees-mecaniques.net), réglettes
  lumineuses supplémentaires dans la chambre. Tout en MultiMesh.

**v1.14.4** — galets plus inclinés, gares détaillées :
- **Galets** : inclinaison dans les virages doublée (× 8 au lieu de × 4,
  plafond 32° au lieu de 15°).
- **Gares** (photos 093522 / 094104 en bas, 095509 / 095443 en haut) : une
  **fosse sous la voie** aux deux bouts (fond en caillebotis, parois béton,
  cornières de rive, les rails passent sur des longrines, la dalle et les
  blochets s'arrêtent) ; en haut, **deux grandes poulies de renvoi** du
  câble vers la machinerie (Ø 1,6 m, une par brin) et une petite, ruban
  « 1000 VOLTS » ; en bas, une chaîne de sécurité. Le butoir rouge générique
  est remplacé aux deux gares par les **butoirs bleus** à tête bois de la
  photo (deux poutres-caissons au niveau du châssis).

**v1.14.3** — le cockpit enfin *dans* la rame :
- En vue cabine, la coque n'était pas dessinée : on voyait le tunnel de
  tous côtés, sans montants, sans encadrement de pare-brise, sans hublots.
  Elle reste maintenant **visible**, avec une **doublure intérieure crème**
  (tube et calotte, 5 cm en retrait) percée aux hublots, au pare-brise et
  aux baies de portes — les vantaux fermés se voient de l'intérieur, les
  hublots donnent sur le tunnel. **Pare-brise quasi clair** pour la cabine
  pilotée (α 0,16 au lieu de 0,62).
- **Plancher en gradins** (vidéo cabine) : un palier horizontal par
  cerceau sur la pente moyenne de 26,5 %, contremarches alu de 35 cm ;
  sièges, passagers, potelets et siège conducteur posés sur leur palier.

**v1.14.2** — galets du câble dans les virages : ce n'est plus l'axe de
la paire qui penche (un galet finissait plus haut que l'autre) — le
**support reste horizontal** et **chaque galet est incliné dans son
support**, les deux à la même hauteur, comme en vrai.

**v1.14.1** — retours d'essai : l'escalier du tunnel n'a **pas de rambarde**
(potelets et câble retirés, `walkway_handrail` pour les remettre) ; les
**portes s'ouvrent des deux côtés** en gare.

**v1.14.0** — portes qui coulissent, escalier du tunnel, poste enrichi :
- **Portes coulissantes animées** : chaque vantail est une pièce séparée
  (cerceau sous 54° depuis le sommet, hublot compris) qui se **déboîte
  de 8 cm puis glisse de 1,20 m** vers l'arrière en 2,5 s, côté quai
  seulement (les quais sont à −X du repère voie), à l'ouverture comme à la
  fermeture. Portes placées hors des échancrures de bogie (W W D W W D W D
  W W, bogies à 2 m des extrémités).
- **Premier cerceau jaune avec son hublot**, comme sur la photo 095438.
- **Tunnel** (vidéo cabine `20260426_094202.mp4`) : **escalier métallique
  de service à droite en montant** — marches horizontales tous les 0,45 m
  (13 cm de dénivelé à 30 %), deux limons, potelets tous les 3 m et câble
  main-courante — et boîtiers gris sur le mur gauche, côté des gros câbles.
  Tout en MultiMesh (≈ 25 000 instances, 5 appels de dessin).
  `walkway_side` permet de le passer à gauche.
- **Poste** (photos 095119 / 094402 / 094413) : deux coups-de-poing rouges
  à gauche de l'écran, combiné à l'extrémité gauche, étiquettes « PORTES
  1 à 6 / 7 à 12 / ÉCLAIRAGE / CABINE », pastille rouge à droite du tube,
  **tablette-horloge vivante** sur le montant gauche (heure réelle), panneau
  latéral beige à quatre boutons, levier et boîtier rouge, grille de
  ventilation à lamelles.

**v1.13.7** — flancs refaits d'après les photos 095433/095438/094135 :
- La caisse est une suite de **cerceaux de 1,30 m** séparés par un joint
  sombre **en creux** (plus de nervure saillante), dix par voiture, chacun
  percé d'**un hublot haut et étroit** : 0,75 m de large, ~1,5 m d'arc, du
  dessus des assises (0,6 m du plancher) à la courbe du plafond (2,05 m),
  extrémités très arrondies (r = 0,28). Trois portes par face (source CFD),
  vantail unique de la largeur d'un cerceau avec un hublot plus étroit
  (0,60 m), disposées W D W W D W W D W W.

**v1.13.6** — face avant et hublots corrigés d'après les photos :
- **Face avant** : seul le pare-brise est vitré. Les panneaux en D de part
  et d'autre sont les **portes d'évacuation, jaunes pleines**, avec liseré
  sombre, poignée et serrure (erreur de lecture de la v1.13.3 corrigée).
- **Hublots des flancs** : rectangles à **grands arrondis** (r = 0,25 m,
  ~1,0 × 1,1 m, au-dessus de la ceinture) au lieu de rectangles chanfreinés
  d'une cellule ; même technique que le pare-brise (découpe de la tôle,
  joint caoutchouc noir, vitre lissée à fleur de tôle), grille du tube
  affinée (2,5°, 10 cm) sous les panneaux vitrés.
- L'articulation verticale aux changements de pente est incluse depuis la
  v1.13.5 (chaque voiture prend la tangente 3D de la spline à sa propre
  abscisse, donc son propre tangage).

**v1.13.5** — les deux voitures s'articulent, les roues tournent sur les
rails :
- **Articulation** : la rame n'est plus un bloc rigide de 32 m. Chaque
  voiture est un nœud posé **sur la spline à sa propre abscisse** (s ∓ 8 m)
  avec sa propre orientation, replacé chaque frame ; l'intérieur (plancher,
  plafond, bandeau LED, sièges, passagers, mains courantes) est scindé par
  voiture et suit. Pupitre, siège conducteur, caméra et phares restent
  rigides avec la cabine (c'est le repère de la vue). Le soufflet suit la
  voiture de tête.
- **Roues** : quatre roues par bogie sur pivots, tournées à v/R (roulement
  sans glissement), avec moyeu clair et barres radiales sur la face externe
  — une roue lisse qui tourne ne se voit pas. Essieux, boîtes d'essieu et
  longerons de bogie ; la jupe est **échancrée** au droit des bogies
  (2,8 m) pour qu'on les voie sur les rails depuis la vue extérieure.

**v1.13.4** — la voie descend dans le tube, la coque redevient opaque, la
vue orbitale tourne en ligne, la puissance de redémarrage :
- **Voie descendue de 0,50 m** (`floor_y_local` −1,85) : la table de
  roulement est à 1,23 m sous l'axe au lieu de 0,73 — en réalité les rails
  sont au fond de l'alésage. Quais recalés au plancher cabine (−1,10),
  brins en salle des machines, carrosserie : fond plat à −1,16, plancher
  intérieur 2,4 m sous le plafond, **face avant de 2,93 m** (réel 3,1 m,
  contre 2,43 avant), hublots descendus à 0,85 m du plancher, bogies
  visibles sous la jupe. Caméra cabine inchangée : les rails passent
  simplement plus bas sous les yeux, comme sur les photos.
- **« Les parois sont transparentes »** en vue extérieure (PWA) : Godot
  tient pour face avant l'enroulement horaire, la coque était construite
  dans l'autre sens et le culling l'effaçait vue de dehors. Triangles
  retournés + matériaux double face.
- **Vue orbitale figée en ligne** : un doigt posé en vue extérieure et
  relâché en vue cabine (le bouton VUE bascule sur l'appui) restait
  mémorisé, et tout drag suivant passait pour un pincement à deux doigts.
  Le suivi des doigts se fait maintenant dans tous les modes.
- **Puissance au redémarrage en pleine pente** (calcul Sage
  `audit_physique/redemarrage_pente.sage`) : P = F·v, donc l'effort et la
  tension sont là tout de suite mais la puissance ne peut croître qu'avec la
  vitesse — c'est physique. Deux choses étaient discutables : le démarrage
  doux de quai (0,12 m/s² à v = 0, calibré sur la sortie de gare filmée)
  s'appliquait aussi en pleine voie → il ne vaut plus qu'à moins de 55 m
  d'un terminus, ailleurs la rampe programmée de 0,30 m/s² est prise dès le
  décollage (12 m/s en 41 s au lieu de 46) ; et l'afficheur partait de
  0 kW alors qu'un moteur DC qui pousse à l'arrêt dissipe déjà ses pertes
  cuivre (4 % du nominal au courant nominal, ∝ F²) et son excitation
  (15 kW) → il part maintenant de ~60 kW au décollage. Et surtout le
  régulateur n'avait **pas de feed-forward positif** de la rampe de
  consigne : seul le terme proportionnel accélérait (constante de temps
  ≈ 3 s, 0,40 m/s à 3 s au lieu de 0,8). Ajouté, avec une **pré-tension**
  (couple statique posé avant que le tambour ne lâche — la rame reculait
  de 2 cm au décollage en pente). PC et PWA.

**v1.13.3** — la face avant, emblématique, refaite aux cotes de la photo
(`sons/photos/20260426_095511.jpg`, 220 px/m) :
- **Pare-brise de 1,40 m de large** presque carré, du haut de la calotte
  jusqu'à l'axe, avec la plaque « FUNICULAIRE PERCE NEIGE 1 » dedans en bas ;
  **deux baies de portes de secours hautes et étroites contre la lisière**
  (bord extérieur en D suivant la calotte) ; liserés des portes ;
  « TIGNES » sous le pare-brise, grille et feux ronds tout en bas.
- Les vitres ne sont plus des cellules de la grille polaire (bords en
  escalier) : contours échantillonnés finement (rectangles arrondis /
  D), tôle **découpée** aux vitres, **joints caoutchouc noirs** qui
  recouvrent la découpe, vitres lissées posées à fleur de tôle. La rame 2,
  sans intérieur, a un fond sombre derrière ses vitres.
- La face réelle mesure 3,1 m de haut (apex → fond plat) ; celle du jeu
  n'en a que 2,43 (voie plus haute dans le tube) : les cotes verticales sont
  comprimées de 0,78 depuis l'apex, les largeurs conservées.

**v1.13.2** — des rames réalistes en 3D (PWA et vue F4 du PC), d'après les
photos du 26 avril 2026 (`sons/photos`) :
- L'ancienne cabine était un **cylindre jaune Ø 3,40 m centré 15 cm sous
  l'axe** : il descendait à −1,85 m, sous la dalle et les rails. La nouvelle
  carrosserie (`train_body_builder.gd`) est un **tube Ø 3,44 m concentrique
  à l'alésage, coupé à plat 7 cm au-dessus de la table de roulement**, avec
  le plancher intérieur au niveau des quais-escaliers (les sièges sont
  posés dessus ; caméra et pupitre inchangés).
- **Flancs gris** en tôle alu nervurée : anneaux circonférentiels tous les
  1,85 m, hublots hauts à coins arrondis alternés avec **trois portes par
  face** (vantaux plus clairs, joint central), tôle pleine aux extrémités.
- **Extrémités jaunes** en calotte bombée (1 m) débordant sur le premier
  tronçon : pare-brise rectangulaire centré en haut, deux baies étroites de
  portes de secours, lettrage « TIGNES » (Label3D), plaque, grille noire,
  **deux feux ronds** en bas qui s'allument avec les phares (blanc devant,
  rouge derrière ; la rame 2 vient en face, feux blancs allumés).
- Bogies apparents (4 roues chacun, sur l'écartement de 1,20 m), soufflet
  d'intercirculation sombre entre les deux voitures. Longueur visuelle
  32,0 m exactement (repères d'arrêt et collisions inchangés).
- Contrôles : `bench_train_mesh_3d.gd` (rien sous les rails, rien dans la
  voûte ni les parois, 32 m) + `tests/rendu_rame.py` (rendu orthographique
  face / flanc / dessus / trois-quarts sans GPU, à partir du maillage exporté).

**v1.13.1** — l'ambiance cabine ne « se coupe » plus à la décélération :
- Retour d'essai : « le son ambiant se coupe à la décélération vers 1 m/s ».
  Sur le PC, le volume des boucles suivait v/10 jusqu'à un plancher de 0,14
  (−17 dB sous la croisière) atteint dès 1,5 m/s, tenu pendant les 70 s
  d'entrée en gare à 0,75 m/s, et encore ducké ×0,55 par le clip d'approche.
  Sur la PWA, le gate −30 dB → 0 dB montait de 0 à 1 m/s : −7,5 dB au
  fluage, coude pile sur la décélération.
- Les enregistrements réels placent la croisière à −11 dBFS, l'approche
  à −23 et le quai à −19 : le fluage doit rester vers −19, pas −29.
  Nouvelle loi commune (`_ambient_gain`) : plancher de **fluage 0,45** dès
  0,5 m/s, fondu vers le plancher d'arrêt 0,14 entre 0,5 et 0,1 m/s ; PWA :
  le gate ne mord qu'entre 0,5 et 0,1 m/s. Test `pytest` dédié.

**v1.13.0** — le moteur physique retrouve trois forces qui lui manquaient, sur
le programme PC **et** la PWA (`train_physics.gd`), à parité vérifiée au banc
(p95 < 1 kW et < 2 daN entre les deux). Détail, sources et chiffres :
`AUDIT_PHYSIQUE_VOYAGES.md` (+ rapport PDF et script Sage dans
`audit_physique/`).
- **Le poids propre du câble pèse sur le moteur.** Il était dans la jauge de
  tension (ρ·g·Δh par brin) mais absent du bilan des forces. La différence
  des deux brins à la poulie vaut ρ·g·(z_rame − z_contrepoids) = **±99 kN**
  (10 t-force) aux terminus — plus que le déséquilibre pleine/vide des rames
  (69,5 kN). Conséquences visibles : un départ **vide/vide** demande 1,5 MW
  (au lieu de 0,3), l'arrivée en haut se fait en régénération, et une
  **descente chargée commence en traction** (825 kW : le contrepoids vide,
  en bas, porte 3,4 km de câble). Le pic pleine/vide passe à 2 240 kW —
  enfin cohérent avec les 3 × 800 kW installés, qui étaient jusque-là
  2,8× surdimensionnés. Le câble (38 t) entre aussi dans l'inertie.
- **Traînée d'air en tunnel.** Cabines Ø 3,60 m dans un tube Ø 3,90 m, portes
  de gare « hermétiques pour éviter les courants d'air dus aux différences de
  pression » : la colonne d'air entre les deux rames ne peut s'échapper que
  par l'espace annulaire. Modèle 1D quasi-stationnaire (débit annulaire
  v·A_T, contraction + frottement + élargissement). **Tube unique : ~16 kN par
  rame à 12 m/s ; dans l'évitement, le second tube court-circuite
  l'annulaire : ~1 kN.** La puissance CREUSE donc de ~500 kW à la traversée
  de l'évitement, chaque rame dans son tube. Taux de blocage β = 0,65, la
  plus haute valeur compatible avec la puissance installée (à recaler sur
  mesure ; le β géométrique brut vaut 0,7–0,9).
- **Résistance du câble sur ses 512 galets** (~5,4 kN, 1,5 % de sa charge
  normale) et **rendement électrique** (0,90) sur la puissance affichée en
  traction — la régénération avait déjà le sien (0,80).
- **Tension signée** : frottement et traînée chargent le brin d'une rame qui
  monte vers la poulie et déchargent celui d'une rame qui s'en éloigne.
- **Affaissement d'embarquement porté sur le PC** (la PWA l'avait) : à quai
  en bas, chaque passager allonge les 3,45 km de brin de 1,8 mm — la rame
  recule de ~60 cm pour 334 passagers, physiquement (le contrepoids ne
  bouge pas). Invisible en haut (26 m de brin : 4 mm).
- **Hold Abt** : le point d'arrêt avant l'aiguillage disparaissait dès que la
  rame le dépassait d'un millimètre en rampant, et elle repartait au
  plafond de panne (bug latent, révélé par le banc 3D).
- **Test miroir** : monter la rame pleine avec contrepoids vide ≡ descendre la
  rame vide avec contrepoids plein (même câble) — puissance, régén et
  tension coïncident à 0,00 près, PC et PWA. 21 tests, 3 bancs
  (`tests/bench_voyages.py`, `godot_project/bench_voyages_3d.gd`,
  `tests/parite_pwa.py`).
- Le « ~42 kWh par descente chargée (datasheet CFD) » cité dans le code
  n'a pas de source : la fiche CFD ne donne aucun chiffre d'énergie. Le
  modèle donne 31 kWh régénérés (et 14 kWh consommés au départ) pour une
  descente pleine/vide.

## v1.12 (juillet – août 2026)

**v1.12.43** — vue 3D enfin intégrée sous Linux (session Wayland) :
- **La 3D s'ouvrait dans une fenêtre séparée sous Linux**, au lieu d'être
  encastrée dans la vue cabine comme sous Windows. Cause : sous Wayland il
  n'existe aucun équivalent de XEmbed — `QWindow.fromWinId()` ne peut pas
  adopter la surface d'un autre processus, et une fenêtre Godot native
  Wayland n'a même pas de XID que `xdotool` puisse trouver. L'embarquement
  échouait donc **en silence**.
- **Correctif** : en session Wayland, le simulateur bascule sur XWayland
  (`QT_QPA_PLATFORM=xcb`) avant de créer sa `QApplication`, et lance Godot
  avec `--display-driver x11`. Les deux processus partagent alors le même
  serveur X, seule configuration où le reparentage fonctionne réellement
  (vérifié sur KDE/Wayland : `xcb`+`x11` reparente, toutes les autres
  combinaisons non).
- **Opt-out** : `PERCE_NEIGE_KEEP_WAYLAND=1` conserve le backend Wayland
  natif, au prix d'une vue 3D en fenêtre détachée.
- Sans effet sur Windows (reparentage Win32 `SetParent`) ni sur les
  sessions Linux déjà en X11.

**v1.12.42** — rames 1/2 inversées en 3D + intégration de la fenêtre 3D sous Windows :
- **Rame 1 / rame 2 inversées dans la vue 3D** (corrigé) : le numéro de la
  rame pilotée n'était **jamais transmis** au viewer Godot, qui restait
  figé sur son défaut « rame 1 = voie gauche ». En choisissant *Rame 2*,
  la 2D vous plaçait bien sur la voie de droite et étiquetait l'autre
  cabine « RAME 1 », mais la 3D vous faisait croiser **du mauvais côté**
  dans l'évitement Abt, avec le mauvais brin de câble attaché à la
  cabine. Le champ `rame2` est désormais dans le flux d'état UDP et
  pilote la voie des deux cabines, le brin de câble et les étiquettes
  R1/R2.
- **Fenêtre 3D qui passe en arrière-plan** (Windows) : quand le
  reparentage Win32 (`SetParent`) échoue, la fenêtre Godot est maintenant
  rattachée comme **fenêtre possédée** du simulateur — elle reste au
  premier plan au lieu de plonger derrière au premier clic sur un bouton.
  Les styles d'origine sont restaurés en cas d'échec (plus de fenêtre
  fantôme sans cadre).
- **Délai d'intégration porté à 20 s** : sur une machine lente (disque
  dur, antivirus qui scanne les 128 Mo du viewer au premier lancement,
  tentative Vulkan qui échoue puis relance OpenGL), la fenêtre
  apparaissait **après** l'échéance de 9 s et le simulateur renonçait
  définitivement à l'embarquer.
- **Diagnostic d'intégration réel** : l'échec était muet (le sim distribué
  tourne sans console) et le code d'erreur affiché était toujours faux
  (`ctypes.windll` ne remonte pas `GetLastError`). Les étapes
  d'embarquement — dont l'**awareness DPI des deux fenêtres**, cause
  documentée d'échec de `SetParent` — sont journalisées dans
  `%TEMP%\perce_neige_3d.log`.

**v1.12.41** — chaos jouable + pannes en exploitation auto :
- **Emballement enfin atteignable consigne à fond** : le moteur peut
  SURRÉGIMER en Défi (le fondu à 12,25 m/s est levé + surcharge ×1,8) —
  la rame dépasse 12 m/s **même en montée chargée** et grimpe jusqu'à la
  cascade (+20 % ≈ 14,4 m/s → moteur détruit → câble rompu).
- **Frein parachute opérant après rupture** : câble rompu, le frein
  poulie n'a plus de chemin de force → l'urgence engage directement le
  parachute rail (3,6 m/s²) qui **freine réellement** ; plus d'urgence
  « activée d'office mais inopérante » (le pressostat auto est levé en
  Défi : c'est vous qui freinez).
- **Couper la puissance quand on freine** (TOUS les modes) : le moteur ne
  tire plus contre un frein serré (urgence, parachute, frein manuel,
  frein de service) → décélération franche.
- **Rouler portes ouvertes en Défi** : plus d'auto-fermeture au départ,
  ouverture/fermeture (D) possible à tout moment ; réduire la consigne
  freine désormais aussi portes ouvertes (« part à fond » corrigé).
- **Consigne 0 = dérive** vers la rame la plus lourde (freins lâchés,
  sans traction) — nulle à l'évitement (équilibre), forte aux terminus.
- **Pannes en exploitation AUTO** : le conducteur IA laisse les pannes se
  produire ET les gère seul — **R automatique après une évacuation**
  (catastrophe), et **retour à la gare la plus proche** à vitesse réduite
  (avec changement de sens si elle est derrière) pour les pannes qui
  arrêtent la rame (400 V, frein parking, aiguillage).
- **Avis passagers** : plus étoffés (nombreuses nationalités), affichés
  au bandeau **et dans le journal de bord** (persistant) ; un avis déjà
  en français n'est plus écrit deux fois ; piques demi-tour & portes
  ouvertes.
- **Correctifs** : R après un crash repart de la gare du crash ; le
  déraillement à l'aiguillage n'est plus confondu avec une collision de
  l'autre rame (qui, elle, s'est arrêtée ailleurs) ; le journal ne dit
  plus « Départ de Val Claret » lors d'une reprise en pleine voie ;
  tension câble à 0 à la rupture.

**v1.12.40** — mode chaos : finitions physiques + retours d'essai :
- **Câble rompu → tension à 0** : quand le câble tracteur se sectionne
  (emballement), la jauge de tension **tombe à zéro** (le brin de la rame
  pilotée n'est plus tendu) — plus d'à-coup fantôme au crash si le câble
  était déjà rompu.
- **R après un crash = le RETOUR** : après une collision à l'arrivée,
  appuyer sur **R** relance le voyage **depuis la gare où l'on s'est
  écrasé** (le retour), et non plus systématiquement depuis la gare de
  départ d'origine.
- **Piques sarcastiques demi-tour & portes ouvertes** : faire demi-tour
  inutilement ou **rouler portes ouvertes** en Défi déclenche des
  commentaires dédiés (bilingues).
- **Avis passagers en VO + traduction** au bandeau de résultat *et* à
  l'écran de game-over (l'avis « bon / correct » n'était pas affiché à la
  fin d'un trajet réussi — corrigé).
- **Manuel (43 p), README, menu d'aide (F1)** mis à jour, tout le
  programme bilingue FR/EN.

**v1.12.39** — mode Défi « chaos » : conséquences physiques + avis
passagers :
- **Survitesse / emballement** : en Défi, laisser la consigne à fond sur
  une descente chargée lève le plafond de vitesse — la gravité emballe la
  rame au-delà de 12 m/s (à vous de freiner : Espace / Maj).
- **Moteur détruit → câble rompu** : à +20 % de survitesse, message
  clair (« moteur détruit, CÂBLE ROMPU — freinez ! »). La rame découplée
  **suit alors la physique** (dévale, plus de contrepoids).
- **Fin dramatique au choix de vos bêtises** : collision au **vrai
  butoir** (la rame roule jusqu'au mur avant l'impact), **déraillement**
  à l'aiguillage en survitesse (> 13,5 m/s, au-dessus de la tolérance de
  certif), ou **collision frontale avec l'autre rame** (qui, elle, a
  freiné) à l'évitement.
- **Avis passagers** stylés par nationalité (interjection en VO +
  français, références locales), adaptés à la circonstance : voyage
  nickel (5★) → arrivée brusque (3★) → catastrophe (1★). Affichés au
  bandeau de résultat et à l'écran de game-over.

**v1.12.38** — doc du mode Défi : manuel (42 p) et menu d'aide (F1) mis
à jour avec le mode Défi complet — notation confort/précision/
régularité, absence d'auto-dock, alarme « TROP VITE », collision au
butoir et déraillement à l'aiguillage.

**v1.12.37** — MAJ auto débloquée, puissance, et Défi (décél, alarme,
déraillement) :
- **Auto-update qui restait bloqué** (« une console s'ouvre avec
  find <PID> et ça reste figé, l'exe n'est pas remplacé ») : la sortie
  « propre » via `QApplication.quit()` (tentée pour l'erreur `_MEI`)
  pouvait ne jamais rendre la main → le process restait vivant, le batch
  de swap attendait indéfiniment. Retour à `os._exit(0)` (sortie
  immédiate fiable) + le batch tourne désormais **sans fenêtre console**
  (`CREATE_NO_WINDOW`). Le swap installe le nom versionné et supprime
  l'ancien comme prévu.
- **Puissance ridicule en descente** (« je descends et il affiche 54 kW,
  600 en montée ») : si tu inversais et repartais avant la fin de
  l'embarquement, la rame descendait encore chargée (gravité qui assiste
  → quasi pas de puissance). Effectifs et contrepoids sont maintenant
  alignés sur la charge de la direction **au moment du départ**.
- **Décélération réaliste en Défi** : réduire la vitesse freine à
  1,2 m/s² (au lieu de 2,4 qui « jetait tout le monde en avant ») —
  ~60 m pour s'arrêter depuis 12 m/s, il faut anticiper.
- **Alarme « TROP VITE » anticipée** : dès qu'on dépasse le profil que
  l'automate tiendrait à cette position (plus « trop tard »).
- **Déraillement à l'aiguillage** : en Défi, franchir l'évitement Abt à
  plus de 11 m/s (40 km/h) fait dérailler — game-over + message
  sarcastique dédié.
- **Annonce d'accueil même à pleine vitesse** en Défi ; liste de
  messages sarcastiques étoffée (collision + déraillement).

**v1.12.36** — annonce d'accueil en gare haute réactivée : le message
« zone Grande Motte » (fichier 11) se déclenche à nouveau
automatiquement en approche finale de la Grande Motte. Il avait été
désactivé à tort — le charabia anglais signalé venait en fait de
l'ambiance de quai contaminée (corrigée), pas de cette annonce.

**v1.12.35** — alarme survitesse, à-coup de câble, ambiance, altitude :
- **Alarme rouge « TROP VITE »** au pupitre (clignotante) dès que la
  vitesse ne permet plus de s'arrêter au repère au frein de service —
  purement **indicative**, le sim n'intervient pas (à toi de freiner).
- **À-coup de câble à la collision** : l'impact fait bondir la jauge de
  tension (∝ vitesse d'impact), en plus de la secousse d'écran.
- **Ambiance de gare à l'approche** : jouée dès ~45 m du quai (par
  position, plus par la vitesse) — fini le silence pendant le fluage
  d'entrée en gare, l'ambiance ne « reprend » plus seulement après
  l'arrêt.
- **Altitude déplacée** dans le tableau latéral, juste sous le
  **Dénivelé** (au lieu de l'en-tête du pupitre).

**v1.12.34** — collision en bout de voie (mode Défi) :
- En **mode Défi**, le filet d'auto-docking Von Roll est **levé** : c'est
  au conducteur de freiner (la consigne devient réactive, 2,4 m/s²). Si
  tu ralentis **trop tard ou pas du tout**, la rame **percute le butoir**
  → écran de **COLLISION** avec secousse d'écran, flash rouge, vitesse
  d'impact et un **message sarcastique** tiré au hasard. R pour repartir.
  (En Normal/Auto, le régulateur dock toujours proprement — pas de
  crash possible par erreur de conduite.)
- L'arrivée en Défi est validée dès l'arrêt dans la zone de quai (±6 m),
  la précision d'arrêt notant l'écart exact au repère.

**v1.12.33** — exe versionné + erreur temp `_MEI` à la MAJ :
- **Nom d'exe versionné** : l'asset et l'exe installé s'appellent
  désormais `PerceNeigeSimulator_v1.12.33.exe` (clair, plus de
  `(1).new.new.exe`). L'auto-update installe le nouveau à côté, relance,
  puis supprime l'ancien.
- **Erreur « Failed to remove temporary directory …\_MEIxxxxx »** après
  la mise à jour : `os._exit(0)` sautait le nettoyage du dossier
  temporaire de PyInstaller. Sortie propre via `QApplication.quit()`
  (le bootloader efface son `_MEI`), avec exit dur de secours après 5 s,
  et le batch de swap nettoie en plus les `_MEI*` périmés.
  ⚠️ Comme l'asset change de nom, cette mise à jour est à télécharger
  une fois à la main ; les suivantes seront automatiques.

**v1.12.32** — confort réactif + vrai mode Défi (PC) :
- **Score de confort enfin réaliste** : il restait au max même après un
  arrêt d'urgence « tout le monde par terre ». Nouveau modèle ISO 2631 :
  pénalité quadratique sur l'excès d'accélération (au-delà de ~0,9 m/s²
  debout) + jerk + forte pénalité pendant un arrêt d'urgence. Un arrêt
  d'urgence fait chuter le confort (~50 pour le frein poulie, ~0 au
  parachute) ; la conduite douce reste à ~100.
- **Mode Défi opérationnel** (touche M) : conduite manuelle NOTÉE à
  l'arrivée sur trois critères — **confort** (40 %), **précision
  d'arrêt** au repère de quai (35 %), **régularité** sans urgence ni
  panne (25 %). Bandeau de résultat avec note /100 et étoiles, repère
  d'arrêt live au pupitre, et **record persistant** (survit aux
  fermetures).

**v1.12.31** — pannes bien plus rares + altitude au pupitre :
- **Pannes nettement moins fréquentes** (« encore beaucoup trop
  souvent ») : le hasard de déclenchement passe de 1/45 s à 1/240 s
  d'exposition, cooldown 20 → 90 s → environ un incident toutes les
  5-6 minutes (≈ un par trajet) au lieu de ~1/min. Déclenchement manuel
  toujours possible via le dialogue F.
- **Altitude instantanée** affichée dans l'en-tête du pupitre de
  conduite (PC), interpolée sur le profil réel (2111 m → 3032 m).

**v1.12.30** — bouton DÉMARRER qui débordait : le libellé était trop
gros (19 pt sur 320 px) et sortait des deux côtés. Bouton élargi
(460 px), police réduite (15 pt), texte tronqué proprement en dernier
recours — il tient désormais dans le bouton.

**v1.12.29** — écran d'accueil vide corrigé + noms de MAJ propres :
- **L'écran d'accueil était vide** (régression v1.12.27) : la fonction
  de dessin de l'écran-titre référençait `st` sans le définir →
  exception silencieuse dans le paint → rien à l'écran. Corrigé (test
  de rendu ajouté).
- **Noms d'exe de mise à jour qui s'accumulaient**
  (`...(1).new.new.exe`) : le fichier de staging dérivait du nom courant
  (`stem + ".new.exe"`) et se composait quand l'exe finissait déjà par
  « .new ». Passé à des noms fixes canoniques (`_pn_update_staged.exe`,
  `_pn_update_backup.exe`) — plus d'accumulation.

**v1.12.28** — auto-update : swap sûr (plus jamais d'exe perdu) :
- Le remplacement de l'exe à la fin du téléchargement pouvait
  **supprimer l'ancien exe sans installer le nouveau** (le batch faisait
  `del` avant `move` ; si l'antivirus verrouillait le fichier
  fraîchement téléchargé, le `move` échouait → appli disparue). Nouvelle
  séquence : renommer l'ancien en `.old`, installer le nouveau, et
  **restaurer l'ancien si l'installation échoue** — l'utilisateur n'est
  jamais laissé sans exe. (Bénéfice pour les mises à jour à partir de
  cette version.)

**v1.12.27** — lot de retours d'essai (écran-titre, auto, gares, base) :
- **Écran-titre PC refait** : rame et sens sont maintenant deux
  sélections séparées (bascules mises en évidence) + un bouton
  **DÉMARRER** — fini le départ au premier clic qui empêchait de régler
  la 2ᵉ option.
- **Allongement du câble corrigé** : la poulie motrice est en gare
  haute, donc la longueur pendante = LENGTH − s **quel que soit le
  sens**. Avant, à l'arrivée en bas il affichait 0,03 m (la valeur du
  haut) et ne se corrigeait qu'en inversant le trajet.
- **Annonce d'accueil (fichier 11) désactivée en automatique** : c'est
  un message de 54 s multilingue dont la partie anglaise (« please do
  not leave… ») tombait juste avant l'arrivée — reste diffusable via le
  menu ANNONCES.
- **Ambiance de gare à l'arrivée** : jouée dès que la rame est à l'arrêt
  en gare (avant : seulement portes ouvertes → silence total à
  l'arrivée). **Gare basse** dotée d'une ambiance distincte (elle était
  devenue identique à la haute).
- **Mode auto** : la rame annoncée correspond à celle choisie (plus de
  « rame 2 » aléatoire) ; le remplissage met à jour le **contrepoids**
  (déséquilibre de masse cohérent) ; le demi-tour attend l'arrêt +
  ouverture des portes + un temps de descente **avant** d'inverser le
  sens.
- **Base d'exploitation persistante** : rangée dans le dossier de
  données utilisateur (%APPDATA% / ~/.local/share), elle **survit
  désormais aux mises à jour** de l'exe (avant, à côté de l'exécutable,
  elle était effacée à chaque auto-update) — migration automatique de
  la base existante.

**v1.12.26** — pannes moins fréquentes + retenue = régénération (PWA + PC) :
- **Les pannes ne fusent plus** (« une toutes les 3 secondes ») : le
  scheduler tirait une probabilité PAR IMAGE (`random() > 0.0025`) —
  calibrée pour 60 Hz, mais sur un écran 144/240 Hz les pannes
  arrivaient 2,4 à 4× plus vite. Remplacé par un hasard exponentiel
  indépendant du framerate (λ = 1/45 s + cooldown 20 s → un incident
  toutes les ~60 s en moyenne, le temps de gérer chacun).
- **La retenue en descente est enfin de la RÉGÉNÉRATION, pas du frein**
  (« sur le PC il n'y a pas marqué régénération mais un pourcentage de
  frein ») : physiquement, un funiculaire retient une descente chargée
  par l'entraînement en génératrice (~42 kWh récupérés par descente,
  datasheet CFD), pas par le frein de service à friction — qui ne sert
  qu'à l'arrêt final et à l'urgence. Le modèle applique désormais une
  vraie force de freinage de l'entraînement (`regen_level`) : en
  descente chargée le frein de service reste à **0 %** et la jauge
  affiche la puissance **récupérée** (cyan « RÉGÉN »), avec bascule à
  hystérésis. Refonte appliquée aux deux moteurs physiques (PC + 3D) ;
  décélérations et distances d'arrêt inchangées (mêmes forces, seule
  l'attribution frein↔drive change).

**v1.12.25** — vue extérieure orbitale (PWA + PC) :
- **La vue « ensemble » n'est plus figée** : en vue extérieure (bouton
  VUE sur la PWA, touche **O** sur le PC avec la 3D embarquée F4),
  l'angle se règle dans tous les sens au glisser — un doigt sur
  tactile, clic gauche maintenu à la souris — et le zoom au pincement
  à deux doigts ou à la molette (distance 8–120 m, tangage borné).
  La caméra reste centrée sur la rame pilotée et la suit ; la position
  par défaut reproduit l'ancienne vue fixe.
- Côté PC, la touche O bascule FPV ↔ orbitale via le pont UDP
  (`ext_view`, appliqué sur changement) ; la souris agit directement
  dans la fenêtre 3D embarquée. Entrée ajoutée au menu d'aide (F1) et
  au manuel (42 p, couverture 1.12.25).
- (Release : la v1.12.24 n'a jamais été construite — incident de
  livraison d'événement GitHub Actions ; son contenu est inclus ici.)

**v1.12.24** — creux de vitesse à l'arrivée corrigé (PWA + PC) :
- « En gare du haut, la vitesse a diminué jusqu'à 0,1 m/s avant de
  réaccélérer à 0,75 m/s » : le feed-forward de pente de consigne
  (introduit par l'audit v1.12.21/23) se **cumulait** avec l'enveloppe
  d'approche quand la consigne descendait pendant l'arrivée (mode auto,
  ou molette baissée) → sur-freinage sous le profil, creux, puis
  remontée au creep. Le feed-forward est maintenant **exclusif** : la
  dérivée de la cible ACTIVE (consigne quand elle gouverne, enveloppe
  en approche/creep). Cas de non-régression « arrivée profil auto »
  ajouté aux deux bancs : v ne descend plus jamais sous 0,75 dans la
  zone de creep, arrivée propre.

**v1.12.23** — l'audit physique porté à la PWA/3D (banc `godot_project/bench_pannes_3d.gd`) :
- **Plafonds de panne progressifs côté 3D** : mêmes causes racines que
  le PC (fondu moteur + bleed-off référés au cap de panne) → référés au
  V_MAX machine, rampe de consigne 0,60 m/s² + feed-forward de pente.
  Mesuré : 10→6 m/s à ≤ 0,75 m/s².
- **Surveillance du plafond** portée (urgence auto si v > cap + 1 m/s
  12 s sans décélération franche — validée au banc par sabotage de
  consigne : déclenche à 15 s).
- **Pressostat frein de service** : l'urgence tombe ~3 s après le
  déclenchement de `service_brake_fail` (plus d'arrêt dans la frame).
- **Aiguillage Abt : arrêt AVANT l'évitement** — le point d'interlock
  (15 m en amont) devient la cible d'arrêt du régulateur : enveloppe,
  feed-forward, creep et docking s'y appliquent naturellement (le
  simple min() sur l'enveloppe dépassait l'aiguillage de ~175 m —
  banc : arrêt à s=1596 pour un aiguillage à 1611). Correctif appliqué
  aux DEUX versions (le PC v1.12.21 avait le même dépassement).
- Bouton tactile PANNE : déjà l'équivalent de l'acquittement (un appui
  panne active = clear) — inchangé.

**v1.12.22** — acquittement maintenance, rupture en descente vérifiée :
- **R à quai = acquittement maintenance** : une panne non catastrophique
  bloquait le départ jusqu'à la fin de son chrono (35–90 s). Rame à
  quai et à l'arrêt, R lève la panne (urgence relâchée, survitesse
  réarmée) et le départ est immédiatement possible — rappel affiché
  dans le panneau de panne. En ligne, le chrono reste la seule issue ;
  les catastrophiques gardent R = nouveau voyage.
- **Rupture de câble en descente — pente défavorable vérifiée au banc** :
  la rame découplée est tirée par tout son poids dans son sens de
  marche → décél nette 0,82 m/s² en zone 30 % (3,6 parachute −
  g·sinθ 2,78), 87 m d'arrêt depuis 12 m/s contre 18 m câble intact,
  indépendant de la charge. Cas ajoutés au banc `tests/bench_pannes.py`.
- **Documentation à jour** : manuel du conducteur (`manuel_perce_neige.pdf`,
  41 p, FR+EN) et guide théorique (`guide_theorique.pdf`, 14 p, FR+EN)
  recompilés — chaînes de sécurité automatiques, acquittement R,
  arrêt électrique régénératif 0,45 m/s², rupture en descente chiffrée,
  panneau de panne en bandeau bas.

**v1.12.21** — audit physique complet des pannes et des arrêts
(détail : `AUDIT_PHYSIQUE_PANNES.md`, banc reproductible
`tests/bench_pannes.py`) :
- **Les plafonds de panne ne « piquent » plus** (« le funi réduit sa
  vitesse quasi instantanément ») : le moteur n'est plus coupé en une
  frame au déclenchement — le cap passe par une rampe de consigne
  dédiée 0,60 m/s² avec feed-forward de pente. Rails humides 10→6 m/s
  en ~7 s à ≤ 0,75 m/s² au lieu de 2,5 s à 1,82.
- **Chaînes de sécurité automatiques** : frein de service dégradé →
  urgence auto en ~3 s (fini « le funi continue à fond avec 0 kW et le
  frein à moitié serré ») ; dépassement persistant d'un plafond de
  panne → urgence ; interrupteur de mou de câble et seuil rouge de
  tension actifs pendant leurs défauts.
- **aux_power** : le frein à manque de courant s'applique vraiment
  (la rame accélérait en roue libre à 13,2 m/s) ; **parking_stuck** en
  marche freine réellement ; **aiguillage Abt** : arrêt AVANT
  l'évitement, pas un simple 2 m/s.
- **Arrêt électrique conforme doctrine** : ≈ 0,4 m/s² dans les deux
  sens via régen contrôlée (mesuré avant : jusqu'à 1,0 en montée, et
  141 m pour s'arrêter depuis 6 m/s à cause d'une consigne qui
  remontait) .
- Validés tels quels (physique correcte) : urgence commandée
  1,25 m/s² ± gravité, parachute 3,6 + gravité, rupture de câble en
  montée à 6,4 m/s² (Belleville + pente, pas un bug).

**v1.12.20** — F4 instantané, panneau de panne dans le bandeau bas :
- **Recycler F4 vers la vue 3D est instantané** : en quittant la vue 3D,
  le viewer Godot reste vivant et embarqué, simplement masqué (il
  continue de recevoir l'état à 60 Hz) — au retour, il réapparaît là où
  il en est au lieu de repayer 1-3 s de lancement + chargement de scène.
  Il n'est tué que s'il n'a jamais fini de s'embarquer, si son process
  meurt (watchdog, étendu au viewer masqué) ou à la fermeture du sim.
- **La description des pannes vit maintenant dans le bandeau du bas**,
  entre le journal de bord et le panneau d'auto-exploitation (slot
  480×210, mise en page compactée, sévérité inline). Conséquence : la
  vue 3D n'a plus besoin d'être cachée pendant une panne — on garde la
  3D ET le descriptif lisible en même temps.

**v1.12.19** — la 3D embarquée ne masque plus l'interface, vrai mute :
- **Les panneaux F1/F2/F3, la description des pannes et la pause sont
  enfin lisibles avec la vue 3D active** : la fenêtre Godot embarquée
  est une fenêtre native enfant — elle passe TOUJOURS au-dessus de ce
  que Qt peint dans son rect (bataille d'airspace), donc l'aide, la
  console d'annonces et le panneau de panne étaient masqués. Tant qu'un
  de ces overlays est ouvert, la 3D est automatiquement cachée (le
  process continue de tourner) et la vue cabine procédurale reprend le
  rect — on garde une vue du tunnel ; à la fermeture du panneau, la 3D
  réapparaît là où elle en est.
- **La pendule n'est plus coupée en deux** : le rect de la 3D démarre
  sous le pill horloge (y=44) au lieu de passer dessous.
- **N = un vrai bouton de volume** : couper le son ne stoppe plus les
  players ni ne vide la file — toutes les sorties audio sont mutées,
  les annonces/séquences/boucles continuent leur cours en silence, et
  au dé-mute on réentend tout exactement là où ça en est (la v1.12.18
  interrompait la séquence de fermeture ; l'interruption reste pour
  Échap / nouveau trajet / annonce manuelle). Le mute est aussi relayé
  au viewer 3D embarqué (bus Master Godot), qui restait sonore.

**v1.12.18** — ambiances de quai nettoyées, mute pendant la fermeture :
- **Le buzzer de portes ne joue plus en boucle au lancement** : les
  ambiances de quai (`real_station_lower/upper.wav`, jouées en boucle à
  l'arrêt portes ouvertes) étaient des extraits bruts des vidéos de
  référence contenant… le buzzer de fermeture (gare basse, pics
  1685/2106/2527 Hz identifiés au spectre) et des annonces PA captées
  sur le quai réel — d'où le buzzer permanent à l'allumage et les
  « annonces parasites en anglais sorties de nulle part ». Les deux
  boucles sont reconstruites à partir de la seule fenêtre propre du
  clip gare haute (t=2,1–7,3 s : brouhaha de hall sans voix ni buzzer),
  refermées par fondu circulaire equal-power de 0,8 s.
- **Couper le son (N) pendant la séquence de fermeture ne bloque plus le
  départ** : le mute arrêtait le player au milieu de l'enchaînement
  annonce → buzzer → portes, donc l'EndOfMedia final n'arrivait jamais
  et `_close_seq_active` restait vrai à jamais — PRÊT refusé
  (« séquence sonore de fermeture en cours ») et train cloué à quai.
  Toutes les voies d'interruption (mute, stop, reset, annonce manuelle)
  résolvent maintenant la séquence et son callback, comme le fait déjà
  le chemin « déjà muet » ; le verrouillage physique des portes
  (doors_timer) reste inchangé.

**v1.12.17** — le check de mise à jour affiche enfin son résultat :
- « Vérifier les mises à jour » ne faisait **rien** (ni dialogue « à
  jour », ni proposition d'installation), et le check silencieux du
  démarrage ne proposait jamais les nouvelles versions : le résultat du
  thread réseau était renvoyé au GUI par un `QTimer.singleShot` créé
  **depuis le thread de fond** — sans boucle d'événements Qt dans un
  `threading.Thread`, ce timer ne se déclenche jamais (vérifié au banc :
  le callback n'est PAS appelé, alors qu'un signal Qt inter-threads est
  bien délivré). Remplacé par un signal `pyqtSignal(object, bool)` en
  livraison en file d'attente. ⚠️ Les exécutables ≤ 1.12.16 ne peuvent
  donc pas se mettre à jour seuls : télécharger cette version une fois
  à la main depuis la page Releases.

**v1.12.16** — charge symétrique, embarquement progressif dès le départ :
- **La puissance ne dépend plus de la cabine choisie** (« quand je prends
  la rame qui descend, la puissance affichée est inférieure ») : la rame
  montante était tirée 2 × (90..167) passagers (moyenne ~257) quand on la
  pilotait, mais 90..314 en un seul jet (moyenne ~202) quand elle était
  le contrepoids — soit ~4,4 t de déséquilibre en moins en pilotant la
  descente. Les deux rames tirent désormais leur charge dans la même loi
  (montée 2 voitures de 90..167, descente 2 voitures de 0..8) :
  l'installation est statistiquement identique quel que soit le côté
  piloté. Corrigé aux trois points de tirage (départ + demi-tour PC,
  `roll_pax` 3D).
- **Embarquement progressif dès le trajet initial sur le programme PC**
  (il n'existait qu'au demi-tour — la PWA/3D l'avait déjà au lancement) :
  les rames partent vides à quai, les effectifs glissent vers les cibles
  à ~12 pax/s portes ouvertes, masse et tension suivent en direct.

**v1.12.15** — accostage progressif, finitions réalisme :
- **Arrêt en gare enfin progressif** (« l'arrêt en gare supérieure est
  instantané ») : détection d'arrivée SERRÉE portée du PC (serrage
  uniquement à |v| < 0,08 m/s et à 8 cm du repère — le docking finit
  naturellement), feed-forward d'enveloppe dans le régulateur (vraie
  dérivée de la cible −a·(v/v_cible) : il SUIT le profil au lieu de le
  poursuivre avec 0,4 m/s de retard et de finir sur le butoir), et
  serrage du tambour rampé à 1,2 m/s². Pic de décélération finale :
  ~15 → 1,33 m/s², approche 0,44 → 0,20 → 0,08 m/s sur les 3 dernières
  secondes. 2D + 3D, deux gares.
- **L'affaissement d'embarquement persiste jusqu'au départ** (il
  « remontait » à tort au PRÊT/DÉPART) : l'allongement élastique reste
  tant que la charge est là — la rame part de sa position affaissée et
  l'écart se fond dans le trajet.
- **Boucles d'ambiance indétectables** : fondu circulaire de 4 s entre
  les segments les plus corrélés du fichier (recherche par corrélation
  normalisée), gain compensé exactement (RMS constant à 0,2 dB), import
  PCM (plus d'artefact codec au bouclage).
- **Néons dans le tube d'évitement droit** (voie rame 2) — il était noir.
- Manuel mis à jour (tensiomètre 2 brins + zones réalistes, jauge RÉGEN,
  creep 0,75 m/s + rampe de docking, rebond analytique ±25-45 cm,
  affaissement d'embarquement), FR + EN.

**v1.12.14** — départ à gravité excédentaire réparé, sons lissés,
affaissement d'embarquement :
- **« Elle n'a jamais voulu repartir »** (inversion en descente pour
  remonter) : le creep-kill (« frein > 0 et quasi-arrêt → v = 0 »)
  gelait définitivement les départs où la gravité fait le travail
  (contrepoids chargé qui tire la rame vide vers le haut : le régulateur
  en force module au FREIN dès le départ → v recollée à 0 chaque frame).
  Le kill ne s'applique plus que si l'arrêt est VOULU (régulateur en
  maintien, urgence, gros frein manuel). 2D + 3D. La grille de
  validation vérifie désormais que chaque scénario DÉMARRE (18/18).
- **Boucles d'ambiance sans couture** : fondu circulaire hors-ligne à
  puissance constante (la fin du fichier est fondue dans son début sur
  1,5 s) — le raccord de boucle est continu par construction, sans
  variation d'amplitude. Fichiers 30 → 28,5 s.
- **Son d'évitement fondu** : entrée et sortie du clip de croisement en
  fondu de 0,7 s calées sur la géométrie — plus de coupure sèche aux
  aiguillages ; le corps du clip joue à volume constant.
- **Affaissement d'embarquement (3D)** : à quai, chaque passager qui
  monte allonge élastiquement le brin (δ = Δm·g·sinθ·L/EA) — en gare
  basse la rame descend doucement jusqu'à ~40 cm pendant le remplissage,
  puis l'entraînement la remonte au repère pendant le buzzer
  (pré-tension) ; millimétrique en gare haute, l'asymétrie sort de la
  longueur du câble. Visible aussi sur le wagon opposé.

**v1.12.13** — tension à DEUX brins, régulateur en force, embarquement
progressif (2D **et** 3D) :
- **Tension câble : max des deux brins à la poulie.** L'ancien modèle
  « brin de la rame lourde » ignorait l'autre brin : à l'arrivée en haut à
  pleine charge il affichait ~3 000 daN alors que le brin de la rame vide
  EN BAS portait ~12 700 (3,4 km de câble pendu ≈ 9 900 daN + son poids),
  puis sautait à ~14 000 à l'échange de passagers. Désormais chaque brin
  est calculé avec SA rame, SA pente, SON câble et SON inertie
  (rame + brin) — la jauge suit le brin le plus chargé, continûment.
- **Embarquement progressif** (~12 pax/s par voiture, portes ouvertes) :
  fini l'échange de masse instantané au demi-tour — la tension glisse de
  12 767 à 13 994 daN pendant que les passagers tournent. Si on part
  avant la fin, on part avec ceux qui sont montés.
- **Régulateur unifié en FORCE** : accélération désirée bornée
  [−frein service ; +rampe programmée], force requise = m·a_dés + charge
  statique (gravité 2 pentes + frottements) → traction si positive,
  retenue sinon. Continu dans les 4 quadrants. Corrige la puissance qui
  tombait à 0 en pleine accélération au départ gare basse : le contrepoids
  attaque sa section à 27-29 % pendant que la rame chargée est sur les
  8-16 % du bas → gravité nette brièvement MOTRICE (s ≈ 120-330 m) — le
  moteur fournit maintenant le complément exact (creux à ~40 kW, sans
  jamais claquer à 0).
- L'amortisseur numérique du butoir (±2 m/s²) est exclu de l'inertie de
  tension (il ajoutait ~18 000 daN fantômes au contact du point d'arrêt).
- Validation : parité statique PWA↔PC au 0,1 daN (5 points, nouveau
  modèle), demi-tour continu (saut max 1 222 daN/frame = relâchement
  d'inertie au serrage, lissé à l'affichage), grille 60 scénarios sans
  échec, 16/16 tests desktop (assertion d'arrivée mise à jour au modèle
  2 brins).

**v1.12.12** — à-coups de puissance éliminés (2D **et** 3D), audit balayage :
- Toutes les **marches d'escalier** du modèle remplacées par des fondus
  continus : coupure moteur au plafond de vitesse (elle hachait la force à
  60 Hz — 910 sauts > 100 kW/frame mesurés au banc sous plafond de panne,
  0 après), verrou de gravité excédentaire (autorité de traction en fondu
  sur 6 000 N au lieu du tout-ou-rien), bascule RÉGEN/traction (seuil
  2 000 N + hystérésis d'affichage 15/30 kW).
- Plafond de panne : la CIBLE du régulateur est bornée aussi côté 3D
  (porté du PC) — le régulateur ne pousse plus contre la limite.
- **Audit balayage 60 scénarios** (5 positions × 3 charges × 2 sens ×
  2 vitesses × 40 s) : zéro NaN, tension dans [0 ; 45 000 daN], accél
  bornée, jamais traction et régen simultanées, zéro survitesse, zéro
  à-coup hors pics d'inrush (voulus). Parité statique PWA↔PC intacte,
  16/16 tests desktop.

**v1.12.11** — traction/retenue en descente lourde + jauges (2D **et** 3D) :
- **Plus de traction fantôme en descente lourde** (constaté après une
  inversion en tunnel) : quand la gravité pousse déjà dans le sens de
  marche, le moteur reste coupé — la gravité accélère (bridée par la rampe
  de confort = retenue de l'entraînement) et le frein module.
- **Retenue régénératrice affichée** : la jauge puissance bascule en RÉGEN
  (cyan, valeur négative) — ~560 kW en descente chargée à 12 m/s, soit
  ~47 kWh par descente (datasheet CFD : ~42 kWh). Jamais affiché avant.
- **Tension câble : inertie signée par la rame lourde le long de SA pente**
  (T = m·g·sinθ + m·a) : une rame lourde qui dévale DÉCHARGE le brin —
  l'ancien code ajoutait l'inertie dans les deux cas.
- **Feed-forward du régulateur à deux pentes** : l'ancien raccourci
  mono-pente se trompait de signe quand l'asymétrie du profil l'emportait
  sur l'écart de masse (rame chargée en bas à 22 % vs contrepoids vide à
  29 %) — la rame dérivait vers l'équilibre au lieu de suivre la consigne.
- **Jauge de tension à l'échelle de service** (0–42 000 daN, plus 0–rupture :
  le vert faisait 12 % de la barre) : vert jusqu'à l'alerte 28 000 — le
  nominal 22 500 est une valeur de service, marquée d'un repère, pas un
  seuil d'alarme — orange 28–35 000, rouge au-delà, rupture hors échelle.
- Cadran vitesse : lecture km/h sortie du cadran (elle chevauchait les
  graduations basses).
- 16/16 tests physique desktop verts (les 2 nouveaux cas de descente
  asymétrique compris).

**v1.12.10** — audit de parité physique PWA/3D ↔ programme PC (le port 3D
datait de la v1.9.1 et avait raté plusieurs corrections) :
- **Passagers enfin embarqués dans la 3D** : trafic skieur asymétrique comme
  sur PC (montée chargée 180–334 pax, descente quasi vide, contrepoids
  inversé), re-tirage à chaque demi-tour — avant, les deux rames restaient à
  0 pax → déséquilibre nul, gravité nette nulle, compteur pax figé à 0.
- **Pente locale de CHAQUE rame** dans la gravité nette et le frottement
  (profil asymétrique 8 % → 29,5 % → 6 % ; l'ancien port appliquait la pente
  de la rame pilotée aux deux).
- **Tension câble complète** : poids propre du câble (11 kg/m, jusqu'à
  ~9 900 daN quand la rame lourde est en bas) + pente locale de la rame
  LOURDE — la jauge évolue maintenant le long du trajet comme sur PC.
- **Interpolation physique linéaire** (comme le PC) : gravité/tension/altitude
  **identiques au dixième près** sur tout le profil (banc de parité 5 points) ;
  le smoothstep reste réservé à la géométrie 3D.
- **Arrêt d'urgence = frein poulie 1,25 m/s²** (norme passagers debout, comme
  le PC depuis l'audit décélérations) : arrêt depuis 12 m/s en montée chargée
  en 37 m — la table PC donne 38 m.
- **Docking final v1.12.3 porté** (0,15 m/s² sur 2,5 m — fini l'entrée en gare
  interminable), auto-park après arrêt d'urgence, bleed survitesse bidirectionnel.
- Banc validé : montée pleine charge 7,1 min, vmax 12,0 m/s, tension max
  24 100 daN (pic inrush), P max 1 240 kW.

**v1.12.9** — retours d'essai iPad/PWA :
- **Câble & profil de ligne suivent la rame pilotée** : en scénario « rame 2 »,
  c'est le bon brin (voie droite) qui reste accroché à la cabine — visibilité,
  animation des torons et coupe fragment échangées ; le mini-profil étiquette
  la rame pilotée « R2 » et l'opposée « R1 ».
- **Plus d'annonce intempestive après le demi-tour** : l'annonce de sortie
  (« Sortie des passagers » amont/aval) ne se déclenche plus automatiquement à
  l'ouverture des portes du terminus — elle était perçue comme une annonce de
  panne. Elle reste diffusable à la demande (bouton ANNONCES).
- **Parois du tunnel translucides en vue extérieure** (alpha 0,22, faces avant
  coupées) : on voit la rame à l'intérieur du tube ; opaques en vue cockpit.
- **Bouton PRÊT/DÉPART actif en mode auto** : il force le départ sans attendre
  les 30 s de stationnement (l'automate embraie sur la séquence lancée).
- **Arrêt d'urgence adouci** : décélération 5,0 → 3,0 m/s² et rampe 8 → 4/s
  (jerk divisé par ~3), reste plus ferme que le frein de service (2,5).
- **Menu des annonces audio** : nouveau bouton ANNONCES → 14 messages
  (sortie, incidents, évacuation, remise en route…) diffusables à la demande,
  avec STOP et FERMER.

**v1.12.8** — vue 3D : rebond élastique du câble à l'arrêt en gare basse
(±31 cm, T ≈ 6 s, amorti — millimétrique en gare haute : l'asymétrie sort
de la longueur du câble), arrivée temporisée 15 s frein tambour serré
avant l'ouverture des portes, sélecteur de scénario au démarrage (gare de
départ + rame 1/2), boutons de conduite grisés en mode auto, bouton PANNE
protégé (double-tap), habillage tactile nettoyé.

**v1.12.7** — retours d'essai iPad/web généralisés au desktop :
- **Annonces vocales réparées dans les builds exportés** (le viewer 3D
  autonome n'en jouait aucune depuis toujours : le scan des MP3 ne voyait
  pas les noms remappés `.import` des exports).
- **Séquence de départ en 3 phases aux durées réelles des enregistrements** :
  annonce « fermeture des portes » (7,5 s) → fermeture des portes (7,0 s) →
  buzzer 8 s (gare basse) / 6 s (gare haute) → traction.
- Annonce « zone Grande Motte » en approche finale de la gare haute
  uniquement (plus d'annonce fantôme à quai), défilement 3D interpolé
  (fini les saccades à haute fréquence d'affichage), arrêt de panne par
  frein d'urgence rampé (2,5 m/s², plus d'arrêt sec), pannes aléatoires du
  mode auto désactivées, néons en allumage progressif.
- **Version Web/PWA jouable sur tablette** (Safari/Chrome, contrôles
  tactiles, audio anti-mode-silencieux iPad).

**Fidélité au réel** (calibrée sur photos/vidéos embarquées + témoignage
d'un utilisateur régulier de la ligne) :
- **Évitement en deux tubes séparés** (conforme au chantier de 1991 : « tube
  d'évitement » distinct, contrairement à Val d'Isère) avec zones de fusion
  binoculaires calculées aux extrémités ; les deux voies divergent
  symétriquement, l'évitement est décalé 25 m vers l'aval (la rame montante
  est à l'abri dans son tube avant l'arrivée de la descendante).
- **Voie fidèle** : blochets indépendants sous chaque rail, longrine centrale
  continue portant les 256 paires de galets du câble. **Gares** : quais en
  escalier de 3 m des deux côtés (marches-paliers calées sur la pente, nez
  alu en bas / rouges en haut), sans garde-corps.
- **Tunnel éclairé uniformément** tout du long, un néon sur deux allumé.
- **Physique vérifiée au banc** : tension du câble avec son poids propre
  (~22 000 daN en bas → ~4 000 en haut), rebond élastique à l'arrêt en gare
  basse (k = EA/L : ±27 cm, période ~7 s — millimétrique en gare haute),
  freins réels (arrêt d'urgence poulie 1,25 m/s² ≠ parachute Belleville
  3,6 m/s²), cascade de survitesse +10/+12/+20 %, **entrée en gare à
  0,75 m/s**, verrou du contacteur de traction (aucun départ possible sans
  séquence PRÊT + buzzer).
- **Son asservi** : boucles d'ambiance réelles sans couture, hauteur moteur
  calibrée 172→202 Hz selon la vitesse, croisement synchronisé à la
  géométrie de l'évitement (position ET vitesse de lecture), freinage
  d'approche et ambiances de quai réels, ducking sous les annonces.

**Sécurité & robustesse** :
- Auto-update vérifié **SHA-256** (`SHA256SUMS` publié par le CI), sortie et
  swap fiabilisés, journal dans `%TEMP%\perce_neige_update.log`.
- Vue 3D sans Godot installé : viewer publié en asset de release,
  **téléchargement automatique** proposé au premier F4 (mode source).
- Intégration 3D blindée : watchdog, heartbeat UDP, auto-fermeture du
  viewer orphelin, validation des paquets.
- **16 tests physiques anti-régression** exécutés par le CI à chaque push.

**Performance 3D** : géométrie en tronçons de 120 m + échantillonnage
adaptatif (1,64 M → 0,73 M vertices, frustum culling efficace), lumières
activées à moins de 450 m des rames, préréglages
`--quality=low|medium|high`, diagnostic `--mesh-stats`.

---
