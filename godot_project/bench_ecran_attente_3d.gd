## Écran de chargement (ecran_attente.gd, attente_voie.gd).
##   godot --headless --path . -s bench_ecran_attente_3d.gd -- --voie
##       le chariot suit-il le câble ? écart galets / câble sur tout le trajet, dans les deux sens, tangence, balancement
##       à pas de temps variable, cabine et gares
##   godot --path . -s bench_ecran_attente_3d.gd -- --captures=DOSSIER [--tailles=1600x900,1180x820] [--a=0,0.5,1] [--ecran=res://…gd] [--sans-fetes]
##   godot --path . -s bench_ecran_attente_3d.gd -- --cout [--ecran=res://…gd]     durée d'une image, écran seul
##   godot --path . -s bench_ecran_attente_3d.gd -- --chargement --mode=normal --depart=domaine --station=X.cimes [--ecran=…] [--capture=S.png]
##       durée du chargement d'une station, écran compris, et rythme des images pendant ce temps
extends SceneTree

const Voie: GDScript = preload("res://scripts/attente_voie.gd")
var _ok: bool = true
var _args: Dictionary = {}
var _remplace: bool = false
var _t0: int = 0
var _tp: int = 0
var _durees: PackedFloat64Array = PackedFloat64Array()
var _vu: bool = false
var _caps: Array = [0.15, 0.4, 0.7]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0).trim_prefix("--")] = a.substr(a.find("=") + 1) if a.contains("=") else ""
	if _args.has("voie"):
		_banc_voie()
		quit(0 if _ok else 1)
	elif _args.has("captures"):
		_captures()
	elif _args.has("cout"):
		_cout()
	elif _args.has("chargement"):
		_t0 = Time.get_ticks_usec()
		_tp = _t0
		get_root().add_child((load("res://scenes/main.tscn") as PackedScene).instantiate())
		process_frame.connect(_suivre)


func _verif(quoi: String, bon: bool, detail: String) -> void:
	print("%s %s — %s" % ["[OK]  " if bon else "[ECHEC]", quoi, detail])
	_ok = _ok and bon


static func _au_trace(p: Vector2, fil: PackedVector2Array) -> float:
	var d: float = INF
	for i in range(fil.size() - 1):
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, fil[i], fil[i + 1]).distance_to(p))
	return d


