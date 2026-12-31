# Rewind Riot

Rewind Riot ist ein lokaler Einzelspieler-Prototyp für ein 2D-Arena-Kampfspiel. Der Director’s Cut v0.12 führt Echo, Knox, Roxy oder die freischaltbare Vera durch zehn Wellen à 30 Sekunden. Zwischen den Wellen wechselst du den Film, kaufst Ausrüstung und wählst bei genügend EP ein Level-Up.

## Director’s Cut starten

Unter Linux im Projektordner `./run-local` ausführen. Alternativ den passenden x86_64-Export öffnen. Der Starter verwendet Godot 4.8 Standard. In einem frischen Checkout kann `REWIND_GODOT` auf die [offizielle portable Godot-4.8-Binärdatei](https://godotengine.org/download/archive/4.8-stable/) zeigen. Im Godot-Editor startet F5 den Director’s Cut.

Öffne **Spielen**, wähle eine Figur und danach **Kampagne wählen**. Starte mit **I · The Original** und wähle einen der drei Startfilme. Ein leeres Seed-Feld erzeugt einen Zufallsseed. Die folgenden Stufen werden nach Siegen mit verschiedenen Figuren auf der direkten Vorgängerstufe global frei. Das persönliche VHS-Regal zeigt nur deine tatsächlichen Abschlüsse für diese Figur. Der Director’s Cut spielt auf **Grand (864 × 432)**. Der 608 × 258 Welteinheiten große Ausschnitt folgt der Figur mit leichtem Vorlauf und hält an den Außenwänden. Das HUD bleibt am Bildschirmrand stehen.

**Ton** im Hauptmenü und in der Pause regelt Musik und Effekte getrennt. Beide Regler haben einen Stummschalter. Das Spiel speichert die Einstellungen lokal und verwendet sie auch im Variantenlabor. Im CUT läuft die Videothekenmusik. Beim nächsten Szenenstart setzt die Kampfmusik an derselben Stelle fort. Ab Welle 8 spielt das schnellere Finale-Thema. Die analoge Stuntfilm-Vertonung verbindet Gitarren, Bass, Schlagzeug und Bläser mit mechanischen Kamera-, Band- und Figuren-Foleys.

Randpfeile zeigen drohende Treffer aus dem Bereich außerhalb des Ausschnitts. Orange markiert angekündigte Angriffe, Rot bereits aktive Gefahren. Pro Rand wird die dringendste Gefahr angezeigt, insgesamt höchstens zwei.

**Replay · gleicher Seed** im Abspann wiederholt Figur, Stufe und Seed. **Neuer Run · neuer Seed** zieht einen frischen Seed für dieselbe Figur und Stufe. Bei der nächsten Figurenauswahl stehen die letzte Figur und der letzte Seed bereit. **Seed leeren** lässt die nächste Figurenauswahl einen Zufallsseed ziehen. Eine Eingabe mit bis zu neun Ziffern legt den Zufall für den nächsten Run fest.

Jede Filmkarte nennt die Gefahr für die nächste Welle und den Stunt für den Rest des Runs. Eine Premiere belegt einen von vier Filmplätzen. Eine Fortsetzung erhöht die eigene Reihe von I auf II oder von II auf III. Jede Stufe verstärkt den Stunt und die Gefahr für diese Welle. Die Filmwahl bietet bei freien Plätzen neue Reihen und verfügbare Fortsetzungen. Sind alle Plätze belegt, stehen nur Fortsetzungen der eigenen Reihen zur Wahl. Sind alle vier Reihen voll ausgebaut, spielt ein **Encore** eine weitere Szene mit Gefahr auf Stufe III. Die vier bisherigen Stunts behalten ihre Stufen.

| Aktion | Tastatur / Maus | Gamepad |
| --- | --- | --- |
| Bewegen | WASD | Linker Stick |
| Echo vorübergehend manuell zielen | Linke Maustaste im Spielfeld halten | Rechter Stick |
| Echo überladen / Roxys Kette verankern / Knox mit Human Cannonball katapultieren | Leertaste | X |
| Menü bedienen | Maus oder Pfeiltasten und Enter | Steuerkreuz und A |
| Labor von der Besetzung aus öffnen | F1 | Back |
| Pause / Fortsetzen | Esc oder R | Start |

- **Echo – Time Fracture.** Überladen liefert zusätzliche Zeitkopien. An der roten Spur Schaden austeilen und quer zu ihr ausweichen.
- **Knox – Controlled Chaos.** Mit Anlauf sammeln und scharf abbiegen. **Kurve löst** erscheint, sobald Knox Gegner schiebt. **Rollend** zählt die bereits abgelösten Lawinen. An die Flanke zum Umlenken, von hinten zum Beschleunigen. Die rote Front stößt Knox zurück. Zusammenstoßende Lawinen explodieren.
- **Roxy – Breaking Point.** Die Fähigkeit halten, um die Kugel zu verankern. Wenn Leine und Anzeige grün werden, loslassen, um den Angriff zu verstärken. Ein rotes Dreieck an Roxy warnt vor einem drohenden Rückschlag. Die Markierung zeigt die aktuelle Zugschwelle. On the Edge senkt sie von 48 % auf 32 %. Bei voller Spannung schießt die Kugel über Roxy hinaus.

**Collection** zeigt Besetzung, Filme, Items und Gegner. Erobere neue Einträge durch Spielen der Filme, Käufe und besiegte Gegner. Favoriten lassen sich auf den jeweiligen Karten merken. **Erfolge** zeigt Bedingungen, Fortschritt und Belohnungen. Eine Mystery-VHS bleibt bis zur Enthüllung anonym. **Statistiken** zeigt Runs, Siege, Kills und die höchste erreichte Endless-Welle. Fortschritt wird auch bei Niederlage oder Abbruch im lokalen Benutzerprofil gespeichert.

**Final Cut** verlangt den Sieg über die Finale-Elite in W10 und das Überleben der Welle. Nach dem ersten VI-Sieg kannst du mit deinem Build ab W11 weiterspielen oder später **Endless Tape** von Beginn an mit Final-Cut-Druck starten.

Kills zahlen Credits aus. Blaue Kristalle liefern EP, wenn die Figur nah genug vorbeiläuft. Der CUT stoppt den Kampf. Bei einem Level-Up und in der Videothek stehen die Angebote links und der Vergleich **Jetzt → Danach** rechts. Klicke eine Karte an oder bewege den Fokus mit Pfeiltasten bzw. Steuerkreuz. Erst **Kaufen** oder **Upgrade wählen** bestätigt die Entscheidung. Rechts vom Angebot erreichst du die Bestätigung. Rechts von der Bestätigung erreichst du den Vergleich zum Scrollen. Mit der Maus scrollst du direkt über dem Text. Über **Zur Filmwahl** kannst du den Shop jederzeit verlassen. Nach Welle 10 zeigt der Abspann den Run und seinen Seed.

### Schauplätze und Gegnerdruck

Die erste überlebte Welle gibt fünf EP und öffnet die erste Levelwahl. Jede gewählte Levelkarte kombiniert ein dauerhaftes Upgrade mit einem Schauplatz für die nächste Welle. Mehrere gewählte Schauplätze teilen deren 30 Sekunden untereinander auf. Name und Vorteil stehen beim jeweiligen Aufbau unten in der Arena. Die Filmkarte bestimmt weiterhin die Gefahr für die gesamte Welle plus einen dauerhaften Stunt.

Der Abstand des regulären Einzelnachschubs sinkt von 76 auf 17 Simulationsschritte. Ab 64 anwesenden Gegnern setzt dieser Nachschub aus. Ab Welle 4 zeigen orange Kreise zusätzliche Gruppen an. Gruppen, Filmgegner und Eliten haben eigene Auftrittsregeln. Reguläre Gegner werden pro Welle schneller und erhalten ab Welle 3, 6 und 9 je einen zusätzlichen LP. Die Pause zeigt die aktuelle Gefahr und alle aktiven Stunts. Der Katalog enthält zwölf Filmreihen. Beim letzten verfügbaren Upgrade kann die Filmwahl weniger als drei Karten zeigen.

| Neu ab | Gegner | Hinweis und Konter |
| --- | --- | --- |
| 2 | Interceptor | Die gestrichelte Linie endet dort, wo er deinen Laufweg schneiden will. Wechsle nach der Warnung die Richtung. |
| 3 | Splitter | Die Doppelraute zerfällt beim Tod in zwei schnelle Splitter mit je 1 LP. Die Splitter liefern keine weiteren Credits oder EP. |
| 4 | Magnet | Der violette Ring pulsiert, bevor er andere Gegner heranzieht. Nutze das Gedränge für Lawine, Kette oder Flächenschaden. |
| 5 | Shield Bearer | Der blaue Schild deckt die Front und benachbarte Gegner dahinter gegen Schüsse. Laufe um den Schild oder fange die Gruppe mit Lawine oder Kette. |
| 6 | Trapper | Orange Kreise laufen heiß und werden kurz rot. Verlass den Kreis vor der Aktivierung. Jede Falle kann nur einmal auslösen. |

### Elitegegner

Drei Eliten erscheinen in je einer Szene der Bereiche 2–3, 5–6 und 8–10 an angekündigten Eingängen. Seed, Welle, Zeitpunkt und Eingang bestimmen die Begegnungen. **Bulldozer** markiert seine gerade Anlaufspur. **Sweeper** markiert den Fächer vor seiner Salve. Die erste mögliche Begegnung hat 9 LP für Echo und 6 LP für Knox und Roxy, dazu je 1 LP pro späterer Welle bis Welle 8. Normale Angriffe, Lawinen und die eingezogene Kette können beide Eliten bezwingen. Nach dem Lösen bleibt eine überlebende Elite kurz fangsicher und bekommt Abstand. Der Sieg bringt 3 Credits und 2 EP. Eine noch lebende Elite verschwindet beim CUT.

### Preise in der Videothek

Echo erhält je sechs Kills einen Credit, Knox und Roxy je vier. Der erste CUT bringt sieben Credits für Echo und acht für Knox oder Roxy und mindestens ein bezahlbares Angebot. Spätere CUTs bringen vor dem nächsten Shop zusätzlich `Welle + 5` Credits. **Box Office** erhöht den Erlös je Killgruppe um einen Credit.

- Waren kosten `ceil(Basispreis × (1 + 0,25 × (Welle − 1))) + Käufe + Neuwürfe`.
- Neuwürfeln kostet `4 + 2 × (Welle − 1) + Käufe + 2 × Neuwürfe` und wird nur angeboten, wenn eine neue nutzbare Karte im Pool liegt.
- Die Zähler gelten für erfolgreiche Aktionen im gesamten Run. First Aid und steigerbare Waren können nach einem CUT wieder in der Auslage erscheinen. Gekaufte Karten lassen sich in derselben Auslage nicht erneut abrechnen. Levelwahl und Filmwahl kosten keine Credits.

### Ausrüstung und Kombinationen ausprobieren

Die Videothek zieht drei Karten pro Auslage passend zur Figur und zum Seed. Spezialitems können in jedem Slot auftauchen. Mit zunehmender Welle steigen die Chancen auf hohe Stufen. Die Auswahl und der Zeitpunkt eines Kaufs bleiben Teil des Runs. **Werte und Ausrüstung** zeigt in der Videothek, bei Level-Ups, in der Pause und im Abspann die aktuellen Figurenwerte und die gekauften Stufen. Die Vorschau berücksichtigt Heilung bis zum LP-Maximum, wirksame Obergrenzen, dauerhafte Nachteile und die Preise nach dem Kauf. Fehlen Credits, bleibt der mögliche Effekt sichtbar und die Bestätigung gesperrt. **Synergien ↓** kündigt im Vergleich eine Erklärung an, wenn die Karte mit deiner aktuellen Ausrüstung, einem Upgrade oder einem Stunt zusammenspielt.

| Figur | Ausrüstung | So löst du die Kombination aus |
| --- | --- | --- |
| Echo | Butterfly Effect → Déjà Vu → Broken Timeline | Lass Kopien im Lauf schießen. Halte ab Welle 3 Space oder X, bis der Zeitbruch startet. Auch die kurzlebigen Nachbilder explodieren. Laufe quer zur roten Spur weiter, weil der Bruch nach dem Ende der Aufnahme kurz aufschließt. |
| Knox | Critical Mass → Bowling Alley → Human Cannonball | Wähle **Beyond Gravity**, wenn er angeboten wird. Ab Welle 4 warnen orange Kreise vor kompakten Gruppen. Richte deinen Anlauf auf die Mitte einer Gruppe und schiebe durch mehrere Reihen. Ab 15 Gefangenen zeigt der zusätzliche Ring den Sog. Halte die Lawine Richtung Wand. Ist der Sog beim Aufprall noch aktiv, übernehmen ihn beide Teilgruppen kurz. Space oder X katapultiert dich von der Flanke oder vom Heck weg. |
| Roxy | Spiderweb → Puppeteer → Double Trouble | Schwenke eine verankerte Leine durch die Gruppe und lass sie rechtzeitig los. Im Netz haftende Gegner werden zu kurzlebigen Helfern und schlagen auf nahe Verfolger ein. Die kleinere Kugel schwingt auch bei verankerter Hauptkugel. |

- **Beweglichkeit:** Running Shoes erhöhen das Tempo um 5/8/11/15. Stunt Double gibt 4/7/11/16 Prozentpunkte Ausweichchance bis maximal 32 %. Ausweichen wirkt passiv gegen reguläre Treffer. Zeitbruch, Lawinenfront und Kettenrückschlag behalten ihre eigenen Gefahren.
- **Überleben:** Stunt Vest gibt 1/2/3/4 maximale und aktuelle LP, First Aid heilt bis zu 3/4/5/7 LP. Second Wind gewinnt bei jedem späteren CUT 2 LP mehr zurück und kostet 6 Lauftempo.
- **Offensive:** Reckless Cut stärkt die Hauptwaffe wie Hard Cut und kostet Knox einen maximalen LP, Echo und Roxy zwei. Echos Basisschuss beginnt bei 0,72 LP, jeder Kopienplatz übernimmt 62 % des vorherigen. Überladen bringt vorübergehend eine zusätzliche Kopie. Knox hält Schwung durch Anlauf, Umlenken und Anschieben von hinten. Schwung vergrößert den Explosionsradius. Erfolgreiches Umlenken oder Anschieben schützt kurz. Mit Hard Cut oder Reckless Cut schützt auch ein schwungvoller Aufprall mit Gefangenen. Entkommene Gegner brauchen Abstand, bevor du sie wieder fangen kannst.

Erprobte Grand-Seeds sind **Echo 2590**, **Knox 177245612** und **Roxy 310**. Mit **Echo 2590** kannst du im ersten Shop **Reckless Cut** ansehen. Bei 10/10 LP ohne Schadens-Upgrade zeigt der Vergleich 0,72 → 0,96 LP pro Originalschuss, 0,45 → 0,60 und 0,28 → 0,37 für die beiden regulären Kopien sowie 10/10 → 8/8 LP. Kontostand und Kaufmöglichkeit hängen von deinem Lauf ab. Die [Abnahme v0.10](docs/development.md#abnahme-v010) dokumentiert die aktuellen Prüfungen.

## Figuren und Varianten im Labor vergleichen

F1 im Hauptmenü oder in der Besetzung öffnet das separate v0.4-Variantenlabor. F5 oder der Button am unteren Rand wechselt aus dem Labor zur Besetzung.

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

Der [reproduzierbare Spieltest](docs/development.md#spieltest-v012) enthält reguläre Runden mit drei Eingabeprofilen und einen grafischen Lauf über die Spielmenüs.

```bash
./run-local --headless --script res://tests/arena-test.gd
./run-local --headless --script res://tests/knox-test.gd
./run-local --headless --script res://tests/roxy-test.gd
./run-local --headless --script res://tests/director-run-test.gd
./run-local --headless --script res://tests/director-progression-test.gd
./run-local --headless --script res://tests/director-profile-test.gd
./run-local --headless --script res://tests/director-camera-test.gd
./run-local --headless --script res://tests/director-risk-test.gd
./run-local --headless --script res://tests/director-film-test.gd
./run-local --headless --script res://tests/director-shop-test.gd
./run-local --headless --script res://tests/director-preview-test.gd
./run-local --headless --script res://tests/director-set-test.gd
./run-local --headless --script res://tests/director-playthrough-test.gd
./run-local --headless --script res://tests/director-elite-test.gd
./run-local --headless --script res://tests/director-expansion-test.gd
capture_directory="$(mktemp -d)"
./run-local --display-driver x11 --resolution 640x360 --script res://tests/director-visual-test.gd -- "$capture_directory" preview
./run-local --display-driver x11 --script res://tests/director-visual-test.gd -- "$capture_directory" camera
./run-local --script res://tests/arena-visual-test.gd -- "$capture_directory"
./run-local --script res://tests/director-visual-test.gd -- "$capture_directory"
REWIND_DATA_PATH="$capture_directory/profile" ./run-local --script res://tests/director-audio-test.gd -- "$capture_directory"
REWIND_DATA_PATH="$capture_directory/profile" ./run-local --script res://tests/director-audio-test.gd -- reload
./run-local --headless --script res://tests/arena-benchmark.gd
./run-local --script res://tests/arena-benchmark.gd
```

Die grafischen Tests brauchen eine lokale Anzeige. Der Audiotest verwendet einen aktiven Audiotreiber und ein neues Profil. Geprüfte Plattformen und Lastmessungen stehen im [Prüfprotokoll](docs/development.md). Die Exportvorgaben sind für Linux und Windows x86_64 ausgelegt. Mit den passenden Standard-Exportvorlagen im Godot-Datenpfad bauen sie Einzeldateien mit eingebetteten Spieldaten.

```bash
mkdir -p build/v0.12-test/linux build/v0.12-test/windows
./run-local --headless --export-release "Linux x86_64" build/v0.12-test/linux/rewind-riot.x86_64
./run-local --headless --export-release "Windows x86_64" "build/v0.12-test/windows/Rewind Riot.exe"
```
