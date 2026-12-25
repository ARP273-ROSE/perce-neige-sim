class_name SonsSki
extends Node
## Sons des skis sur la neige (demande du 21/12/2026) : prises réelles faites sur les skis (outils/sons_ski.py), mélangées
## d'après le MOUVEMENT du skieur, jamais d'après les touches ni le joystick :
##   - à plat : la vitesse ;
##   - virage : l'accélération latérale de la trajectoire (v·ω), skis dans la trace (coupé) ou en travers (dérapé) selon
##     l'angle entre les skis et la vitesse ;
##   - chasse-neige, dérapage, freinage : la vitesse perdue en plus de la glisse et de l'air (travail de la neige).
## Les puissances sonores s'ajoutent. Muet à l'arrêt, à pied, en l'air, à terre, à bord d'une remontée ou d'un train
## (tiré par une perche : SonsRemontees a sa prise).
## Règle aussi le vent de dehors (SonsSkieur.vent_db) : bas, un peu plus fort avec l'air qui passe (vitesse et météo),
## toujours sous les skis.

const DOSSIER: String = "res://sounds/ski/"
enum {PLAT, VIRAGE, DERAPE, FREIN, CHASSE_LISSE, CHASSE_MEUBLE, PLAT_GRAINS, VIRAGE_GRAINS}
## [fichier, vitesse de la prise (m/s) : hauteur d'origine]. Chasse-neige et dérapage : vitesses mesurées au défilement de
## la neige ; plat et virage : vitesse non mesurable à l'image, allure courante d'une descente (médiane de traces de
## descentes : 6 m/s, trois quarts sous 9 m/s) — ESTIMÉ.
const PRISES: Array = [["ski_plat", 8.0], ["ski_virage", 8.0], ["ski_derape", 4.5], ["ski_frein", 2.5],
	["ski_chasse_lisse", 2.3], ["ski_chasse_meuble", 2.0], ["ski_plat_grains", 8.0], ["ski_virage_grains", 8.0]]
## Neige en grains (prises du 25/12/2026, neige de fin de journée) : sur piste, la neige damée du matin est travaillée par
## les passages ; part des prises « grains » de H_GRAINS_0 à H_GRAINS_1 heures de jeu — ESTIMÉ (le jeu ne compte pas les
## passages). Jamais hors piste ni sous la neige qui tombe (neige meuble).
const H_GRAINS_0: float = 11.0
const H_GRAINS_1: float = 15.0
## Vent à rafales de la météo (prise de crête du 25/12/2026) : muet sous U_RAF_0 m/s de vent là où est le skieur, niveau du
## fichier à U_RAF_1 (tempête) — ESTIMÉ. S'ajoute au vent léger, sans la marge sous les skis : la tempête couvre la glisse.
const U_RAF_0: float = 5.0
const U_RAF_1: float = 24.0
const DB_RAF_BAS: float = -30.0
const DB_PRISES: float = -20.0           # niveau efficace commun des fichiers (dBFS)

## Niveau à plat à 8 m/s, une fois mélangé (dBFS efficace) ; puissance en v^1,6, la loi de la prise du téléski (ESTIMÉ :
## les prises n'ont pas de niveau absolu).
const DB_PLAT: float = -31.5
const EXPOSANT: float = 1.6
## Contraste mesuré : +10 dB pour le chasse-neige à vitesse égale (2,2 m/s) ; +6 à +12 dB, selon les instants, entre un
## virage tenu et la glisse entre deux virages de la même descente. Retenu : 10 dB, soit neuf fois la puissance du plat en plus, atteinte à A_REF m/s² (virage appuyé des traces :
## 2,5 à 3,6 m/s² pour les 5 % les plus serrés ; chasse-neige du jeu : 3,2).
const RENFORT: float = 9.0
const A_REF: float = 3.0
const A_DROIT: float = 0.4               # m/s² : en dessous, tout droit (dévers, relief)
const A_MAX: float = 14.0                # au-delà, le renfort ne monte plus (+16 dB)
const DB_MAX: float = -19.0              # plafond du mélange (dBFS efficace), approché en douceur
const V_MUET: float = 0.25               # m/s : immobile
const COULEUR: float = 0.13              # hauteur en (v / v de la prise)^COULEUR — ESTIMÉ
const TAU_MESURE: float = 0.10           # s : lissage des accélérations mesurées
const TAU_MONTE: float = 0.06
const TAU_BAISSE: float = 0.10
const TAU_COUPE: float = 0.03            # skis décollés de la neige

## Vent (« diminue le vent », 21/12/2026) : −24 dB dans l'air calme (−16 avant), +3 dB à U_VENT, +7 à 30 m/s.
const DB_VENT: float = -24.0
const U_VENT: float = 15.0
const DB_FICHIER_VENT: float = -22.2     # niveau efficace de vent_dehors.wav
const MARGE_VENT: float = 6.0            # dB sous les skis
const DB_VENT_MIN: float = -34.0
const PENTE_VENT: float = 14.0           # dB/s