func _banc_voie() -> void:
	var v: RefCounted = Voie.new()
	print("BANC_ATTENTE trajet %.0f unités (%.0f m)" % [v.long_totale, v.long_totale / 10.0])
	for sens in [1, -1]:
		var pire: float = 0.0
		var ou: float = 0.0
		var tang: float = 0.0
		var saut: float = 0.0
		var tour: float = 0.0
		var bas_quai: float = -INF
		var longeron: float = 0.0
		var toit: float = INF
		var avant: Transform2D = Transform2D()
		var n: int = 1950
		for i in range(n + 1):
			var l: float = v.long_totale * (i if sens > 0 else n - i) / n
			var c: PackedVector2Array = v.poser(l)
			var fil: PackedVector2Array = v.trace()
			var r: Array = Voie.pieces(c)
			for k in range(4):
				for g in [-3.4, 3.4]:
					var centre: Vector2 = (r[k] as Transform2D) * Vector2(g, -3.0)
					var e: float = absf(_au_trace(centre, fil) - 3.0 - Voie.DEMI_CABLE)
					if e > pire:
						pire = e
						ou = centre.x
				# direction de la paire de galets / pente du câble au milieu de la paire
				var m: float = (c[2 * k].x + c[2 * k + 1].x) * 0.5
				tang = maxf(tang, absf(wrapf((r[k] as Transform2D).get_rotation() - atan(v.pente(m + 1e-4)), -PI, PI)))
			var ch: Transform2D = r[6]
			if i > 0:
				saut = maxf(saut, absf(ch.origin.distance_to(avant.origin) - v.long_totale / n))
				tour = maxf(tour, absf(ch.get_rotation() - avant.get_rotation()))
			avant = ch
			# plancher de la cabine et quai, dans la halle du bas (x < 340) et du haut (x > 1174)
			longeron = maxf(longeron, absf(wrapf(ch.get_rotation() - atan(v.pente(ch.origin.x + 1e-4)), -PI, PI)))
			# le toit (neige, passerelle, angles) reste loin du câble, caisse balancée de ±4°
			for coin in [Vector2(-25.4, 21.4), Vector2(-19.0, 17.5), Vector2(19.0, 17.5), Vector2(25.4, 21.4)]:
				for b in [-4.0, 0.0, 4.0]:
					var q: Vector2 = ch.origin + ((coin + Vector2(0.0, Voie.SUSPENTE)) * Voie.CAISSE).rotated(deg_to_rad(b))
					toit = minf(toit, q.y - v.hauteur(clampf(q.x, Voie.ANCRE.x, Voie.RAIL_FIN)))
			var plancher: float = ch.origin.y + (61.6 + Voie.SUSPENTE) * Voie.CAISSE
			if ch.origin.x < 340.0:
				bas_quai = maxf(bas_quai, plancher - (Voie.SOL_BAS - 3.0))
			elif ch.origin.x > 1174.0:
				bas_quai = maxf(bas_quai, plancher - (Voie.SOL_HAUT - 3.0))
		var nom: String = "montée" if sens > 0 else "descente"
		_verif("%s : galets sur le câble" % nom, pire < 1.0, "écart maximal %.3f unité (x = %.0f), soit %.2f pixel en 1920 × 1080 et %.2f sur une tablette 2732 × 2048" % [pire, ou, pire * 1.2, pire * 1.9])
		_verif("%s : chariot tangent" % nom, rad_to_deg(tang) < 1.0, "écart d'angle maximal %.2f°" % rad_to_deg(tang))
		_verif("%s : longeron dans la tangente du câble" % nom, rad_to_deg(longeron) < 4.5, "écart au plus %.2f° (corde de 2,7 m sur les sabots, zéro en ligne droite)" % rad_to_deg(longeron))
		_verif("%s : toit et suspente dégagés du câble" % nom, toit > 6.0, "au plus près %.1f unités (%.2f m)" % [toit, toit / 10.0])
		_verif("%s : ni saut ni à-coup d'angle" % nom, saut < 0.25 and rad_to_deg(tour) < 1.0, "pas de %.2f : écart de pas %.3f, rotation %.2f° au plus" % [v.long_totale / n, saut, rad_to_deg(tour)])
		_verif("%s : la cabine passe au-dessus des quais" % nom, bas_quai <= 0.0, "marge %.1f unités" % -bas_quai)
	# l'ancien dessin : galets à ±15 et ±5 unités sur une droite de pente fixe, posée sur une parabole
	var anc: float = 0.0
	for i in range(40, 961):          # (loin des bouts)
		var p: Vector2 = _ancien(i / 1000.0)
		var fil2: PackedVector2Array = PackedVector2Array()
		for j in range(-30, 31):
			fil2.append(_ancien(clampf(i / 1000.0 + j * 0.001, 0.0, 1.0)))
		for g in [-20.0, 20.0]:
			anc = maxf(anc, _au_trace(p + (Vector2(1188, 258) - Vector2(352, 632)).normalized() * g, fil2))
	print("BANC_ATTENTE ancien écran, pour comparer : bout du chariot à %.1f unités du câble" % anc)
	# parabole (ligne tendue) contre chaînette exacte de même tension, portée du bas à vide
	v.tendre(PackedFloat64Array())
	var a: Vector2 = Voie.ANCRE
	var xb: float = float(v._p1[2])
	var b: Vector2 = v.point(xb)
	var par: float = 1.0 / Voie.POIDS
	var m0: float = 0.5 * (a.x + b.x) + par * asinh((b.y - a.y) / (2.0 * par * sinh((b.x - a.x) / (2.0 * par))))
	var ec: float = 0.0
	for i in range(101):
		var x: float = lerpf(a.x, b.x, i / 100.0)
		var ych: float = a.y + par * (cosh((a.x - m0) / par) - cosh((x - m0) / par))
		var sens_ok: float = a.y - par * (cosh((x - m0) / par) - cosh((a.x - m0) / par))
		ec = maxf(ec, minf(absf(ych - v.hauteur(x)), absf(sens_ok - v.hauteur(x))))
	_verif("courbe : chaînette", ec < 1.0, "écart à la chaînette exacte %.2f unité au plus (portée de %.0f)" % [ec, xb - a.x])
	# mouvement : même trajet à 60 images par seconde et par à-coups
	var fins: Array = []
	for cas in ["régulier", "à-coups", "paliers"]:
		var w: RefCounted = Voie.new()
		var alea: RandomNumberGenerator = RandomNumberGenerator.new()
		alea.seed = 3
		var t: float = 0.0
		var amax: float = 0.0
		var vmax: float = 0.0
		var releve: float = 0.0
		var somme: Vector2 = Vector2.ZERO
		var duree: float = 0.0
		while t < 90.0:
			var d: float = 1.0 / 60.0 if cas == "régulier" else alea.randf_range(0.02, 0.6)
			w.avancer(minf(t / 40.0, 1.0) if cas != "paliers" else minf(floorf(t / 5.0) / 8.0, 1.0), d)
			t += d
			if w.v > 1.0:
				somme += Vector2(w.angle, w.angle_b) * d
				duree += d
			amax = maxf(amax, maxf(absf(w.angle), absf(w.angle_b)))
			vmax = maxf(vmax, w.v)
			if releve == 0.0 and w.s > w.long_totale - 0.5:
				releve = t
		fins.append(releve)
		_verif("mouvement %s" % cas, rad_to_deg(amax) < 4.0 and rad_to_deg((somme / duree).length()) < 0.25 and w.s > w.long_totale - 0.5, "arrivée à %.1f s, vitesse au plus %.1f m/s, caisse à la verticale : %.2f° et %.2f° en moyenne, %.1f° au plus, %.2f° à quai" % [
			releve, vmax / 10.0, rad_to_deg(somme.x / duree), rad_to_deg(somme.y / duree), rad_to_deg(amax), rad_to_deg(absf(w.angle))])
	print("BANC_ATTENTE %s" % ("OK" if _ok else "ECHEC"))


