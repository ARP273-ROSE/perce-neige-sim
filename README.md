![Perce-Neige Simulator](logo.png)

# Perce-Neige Simulator

![Python](https://img.shields.io/badge/python-3.9+-blue.svg)
![License](https://img.shields.io/badge/license-MIT-green.svg)
![Platform](https://img.shields.io/badge/platform-Windows%20%7C%20Linux%20%7C%20macOS%20%7C%20Web-lightgrey.svg)

**Conduisez le plus long funiculaire de France, puis tout le domaine de
Tignes – Val d'Isère.**

Le *Perce-Neige* relie Val Claret (2 111 m) au glacier de la Grande Motte
(3 032 m) par 3 474 m de tunnel. Le simulateur le reproduit d'après le réel :
physique, pupitre, sons et annonces de la cabine, pannes documentées.

Autour de lui, tout le domaine est en 3D sur 21 × 17 km :
- le relief, avec ses 420 pistes ;
- les 63 remontées, à prendre ou à piloter : Funival, 3S de l'Olympique,
  téléphériques, télécabines, télésièges, téléskis ;
- un skieur jouable, seul ou à plusieurs ;
- les tracés de Coupe du monde, avec les vrais coureurs.

À l'origine, un programme TI-84 de 2006.

*English: the interface follows the system language at first launch and
switches with the `L` key or **Display → Language**; the driver's manual
exists in English (`manuel-en.pdf`). Downloads: Windows installer, macOS
`.dmg` (Apple Silicon and Intel) and Linux `.tar.gz` (x86_64 and ARM64) on
the [latest release page](https://github.com/ARP273-ROSE/perce-neige-sim/releases/latest);
all of them update themselves. Web version: <https://funiculaire.giff.re>.*

---

## En images

| | |
|---|---|
| ![Gare amont du téléphérique de la Grande Motte](docs/captures/telepherique.jpg) | ![Télésiège de Bollin](docs/captures/telesiege.jpg) |
| Téléphérique de la Grande Motte, gare amont | Télésiège de Bollin |
| ![Télécabine de Solaise](docs/captures/telecabine.jpg) | ![Val d'Isère la nuit](docs/captures/nuit.jpg) |
| Télécabine de Solaise | La nuit : gares et véhicules éclairés |
| ![Téléski du 3000](docs/captures/teleski.jpg) | |
| Téléski du 3000, gare de départ | |

Le manuel du joueur, en français et en anglais : [`manuel-fr.pdf`](manuel-fr.pdf), [`manuel-en.pdf`](manuel-en.pdf)
(aussi dans le jeu, touche `F6`).

## Jouer

|                 | PC (Windows, Linux, macOS) | Web, tablette, téléphone |
|-----------------|----------------------------|--------------------------|
| **Où**          | [Installeur Windows](https://github.com/ARP273-ROSE/perce-neige-sim/releases/latest/download/PerceNeigeSimulator-Setup.exe) (lien permanent), paquets macOS et Linux sur la [dernière version](https://github.com/ARP273-ROSE/perce-neige-sim/releases/latest) | <https://funiculaire.giff.re> |
| **Quoi**        | Poste complet du Perce-Neige (vue en plan, coupe du terrain, machinerie, journal) **et** la 3D plein écran, accélérée par un module C++ ; décor HD facultatif | La même 3D, tactile, installable comme application, hors ligne |
| **Mise à jour** | Automatique au démarrage | Automatique |

- **Windows** : l'installeur s'installe dans le profil, sans mot de passe
  administrateur. Au premier lancement, « Windows a protégé votre
  ordinateur » (installeur non signé) : *Informations complémentaires*, puis
  *Exécuter quand même*.
- **macOS** : `…-macos-arm64.dmg` (Apple Silicon) ou `…-macos-x86_64.dmg`
  (Intel), à glisser dans Applications ; application non signée, donc au
  premier lancement clic droit → *Ouvrir*.
- **Linux** : `…-linux-x86_64.tar.gz` (ou `arm64`), à décompresser, puis
  `./installer.sh` (dans `~/.local/share`, sans `sudo`, avec l'entrée de menu).
- **Décor HD (PC)** : relief au mètre (IGN LiDAR HD), bâtiments et
  orthophotographie, environ 800 Mo. Il est proposé au premier lancement et
  se télécharge pendant qu'on joue.

Le journal d'exploitation, les records et les réglages vivent dans le profil
de l'utilisateur et survivent aux mises à jour comme aux réinstallations.

---

## Ce qu'il y a dans le jeu

### Le Perce-Neige

- **Physique** :
  - pente réelle : 8 % en bas, 30 % au milieu, 6 % en haut ;
  - masse selon la charge, roulement et traînée ;
  - moteurs à enveloppe P = F·v avec régénération ;
  - trois freinages : frein de service (2,5 m/s²), frein d'urgence de poulie
    (1,25 m/s²) et parachute sur rail (3,6 m/s²) ;
  - câble élastique : rebond, recul de la rame pleine en gare basse ;
  - contrepoids = l'autre rame.

  Le modèle est audité et chiffré avec SageMath (`AUDIT_PHYSIQUE_VOYAGES.md`).
- **Régulateur Von Roll** : consigne en % de 12 m/s, approche programmée,
  rampement à 1 m/s, arrêt au repère, vigilance homme-mort.
- **Tunnel et gares d'après vidéos et photos** :
  - évitement Abt dessiné (aiguillages, cœur en X, galets de déviation) ;
  - galets de ligne qui tournent, câble en chaînette, sortie de secours ;
  - salle des machines aux deux roues jaunes ;
  - Val Claret (état 2018), et la Grande Motte avec sa terrasse sur pilotis.
- **Pupitre** reproduit d'après photos, avec son écran Pro-face vivant.
  Ses boutons se cliquent dans la 3D.
- **Trois modes** :
  - Normal ;
  - Défi : le trajet est noté sur 100 ;
  - Pannes : 15 pannes tirées d'incidents documentés (STRMTG, Glória
    Lisbonne 2025, Kaprun 2000, Carmelit, Perce-Neige 2008…), chacune avec
    sa procédure de reprise. Le modèle est dans `AUDIT_PHYSIQUE_PANNES.md`.
- **Exploitation automatique** : journée de 08:45 à 16:45, embarquements,
  croisements, demi-tours. Le journal SQLite se consulte avec F5.
- **Sons** :
  - ambiance réelle de la cabine et du quai ;
  - annonces authentiques en cinq langues ;
  - le vrai buzzer en guise de klaxon ;
  - en salle des machines, le son réel de la gare haute, qui suit la vitesse
    du câble.

### Les remontées du domaine

Les 63 lignes sont posées à leur place réelle. Pour chacune :
- **Données réelles** : pylônes (positions OpenStreetMap et vidéos), tableau
  des balanciers, vitesse, espacement, fiche technique. Détail dans
  `REMONTEES.md`.
- **Mécanique** :
  - câble en chaînette, qui fléchit sous le poids de chaque véhicule ;
  - pinces débrayables avec came et ressorts ;
  - lanceurs à pneus et poulies qui tournent ;
  - garde-corps, bulles, portes des cabines, perches à enrouleur.
- **Appareils particuliers** :
  - le **Funival**, funiculaire de Val d'Isère : machinerie, viaduc, sons
    réels ;
  - le **3S de l'Olympique** : cabines Zeta, deux porteurs par voie,
    cavaliers ;
  - les **téléphériques** de la Grande Motte et du Fornet : poulies de
    renvoi, ancrages ;
  - les **téléskis** débrayables et à enrouleur : la perche tire vraiment
    le skieur.
- **Poste de commande** :
  - marche, arrêt normal, arrêt d'urgence ;
  - vitesse à 40, 70 ou 100 % ;
  - puissance au câble calculée.
- **Évacuation** : sur une remontée arrêtée en ligne, on descend à la corde.

### Le skieur

- On marche dans les gares, on prend les rames, les cabines, les sièges et
  les perches, et on va au poste. Sur PC, F9 ou MODE SKIEUR ; sur le Web,
  SKIEUR.
- **Ski** :
  - glisse physique : pente, carres, neige, air, chasse-neige, schuss ;
  - virages coupés : le ski taillé (rayon 30 m en géant) tient jusqu'à
    ~4 g, charge affichée ;
  - pistes d'OpenStreetMap damées et balisées ;
  - sauts et vent.

  Suivi du chantier dans `SKIEUR.md`.
- **Carte des pistes** : toucher une remontée pour s'y rendre.
- **Fantômes** : les vraies descentes d'un skieur, à battre.
- **Coupe du monde** :
  - Face de Bellevarde : géant et slalom, en alternance un jour sur deux ;
  - OK : super-G et descente dames.

  Le placement des portes suit le règlement FIS. Les tracés ont leur cabane
  de départ, leur ligne d'arrivée et leurs filets rouges. Les coureurs
  réels des courses de 2021 à 2025 (les 30 premiers dossards, départ et
  arrivée aux altitudes de chaque édition) attendent derrière la cabane,
  y entrent puis s'élancent à travers la baguette, avec leur dossard,
  leur nom et leur vrai temps. Teinture bleue officielle au sol ; la piste
  de course est fermée au public. Partez de la cabane : votre manche est chronométrée, chaque porte
  est contrôlée et des piques commentent votre course.
- **À plusieurs** : PC et tablette skient dans le même salon (bouton
  MULTIJOUEUR, code à partager). Les remontées sont calées entre joueurs,
  pilotage partagé compris.
  Pannes, réglages des remontées, heure et météo sont les mêmes pour tous.
  Le ping s'affiche dans le panneau réseau.
  Le groupe monte dans le même véhicule, avec des places gardées ; les
  remontées sont privatisées quand il est à la gare.

### La vie du domaine

- **Skieurs des pistes** : débutants, experts, ESF (les élèves suivent
  leur moniteur). Leur affluence suit l'heure et le débit des remontées en
  marche : ils sortent à l'arrivée des appareils, patinent jusqu'à la gare
  en bas et font la queue si elle est arrêtée.
- **Faune** : marmottes au printemps et en été, hardes de chamois dans les
  pentes raides, chocards autour des gares, gypaète barbu au-dessus des
  crêtes, et un dahu, très rare.
- **Décors (PC)** : bâtiments 3D de Val d'Isère et Tignes (chalets, immeubles,
  hôtels), routes, barrage du Chevril. Au loin, l'horizon réel jusqu'à
  ~75 km : mont Blanc, Grand Paradis.
- **Heure de jeu** : heure réelle de Tignes ou date choisie, accélérable
  (×10, ×60, ×360). Elle règle :
  - le Soleil et la Lune à leur vraie place, et le ciel étoilé réel ;
  - l'aube, le crépuscule et la nuit : gares et cabines éclairées, frontale
    du skieur ;
  - les dameuses, de 17 h 30 au matin, treuillées sur les pentes raides.
- **Météo** : jours de neige, brouillard, vent.
- **Piques** : des remarques selon ce que fait le joueur.

---

## Les modes automatiques, en clair

| Mode | Commande | Ce qu'il fait |
|------|----------|---------------|
| **Pilote auto** (PC) | `A` | **Un voyage** tout seul, puis rend la main. |
| **Service auto** | `X` (Web : aussi `F3`) | **Tout le service** du funiculaire : embarquements, horaires, départs enchaînés, pannes du mode Pannes. `Maj+X` = 24 h/24. |
| **Boucle du skieur** | `B` / BOUCLE | **Le skieur** fait la boucle seul : gare, rame, terrasse, ski, retour. |

Conduire à la main, c'est n'en utiliser aucun. En Défi et en Pannes, on
conduit soi-même.

---

## Commandes (PC)

L'écran d'accueil (F1) reprend ces touches.

**Conduite du Perce-Neige**

| Touche            | Action                                          |
|-------------------|-------------------------------------------------|
| `↑` / `↓`         | Consigne de vitesse ± (% de 12 m/s)             |
| `Espace` / `B`    | Frein de service (maintenir)                    |
| `Maj`             | Arrêt d'urgence, frein poulie 1,25 m/s² (maintenir) |
| `3` / `4`         | Arrêt électrique / arrêt d'urgence, verrouillés |
| `V`               | PRÊT (en service, le départ suit tout seul)     |
| `Z`               | DÉPART forcé (Défi)                             |
| `I`               | Inverser le sens (à l'arrêt)                    |
| `W` / `G`         | Vigilance marche-arrêt / acquitter              |
| `D` `H` `C` `J`   | Portes, phares, éclairage cabine, éclairage du tunnel |
| `K`               | Klaxon (maintenir)                              |
| `A` / `X` / `Maj+X` | Pilote auto / service auto / 24 h/24          |
| `N` / `Retour arrière` | Couper ou remettre tout le son / couper l'annonce en cours |
| `F2`              | Console des annonces                            |
| `F4`              | Vue : profil → dessinée → 3D                    |
| `O`               | Vue 3D : cabine → extérieure → salle des machines |
| Molette (vue 3D)  | Loupe sur le pupitre et l'écran Pro-face        |

**Fenêtre et système**

| Touche            | Action                                          |
|-------------------|-------------------------------------------------|
| `F9`              | Mode skieur / mode conduite                     |
| `F12`             | Vue 3D plein écran / poste du Perce-Neige       |
| `Tab`             | Replier ou déplier le pupitre en surimpression  |
| `F11`             | Plein écran / fenêtre                           |
| `P`               | Pause                                           |
| `Échap`           | Retour à l'écran titre (depuis l'écran titre : quitter) |
| `M` / `F`         | Mode normal-défi-pannes / choix de la panne     |
| `R` / `Entrée`    | Nouveau voyage                                  |
| `F1` / `F3` / `F5` / `F6` | Aide / la vraie machine / journal / manuel PDF |
| `F7` / `F8`       | Volume −/+                                      |
| `F10`             | Relevé de fluidité (une minute)                 |
| `L`               | Langue FR / EN                                  |
| Menu Affichage    | Qualité 3D, taille de l'interface, heure de jeu |

**Skieur**

| Touche                     | Action                                     |
|----------------------------|--------------------------------------------|
| `Z` `Q` `S` `D` / flèches  | Avancer (en courant ; `Maj` pour marcher)  |
| `Espace`                   | À pied : se hisser sur un obstacle (2,2 m au plus) |
| À ski                      | `Q` / `D` tourner, `Z` pousser, `S` chasse-neige, `Maj` schuss |
| `E`                        | Agir : chausser, piloter, lâcher la perche, corde |
| `G`                        | Grimper à l'échelle d'un pylône            |
| `U`                        | Évacuer la rame arrêtée en tunnel          |
| `M`                        | Carte des pistes                           |
| `V` / `T`                  | Caméra 1re-3e personne / vues de la remontée (orbite, pylône, gare, travelling, drone) |
| `H` `C` `K`                | Phares, éclairage, klaxon du véhicule où l'on est |
| `B`                        | Boucle automatique du skieur               |
| `X`                        | Service auto du funiculaire                |
| `P`                        | Rejoindre un autre joueur du salon (fenêtre 3D) |
| `N`                        | Descendre à la gare intermédiaire d'une ligne continue (fenêtre 3D) |
| `Page haut` / `Page bas`   | Heure de jeu +1 h / −1 h                   |
| Glisser, molette           | Regarder, rapprocher la caméra             |

Sur PC, `P` et `N` ont leur sens de skieur dans la fenêtre 3D ; dans la fenêtre du poste, ils
mettent en pause et coupent le son.

**Dameuse** (monter avec `E`, comme dans un véhicule)

| Touche                     | Action                                     |
|----------------------------|--------------------------------------------|
| `Z` `Q` `S` `D` / flèches  | Conduire                                   |
| `B`                        | Conduite aux deux leviers (`Z`/`S` chenille gauche, `↑`/`↓` chenille droite) |
| `L` / `F`                  | Lever ou baisser la lame / fraise          |
| `T`                        | Treuil (pentes raides)                     |
| `K`                        | Atteler ou poser un canon à neige          |
| `G` / `H`                  | Gyrophare / phares                         |
| `C` / `X`                  | Céder le volant / refuser une demande ; passager : `C` demande le volant |

En ligne de commande : `--heure-jeu=2026-02-15T21:30 --acceleration=60`
(ou `--heure-jeu=reelle`).

## Commandes (version Web)

Sur tablette, tout passe par les boutons à l'écran. En vue cabine, le
pupitre 3D se touche du doigt. Pour le skieur :
- joystick en bas à gauche ;
- un doigt glissé ailleurs pour tourner la vue ;
- CHAUSSER, puis le joystick tourne, pousse ou freine ;
- COURIR / schuss pour accélérer.

Au clavier, ce sont les mêmes touches que sur PC. `K` passe en skieur et
`F3` lance le service automatique.

---

## La vraie machine

Sources : Wikipédia (FR + EN), remontees-mecaniques.net, page CFD du
matériel roulant. Le détail est dans `SOURCES.md`.

| Caractéristique              | Valeur                          |
|------------------------------|---------------------------------|
| Longueur (le long de la pente) | 3 474 m                       |
| Dénivelé                     | 921 m (Val Claret 2 111 m → Grande Motte 3 032 m) |
| Pente maximale               | 30 %                            |
| Vitesse                      | 12 m/s maxi, ≈ 10,1 m/s en croisière |
| Rames                        | 2 × 2 voitures, 334 passagers + 1 conducteur |
| Masse à vide / en charge     | 32,3 t / 58,8 t                 |
| Motorisation                 | 3 × 800 kW à courant continu, en gare haute |
| Câble                        | Fatzer 52 mm, 191 200 daN à la rupture |
| Tunnel / écartement          | Ø 3,9 m mini / 1 200 mm         |
| Évitement                    | ≈ 200 m, aiguillages Abt        |
| Constructeur, ouverture      | Von Roll / CFD, 14 avril 1993   |

---

## Documentation

| Fichier | Contenu |
|---------|---------|
| `guide-rapide.pdf` | Guide illustré de 5 pages : installer, premier voyage, 3D, skieur, réglages pour un ordinateur modeste |
| `manuel-fr.pdf` / `manuel-en.pdf` | Manuel du conducteur (F6) |
| `guide_theorique.pdf` | Formules, sources réglementaires, calibration audio |
| `REMONTEES.md` | Modèles des remontées : données, pylônes, véhicules, gares |
| `SKIEUR.md` | Le skieur jouable : chantier et choix |
| `AUDIT_PHYSIQUE_VOYAGES.md`, `AUDIT_PHYSIQUE_PANNES.md` | Audits du modèle physique ; scripts SageMath dans `audit_physique/` |
| `docs/AUDIT_MOTEUR.md` | Audit du moteur 3D et des performances |
| `SOURCES.md`, `research_*.md` | Sources techniques et historiques |
| `CHANGELOG.md` | Journal détaillé des versions |

---

## Depuis les sources

```bash
./launch.sh       # Linux / macOS  (launch.bat sous Windows)
# ou à la main :
pip install -r requirements.txt
python perce_neige_sim.py
```

| Partie | Comment |
|--------|---------|
| **Viewer 3D** | `godot_project/` (Godot 4.6). Le binaire n'est pas dans le dépôt : au premier lancement de la 3D, l'application le télécharge depuis la dernière release (contrôle SHA-256), sinon `./build_godot_viewer.sh`. |
| **Module C++** | `gdextension/` : câbles, véhicules et fusion des maillages, sur plusieurs cœurs, pour le PC. Sans lui, le jeu tourne en GDScript seul, comme la version Web. |
| **Tests** | `QT_QPA_PLATFORM=offscreen pytest tests`. Bancs Godot : `godot --headless --fixed-fps 60 --path godot_project -s bench_<nom>.gd`. |
| **Multijoueur** | Relais `reseau/relais/` (Python asyncio + websockets). Il ne calcule rien du jeu : il redistribue. |
| **Version Web** | `bash deploy_web.sh` |
| **Release PC** | Un tag `v*` déclenche GitHub Actions, qui construit et publie les paquets des trois systèmes. |

---

## Données et licence

Code sous licence MIT. Auteur : ARP273-ROSE (original TI-Basic 2006,
portage PyQt6 et Godot 2026).

- **Relief et images** : IGN RGE ALTI, LiDAR HD, BD TOPO et
  orthophotographie (Licence Ouverte Etalab 2.0).
- **Horizon lointain** : Terrain Tiles (AWS Open Data : SRTM, GMTED, EU-DEM
  produit avec des données Copernicus).
- **Pistes et remontées** : © les contributeurs d'OpenStreetMap (ODbL).
- **Résultats des courses** : base de résultats publique de la FIS.
- **Sifflements de marmotte** (`godot_project/sounds/marmotte_sifflement_*.wav`) : extraits de
  « [Alpine marmot call](https://commons.wikimedia.org/w/index.php?search=Alpine+marmot+call) », TanguyLoïs, Wikimedia Commons,
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) (découpés, filtrés, normalisés ; mêmes conditions).
- **Modèles 3D** (communs avec Cimes ; `godot_project/modeles/` dans le dépôt, les autres dans
  `godot_project/modeles_prives/`, hors dépôt, utilisés s'ils sont présents, sinon dessin du moteur) :
  - dameuse : auteur cgjoe (2020), commande privée, utilisé avec autorisation ;
  - cabine de télécabine (8 et 10 places) : HOSP Creative Design, licence achetée (modèle modifié, logo retiré) ;
  - siège de télésiège 4 places : licence achetée (modèle modifié ; auteur non indiqué dans le fichier) ;
  - maquettes à imprimer de la cabine du téléphérique de l'Aiguille du Midi, de la télécabine « œuf » et du
    siège « goutte d'eau » : Idest Design, fichiers achetés (remis à l'échelle réelle, assemblés, siège adapté en 2 places) ;
  - cabine Omega V, cabine et pylône de 3S (découpé en tête, module de treillis et ancrage), skis et chaussures : licences
    achetées (modèles modifiés, textures de marque non reprises ; auteurs non indiqués).
- **Enregistrements sonores de la ligne du Gornergrat** : commande privée, utilisés avec autorisation
  (`godot_project/modeles_prives/sons/`, hors dépôt ; sinon sons synthétisés).
- **Sons de téléphérique va-et-vient** (cabine et quai) : extraits de la piste son de la vidéo
  « Meiringen-Reuti », chaîne Gondelbahn Monde (<https://youtu.be/bahA1ftSevs>), utilisés avec l'autorisation
  de l'auteur (découpés, filtrés, mis en boucle ; `godot_project/modeles_prives/sons/`, hors dépôt ; sinon le
  son synthétisé du quai).
- **Sons de train à crémaillère** (`godot_project/sounds/trains/prises/train_cremaillere.ogg`,
  `train_cremaillere_tres_lent.ogg`) : extraits de la piste son d'une vidéo en cabine de conduite, descente du
  Jungfraujoch, chaîne lorirocks777 (<https://youtu.be/XgqSIz25HUw>), utilisés avec l'autorisation de l'auteur
  (découpés, mis en boucle, ramenés à la vitesse de référence).
- **Sons de traction, de démarrage, de freinage et sifflet des trains**
  (`godot_project/sounds/trains/prises/train_traction.ogg`, `train_demarrage.ogg`, `train_freinage.ogg`,
  `train_sifflet.ogg`) : extraits de la piste son d'une vidéo de la montée de la Kleine Scheidegg au Jungfraujoch,
  chaîne AKSense - Zurich (<https://youtu.be/GtSnut0R_DI>), utilisés avec l'autorisation de l'auteur (découpés,
  filtrés, mis en boucle ; `outils/sons_jungfrau_reels.py`).
- **Annonce de bord du tricâble de Grindelwald au glacier de l'Eiger**
  (`godot_project/sounds/remontees/3s_annonce_eiger.ogg`) : extrait de la piste son d'une vidéo du trajet en cabine,
  chaîne AKSense - Zurich (<https://youtu.be/rExb4ZwZ77A>), utilisé avec l'autorisation de l'auteur (découpé, filtré
  ; même outil).
- **Logos de Tignes, de Val d'Isère et de la STGM** (`godot_project/logos/`) : redessinés d'après photos pour ressembler aux
  vraies remontées. Ces marques restent la propriété de leurs titulaires et ne sont pas couvertes par la licence MIT ;
  ce simulateur est indépendant, sans lien avec eux ni approbation de leur part.
- **Police des textes 3D** : Liberation Sans (© Red Hat, Google, SIL Open
  Font License 1.1), dans `godot_project/fonts/` avec sa licence.
- **Police des panneaux de piste** : Nunito (© The Nunito Project Authors, SIL Open Font License 1.1),
  dans `godot_project/fonts/` avec sa licence (`LICENCE_Nunito.txt`).
