class_name PiquesSkieurs
extends RefCounted
## Piques quand on croise un skieur particulier sur les pistes (retour d'essai PC/PWA du 01/12/2026 : « des
## compétiteurs, des moniteurs ESF rouges avec des élèves qui suivent en serpent, des gens pas très doués en
## chasse-neige ou tombés par terre déchaussés ; tu fais toutes les phrases sarcastiques associées quand on les
## croise »). [français, anglais] ; tirage sans répéter les dernières.

const PIQUES: Dictionary = {
	"esf": [
		["Un moniteur ESF et sa file d'oisillons. Le dernier de la file fait du chasse-neige depuis 1 400 m. Respect.",
		 "An ESF instructor and his line of ducklings. The last one has been snowploughing for 1,400 m. Respect."],
		["Veste rouge devant, six petits casques derrière : le serpent le plus lent de Savoie.",
		 "Red jacket in front, six little helmets behind: the slowest snake in Savoie."],
		["« Pizza ! Pizza ! Frites ! » Le moniteur crie, les élèves exécutent. Un seul a compris « frites ».",
		 "'Pizza! Pizza! Chips!' The instructor shouts, the kids obey. Only one heard 'chips'."],
		["Le moniteur se retourne pour compter ses élèves. Il en a toujours un de moins que le matin. C'est normal, paraît-il.",
		 "The instructor turns round to count his pupils. Always one fewer than this morning. Apparently that's normal."],
		["Le cours collectif : six enfants, un moniteur, et une seule trace. Personne ne double. Jamais.",
		 "Group lesson: six kids, one instructor, one single track. Nobody overtakes. Ever."],
		["Ne coupez pas la file ESF. Le moniteur a le regard de quelqu'un qui a déjà ramassé des skieurs comme vous.",
		 "Don't cut through the ESF line. The instructor has the look of a man who has scraped skiers like you off the slope."],
		["Ils vont passer l'Ourson cet après-midi. Vous, vous ne l'avez jamais eu. On ne dira rien.",
		 "They're taking their first badge this afternoon. You never got yours. We won't tell."],
		["Le moniteur skie en marche arrière pour surveiller ses élèves. Il skie mieux à l'envers que vous à l'endroit.",
		 "The instructor skis backwards to watch his pupils. He skis better backwards than you do forwards."],
	],
	"comp": [
		["Un compétiteur en combinaison. Il est passé, vous avez senti le vent, vous n'avez rien vu.",
		 "A racer in a speed suit. He went past, you felt the wind, you saw nothing."],
		["Combinaison moulante, dossard, regard vide : il pense au chrono. Vous, vous pensez au vin chaud. Chacun sa discipline.",
		 "Skin-tight suit, bib, empty stare: he's thinking about his time. You're thinking about mulled wine. Each to his own."],
		["Il carve à 70 km/h, le genou à trois centimètres de la neige. Vous, c'est le genou qui craque à 20.",
		 "He's carving at 70 km/h, knee three centimetres off the snow. Your knee creaks at 20."],
		["Le compétiteur trace des virages parfaits. Votre trace à vous ressemble à une signature de médecin.",
		 "The racer draws perfect turns. Your track looks like a doctor's signature."],
		["Dossard 47, il s'entraîne pour la Coupe d'Europe. Vous vous entraînez pour atteindre la terrasse avant midi.",
		 "Bib 47, training for the European Cup. You're training to reach the terrace before noon."],
		["Il a des skis de géant de 1,95 m. Vous avez des skis de location et une confiance excessive.",
		 "He's on 1.95 m GS skis. You're on rental skis and excessive confidence."],
	],
	"debutant": [
		["Chasse-neige intégral, bâtons à l'horizontale, regard paniqué : il descend la piste à la vitesse d'un glacier.",
		 "Full snowplough, poles horizontal, panicked stare: he's descending at the speed of a glacier."],
		["Le débutant en chasse-neige occupe toute la largeur de la piste. Avec talent.",
		 "The beginner in a snowplough takes up the whole width of the piste. With talent."],
		["« Je gère », dit-il, les cuisses en feu, les spatules qui se croisent. Il ne gère pas.",
		 "'I've got this,' he says, thighs on fire, ski tips crossing. He hasn't got this."],
		["Il freine depuis le sommet. Il freinera jusqu'en bas. Il arrivera demain.",
		 "He's been braking since the top. He'll brake to the bottom. He'll arrive tomorrow."],
		["Ce skieur a choisi la piste rouge parce que « la verte, c'est pour les enfants ». Les enfants le doublent.",
		 "This skier chose the red run because 'green is for kids'. The kids are overtaking him."],
		["Pizza permanente. Un jour, il découvrira les frites. Pas aujourd'hui.",
		 "Permanent pizza. One day he'll discover chips. Not today."],
	],
	"tombe": [
		["Un skieur à terre, déchaussé, un ski 10 m plus haut, l'autre 20 m plus bas. Classique : la « vente de garage ».",
		 "A skier down, both skis off, one 10 m uphill, the other 20 m below. Classic 'yard sale'."],
		["Il est tombé tout seul, à l'arrêt, en regardant son téléphone. La neige, elle, n'a rien vu venir.",
		 "He fell over all by himself, standing still, looking at his phone. The snow didn't see it coming."],
		["Chute sans gravité, sauf pour l'ego. Le ski, lui, continue sa descente en solo.",
		 "A harmless fall, except for the ego. The ski carries on down alone."],
		["Il essaie de rechausser dans la pente, pointe vers le bas. Ça fait vingt minutes. Ça va encore durer.",
		 "He's trying to click back in on the slope, tips pointing downhill. It's been twenty minutes. It'll be a while."],
		["Allongé dans la neige, il fait semblant de se reposer. Personne n'est dupe.",
		 "Lying in the snow, he pretends he's resting. Nobody's fooled."],
		["Un bâton planté, un gant dans la neige, un skieur sur le dos : la nature morte des pistes.",
		 "One pole stuck in the snow, one glove lying around, one skier on his back: a still life of the slopes."],
	],
}

static var _derniers: Dictionary = {}


## Une pique [fr, en] pour ce type de skieur ; jamais deux fois de suite la même.
static func pique(type: String) -> Array:
	var l: Array = PIQUES.get(type, [])
	if l.is_empty():
		return []
	var d: int = int(_derniers.get(type, -1))
	var i: int = randi() % l.size()
	if i == d and l.size() > 1:
		i = (i + 1) % l.size()
	_derniers[type] = i
	return l[i]