static func _ancien(t: float) -> Vector2:
	var a: Vector2 = Vector2(352, 632)
	var m: Vector2 = Vector2(770, 392)
	var b: Vector2 = Vector2(1188, 258)
	var l1: float = a.distance_to(m)
	var l2: float = m.distance_to(b)
	var d: float = clampf(t, 0.0, 1.0) * (l1 + l2)
	var u: float = d / l1 if d <= l1 else (d - l1) / l2
	return (a.lerp(m, u) if d <= l1 else m.lerp(b, u)) + Vector2(0.0, 4.0 * u * (1.0 - u) * (30.0 if d <= l1 else 24.0))


# --- images ----------------------------------------------------------------------------------------------------------------

func _ecran(taille: Vector2i) -> Control:
	var sv: SubViewport = SubViewport.new()
	sv.size = taille
	# (même règle que la fenêtre du jeu : 1600 × 900, « canvas_items », « expand »)
	var e: float = minf(taille.x / 1600.0, taille.y / 900.0)
	sv.size_2d_override = Vector2i((Vector2(taille) / e).round())
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(sv)
	var c: Control = (load(_args.get("ecran", "res://scripts/ecran_attente.gd")) as GDScript).new()
	if _args.has("sans-fetes"):
		c.set("decor_fetes", false)
	sv.add_child(c)
	return c


func _captures() -> void:
	await process_frame
	var dossier: String = _args["captures"]
	DirAccess.make_dir_recursive_absolute(dossier)
	for t in String(_args.get("tailles", "1600x900")).split(","):
		var taille: Vector2i = Vector2i(int(t.get_slice("x", 0)), int(t.get_slice("x", 1)))
		var c: Control = _ecran(taille)
		for a in String(_args.get("a", "0,0.5,1")).split(","):
			c.set("avancement", float(a))
			c.set("etape", "Remontées mécaniques…" if float(a) < 1.0 else "Prêt")
			c.set("_montre", float(a))
			if c.get("_voies") != null and not (c.get("_voies") as Array).is_empty():
				var v: RefCounted = c.get("_voies")[0]
				# mouvement vrai depuis le quai jusqu'ici, puis l'image : la caisse a le balancement du jeu, pas celui d'un saut
				var garde: int = 0
				while garde < 20000 and v.s < v.long_totale * minf(float(a), 0.999) - 1.0:
					garde += 1
					v.avancer(minf(float(a) + 0.2, 1.0) if float(a) > 0.0 else 0.0, 1.0 / 60.0)
				c.set("_camera", -1.0)
			for i in range(45):
				await process_frame
			await RenderingServer.frame_post_draw
			var f: String = "%s/att_%s_%03d.png" % [dossier, t, int(float(a) * 100.0)]
			(c.get_parent() as SubViewport).get_texture().get_image().save_png(f)
			print("CAPTURE %s%s" % [f, " caisses à %.1f° et %.1f°" % [rad_to_deg(c.get("_voies")[0].angle), rad_to_deg(c.get("_voies")[0].angle_b)] if c.get("_voies") != null else ""])
		c.get_parent().queue_free()
		await process_frame
	quit(0)


