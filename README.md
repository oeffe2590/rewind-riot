# Rewind Riot

Rewind Riot ist ein lokaler Einzelspieler-Prototyp für ein 2D-Arena-Kampfspiel. Der Director’s Cut v0.5 führt Echo, Knox oder Roxy durch fünf Wellen à 30 Sekunden. Zwischen den Wellen wechselst du den Film, kaufst Ausrüstung und wählst bei genügend EP ein Level-Up.

## Director’s Cut starten

Unter Linux im Projektordner `./run-local` ausführen. Alternativ den passenden x86_64-Export öffnen. Der Starter verwendet Godot 4.8 Standard. In einem frischen Checkout kann `REWIND_GODOT` auf die [offizielle portable Godot-4.8-Binärdatei](https://godotengine.org/download/archive/4.8-stable/) zeigen. Im Godot-Editor startet F5 den Director’s Cut.

Wähle die Figur und einen der drei Startfilme. Ohne Seed startet ein neuer Zufallslauf. Eine Zahl aus bis zu neun Ziffern wiederholt den Ausgangszufall für dieselbe Figur und dieselben Entscheidungen. Jede Filmkarte nennt die Gefahr für die nächste Szene und den Stunt, der bis zum Run-Ende bleibt.

| Aktion | Tastatur / Maus | Gamepad |
| --- | --- | --- |
| Bewegen | WASD | Linker Stick |
| Echo vorübergehend manuell zielen | Linke Maustaste im Spielfeld halten | Rechter Stick |
| Echo überladen / Roxys Kette verankern | Leertaste | X |
| Menü bedienen | Maus oder Pfeiltasten und Enter | Steuerkreuz und A |
| Labor von der Besetzung aus öffnen | F1 | Back |
| Pause / Fortsetzen | Esc oder R | Start |

- **Echo – Time Fracture.** Überladen liefert zusätzliche Zeitkopien. An der roten Spur Schaden austeilen und quer zu ihr ausweichen.
- **Knox – Controlled Chaos.** Mit Anlauf sammeln und scharf abbiegen. An die Flanke zum Umlenken, von hinten zum Beschleunigen. Die rote Front stößt Knox zurück. Zusammenstoßende Lawinen explodieren.
- **Roxy – Breaking Point.** Die Fähigkeit halten, um die Kugel zu verankern. Unter hohem Zug loslassen, um den Angriff zu verstärken. Bei voller Spannung schießt die Kugel über Roxy hinaus.

Kills zahlen Credits aus. Blaue Kristalle liefern EP, wenn die Figur nah genug vorbeiläuft. Der CUT stoppt den Kampf. Ab dem ersten CUT zeigt der Shop den Kontostand, die aktuellen Preise und den Preis des nächsten Neuwürfelns. Du kannst direkt zur Filmwahl weitergehen. Nach Welle 5 zeigt der Abspann den Run und seinen Seed.

### Schauplätze und Gegnerdruck

Die erste überlebte Welle gibt fünf EP und öffnet die erste Levelwahl. Jede gewählte Levelkarte kombiniert ein dauerhaftes Upgrade mit einem Schauplatz für die nächste Welle. Mehrere gewählte Schauplätze teilen deren 30 Sekunden untereinander auf. Name und Vorteil stehen beim jeweiligen Aufbau unten in der Arena. Die Filmkarte bestimmt weiterhin die Gefahr für die gesamte Welle plus einen dauerhaften Stunt.

Der reguläre Spawnabstand sinkt von 86 auf 74, 63, 53 und 39 Simulationsschritte. Derselbe Gegnertyp wird pro Welle schneller und erhält ab Welle 3 sowie ab Welle 5 je einen zusätzlichen LP. Der rote Rautenläufer zeigt seinen Anlauf an. Der orange Ringläufer bewegt sich seitlich um die Figur und schießt.

### Elitegegner

Zwei Eliten erscheinen ab Welle 2 an angekündigten Eingängen. Seed, Welle, Zeitpunkt und Eingang bestimmen die Begegnungen. **Bulldozer** markiert seine gerade Anlaufspur. **Sweeper** markiert den Fächer vor seiner Salve. Die erste mögliche Begegnung hat 9 LP für Echo und 6 LP für Knox und Roxy, dazu je 1 LP pro späterer Welle. Normale Angriffe, Lawinen und die eingezogene Kette können beide Eliten bezwingen. Nach dem Lösen bleibt eine überlebende Elite kurz fangsicher und bekommt Abstand. Der Sieg bringt 3 Credits und 2 EP. Eine noch lebende Elite verschwindet beim CUT.

### Preise in der Videothek

Je vier Kills bringen einen Credit. Abgeschlossene Szenen bringen vor dem nächsten Shop zusätzlich `Welle + 5` Credits. Der Levelbonus **Box Office** erhöht den Erlös jeder Vierergruppe.

- Waren kosten `ceil(Basispreis × (1 + 0,25 × (Welle − 1))) + Käufe + Neuwürfe`.
- Neuwürfeln kostet `4 + 2 × (Welle − 1) + Käufe + 2 × Neuwürfe` und wird nur angeboten, wenn eine neue nutzbare Karte im Pool liegt.
- Die Zähler gelten für erfolgreiche Aktionen im gesamten Run. First Aid und steigerbare Waren können nach einem CUT wieder in der Auslage erscheinen. Gekaufte Karten lassen sich in derselben Auslage nicht erneut abrechnen. Levelwahl und Filmwahl kosten keine Credits.

## Figuren und Varianten im Labor vergleichen

F1 auf der Besetzung öffnet das separate v0.4-Variantenlabor. F5 oder der Button am unteren Rand wechselt aus dem Labor zur Besetzung.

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
./run-local --headless --script res://tests/director-run-test.gd
./run-local --headless --script res://tests/director-risk-test.gd
./run-local --headless --script res://tests/director-film-test.gd
./run-local --headless --script res://tests/director-shop-test.gd
./run-local --headless --script res://tests/director-set-test.gd
./run-local --headless --script res://tests/director-playthrough-test.gd
./run-local --headless --script res://tests/director-elite-test.gd
capture_directory="$(mktemp -d)"
./run-local --script res://tests/arena-visual-test.gd -- "$capture_directory"
./run-local --script res://tests/director-visual-test.gd -- "$capture_directory"
./run-local --headless --script res://tests/arena-benchmark.gd
./run-local --script res://tests/arena-benchmark.gd
```

Der grafische Test braucht eine lokale Anzeige. Geprüfte Plattformen und Lastmessungen stehen im [Prüfprotokoll](docs/development.md). Die Exportvorgaben sind für Linux und Windows x86_64 ausgelegt. Mit den passenden Standard-Exportvorlagen im Godot-Datenpfad bauen sie Einzeldateien mit eingebetteten Spieldaten.

```bash
mkdir -p build/linux build/windows
./run-local --headless --export-release "Linux x86_64" build/linux/rewind-riot.x86_64
./run-local --headless --export-release "Windows x86_64" "build/windows/Rewind Riot.exe"
```
