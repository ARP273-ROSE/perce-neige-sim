extends RefCounted
## Écran de chargement : tant qu'il couvre le jeu, rien ne se fait entendre et rien ne part (funiculaire, remontées, pannes,
## automate, passagers). La construction de la station, elle, continue. Seul celui qui pose un écran appelle fermer() ;
## sans écran (Simulateur Perce-Neige, bancs), rien ne change.

const PAS_ATTENTE: float = 1e-5          # s par image derrière l'écran : les poses se font, rien n'avance

static var fermee: bool = false
static var _muet: bool = false           # son coupé par le joueur


static func fermer() -> void:
	fermee = true
	AudioServer.set_bus_mute(0, true)


static func ouvrir() -> void:
	fermee = false
	AudioServer.set_bus_mute(0, _muet)


## Son coupé ou rendu par le joueur (ou par le programme PC) : retenu, appliqué à la levée de l'écran.
static func couper_son(m: bool) -> void:
	_muet = m
	AudioServer.set_bus_mute(0, m or fermee)


static func son_coupe() -> bool:
	return _muet


static func pas(delta: float) -> float:
	return PAS_ATTENTE if fermee else delta
