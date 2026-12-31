## Occupation des remontées (16/11/2026, retour d'utilisateur : « on met des gens que dans le funi Perce-Neige et
## nulle part ailleurs sur d'autres remontées ou pistes. Change et respecte physique complète du poids et logique
## d'utilisation »).
## Part des places occupées selon l'heure, le sens et le genre de ligne, d'après la loi du Perce-Neige
## (AutoOperator.charge_pax) : les skieurs MONTENT par les remontées et redescendent à ski — montée chargée le
## matin (pic vers 10 h 15 l'hiver, 8 h 30 l'été), creux à midi, reprise l'après-midi, rien hors des heures
## d'ouverture ; descente presque vide, sauf aux téléphériques et funiculaires (piétons, fin de journée) et au
## glacier l'été quand il ferme vers midi. Chaque véhicule tire son nombre de passagers au départ de la gare,
## sans hasard d'une partie à l'autre (même heure, mêmes cabines).
class_name OccupationRemontees
extends RefCounted

const PAX_KG: float = 80.0                 # skieur équipé (75 kg au Perce-Neige, sans les skis)
const OUVERTURE: float = 8.75              # 8 h 45
const FERMETURE: float = 16.75             # 16 h 45 (les dernières montées vers 16 h 30)
## Heure forcée (bancs, captures) : négative = heure de jeu (HeureJeu).
static var heure_forcee: float = -1.0


static func heure() -> float:
	if heure_forcee >= 0.0:
		return heure_forcee
	return HeureJeu.heure()


static func ete() -> bool:
	return AutoOperator.saison_ete(HeureJeu.maintenant()) if heure_forcee < 0.0 else false


## Remontées fermées par réglage (PlanPistesPanneau.fermer_remontee, `--remontees-fermees=Nom;Nom`) : nom de la ligne
## en minuscules → vrai. Le même dictionnaire que PlanPistesPanneau.remontees_fermees.
static var fermees: Dictionary = {}
## Remontées fermées par le joueur (RangementStation, RangementLigne) : nom du nœud → EN_FERMETURE dès l'ordre (plus
## personne n'entre, le câble tourne jusqu'au dernier skieur et à la dernière perche), puis FERMEE à l'arrêt. Par nœud, pas
## par nom affiché : fermer la Perdrix 3S fermait aussi celle de 1974.
enum {OUVERTE, FERMEE, EN_FERMETURE}
static var closes: Dictionary = {}


static func etat_public(lg: Node) -> int:
	return int(closes.get(String(lg.name), FERMEE if fermees.has(String(lg.get("nom_ligne")).to_lower()) else OUVERTE))


## La remontée prend-elle des passagers à l'heure h ? Non hors des heures d'exploitation (celles des panneaux :
## OUVERTURE … FERMETURE), ni fermée par réglage. Ceux qui sont déjà en ligne finissent leur montée : le tirage d'un
## véhicule ne change qu'à son passage en gare (retour d'essai du 26/12/2026 : un skieur partait encore à un téléski
## dont la cabane affichait « fermé »).
static func embarque(lg: Node, h: float = -1.0) -> bool:
	if h < 0.0:
		h = heure()
	if h < OUVERTURE or h > FERMETURE:
		return false
	return lg == null or etat_public(lg) == OUVERTE


## Les skieurs du décor viennent-ils encore à cette remontée ?
static func accueille(lg: Node, h: float = -1.0) -> bool:
	return embarque(lg, h)


## Genre de ligne pour la loi de charge.
static func genre(lg: Node) -> String:
	if lg is Funival or (lg is LigneRemontee and (lg as LigneRemontee).vaetvient()):
		return "vaetvient"
	if lg is LigneRemontee and (lg as LigneRemontee).tricable():
		return "3s"
	if lg is LigneRemontee and (lg as LigneRemontee).teleski():
		return "teleski"
	return "telesiege"


## Écart propre à la ligne (±15 %), stable : les lignes ne se remplissent pas toutes pareil.
static func _facteur_ligne(lg: Node) -> float:
	return 0.85 + 0.30 * float(hash(String(lg.name)) & 0xFFFF) / 65535.0


## Part des places occupées (0..1), en moyenne, dans le sens montant ou descendant, à l'heure h.
static func taux(lg: Node, montee: bool, h: float = -1.0) -> float:
	if h < 0.0:
		h = heure()
	if not accueille(lg, h):
		return 0.0
	var g: String = genre(lg)
	var f: float = _facteur_ligne(lg)
	if montee:
		var pic: float = 8.5 if ete() else 10.25
		var matin: float = maxf(0.0, 1.0 - absf(h - pic) / 3.0)
		# reprise de l'après-midi, plus faible (déjeuner en haut ou en bas, puis dernières descentes)
		var apres: float = 0.55 * maxf(0.0, 1.0 - absf(h - 14.0) / 1.8)
		var t: float = 0.15 + 0.80 * maxf(matin, apres)
		if g == "teleski":
			t = minf(1.0, t * 1.05)
		return clampf(t * f, 0.0, 0.95)
	# descente : piétons des téléphériques et funiculaires (retour en fin de journée), glacier l'été
	if g == "vaetvient" or g == "3s":
		var soir: float = maxf(0.0, 1.0 - absf(h - 16.0) / 1.0)
		var t2: float = 0.04 + 0.30 * soir
		if ete():
			t2 = maxf(t2, 0.10 + 0.75 * maxf(0.0, 1.0 - absf(h - 12.0) / 2.0))
		return clampf(t2 * f, 0.0, 0.90)
	if g == "telesiege":
		return 0.02 * f               # quelques piétons ou débutants qui redescendent
	return 0.0                        # téléski : personne sur le brin retour


