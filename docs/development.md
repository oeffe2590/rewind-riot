# Entwicklung und Abnahme

Rewind Riot verwendet Godot 4.8 Standard, den Compatibility-Renderer und typisiertes GDScript. Der Ausgangsviewport ist 640 × 360 Pixel. Das Standardfenster zeigt ihn mit ganzzahliger 2×-Skalierung. Die Simulation läuft bei 1× mit 60 festen Schritten pro Sekunde. Roof 0.1.0 wurde geprüft. Seine verfügbaren Profile decken das native Godot-Projekt nicht ab.

## Aufbau

`Arena` liest die zentralen InputMap-Aktionen aus `project.godot`, steuert die Pause und übergibt Bewegungsvektoren, Zielrichtung und Fähigkeitsaktion an den Simulationszustand. Die Arena-Darstellung liest diesen Zustand. Das Labor übernimmt Grenzen und Schritte der Zahlenfelder aus der exportierten Godot-Resource. Ein Neustart übernimmt eine Kopie dieser Einstellungen und setzt den ursprünglichen Zufallsseed erneut.

Ein Ringpuffer für 960 Spielschritte hält Position und Schussrichtung pro Zeitschritt. Weil Echo maximal einen eigenen Schuss pro Schritt erzeugt, genügt pro Eintrag ein Richtungsvektor. Der Nullvektor markiert einen Schritt ohne abgegebenen Schuss. B und C lesen verzögerte Schritte vor dem Überschreiben des ältesten Eintrags. D und E halten einen Ausschnitt von höchstens 240 Schritten, den mehrere Kopien mit versetzten Startzeitpunkten lesen. Nur die Spielfigur wird aufgezeichnet.

Knox lädt über den tatsächlich zurückgelegten Weg. Rammen und Durchbruch prüfen die Bewegungsstrecke. Bis zu vier Domino-Gegner nutzen für Folgetreffer dasselbe begrenzende Raster wie die Projektile, mit der Summe beider Gegnerradien. Nur Echo erzeugt eigene Geschosse.

Roxys Kettenzustand verwaltet Winkel, Drehgeschwindigkeit, Länge, Wurfphase und aktive Kontakte. Der feste Schritt simuliert höchstens zwei Kugeln. Beim Pendel wirkt die Beschleunigung der Figur entgegen der Bewegung auf die Kugel. Kettenänderungen verlaufen geglättet und zählen für sich nicht als Schwung. Die Arena prüft die Wegstrecke der Kugel relativ zur Gegnerbewegung im räumlichen Raster. Ein getroffener Gegner muss den Kugelkontakt verlassen, bevor derselbe Kontakt erneut Schaden auslösen kann. Ränder begrenzen Kugelposition und Wurfweite.

Pile-Up hält maximal 24 Gegner in der Gruppe. Solange Knox schiebt, bestimmt der erste frontale Fang die Ablöserichtung. Nach einem deutlichen Haken, auch über eine Diagonale, löst sich die Lawine in dieser Richtung. Sie rollt von 66 % auf 41 % von Knox' Höchsttempo aus und erreicht die Wand aus eigener Bewegung. Knox kann die Gruppe mit ausreichendem Tempo von der Seite neu ausrichten. Eine kurze Sperre nach Ablösung und Umlenkung verhindert mehrfache Auslösung beim selben Kontakt.

Clothesline verankert die aktuelle Kugelposition und begrenzt Roxys Laufweg relativ zum Anker auf 148 Pixel. Der feste Schritt prüft die Fläche zwischen alter und neuer Leinenposition relativ zur Gegnerbewegung. Der Zug zurück endet an Roxy. Die Kugel geht mit wachsender Pendellänge zurück in den freien Schwung. In beiden Varianten bleiben gefangene Gegner ohne eigene Bewegung, Schüsse und Kontaktschaden. Arena und Eingabeebene räumen Zustände bei Moduswechsel, Tod und Neustart auf. Wechsel ins Labor und Fokusverlust beenden den Halteimpuls. Ein bereits gehaltenes X oder Space beginnt danach erst mit einer frischen Betätigung erneut.

Das räumliche Raster aus 32-Pixel-Zellen begrenzt die Gegnerkandidaten bei schnellen Angriffen und Projektilen. Eine Hüllbox verwirft weitere Projektilkandidaten vor der exakten Prüfung. Die Darstellung bündelt Projektile pro Farbe und Form.

### Spielwelt, Kamera und Warnungen

Der Director’s Cut startet Grand. `ArenaProfile` liefert die Weltgrenzen und den Grand-Nachschub. Classic und Wide sind in den Vergleichstests für frühere Spielstände erreichbar. Das separate F1-Labor verwendet seine bisherigen Feldgrenzen. Das 32-Pixel-Raster, Treffer, Filmgefahren, Schauplätze und Eliten verwenden Weltkoordinaten.

`DirectorCamera` berechnet nach jedem Simulationsschritt einen sichtbaren Ausschnitt von 608 × 258 Welteinheiten. Die Kamera glättet den Vorlauf aus der tatsächlich zurückgelegten Strecke und klemmt den Ausschnitt an Grand. Neue Runs und Szenen zentrieren die Kamera, Rückkehr aus der Pause setzt an derselben Stelle fort. Die Ansicht übersetzt die Arena in den beschnittenen Bildschirmbereich. Das HUD liegt außerhalb dieser Transformation. Die Mausposition kommt über dieselbe Welttransformation in die Eingabe. Klicks im HUD-Bereich lösen kein manuelles Zielen aus.

`DirectorWarnings` liest aus der Simulation aktive Flugbahnen und angekündigte Angriffe. Sie betrachtet höchstens 0,9 Sekunden vorausschauend und prüft, ob die Bahn nahe genug an die aktuelle Spielerposition führt. Pro Seite bleibt der dringendste Treffer, davon erscheinen höchstens zwei. Film und Elite liefern für Prognose und tatsächlichen Angriff dieselben Geschwindigkeiten und Winkel.

## Spieltest v0.12

Der Vergleich verwendet The Original auf Grand, vier Figuren und die Seeds 17, 310 und 2590. Jede Kombination läuft mit drei Eingabeprofilen bis zum regulären Sieg oder Tod. Die Simulation startet bei Welle 1 mit regulären Angeboten und einem festen Freischaltstand ohne optionale Profilbelohnungen. Die Matrix kann Vera direkt auswählen. Im normalen Spiel und beim grafischen Lauf muss sie zuvor freigeschaltet werden.

- `careful` und `bold` wählen höchstens alle 10 bis 23 Ticks eine der acht Tastaturrichtungen. Sie bewerten sichtbare Gegner, Kristalle, erkennbare Gefahren und Randwarnungen. Beide halten gelegentlich inne und verwenden Fähigkeiten unterschiedlich lange. Das offensive Profil läuft näher an Gruppen heran.
- `novice` hält Eingaben länger, berücksichtigt vor allem die nächstgelegene sichtbare Bedrohung und setzt Fähigkeiten auf Verdacht ein. Beim Einkauf kann es Angebote überspringen, neu würfeln oder ein zweites Item kaufen.
- Der Eingabezufall hat je Stil und Seed einen vom Spiel unabhängigen Generator. Der Runner liest Sichtinformationen aus dem Spielzustand und approximiert dabei etwa die Bewegung sichtbarer Projektile mit deren technischer Geschwindigkeit. Er interpretiert keine Bildpixel und steuert Echo nicht manuell mit der Maus.

Mit Godot 4.8 Standard, nach dem ersten Projektimport, aus dem Projektordner ausführen. `REWIND_GODOT` kann auf die lokale Godot-Binärdatei zeigen.

```bash
test_engine="${REWIND_GODOT:-$PWD/.tools/Godot_v4.8-stable_linux.x86_64}"
test_profile="$(mktemp -d)"
test_output="$PWD/build/playtest-local"
mkdir -p "$test_output/matrix" "$test_output/knox"
(
  export XDG_DATA_HOME="$test_profile/data" XDG_CONFIG_HOME="$test_profile/config"
  export XDG_CACHE_HOME="$test_profile/cache"
  "$test_engine" --headless --script res://tests/director-player-test.gd -- "$test_output/matrix"
  "$test_engine" --display-driver x11 --audio-driver PulseAudio --resolution 640x360 \
    --script res://tests/director-player-test.gd -- "$test_output/knox" 1 17 careful fresh
)
```

Die Matrix schreibt `runs.jsonl` mit Ergebnis, Lebenspunkten, Kills, Simulationsdauer, Ereignissen je Welle, Kaufpfad und Eingabemetriken. Die Modi `novice` und `experienced` wählen Teilmengen. Für parallele Einzelaufrufe kann nach dem Modus `all`, `novice` oder `experienced` ein Figurindex folgen. Jeder Prozess braucht ein eigenes Ausgabeverzeichnis. Der grafische Test benutzt Maus und Tastatur im Godot-Fenster und schreibt Screenshots und `journey.jsonl`. Figurindizes sind 0 für Echo, 1 für Knox, 2 für Roxy und 3 für Vera. Als letzte Option prüft `fresh` den neuen Seed oder `replay` die exakte Wiederholung. Das Fenster im Fokus lassen oder ein eigenes X11-Display verwenden.

Der vollständige Vergleich und die grafischen Nachweise liegen unter `build/playtest-v0.12/`. Der Ausgangsstand war `59f3ad9`. Der Ausgangsspielstand zeigte nach dem ersten Spezialkauf dessen Namen im Hinweisfeld. Bei Knox stand beim Schieben bereits gefangener Gegner zugleich „Lawinen 0“. v0.12 hält die Steuerhinweise sichtbar. Knox sieht gefangene und rollende Gruppen getrennt. Bei Roxy markieren ein grüner Haken und die eingefärbte Leine einen starken Zug, bei kritischer Spannung wechselt das Signal zu einem roten Dreieck. Im Abspann führt ein direkter Neustart zu einem anderen Seed bei gleicher Figur und Stufe. Die Option zur exakten Wiederholung und der Endless-Einstieg bleiben verfügbar.


Alle 36 gepaarten Läufe lieferten identische Ergebnisse, Wellenverläufe und Kaufpfade.

