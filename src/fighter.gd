extends RefCounted

enum Kind { ECHO, KNOX, ROXY }

const NAMES: Array[String] = ["Echo", "Knox", "Roxy"]
const COLORS: Array[Color] = [Color("#66e5d6"), Color("#ffcf72"), Color("#ed9af8")]
const LABELS: Array[Array] = [
	["A · Solo", "B · Originalspur", "C · Neue Ziele", "D · Rückblick", "E · Handaufnahme"],
	["A · Ram", "B · Breakthrough", "C · Domino", "D · Hard Brake", "E · Counter", "F · Pile-Up"],
	["A · Pendulum", "B · Tornado", "C · Slingshot", "D · Twin Trouble", "E · Chain Reaction", "F · Clothesline"]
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
		"Leertaste / X kontert. Anlauf und eingesteckte Treffer geben mehr Wucht.",
		"Anlaufen, Gegner sammeln und scharf abbiegen. Seitlich hineinlaufen lenkt die Lawine um."
	],
	[
		"Richtung wechseln und die Kugel frei nachschwingen lassen.",
		"In Bewegung bleiben: Die Kugel dreht immer schneller.",
		"Laufen lädt. Leertaste / X schleudert die Kugel und holt sie zurück.",
		"Laufen treibt zwei gegenläufige Kugeln an.",
		"Treffer verlängern die Kette und machen die Kugel wuchtiger.",
		"Leertaste / X halten: Kugel verankern. Mit der Kette fangen, dann loslassen."
	]
]

static func label(kind: Kind, variant: int) -> String:
	return LABELS[kind][variant]

static func hint(kind: Kind, variant: int) -> String:
	return HINTS[kind][variant]