func _cout() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await process_frame
	if not _args.has("ecran"):
		var a0: int = Time.get_ticks_usec()
		var res: Resource = ResourceLoader.load("res://scripts/attente_dessin.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
		var a1: int = Time.get_ticks_usec()
		var n: int = (res.get_meta("donnees") as PackedByteArray).decompress(int(res.get_meta("taille")), FileAccess.COMPRESSION_DEFLATE).size()
		var a2: int = Time.get_ticks_usec()
		ResourceSaver.save(res, "user://attente_dessin.res")
		var a3: int = Time.get_ticks_usec()
		ResourceLoader.load("user://attente_dessin.res", "", ResourceLoader.CACHE_MODE_IGNORE)
		print("COUT dessin : lecture texte %.1f ms, décompactage %.1f ms (%d octets), lecture binaire (jeu exporté) %.1f ms" % [(a1 - a0) / 1e3, (a2 - a1) / 1e3, n, (Time.get_ticks_usec() - a3) / 1e3])
	var t: int = Time.get_ticks_usec()
	var c: Control = (load(_args.get("ecran", "res://scripts/ecran_attente.gd")) as GDScript).new()
	var t1: int = Time.get_ticks_usec()
	get_root().add_child(c)
	var t2: int = Time.get_ticks_usec()
	await process_frame
	await process_frame
	var t3: int = Time.get_ticks_usec()
	print("COUT script %.1f ms, montage %.1f ms, deux premières images %.1f ms" % [(t1 - t) / 1e3, (t2 - t1) / 1e3, (t3 - t2) / 1e3])
	RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
	for passe in range(3):
		var d: PackedFloat64Array = PackedFloat64Array()
		var cpu: float = 0.0
		var gpu: float = 0.0
		var scr: float = 0.0
		for i in range(400):
			c.set("avancement", (passe * 400 + i) / 1200.0)
			var a: int = Time.get_ticks_usec()
			await process_frame
			d.append((Time.get_ticks_usec() - a) / 1e3)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_root().get_viewport_rid())
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_root().get_viewport_rid())
			scr += Performance.get_monitor(Performance.TIME_PROCESS) * 1e3
		d.sort()
		print("COUT image médiane %.2f ms, 95 %% %.2f ms | rendu processeur %.2f ms, carte %.2f ms | appels %d, mémoire textures %.0f Mo" % [d[200], d[380], cpu / 400.0, gpu / 400.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	quit(0)


## Chargement d'une vraie station : du lancement à la disparition de l'écran.
func _suivre() -> void:
	var t: int = Time.get_ticks_usec()
	_durees.append((t - _tp) / 1e3)
	_tp = t
	var porte: Node = get_root().get_node_or_null("CimesPorte")
	var e: Control = porte.get("_ecran") if porte != null else null
	if e != null:
		_vu = true
		if _args.has("ecran") and not _remplace:
			_remplace = true
			var autre: Control = (load(_args["ecran"]) as GDScript).new()
			e.get_parent().add_child(autre)
			porte.set("_ecran", autre)
			e.queue_free()
		if _args.has("capture") and not _caps.is_empty() and float(e.get("_montre")) >= float(_caps[0]):
			_caps.pop_front()
			get_root().get_texture().get_image().save_png(String(_args["capture"]).replace(".png", "_%d.png" % _caps.size()))
	elif _vu or (t - _t0) > 900000000:
		var d: PackedFloat64Array = _durees.duplicate()
		d.sort()
		var longues: int = 0
		for x in d:
			longues += 1 if x > 400.0 else 0
		_verif("chargement", _vu, "%.1f s, %d images, médiane %.0f ms, 95 %% %.0f ms, la plus longue %.0f ms, %d de plus de 400 ms" % [(t - _t0) / 1e6, d.size(),
			d[d.size() / 2], d[int(d.size() * 0.95)], d[d.size() - 1], longues])
		quit(0 if _ok else 1)
