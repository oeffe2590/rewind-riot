extends RefCounted

enum Kind { ECHO, KNOX, JINX }

const NAMES: Array[String] = ["Echo", "Knox", "Jinx"]
const COLORS: Array[Color] = [Color("#66e5d6"), Color("#ffcf72"), Color("#ed9af8")]
const LABELS: Array[Array] = [
	["A · Solo", "B · Originalspur", "C · Neue Ziele", "D · Rückblick", "E · Handaufnahme"],
	["A · Ram", "B · Breakthrough", "C · Domino", "D · Hard Brake", "E · Counter"],
	["A · Taschendieb", "B · Doppelbeute", "C · Tarnform", "D · Tausch", "E · Gruppenraub"]
]
const HINTS: Array[Array] = [
	[
		"Nur Echo ist aktiv. Referenz für den Vergleich.",
		"Kopien wiederholen Route und Schüsse in Originalrichtung.",
		"Kopien zielen bei jedem aufgezeichneten Schuss neu.",
		"Leertaste / X spielt die letzten Sekunden der Route ab.",
		"Leertaste / X startet und beendet die Aufnahme."
	],
	[
		"Anlaufen und ab 32 % Ladung durch die Gegner rammen.",
		"Leertaste / X bricht durch die Gruppe. Anlauf erhöht die Wucht.",
		"Ab 29 %: Gegner in andere Gegner oder gegen Wände rammen.",
		"Leertaste / X bremst. Mehr Anlauf ergibt eine größere Schockwelle.",
		"Leertaste / X kontert. Anlauf und eingesteckte Treffer geben mehr Wucht."
	],
	[
		"Knapp vorbeilaufen und die Beute mit Leertaste / X einsetzen.",
		"Zwei Kräfte sammeln und mit Leertaste / X gemeinsam zünden.",
		"Leertaste / X übernimmt kurz die gestohlene Kampfform.",
		"Leertaste / X tauscht die Beute gegen 1 LP und stärkere Schüsse.",
		"Leertaste / X raubt Gegner in der Nähe aus und zündet die Beute."
	]
]

static func label(kind: Kind, variant: int) -> String:
	return LABELS[kind][variant]

static func hint(kind: Kind, variant: int) -> String:
	return HINTS[kind][variant]
