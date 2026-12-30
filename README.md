# KartVR

VR-Kartrennen im Fantasy-Stil mit echten Oberflächen für die Meta Quest 3, gebaut mit Godot 4.7. 40 Strecken in zehn Pokalen, 28 Figuren, sechs Karts und drei Motorräder, 12 Items mit zwei Plätzen, Driften, Windschatten, bis zu 12 Fahrer, Teamrennen 6 gegen 6, Grand Prix und Computergegner in drei Stufen. In Passagen wird das Auto zum Flugzeug, U-Boot oder Jetski.

## Starten

`project.godot` in Godot 4.7 öffnen und F5 drücken. Ohne VR-Brille startet ein Testmodus am Bildschirm.

| | Quest-Controller | Tastatur |
|---|---|---|
| Lenken | Lenkrad mit Grip greifen, eine oder zwei Hände | A/D oder ←/→ |
| Hoch und runter (Flugzeug, U-Boot) | Lenkrad zu sich ziehen oder wegdrücken, oder Daumenstick | R und F |
| Gas | Trigger hinten rechts | W oder ↑ |
| Bremse, dann rückwärts | Trigger hinten links, auch A oder X | S oder ↓ |
| Driften | B oder Y halten und einlenken, loslassen für den Schub | Umschalt |
| Item greifen | Grip am gelben Ring neben dem Lenkrad, es vibriert kurz, wenn die Hand nah genug ist | |
| Item werfen oder benutzen | mit Schwung in irgendeine Richtung werfen und Grip loslassen, alles ohne Wurf wirkt beim Loslassen | Leertaste vorne, X hinten |
| Trick im Sprung | B oder Y drücken, solange das Fahrzeug in der Luft ist | Umschalt |
| Hupe | Daumenstick eindrücken | H |
| Genau zielen | Hand ruhig halten: ein Bogen zeigt die Landestelle, dann Grip loslassen | |
| Menü | Menü-Taste (B und Y schließen es nur) | Esc, Pfeiltasten, Enter |

Wer das Lenkrad hält, dessen Hand klebt daran, auch wenn die echte Hand abrutscht. Erst Grip loslassen löst sie.

## Im Browser spielen

Dasselbe Spiel läuft auch im Browser, mit Online-Mehrspieler und Sprachchat. Es ist der echte Godot-Export, Strecken, Fahrgefühl und Regeln kommen aus denselben Skripten.

```bash
npm ci --prefix web
web/bauen.sh
npm start --prefix web
```

Danach läuft es auf `http://localhost:8080`. Zum Bauen braucht es Godot 4.7.2 mit den Web-Exportvorlagen und Node ab 20. Heißt das Programm nicht `godot`, zeigt die Umgebungsvariable `GODOT` darauf.

**Ins Netz stellen:** Der Server (`web/server.js`) muss mit laufen, reiner Dateispeicher wie GitHub Pages reicht nicht. Mikrofon und Spiel verlangen `https`.

