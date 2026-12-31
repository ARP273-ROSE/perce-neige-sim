## Aide en jeu (bouton AIDE) : les commandes du skieur, des remontées, de la dameuse, de la carte et du jeu à plusieurs,
## par rubriques, en français ou en anglais (--langue=en du lanceur ; les noms de boutons restent ceux de l'écran).
## Sur tablette, les info-bulles des boutons ne se voient pas : c'est ici qu'elles se lisent. Même allure que
## PanneauHeure ; le manuel complet est dans docs/MANUEL.md.
extends RefCounted
## (sans class_name : chargé par preload — une classe globale neuve n'est connue qu'après un import de l'éditeur)

const NOM: String = "PanneauAide"

const RUBRIQUES: Array = [
	{"fr": ["À PIED", """Marcher : Z Q S D ou les flèches ; sur tablette, le joystick en bas à gauche.
On court par défaut ; Maj tenue, on marche.
Regarder : glisser la souris bouton enfoncé, ou un doigt sur l'écran. Zoom : molette ou deux doigts.
CAMÉRA (V) : par les yeux du skieur, ou derrière lui.
CHAUSSER (E) : dehors, sur la neige.
SE HISSER (Espace) : monter sur un quai ou un rebord devant soi, jusqu'à 2,20 m.
GRIMPER (G) : l'échelle d'un pylône, skis déchaussés ; G de nouveau pour changer de sens.
Ascenseur : entrer dans la cabine suffit, elle part toute seule."""],
	"en": ["ON FOOT", """Walk: arrow keys, or Z Q S D (W A S D on an English keyboard); on a tablet, the joystick at the bottom left.
You run by default; hold Shift to walk.
Look around: drag with a mouse button held, or one finger on the screen. Zoom: wheel or two fingers.
CAMÉRA (V): through the skier's eyes, or from behind.
CHAUSSER (E): put your skis on, outdoors, on snow.
SE HISSER (Space): climb onto a platform or ledge in front of you, up to 2.20 m.
GRIMPER (G): a tower ladder, skis off; G again to change direction.
Elevator: just walk into the car, it leaves by itself."""]},
	{"fr": ["À SKI", """Q et D (ou gauche et droite) : tourner.
Z (ou haut) : pousser sur les bâtons.
S (ou bas) : chasse-neige, pour freiner.
Maj tenue, ou bouton SCHUSS : prendre de la vitesse.
Tablette : pointez le joystick où aller ; vers vous, chasse-neige.
Après une chute : CHAUSSER (E).
DÉCHAUSSER (E) : pour marcher dans une gare."""],
	"en": ["SKIING", """Left and right (or Q and D; A and D on an English keyboard): turn.
Up: push with your poles.
Down: snowplough, to brake.
Hold Shift, or the SCHUSS button: gain speed.
Tablet: point the joystick where you want to go; towards you, snowplough.
After a fall: CHAUSSER (E).
DÉCHAUSSER (E): take your skis off, to walk inside a station."""]},
	{"fr": ["REMONTÉES", """Télésiège : avancez jusqu'à l'embarquement, on s'assoit tout seul ; à pied, les skis sont chaussés d'office.
Télécabine, 3S, téléphérique : entrez dans la cabine à quai. SORTIR (E) : en redescendre tant que les portes sont ouvertes.
Téléski : entrez dans le couloir de départ et attendez la perche. LÂCHER (E) : la lâcher en route.
En haut des téléskis, ralentissez à moins de 4 m du panneau vert : STOP (E), ou un clic ou un doigt sur son bouton rouge, arrête la ligne une minute, en cas de danger. Appuyer à nouveau : une minute de plus.
DESCENDRE ICI (N) : sur une ligne à plusieurs tronçons, descendre à la prochaine gare intermédiaire ; N de nouveau pour rester à bord.
Funiculaire et trains : entrez à pied, portes ouvertes ; chaque quai de train porte son numéro de voie.
VUE LIGNE (T) : autres vues, à bord.
Téléphérique : PILOTER (E), en route, pour prendre les commandes ; TOIT (G) pour monter sur le toit.
PUPITRE : marche, arrêt, vitesse, pannes de la remontée la plus proche.
Vent fort : la ligne ralentit ; au pupitre, TOUT RÉPARER ET REPARTIR rend la vitesse normale dix minutes. Tempête : elle s'arrête.
Ligne arrêtée loin d'une gare : CORDE pour être évacué jusqu'au sol.
FERMETURE : fermer la station ou une seule remontée. Elle se vide, range ses véhicules au garage quand elle en a un, puis s'arrête. La nuit, TOUT RALLUMER, RALLUMER CETTE REMONTÉE ou SORTIR UNE CABINE. Rien ne ferme sans vous le demander."""],
	"en": ["LIFTS", """Chairlift: move up to the boarding point, you sit down by yourself; on foot, your skis are put on for you.
Gondola, 3S, cable car: walk into the cabin at the platform. SORTIR (E): get out again while the doors are open.
Drag lift: enter the departure lane and wait for the pole. LÂCHER (E): let go on the way.
At the top of drag lifts, slow down within 4 m of the green sign: STOP (E), or a click or touch on its red button, stops the line for one minute, in case of danger. Press again for one more minute.
DESCENDRE ICI (N): on a line with several sections, get off at the next mid station; N again to stay on board.
Funicular and trains: walk in when the doors are open; each railway platform shows its track number.
VUE LIGNE (T): other views, on board.
Cable car: PILOTER (E), on the way, to take the controls; TOIT (G) to climb onto the roof.
PUPITRE: start, stop, speed and faults of the nearest lift.
Strong wind: the line slows down; at the desk, TOUT RÉPARER ET REPARTIR gives normal speed back for ten minutes. Storm: it stops.
Line stopped away from a station: CORDE, to be lowered to the ground by rope.
CLOSING: close the whole resort or a single lift. It empties, puts its vehicles away if it has a garage, then stops. At night, TURN EVERYTHING ON, TURN THIS LIFT ON or SEND ONE CABIN OUT. Nothing closes unless you ask."""]},
	{"fr": ["DAMEUSE", """Le jour, des dameuses sont garées en bas des pistes ; la nuit, elles travaillent.
Monter ou descendre : E, à moins de 6 m (bouton DAMEUSE). Si quelqu'un conduit déjà, on monte passager (deux places).
Conduire : Z et S avancer et reculer, Q et D braquer (ou les flèches, ou le joystick).
L lame · F fraise (levée d'office en marche arrière) · T treuil · G gyrophare · H phares.
B : deux leviers, un par chenille (Z S à gauche, flèches haut et bas à droite).
V : du poste, ou de dehors.
K (clavier) : à l'arrêt devant un canon à neige, l'atteler à la lame ; K de nouveau pour le poser.
Passer le volant : le passager le demande avec C ; le conducteur accepte avec C (CÉDER) ou refuse avec X (REFUSER). La dameuse s'arrête, puis les places s'échangent.
Au-delà de 33° de pente, il faut le treuil."""],
	"en": ["GROOMER", """By day, groomers are parked at the bottom of the runs; at night they are at work.
Get in or out: E, within 6 m (DAMEUSE button). If someone is already driving, you ride as a passenger (two seats).
Drive: up and down forwards and backwards, left and right to steer (or the joystick).
L blade · F tiller (lifted by itself in reverse) · T winch · G beacon · H headlights.
B: two levers, one per track (Z S, or W S, for the left one; up and down arrows for the right one).
V: from the cab, or from outside.
K (keyboard): stopped in front of a snow gun, hook it to the blade; K again to put it down.
Handing over the wheel: the passenger asks with C; the driver accepts with C (CÉDER) or refuses with X (REFUSER). The groomer stops, then you swap seats.
Above a 33° slope, you need the winch."""]},
	{"fr": ["CARTE ET HEURE", """CARTE (M) : les pistes autour de vous. Molette, + et − : zoom ; glisser : déplacer ; clic droit ou ◎ : revenir sur vous.
Toucher une remontée sur la carte : vous y êtes déposé.
HEURE DU JEU : date, heure, temps accéléré et météo (réelle, grand beau, jour de neige).
Page haut et Page bas : une heure de plus ou de moins.
La nuit : pistes fermées, dameuses au travail, lampe frontale allumée d'elle-même. Les canons à neige soufflent la nuit ou par grand froid."""],
	"en": ["MAP AND TIME", """CARTE (M): the runs around you. Wheel, + and −: zoom; drag: move; right click or ◎: back to you.
Touch a lift on the map: you are taken there.
HEURE DU JEU: date, time, faster time and weather (MÉTÉO RÉELLE: real, GRAND BEAU: sunny, JOUR DE NEIGE: snowy).
Page Up and Page Down: one hour later or earlier.
At night: runs closed, groomers at work, headlamp on by itself. Snow guns blow at night or in very cold weather."""]},
	{"fr": ["À PLUSIEURS", """MULTIJOUEUR : créer un salon, ou toucher un salon ouvert pour y entrer. Ordinateur et tablette jouent ensemble, sur la même station.
Le nom et la couleur se choisissent dans le même panneau.
REJOINDRE (P) : se poser à côté d'un autre joueur, sur la piste, dans son siège, sa cabine ou sa dameuse.
Les autres joueurs sont sur la carte."""],
	"en": ["TOGETHER", """MULTIJOUEUR: create a room (CRÉER UN SALON), or touch an open room to enter it. Computers and tablets play together, on the same resort.
Name and colour are chosen in the same panel.
REJOINDRE (P): land next to another player, on the run, in their chair, cabin or groomer.
The other players are shown on the map."""]},
	{"funi": true, "fr": ["FUNICULAIRE", """PILOTER (E) au poste de conduite, ou F9 de partout : conduire. MODE SKIEUR (F9) : revenir à pied.
Dans un navigateur, au poste de conduite :
Z et S (ou flèches haut et bas) : consigne de vitesse · Espace ou B : frein · Maj : arrêt d'urgence.
Entrée : prêt, puis départ (relâche aussi l'arrêt d'urgence) · D : portes · I : inverser le sens, à l'arrêt.
H phares · C éclairage de la cabine · J éclairage du tunnel · V ou O caméra · P pause.
M ou PARTIE NORMALE : partie normale, défi ou pannes · F : choisir une panne, en mode pannes.
F1 : panne au hasard, dans tous les modes · F2 : la lever.
R ou NOUVEAU VOYAGE : repartir après une panne grave.
SERVICE AUTO (F3, ou X en skieur) : les rames roulent toutes seules.
Sur ordinateur, le pupitre autour de la vue 3D porte ces mêmes commandes.
Rame arrêtée en tunnel : ÉVACUER (U), puis l'escalier de service."""],
	"en": ["FUNICULAR", """PILOTER (E) at the driver's desk, or F9 from anywhere: drive. MODE SKIEUR (F9): back on foot.
In a browser, at the controls:
Up and down arrows (or Z and S; W and S on an English keyboard): speed setting · Space or B: brake · Shift: emergency stop.
Enter: ready, then departure (also releases the emergency stop) · D: doors · I: reverse, when stopped.
H headlights · C cabin lights · J tunnel lights · V or O camera · P pause.
M or PARTIE NORMALE: normal game, challenge or faults · F: pick a fault, in faults mode.
F1: random fault, in every mode · F2: clear it.
R or NOUVEAU VOYAGE: start again after a serious fault.
SERVICE AUTO (F3, or X as a skier): the trains run by themselves.
On a computer, the desk around the 3D view has these same controls.
Train stopped in the tunnel: ÉVACUER (U), then the service stairs."""]},
	{"fr": ["ÉCRAN", """F11 : plein écran ou fenêtre (sur ordinateur).
MESURE (F10) : une minute de relevé de fluidité, pour aider à régler le jeu sur votre appareil.
QUITTER : fermer la station.
Le détail de l'image s'adapte tout seul à la machine."""],
	"en": ["SCREEN", """F11: full screen or window (on a computer).
MESURE (F10): a one-minute smoothness recording, to help tune the game for your device.
QUITTER: close the resort.
Picture detail adapts to your machine by itself."""]},
]