| Eingabeprofil | Siege | Median abgeschlossene Wellen | Median Kills |
| --- | ---: | ---: | ---: |
| Defensiv | 11 / 12 | 10 | 704 |
| Offensiv | 12 / 12 | 10 | 928 |
| Einstieg | 2 / 12 | 3,5 | 157 |

Roxys Einstiegsprofil kam über drei Seeds auf 20 starke Züge bei 67 Fähigkeitsversuchen. Der grafische Paarlauf erreichte mit Knox bei Seed 17 die Welle 10 mit 813 Kills und 11 LP. Roxy erreichte bei Seed 310 die Welle 10 mit 889 Kills und 23 LP. Der grafische Einstiegslauf mit Roxy und Seed 2590 starb regulär in Welle 2 und startete aus dem Abspann mit neuem Seed. Die Ansichten belegen Zeitpunkt und Lesbarkeit der Signale. Ob Spieler dadurch früher reagieren, erfordert eine menschliche Abnahme.

## Vertonung v0.11

Sound erzeugte drei instrumentale Originalaufnahmen und 24 Foley- und Effektdateien. Die Musik verwendet eine kleine Liveband als Klangvorbild. Kamera, Bandmechanik, Holz, Polster, Kette und Gummi bilden die Figuren und Aktionen ab. Die Musik wurde geschnitten und an den Schleifenübergängen überblendet. Die Vorbis-Dateien in `audio/music/` und `audio/effects/` enthalten die Spielfassungen. Die Godot-Importmetadaten aktivieren die nativen Schleifen der Musik. Die unkomprimierten Song-Exporte und die MP3-Fassungen der Testbuilds liegen unter `build/v0.11-test/soundtrack/`.

`GameAudio` bindet die Spieler an die Busse `Music` und `Effects`. Nach einem CUT blendet der Mixer zur Videothek, pausiert den Kampftitel und setzt ihn bei der nächsten Szene fort. Pause oder Fokusverlust hält die Musikposition. Ab Welle 8 gilt der Finale-Titel. Musik läuft im Laborkampf unter denselben Regeln, während im Labormenü die Videothekenmusik spielt. Höchstens acht Effekte spielen gleichzeitig. Kurze Sperrzeiten bündeln wiederholte Ereignisse. Schüsse, Echo-Kopien, Lawinen, Schleudern und Treffer wechseln zwischen getrennt aufgenommenen Varianten. Der Ketteneinzug hat einen eigenen Effekt. Priorisierte Ereignisse wie erlittener Schaden und das Run-Ergebnis bekommen bei Last Vorrang.

Das Menü schreibt Lautstärke und Stummschaltung separat vom Fortschritt nach `user://audio.cfg`. Spielereignisse lösen Effekte aus. Der Mixer verwendet weder Simulationszufall noch Änderungen an Kampfdaten. Mit dem Dummy-Audiotreiber überspringt der Mixer die Wiedergabe. Der grafische Audiotest verwendet einen aktiven Treiber, prüft die Busse und zeichnet den Master-Mix auf. Der zweite Aufruf mit `reload` prüft die gespeicherten Werte nach einem Neustart. Beide Aufrufe verwenden dasselbe isolierte Profil.

## Abnahme v0.10

### Grundbalance und Filmreihen

`DirectorRun` verwaltet bis zu vier Filmreihen. Beim Szenenstart ersetzt eine Fortsetzung die bisherige Karte der Reihe im selben Platz. Gleichzeitig bestimmt die gewählte Karte die Gefahr für die aktuelle Welle. `FilmEffects` liest die aktiven Stufen für die dauerhaften Stunts und die Stufe der Szenenkarte für die Gefahr. Eine Szenengefahr endet beim CUT. Encore übernimmt die Stufe-III-Gefahr einer vorhandenen Reihe und lässt die vier Stuntkarten unverändert. Für vier vollständige Reihen sind mindestens zwölf reguläre Szenen nötig. Der Zehn-Wellen-Director prüft Encore deshalb mit einem vollständig belegten Testzustand.

`director-film-test.gd` prüft für alle zwölf Reihen die steigende Wirkung von Stunt und Gefahr. `director-run-test.gd` prüft die gemischte Auslage, die Platzgrenze, das letzte verfügbare Upgrade und Encore. `director-shop-test.gd` prüft den ersten CUT ohne Kills pro Figur mit 160 Seeds jeweils bei vollen und fehlenden LP. `director-risk-test.gd` prüft Roxys Zugschaden an beiden Ausrüstungsschwellen. Im X11-Test prüft der Vorschau-Modus die Filmwahl per Maus und die Pause nach einer Fortsetzung. Der grafische Kampagnenlauf prüft außerdem alle zehn Wellen und die grüne Zuganzeige im HUD.

