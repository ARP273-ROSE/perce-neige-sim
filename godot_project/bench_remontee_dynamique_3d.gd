## Banc de la dynamique des remontées (retour d'utilisateur, 22/10/2026 : « les galets
## mobiles en fonction de la courbe du câble et du passage des sièges ; les
## supports noirs s'amincissent jusqu'à 0 ; accélération et décélération
## continues et régulières sur toute la longueur du lanceur ; la cabine ou le
## siège se balance et s'amortit selon sa masse, les variations de vitesse et
## de pente »). Mesures sur le TSD6 Marmottes Express et la TCD10 des Boisses :
##  - lanceur : accélération maxi, saut d'accélération maxi d'une image à l'autre ;
##  - balancement : amplitude à la sortie du lanceur, demi-vie de l'amortissement,
##    siège (léger) contre cabine (lourde) ;
##  - galets : déplacement maxi d'une paire au passage d'une pince ; retour au repos.
##   godot --headless --fixed-fps 60 --path godot_project -s bench_remontee_dynamique_3d.gd
extends SceneTree

var _ok: bool = true


func _verif(label: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ECHEC]", label, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _ligne(cle: String) -> LigneRemontee:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/remontees/%s.json" % cle))
	var lg: LigneRemontee = LigneRemontee.new()
	var prof: PackedVector2Array = PackedVector2Array()
	for p in D["profil"]:
		prof.append(Vector2(float(p[0]), float(p[1])))
	lg.profil = prof
	lg.pylones = D["pylones"]
	lg.voie = float(D["voie"])
	lg.vitesse = float(D["vitesse"])
	lg.espacement = float(D["espacement"])
	lg.famille = String(D["famille"])
	lg.sens_droite = bool(D["sens_droite"])
	get_root().add_child(lg)
	lg.construire()
	lg.set_process(false)
	return lg


