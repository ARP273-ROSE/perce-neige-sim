## Démarrage des remontées : durée 0 → croisière par type (LigneRemontee.A_DEMARRAGE), pas à pas, sans station.
## - TSF, TCD, TSD, 3S : l'accélération du type, à plusieurs vitesses, crans et reprises après un ralentissement ;
## - téléskis, funitels : durées d'avant le 28/12/2026 (8 s par crans de moteur, 50 s), pas de temps par pas de temps ;
## - arrêt normal et arrêt d'urgence inchangés ;
## - deux joueurs (images de 1/60 et de 1/20 s, ordre reçu 0,15 s plus tard) : même vitesse, câble au même endroit ;
## - véhicule réel (VehiculeRemontee.balancer) lancé à cette accélération : angle au pire, loi d'avant et loi du jour ;
## - prise de son du redémarrage : la croisière y arrive avec celle du câble.
##   godot --headless --path . -s bench_demarrages_3d.gd
extends SceneTree

const T_AVANT: float = 50.0
## [famille, type, vitesses (m/s)]
const REGLES: Array = [["siege_fixe_4", "tsf", [2.0, 2.3, 2.6]], ["siege_doppelmayr_e98_6", "tsd", [4.0, 5.0, 6.0]],
	["cabine_omega4", "tcd", [5.0, 6.0, 7.0]], ["cabine_3s", "3s", [7.5, 8.5]]]
var _ok: bool = true
var _lignes: Array = []
var _f: int = 0
var _veh: Array = []                    # [véhicule, type, vitesse]


func _verif(txt: String, c: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if c else "[ECHEC]", txt, (" — " + detail) if detail != "" else ""])
	_ok = _ok and c


func _ligne(famille: String, v: float) -> LigneRemontee:
	var lg: LigneRemontee = LigneRemontee.new()
	_lignes.append(lg)
	lg.name = "essai_%d" % _lignes.size()
	lg.famille = famille
	lg.vitesse = v
	lg.vitesse_reelle = 0.0
	return lg


func _duree(lg: LigneRemontee, dt: float = 1.0 / 60.0) -> float:
	var t: float = 0.0
	while lg.vitesse_reelle < lg.vitesse * LigneRemontee.CRANS[lg.cran] - 1e-6 and t < 200.0:
		lg._regler_vitesse(dt)
		t += dt
	return t


func _initialize() -> void:
	print("type  vitesse  avant (s)  maintenant (s)")
	for r in REGLES:
		var a: float = LigneRemontee.A_DEMARRAGE[r[1]]
		_verif("%s : entre 0,15 et 0,5 m/s² (règle)" % r[1], a >= 0.15 and a <= 0.5, "%.2f" % a)
		for v in r[2]:
			var t: float = _duree(_ligne(r[0], v))
			print("%-4s  %4.1f     %4.1f       %4.1f" % [r[1], v, T_AVANT, t])
			_verif("%s à %.1f m/s : %.1f s" % [r[1], v, v / a], absf(t - v / a) < 0.05, "%.2f s" % t)
		var lr: LigneRemontee = _ligne(r[0], r[2][0])
		lr.vitesse_reelle = lr.vitesse * 0.4
		var t2: float = _duree(lr)
		_verif("%s : reprise de 40 %% à 100 %% à la même accélération" % r[1], absf(t2 - 0.6 * lr.vitesse / a) < 0.05, "%.2f s" % t2)
		# arrêts
		var la: LigneRemontee = _ligne(r[0], r[2][0])
		la.vitesse_reelle = la.vitesse
		la.etat = "arret_normal"
		la._regler_vitesse(0.1)
		var a_n: float = (la.vitesse - la.vitesse_reelle) / 0.1
		la.vitesse_reelle = la.vitesse
		la.etat = "urgence"
		la._regler_vitesse(0.1)
		var a_u: float = (la.vitesse - la.vitesse_reelle) / 0.1
		_verif("%s : arrêts inchangés (0,4 et 1,5 m/s²)" % r[1], absf(a_n - 0.4) < 1e-3 and absf(a_u - 1.5) < 1e-3, "%.2f et %.2f" % [a_n, a_u])
		# deux joueurs
		var j1: LigneRemontee = _ligne(r[0], r[2][-1])
		var j2: LigneRemontee = _ligne(r[0], r[2][-1])
		var s1: float = 0.0
		var s2: float = 0.0
		var pire: float = 0.0
		for i in range(20 * 70):
			for k in range(3):
				j1._regler_vitesse(1.0 / 60.0)
				s1 += j1.vitesse_reelle / 60.0
			if i >= 3:
				j2._regler_vitesse(1.0 / 20.0)
				s2 += j2.vitesse_reelle / 20.0
			pire = maxf(pire, absf(s1 - s2))
		_verif("%s : deux joueurs, écart du câble sans recalage au plus vitesse × retard" % r[1], pire < r[2][-1] * 0.15 + 0.15 and absf(j1.vitesse_reelle - j2.vitesse_reelle) < 1e-6, "%.2f m" % pire)
	_hors_perimetre()
	for duree in [12.0, 31.0, 50.0]:
		var sr: Array = SonsRemontees.saut_redemarrage(duree)
		_verif("son du redémarrage d'un TSD en %.0f s : croisière de la prise à la fin de la rampe" % duree,
			absf(SonsRemontees.T_CROISIERE_PRISE - float(sr[1]) - duree) < 0.01 and float(sr[0]) >= 3.0 and float(sr[0]) < duree, str(sr))
	for q in [["siege_fixe_4", "tsf", 2.3, 4], ["siege_doppelmayr_e98_6", "tsd", 5.0, 6], ["cabine_omega4", "tcd", 6.0, 10], ["cabine_3s", "3s", 7.5, 30]]:
		var ve: VehiculeRemontee = VehiculeRemontee.new()
		ve.famille = q[0]
		ve.cabine = String(q[0]).begins_with("cabine")
		ve.places = q[3]
		get_root().add_child(ve)
		_veh.append([ve, q[1], q[2]])
	process_frame.connect(_tick)


