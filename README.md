# Rewind Riot

Rewind Riot ist ein lokaler Einzelspieler-Prototyp für einen 2D-Arena-Shooter. Der Spieltest untersucht, ob sich eine bewusst gelaufene Route und die dazu abgegebenen Schüsse mit späteren Echo-Kopien taktisch nutzen lassen. Fünf Varianten teilen dieselbe Arena, dieselben Gegnerregeln und denselben Seed.

## Start

Unter Linux im Projektordner `/home/oeffe/Dokumente/ChatGPT/codex-koordination/projektordner/rewind-riot` einmal `./run-local` ausführen. Der Starter verwendet das lokal bereitgestellte Godot 4.8 Standard. In einem frischen Checkout kann `REWIND_GODOT` auf eine [offizielle portable Godot-4.8-Binärdatei](https://godotengine.org/download/archive/4.8-stable/) zeigen. Alternativ lässt sich `project.godot` im Godot-Manager öffnen und mit F6 für die Arena-Szene oder F5 für das Projekt starten.

Die Arena beginnt sofort mit **B · Originalspur**. Nach 1,5 Sekunden erscheint die erste Kopie. Rot markiert Nahkämpfer, orange Dreiecke markieren Fernkämpfer. Blaue Kristalle geben beim Einsammeln je einen EP. Grüne und türkise Striche sind eigene Schüsse beziehungsweise Echo-Schüsse, orange Quadrate gegnerische Schüsse.

| Aktion | Tastatur / Maus | Gamepad |
| --- | --- | --- |
| Bewegen | WASD | Linker Stick |
| Manuell zielen | Linke Maustaste im Spielfeld halten | Rechter Stick |
| Automatisch zielen | Maustaste loslassen | Rechten Stick loslassen |
| Aktion für D und E | Leertaste | X |
| Wieder mit demselben Seed starten | R | Start |
| Labor öffnen | F1 | Back |
| Variante wechseln | 1–5 oder Labor | Im Labor Steuerkreuz links/rechts |

## Echo vergleichen

Im Labor pausiert die Arena. Wähle eine Variante und drücke **Neu starten**, um dieselbe Welle mit demselben Seed und denselben Parametern zu wiederholen. Laufe zum Beispiel parallel zum oberen Rand und ziele erst quer zur Laufrichtung, dann auf die näheren Gegner. Wiederhole die Eingaben in A, B und C. Beobachte, ob die spätere Kopie dort schießt, wo du sie haben wolltest.

| Variante | Verhalten |
| --- | --- |
| A · Solo | Echo kämpft allein. |
| B · Originalspur | Jede Kopie läuft verzögert dieselbe Route und wiederholt reale Schüsse in Originalrichtung. |
| C · Neue Ziele | Die Kopie übernimmt Route und Schusszeitpunkte. Sie zielt vom damaligen Schussort auf den aktuell nächsten Gegner. Ohne Ziel entfällt der Schuss. |
| D · Rückblick | Leertaste/X spielt die letzten Sekunden bis zur eingestellten Verzögerung ab. Der erste Echo startet sofort, weitere folgen im eingestellten Abstand. |
| E · Handaufnahme | Leertaste/X startet die Aufnahme. Erneut drücken spielt sie ab. Nach vier Sekunden startet die Wiedergabe automatisch. |

Ein Variantenwechsel löscht den Echo-Verlauf und bestehende türkisfarbene Schüsse. Die übrigen Laborwerte gelten ab dem Neustart. **Start-LP**, **Startwelle** und **Seed** beziehen sich auf den nächsten Lauf. Beim Tod startet R/Start unmittelbar erneut.

## Prüfen und exportieren

```bash
./run-local --headless --script res://tests/arena-test.gd
mkdir -p build
./run-local --script res://tests/arena-visual-test.gd -- "$PWD/build"
./run-local --headless --script res://tests/arena-benchmark.gd
./run-local --script res://tests/arena-benchmark.gd
```

Der grafische Test braucht eine lokale Anzeige. Geprüfte Plattformen und Lastmessungen stehen im [Prüfprotokoll](docs/development.md). Die Exportvorgaben sind für Linux und Windows x86_64 ausgelegt. Mit den passenden Standard-Exportvorlagen im Godot-Datenpfad bauen sie Einzeldateien mit eingebetteten Spieldaten.

```bash
mkdir -p build/linux build/windows
./run-local --headless --export-release "Linux x86_64" build/linux/rewind-riot.x86_64
./run-local --headless --export-release "Windows x86_64" "build/windows/Rewind Riot.exe"
```