[![Auf Render starten](https://render.com/images/deploy-to-render-button.svg)](https://render.com/deploy?repo=https://github.com/Ballergames67/KartVR/tree/claude/web-port)

1. Auf den Knopf klicken und bei Render anmelden, zum Beispiel mit GitHub.
2. Einen Namen eingeben und bestätigen. Der erste Bau dauert einige Minuten.
3. Oben auf der Seite des Dienstes steht danach die Adresse, `https://kartvr-….onrender.com`. Die bekommen alle Mitspieler.

Kostenlos gibt es dort 5 GB Datenverkehr im Monat. Das reicht für etwa 40 erste Aufrufe, danach kommt das meiste aus dem Zwischenspeicher des Browsers. Sind sie verbraucht und ist keine Zahlungsart hinterlegt, ruht der Dienst bis zum nächsten Monat. Nach 15 Minuten ohne Besuch schläft er ein, der nächste Aufruf dauert dann etwa eine Minute.

Das `Dockerfile` läuft auch bei jedem anderen Anbieter, der Container startet und WebSockets durchlässt. Nur mal eben mit Freunden: `cloudflared tunnel --url http://localhost:8080` gibt dem eigenen Rechner eine https-Adresse, ohne Anmeldung und ohne Datengrenze von Render.

**Zusammen fahren:** „Koop“, dann „Lobby eröffnen“. Die anderen sehen die Lobby in der Liste, tippen den fünfstelligen Code ein oder öffnen den Link von „Einladung kopieren“. Browser und Brillen-App können nicht zusammen fahren, weil Browser kein UDP dürfen.

**Sprachchat:** Beim Betreten der Lobby fragt der Browser nach dem Mikrofon. In der Lobby und beim Ergebnis hört jeder jeden. Im Rennen ist man bis 8 m voll zu hören, wird dann leiser und ist ab 70 m still, die Stimme kommt aus der Richtung des Karts. Wer spricht, dessen Name leuchtet grün. **M** schaltet das eigene Mikrofon stumm, in den Einstellungen gibt es „Mikrofon“ (aus, immer an, Taste **V** halten) und „Stimmen“ (Lautstärke). In der Lobby schaltet ein Klick auf einen Mitspieler ihn für einen selbst stumm.

**VR im Browser:** Mit Brille erscheint oben rechts „In VR spielen“. Das Menü öffnet dort der linke Daumenstick, weil die Menü-Taste dem Browser gehört. Die Hupe liegt auf dem rechten.

| Datei | Aufgabe |
|---|---|
| `web/server.js` | liefert das Spiel aus, führt die Lobbys, leitet Pakete weiter, wenn zwei Browser keine direkte Leitung schaffen |
| `web/kartnetz.js`, `scripts/web_peer.gd` | direkte Leitungen zwischen allen Spielern (WebRTC) anstelle von ENet |
| `web/kartstimme.js`, `scripts/voice.gd` | Sprachchat |
| `web/kartlader.js`, `web/pakete.mjs`, `scripts/web.gd` | Modelle und Lieder laden erst mit der Strecke |
| `web/seite.html` | die Seite rund um das Spiel |
| `shaders/farbe.gdshaderinc` | gleicht die Farben zwischen den beiden Renderern an |

Hinter sehr strengen Routern läuft alles über den Server. Wer das vermeiden will, trägt in `ICE_SERVERS` einen eigenen TURN-Server ein. Mit `?relais` in der Adresse lässt sich der Weg über den Server erzwingen.

Nach neuen Modellen oder Strecken einmal `godot --headless --path . --xr-mode off --fixed-fps 60 -s tools/web_pakete.gd` aufrufen, das schreibt `web/pakete.json` neu. `npm test --prefix web` prüft den Server.

## Flugzeug, U-Boot, Jetski

Auf jeder Strecke führen zwei oder drei Passagen durch ein Portal. Dahinter verwandelt sich das Fahrzeug, am Ausgangsportal wird es wieder zum Auto. Gegner und Mitspieler verwandeln sich mit.

| | Wo | Besonderheit |
|---|---|---|
| Flugzeug | über Schluchten, Meer und Wolken | hoch und runter steuern, goldene Ringe geben Schub |
| U-Boot | unter Wasser, in einer Sauerstoffblase | auftauchen und abtauchen, türkise Ringe geben Schub, Töne klingen dumpf |
| Jetski | auf Wasser, Lava, Milch, Sternenstaub | über Rampen springen, die Landung gibt Schub, dazu Turbofelder |

In Passagen stürzt niemand ab, der Rand ist weich. Geworfene Items folgen dort der Höhe des nächsten Fahrers.

Wo die Passagen liegen, steht in `scripts/track_extras.gd`, die Regeln in `scripts/ride.gd`, die Umgebung in `scripts/ride_world.gd`, die Verwandlung in `scripts/morph.gd`. Bögen, Girlanden, Riesenfiguren und fliegende Schwärme je Strecke stehen in `scripts/decor.gd`. Jede Strecke hat dort auch ihren eigenen Prachtbogen (`bogen_<id>`) und einen Riesen (`riese_<id>`), die ihren Platz selbst suchen.

## Strecken mit Höhe, Gefahren und Abkürzungen

**Verlauf:** Alle Strecken haben Hügel, Senken und eigene Tunnel (`scripts/track_shapes.gd`, `tunnels.gd`). Wo es passt, kommen Loopings, Wendeln, Trichter und Steilkurven dazu (`stunt.gd`, `stunt_world.gd`).

**Gefahren:** Auf jeder Strecke bewegen sich eigene Hindernisse, vom Räumboot bis zur Riesenaxt. Sie laufen nach der Rennzeit und sind deshalb bei allen Mitspielern gleich, ein Treffer kostet eine Sekunde (`hazards.gd`).

**Abkürzungen:** Auf 37 Strecken gibt es unauffällige Nebenwege (`cut.gd`, `cut_world.gd`). Schmale Stege verlangen sauberes Lenken, über Sprünge kommt nur, wer einen Turbo zündet, und im Schlamm bleibt ohne Turbo fast stehen, wer hineinfährt. Schub aus Drift, Windschatten oder Regenbogen reicht für die Sprünge nicht.

## Spielarten

Das Hauptmenü fragt zuerst: Solo oder Koop. Danach:

- **Einzelrennen:** jeder gegen jeden auf einer Strecke oder Zufall.
- **Teamrennen:** Rot gegen Blau, 1 gegen 1 bis 6 gegen 6. Computergegner füllen auf. Jeder Platz bringt Punkte (15, 12, 10, 9 ... 1), Teamkollegen trifft man nicht.
- **Grand Prix:** mehrere Strecken nacheinander, die Punkte zählen zusammen, auf Wunsch auch in Teams. Zehn Pokale mit je vier Strecken, dazu ein Zufalls-Pokal.

Unter „Fahrer wählen“ stehen Figur und Fahrzeug. Karts sind etwas schneller, Motorräder beschleunigen besser und lenken enger. Innerhalb der Karts und der Motorräder unterscheidet sich nur das Aussehen.

In den Einstellungen: Gegen Übelkeit, starke Hand, Lenkgefühl, Werfen mit Schwung oder nur zielen, Zielhilfe, Rückspiegel, Musik, Geräusche, Sitz ausrichten.

## Klassen

Wie in Mario Kart bestimmt die Klasse, wie schnell alle fahren. Die Reifen halten dabei kaum besser, also muss man in den schnellen Klassen vor engen Kurven bremsen oder driften.

| Klasse | Höchsttempo Kart | frei |
|---|---|---|
| 50 ccm | 18,7 m/s | immer |
| 100 ccm | 22 m/s | immer |
| 150 ccm | 26 m/s | immer |
| Spiegel | 26 m/s, alle Strecken seitenverkehrt | nach Gold in allen zehn Pokalen mit 150 ccm |
| 200 ccm | 30,8 m/s | nach Gold in allen zehn Pokalen mit 50, 100 und 150 ccm |

Gewählt wird sie oben auf der Seite mit den Pokalen und Strecken oder in der Zeile „Klasse“. Ein gesperrter Knopf verrät beim Antippen, wie viel Gold noch fehlt. Der Zufalls-Pokal zählt fürs Freispielen nicht. Wer nicht warten will, stellt in den Einstellungen „Klassen“ auf „Alle frei“.

Die Klasse ist unabhängig von der Stufe, die bestimmt, wie klug die Gegner fahren. Medaillen und Bestzeiten zählen je Klasse, ältere gelten als 100 ccm. Im Mehrspieler entscheidet der Host, die Gäste dürfen auch in einer Klasse mitfahren, die sie selbst noch nicht frei haben.

Drift-Schub, Turbo, Regenbogen und Rakete bringen in jeder Klasse gleich viel zusätzlich. Alle Tempoangaben in dieser Datei und in den Skripten gelten für 100 ccm, umgerechnet wird in `scripts/speed_class.gd`. Gespiegelt wird in `scripts/track_list.gd` (`_mirrored`).

## Gegen Übelkeit

In den Einstellungen steht „Gegen Übelkeit“ mit drei Stufen. Voreingestellt ist Normal.

| | Aus | Normal | Stark |
|---|---|---|---|
| Horizont am Hang | kippt mit | bleibt waagerecht | bleibt waagerecht |
| Rand des Blickfelds bei viel Bewegung | frei | wird dunkler | wird früher und stärker dunkel |
| Schnellste Drehung pro Sekunde | 130° | 72° | 56° |
| Muster und Randsteine am Kart | scharf | bei Tempo weicher | bei Tempo noch weicher |
| Fahrtwind-Striche beim Turbo | ja | nein | nein |
| Wackeln des Fahrzeugs bei Treffern | voll | halb | kaum |

Das eigene Fahrzeug bleibt immer ganz sichtbar, es ist der ruhige Halt fürs Auge. Turbo, Bremsen und Bande wirken in allen Stufen weicher als in 0.4.
Umgesetzt in `scripts/comfort_view.gd`, `shaders/comfort.gdshader` und oben in `scripts/kart.gd`.

Wem schlecht wird: sofort Pause machen, nicht weiterspielen. Erst mit kurzen Runden auf flachen Strecken wie Tulpenmühlen oder Polarlichtsee wieder anfangen.

## Strecken

| Pokal | Strecken |
|---|---|
| Sonnen-Pokal | Sonnenwiese, Kirschblütenhain, Herbstwald, Tulpenmühlen |
| Wellen-Pokal | Palmenbucht, Korallenriff, Piratenbucht, Leuchtturmklippen* |
| Wüsten-Pokal | Oasenbasar, Pharaonengrab, Kaktuscanyon*, Goldgräbermine |
| Frost-Pokal | Frostgipfel, Gletscherspalte*, Polarlichtsee, Lebkuchendorf |
| Feuer-Pokal | Vulkanschlund, Drachenhort, Zwergenschmiede, Aschewald |
| Gipfel-Pokal | Adlerhorst*, Wolkenkloster*, Kristallhöhle, Wasserfallschlucht* |
| Stadt-Pokal | Neonstadt, Containerhafen, Hochhausdächer*, Rummelplatz |
| Abenteuer-Pokal | Dschungeltempel, Pilzwald, Dinotal, Geisterschloss |
| Traum-Pokal | Bonbontal, Spielzeugkiste, Frühstückstisch, Zauberbibliothek |
| Sternen-Pokal | Sternenbahn, Mondbasis, Saturnringe*, Galaxienwirbel* |

Auf den Strecken mit Stern fehlt stellenweise die Bande. Wer dort über die Kante fährt oder gestoßen wird, stürzt ab, das Bild wird kurz schwarz, und es geht in der Streckenmitte aus dem Stand weiter.

Neue Strecke: in `scripts/track_list.gd` einen Eintrag anhängen, das Aussehen steht in `scripts/track_looks.gd`. Neue Modelle kommen als Packung nach `models/` und brauchen einen Eintrag in `scripts/model_index.gd`.

## Mehrspieler

Bis zu 12 Fahrer. Freie Plätze füllt der Host mit Computergegnern. Eine Person ist der Host und wählt Spielart, Strecke, Klasse, Gegner, Stufe und Runden. Fahrzeug und Team wählt jeder selbst.

1. Host: Koop → Lobby eröffnen. Die Firewall-Frage von Windows für private Netzwerke erlauben.
2. Im selben WLAN erscheint die Lobby bei den anderen von selbst. Sonst: Adresse eingeben, die beim Host oben in der Lobby steht.
3. Der Host startet das Rennen. Wählt er einen Pokal, sehen alle in der Lobby dessen vier Strecken als Bilder.

Wer lange lädt, kommt nach, die anderen warten nicht endlos auf ihn. Bricht die Verbindung ab, gilt ein Fahrer nach 20 bis 30 Sekunden als weg. Öffnet man im Solo-Rennen das Quest-Menü, macht das Spiel von selbst Pause.

Übers Internet: Beide installieren ein VPN wie Tailscale oder ZeroTier und nutzen die VPN-Adresse des Hosts. Alternativ gibt der Host im Router UDP-Port 24565 frei.

Alle brauchen denselben Spielstand. Wer Netzwerknachrichten in `scripts/net.gd` ändert, erhöht dort `VERSION`.

Allein testen: in Godot im Menü Debug die Zahl der gestarteten Instanzen auf zwei stellen (englisch: Customize Run Instances) und als Adresse `127.0.0.1` eingeben.

## Driften und Windschatten

**Driften:** Ab etwa 36 km/h B oder Y halten und einlenken. Das Heck kommt herum und will von selbst immer weiter: Wer nur einschlägt, überdreht nach gut anderthalb Sekunden und verliert Schwung. Kurz vorher vibrieren die Controller. Mit leichtem Gegenlenken hält man den Winkel, und der Balken über der Anzeige füllt sich (blau, orange, violett). Je weiter das Heck steht, desto enger die Kurve: So lässt sich auch eine ganze Wendel am Stück driften. Loslassen gibt je nach Länge 0,5 bis 1,8 Sekunden Schub. Auf der Geraden lädt der Drift kaum, an der Bande endet er ohne Schub. Die Regeln stehen in `scripts/drift.gd`.

**Windschatten:** 4 Sekunden dicht hinter jemandem fahren (bis 13 Meter dahinter, höchstens 1,3 Meter versetzt) gibt 2 Sekunden lang einen kleinen Schub. Luftstreifen und ein grüner Balken zeigen, wie weit man ist.

Beide Schübe bringen 26 m/s, ein Turbo 31 m/s. Mit Schub, Turbo und Regenbogen greifen die Reifen stärker, damit man auch in engen Kurven auf der Straße bleibt, und man kann gleich weiterdriften. Steht das Heck dabei weit, bremst das den Turbo auf gut 26 m/s. Die Bremse wirkt auch während eines Turbos.

**Beschleunigung:** Unten zieht jedes Fahrzeug am stärksten. Aus dem Stand auf 20 m/s braucht ein Kart 1,6 Sekunden, ein Motorrad 1,2, mit Turbo oder Rakete sind es 0,4. Die Werte stehen oben in `scripts/racer.gd` (`TURBO_PULL` und die anderen) und gelten auch für Computergegner.

**Raketenstart:** Wer das Gas erst drückt, wenn im Countdown die 1 steht, schießt los. Zu früh gedrückt gibt es keinen Schub.

**Tricks:** In der Luft B oder Y drücken, also beim Jetski über Rampen und auf Abkürzungen mit Sprung. Das Fahrzeug dreht sich einmal, und die Landung gibt 1,7 Sekunden Schub statt 0,8 beim Jetski und 0,4 auf Abkürzungen. Computergegner können das auch.

**Rückmeldung:** Randsteine rattern in der Hand, der Fahrtwind wird mit dem Tempo lauter und im Windschatten noch lauter, und beim Überholen gibt es einen kurzen Ton.

## Bestzeiten

Das Spiel merkt sich je Strecke und Klasse die beste Runde und das beste Rennen je Rundenzahl, nur auf der eigenen Brille (`scripts/records.gd`, Datei `rekorde.cfg`). Eine neue Bestzeit steht im Ergebnis, bei mehreren Runden wird sie auch im Rennen gemeldet. Die Uhr läuft ab „LOS!“.

## Items

Jeder hat zwei Plätze. Benutzen lässt sich nur das vordere Item, das zweite rückt nach.

| Item | Wirkung |
|---|---|
| Rakete | fährt 1,6 bis 4,5 Sekunden von selbst und unverwundbar nach vorn, je weiter hinten gezündet, desto länger und schneller. Wer berührt wird, steht 1 Sekunde |
| Homing-Rocket | fliegt immer zum Ersten und lähmt ihn und alle im Umkreis von 6,5 Metern 1,5 Sekunden. Wen sie trifft, entscheidet sich erst 16 Meter vor dem Einschlag |
| Regenbogen | 7 Sekunden unverwundbar und 25 % schneller, Berührung lähmt andere 1 Sekunde |
| Turbo, Dreifach-Turbo | ein Schub oder drei. Der Halter zeigt, wie viele Raketen noch übrig sind |
| Magnet | klaut einem zufälligen Fahrer sein vorderes Item. Hat niemand eins, bleibt der Magnet |
| GPS | fährt 5 Sekunden sauber von selbst |
| Bowlingkugel | rollt geradeaus und prallt an Banden ab, weg nach 9 Abprallern oder dem ersten Treffer |
| Dynamit | fliegt weit, explodiert 1,5 Sekunden nach dem Aufprall, bei einem direkten Treffer sofort |
| Schutzblase | hält 5 Sekunden und fängt einen Treffer ab |
| Boxhandschuh | schlägt bis 11 Meter weit und stößt den Getroffenen zur Seite, auch in den Abgrund |
| Gewitterwolke | nach 2 Sekunden trifft der Blitz alle im Umkreis von 16 Metern: 5 Sekunden halb so groß und halb so schnell. In der Brille wirkt die Strecke dann doppelt so groß |
| Ölspur | 1 Sekunde lang fallen Lachen hinter das Fahrzeug, darin rutschen andere und werden langsamer |

Wer hinten liegt, bekommt eher Rakete, Regenbogen, Dreifach-Turbo und Homing-Rocket, wer führt, eher Schutzblase, Ölspur und Bowlingkugel. Die Gewichte stehen in `scripts/items.gd`.

**Warnungen:** Kommt von hinten eine Rakete, eine Homing-Rocket, ein Regenbogenfahrer oder eine Bowlingkugel, erscheint über der Anzeige ein Schild mit Item, Abstand und Seite. Je näher, desto schneller pulsiert und piept es.

## Musik

16 Stücke für die Strecken und eines fürs Menü. Welches Stück wo läuft, steht oben in `scripts/music.gd`. In der letzten Runde läuft es 16 % schneller. Die Noten stehen als Text in `music/*.noten`, die Schreibweise erklärt `tools/partitur.gd`. Das Werkzeug dazu:

```
godot --headless --path . --xr-mode off -s tools/noten.gd -- pruefen
```

- `pruefen` findet Schreibfehler und schräge Melodietöne
- `zeigen` malt die Noten als Bild nach `music/bilder`
- `anhoeren` rechnet das Stück und legt eine WAV-Datei in `music/bilder` ab
- `bauen` rechnet nur die Datei fürs Spiel

Dahinter kann ein Name stehen, zum Beispiel `anhoeren vulkanschlund`. Nach Änderungen an den Noten einmal `bauen` aufrufen.

## Aufbau

- `scripts/race.gd`: Rennleitung, Countdown, Platzierung, Treffer
- `scripts/net.gd`, `remote_racer.gd`: Mehrspieler, Lobby, Mitspieler
- `scripts/track_list.gd`: alle Strecken mit Verlauf, Farben, Licht und Deko
- `scripts/track.gd`: baut Straße, Bande, Brücken und Tunnel
- `scripts/scenery.gd`, `props.gd`: Landschaft und Deko-Modelle
- `scripts/toon.gd`, `shaders/`: gemeinsames Material mit den Oberflächen aus `shaders/flaechen.png`, Grundformen, Himmel, Wasser, Lava. `shaders/noise.res` erzeugt `tools/rauschen.gd`
- `scripts/kart_model.gd`, `kart_rig.gd`, `driver_rig.gd`, `characters.gd`: Fahrzeuge und Figuren
- `scripts/rear_view.gd`, `mirror.gd`: Rückspiegel. Er zeigt nur die einfachen Fassungen der Modelle
- `scripts/former.gd`: berechnete Formen wie Felsbögen, Pilze, Kristalle und Wolken
- `scripts/hud.gd`: Anzeige im Rennen
- `scripts/sounds.gd`: berechnete Geräusche
- `scripts/kart.gd`, `rival.gd`, `racer.gd`: Spieler, Gegner, Gemeinsames
- `scripts/speed_class.gd`: Klassen von 50 bis 200 ccm, Spiegel und was fürs Freispielen nötig ist
- `scripts/steering_wheel.gd`: greifbares Lenkrad und Motorradlenker mit Glättung, klebende Hände
- `scripts/comfort_view.gd`: ruhiger Rand gegen Übelkeit
- `scripts/hit_effect.gd`, `item_victim.gd`, `kart_effects.gd`: Wirkung bei Treffern, Schild, Turbo
- `scripts/music.gd`: spielt die Musik
- `scripts/items.gd`, `item_hands.gd`, `item_shot.gd`, `item_box.gd`, `item_models.gd`, `item_shapes.gd` (berechnete Modelle), `pull_beam.gd`, `storm_cloud.gd`, `oil_trail.gd`, `power_look.gd`: Items
- `scripts/drift.gd`, `autopilot.gd` (GPS und Rakete), `danger_watch.gd` (Warnschild und Balken): Fahren und Warnen
- `scripts/settings_menu.gd`, `ui_kit.gd`, `ui_shape.gd`, `ui_stage.gd`, `game_settings.gd`: Menü und Einstellungen

## Leistung auf der Quest 3

Ziel sind gleichmäßige 72 Bilder pro Sekunde. Version 0.7 lief auf zwei Quest 3 ohne spürbares Ruckeln, 0.8 ist auf der Brille noch nicht gemessen. Bei Version 0.6 hielt die Quest 3 das an 16 gemessenen Stellen auf 8 aufwendigen Strecken, der Grafikchip ist dabei zu 56 bis 95 % ausgelastet (am meisten in der Wasserfallschlucht). Für 90 Bilder reicht es nicht. Hält die Brille 72 nicht, schaltet das Spiel den Rückspiegel aus.
Nach jedem Rennen schreibt es Strecke, Schnitt und Tiefstwert der Bildrate auf. Auslesen per Kabel:

```
adb shell cat /sdcard/Android/data/com.kartvr.game/files/Documents/bildrate.txt
```
Meta nennt für die Quest 3 höchstens 1,3 bis 1,8 Mio. Dreiecke und 200 bis 300 Zeichenaufrufe pro Bild in aufwendigen Szenen.
Im vollen Feld mit 12 Fahrern und Rückspiegel liegen alle Strecken bei höchstens 1,26 Mio. Dreiecken und 364 Zeichenaufrufen, im Mittel bei 0,62 Mio. und 212, gemessen am PC.

## Auf einem anderen PC weiterarbeiten

Nötig sind Windows 10 oder 11 und [Git für Windows](https://git-scm.com/download/win). Adminrechte braucht nur Git.

1. Holen. Bitte nicht über „Download ZIP“, dort fehlt die fertige App:

   ```
   git clone https://github.com/XsaurusDead/KartVR
   ```
2. Nur spielen: Quest per USB-C anschließen und `Auf-Quest-installieren.cmd` doppelklicken. Das installiert die fertige App aus `fertig/`.
3. Bearbeiten: einmal `Einrichten.cmd` starten. Es lädt Godot 4.7.2, Java 17 und das Android-SDK in den Ordner `KartVR-Werkzeuge` im Benutzerordner (rund 3 GB laden, 10 GB Platz). Am Anfang fragt es, ob du den Android-Bedingungen von Google zustimmst.
4. Danach öffnet `Bearbeiten.cmd` das Projekt in Godot, `Bauen.cmd` baut `build/KartVR.apk`, und `Auf-Quest-installieren.cmd` bringt die neuere der beiden Apps auf die Brille.

Auf der Brille muss der Entwicklermodus an sein, und beim ersten Anschließen fragt sie nach „USB-Debugging zulassen“. Die App liegt dort in der App-Übersicht unter „Unbekannte Quellen“. Alle Mitspieler brauchen denselben Bau.

Jeder PC signiert mit seinem eigenen Schlüssel. Deshalb lässt sich eine App von PC A nicht mit einer von PC B aktualisieren, das Installieren fragt dann, ob es die alte entfernen soll. Wer das vermeiden will, kopiert `KartVR-Werkzeuge/debug.keystore` vom einen PC auf den anderen. Den Schlüssel nicht ins Repository legen.

Die fertige App in `fertig/` liegt in Git LFS. Sie wird nicht automatisch erneuert: Für eine neue Version `build/KartVR.apk` dorthin kopieren und mit hochladen.

### Schnell packen ohne Gradle

Haben sich nur Skripte, Modelle, Shader oder Klänge geändert, setzt `tools/packen.py` den neuen Inhalt in die Hülle der fertigen App. Es braucht Python, Godot 4.7, die Android-Build-Tools und Java, der Aufruf steht oben in der Datei.

### Prüfen am PC

`tools/test/klassen.tscn` prüft, ob alle Strecken genau seitenverkehrt entstehen und ob das Freispielen stimmt, `helix.tscn` das Driften in Wendeln, `gegner.tscn` die Rundenzeiten der Computergegner je Klasse.

`tools/test/probe.tscn` lädt Strecken und misst Dreiecke, mit `skript=` fahren Helfer mit: `fahrt.gd` (eigene Runde mit GPS), `gefahren.gd` (Rennen der Computergegner), `abkuerzung.gd` (Zeiten auf den Abkürzungen), `form.gd` (Verlauf). Eigene Szenen: `items.tscn` (alle Items), `drift.tscn`, `helix.tscn` (Driften und Schub in Wendeln mit ungenau lenkenden Testfahrern, mit `-- tempo` die Beschleunigung), `mp.tscn` (zweimal starten, mit `-- host` und `-- gast`), `galerie.tscn` (Item-Modelle).

### Modelle neu bauen

Die feinen Modelle rechnen Skripte aus, der genaue Aufruf steht oben in jeder Datei: `item_modelle.gd` (Items und Boxen), `baum_modelle.gd` (Bäume und Pflanzen), `berg_modelle.gd` (Berge und Felsen), `figuren_modelle.gd` (Fahrer, Karts, Motorräder). Tiere und Figuren am Streckenrand formt `koerper.gd` wie aus Ton, gebaut werden sie von `wesen_wiese.gd`, `wesen_tiere.gd`, `wesen_meer.gd`, `wesen_figuren.gd` und `wesen_staende.gd`, Banden und Basarzelt von `wesen_banden.gd` und `wesen_tunnel.gd`. Ein Name auf `_lauf` ist die laufende Fassung eines Tiers, das die Straße überquert. `verfeinern.gd` und `nachbessern.gd` bearbeiten die Streckendeko. `wenden.gd` dreht Teile um, deren Flächen nach innen zeigen (mit `pruefen` meldet es sie nur). Banden baut `wesen_zaeune.gd`, die Pfosten der Startbögen `wesen_tore.gd` (immer mit `nur=…`), Requisiten `wesen_rest.gd` (Container, Zahnräder und anderes), `wesen_deko.gd`.

### Menübilder neu machen

`tools/bilder.tscn` malt Fahrer, Fahrzeuge und Pokale, `tools/streckenfotos.gd` fotografiert die Strecken. Beide legen die Bilder nach `ui/`, danach einmal `godot --headless --path . --import` starten.

### Von Hand

In Godot die Export-Vorlagen 4.7.2 laden, unter Editoreinstellungen → Export → Android die Pfade zu JDK 17 und Android-SDK (platform-tools, platforms/android-36, build-tools/36.1.0, ndk/29.0.14206865) eintragen, Projekt → Android-Build-Vorlage installieren und die Vorlage „Quest 3“ exportieren. Der Ordner `android/` bleibt lokal.

Die Quest-Erweiterung in `addons/godotopenxrvendors` stammt von GodotVR, Version 5.2.1.

Die Schriften Titan One und Lilita One stehen unter der SIL Open Font License, die Texte liegen in `ui/font`.