func _initialize() -> void:
	var dt: float = 1.0 / 60.0
	for cle in ["tsd6_marmottes_express", "tcd10_boisses"]:
		var lg: LigneRemontee = _ligne(cle)
		print("== ", cle)
		# 1. lanceur : profil de vitesse en gare aval (à pas de 1 cm)
		var l: float = lg.longueur_zone(true)
		var s0: float = lg.s_gare(true, 0.0)
		var a_max: float = 0.0
		var j_max: float = 0.0
		var a_prec: float = 0.0
		var t: float = 0.0
		var s: float = s0 - 20.0
		var v_prec: float = lg.vitesse_en(s)
		while s < s0 + l + 20.0:
			var v: float = lg.vitesse_en(s)
			s += v * dt
			t += dt
			var v2: float = lg.vitesse_en(s)
			var a: float = (v2 - v) / dt
			a_max = maxf(a_max, absf(a))
			j_max = maxf(j_max, absf(a - a_prec))
			a_prec = a
		_verif("lanceur : accélération continue, sans à-coup", a_max < 1.6 and j_max < 0.05,
			"|a| maxi %.2f m/s², saut maxi %.3f m/s² par image (%.0f m de lanceur)" % [a_max, j_max, LigneRemontee.L_FREIN])
		# 2. balancement : un véhicule de la sortie de gare aval à 300 m
		var i: int = 0
		lg._vehicules[i][1] = s0 + l - LigneRemontee.L_FREIN - 3.0
		var v0: VehiculeRemontee = lg.vehicule(i)
		v0.pendule_repos()
		lg._dt = 0.0
		lg._placer(i)
		var amp: float = 0.0
		var t_sortie: float = -1.0
		var phis: Array = []
		var tt: float = 0.0
		while tt < 70.0:
			var sv: float = lg._vehicules[i][1]
			lg._vehicules[i][1] = sv + lg.vitesse_en(sv) * dt
			lg._dt = dt
			lg._placer(i)
			tt += dt
			if t_sortie < 0.0 and lg.zone(lg._vehicules[i][1])[0] == "ligne":
				t_sortie = tt
			if t_sortie >= 0.0:
				phis.append(v0.phi)
				if tt - t_sortie < 8.0:
					amp = maxf(amp, absf(v0.phi))
		# demi-vie : amplitude sur [20 s, 30 s] après la sortie vs [0, 10 s]
		var a1: float = 0.0
		var a2: float = 0.0
		for k in range(phis.size()):
			var tk: float = k * dt
			if tk < 10.0:
				a1 = maxf(a1, absf(phis[k]))
			elif tk > 20.0 and tk < 30.0:
				a2 = maxf(a2, absf(phis[k]))
		print("  balancement : %.1f° à la sortie du lanceur, %.2f° 20 s plus tard (masse %.0f kg)" % [rad_to_deg(amp), rad_to_deg(a2), v0.masse])
		_verif("balancement : le véhicule balance à la sortie du lanceur, puis s'amortit", amp > deg_to_rad(0.8) and a2 < a1 * 0.7,
			"%.1f° → %.2f°" % [rad_to_deg(a1), rad_to_deg(a2)])
		# 4. gares : véhicules dans la partie lente (entre les deux lanceurs)
		var lente: int = 0
		var lanceurs: int = 0
		for e in lg._vehicules:
			var z: Array = lg.zone(e[1])
			if z[0] == "gare_aval":
				var xx: float = z[1]
				if xx > LigneRemontee.L_FREIN and xx < float(z[2]) - LigneRemontee.L_FREIN:
					lente += 1
				else:
					lanceurs += 1
		_verif("gare : au moins deux véhicules dans la partie lente (et dans les lanceurs pour le télésiège)", lente >= 2 and (lanceurs >= 1 or lg.famille.begins_with("cabine")),
			"%d dans la partie lente, %d dans les lanceurs (embarquement %.2f m/s)" % [lente, lanceurs, lg.v_embarquement])
		# 5. pente : batteries de galets aux nez des gares, et ligne concave aux
		# pylônes de compression
		var batt: int = 0
		for q2 in lg._pyl:
			if (q2[0] as PyloneRemontee).style == "gare":
				batt += 1
		var conc_ok: int = 0
		var conc_n: int = 0
		for k2 in range(lg.pylones.size()):
			if lg._compression(lg.pylones[k2]):
				conc_n += 1
				var py2: PyloneRemontee = lg._pyl[k2][0]
				if py2.deviation < 0.0:
					conc_ok += 1
		# (un pylône collé à la gare fait le raccord à la place de la batterie)
		var par_pylone: int = lg._nez_par_pylone.count(true)
		_verif("pente : batteries de galets ou pylône au nez des gares ; câble concave aux pylônes de compression",
			batt + par_pylone >= 1 and conc_ok == conc_n, "%d batterie(s), %d nez par pylône, %d/%d compressions concaves" % [batt, par_pylone, conc_ok, conc_n])
		# 6. lanceur de pneus : chaque pneu tourne à la vitesse du véhicule à sa place
		var v_min: float = INF
		var v_max: float = 0.0
		for e2 in lg._pneus:
			var vp: float = lg.vitesse_en(e2[1])
			v_min = minf(v_min, vp)
			v_max = maxf(v_max, vp)
		_verif("lanceur : pneus au-dessus de la pince, vitesses différentes selon leur place",
			lg._pneus.size() > 40 and v_max > lg.vitesse * 0.95 and v_min < lg.v_embarquement * 1.05,
			"%d pneus, de %.2f à %.2f m/s en surface" % [lg._pneus.size(), v_min, v_max])
		# 7. rail de gare au même niveau partout (poulie comprise) ; poulie du câble
		# plus petite que la voie (les pinces débrayées passent autour)
		var y_min: float = INF
		var y_max: float = -INF
		var sz0: float = lg.s_gare(true, 0.0)
		var x3: float = 0.0
		while x3 < lg.longueur_zone(true):
			var yy: float = (lg.point(sz0 + x3)[0] as Vector3).y
			y_min = minf(y_min, yy)
			y_max = maxf(y_max, yy)
			x3 += 0.5
		_verif("gare : rail au même niveau autour de la poulie ; poulie plus petite que la voie",
			y_max - y_min < 0.02 and lg.rayon_poulie() < lg.voie * 0.5 - 0.3,
			"écart de niveau %.3f m ; poulie Ø %.2f m pour une voie de %.2f m" % [y_max - y_min, 2.0 * lg.rayon_poulie(), lg.voie])
		# 3. galets : une pince au droit d'un pylône. Compression (galets au-dessus du câble) : la pince les soulève ; support :
		# le câble et la pince passent dessus, rien ne bouge (retour d'essai du 03/12/2026)
		var dmax_c: float = -1.0
		var dmax_s: float = -1.0
		for k3 in range(lg._pyl.size()):
			var py: PyloneRemontee = lg._pyl[k3][0]
			if (py._paires[true] as Array).is_empty():
				continue
			var u: float = 3.0
			while u > -3.0:
				py.passage(true, u)
				for e in py._paires[true]:
					# (pylônes mixtes SC : des galets des deux côtés du câble, chaque paire selon son côté)
					var d3: float = ((e[0] as Node3D).position - (e[1] as Vector3)).length()
					if float(e[5]) > 0.0:
						dmax_c = maxf(dmax_c, d3)
					else:
						dmax_s = maxf(dmax_s, d3)
				u -= 0.02
			py.repos(true)
			var reste: float = 0.0
			for e4 in py._paires[true]:
				reste = maxf(reste, ((e4[0] as Node3D).position - (e4[1] as Vector3)).length())
			_verif("galets P%d : retour au repos" % (k3 + 1), reste < 0.0001)
		_verif("galets : soulevés en compression seulement", dmax_c > 0.01 and dmax_c < 0.05 and dmax_s >= 0.0 and dmax_s < 0.0005,
			"compression %.1f mm, support %.1f mm" % [dmax_c * 1000.0, dmax_s * 1000.0])
		lg.queue_free()
	print("BENCH_REMONTEE_DYNAMIQUE " + ("OK" if _ok else "ECHEC"))
	FinBanc.quitter(self, get("_main"), 0 if _ok else 1)
