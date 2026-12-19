## Piques du skieur de nuit (19/11/2026) : [français, anglais]. Lues par PNQuips.liste (même tirage sans
## répétition rapprochée que les autres piques), affichées par CommandesSkieur.pique.
class_name PiquesNuit
extends RefCounted

## À ski sur une piste, la nuit (pistes fermées de 17 h 30 au matin).
const NUIT_PISTE_FERMEE: Array = [
	["Piste fermée. Mais vous, visiblement, vous êtes ouvert à tout.",
	 "Piste closed. You, on the other hand, are clearly open to anything."],
	["Les pistes ferment à 17 h 30. Vous les avez rouvertes, rien que pour vous. Généreux.",
	 "Pistes close at 5:30 pm. You reopened them, just for yourself. Generous."],
	["Il fait nuit, la piste dort, les pisteurs dînent. Il ne manquait que vous.",
	 "It's dark, the piste is asleep, the patrollers are having dinner. Only you were missing."],
	["Ski nocturne : le même ski, sans voir les bosses. Le progrès.",
	 "Night skiing: same skiing, minus seeing the bumps. Progress."],
	["Les panneaux « fermé » brillent dans le noir. Vous aussi, apparemment.",
	 "The \"closed\" signs glow in the dark. Apparently, so do you."],
	["Belle nuit pour une descente que personne ne verra. Sauf le dameur. Surtout le dameur.",
	 "Lovely night for a run nobody will see. Except the groomer driver. Especially him."],
	["Les étoiles sont magnifiques. Regardez-les plutôt que la piste, ce sera plus court.",
	 "The stars are gorgeous. Look at them instead of the piste, it'll be quicker."],
]

## Près d'une dameuse en marche.
const NUIT_DAMEUSE: Array = [
	["Une dameuse. Douze tonnes, une fraise à l'arrière, et vous en anorak. Match équilibré.",
	 "A groomer. Twelve tonnes, a tiller at the back, and you in a ski jacket. Fair fight."],
	["Le dameur vous a vu. Il fait semblant que non, pour la paperasse.",
	 "The groomer driver saw you. He's pretending he didn't, for the paperwork."],
	["Restez derrière la fraise : la neige y est parfaite. Le reste de vous un peu moins.",
	 "Stay behind the tiller: the snow there is perfect. The rest of you, less so."],
	["Les gyrophares orange ne sont pas une invitation à danser.",
	 "The orange beacons are not an invitation to dance."],
	["Ce velours côtelé derrière la machine ? C'est pour demain matin. Pas pour vos traces de ce soir.",
	 "That corduroy behind the machine? It's for tomorrow morning. Not for your tracks tonight."],
	["Dépasser une dameuse en descente : techniquement possible, administrativement passionnant.",
	 "Overtaking a groomer downhill: technically possible, administratively fascinating."],
]

## Près d'un câble de treuil tendu.
const NUIT_CABLE_PRES: Array = [
	["Ce trait noir dans la neige, c'est un câble de treuil tendu. Il n'est pas là pour la déco.",
	 "That dark line in the snow is a tensioned winch cable. It's not decoration."],
	["Câble de treuil : invisible la nuit, inoubliable de près.",
	 "Winch cable: invisible at night, unforgettable up close."],
	["La dameuse est attachée en haut. Vous, vous êtes attaché à rien. Contournez.",
	 "The groomer is tied off at the top. You're tied to nothing. Go around."],
	["Un câble d'acier qui balaie la pente : l'obstacle préféré des skieurs nocturnes. Le dernier, souvent.",
	 "A steel cable sweeping the slope: night skiers' favourite obstacle. Often their last."],
]

## Touché le câble (chute).
const NUIT_CABLE_TOUCHE: Array = [
	["Vous avez trouvé le câble. Le câble vous a trouvé aussi.",
	 "You found the cable. The cable found you right back."],
	["Le treuil gagne aux points. Et par K.-O.",
	 "The winch wins on points. And by knockout."],
	["Câble 1, skieur 0. Rechaussez, l'arbitre ne regarde pas.",
	 "Cable 1, skier 0. Put your skis back on, the referee isn't looking."],
	["Voilà pourquoi on ne skie pas pendant le damage. La démonstration était parfaite.",
	 "That's why you don't ski during grooming. Flawless demonstration."],
]

## Percuté une dameuse.
const NUIT_DAMEUSE_TOUCHE: Array = [
	["Vous avez salué une dameuse. De trop près.",
	 "You greeted a groomer. Too closely."],
	["Contact avec la lame. La lame va bien, merci.",
	 "Contact with the blade. The blade is fine, thanks."],
	["Douze tonnes contre soixante-quinze kilos : le calcul était vite fait.",
	 "Twelve tonnes versus seventy-five kilos: the maths was quick."],
]


# --- au poste de la dameuse pilotée (DameusePilote._pique, 18/12/2026), de jour comme de nuit ---

