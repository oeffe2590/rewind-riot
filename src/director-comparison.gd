extends RefCounted

const State = preload("res://src/director-state.gd")

const LABELS: Dictionary[StringName, String] = {
	&"health": "Leben", &"speed": "Lauftempo", &"dodge": "Ausweichen", &"heal": "CUT-Heilung",
	&"magnet": "EP-Sammelradius", &"guard": "Zusatzschutz pro Treffer", &"cash": "Credits je Killgruppe",
	&"shot": "Originalschuss", &"rate": "Schüsse/s", &"copies": "Reguläre Kopien",
	&"afterimage": "Nachbildschuss", &"fracture": "Zeitbruchschaden",
	&"impact_damage": "Lawinen-Wuchtbonus", &"impact": "Zusatzradius Explosion",
	&"metal": "Zusätzliche Abpraller", &"helmet": "LP-Schutz vor Eigenrisiko",
	&"ball_damage": "Kugel-Schadensbonus", &"reach": "Kettenreichweite",
	&"snap": "Rückschlag (Gegner)", &"surge_threshold": "Schwelle für Zugschaden",
}

static func label(key: StringName) -> String:
	if String(key).begins_with("copy_"):
		return "Kopie %d" % (String(key).trim_prefix("copy_").to_int() + 1)
	return LABELS[key]

static func value(key: StringName, values: Dictionary[StringName, float]) -> String:
	if not values.has(key):
		return "–"
	var amount: float = values[key]
	match key:
		&"health": return "%d/%d LP" % [amount, values[&"max_health"]]
		&"shot", &"afterimage": return _shot_value(amount)
		&"dodge", &"surge_threshold": return "%d %%" % roundi(amount)
		&"fracture", &"heal", &"snap": return "%d LP" % amount
		&"impact_damage", &"ball_damage", &"helmet": return "+%d LP" % amount
		&"metal", &"impact": return "+%d" % amount
		&"guard": return "+%d Schritte" % amount
		&"speed":
			return (("%.1f" % amount).replace(".", ",") if not is_equal_approx(amount, roundf(amount)) else "%d" % amount)
	if String(key).begins_with("copy_"):
		return _shot_value(amount)
	return "%d" % amount

static func direction(key: StringName, preview: State.OfferPreview) -> int:
	var before: float = preview.before.get(key, 0.0)
	var after: float = preview.after.get(key, 0.0)
	if key == &"health" and is_equal_approx(after, before):
		return signi(int(preview.after[&"max_health"] - preview.before[&"max_health"]))
	if is_equal_approx(before, after):
		return 0
	return 1 if after > before else -1

static func is_improvement(key: StringName, change: int) -> bool:
	return change < 0 if key == &"surge_threshold" else change > 0

static func detail(preview: State.OfferPreview, fighter: int) -> String:
	var card: State.Catalog.Card = preview.card
	match card.id:
		&"dodge":
			return "Gegen reguläre Treffer. Obergrenze %d %%. Eigene Spezialgefahren umgehen Ausweichen." % State.Run.MAX_DODGE_PERCENT
		&"heal_now":
			return "Sofortheilung bis zum LP-Maximum. First Aid wird direkt verbraucht."
		&"second_wind":
			return "Bei späteren CUTs mehr Heilung. Das niedrigere Lauftempo gilt ab sofort."
		&"reckless", &"damage":
			var effect: String = ""
			match fighter:
				State.Fighter.Kind.ECHO: effect = "Schaden je Treffer."
				State.Fighter.Kind.KNOX: effect = "Bis +%d LP Lawinenschaden. Aufprall mit Schwung und Gefangenen gibt kurz Schutz." % State.Run.MAX_KNOX_IMPACT_BONUS
				State.Fighter.Kind.ROXY: effect = "Verstärkt Kugeln, Ketten-Zugschaden und Rückschlag. Gefangene Standardgegner werden beim Einziehen abgeräumt."
			if card.id == &"reckless":
				effect += " Dauerhaft −%d maximale LP." % State.Run.reckless_health_cost(fighter)
			return effect
		&"edge": return "Zugschaden löst bei geringerer Spannung aus. Die ausschlagende Kugel trifft Gegner härter."
		&"paradox": return "Gegner auf der roten Spur nehmen mehr Schaden. Eigene Treffer kosten weiter 2 LP."
		&"stability":
			if fighter == State.Fighter.Kind.ECHO:
				return "Beim Überladen baut Echo weniger Instabilität auf. Das verzögert den Zeitbruch."
			return "Die Spannung der verankerten Kette steigt langsamer. Das verzögert den Rückschlag."
		&"copies": return "Eine zusätzliche reguläre Kopie wiederholt Echos Schüsse mit der nächsten Schadensstufe."
		&"health", &"speed", &"rate", &"impact", &"reach", &"magnet", &"guard", &"heal":
			return ""
		&"cash": return "+1 Credit je %d Kills." % State.Run.kills_per_pay(fighter)
	return card.description