## Appareils que la demande laisse de côté : la vitesse de chaque pas égale celle de la loi d'avant.
func _hors_perimetre() -> void:
	for q in [["perche_enrouleur", 3.0], ["perche_debrayable", 4.0], ["perche_tbar", 2.8], ["cabine_funitel", 7.0]]:
		var lg: LigneRemontee = _ligne(q[0], q[1])
		var v: float = 0.0
		var t_tk: float = 0.0
		var pire: float = 0.0
		var t: float = 0.0
		var fini: float = -1.0
		while t < 60.0:
			var dt: float = 1.0 / 60.0
			var a: float = lg.vitesse / T_AVANT
			if String(q[0]).begins_with("perche"):
				t_tk = 0.0 if v <= 0.01 else t_tk + dt
				a = lg.vitesse / 8.0 * (2.1 if fposmod(t_tk, 2.0) < 0.8 else 0.27)
			v = move_toward(v, lg.vitesse, a * dt)
			lg._regler_vitesse(dt)
			t += dt
			pire = maxf(pire, absf(v - lg.vitesse_reelle))
			if fini < 0.0 and lg.vitesse_reelle >= lg.vitesse - 1e-6:
				fini = t
		_verif("%s : inchangé" % q[0], pire < 1e-9, "0 → %.1f m/s en %.1f s, écart %s" % [q[1], fini, str(pire)])
	for c in [[Telepherique, "téléphérique"], [Funival, "funiculaire"]]:
		var propre: bool = false
		for m in (c[0] as Script).get_script_method_list():
			if m["name"] == "_regler_vitesse" or m["name"] == "avancer_ligne" or m["name"] == "_process":
				propre = true
		var src: String = (c[0] as Script).source_code
		_verif("%s : sa propre marche, sans la loi des lignes en boucle" % c[1], not src.contains("a_demarrage(") and not src.contains("T_DEMARRAGE") and propre)


## Angle au pire (degrés) d'un véhicule lancé de 0 à v à l'accélération a, sur 90 s, sans vent.
func _angle(ve: VehiculeRemontee, v: float, a: float) -> float:
	ve.phi = 0.0
	ve._dphi = 0.0
	ve._n_mes = 0
	ve._a_f = Vector3.ZERO
	var z: float = 0.0
	var u: float = 0.0
	var pire: float = 0.0
	for i in range(60 * 90):
		u = move_toward(u, v, a / 60.0)
		z -= u / 60.0
		ve.position = Vector3(0.0, 0.0, z)
		ve.balancer(1.0 / 60.0, false)
		pire = maxf(pire, absf(ve.phi))
	ve.position = Vector3.ZERO
	return rad_to_deg(pire)


func _tick() -> void:
	_f += 1
	if _f < 20:
		return
	process_frame.disconnect(_tick)
	for q in _veh:
		var a: float = LigneRemontee.A_DEMARRAGE[q[1]]
		var av: float = _angle(q[0], q[2], float(q[2]) / T_AVANT)
		var ap: float = _angle(q[0], q[2], a)
		var ar: float = _angle(q[0], q[2], LigneRemontee.A_ARRET)
		_verif("%s : balancement au démarrage, moins qu'à un arrêt normal" % q[1], ap > 0.0 and ap < ar, "avant %.1f°, maintenant %.1f° (échelon de 0,4 m/s² : %.1f°)" % [av, ap, ar])
		(q[0] as Node).queue_free()
	for lg in _lignes:
		(lg as Node).free()
	print("BANC_DEMARRAGES " + ("OK" if _ok else "ECHEC"))
	quit(0 if _ok else 1)