## Passagers d'un véhicule (0..places), tirés au départ de la gare : `tour` change à chaque passage en gare,
## de sorte qu'un même véhicule n'a pas toujours la même charge ; sans hasard (mêmes valeurs à chaque partie).
static func occupants(lg: Node, places: int, idx: int, tour: int, montee: bool, h: float = -1.0) -> int:
	return pour_groupe(lg, places, _tirage(lg, places, idx, tour, montee, h), montee)


static func _tirage(lg: Node, places: int, idx: int, tour: int, montee: bool, h: float) -> int:
	var t: float = taux(lg, montee, h)
	if t <= 0.0 or places <= 0:
		return 0
	# tirage binomial déterministe : une graine par véhicule et par tour
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([String(lg.name), idx, tour, montee])
	if places <= 12:
		var n: int = 0
		for _k in range(places):
			if rng.randf() < t:
				n += 1
		return n
	# grandes cabines : loi normale de même moyenne et variance
	var m: float = float(places) * t
	var sd: float = sqrt(float(places) * t * (1.0 - t))
	return clampi(int(round(m + sd * rng.randfn())), 0, places)


## Mode réseau (demande du 03/12/2026) : le groupe monte ensemble. Il reste toujours autant de places libres que de
## joueurs dans le salon (véhicule vide si le groupe dépasse sa capacité), et le véhicule est privatisé (personne
## d'autre) quand deux joueurs au moins sont à R_PRIVE m de la gare de départ. Téléskis : seulement la privatisation.
const R_PRIVE: float = 150.0
static var _j_liste: Array = []        # positions de tous les joueurs du salon, relevées toutes les 0,2 s
static var _j_t: int = -1000000
static var _j_src: int = 0             # (empreinte seulement : garder la fonction la retiendrait après sa fermeture)


## Positions des joueurs du salon, le nôtre compris ([] hors réseau ou seul).
static func joueurs(lg: Node) -> Array:
	var c: Callable = RemonteesDomaine.autres_joueurs
	if not c.is_valid():
		return []
	if c.hash() != _j_src or Time.get_ticks_msec() - _j_t > 200:
		_j_src = c.hash()
		_j_t = Time.get_ticks_msec()
		_j_liste = []
		for j in c.call():
			_j_liste.append(j[0])
		var rd: Node = lg.get_parent()
		var sk: Variant = rd.get("skieur") if rd != null else null
		if not _j_liste.is_empty() and sk is Node3D and is_instance_valid(sk) and sk.get("actif"):
			_j_liste.append((sk as Node3D).global_position)
	return _j_liste


## Deux joueurs au moins près de la gare où l'on monte dans ce sens.
static func groupe_en_gare(lg: Node, montee: bool) -> bool:
	if not (lg is LigneRemontee) or not lg.is_inside_tree():
		return false
	var l: Array = joueurs(lg)
	if l.size() < 2:
		return false
	var ln: LigneRemontee = lg
	var g: Vector3 = ln.global_transform * Vector3(0, 0, 0.0 if montee else -ln.longueur_h())
	var n: int = 0
	for p in l:
		if Vector2(p.x - g.x, p.z - g.z).length() < R_PRIVE:
			n += 1
	return n >= 2


static func pour_groupe(lg: Node, places: int, n: int, montee: bool) -> int:
	if n <= 0:
		return n
	var j: int = joueurs(lg).size()
	if j < 2:
		return n
	if groupe_en_gare(lg, montee):
		return 0
	if lg is LigneRemontee and (lg as LigneRemontee).teleski():
		return n
	return mini(n, maxi(places - j, 0))


## Masse moyenne de passagers par véhicule (kg) dans un sens.
static func charge_kg(lg: Node, places: int, montee: bool, h: float = -1.0) -> float:
	return PAX_KG * float(places) * taux(lg, montee, h)


## Affluence sur les pistes (0..1) : on skie de 9 h à 17 h, plein en fin de matinée et l'après-midi, creux
## à l'heure du déjeuner.
static func affluence_pistes(h: float = -1.0) -> float:
	if h < 0.0:
		h = heure()
	if h < 9.0 or h > 17.0:
		return 0.0
	var matin: float = smoothstep(9.0, 10.5, h)
	var midi: float = 1.0 - 0.45 * maxf(0.0, 1.0 - absf(h - 12.75) / 0.9)
	var soir: float = 1.0 - smoothstep(16.0, 17.0, h)
	return clampf(matin * midi * soir, 0.0, 1.0)