Die Tests stehen unter [Prüfen und exportieren](../README.md#prüfen-und-exportieren). Der Referenzvergleich auf Grand verwendet dieselben Seeds, Routen, Kaufstrategien und Starteingaben wie der v0.9-Balancetest. Aufwertungen ändern die angebotenen Filme und können spätere Level- und Kaufpfade verschieben. Die Läufe mit der festen Roxy-Eingabe messen den typischen Zugverlauf dieser Route. Die gezielte Freigabe an der aktuellen Zugschwelle wird separat geprüft.

### Grand-Seedvergleich zur ersten Etappe

Verglichen wurden `18a91fe` (v0.9) und `f273c58` (v0.10, Etappe 1) mit Godot 4.8 Standard. Die 384 Läufe kombinierten 16 Seeds, zwei Routen, drei Figuren und vier Kauf- und Levelstrategien. Die Startfilm-ID stimmte in allen Paaren überein. Alle 3.336 betretenen Wellen der ersten Etappe lieferten einen gültigen Übergang oder einen regulären Run-Ausgang.

| Siege je 32 Läufe | Ohne Shop | Defensiv | Offensiv | Synergie |
| --- | ---: | ---: | ---: | ---: |
| Echo | 25 → 19 | 30 → 28 | 28 → 27 | 31 → 31 |
| Knox | 23 → 20 | 29 → 25 | 0 → 4 | 3 → 11 |
| Roxy | 14 → 22 | 22 → 29 | 7 → 8 | 15 → 19 |

Im ersten CUT hatte Echo vor Käufen im Mittel 10,31 statt 11,44 Credits. Roxys mittlerer LP-Verlust in Welle 1 sank von 4,56 auf 3,25. Die Niederlagen in W5–W8 sanken von 123 auf 107. Innerhalb des Blocks verschob sich der höchste Wert von W6 auf W7. Der auf 30 Spielsekunden normierte LP-Verlust in diesem Block sank von 5,52 auf 5,10. Bei Eintritt in W10 teilten Läufe unterschiedlicher Seeds im Mittel 1,72 statt 8,56 Filmreihen. Dieser Mengenvergleich berücksichtigt die Verkleinerung der belegten Plätze von zehn auf vier.

Knox gewinnt mit den offensiven Strategien häufiger. In dieser Eingabematrix liegt die defensive Strategie weiter vorn. Die Ohne-Shop-Strategie von Echo verlor sechs ihrer früheren Siege netto. Die Messwerte gelten für die automatisierten Routen und Auswahlprioritäten.

### Kampagnen und Fortschritt

#### Kampagnenregeln

Der Director startet weiterhin auf Grand. Die zehn Wellen dauern je 30 Sekunden. Schwierigkeit und Filmrang sind getrennte Run-Werte. Die Prozente beziehen sich auf Gegnerwerte von **The Original**. Bruchteile bei Gegner-LP verteilen sich über aufeinanderfolgende Spawns. Bruchteile eingehender Treffer sammeln sich bis zum nächsten vollen LP. Ein eigenverursachter Figurenrückschlag behält seine eigenen Werte. Größere Gegnerzahl erhöht Nachschubrate und Bestandsgrenze.

| Stufe | LP | Tempo | Zahl | Schaden | Verschiedene Sieger auf der Vorgängerstufe |
| --- | ---: | ---: | ---: | ---: | ---: |
| I The Original | +0 % | +0 % | +0 % | +0 % | – |
| II The Sequel | +10 % | +5 % | +5 % | +0 % | 1 |
| III The Trilogy | +15 % | +10 % | +10 % | +5 % | 2 |
| IV Reloaded | +25 % | +12 % | +15 % | +10 % | 2 |
| V Director’s Cut | +35 % | +15 % | +20 % | +15 % | 3 |
| VI Final Cut | +50 % | +20 % | +25 % | +20 % | 3 |

Ab III treten Veteranen mit stärkerem Anlauf oder breiterer angekündigter Salve auf. Ab IV verstärkt die globale Stufe die temporäre Filmgefahr um einen Schritt. Ab V enthalten angekündigte Gruppen passende Kombinationen aus Magnet, Schild und Fallenleger. In VI muss der eigene Elitegegner Final Cut in W10 fallen. Er wechselt nach jedem Angriff zwischen den bekannten und vorab angezeigten Angriffsmustern.

Das Spiel sichert den VI-Sieg vor der optionalen Weiterfahrt. Der Einstieg in Endless öffnet den W10-CUT regulär mit verfügbaren Levelwahlen und Videothek. W11 und folgende erhöhen Gegnerdruck und verwenden Encore-Gefahren vorhandener Reihen. Die Stuntstufen im Regal des Runs bleiben erhalten. Bei einer späteren Niederlage oder einem Abbruch fließen die zusätzlich gespielten Wellen und erzielten Kills in die Endless-Bestwerte ein.

#### Speicher und Anbindung

`RunProgress` lädt `user://progression.json` mit Schema-Version 2. Bestehende Dateien der Version 1 werden übernommen. Persönliche Altsiege bleiben im Regal erhalten. Die früheren Zähler pro Figur waren in Version 1 nur aus den tatsächlichen Stufenabschlüssen ableitbar. Es prüft Datenstruktur und Wertebereiche und ersetzt die Hauptdatei erst nach erfolgreichem Schreiben der neuen Fassung. Bei beschädigter Hauptdatei kann die letzte gültige Fassung aus `progression.json.bak` geladen werden. Eine neuere Version oder eine beschädigte Fassung ohne gültige Sicherung bleibt auf der Festplatte erhalten. Der Aufrufer erhält den Fehler über `last_error`.

`DirectorCut.start_character_run()` prüft die Freigabe von Figur und Kampagne. `DirectorCut.continue_endless()` prüft den Abschluss, sichert ihn und öffnet die Fortsetzung. Die Oberfläche kann globale Freigaben, persönliche Abschlüsse, Fortschritt, Bestwerte und Entdeckungen über `RunProgress` lesen. `character_name()` liefert bei der gesperrten Besetzung **Mystery**. Das Labor verwendet einen eigenen Zustand. Der Spiellauf meldet einen Abschluss, eine Niederlage oder einen Abbruch nach Szenenbeginn einmal pro Run. Der Endless-Abschnitt meldet seinen eigenen zusätzlichen Fortschritt. Ein ausgewählter Film zählt beim Szenenbeginn als entdeckt, ein Shopartikel beim Kauf.

`RunContent` definiert Besetzung, Anforderungen und Belohnungen. Eine frühe Leistung öffnet eine Figur mit bewegungsbasierter Schleuder und aktivem Rückruf. Weitere Bedingungen schalten eigene Filme und Artikel für die Auslagen frei. Figurenwerte ändern sich durch die Ausrüstung im jeweiligen Run. Der Test `director-progression-test.gd` nutzt ein isoliertes Profil und prüft sowohl die Datenlogik als auch den normalen Director-Einstieg, den Speicherneustart und den W10-Sieg mit Endless-Fortsetzung. Hauptmenü, Besetzung, Stufenwahl und Collection verwenden dieselbe lokale Freigabe. Die Collection filtert nach freien, gesperrten und favorisierten Karten. Ein Gegner wird nach seiner Niederlage entdeckt. Der Abspann zeigt neue Erfolge und gegebenenfalls die enthüllte VHS. Laden und Speichern melden Fehler im Hauptmenü und im Abspann. Ein bereits entsperrtes Endless Tape lässt sich in der Stufenwahl als frischer Run mit Final-Cut-Druck starten.

### Lokale Abnahme und Testbuilds

Die 3.098 Headless-Prüfungen und sechs Standard-Playthroughs bestanden. Davon decken 114 Fortschrittsprüfungen globale Freischaltungen, persönliche Lücken, aktuelle und alte Profile, Sicherungsdateien, Favoriten, die Konsequenzen des Finales und den getrennt gezählten Endless-Abschnitt ab. Die bestehende Headless-Suite und die sechs Standard-Playthroughs prüfen weiterhin die Grundkampagne und das Labor.

Bei 640 × 360 und im Standardfenster mit 1.280 × 720 wurde der Menüpfad vom anonymen Mystery-Platz über die im Kampf erworbene Freischaltung bis zum Neustart des Spiels und zum Start mit der freigeschalteten Figur geprüft. Die Abnahme verwendet ein isoliertes Profil. Der kurze grafische Finale-Test stellt das Pflichtziel, beide Ausgänge von W10 und den Übergang in W11 gezielt her. Alle 24 Kombinationen aus sechs Stufen und vier Figuren haben je zwei Grand-Wellen regulär gespielt. Sieben vollständige Seed-Läufe prüfen die Erreichbarkeit von V und VI getrennt. Siege auf V gelangen mit Echo, Knox und der freischaltbaren Figur. Auf VI gelangen Siege mit Echo, Roxy und der freischaltbaren Figur. Knox erreichte VI mit Seed 38 bis W10 und hatte am Limit noch 16 LP. Die Finale-Elite blieb in diesem Lauf aktiv.

Der grafische Grand-Lauf auf I endete in W10 mit 926 Kills und 7 LP. Die letzten 360 Schritte mit höchstens 21 Gegnern und 29 Projektilen lagen auf dem geprüften X11-System im p95 bei 7,05 ms. In der separaten Headless-Probe mit 40 Gegnern in W9 lagen die p95-Werte von v0.9 bei 1,08 / 1,04 / 1,00 ms und nach Etappe 2 bei 1,15 / 1,16 / 1,19 ms für Echo, Knox und Roxy. Die Stichproben messen diese Spielzustände auf der lokalen Hardware.

Die Screenshots liegen in `build/screenshots-v0.10/640/`, `build/screenshots-v0.10/1280/` und `build/screenshots-v0.10/lab/`. Die Menüaufnahmen zeigen den 640 × 360 großen Spielviewport. Im Standardfenster skaliert Godot ihn ganzzahlig auf 1.280 × 720. Der Menütest lässt sich mit dem Argument `front` aufrufen. Die x86_64-Testbuilds und ihr Prüfsummenmanifest liegen unter `build/v0.10-test/`. Die Abnahmedatei im selben Verzeichnis nennt den Commit und die getesteten Startmodi.

```bash
./run-local --display-driver x11 --resolution 640x360 --script res://tests/director-visual-test.gd -- "$capture_directory" front
(cd build/v0.10-test && sha256sum -c sha256sums.txt)
```

## Abnahme v0.9

Geprüfter Spielstand `2c51e5cfda6e86f82a0e07ae218af552f2fe2623` auf `v0.9.x` mit Godot 4.8 Standard.

### Vorschau und Spielregeln

Der Director liest für die Vorschau einen separaten Stand der Figurenwerte und Ränge. Vorschau und tatsächliche Auswahl wenden dieselben Regeln für Karten, LP, Ausrüstung und Obergrenzen an. Der Vergleich zieht keine Angebote und verändert weder den Run noch dessen Zufallszustand. Schauplätze stehen getrennt unter **Nächste Welle**. Synergien beschreiben vorhandene Wechselwirkungen, ohne zusätzliche Boni zu gewähren.

Alle **1.850 gezielten Headless-Prüfungen** bestanden. Davon vergleichen 209 die Vorschau mit Kauf bzw. Levelwahl aller drei Figuren, prüfen die Preis- und Zufallszustände, Heilung, Ausweich- und Wuchtgrenzen sowie kontextbezogene Synergien. Die sechs regulären Playthroughs und vier ergänzenden Grand-Läufe bestanden ebenfalls. Für die Grand-Läufe stimmen die Logs mit Gegenstücken aus v0.8 nach Ausblenden der Laufzeitmesswerte überein.

| Figur / Seed | Ergebnis | Kills | LP am Ende |
| --- | --- | ---: | ---: |
| Echo 2590 | Sieg, W10 | 961 | 17 |
| Knox 17 | Niederlage, W6 | 169 | 0 |
| Knox 177245612 | Sieg, W10 | 445 | 7 |
| Roxy 310 | Sieg, W10 | 882 | 27 |

Die Rohdaten stehen in `build/*-test-v0.9.log` und `build/director-v0.9-grand-*.log`. Die Befehle für die Tests stehen im [README](../README.md#prüfen-und-exportieren). Die folgenden Befehle wiederholen die vier Grand-Läufe einzeln.

```bash
./run-local --headless --script res://tests/director-playthrough-test.gd -- 0 shop 2590 2
./run-local --headless --script res://tests/director-playthrough-test.gd -- 1 shop 17 2
./run-local --headless --script res://tests/director-playthrough-test.gd -- 1 shop 177245612 2
./run-local --headless --script res://tests/director-playthrough-test.gd -- 2 shop 310 2
```

### Grafische Abnahme

Unter X11 bei 640 × 360 Pixeln bestanden Maus-, Tastatur- und simulierte Gamepad-Eingaben. Geprüft wurden Vorschau vor Bestätigung, Kauf, nicht ausreichende Credits, Neuwürfeln, die Wahl eines Upgrades und seines Schauplatzes, langer scrollbarer Inhalt und die Rückkehr aus den Charakterwerten. Der Sichttest prüft außerdem Abstände der Karten und zum Scrollbalken, die sichtbare Kurzbeschreibung bei Echo und Knox, gekaufte Karten und den grünen Abwärtspfeil für Roxys Vorteil **55 % → 39 %**. Der grafische Echo-Lauf erreichte Welle 10 mit 937 Kills und 10 LP. Das grafische Labor bestand bei 640 × 360 und die bestehende Kameraprüfung im Standardfenster bei 1.280 × 720.

Die folgenden Bilder liegen in `build/screenshots-v0.9/`.

- `18-echo-kaufvorschau.png`, `19-echo-gekauft.png` und `20-credits-fehlen.png` zeigen die Kaufzustände.
- `22-knox-level-up.png` zeigt den Vergleich von Wide Load, den nächsten Schauplatz und die Synergie mit Bowling Alley.
- `25-roxy-zugschwelle.png`, `26-roxy-synergie-hinweis.png` und `27-roxy-synergien.png` zeigen den Zugschaden und die scrollbaren Synergien.
- `21-echo-werte.png`, `23-knox-werte.png` und `28-roxy-werte.png` zeigen die Charakterwerte.

Die grafischen Prüflogs liegen unter `build/director-preview-visual-v0.9.log`, `build/director-camera-visual-v0.9.log`, `build/director-visual-grand-v0.9.log` und `build/arena-visual-test-v0.9.log`.

### Testbuilds

Die x86_64-Testbuilds `build/linux/rewind-riot.x86_64` und `build/windows/Rewind Riot.exe` stammen aus dem oben genannten Spielstand und verwenden die Godot-4.8-Standard-Exportvorlagen. Linux bestand einen Starttest mit je 120 Frames headless und unter X11. Der Windows-Export bestand einen Starttest über 120 Frames unter Wine 10.0. Wine meldete die bekannten WinRT- und SDR-Einschränkungen. Natives Windows und ein physisches Gamepad bleiben offen.

Die Prüfsummenliste für v0.9 steht in `build/sha256sums-v0.9.txt` und `build/sha256sums.txt`. Die zuvor aktiven v0.8-Exporte und ihre Prüfsummen stehen in `build/v0.8-original/`.

```bash
(cd build && sha256sum -c sha256sums-v0.9.txt)
(cd build/v0.8-original && sha256sum -c sha256sums.txt)
```

## Abnahme v0.8

Geprüfter Spielstand `5592cf9` auf `v0.8.x`.

### Simulation auf Grand

Die Abnahme verwendet Godot 4.8 Standard. Grand behält 864 × 432 Welteinheiten und die Spawnregeln aus v0.7. Die vier wiederholten Grand-Läufe stimmen mit den archivierten v0.7-Läufen bei Wellenverlauf, Gesundheit, Kills, EP, Film- und Kaufreihenfolge sowie den Spitzenbeständen überein. Für den Vergleich der Rohlogs wurde nur der gemessene p95-Wert ausgeblendet.

| Figur / Seed | Ergebnis in v0.7 und v0.8 | Kills | LP am Ende | p95 W10 v0.7 → v0.8 (ms) |
| --- | --- | ---: | ---: | ---: |
| Echo 2590 | Sieg, W10 | 961 | 17 | 1,033 → 1,028 |
| Knox 17 | Niederlage, W6 | 169 | 0 | – |
| Knox 177245612 | Sieg, W10 | 445 | 7 | 1,253 → 1,220 |
| Roxy 310 | Sieg, W10 | 882 | 27 | 1,382 → 1,416 |

Die Rohdaten stehen in `build/director-v0.8-grand-*.log`. Die 1.641 gezielten Headless-Prüfungen umfassen 23 neue Prüfungen zu Kamera und Warnungen. Die sechs regulären Referenzkampagnen aus der bestehenden Suite bestanden ebenfalls.

### X11 und Bildzeit

Im 1.280 × 720 großen Fenster wurden Kamerazentrierung, Vorlauf, Richtungswechsel, Stillstand, Clipping und Randbegrenzung geprüft. Eingabetests bestätigten die reale Cursorposition im Fenster vor Menüklicks und die Weltposition beim Zielen während der Bewegung und am unteren rechten Rand. Geprüft wurden auch Pause, Wellenwechsel, Neustart mit Seed, Menü und F1-Labor. Der Warnungstest platzierte zwei feindliche Geschosse außerhalb des Bildausschnitts und prüfte den sichtbaren gemeinsamen Pfeil per Pixelprobe.

Echo mit Seed 2590 durchlief auf dem gleichen Grand-Feld beide X11-Kampagnen mit 937 Kills und 10 LP am Ende. Die Messung umfasst einen Simulationsschritt bis zum Ende des Bildaufbaus bei deaktiviertem VSync. Die letzten 360 Schritte der zehnten Welle hatten in beiden Testständen Spitzenbestände von 43 Gegnern und 49 Projektilen. Die p95-Bildzeit lag bei **5,341 ms** mit der festen Grand-Ansicht in v0.7 und bei **5,324 ms** mit der Verfolgungskamera in v0.8. Das sind einzelne Vergleichsläufe.

Bilder der Kameraprobe und der Wellen liegen in `build/screenshots-v0.8/`. Die X11-Rohdaten stehen in `build/director-camera-visual-v0.8.log`, `build/director-visual-grand-v0.8.log` und `build/arena-visual-test-v0.8.log`.

### Testbuilds

Die x86_64-Testbuilds `build/linux/rewind-riot.x86_64` und `build/windows/Rewind Riot.exe` stammen aus Commit `5592cf9` und verwenden die Godot-4.8-Standard-Exportvorlagen. Linux bestand je einen Starttest mit 120 Frames headless und unter X11. Der Windows-Test über 120 Frames mit Fenster unter Wine 10.0 endete regulär. Wine meldete die bereits dokumentierten WinRT- und SDR-Einschränkungen. Natives Windows und ein physisches Gamepad bleiben offen.

Beide Testbuilds stimmen mit `build/sha256sums.txt` und `build/sha256sums-v0.8.txt` überein. Das Archiv `build/v0.7-original/` enthält die bisherigen Builds mit ihrer ursprünglichen Prüfsummenliste. Aus dem Checkout lassen sich beide Stände prüfen.

```bash
(cd build && sha256sum -c sha256sums-v0.8.txt)
(cd build/v0.7-original && sha256sum -c sha256sums.txt)
```

## Abnahme v0.7

Geprüfter Spielstand `4fa905b` auf `v0.7.x`.

### Nachschub und Feldgröße

Die isolierte Spawnprobe lässt den regulären Nachschub und die angekündigten Gruppen für je 1.800 Schritte laufen. Sie leert den Gegnerbestand nach jedem Schritt, damit das Limit die Messung der Spawnrate nicht verdeckt. Das Limit wird zusätzlich mit belegtem Feld geprüft. Eliten und Filmgegner sind aus den folgenden Zahlen herausgerechnet.

| Arena | Feld | Einzelnachschublimit | Auftritte W1 | Auftritte W10 | Fläche je Auftritt W10 (Welteinheiten²) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Classic | 608 × 258 | 38 | 21 | 120 | 1.307 |
| Wide | 704 × 352 | 50 | 23 | 153 | 1.620 |
| Grand | 864 × 432 | 64 | 24 | 187 | 1.996 |

In der letzten Welle liegen zwischen den angekündigten Gruppen 580, 530 beziehungsweise 475 Schritte. Eine späte Gruppe umfasst 15, 21 beziehungsweise 27 Plätze. Die Probe belegt mehr Nachschub absolut und mehr Fläche je Auftritt. Die Zahl der gleichzeitig aktiven Gegner hängt vom Spielverlauf ab.

### Reguläre Läufe

Alle 1.618 gezielten Headless-Prüfungen, die sechs bisherigen vollständigen Playthroughs und die folgende Vergleichsmatrix wurden mit Godot 4.8 Standard ausgeführt. Die Route steuert Bewegung, Fähigkeiten, Filmwahl, Level-Ups und Käufe über die normalen Zustandsübergänge. Auf größeren Karten liegen die Wegpunkte anteilig an denselben Stellen. Preise, Schaden und Heilung folgen in jedem Lauf den Spielregeln. Niederlagen sind gültige Ergebnisse der Vergleichsmatrix.

| Figur / Seed | Arena | Ergebnis | LP | Kills | p95 W10 (ms) | Max. Gegner / Projektile W10 |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Echo 2590 | Classic | Sieg, W10 | 16 | 658 | 0,753 | 33 / 32 |
| Echo 2590 | Wide | Sieg, W10 | 15 | 818 | 0,937 | 39 / 40 |
| Echo 2590 | Grand | Sieg, W10 | 17 | 961 | 1,033 | 48 / 65 |
| Knox 17 | Classic | Sieg, W10 | 9 | 478 | 0,407 | 37 / 25 |
| Knox 17 | Wide | Sieg, W10 | 20 | 695 | 0,591 | 50 / 38 |
| Knox 17 | Grand | Niederlage, W6 | 0 | 169 | – | – |
| Roxy 310 | Classic | Sieg, W10 | 25 | 641 | 0,641 | 30 / 12 |
| Roxy 310 | Wide | Sieg, W10 | 25 | 761 | 1,028 | 38 / 31 |
| Roxy 310 | Grand | Sieg, W10 | 27 | 882 | 1,382 | 50 / 45 |
| Knox 177245612 | Grand | Sieg, W10 | 7 | 445 | 1,253 | 64 / 44 |

Der Zusatzlauf mit Knox und Seed 177245612 nutzt den früheren Nutzerseed und dieselbe reguläre Route. Er erreichte in W10 das Grand-Nachschublimit.

Classic reproduzierte in allen drei Kaufreferenzen aus v0.6.1 die Kills, EP, LP, Filmfolge, Einkäufe und aktivierten Kombinationen. Die archivierten Classic-Referenzen lagen in W10 bei 0,791 ms für Echo, 0,399 ms für Knox und 0,630 ms für Roxy. Jedes erfolgreiche Headless-Ergebnis umfasst 1.800 Messschritte in W10. Die Rohdaten der Vergleichsmatrix stehen in `build/director-v0.7-profile-*.log`, die v0.6.1-Referenz in `build/director-playthrough-test-v0.6.1.log`.

Die Profilnummern 0, 1 und 2 stehen im Vergleichslauf für Classic, Wide und Grand. Die erste Zahl wählt Echo (0), Knox (1) oder Roxy (2).

```bash
./run-local --headless --script res://tests/director-playthrough-test.gd -- 0 shop 2590 2
```

### X11 und Bildzeit

Der grafische Profilvergleich lief im 1.280 × 720 großen X11-Fenster. Er prüfte tatsächliche Button-Rechtecke, Markierung der aktiven Karte, Mausziel am gegenüberliegenden Rand, Kartenauswahl mit Pfeiltasten und Enter sowie mit simuliertem Steuerkreuz und A. Die Tests wechselten mit dem letzten Seed zurück in die Besetzung und starteten denselben Grand-Run erneut. Der Variantenlabor-Lauf bestand separat. Die drei Vergleichsbilder zeigen Echo mit Seed 2590 und Action Overload in Welle 1 nach 518 Schritten mit aktiven Gegnern.

Für die Bildzeitmessung lief Echo mit demselben Seed auf jeder Karte über alle zehn Wellen. Diese X11-Route nutzte reguläre Eingabeereignisse und kaufte Ausrüstung nach der ersten passenden Auslage. Sie unterscheidet sich deshalb von der Headless-Kaufstrategie der vorigen Tabelle. Die Bildzeit umfasst einen Simulationsschritt bis zum Ende des Bildaufbaus mit deaktiviertem VSync. Der p95 und die Spitzenbestände beziehen sich auf die letzten 360 Schritte der zehnten Welle.

| Arena | Ergebnis | LP | Kills | p95 Bildzeit (ms) | Max. Gegner / Projektile |
| --- | --- | ---: | ---: | ---: | ---: |
| Classic (v0.6.1-Referenz) | Sieg, W10 | – | – | 3,780 | 23 / 59 |
| Classic | Sieg, W10 | 10 | 719 | 3,879 | 23 / 59 |
| Wide | Sieg, W10 | 11 | 877 | 4,644 | 32 / 70 |
| Grand | Sieg, W10 | 10 | 937 | 5,341 | 43 / 49 |

Auswahl, Vergleichsszenen, Pause und Ergebnisse liegen in `build/screenshots-v0.7/`. Rohdaten stehen in `build/director-visual-*-v0.7.log`.

### Testbuilds

`build/linux/rewind-riot.x86_64` und `build/windows/Rewind Riot.exe` stammen aus dem geprüften Commit `4fa905b` und wurden mit den Godot-4.8-Standardvorlagen exportiert. Linux lief headless und mit X11 jeweils 120 Frames. Windows lief unter Wine 10.0 mit Fenster bis zum regulären Ende nach 120 Frames. Wine meldete beim Start erneut die bekannten WinRT- und SDR-Einschränkungen. Natives Windows und ein physisches Gamepad bleiben offen.

Die geprüften Dateien stimmen mit `build/sha256sums.txt` und `build/sha256sums-v0.7.txt` überein. Das Archiv unter `build/v0.6.1-original/` enthält die vorherigen Exporte samt ursprünglicher Prüfsummenliste. Beide Stände lassen sich aus dem Checkout prüfen.

```bash
(cd build && sha256sum -c sha256sums-v0.7.txt)
(cd build/v0.6.1-original && sha256sum -c sha256sums.txt)
```

## Abnahme v0.6.1

Spielstand `b15eda5` auf `v0.6.x`, geprüft mit Godot 4.8 Standard. Die [Kampfbalance](combat-design.md#kampfbalance-im-directors-cut) beschreibt Echos Trefferbruchteile und Knox’ Schwung. Knox erhält durch Hard Cut oder Reckless Cut bis Rang drei je einen wirksamen LP Aufprallschaden. Danach werden beide Angebote für Knox ausgefiltert. Roxys Kettenmechanik und die Varianten des Labors bleiben wie in v0.6.

### Videothek und Ausrüstung

Auslagen, Stufen und Rerolls nutzen einen eigenen Spieler-Seed. Filmkarten bleiben im eigenen Auswahlfluss, einschließlich Beyond Gravity. Die Grundgewichte für Stufen I bis IV sind beim ersten CUT 70/23/6/1 % und beim neunten CUT 38/31/25/6 %. Sie gelten für Stunt Vest, Running Shoes, Stunt Double und First Aid. Bei erreichter Ausweichgrenze verschwinden weitere Ausweichkarten aus dem Vorrat. Kurz vor dem Deckel steht der tatsächlich nutzbare Wert auf der Karte. First Aid erscheint bei voller Gesundheit nicht in einer neuen Auslage. Second Wind fehlt im letzten CUT, wenn keine weitere CUT-Heilung mehr folgt.

Unter 160 untersuchten Seeds enthielten 50 erste Auslagen kein Spezialitem. Beyond Gravity lag in 45 ersten Filmangeboten. Stufe IV erschien im ersten CUT zweimal unter 141 Karten mit Stufen. Im neunten CUT war sie in 13 von 160 Auslagen vertreten. Nach einem Ausweichen beginnt eine 28-Schritte-Sperre für reguläre Treffer. Während Treffer- oder Schildschutz wird kein weiterer Wurf verbraucht. Eigene Gefahren nutzen ihre bestehenden Kontaktregeln.

### Spieltests

1.530 gezielte Prüfungen in zehn Headless-Suiten bestanden. Die Playthrough-Suite prüfte zusätzlich je drei vollständige Runs mit und ohne Käufe. Für die Kaufreferenzen prüft sie die nötigen Teile und die tatsächlich ausgelöste Kombination. Die Entscheidungen werden pro Schritt gesteuert und nutzen reguläre Preise, Gegner, Filmangebote, Schaden und Erholung.

| Figur | Seed | Kombination im vollständigen Kauf-Run | LP am Ziel |
| --- | ---: | --- | ---: |
| Echo | 2590 | 3 Déjà-Vu-Nachbilder beim Zeitbruch mit Butterfly Effect zerstört, 27 detonierte Kopien insgesamt | 16 |
| Knox | 17 | 10 Lawinen mit Critical Mass, davon 3 Teilungen mit dem Sog von Beyond Gravity | 9 |
| Roxy | 310 | 74 Gegner aus Spiderweb als Puppen rekrutiert, 239 Treffer durch Puppen | 25 |

Roxy erreichte mit Seed 7205 auch ohne Käufe das Ende. Mit Seed 2590 scheiterte die einfache Kaufroute in Welle 4. Weitere Niederlagen und Siege stehen in `build/roxy-v0.6.1-*-shop.log` und `build/knox-v0.6.1-*-shop.log`. Kauf- und Filmfolgen der Referenzen stehen in `build/director-playthrough-test-v0.6.1.log`.

### Vergleich der Nutzerseeds

Für beide Builds lief dieselbe Bewegungs-, Film- und Kaufstrategie aus `f78660d:tests/director-playthrough-test.gd`. Sie trifft Entscheidungen anhand der jeweils vorhandenen Auslagen und der aktuellen Position. Durch den Shop-Umbau fallen die Film- und Kaufreihen anders aus. Die Aufnahmen der Nutzer-Runs enthalten keine Eingabefolge. Die Tabelle vergleicht deshalb Testläufe mit derselben Strategie auf den Nutzerseeds.

| Figur und Seed | v0.6 | v0.6.1 | Headless-p95 Welle 10 |
| --- | --- | --- | ---: |
| Echo 374455671 | 10/10, 647 Kills, 20 LP | 10/10, 676 Kills, 13 LP | 0,439 → 0,700 ms |
| Knox 177245612 | 10/10, 583 Kills, 18 LP | 10/10, 546 Kills, 8 LP | 0,590 → 0,473 ms |

Echo bestritt die erste Szene in beiden Fällen auf Strobe City und erreichte dort identisch 21 Kills und 10 LP. Knox startete nach dem Shop-Umbau auf Strobe City anstelle von Beyond Gravity. In der zusätzlichen Zwischenmessung vor dem Shop-Umbau auf demselben Beyond-Gravity-Auftakt und mit derselben Route kam Knox mit 11 Kills und 11 LP durch die erste Welle, gegenüber 13 Kills und 12 LP in v0.6. Die Trefferaufzeichnung der ersten Balancefassung zeigte wiederholten regulären Gegnerkontakt. Das Anlauffenster und der Rückstoß beim Kontaktschaden beheben die enge frühe Trefferfolge. Später erreichte der final geprüfte Nutzerseed mit der neuen Kaufstrategie 10/10 bei 17 LP, ohne Critical Mass zu kaufen.

Echo hatte im finalen Vergleich weniger LP am Ziel, erledigte aber mehr Gegner. Der grafische Run erreichte ebenfalls Welle 10 mit starker Heilung durch Level-Up-Picks und mehreren gleichzeitig aktiven Filmketten. Schwächere Einzelschüsse verhindern daher weiterhin keine starken Gesamtbuilds. Rohdaten liegen in `build/v0.6-original/*-user-seed.log`, `build/*-balance-user-seed.log` und `build/*-v0.6.1-same-policy.log`.

### Grafik, Last und Pakete

Director’s Cut und Labor bestanden die grafischen X11-Tests. Die neuen Aufnahmen unter `build/screenshots-v0.6.1/` zeigen gestufte Auslagen, eine echte Stunt-Double-Ausrüstung und die Werteansicht in der Pause von Welle 10. Das letzte gerenderte 360-Schritte-Fenster lag bei 3,780 ms p95 und maximal 23 Gegnern und 59 Projektilen, gegenüber 3,498 ms und 16/40 in v0.6. Die getrennte Labor-Referenzlast mit Seed 2590 hatte je 180 Schritte Vorlauf und 360 Messschritte. Angaben in Millisekunden p95 pro Schritt oder Bild.

| Gegner / Projektile | Echo B headless / X11 | Knox F headless / X11 | Roxy F headless / X11 |
| --- | ---: | ---: | ---: |
| 50 / 100 | 0,581 → 0,586 / 2,898 → 3,271 | 0,549 → 0,496 / 3,326 → 3,753 | 0,578 → 0,512 / 3,341 → 3,344 |
| 150 / 500 | 2,134 → 2,142 / 7,353 → 6,630 | 2,181 → 2,021 / 7,418 → 7,717 | 2,372 → 2,670 / 7,182 → 7,357 |

Die exportierten x86_64-Pakete liefen je 120 Frames, Linux headless und unter X11, Windows mit Fenster unter Wine 10.0. Wine meldete wie in v0.6 die WinRT- und SDR-Einschränkungen. Natives Windows und ein physisches Gamepad wurden nicht geprüft.

Die Dateien `build/linux/rewind-riot.x86_64` und `build/windows/Rewind Riot.exe` stimmen mit `build/sha256sums-v0.6.1.txt` und `build/sha256sums.txt` überein. Aus dem Checkout prüft `(cd build && sha256sum -c sha256sums-v0.6.1.txt)` beide Dateien. Die v0.6-Kandidaten liegen in `build/v0.6-original/`. Die ursprünglichen v0.6-Logs wurden erhalten.

## Abnahme v0.6

Spielstand `525c007` auf `v0.6.x`, geprüft mit Godot 4.8 Standard. Der Director’s Cut umfasst zehn Szenen à 1.800 Schritte und neun CUTs. Die Videothek reserviert in der normalen Auslage einen Platz für ein noch verfügbares Spezialitem. Zwölf Filme erlauben bis einschließlich Welle 10 drei neue Angebote. Die drei Elitefenster liegen in den Wellen 2–3, 5–6 und 8–10. Aufstellung und Angriff werden angezeigt.

`DirectorEnemies` verwaltet Gegnerrollen, kurzlebige Fallen und die angekündigten Gruppen ab Welle 4. Reguläre Einzelspawns setzen ab 38 anwesenden Gegnern aus. Splitter haben genau zwei Fragmente ohne EP oder Auszahlung. `DirectorRisk` besitzt den Zeitbruch und die Lawinen, einschließlich der einmaligen Teilung und der Katapultsperre. `DirectorProps` räumt Nachbilder, Netze, Puppen und die kleine Abrisskugel beim Szenen- oder Runwechsel auf. Nachbilder erzeugen keine weiteren Nachbilder. Ein Gegner kann nur einmal als Puppe angeworben werden. Der Shield Bearer deckt eine erkennbare Richtung und dreht in Intervallen nach. Crosswind gewährt nach scharfem Einlenken ein kurzes Tempofenster, auch bei vollem WASD.

### Reguläre Runs

971 gezielte Prüfungen in zehn Headless-Suiten bestanden. Zusätzlich erreichten alle drei Figuren Welle 10 mit Käufen und ohne Hilfszustände. Die Eingaben wurden pro festem Spielschritt über dieselben Simulationsmethoden wie im Spiel eingespeist. Seed, Filmfolgen, Kaufreihenfolge und Schrittzeiten stehen in `build/director-playthrough-test-v0.6.log`. Alle drei Runs nutzten Seed 2590. Die drei Spezialitems waren jeweils in den ersten drei CUTs bezahlbar.

| Figur | Ausgelöste Kombination | LP am Ziel |
| --- | --- | ---: |
| Echo | 26 Déjà-Vu-Nachbilder beim Zeitbruch mit Butterfly Effect zerstört, insgesamt 64 detonierte Kopien. Broken Timeline verlängerte den Bruch. | 21 |
| Knox | 17 Lawinen erreichten 15 Gefangene. Zehn Critical-Mass-Lawinen teilten sich mit Bowling Alley und Beyond Gravity in zwei Erben mit Sog. | 21 |
| Roxy | 79 Gegner aus Spiderweb als Puppen angeworben, 194 Treffer von Puppen. Double Trouble lief zusätzlich mit. | 18 |

Die Wiederholung ohne Käufe erreichte das Ziel für Echo und Knox mit Seed 2590 und für Roxy mit Seed 17. Roxy erreichte bei mehreren anderen Seeds ohne Käufe mit derselben einfachen Route keinen Sieg. In der Kaufvariante nutzte sie First Aid in CUT 4 und 5.

Der grafische Director-Run erreichte per Tastatur und Maus den Abspann. Die Schrittfolge war für den Lauf beschleunigt. Die Screenshots in `build/screenshots-v0.6/` zeigen unter anderem Welle 10, Pause mit zehn Stunts, Abspann, Gegnerrollen sowie isolierte Knox- und Roxy-Aufstellungen. Die Leisten überdecken herausragende Arena-Effekte. Die getrennte X11-Laborabnahme bestand ebenfalls. Logs und Aufnahmen liegen in `build/director-visual-test-v0.6.log`, `build/visual-test-v0.6.log` und `build/screenshots-lab-v0.6/`.

### Lastmessung v0.6

Die Labor-Referenzlast verwendet wie v0.5 Seed 2590, je 180 Schritte Vorlauf und 360 Messschritte. Die Vergleichswerte stammen aus den vorhandenen v0.5-Messungen und der Wiederholung auf dem installierten Linux-/X11-System. Die Werte zeigen p95 pro Schritt beziehungsweise gerendertem Bild in Millisekunden. Rohdaten liegen in `build/benchmark-headless-v0.6.csv` und `build/benchmark-rendered-v0.6.csv`.

| Gegner / Projektile | Echo B headless / X11 | Knox F headless / X11 | Roxy F headless / X11 |
| --- | ---: | ---: | ---: |
| 50 / 100 | 0,514 → 0,581 / 3,111 → 2,898 | 0,511 → 0,549 / 3,642 → 3,326 | 0,532 → 0,578 / 5,152 → 3,341 |
| 150 / 500 | 2,223 → 2,134 / 7,056 → 7,353 | 2,105 → 2,181 / 7,211 → 7,418 | 2,639 → 2,372 / 6,598 → 7,182 |

Als neue Spiellast lag Welle 10 mit Käufen headless bei 0,366 ms für Echo, 0,739 ms für Knox und 0,488 ms für Roxy. Die Spitzenbestände der jeweiligen Messung waren 14/43, 38/32 und 19/11 Gegner/Projektile. Zum Vergleich lag Welle 5 in v0.5 ohne Käufe bei 0,196 ms, 0,240 ms und 0,369 ms. Die letzten 360 Schritte des gerenderten Runs lagen bei 3,498 ms und maximal 16 Gegnern und 40 Projektilen. In v0.5 waren es 2,621 ms bei maximal 5 Gegnern und 27 Projektilen. Die Wellenmessungen bilden unterschiedliche Mengen an Gegnern, Stunts und Ausrüstung ab.

### Exporte

Die eingebetteten x86_64-Exporte aus den vorhandenen Godot-4.8-Vorlagen liefen je 120 Frames. Linux startete headless und unter X11. Windows startete mit Fenster über Wine 10.0 und meldete wie v0.5 die fehlende WinRT-Funktion `CreateDispatcherQueueController` sowie den nicht abfragbaren SDR-Weißwert. Alle drei Starts endeten regulär. Natives Windows und ein physisches Gamepad wurden nicht geprüft.

Die seinerzeit geprüften Dateien liegen ab v0.6.1 archiviert in `build/v0.6-original/`. Die Liste `build/sha256sums-v0.6.txt` verweist auf diese archivierten Dateien. Aus dem Checkout prüft `(cd build && sha256sum -c sha256sums-v0.6.txt)` beide Dateien. Die v0.5-Kandidaten liegen mit eigener Prüfsummenliste in `build/v0.5/`.

## Abnahme v0.5

Der Director’s Cut startet über `director-cut.tscn`. `DirectorRun` verwaltet Zeitfenster, Auswahl, Preiszustand und Fortschritt. Der Kampfsimulator nutzt den festen 60-Hz-Schritt und das vorhandene Kollisionsraster. Die Filmregeln, Risikozustände, Level-Schauplätze und Elite-Zeitpläne liegen in eigenen Skripten. Das Labor lädt weiterhin `arena.tscn` mit eigenen Einstellungen.

- 709 gezielte Prüfungen in den Arena-, Figuren- und Director-Suiten bestanden. Zusätzlich erreichten Echo, Knox und Roxy mit Seed 2590 nach jeweils 9.000 regulären Simulationsschritten den Sieg ohne Kauf. Sie beendeten den Lauf mit 8, 12 und 5 LP. Ein weiterer Echo-Lauf erreichte den Sieg mit drei Käufen und einem Neuwürfeln. Die Eingabesequenz und Ergebnisse liegen in `tests/director-playthrough-test.gd` und `build/director-playthrough-test-v0.5.log`.
- Die erste Elite wurde in der isolierten Welle-2-Probe ab dem tatsächlichen Eintritt mit Bewegung und Kernangriffen in 163, 235 und 403 Schritten besiegt. Echo, Knox und Roxy blieben dabei bei 10, 11 und 12 LP. Zusätzliche Proben decken beide Angriffsmuster, neun Seeds, Fangschutz, Auszahlung und CUT bei lebender Elite ab.
- Die X11-Abnahmen für Director’s Cut und Labor endeten mit null Fehlern. Der grafische Run nutzte Tastatur und Maus für Bewegung, Überladen, Pause, Auswahl und Kauf. Die Aufnahmen von Besetzung, Filmwahl, Kampf, Risiken, Levelwahl, Schauplatz, Videothek, Elite und Abspann liegen in `build/screenshots-v0.5/`. Die Knox- und Roxy-Aufnahmen verwenden gezielte Kampfaufstellungen. Der Spielablauf im grafischen Run wurde über reguläre Eingaben bei beschleunigter Schrittfolge geprüft. Das Laborprotokoll und seine Aufnahmen liegen in `build/visual-test-v0.5.log` und `build/screenshots-lab-v0.5/`.
- Godot 4.8 Standard baute Linux und Windows x86_64 aus demselben lokalen Stand. Der Linux-Kandidat lief 120 Frames headless und 120 Frames unter X11. Der Windows-Kandidat lief 120 Frames unter Wine mit Fenster und regulärem Exit. Wine meldete wie in v0.4 eine nicht implementierte WinRT-Funktion und einen nicht abfragbaren SDR-Weißwert. Natives Windows und ein physisches Gamepad bleiben offen.
- Die geprüften Kandidaten liegen in `build/linux/rewind-riot.x86_64` und `build/windows/Rewind Riot.exe`. Die Prüfsummen in `build/sha256sums-v0.5.txt` stimmen nach Übernahme mit beiden Dateien überein. Die vorherigen Exporte sind unter `build/v0.4/` archiviert.

### Lastmessung v0.5

Das Labor verwendete die v0.4-Referenzlasten 50/100 und 150/500, Seed 2590, je 180 Schritte Vorlauf und 360 Messschritte. Gemessen wurde mit `--representative` am Benchmarkskript auf derselben Linux-/X11-Umgebung. Die Tabelle zeigt p95 pro Simulationsschritt beziehungsweise gerendertem Bild in Millisekunden. Einzelne Werte schwanken zwischen den Messreihen.

| Gegner / Projektile | Echo B headless / X11 | Knox F headless / X11 | Roxy F headless / X11 |
| --- | ---: | ---: | ---: |
| 50 / 100 | 0,444 → 0,514 / 2,953 → 3,111 | 0,466 → 0,511 / 3,509 → 3,642 | 0,481 → 0,532 / 3,154 → 5,152 |
| 150 / 500 | 1,805 → 2,223 / 6,516 → 7,056 | 2,215 → 2,105 / 7,725 → 7,211 | 2,043 → 2,639 / 6,971 → 6,598 |

Die letzte Welle der vollständigen Director-Prüfung mit fünf Stunts hatte headless p95 von 0,196 ms für Echo, 0,240 ms für Knox und 0,369 ms für Roxy. Der gerenderte Echo-Run lag in den letzten 360 Schritten von Welle 5 mit gekauftem Lauftempo, mehreren aktiven Stunts und sichtbarem Level-Schauplatz bei 2,621 ms p95. Der Spitzenbestand in dieser Stichprobe war 5 Gegner und 27 Projektile. Die Rohdaten stehen in `build/benchmark-headless-v0.5.csv`, `build/benchmark-rendered-v0.5.csv`, `build/director-playthrough-test-v0.5.log` und `build/director-visual-test-v0.5.log`.

## Abnahme v0.4

Die Prüfbefehle stehen im [README](../README.md). Der Vergleichsstand ist `85ace4b` auf `v0.3.x`.

- Pile-Up sammelt im X11-Lauf eine Gruppe von 20 Gegnern. Die Tastenfolge D → W+D → W löst sie in der alten Richtung ab. Die rollende Gruppe zieht einen Schützen mit. Knox läuft zwei Flanken an, lenkt beide Male um und räumt an der rechten Wand alle 21 Gegner ab. Er bleibt bei 8/8 LP. Ergänzende Simulationsprüfungen decken Anlaufen, Flanke und Wand bei festem Lauftempo 40, 60 und 84 ab.
- Clothesline fängt im X11-Lauf vier Gegner, während Roxy mit gehaltener Leertaste die ortsfeste Kette durch Gegner zieht. Nach Loslassen werden alle vier abgeräumt. Die Eingabetests prüfen außerdem X, kurze Betätigung bei 0,25× Spieltempo, Loslassen im Labor, Fokusverlust, Figuren- und Moduswechsel, Tod und Neustart.
- Im regulären Seed-2590-Start besiegte Knox sechs Gegner in Welle 1 nach 346 Schritten. Roxy räumte vier Gegner mit der eingezogenen Leine in Welle 1 nach 284 Schritten ab. Die Aufnahmen mitten im Spiel liegen in `build/screenshots-v0.4/`.
- 79 Prüfungen für Arena und Eingabe, 58 für Knox und 48 für Roxy bestanden. Die grafische X11-Abnahme meldete 0 Fehler.
- Linux x86_64 lief headless und mit X11 jeweils 120 Frames. Windows x86_64 lief mit Fenster unter Wine 10.0 und beendete sich nach 120 Frames regulär. Wine meldete wie in v0.3 eine nicht implementierte WinRT-Funktion und einen nicht abfragbaren SDR-Weißwert. Natives Windows und ein physisches Gamepad bleiben offen.
- Die seinerzeit geprüften Exporte wurden bei v0.5 nach `build/v0.4/linux/rewind-riot.x86_64` und `build/v0.4/windows/Rewind Riot.exe` archiviert. Die Prüfsummen der damaligen Ausgabepfade stehen in `build/sha256sums-v0.4.txt`.

### Lastmessung v0.4

Gemessen mit Godot 4.8 Standard auf demselben Linux-Rechner, Seed 2590, je 180 Schritte Vorlauf und 360 Messschritte. Die Referenz-CSV-Dateien `build/benchmark-headless-v0.3.csv` und `build/benchmark-rendered-v0.3.csv` stammen von `90588a2`. Spielcode, Projektkonfiguration und Messskript sind dort identisch mit der Ausgangsbasis `85ace4b`. Echo B, Knox D und Roxy D behalten Eingaben, Bestände und Trefferzahlen im Vergleich bei. Pile-Up löst die Lawine durch längere Laufabschnitte mit Haken aus. Clothesline hält die Kette in jedem 72-Schritte-Zyklus für 50 Schritte. Die F-Spalten zählen bei Knox die Wandtreffer und bei Roxy ausschließlich beim Einziehen verursachte Treffer.

| Gegner / Projektile | Echo B p95 vorher → nachher, headless / X11 (ms) | Knox D p95 vorher → nachher, headless / X11 (ms) | Roxy D p95 vorher → nachher, headless / X11 (ms) | Pile-Up p95 headless / X11 (ms) / Treffer | Clothesline p95 headless / X11 (ms) / Treffer |
| --- | ---: | ---: | ---: | ---: | ---: |
| 50 / 100 | 0,464 → 0,444 / 2,770 → 2,953 | 0,567 → 0,470 / 2,742 → 2,820 | 0,520 → 0,565 / 3,409 → 3,275 | 0,466 / 3,509 / 31 | 0,481 / 3,154 / 22 |
| 150 / 500 | 1,754 → 1,805 / 6,575 → 6,516 | 1,867 → 1,862 / 6,301 → 6,516 | 2,037 → 1,900 / 6,860 → 6,980 | 2,215 / 7,725 / 63 | 2,043 / 6,971 / 32 |
| 500 / 2000 | 7,381 → 7,723 / 19,582 → 18,205 | 7,086 → 9,518 / 19,773 → 19,788 | 7,916 → 7,458 / 19,839 → 20,164 | 7,330 / 19,437 / 42 | 7,013 / 20,514 / 111 |
| 1000 / 5000 | 17,629 → 20,363 / 39,719 → 40,700 | 17,923 → 18,265 / 41,671 → 42,781 | 17,214 → 19,018 / 42,905 → 44,275 | 17,369 / 41,113 / 49 | 17,961 / 42,687 / 120 |

Die neuen Varianten bleiben bei 50/100 und 150/500 unter 16,7 ms gerendertem p95. Ab 500/2.000 überschreiten beide dieses Budget im synthetischen Dauerlasttest. Die Messung erfolgte vor den abschließenden HUD-Texten und dem Rücksetzen des inaktiven Ankers beim Figurenwechsel. Die v0.4-Rohdaten liegen in `build/benchmark-headless-v0.4.csv` und `build/benchmark-rendered-v0.4.csv`.

## Abnahme v0.3

Geprüfter Spielstand `90588a2` auf `v0.3.x` mit Godot 4.8 Standard. Die Befehle stehen im [README](../README.md).

- 67 Prüfungen für Arena, Echo und Eingabe, 43 für Knox und 35 für Roxy bestanden. Die Kampfproben verwenden die reguläre Startwelle mit unveränderten Laborwerten und Seed 2590. Jede Knox- und Roxy-Variante erreichte lebend mindestens drei Kills. Die Versuche mit zurückweichenden Fernkämpfern bestanden mit jeder Knox-Variante.
- Der grafische X11-Lauf prüfte WASD, Echo-Kopien, Laborpause, Figurenauswahl, Variantenwechsel und Neustart. Knox B durchbrach mit einer Fähigkeitstaste eine gezielt aufgestellte Gruppe von 20 Gegnern bei 8/8 LP. Roxy A traf nach einem Richtungswechsel. Die Aufnahmen liegen in `build/screenshots-v0.3/`.
- Linux x86_64 lief headless sowie mit X11 jeweils 120 Frames. Windows x86_64 lief mit Fenster unter Wine 10.0 und beendete sich nach 120 Frames regulär. Wine meldete eine nicht implementierte WinRT-Funktion und einen nicht abfragbaren SDR-Weißwert. Natives Windows und ein physisches Gamepad bleiben offen.
- Beide Exporte verwenden die Standard-Exportvorlagen von Godot 4.8. Die Prüfsummen dieses Stands sind in `build/sha256sums-v0.3.txt` archiviert.

### Lastmessung v0.3

Vergleich zwischen `95086eb` und `90588a2` auf demselben Linux-Rechner und mit derselben Godot-Version. Jeder Lastfall nutzt Seed 2590, 180 Schritte Vorlauf und 360 Messschritte. Das Skript hält die Last durch Nachfüllen aufrecht. Echo A und B hatten vorher und nachher dieselben Bestände, Kopien und Echo-Schüsse. Knox D setzt die Schockwelle im selben Eingaberhythmus ein. Bei Roxy D hält Bewegung beide Kugeln im Umlauf. Die Trefferzahlen bestätigen wirksame Angriffe in jeder Laststufe.

| Gegner / Projektile | Echo B headless / X11 (ms) | Knox D headless / X11 (ms) | Roxy D headless / X11 (ms) | Treffer Knox D vorher → nachher | Treffer Roxy D |
| --- | ---: | ---: | ---: | ---: | ---: |
| 50 / 100 | 0,410 → 0,464 / 2,871 → 2,770 | 0,471 → 0,567 / 2,574 → 2,742 | 0,520 / 3,409 | 27 → 48 | 49 |
| 150 / 500 | 1,735 → 1,754 / 6,425 → 6,575 | 1,755 → 1,867 / 6,428 → 6,301 | 2,037 / 6,860 | 51 → 117 | 129 |
| 500 / 2000 | 6,908 → 7,381 / 20,301 → 19,582 | 6,762 → 7,086 / 19,153 → 19,773 | 7,916 / 19,839 | 268 → 447 | 472 |
| 1000 / 5000 | 16,520 → 17,629 / 40,037 → 39,719 | 16,224 → 17,923 / 41,252 → 41,671 | 17,214 / 42,905 | 555 → 808 | 1093 |

Die Zeitspalten zeigen p95 pro Simulationsschritt beziehungsweise pro gerendertem Bild im Lasttest. Bei 50/100 und 150/500 bleibt der gerenderte p95 aller gemessenen Varianten unter dem Budget von 16,7 ms für 60 Bilder/s. Ab 500/2.000 überschreitet er das Budget. Die CSV-Dateien liegen unter `build/benchmark-headless-v0.3.csv` und `build/benchmark-rendered-v0.3.csv`. Die Referenzdateien tragen zusätzlich den Suffix `-before`.

## Historische Abnahme v0.2

Die Befehle stehen im [README](../README.md). In v0.2 bestanden 56 Prüfungen für Arena, Echo und Eingabe, 24 für Knox und 29 für Jinx. Der grafische X11-Test prüfte die Arena mit WASD und Autoziel, Laborpause, Auswahl aller Echo- und Jinx-Varianten per Maus, Figurenwechsel per Maus und Funktionstaste, Fähigkeitsaktionen und unmittelbaren Neustart. Die Screenshots werden in das an den Test übergebene Verzeichnis geschrieben.

Kampftests mit Standardparametern verfolgen Gegner mit Autoziel und benutzen die jeweilige Fähigkeit. Bei Seed 2590 gelang der erste Fähigkeitstreffer für Knox A, B, D und E in Welle 1 und für Domino in Welle 2. Jinx' Doppelbeute füllte in Welle 2 beide Plätze und traf mit der Kombi. A, C, D und E trafen schon in Welle 1. Gezielte Tests decken zusätzlich minimale Knox-Geschwindigkeit, Wand, Dash-Treffer trotz vorangegangener Schüsse, Domino über das Raster, Jinx' Raubreichweite, tödlichen Kontakt bei Tausch sowie Wechsel und Neustart ab.

## Lastmessung der Graybox v0.2

Vorher auf `84d1008` und nachher mit den drei Figuren auf demselben Linux-Rechner und derselben Godot-4.8-Version gemessen. Die Echo-Zeilen behalten Seed, Ziele, Schritte und Eingaben der Referenz bei. Gegner- und Projektilbestände stimmten in den Echo-Vergleichsläufen überein. Für Knox D und Jinx E fordert das Skript zusätzlich alle 56 Schritte die Fähigkeit an. Es zählt eingesetzte Fähigkeiten und gelandete Treffer und meldet einen Fehler, falls ein Lastfall ohne Fähigkeitstreffer endet.

| Gegner / Projektile | Echo | Headless p95 vorher → nachher (ms) | Gerendert p95 vorher → nachher (ms) |
| --- | --- | ---: | ---: |
| 50 / 100 | A | 0,466 → 0,502 | 2,527 → 2,828 |
| 50 / 100 | B | 0,459 → 0,421 | 2,793 → 3,210 |
| 150 / 500 | A | 1,781 → 1,727 | 6,787 → 6,499 |
| 150 / 500 | B | 1,647 → 1,747 | 6,157 → 8,419 |
| 500 / 2000 | A | 7,327 → 8,048 | 17,754 → 17,990 |
| 500 / 2000 | B | 8,022 → 7,248 | 17,346 → 17,321 |
| 1000 / 5000 | A | 15,261 → 16,517 | 37,887 → 37,975 |
| 1000 / 5000 | B | 16,478 → 16,950 | 37,174 → 39,463 |

| Gegner / Projektile | Variante | Aktionen / Fähigkeitstreffer | Headless p95 (ms) | Gerendert p95 (ms) |
| --- | --- | ---: | ---: | ---: |
| 50 / 100 | Knox D | 6 / 27 | 0,427 | 2,882 |
| 50 / 100 | Jinx E | 6 / 52 | 0,411 | 3,156 |
| 150 / 500 | Knox D | 6 / 51 | 1,695 | 6,636 |
| 150 / 500 | Jinx E | 6 / 113 | 1,908 | 5,542 |
| 500 / 2000 | Knox D | 6 / 268 | 7,032 | 18,968 |
| 500 / 2000 | Jinx E | 6 / 351 | 7,218 | 18,584 |
| 1000 / 5000 | Knox D | 6 / 555 | 17,022 | 41,547 |
| 1000 / 5000 | Jinx E | 6 / 1006 | 19,856 | 40,382 |

Der gerenderte p95 liegt in den beiden niedrigeren Laststufen unter 16,7 ms. Ab 500 Gegnern und 2.000 Projektilen überschreitet er in diesen synthetischen Lastproben das Zeitbudget für 60 Bilder pro Sekunde. Die lokalen CSV-Dateien liegen unter `build/benchmark-headless-v0.1.csv`, `build/benchmark-rendered-v0.1.csv`, `build/benchmark-headless-v0.2.csv` und `build/benchmark-rendered-v0.2.csv`.

### Paket- und Geräteprüfung v0.2

- Linux x86_64 in `build/linux/rewind-riot.x86_64` lief mit und ohne Fenster jeweils 120 Frames.
- Windows x86_64 in `build/windows/Rewind Riot.exe` lief unter Wine 10.0 mit Fenster bis zum regulären Ende.
- Beide Exporte verwenden die Standard-Exportvorlagen von Godot 4.8. `build/sha256sums.txt` enthält die geprüften Prüfsummen.
- Natives Windows und ein physisches Gamepad bleiben offen. Die Eingabetests simulieren Steuerkreuz und Schultertasten.

## Historische Referenz der Echo-Graybox v0.1

Gemessen am 29.12.2026 unter Linux x86_64 mit AMD FX-8350 und NVIDIA GeForce GTX 980 Ti. Godot 4.8 Stable Standard (`6b1d9928d`), grafisch X11/OpenGL Compatibility bei 1280 × 720 Fenstergröße und ausgeschaltetem VSync. Der Editor-Build führt jeweils das gleiche Messskript aus.

- Seed 2590. Pro Lastfall und Modus 180 Schritte Vorlauf und 360 Messschritte. Eingaben wiederholen vier Richtungen in Abschnitten von 30 Schritten samt dazu quer gerichteter Schüsse. B hat zwei Echo-Kopien mit 0,75 s Abstand.
- Der Test füllt Gegner und Projektile vor jedem Schritt mindestens auf die Zielzahlen auf. Kampf, Kollisionen und neue Schüsse laufen im gemessenen Schritt weiter. Zur Vergleichbarkeit bleiben Wellen ausgeschaltet und die Lebenspunkte werden vor jedem Schritt aufgefüllt. Das ist ein künstlicher Dauerlasttest.
- »Aktiv« enthält die Spanne über die Bestände am Anfang und Ende jedes Schritts. Die Rohdaten führen auch den Mittelwert nach der Simulation. B zeigte in allen Messläufen zwei aktive Kopien und 48 Echo-Schüsse pro Probe.
- Headless misst den Simulationsschritt. Gerendert misst das Zeitintervall vom Start des Schritts bis Godots Ende des Bildaufbaus (`frame_post_draw`). Das entspricht im Test einem Simulationsschritt pro Bild. Die Spalte »Dauer« enthält die gesamte Stichprobe einschließlich Auffüllen und Schleifenarbeit. Prozessspeicher (RSS) und statischer Godot-Speicher wurden am Ende der Stichprobe gelesen.

### Finale Messwerte

**Headless**

| Ziel G/P | Echo | Gegner aktiv | Projektile aktiv | Dauer (s) | Mittel (ms) | p95 (ms) | Godot / RSS (MiB) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| 50/100 | A | 46–50 | 93–102 | 0.145 | 0.387 | 0.459 | 44.3 / 129.0 |
| 50/100 | B | 47–50 | 93–103 | 0.133 | 0.355 | 0.406 | 44.3 / 129.1 |
| 150/500 | A | 137–150 | 471–500 | 0.592 | 1.561 | 1.735 | 44.6 / 129.1 |
| 150/500 | B | 136–150 | 476–500 | 0.587 | 1.552 | 1.644 | 44.6 / 129.1 |
| 500/2000 | A | 451–500 | 1914–2000 | 2.238 | 5.852 | 6.326 | 45.6 / 129.1 |
| 500/2000 | B | 450–500 | 1900–2000 | 2.388 | 6.231 | 7.705 | 45.6 / 129.1 |
| 1000/5000 | A | 888–1000 | 4795–5000 | 5.643 | 14.675 | 15.670 | 47.5 / 130.5 |
| 1000/5000 | B | 878–1000 | 4795–5000 | 5.636 | 14.629 | 15.567 | 47.5 / 130.5 |

**Gerendert**

| Ziel G/P | Echo | Gegner aktiv | Projektile aktiv | Dauer (s) | Mittel (ms) | p95 (ms) | Godot / RSS (MiB) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: |
| 50/100 | A | 46–50 | 93–102 | 0.665 | 1.819 | 2.556 | 53.9 / 234.9 |
| 50/100 | B | 47–50 | 93–103 | 0.770 | 2.112 | 2.931 | 53.9 / 234.9 |
| 150/500 | A | 137–150 | 471–500 | 1.825 | 4.960 | 5.826 | 54.3 / 235.0 |
| 150/500 | B | 136–150 | 476–500 | 1.854 | 5.042 | 5.986 | 54.4 / 234.7 |
| 500/2000 | A | 451–500 | 1914–2000 | 5.954 | 16.103 | 17.565 | 55.7 / 239.1 |
| 500/2000 | B | 450–500 | 1900–2000 | 5.930 | 16.041 | 17.877 | 55.7 / 239.3 |
| 1000/5000 | A | 888–1000 | 4795–5000 | 12.711 | 34.194 | 37.152 | 58.2 / 247.1 |
| 1000/5000 | B | 878–1000 | 4795–5000 | 13.176 | 35.459 | 37.549 | 58.2 / 247.2 |

### Vorher und nachher bei 1.000 Gegnern und 5.000 Projektilen

| Laufmodus | Echo | Mittel vorher → nachher (ms) | p95 vorher → nachher (ms) |
| --- | --- | ---: | ---: |
| Headless | A | 18.158 → 14.675 | 20.248 → 15.670 |
| Headless | B | 17.592 → 14.629 | 18.967 → 15.567 |
| Gerendert | A | 37.393 → 34.194 | 39.733 → 37.152 |
| Gerendert | B | 38.946 → 35.459 | 42.785 → 37.549 |

In den vier Lastfällen stimmen die aktiven Mengen vor und nach der Anpassung je Variante überein. Bei 500/2.000 und 1.000/5.000 überschreitet der gerenderte p95 das Zeitbudget von 16,7 ms für 60 Bilder/s. Bei der höchsten Last überdecken sich viele Markierungen. Eigene Figur und Kopien sind noch farblich erkennbar, einzelne Geschosse und Gegner sind in dichten Bereichen schwer zu verfolgen. Die Messung liefert keine Aussage zum Spielspaß.

Lokale Rohdaten stehen unter `build/benchmark-headless.csv`, `build/benchmark-rendered.csv` sowie in `build/benchmark-headless-before.csv` und `build/benchmark-rendered-initial.csv`.

### Paket- und Geräteprüfung v0.1

- 47 automatische Prüfungen bestanden. Der grafische Szenentest unter Linux/X11 endete ebenfalls erfolgreich.
- Linux x86_64 und Windows x86_64 wurden mit den offiziellen Godot-4.8-Standard-Exportvorlagen gebaut. Beide finalen Dateien stimmen mit `build/sha256sums.txt` überein.
- Der Linux-Export lief aus seinem Ausgabeordner headless und mit Fenster je 120 Frames. Der Windows-Export lief unter Wine 10.0 mit Fenster bis zum regulären Ende. Wine meldete beim Start eine nicht implementierte WinRT-Funktion und einen nicht abfragbaren SDR-Weißwert.
- Offen bleiben der Lauf auf nativem Windows und der Test mit einem physischen Gamepad. Der Test der InputMap-Aktionen über simulierte Steuerkreuzereignisse ersetzt die Hardwareprüfung nicht.