static func langue() -> String:
	return "en" if "--langue=en" in OS.get_cmdline_user_args() else "fr"


## Panneau au-dessus de tout, sous `parent`. Rend le calque créé.
## `funi` : la station a un funiculaire à conduire (sinon sa rubrique est laissée de côté).
static func ouvrir(parent: Node, l: String = "", funi: bool = false) -> CanvasLayer:
	var rubriques: Array = RUBRIQUES.filter(func(r: Dictionary) -> bool: return funi or not r.has("funi"))
	var lg: String = l if l != "" else langue()
	var cl := CanvasLayer.new()
	cl.name = NOM
	cl.layer = 96
	var voile: ColorRect = ColorRect.new()
	voile.color = Color(0.03, 0.05, 0.08, 0.88)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	cl.add_child(voile)
	var marge: MarginContainer = MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + c, 28)
	voile.add_child(marge)
	var boite: VBoxContainer = VBoxContainer.new()
	boite.add_theme_constant_override("separation", 16)
	marge.add_child(boite)
	var onglets: HFlowContainer = HFlowContainer.new()
	onglets.name = "Onglets"
	onglets.alignment = FlowContainer.ALIGNMENT_CENTER
	onglets.add_theme_constant_override("h_separation", 10)
	onglets.add_theme_constant_override("v_separation", 10)
	boite.add_child(onglets)
	var defile: ScrollContainer = ScrollContainer.new()
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	boite.add_child(defile)
	var texte: Label = Label.new()
	texte.name = "Texte"
	texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.mouse_filter = Control.MOUSE_FILTER_PASS         # (le doigt posé dessus fait défiler)
	texte.add_theme_font_size_override("font_size", 22)
	texte.add_theme_constant_override("line_spacing", 16)
	defile.add_child(texte)
	var montrer := func(k: int) -> void:
		texte.text = String(rubriques[k][lg][1])
		defile.scroll_vertical = 0
		for j in range(rubriques.size()):
			(onglets.get_child(j) as Button).set_pressed_no_signal(j == k)
	for k in range(rubriques.size()):
		var b: Button = PanneauHeure.bouton(String(rubriques[k][lg][0]), Vector2(170, 52))
		b.pressed.connect(montrer.bind(k))
		onglets.add_child(b)
	var f: Button = PanneauHeure.bouton("FERMER" if lg == "fr" else "CLOSE", Vector2(190, 56))
	f.name = "Fermer"
	f.toggle_mode = false
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.pressed.connect(cl.queue_free)
	boite.add_child(f)
	parent.add_child(cl)
	montrer.call(0)
	return cl
