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
		["« Chasse-neige ! » crie le moniteur. Cinq élèves freinent, le sixième accélère. Il ira loin, ce petit.",
		 "'Snowplough!' shouts the instructor. Five kids brake, the sixth speeds up. That one will go far."],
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
	"course": [
		["Un dossard lancé dans le tracé. Il frôle les piquets à 70 km/h ; vous frôlez les filets à 15.",
		 "A bib-wearer charging through the gates. He brushes the poles at 70 km/h; you brush the safety nets at 15."],
		["Entraînement de Coupe du monde : piste fermée, sauf pour vous, visiblement.",
		 "World Cup training: piste closed. Except to you, apparently."],
		["Il passe chaque porte au centimètre. Vous, vous avez raté l'entrée du parking.",
		 "He takes every gate to the centimetre. You missed the turn into the car park."],
		["Le coureur pense à sa ligne, à sa prise de carre, à sa deuxième manche. Vous pensez à la tartiflette. Égalité.",
		 "The racer is thinking about his line, his edge grip, his second run. You're thinking about tartiflette. Fair enough."],
		["Rouge, bleu, rouge, bleu : lui voit des portes. Vous, vous voyez des obstacles.",
		 "Red, blue, red, blue: he sees gates. You see obstacles."],
		["Un piquet de slalom vient de prendre un coup d'épaule. Il s'en remettra. Le coureur aussi.",
		 "A slalom pole just took a shoulder hit. It'll recover. So will the racer."],
	],
	# manche du joueur parti de la cabane (TracesCourse) ; %s / %d : discipline, porte, chrono, retard
	"course_depart": [
		["Portillon ouvert, chrono lancé : %s. Les piquets ont vu passer des champions ; ils vont voir passer autre chose.",
		 "Start wand open, clock running: %s. The poles have seen champions; they're about to see something else."],
		["Vous prenez le départ du %s. Le starter n'a pas compté « 5, 4, 3 », il a fait le signe de croix.",
		 "You're off in the %s. The starter didn't count down, he crossed himself."],
		["Départ du %s. Quelque part, un entraîneur de l'équipe de France vient de détourner les yeux.",
		 "%s start. Somewhere, a French team coach just looked away."],
	],
	"course_porte": [
		["Porte %d manquée. Elle était pourtant rouge vif, ou bleu vif, en tout cas visible.",
		 "Gate %d missed. It was bright red, or bright blue, either way visible."],
		["Porte %d : vous l'avez contournée par l'extérieur. C'est une porte, pas un rond-point.",
		 "Gate %d: you went round the outside. It's a gate, not a roundabout."],
		["Porte %d enfourchée façon tondeuse. Le juge de porte note, il note tout.",
		 "Gate %d straddled like a lawnmower. The gate judge is writing it all down."],
		["Porte %d ? Quelle porte ? Vous, vous faisiez du hors-piste dans le tracé.",
		 "Gate %d? What gate? You were freeriding inside the course."],
	],
	"course_abandon": [
		["Abandon. Au classement, ça s'écrit DNF ; à la terrasse, ça s'écrit « j'ai eu un souci de fixation ».",
		 "Did not finish. On the results it's DNF; on the terrace it's 'binding trouble'."],
		["Vous sortez du tracé. Les filets rouges respirent ; le juge d'arrivée range son chrono.",
		 "You've left the course. The red nets breathe again; the finish judge puts his stopwatch away."],
		["Arrêt en plein tracé. Ce n'est pas une pause photo, c'est une course. C'était une course.",
		 "Stopped in the middle of the course. It's not a photo stop, it's a race. It was a race."],
		["Remonter le tracé à contre-sens : technique audacieuse, non prévue par le règlement FIS.",
		 "Skiing back up the course: bold technique, not covered by the FIS rules."],
	],
	"course_dsq": [
		["Arrivée en %s… et disqualifié : %d porte(s) manquée(s). Le chrono était beau, le reste moins.",
		 "Finish in %s… and disqualified: %d gate(s) missed. Nice time, shame about the rest."],
		["%s, mais %d porte(s) oubliée(s). En Coupe du monde, on appelle ça une reconnaissance.",
		 "%s, but %d gate(s) skipped. In the World Cup, that's called inspection."],
		["Chrono %s. Disqualifié (%d porte(s)). Le dossard, vous pouvez le garder en souvenir.",
		 "Time %s. Disqualified (%d gate(s)). You can keep the bib as a souvenir."],
	],
	"course_lent": [
		["Arrivée en %s, %.0f s derrière les coureurs. Le chronométreur a eu le temps de déjeuner.",
		 "Finish in %s, %.0f s behind the racers. The timekeeper had time for lunch."],
		["%s : %.0f s de retard. Vous avez fait le géant en mode visite guidée.",
		 "%s: %.0f s down. You did the course as a guided tour."],
	],
	"course_arrivee": [
		["Arrivée en %s, à %+.1f s des coureurs. Toutes les portes ! Le juge vérifie quand même la vidéo.",
		 "Finish in %s, %+.1f s on the racers. Every gate! The judge is checking the video anyway."],
		["%s (%+.1f s). Propre, sans faute. Le chasseur de têtes du comité de Savoie prend des notes.",
		 "%s (%+.1f s). Clean, no faults. The Savoie talent scout is taking notes."],
		["Chrono %s, %+.1f s sur la référence. Pas mal pour quelqu'un qui portait un sac à dos.",
		 "Time %s, %+.1f s on the benchmark. Not bad for someone wearing a backpack."],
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
		["Chasse-neige permanent, skis en V depuis le sommet. Un jour, il les mettra parallèles. Pas aujourd'hui.",
		 "Permanent snowplough, skis in a V since the summit. One day he'll put them parallel. Not today."],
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
	# faune (Faune.croise, point 47)
	"marmotte": [
		["Un sifflement strident : la marmotte de garde vous a repéré. Toute la colonie plonge au terrier. Vous êtes la menace de la journée.",
		 "A shrill whistle: the lookout marmot has spotted you. The whole colony dives underground. You're today's threat."],
		["Une marmotte dressée sur ses pattes vous fixe. Elle juge votre style. Elle n'est pas impressionnée.",
		 "A marmot standing on its hind legs stares at you. It's judging your technique. It's not impressed."],
		["Les marmottes dorment six mois par an. Vu votre forme ce matin, vous les comprenez.",
		 "Marmots sleep six months a year. Judging by your shape this morning, you get it."],
		["Ne nourrissez pas les marmottes. Elles mangent mieux que vous, de toute façon : de l'herbe bio d'altitude.",
		 "Don't feed the marmots. They eat better than you anyway: organic high-altitude grass."],
	],
	"chamois": [
		["Une harde de chamois sur une pente à 45°. Ils y tiennent sans carres, sans fixations, sans forfait.",
		 "A herd of chamois on a 45° slope. They manage without edges, bindings or a lift pass."],
		["Les chamois vous ont vu. Ils montent la pente plus vite que vous ne la descendez.",
		 "The chamois have seen you. They're going up the slope faster than you're coming down it."],
		["Un chamois vous regarde depuis la barre rocheuse. Il se demande pourquoi vous avez besoin de planches.",
		 "A chamois watches you from the cliff band. It wonders why you need planks."],
	],
	"chocard": [
		["Une bande de chocards tourne autour de la gare. Ils attendent les miettes de votre sandwich. Ils les auront.",
		 "A flock of choughs circling the lift station. They're waiting for your sandwich crumbs. They'll get them."],
		["Bec jaune, pattes rouges, plumage noir : le chocard, le vrai patron des terrasses d'altitude.",
		 "Yellow beak, red legs, black plumage: the alpine chough, true boss of the mountain terraces."],
		["Les chocards volent en se laissant porter par le vent. Vous, le vent vous fait reculer sur le plat.",
		 "The choughs ride the wind. On the flat, the wind pushes you backwards."],
	],
	"vautour": [
		["Là-haut, au-dessus de la crête : un vautour barbu. 2,80 m d'envergure. Il vous a déjà classé dans « pas comestible ».",
		 "Up there above the ridge: a bearded vulture. 2.8 m wingspan. It has already filed you under 'not edible'."],
		["Un vautour barbu plane sans un battement d'aile. Il mange des os. Ne tombez pas.",
		 "A bearded vulture glides without a single wingbeat. It eats bones. Don't fall."],
		["Le vautour barbu, réintroduit dans les Alpes, revenu de loin. Comme vous après la dernière bosse.",
		 "The bearded vulture, reintroduced to the Alps, back from the brink. Like you after that last mogul."],
	],
	"dahu": [
		["UN DAHU ! Pattes gauches plus courtes, à flanc, toujours dans le même sens. Personne ne vous croira. Faites une capture.",
		 "A DAHU! Left legs shorter, traversing, always in the same direction. Nobody will believe you. Take a screenshot."],
		["Le dahu tourne autour de la montagne dans le sens des aiguilles d'une montre. S'il se retourne, il tombe. Il ne se retourne jamais.",
		 "The dahu circles the mountain clockwise. If it turned round it would fall. It never turns round."],
		["Vous avez vu le dahu. Les anciens de Tignes en parlent encore. Les moniteurs ESF, eux, l'emmènent chasser la nuit avec un sac.",
		 "You've seen the dahu. The old-timers of Tignes still talk about it. The ski instructors hunt it at night with a sack."],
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
