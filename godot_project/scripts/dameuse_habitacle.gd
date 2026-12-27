## Intérieur du poste des dameuses, vu de dehors à travers les vitres teintées (retour d'utilisateur du 27/12/2026 : « les
## vitres de la dameuse sont opaques vues de l'extérieur ») : siège du conducteur à accoudoirs et manipulateurs, deux
## sièges passagers, console et écran, et le conducteur assis. Cotes ESTIMÉES, prises sur la pose « assis » de SkieurMesh
## et sur les places de DameusePilote. Un maillage partagé par toutes les dameuses.
extends RefCounted

static var _interieur: ArrayMesh = null
static var _conducteur: ArrayMesh = null


## Pose l'intérieur et le conducteur (caché) sous la racine d'une dameuse.
static func poser(racine: Node3D) -> void:
	if _interieur == null:
		_construire()
	var pieds: Vector3 = DameusePilote.oeil() - Vector3(0.0, DameusePilote.OEIL_ASSIS, 0.0)
	for def in [["Habitacle", _interieur], ["Conducteur", _conducteur]]:
		var mi := MeshInstance3D.new()
		mi.name = def[0]
		mi.mesh = def[1]
		mi.position = pieds
		mi.layers = 1 | Cabin.LAYER_VOIE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 150.0            # (au loin, rien ne se voit derrière les vitres)
		mi.visible = def[0] == "Habitacle"
		racine.add_child(mi)


static func montrer_conducteur(racine: Node3D, vu: bool) -> void:
	var c: Node3D = racine.get_node_or_null("Conducteur")
	if c != null and c.visible != vu:
		c.visible = vu


static func _construire() -> void:
	var tissu := SurfaceTool.new()
	var noir := SurfaceTool.new()
	var ecran := SurfaceTool.new()
	for st in [tissu, noir, ecran]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var places: Array = [Vector3.ZERO]
	places.append_array(DameusePilote.SIEGES)
	for i in range(places.size()):
		var p: Vector3 = places[i]
		var l: float = 0.50 if i == 0 else 0.42
		Dameuses._boite(tissu, Vector3(l, 0.12, 0.48), Dameuses._xf(p + Vector3(0.0, 0.40, -0.10)))              # assise
		Dameuses._boite(tissu, Vector3(l, 0.62, 0.11), Dameuses._xf(p + Vector3(0.0, 0.77, 0.23), 0.12))         # dossier
		Dameuses._boite(tissu, Vector3(0.26, 0.17, 0.09), Dameuses._xf(p + Vector3(0.0, 1.21, 0.27), 0.12))      # appuie-tête
		Dameuses._boite(noir, Vector3(0.34, 0.30, 0.34), Dameuses._xf(p + Vector3(0.0, 0.19, -0.06)))            # pied
	for sx in [-1.0, 1.0]:                          # accoudoirs du conducteur et leurs manipulateurs
		Dameuses._boite(noir, Vector3(0.08, 0.07, 0.42), Dameuses._xf(Vector3(sx * 0.29, 0.60, -0.10)))
		Dameuses._cyl(noir, 0.018, 0.15, Dameuses._xf(Vector3(sx * 0.29, 0.70, -0.27), -0.2), 8)
		Dameuses._cyl(noir, 0.030, 0.06, Dameuses._xf(Vector3(sx * 0.29, 0.79, -0.29), -0.2), 8)
	Dameuses._boite(noir, Vector3(0.05, 0.34, 0.05), Dameuses._xf(Vector3(0.42, 0.58, -0.36)))                   # potence
	Dameuses._boite(noir, Vector3(0.27, 0.19, 0.035), Dameuses._xf(Vector3(0.42, 0.80, -0.37), 0.15, -0.35))     # écran
	Dameuses._boite(ecran, Vector3(0.24, 0.16, 0.006), Dameuses._xf(Vector3(0.42, 0.80, -0.37), 0.15, -0.35)
		* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.020)))
	_interieur = ArrayMesh.new()
	var m_ecran: StandardMaterial3D = Dameuses._mat_std(Color(0.03, 0.06, 0.08), 0.3)
	m_ecran.emission_enabled = true
	m_ecran.emission = Color(0.25, 0.55, 0.70)
	m_ecran.emission_energy_multiplier = 0.35
	for def in [[tissu, Dameuses._mat_std(Color(0.30, 0.31, 0.33), 0.9)], [noir, Dameuses._mat_std(Color(0.09, 0.09, 0.10), 0.7)],
			[ecran, m_ecran]]:
		(def[0] as SurfaceTool).generate_normals()
		(def[0] as SurfaceTool).commit(_interieur)
		_interieur.surface_set_material(_interieur.get_surface_count() - 1, def[1])
	_conducteur = SkieurMesh.passager("assis", "bonnet", SkieurMesh.materiau())