var skieur: SkieurJoueur = null
var domaine: DomaineSkiable = null       # damé ou non sous les skis
var _joueurs: Array = []
var amp: PackedFloat32Array = PackedFloat32Array()       # amplitude de chaque prise (1 = niveau du fichier)
var hauteurs: PackedFloat32Array = PackedFloat32Array()
# mouvement mesuré (bancs)
var v: float = 0.0
var a_virage: float = 0.0                # signée
var a_neige: float = 0.0                 # décélération due à la neige, glisse déduite
var biais: float = 0.0                   # angle entre skis et vitesse (rad)
var air: float = 0.0                     # vitesse de l'air sur le skieur (m/s)
var meuble: float = 0.0
var grains: float = 0.0
var u_meteo: float = 0.0                 # vent de la météo là où est le skieur (m/s)
var _v_prec: Vector3 = Vector3.ZERO
var _suivi: bool = false                 # le pas précédent était sur la neige : accélérations mesurables
var _t_neige: float = 0.0
var _db_vent: float = DB_VENT


func _ready() -> void:
	amp.resize(PRISES.size())
	hauteurs.resize(PRISES.size())
	hauteurs.fill(1.0)
	# (après le skieur : la vitesse de cette image)
	process_priority = 10
	for e in PRISES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		var st: AudioStream = load(DOSSIER + String(e[0]) + ".wav")
		if st is AudioStreamWAV:
			var w: AudioStreamWAV = (st as AudioStreamWAV).duplicate()
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = maxi(roundi(w.get_length() * w.mix_rate) - 1, 0)
			st = w
		p.stream = st
		p.volume_db = -80.0
		if PNConstants.safari_web():
			p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		add_child(p)
		_joueurs.append(p)


func _process(delta: float) -> void:
	if Prof.actif:
		var t0_prof: int = Time.get_ticks_usec()
		_process_corps(delta)
		Prof.ajouter("sons_ski", t0_prof)
	else:
		_process_corps(delta)


## Skis posés sur la neige, le skieur libre de son mouvement.
func sur_neige() -> bool:
	return skieur.actif and skieur.chausse and not skieur.embarque and not skieur.assis and skieur.support == null \
		and not skieur.a_terre() and not skieur.sur_echelle()


func _process_corps(delta: float) -> void:
	if skieur == null or delta <= 0.0:
		return
	var glisse: bool = sur_neige()
	var pose: bool = glisse and not skieur.en_vol
	_mesurer(delta, glisse)
	var cible: PackedFloat32Array = _melange() if pose else _rien()
	var coupe: bool = glisse and skieur.en_vol
	for i in range(PRISES.size()):
		var tau: float = TAU_COUPE if coupe else (TAU_MONTE if cible[i] > amp[i] else TAU_BAISSE)
		amp[i] = lerpf(amp[i], cible[i], 1.0 - exp(-delta / tau))
		var p: AudioStreamPlayer = _joueurs[i]
		if amp[i] < 0.0004:
			if cible[i] < 0.0004:
				amp[i] = 0.0
				if p.playing:
					p.stop()
				continue
		if not p.playing and p.stream != null:
			p.volume_db = -80.0
			p.play(randf() * p.stream.get_length() * 0.9)
		p.volume_db = linear_to_db(amp[i])
		if v > V_MUET:
			hauteurs[i] = lerpf(hauteurs[i], clampf(pow(v / float(PRISES[i][1]), COULEUR), 0.8, 1.3), 1.0 - exp(-delta / 0.15))
			p.pitch_scale = hauteurs[i]
	_vent(delta)


