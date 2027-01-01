extends SceneTree
## Tous les logos d'une station, gares et véhicules, lignes bâties sur leur profil de données (sans relief ni décor) :
## station de l'image, sens de lecture, tôle ou mur devant, coût. Sans écran.
##   godot --headless --path . -s bench_logos_3d.gd -- --mode=normal [--station=X.cimes] [--lignes=clé,clé]
## Code 1 au moindre logo d'une autre station, à l'envers, en miroir ou caché à plus du dixième par une pièce ou un mur. « SANS » : relevé, mais rien de posé.
const LOGOS: GDScript = preload("res://scripts/logos_remontees.gd")
const DEVANT: float = 1.2          # m dégagés exigés devant un logo
var _f: int = 0


func _initialize() -> void:
	process_frame.connect(_attendre)


func _attendre() -> void:
	_f += 1
	if (" ".join(OS.get_cmdline_user_args()).contains("--station=") and DonneesStation.fichiers == null and _f < 20000) or _f < 5:
		return
	process_frame.disconnect(_attendre)
	_tout()


## [pièces, triangles, étrangers, à l'envers, en miroir, points cachés, points] sous `n`.
func _controler(n: Node3D) -> Array:
	var r: Array = [0, 0, 0, 0, 0, 0, 0]
	var relief: Array = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if not m.has_meta("logos"):
			continue
		if relief.is_empty():
			relief = LOGOS._relief(n, [])
		r[0] += 1
		var t: Transform3D = LOGOS._vers(m, n)
		var miroir: bool = (m as Node3D).global_transform.basis.determinant() < 0.0
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for s in range(mesh.get_surface_count()):
			var image: String = ((mesh.surface_get_material(s) as ShaderMaterial).get_shader_parameter("feuille") as Texture2D).resource_path.get_file().get_basename()
			if image != "commun" and image != LOGOS.station():
				r[2] += 1
			var a: Array = mesh.surface_get_arrays(s)
			var id: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2 if miroir else Mesh.ARRAY_TEX_UV]
			for k in range(0, id.size(), 3):
				r[1] += 1
				var p: Array = [0, 1, 2].map(func(q: int) -> Vector3: return t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[id[k + q]])
				var nm: Vector3 = (t.basis * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[id[k]]).normalized()
				var e1: Vector2 = uv[id[k + 1]] - uv[id[k]]
				var e2: Vector2 = uv[id[k + 2]] - uv[id[k]]
				var det: float = e1.x * e2.y - e1.y * e2.x
				if absf(det) < 1e-12:
					continue
				var du: Vector3 = ((p[1] - p[0]) * e2.y - (p[2] - p[0]) * e1.y) / det
				var dv: Vector3 = ((p[2] - p[0]) * e1.x - (p[1] - p[0]) * e2.x) / det
				var monde: Basis = n.global_transform.basis
				if (monde * dv).y >= 0.0 and absf(nm.y) < 0.95:
					r[3] += 1
				if (monde * du).cross(monde * -dv).dot(monde.inverse().transposed() * nm) <= 0.0:
					r[4] += 1
				for g in [Vector3(0.34, 0.33, 0.33), Vector3(0.8, 0.1, 0.1), Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.1, 0.8)]:
					var c: Vector3 = p[0] * g.x + p[1] * g.y + p[2] * g.z
					r[6] += 1
					var h: Array = LOGOS._toucher(relief, c + nm * DEVANT, -nm)
					if not h.is_empty() and ((h[0] as Vector3) - c).dot(nm) > 0.03:
						r[5] += 1
	return r


