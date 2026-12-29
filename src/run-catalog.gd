extends RefCounted

class Card:
	var id: StringName
	var title: String
	var description: String
	var stunt: String
	var price: int
	var fighter: int

	func _init(key: StringName, name: String, detail: String, cost: int = 0,
			kind: int = -1, reward: String = "") -> void:
		id = key
		title = name
		description = detail
		price = cost
		fighter = kind
		stunt = reward

static func upgrades() -> Array[Card]:
	return [
		Card.new(&"damage", "Hard Cut", "+1 Schaden mit der Hauptwaffe"),
		Card.new(&"speed", "Fast Forward", "+8 Lauftempo"),
		Card.new(&"health", "Second Take", "+1 max. LP und +1 LP"),
		Card.new(&"magnet", "Close-Up", "+12 Sammelradius"),
		Card.new(&"guard", "Padding", "+7 Schutzschritte nach einem Treffer"),
		Card.new(&"cash", "Box Office", "+1 Credit je vier Kills"),
		Card.new(&"heal", "Intermission", "+1 LP nach jeder Szene"),
		Card.new(&"rate", "Rapid Cut", "+1 Schuss pro Sekunde", 0, 0),
		Card.new(&"impact", "Wide Load", "+9 Radius bei Lawinenexplosionen", 0, 1),
		Card.new(&"reach", "Long Take", "+16 Reichweite für die Kette", 0, 2),
	]

static func shop() -> Array[Card]:
	var cards: Array[Card] = [
		Card.new(&"heal_now", "First Aid", "Heilt 3 LP", 6),
		Card.new(&"health", "Stunt Vest", "+1 max. LP und +1 LP", 9),
		Card.new(&"speed", "Running Shoes", "+8 Lauftempo", 8),
		Card.new(&"copies", "Double Exposure", "+1 reguläre Zeitkopie", 9, 0),
		Card.new(&"stability", "Time Stabilizer", "Überladen erzeugt weniger Instabilität", 8, 0),
		Card.new(&"paradox", "Paradox", "Zeitbruch schädigt Gegner stärker", 10, 0),
		Card.new(&"helmet", "Crash Helmet", "Fronttreffer und Explosionen kosten 1 LP weniger", 8, 1),
		Card.new(&"impact", "Demolition Derby", "+9 Radius bei Lawinenexplosionen", 9, 1),
		Card.new(&"metal", "Heavy Metal", "Jede Lawine erhält einen zusätzlichen Abpraller", 10, 1),
		Card.new(&"reach", "Reinforced Chain", "+16 Reichweite für die Kette", 8, 2),
		Card.new(&"edge", "On the Edge", "Früher mehr Zugschaden und stärkerer Rückschlag", 10, 2),
		Card.new(&"stability", "Shock Absorber", "Spannung steigt langsamer", 8, 2),
	]

	cards.append_array(specials())
	return cards

static func specials() -> Array[Card]:
	return [
		Card.new(&"butterfly", "Butterfly Effect", "Beim Zeitbruch explodieren zerstörte Kopien.", 6, 0),
		Card.new(&"deja_vu", "Déjà Vu", "Schießende Kopien hinterlassen kurzlebige Nachbilder.", 6, 0),
		Card.new(&"broken_timeline", "Broken Timeline", "Der Zeitbruch trifft härter und jagt dir länger nach.", 7, 0),
		Card.new(&"critical_mass", "Critical Mass", "Ab 15 Gegnern bekommt die Lawine einen Sog.", 6, 1),
		Card.new(&"bowling_alley", "Bowling Alley", "An der Wand teilt sich die Lawine einmal in zwei.", 6, 1),
		Card.new(&"human_cannonball", "Human Cannonball", "Space / X an Flanke oder Heck katapultiert dich weg.", 7, 1),
		Card.new(&"spiderweb", "Spiderweb", "Die gelöste Leine bleibt kurz als klebrige Falle.", 6, 2),
		Card.new(&"puppeteer", "Puppeteer", "Gefangene oder im Netz haftende Gegner kämpfen kurz für dich.", 6, 2),
		Card.new(&"double_trouble", "Double Trouble", "Eine kleine zweite Kugel trifft auch bei gespannter Leine.", 7, 2),
	]

static func films() -> Array[Card]:
	return [
		Card.new(&"canyon", "Dead Man’s Canyon", "Warnlinien kündigen horizontale Salven an.", 0, -1,
			"Querschläger vom nächsten Rand am Schauplatz jedes dritten Kills."),
		Card.new(&"gravity", "Beyond Gravity", "Violette Felder ziehen dich zur Mitte.", 0, -1,
			"Gegner nahe deiner Figur werden leicht herangezogen."),
		Card.new(&"midnight", "Midnight Massacre", "Manche Gegner kehren als Wiedergänger zurück.", 0, -1,
			"Jeder vierte Kill ruft einen kurzlebigen Verbündeten."),
		Card.new(&"frozen", "Frozen Hell", "Eisböden bremsen dein Lauftempo.", 0, -1,
			"Dein vereister Laufweg bremst Verfolger."),
		Card.new(&"action", "Action Overload", "Rote Fässer explodieren nach kurzer Warnung.", 0, -1,
			"Jeder fünfte Kill löst eine Explosion aus."),
		Card.new(&"pinball", "Pinball Panic", "Kugeln flippern durch die Arena.", 0, -1,
			"Alle vier Sekunden schießt ein Flipperball für dich."),
		Card.new(&"blackout", "Blackout Run", "Markierte Felder entladen sich im Dunkeln.", 0, -1,
			"Alle sechs Sekunden schützt dich ein kurzer Stromschild."),
		Card.new(&"stampede", "Neon Stampede", "Randläufer stürmen auf markierten Bahnen.", 0, -1,
			"Bei hohem Lauftempo stößt du Gegner im Kontakt weg."),
		Card.new(&"crosswind", "Crosswind", "Gegenwind bremst dich in der markierten Hälfte.", 0, -1,
			"Beim Richtungswechsel erreichst du leichter dein Lauftempo."),
		Card.new(&"hot_set", "Hot Set", "Kleine Brandfelder zünden paarweise nach Warnung.", 0, -1,
			"Jeder achte Kill stößt nahe Gegner mit einer Hitzewelle weg."),
		Card.new(&"strobe", "Strobe City", "Ein Stromkreis warnt und entlädt sich vor dir.", 0, -1,
			"Jede eingesammelte EP-Kugel gibt kurz Kontaktschutz."),
		Card.new(&"backlot", "Backlot Brawl", "Warnkreise markieren den Auftritt von Statisten.", 0, -1,
			"Jede neue Szene beginnt mit vier Sekunden Schutzschild."),
	]