## Percuté un skieur ou un piéton (personne n'est blessé : il s'écarte, vexé).
const DAMEUSE_HEURT_SKIEUR: Array = [
	["Un skieur dans la lame. Il préférait la neige damée, pas d'être damé.",
	 "A skier in the blade. He wanted groomed snow, not to be groomed."],
	["Priorité aux skieurs. Même quand on pèse douze tonnes. Surtout quand on pèse douze tonnes.",
	 "Skiers have right of way. Even at twelve tonnes. Especially at twelve tonnes."],
	["Il vous a fait signe. Ce n'était pas un bonjour.",
	 "He waved at you. It wasn't a hello."],
]

## Contre un arbre.
const DAMEUSE_HEURT_ARBRE: Array = [
	["Le sapin a gagné. Il a l'habitude, il est là depuis quatre-vingts ans.",
	 "The fir tree won. It's used to it, it's been here eighty years."],
	["On dame la piste, pas la forêt.",
	 "We groom the piste, not the forest."],
	["L'arbre ne bougera pas. Proposez-lui plutôt de faire le tour.",
	 "The tree isn't moving. Try going around it instead."],
]

## Contre un bâtiment.
const DAMEUSE_HEURT_BATI: Array = [
	["Le chalet n'avait pas commandé de livraison.",
	 "The chalet didn't order a delivery."],
	["Garée en façade. Le propriétaire va adorer.",
	 "Parked in the front wall. The owner will love it."],
	["Les murs, eux, ne se dament pas.",
	 "Walls, for the record, can't be groomed."],
]

## Contre un objet : pylône, gare, canon à neige…
const DAMEUSE_HEURT_OBJET: Array = [
	["Ce pylône tient la remontée. Laissez-le faire son travail.",
	 "That tower holds up the lift. Let it do its job."],
	["Le canon à neige fabrique de la neige, pas des bosses sur la carrosserie.",
	 "The snow gun makes snow, not dents."],
	["Obstacle repéré. Un peu tard, mais repéré.",
	 "Obstacle spotted. A bit late, but spotted."],
]

## Contre une autre dameuse.
const DAMEUSE_HEURT_DAMEUSE: Array = [
	["Deux dameuses qui se rencontrent : on dit bonsoir, pas bonjour avec la lame.",
	 "Two groomers meeting: you say good evening, not hello with the blade."],
	["Votre collègue appréciera le constat amiable à minuit.",
	 "Your colleague will love filling in the accident report at midnight."],
	["Il y avait toute la piste. Vous avez choisi l'autre dameuse.",
	 "There was a whole piste. You chose the other groomer."],
]

## Montée refusée : treuil tendu.
const DAMEUSE_TREUIL_TENDU: Array = [
	["On ne monte pas dans une dameuse pendue à son câble. Le câble non plus n'aime pas ça.",
	 "You don't hop into a groomer hanging off its winch. The cable doesn't like it either."],
	["Câble tendu, conducteur concentré : revenez quand elle sera arrêtée.",
	 "Taut cable, busy driver: come back when it has stopped."],
	["Quatre cents mètres de câble sous tension. Gardez vos distances, gardez vos doigts.",
	 "Four hundred metres of cable under tension. Keep your distance, keep your fingers."],
]

## Montée refusée : elle roule encore.
const DAMEUSE_EN_MANOEUVRE: Array = [
	["Monter dans une dameuse en marche : idée audacieuse. Attendez qu'elle s'arrête.",
	 "Boarding a moving groomer: bold idea. Wait until it stops."],
	["Elle ralentit pour vous. Un peu de patience, elle a douze tonnes à freiner.",
	 "It's slowing down for you. Patience, it has twelve tonnes to stop."],
	["Ce n'est pas un tramway, il n'y a pas de marchepied.",
	 "It's not a tram, there's no running board."],
]

## Pente trop raide : les chenilles patinent.
const DAMEUSE_PENTE: Array = [
	["Les chenilles patinent. La pente a dit non.",
	 "The tracks are spinning. The slope said no."],
	["Au-delà de cette pente, on accroche le treuil. Ou on renonce avec élégance.",
	 "Past this slope, you hook up the winch. Or you give up gracefully."],
	["Douze tonnes, cinq cents chevaux, et la montagne qui gagne quand même.",
	 "Twelve tonnes, five hundred horsepower, and the mountain still wins."],
]

## Lame ou fraise à contretemps (fraise baissée en marche arrière, lame baissée lancée).
const DAMEUSE_OUTILS: Array = [
	["La fraise travaille en marche avant. En arrière, elle laboure vos souvenirs.",
	 "The tiller works going forwards. In reverse, it just ploughs up your memories."],
	["Lame baissée à pleine vitesse : la neige est partie. Toute.",
	 "Blade down at full speed: the snow is gone. All of it."],
	["Lame, fraise, on lève, on baisse… Vous faites la gym ou vous damez ?",
	 "Blade up, tiller down… Are you working out or grooming?"],
]

## Phares éteints la nuit, en marche.
const DAMEUSE_PHARES: Array = [
	["Phares éteints, de nuit. Vous damez à l'instinct ?",
	 "Lights off, at night. Grooming by instinct?"],
	["Les phares sont sur H. Les sapins vous remercieront.",
	 "Headlights are on H. The trees will thank you."],
	["Douze tonnes dans le noir complet : les chamois ont pris peur.",
	 "Twelve tonnes in pitch darkness: the chamois are scared stiff."],
]
