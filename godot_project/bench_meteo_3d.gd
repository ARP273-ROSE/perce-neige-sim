## Météo selon l'altitude et piques du temps : la température suit le gradient depuis l'altitude du relevé, le ressenti
## baisse avec l'air qui passe, et chaque pique du temps ne porte que des valeurs connues, dans les deux langues.
##   godot --headless --path godot_project -s bench_meteo_3d.gd
extends SceneTree

var _ok: bool = true


func _verif(nom: String, cond: bool, detail: String = "") -> void:
	print("%s %s%s" % ["[OK]  " if cond else "[ÉCHEC]", nom, (" — " + detail) if detail != "" else ""])
	_ok = _ok and cond


func _initialize() -> void:
	Meteo.choisir("beau")
	var t0: float = float(Meteo.cond["temp"])
	_verif("à l'altitude du relevé, la température du relevé", is_equal_approx(Meteo.temperature_a(2100.0), t0))
	_verif("beau temps : 6,5 °C de moins par kilomètre", is_equal_approx(Meteo.temperature_a(3100.0), t0 - 6.5),
			"%.2f" % Meteo.temperature_a(3100.0))
	_verif("plus chaud en bas", is_equal_approx(Meteo.temperature_a(1100.0), t0 + 6.5))
	_verif("altitude inconnue : température du relevé", is_equal_approx(Meteo.temperature_a(NAN), t0))
	_verif("écart d'altitude borné", is_equal_approx(Meteo.temperature_a(1.0e9), t0 - 19.5))
	Meteo.choisir("neige")
	_verif("neige : 5,5 °C de moins par kilomètre", is_equal_approx(Meteo.temperature_a(3100.0), float(Meteo.cond["temp"]) - 5.5))
	_verif("le bandeau donne la température de la vue", Meteo.bandeau().contains("%+.0f C" % Meteo.temperature_a(3400.0)) == false)
	Meteo.altitude_vue = 3400.0
	_verif("bandeau à 3 400 m", Meteo.bandeau().contains("%+.0f C" % Meteo.temperature_a(3400.0)), Meteo.bandeau())
	_verif("sans air, le ressenti est la température", is_equal_approx(Meteo.ressenti(-10.0, 0.0), -10.0))
	# (table de l'indice de refroidissement éolien : −10 °C et 30 km/h → −20 °C)
	_verif("ressenti à −10 °C et 30 km/h : −20 °C", absf(Meteo.ressenti(-10.0, 30.0 / 3.6) + 19.5) < 0.6, "%.1f" % Meteo.ressenti(-10.0, 30.0 / 3.6))
	_verif("plus d'air, plus froid", Meteo.ressenti(-10.0, 25.0) < Meteo.ressenti(-10.0, 5.0))
	_verif("au-dessus de 10 °C : pas de ressenti", is_equal_approx(Meteo.ressenti(15.0, 20.0), 15.0))
	var piques: Dictionary = load("res://scripts/piques_meteo.gd").BONUS
	var mauvaises: Array = []
	var total: int = 0
	var motif: RegEx = RegEx.create_from_string("[{}]")
	for cle in piques:
		for paire in piques[cle]:
			total += 1
			for texte in paire:
				var rempli: String = load("res://scripts/main.gd").texte_meteo(String(texte), -7.4, -15.6, 12.3, 2687.0)
				if motif.search(rempli) != null or String(texte).length() < 20 or (paire as Array).size() != 2:
					mauvaises.append(texte)
		if PiquesSkieurs.pique(cle).is_empty():
			mauvaises.append(cle)
	_verif("piques du temps : %d, valeurs toutes remplies" % total, mauvaises.is_empty() and total >= 60, str(mauvaises).left(200))
	_verif("valeurs écrites", load("res://scripts/main.gd").texte_meteo("{t} {r} {v} {a}", -7.4, -15.6, 12.3, 2687.0) == "-7 -16 44 2687")
	print("BANC_METEO " + ("OK" if _ok else "ÉCHEC"))
	quit(0 if _ok else 1)
