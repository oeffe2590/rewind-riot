extends RefCounted

enum Kind { ECHO, KNOX, JINX }

const NAMES: Array[String] = ["Echo", "Knox", "Jinx"]
const COLORS: Array[Color] = [Color("#66e5d6"), Color("#ffcf72"), Color("#ed9af8")]
const LABELS: Array[Array] = [
	["A · Solo", "B · Originalspur", "C · Neue Ziele", "D · Rückblick", "E · Handaufnahme"],
	["A · Anlauf", "B · Kanonenkugel", "C · Domino", "D · Vollbremsung", "E · Konter"],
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
		"Anlaufen und Gegner bei 45 % Ladung automatisch rammen.",
		"Ab 30 %: Leertaste / X bricht in Ziel- oder Laufrichtung durch.",
		"Ab 35 %: Gegner rammen und in weitere Gegner schleudern.",
		"Ab 30 %: Leertaste / X bremst und löst eine Schockwelle aus.",
		"Treffer speichern. Leertaste / X kontert im Nahbereich."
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