static func synergies(key: StringName, ranks: Dictionary[StringName, int], run: State.Run) -> PackedStringArray:
	var lines: PackedStringArray = []
	if _pair(key, &"second_wind", &"heal", ranks):
		lines.append("Second Wind + Intermission: Beide erhöhen die Heilung am CUT. Geheilt wird bis zum LP-Maximum.")
	if key in [&"", &"magnet"] and ranks.get(&"magnet", 0) > 0 and run.has_stunt(&"strobe"):
		lines.append("Strobe City: Auch aus größerer Entfernung eingesammelte EP-Kugeln lösen kurzen Kontaktschutz aus.")
	if run.fighter == State.Fighter.Kind.ECHO:
		if _pair(key, &"butterfly", &"deja_vu", ranks):
			lines.append("Butterfly Effect + Déjà Vu: Beim Zeitbruch explodieren auch die noch vorhandenen Nachbilder.")
		if _pair(key, &"butterfly", &"copies", ranks):
			lines.append("Butterfly Effect + Double Exposure: Auch die zusätzliche Kopie kann beim Zeitbruch explodieren.")
		if _pair(key, &"paradox", &"broken_timeline", ranks):
			lines.append("Paradox + Broken Timeline: Der höhere Zeitbruchschaden gilt auch auf der verlängerten Verfolgungsspur.")
		if _pair(key, &"damage", &"rate", ranks) or (key == &"reckless" and ranks.get(&"rate", 0) > 0):
			lines.append("Rapid Cut: Die höhere Schussrate trägt den verstärkten Schussschaden. Kopien wiederholen abgegebene Schüsse.")
	elif run.fighter == State.Fighter.Kind.KNOX:
		if _pair(key, &"critical_mass", &"bowling_alley", ranks):
			lines.append("Critical Mass + Bowling Alley: Teilt sich eine Lawine mit aktivem Sog, erben beide Teilgruppen ihn kurz.")
		if key in [&"", &"critical_mass", &"bowling_alley"] and ranks.get(&"critical_mass", 0) > 0 and run.has_stunt(&"gravity"):
			var detail_text: String = "Beyond Gravity + Critical Mass: Der Sog reicht weiter und dauert länger."
			if ranks.get(&"bowling_alley", 0) > 0:
				detail_text += " Teilgruppen mit Sog erhalten einen Abpraller."
			lines.append(detail_text)
		if _pair(key, &"impact", &"bowling_alley", ranks):
			lines.append("Bowling Alley: Auch beide Teilgruppen explodieren mit größerem Radius.")
		if _pair(key, &"damage", &"bowling_alley", ranks) or (key == &"reckless" and ranks.get(&"bowling_alley", 0) > 0):
			lines.append("Bowling Alley: Der Wuchtbonus greift auch bei Explosionen der Teilgruppen.")
	elif run.fighter == State.Fighter.Kind.ROXY:
		if _pair(key, &"spiderweb", &"puppeteer", ranks):
			lines.append("Spiderweb + Puppeteer: Im Netz haftende Gegner können ebenfalls vorübergehend für dich kämpfen.")
		if _pair(key, &"reach", &"spiderweb", ranks):
			lines.append("Spiderweb: Mit der längeren Leine kannst du beim Loslassen ein längeres Netz spannen.")
		if _pair(key, &"damage", &"double_trouble", ranks) or (key == &"reckless" and ranks.get(&"double_trouble", 0) > 0):
			lines.append("Double Trouble: Auch die kleine Kugel erhält den Kugel-Schadensbonus.")
		if _pair(key, &"damage", &"puppeteer", ranks) or (key == &"reckless" and ranks.get(&"puppeteer", 0) > 0):
			lines.append("Puppeteer: Der Schadensbonus verstärkt auch die Schläge deiner angeworbenen Gegner.")
	return lines

static func _pair(key: StringName, left: StringName, right: StringName, ranks: Dictionary[StringName, int]) -> bool:
	return key in [&"", left, right] and ranks.get(left, 0) > 0 and ranks.get(right, 0) > 0

static func _shot_value(units: float) -> String:
	return ("%.2f" % (units / State.DAMAGE_UNITS_PER_HP)).replace(".", ",") + " LP"