## Accélérations de la trajectoire, d'une image à l'autre : en travers (virage) ; le long, ce que la neige a pris en plus de
## la pente, de la glisse et de l'air.
func _mesurer(delta: float, glisse: bool) -> void:
	var w: Vector3 = skieur.velocity if glisse else Vector3.ZERO
	v = w.length()
	if glisse and _suivi and v > V_MUET and _v_prec.length() > V_MUET:
		var k: float = 1.0 - exp(-delta / TAU_MESURE)
		var a_lat: float = Vector2(_v_prec.x, _v_prec.z).normalized().angle_to(Vector2(w.x, w.z).normalized())
		# (signée : les à-coups des facettes du relief s'annulent, un virage reste)
		a_virage = lerpf(a_virage, clampf(a_lat / delta * v, -A_MAX * 2.0, A_MAX * 2.0), k)
		var long: float = -SkieurJoueur.G * w.y / v
		if not skieur.en_vol:
			var n_y: float = sqrt(maxf(1.0 - pow(w.y / v, 2.0), 0.0))
			var k_air: float = SkieurJoueur.K_AIR_SCHUSS if skieur._posture == 1 else SkieurJoueur.K_AIR
			var perdu: float = long - SkieurJoueur.MU_NEIGE * SkieurJoueur.G * n_y - k_air * v * v - (v - _v_prec.length()) / delta
			# (d'une facette du relief à l'autre, l'écart passe d'un signe à l'autre : la moyenne d'abord)
			a_neige = lerpf(a_neige, clampf(perdu, -A_MAX * 2.0, A_MAX * 2.0), k)
		var skis: Vector2 = Vector2(-sin(skieur._cap_ski), -cos(skieur._cap_ski))
		var e: float = absf(skis.angle_to(Vector2(w.x, w.z)))
		biais = lerpf(biais, minf(e, PI - e), k)
	elif v <= V_MUET or not glisse:
		a_virage = 0.0
		a_neige = 0.0
		biais = 0.0
	_suivi = glisse
	_v_prec = w
	var u: Vector3 = Meteo.vent_monde(Time.get_ticks_msec() / 1000.0, skieur.global_position.y)
	u_meteo = u.length()
	air = (w - LigneRemontee.vent_monde(Time.get_ticks_msec() / 1000.0)).length()
	if glisse:
		_t_neige -= delta
		if _t_neige <= 0.0:
			_t_neige = 0.5
			meuble = Meteo.flocons()
			if domaine != null and is_instance_valid(domaine) and domaine.hors_piste(skieur.global_position):
				meuble = 1.0
			grains = smoothstep(H_GRAINS_0, H_GRAINS_1, HeureJeu.heure()) * (1.0 - meuble) if HeureJeu.heure() < 20.0 else 0.0


func _rien() -> PackedFloat32Array:
	var c: PackedFloat32Array = PackedFloat32Array()
	c.resize(PRISES.size())
	return c


## Amplitude voulue de chaque prise.
func _melange() -> PackedFloat32Array:
	var c: PackedFloat32Array = _rien()
	if v <= V_MUET:
		return c
	# (l'approche de l'arrêt s'éteint en douceur, de 1 m/s à l'immobilité)
	var base: float = pow(10.0, DB_PLAT / 10.0) * pow(v / 8.0, EXPOSANT) * smoothstep(V_MUET, 1.0, v)
	var p_vir: float = RENFORT * clampf(absf(a_virage) - A_DROIT, 0.0, A_MAX) / A_REF
	var p_ng: float = RENFORT * clampf(a_neige, 0.0, A_MAX) / A_REF
	var travers: float = smoothstep(deg_to_rad(3.5), deg_to_rad(9.0), biais)
	var appuye: float = smoothstep(2.2, 3.4, a_neige)
	var lent: float = (1.0 - smoothstep(4.0, 8.0, v)) * (1.0 - travers)
	c[PLAT] = 1.0 - grains
	c[PLAT_GRAINS] = grains
	c[VIRAGE] = p_vir * (1.0 - travers) * (1.0 - grains)
	c[VIRAGE_GRAINS] = p_vir * (1.0 - travers) * grains
	c[DERAPE] = p_vir * travers + p_ng * (1.0 - appuye) * (1.0 - lent)
	c[FREIN] = p_ng * appuye
	c[CHASSE_LISSE] = p_ng * (1.0 - appuye) * lent * (1.0 - meuble)
	c[CHASSE_MEUBLE] = p_ng * (1.0 - appuye) * lent * meuble
	var somme: float = 0.0
	for x in c:
		somme += x
	var plafond: float = 1.0 / (1.0 + base * somme / pow(10.0, DB_MAX / 10.0))
	for i in range(c.size()):
		c[i] = sqrt(c[i] * base * plafond) * db_to_linear(-DB_PRISES)
	return c


## Niveau efficace des skis, toutes prises confondues (dBFS).
func niveau() -> float:
	var s: float = 0.0
	for a in amp:
		s += a * a
	return DB_PRISES + 10.0 * log(maxf(s, 1e-9)) / log(10.0)


func _vent(delta: float) -> void:
	var cible: float = DB_VENT + 10.0 * log(1.0 + pow(air / U_VENT, 2.0)) / log(10.0)
	if v > V_MUET and not skieur.en_vol:
		cible = clampf(niveau() - MARGE_VENT - DB_FICHIER_VENT, DB_VENT_MIN, cible)
	_db_vent = move_toward(_db_vent, cible, PENTE_VENT * delta)
	SonsSkieur.vent_db = _db_vent
	SonsSkieur.rafales_db = lerpf(DB_RAF_BAS, 0.0, smoothstep(U_RAF_0, U_RAF_1, u_meteo)) if u_meteo > U_RAF_0 else -80.0