func _tout() -> void:
	var voulues: PackedStringArray = PackedStringArray()
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--lignes="):
			voulues = x.trim_prefix("--lignes=").split(",")
	var fautes: int = 0
	var recherche: Array = []
	var bilan: Dictionary = {"gares": 0, "gares avec": 0, "véhicules": 0, "véhicules avec": 0, "triangles gares": 0, "pièces gares": 0}
	for D in RemonteesDonnees.LIGNES:
		if (not voulues.is_empty() and not String(D["cle"]) in voulues) or String(D["famille"]) == "cabine_funi":
			continue
		var lg: LigneRemontee = Telepherique.new() if String(D["famille"]) == "cabine_tph" else LigneRemontee.new()
		var prof: PackedVector2Array = PackedVector2Array()
		for e in D["profil"]:
			prof.append(Vector2(float(e[0]), float(e[1]) - float(D["profil"][0][1])))
		lg.profil = prof
		lg.pylones = (D["pylones"] as Array).duplicate(true)
		lg.name = String(D["cle"])
		lg.famille = String(D["famille"])
		lg.prendre_reglages(D)
		lg.constructeur = String(D.get("constructeur", ""))
		lg.annee = int(str(D.get("annee", "0")))
		lg.quartier = String(D.get("quartier", ""))
		lg.station = String(D.get("station", ""))
		lg.axe_coude = bool(D.get("axe_coude", false))
		lg.voie = float(D["voie"])
		lg.vitesse = float(D["vitesse"])
		lg.espacement = float(D["espacement"])
		lg.sens_droite = bool(D["sens_droite"])
		lg.nom_ligne = String(D["nom"])
		var genre: String = "cabine" if lg.famille.begins_with("cabine") else "siege"
		var lgare: Array = LOGOS.liste("gare", lg.name, lg.quartier, lg.station)
		var lveh: Array = LOGOS.liste(genre, lg.name, lg.quartier)
		if (lgare.is_empty() and lveh.is_empty()) or LOGOS.a_part(lg.name):
			lg.free()
			continue
		root.add_child(lg)
		var t0: int = Time.get_ticks_msec()
		lg.construire()
		for _i in range(4): await process_frame
		var duree: int = Time.get_ticks_msec() - t0
		var sujets: Array = []
		for nom in ["GareAval", "GareAmont"]:
			var g: Node3D = lg.find_child(nom, true, false)
			# (pinces fixes et téléskis : pas de carénage, leur logo est sur le panneau d'entrée)
			if g != null and not lgare.is_empty() and not lg.fixe():
				sujets.append([nom, g, lgare])
				# coût de la recherche d'une place, refaite sur la gare finie (hors du fil principal dans le jeu)
				var tu: int = Time.get_ticks_usec()
				var avant: Array = g.get_children()
				if lgare.any(func(e: Array) -> bool: return e[1] == "fronton"):
					LOGOS.habiller_fronton(g, lgare, Vector3(0, 0, -1.0 if nom == "GareAval" else 1.0), 2.6)
				else:
					LOGOS.habiller_gare(g, lgare, lg.H_CABLE_GARE + lg.Y_CAPOT + 0.10, lg.H_CABLE_GARE + lg.Y_CAPOT + 1.9, 0.0, 12.0)
				recherche.append((Time.get_ticks_usec() - tu) / 1000.0)
				for c in g.get_children():
					if not c in avant:
						g.remove_child(c)
						c.free()
		if not lveh.is_empty() and lg._vehicules.size() > 0:
			sujets.append(["Véhicule", lg._vehicules[0][0], lveh])
			lg._vehicules[0][0].portes(0.0)          # (ouverte, une porte coulissante passe devant la caisse)
		for s in sujets:
			var r: Array = _controler(s[1])
			var faux: bool = r[2] > 0 or r[3] > 0 or r[4] > 0 or r[5] * 10 > r[6]
			var quoi: String = "véhicules" if s[0] == "Véhicule" else "gares"
			bilan[quoi] += 1
			bilan[quoi + " avec"] += 1 if r[0] > 0 else 0
			if quoi == "gares":
				bilan["triangles gares"] += r[1]
				bilan["pièces gares"] += r[0]
			fautes += 1 if faux else 0
			if faux or r[0] == 0:
				print("%s %s %s (%s %s) : voulus %s ; pièces, triangles, étrangers, à l'envers, en miroir, cachés, points : %s" % ["FAUTE" if faux else "SANS ", lg.name, s[0], lg.famille, lg.constructeur, s[2], r])
		print("LIGNE %s bâtie en %d ms" % [lg.name, duree])
		lg.queue_free()
		await process_frame
	recherche.sort()
	print("BILAN %s : %s ; recherche d'une place par gare : médiane %.0f ms, pire %.0f ms" % [LOGOS.station(), bilan,
		recherche[recherche.size() / 2] if not recherche.is_empty() else 0.0, recherche[-1] if not recherche.is_empty() else 0.0])
	print("RESULTAT %s" % ("BON" if fautes == 0 else "%d FAUTE(S)" % fautes))
	quit(0 if fautes == 0 else 1)
