# Rewind Riot

Rewind Riot ist ein lokaler Einzelspieler-Prototyp für ein 2D-Arena-Kampfspiel. In der Testfassung v0.4 spielt Echo mit Zeit, Knox mit Impuls und Roxy mit Raum. Sie teilen dieselbe Arena, dieselben Gegnerregeln und denselben Startseed.

## Start

Unter Linux im Projektordner `./run-local` ausführen. Der Starter verwendet das lokal bereitgestellte Godot 4.8 Standard. In einem frischen Checkout kann `REWIND_GODOT` auf eine [offizielle portable Godot-4.8-Binärdatei](https://godotengine.org/download/archive/4.8-stable/) zeigen. Alternativ lässt sich `project.godot` im Godot-Manager öffnen und mit F6 für die Arena-Szene oder F5 für das Projekt starten.

Die Arena startet mit **Echo · Originalspur**. **F3** startet Knox mit **Pile-Up**, **F4** Roxy mit **Clothesline**. Nach 1,5 Sekunden erscheint die erste Kopie. Rot markiert Nahkämpfer, orange Dreiecke markieren Fernkämpfer. Blaue Kristalle geben beim Einsammeln je einen EP. Grüne und türkise Striche sind eigene Schüsse beziehungsweise Echo-Schüsse, orange Quadrate gegnerische Schüsse.

| Aktion | Tastatur / Maus | Gamepad |
| --- | --- | --- |
| Bewegen | WASD | Linker Stick |
| Manuell zielen (Echo, Knox B, Roxy C) | Linke Maustaste im Spielfeld halten | Rechter Stick |
| Automatisch zielen (Echo) | Maustaste loslassen | Rechten Stick loslassen |
| Fähigkeit | Leertaste | X |
| Wieder mit demselben Seed starten | R | Start |
| Labor öffnen | F1 | Back |
| Figur wechseln | F2 Echo, F3 Knox, F4 Roxy oder Labor | Im Labor LB/RB |
| Variante wechseln | 1–5 für Echo, 1–6 für Knox und Roxy oder Labor | Im Labor Steuerkreuz links/rechts |

## Figuren und Varianten vergleichen

F3 und F4 starten die neuen Varianten direkt mit demselben Seed und den aktuellen Laborwerten. F2 kehrt zur gewählten Echo-Variante zurück. Das Labor bleibt bei der Figurenauswahl pausiert und merkt sich die zuletzt ausgewählte Variante jeder Figur. 1–5 öffnen die Vergleichsvarianten, 6 wählt Pile-Up oder Clothesline. Ein Variantenwechsel setzt den Spezialzustand zurück. Beim Eingeben eines Laborwerts gehören die Ziffern dem Eingabefeld.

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

Drücke **F3**, laufe frontal durch die ersten Gegner und biege scharf ab. Die gesammelte Gruppe rollt in der bisherigen Richtung weiter und nimmt weitere Gegner mit. Laufe nebenher und von der Seite hinein, um sie auch mehrfach umzulenken. Beim Wandaufprall räumt sie die gesammelten Gegner und nahe Ziele ab. Pile-Up braucht nur Bewegung.

Knox beschleunigt und bremst träge. Er erreicht 90 % des eingestellten Lauftempos und hat zwei LP zusätzlich. Tatsächlich zurückgelegte Strecke lädt die Angriffe auf. Knox kämpft in allen Varianten schussfrei. Erfolgreiche Angriffe geben kurz Schutz. Weiße Treffer, goldene Ringe und weggeschleuderte Gegner zeigen die Wirkung.

| Variante | Verhalten |
| --- | --- |
| A · Ram | Ab 32 % Ladung mit Tempo frontal in Gegner laufen. Mit genug Anlauf trifft ein Lauf mehrere Gegner. |
| B · Breakthrough | Leertaste/X stößt durch die Gruppe. Mehr Ladung erhöht Länge und Schaden. Der Durchbruch endet an der Wand. Manuelles Ziel hat Vorrang, dann folgen Bewegung und Blickrichtung. |
| C · Domino | Ab 29 % Ladung im Lauf Gegner in weitere Gegner oder gegen eine Wand schleudern. Geschleuderte Fernkämpfer feuern im Flug nicht. |
| D · Hard Brake | Leertaste/X bremst sofort und löst eine Schockwelle aus. Mehr Anlauf erhöht Reichweite und Schaden. |
| E · Counter | Leertaste/X löst einen Nahbereichskonter aus. Anlauf und bis zu drei erlittene Treffer verstärken Angriff und Schutz. Der Grundkonter schützt nur kurz, danach folgt eine Erholzeit. |
| F · Pile-Up | Ab 26 % Ladung sammelt Knox frontal laufend Gegner. Ein Haken oder Anhalten löst die Lawine. Seitlicher Anlauf lenkt sie um. |

### Roxy · The Wrecking Queen

Drücke **F4**. Halte **Leertaste/X**, um die Kugel am Boden zu verankern. Laufe weiter und fege mit der Leine durch die Gegner. Die helle, gespannte Kette und die Anzeige im HUD zeigen das Reichweitenlimit. Lass die Taste los. Die Kugel zieht entlang der Leine zu Roxy und räumt die gefangenen Gegner ab. Danach schwingt sie wieder frei.

Die violette Abrisskugel an der Kette folgt Roxys Bewegungen mit Trägheit. Laufe an Gegnern vorbei und ändere die Richtung, um die Kugel in sie hineinzuschwingen. Eine ruhende Kugel verursacht keinen Schaden. Die Kettenvarianten brauchen keine Schüsse und keine Maus.

| Variante | Verhalten |
| --- | --- |
| A · Pendulum | Die Kugel schwingt frei und reagiert auf Starts, Stopps und Richtungswechsel. |
| B · Tornado | Strecke baut Drehzahl auf. Bei Stillstand fällt sie wieder ab. |
| C · Slingshot | Durch Laufen auf mindestens 25 % laden. Leertaste/X schleudert die Kugel in Ziel- oder Laufrichtung. Erneut drücken holt sie vorzeitig zurück. An der Wand oder bei maximaler Reichweite kehrt sie selbst zurück. |
| D · Twin Trouble | Bewegung treibt zwei gegenläufige Kugeln an. |
| E · Chain Reaction | Treffer verlängern die Kette und steigern die Wucht bis zu fünf Stufen. Nach einer Trefferpause fällt die Serie stufenweise ab. |
| F · Clothesline | Halten verankert die Kugel, Loslassen zieht sie ein. Bis zu 24 Gegner lassen sich sammeln und beim Einziehen abräumen. |

Die [Designregel und Prüffragen](docs/combat-design.md) erklären, welche Rolle Bewegung bei den drei Figuren übernimmt.

## Prüfen und exportieren

```bash
./run-local --headless --script res://tests/arena-test.gd
./run-local --headless --script res://tests/knox-test.gd
./run-local --headless --script res://tests/roxy-test.gd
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
