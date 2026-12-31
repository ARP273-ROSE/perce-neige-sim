extends PanelContainer
## Volume général et son coupé, dans toutes les stations (bouton SON ; F7 et F8 : moins fort, plus fort). Le volume est retenu
## d'une partie à l'autre, le silence non. Dans la fenêtre du programme PC, c'est lui qui règle le son.

const Poste = preload("res://scripts/poste_remontee.gd")
const OuvertureJeu: GDScript = preload("res://scripts/ouverture_jeu.gd")
const FICHIER: String = "user://son.cfg"

static var niveau: float = 1.0           # 0 à 1 ; le gain est son carré, comme sur le programme PC
var _val: Label
var _barre: HSlider
var _b_muet: Button


static func charger() -> void:
	var c: ConfigFile = ConfigFile.new()
	if c.load(FICHIER) == OK:
		niveau = clampf(float(c.get_value("son", "volume", 1.0)), 0.0, 1.0)
	_appliquer()


static func _appliquer() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(niveau * niveau, 0.0001)))


static func regler(n: float) -> void:
	niveau = clampf(snappedf(n, 0.01), 0.0, 1.0)
	_appliquer()
	var c: ConfigFile = ConfigFile.new()
	c.set_value("son", "volume", niveau)
	c.save(FICHIER)


static func dire() -> String:
	return Poste._dit("Son coupé", "Sound off") if OuvertureJeu.son_coupe() else Poste._dit("Volume %d %%", "Volume %d %%") % roundi(niveau * 100.0)


func _ready() -> void:
	name = "PanneauSon"
	add_theme_stylebox_override("panel", Poste.fond_poste())
	custom_minimum_size = Vector2(360, 0)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var t: Label = Poste._texte(col, 20, Color(1, 1, 1))
	t.text = Poste._dit("Son", "Sound")
	var l: HBoxContainer = Poste._rang(col)
	var bleu: Color = Color(0.16, 0.40, 0.68)
	Poste._bouton(l, "−", bleu, 44.0).pressed.connect(func() -> void: regler(niveau - 0.1))
	_val = Poste._texte(l, 18, Color(1, 1, 1))
	_val.custom_minimum_size.x = 150.0
	_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Poste._bouton(l, "+", bleu, 44.0).pressed.connect(func() -> void: regler(niveau + 0.1))
	_barre = HSlider.new()
	_barre.max_value = 1.0
	_barre.step = 0.01
	_barre.focus_mode = Control.FOCUS_NONE
	_barre.custom_minimum_size.y = 28.0
	_barre.value_changed.connect(func(x: float) -> void:
		if absf(x - niveau) > 0.004:
			regler(x))
	col.add_child(_barre)
	var l2: HBoxContainer = Poste._rang(col)
	_b_muet = Poste._bouton(l2, _dit_muet(), Color(0.66, 0.40, 0.04), 44.0)
	_b_muet.toggle_mode = true
	_b_muet.pressed.connect(func() -> void: OuvertureJeu.couper_son(not OuvertureJeu.son_coupe()))
	Poste._bouton(l2, Poste._dit("FERMER", "CLOSE"), Color(0.22, 0.34, 0.56), 44.0).pressed.connect(func() -> void: visible = false)
	GlisserPanneau.activer(self)


static func _dit_muet() -> String:
	return Poste._dit("RENDRE LE SON", "SOUND ON") if OuvertureJeu.son_coupe() else Poste._dit("COUPER LE SON", "MUTE")


func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	Poste._ecrire(_val, dire())
	_barre.set_value_no_signal(niveau)
	_b_muet.text = _dit_muet()
	_b_muet.set_pressed_no_signal(OuvertureJeu.son_coupe())
