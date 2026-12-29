# Rewind Riot

Rewind Riot ist ein lokaler Einzelspieler-Prototyp für einen 2D-Arena-Shooter. Echo, Knox und Jinx haben je fünf Varianten. Sie teilen dieselbe Arena, dieselben Gegnerregeln und denselben Startseed.

## Start

Unter Linux im Projektordner `./run-local` ausführen. Der Starter verwendet das lokal bereitgestellte Godot 4.8 Standard. In einem frischen Checkout kann `REWIND_GODOT` auf eine [offizielle portable Godot-4.8-Binärdatei](https://godotengine.org/download/archive/4.8-stable/) zeigen. Alternativ lässt sich `project.godot` im Godot-Manager öffnen und mit F6 für die Arena-Szene oder F5 für das Projekt starten.

Die Arena beginnt sofort mit **B · Originalspur**. Nach 1,5 Sekunden erscheint die erste Kopie. Rot markiert Nahkämpfer, orange Dreiecke markieren Fernkämpfer. Blaue Kristalle geben beim Einsammeln je einen EP. Grüne und türkise Striche sind eigene Schüsse beziehungsweise Echo-Schüsse, orange Quadrate gegnerische Schüsse.

| Aktion | Tastatur / Maus | Gamepad |
| --- | --- | --- |
| Bewegen | WASD | Linker Stick |
| Manuell zielen | Linke Maustaste im Spielfeld halten | Rechter Stick |
| Automatisch zielen | Maustaste loslassen | Rechten Stick loslassen |
| Fähigkeit | Leertaste | X |
| Wieder mit demselben Seed starten | R | Start |
| Labor öffnen | F1 | Back |
| Figur wechseln | F2 Echo, F3 Knox, F4 Jinx oder Labor | Im Labor LB/RB |
| Variante wechseln | 1–5 oder Labor | Im Labor Steuerkreuz links/rechts |

## Figuren und Varianten vergleichen

F2–F4 starten einen neuen Lauf mit gleichem Seed und den aktuellen Laborwerten. Das Labor bleibt bei der Figurenauswahl pausiert. Das Spiel merkt sich die gewählte Variante je Figur. 1–5 wechseln die Variante sofort und löschen ihren Spezialzustand. Beim Eingeben eines Laborwerts gehören die Ziffern dem Eingabefeld.

### Echo

Im Labor pausiert die Arena. Wähle eine Variante und drücke **Neu starten**, um dieselbe Welle mit demselben Seed und denselben Parametern zu wiederholen. Laufe zum Beispiel parallel zum oberen Rand und ziele erst quer zur Laufrichtung, dann auf die näheren Gegner. Wiederhole die Eingaben in A, B und C. Beobachte, ob die spätere Kopie dort schießt, wo du sie haben wolltest.

| Variante | Verhalten |
| --- | --- |
| A · Solo | Echo kämpft allein. |
| B · Originalspur | Jede Kopie läuft verzögert dieselbe Route und wiederholt reale Schüsse in Originalrichtung. |
| C · Neue Ziele | Die Kopie übernimmt Route und Schusszeitpunkte. Sie zielt vom damaligen Schussort auf den aktuell nächsten Gegner. Ohne Ziel entfällt der Schuss. |
| D · Rückblick | Leertaste/X spielt die letzten Sekunden bis zur eingestellten Verzögerung ab. Der erste Echo startet sofort, weitere folgen im eingestellten Abstand. |
| E · Handaufnahme | Leertaste/X startet die Aufnahme. Erneut drücken spielt sie ab. Nach vier Sekunden startet die Wiedergabe automatisch. |

Ein Variantenwechsel löscht den Echo-Verlauf und bestehende türkisfarbene Schüsse. Die übrigen Laborwerte gelten ab dem Neustart. **Basis-LP**, **Startwelle** und **Seed** beziehen sich auf den nächsten Lauf. Beim Tod startet R/Start unmittelbar erneut.

### Knox

Knox beschleunigt und bremst träge. Er erreicht 90 % des eingestellten Lauftempos und hat zwei LP zusätzlich. Tatsächlich zurückgelegte Strecke lädt die Angriffe auf. Knox kämpft in allen Varianten schussfrei. Erfolgreiche Angriffe geben kurz Schutz. Weiße Treffer, goldene Ringe und weggeschleuderte Gegner zeigen die Wirkung.

| Variante | Verhalten |
| --- | --- |
| A · Ram | Ab 32 % Ladung mit Tempo frontal in Gegner laufen. Mit genug Anlauf trifft ein Lauf mehrere Gegner. |
| B · Breakthrough | Leertaste/X stößt durch die Gruppe. Mehr Ladung erhöht Länge und Schaden. Manuelles Ziel hat Vorrang, dann folgen Bewegung und Blickrichtung. |
| C · Domino | Ab 29 % Ladung im Lauf Gegner in weitere Gegner oder gegen eine Wand schleudern. |
| D · Hard Brake | Leertaste/X bremst sofort und löst eine Schockwelle aus. Mehr Anlauf erhöht Reichweite und Schaden. |
| E · Counter | Leertaste/X löst einen Nahbereichskonter aus. Anlauf und bis zu drei erlittene Treffer verstärken ihn. |

### Jinx

Jinx ist 24 % schneller als das eingestellte Lauftempo und startet mit zwei LP weniger, mindestens einem LP. Laufe knapp an einem lebenden Gegner vorbei. Ein Nahkämpfer gibt einen **Stoß**, ein Fernkämpfer einen **Fächer**. Autoziel lässt Beutekandidaten in Laufrichtung stehen. Manuelles Zielen übernimmt jederzeit die Kontrolle. Dunklere Gegner wurden in diesem Lauf bereits bestohlen. Ein Variantenwechsel leert die Beute, lässt bestohlene Gegner aber weiterhin markiert. Der Raubradius im Labor gilt beim nächsten Neustart.

| Variante | Verhalten |
| --- | --- |
| A · Taschendieb | Eine Beute speichern. Leertaste/X löst den Nahbereichsstoß oder den gezielten Schussfächer aus. |
| B · Doppelbeute | Bis zu zwei Beuten speichern und zusammen auslösen. Zwei gleiche Kräfte verstärken den Stoß oder verbreitern den Fächer. |
| C · Tarnform | Leertaste/X übernimmt für drei Sekunden die erbeutete Kampfform. Nahkampf macht schneller und stößt Gegner im Umkreis. Fernkampf gibt schnellere Fächerschüsse. |
| D · Tausch | Leertaste/X tauscht eine Beute gegen einen LP und 2,5 Sekunden doppelten Schussschaden. |
| E · Gruppenraub | Leertaste/X stiehlt im größeren Umkreis bis zu drei Kräfte pro Gegnertyp und setzt sie sofort ein. Nach einem erfolgreichen Raub folgt eine kurze Pause. |

Zum Vergleichen starte mit **Raubradius 23 px** und Seed **2590**. Laufe aktiv auf Gegner zu und weiche seitlich aus, sobald die Beute im HUD erscheint. Wechsle zwischen A und B, um denselben Weg mit einem und zwei Beuteplätzen zu versuchen.

## Prüfen und exportieren

```bash
./run-local --headless --script res://tests/arena-test.gd
./run-local --headless --script res://tests/knox-test.gd
./run-local --headless --script res://tests/jinx-test.gd
capture_directory="$(mktemp -d)"
./run-local --script res://tests/arena-visual-test.gd -- "$capture_directory"
./run-local --headless --script res://tests/arena-benchmark.gd
./run-local --script res://tests/arena-benchmark.gd
```

Der grafische Test braucht eine lokale Anzeige. Geprüfte Plattformen und Lastmessungen stehen im [Prüfprotokoll](docs/development.md). Die Exportvorgaben sind für Linux und Windows x86_64 ausgelegt. Mit den passenden Standard-Exportvorlagen im Godot-Datenpfad bauen sie Einzeldateien mit eingebetteten Spieldaten.

```bash
mkdir -p build/linux build/windows
./run-local --headless --export-release "Linux x86_64" build/linux/rewind-riot.x86_64
./run-local --headless --export-release "Windows x86_64" "build/windows/Rewind Riot.exe"
```
