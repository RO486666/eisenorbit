# Eisenorbit

Offline-Weltraumstrategie für Android und Windows in Draufsicht. Eigene Werft ausbauen, Erz abbauen, Flotten in Formation führen und die Werft des Gegners zerstören. Gebaut mit **Godot 4.7.2** (GDScript, Compatibility-Renderer für breite Geräteunterstützung).

## Spielaufbau

- **Zwei bis vier Mannschaften:** 1 gegen 1, 2 gegen 2, alle gegen alle oder einer gegen drei. Fraktion, Stufe und Team jeder KI sind frei wählbar. Verbündete sehen füreinander, ihre Planeten leiten Nachschub weiter. Wer allein gegen mehrere steht, bekommt mehr Schiffe und Erz (`BattleSim.helped`).
- **Gefecht gegen die KI:** Echtzeit. Drohnen und Bergwerke fördern Erz, die Werft baut Schiffe und Anlagen.
- **Sonnensysteme:** Jede Karte ist ein weites System mit 8 bis 24 Planeten auf Umlaufbahnen um eine gelbe, rote oder blaue Sonne, ein Sonnenpaar oder ein schwarzes Loch. Lage und Art der Planeten, Asteroidengürtel und Nebel werden für jedes Gefecht neu gewürfelt, beide Seiten finden immer dasselbe vor. Bei „Unbekannt“ sind auch Sonne, Größe und Zahl der Welten zufällig. Wer Schiffe im Ring eines Planeten hält, erobert ihn und das Gebiet ringsum. Hyperraumrouten verbinden die Planeten. Nur was mit der eigenen Werft verbunden ist, zählt, Abgeschnittenes bringt nichts.
- **Werftschild:** Verbundene Planeten halten bis zu 70 % des Schadens von der Werft ab. Erst das System erobern, dann die Werft angreifen.
- **Hyperraum:** Fertige Schiffe warten im Hyperraum. Der Spieler zieht sie aufs Schlachtfeld, ein graues Geisterschiff zeigt den Platz, beim Loslassen springt das Schiff genau dort ein. Das geht überall, wo man Sicht hat, außer im Gebiet des Gegners, dicht bei ihm, im Asteroidengürtel und an Himmelskörpern (`BattleSim.warp_problem`). Ist dabei ein Verband ausgewählt, kommen die Schiffe in diesen Verband und machen mit, was er gerade tut (`BattleSim.join`), sonst gehören sie zu keinem. Mit dem Schalter „Auto-Sprung“ (im Gefecht oder in den Einstellungen) kommen sie von selbst.
- **Kampf:** Treffer ins Heck richten mehr Schaden an und legen oft den Antrieb lahm, der Bug ist gepanzert. Beschädigte Schiffe können Antrieb, Geschütze oder Schild für 14 Sekunden verlieren. Wer viel austeilt, bekommt bis zu drei Sterne und wird stärker.
- **Einfrieren:** Beim Verlassen der App wird das ganze Gefecht gespeichert, auch wenn Android das Spiel beendet. Danach geht es genau dort weiter (`scripts/app/snapshot.gd`).
- **Aufträge für Verbände:** Blockade (eine Linie quer über eine Hyperraumroute), Sperrkreis (rund um einen Planeten), Begleitschutz und Patrouille. Steht eine Sperre, kommt der Nachschub des Gegners dort nicht mehr durch, seine abgeschnittenen Planeten bringen nichts, und sein Reiseantrieb versagt in der Nähe. Die KI sperrt selbst Routen und sprengt feindliche Sperren (`scripts/sim/mission.gd`).
- **Labor und Megawerft:** Ab Rang 3 erforscht das Labor Ionenkreuzer (lähmt alle Gegner ringsum) und Artillerieschiff (größte Reichweite, brennender Strahl). Mit Rang 5 und vollem Labor baut die Megawerft ein Megaschiff, höchstens eines je Seite: Himmelsfestung, Weltenbrecher oder Sternenwal.
- **Module:** Jedes Schiff hat ein bis drei Fähigkeiten, die klein über den gewählten Schiffen stehen: Nachbrenner, Sonde, Sperrfeuer, Raketensalve, Traktorstrahl, Schildschub, Schutzkuppel, Reparatur, Jägerhangar, Orbitalschlag, Sprungantrieb, Ionenstoß, Strahl und mehr. Alle ohne Ziel löst die Mannschaft auch von selbst aus, langes Drücken schaltet das ab. Jäger aus dem Hangar kehren zum Auftanken zurück und starten wieder. Werte in `data/modules/`, Wirkung in `scripts/sim/modules.gd`.
- **Formationen:** Linie, Kolonne, Keil, Reihen und Block. Jeder Verband merkt sich seine eigene.
- **Rang 1 bis 5:** Genug verbundene Planeten eine Zeit lang halten schaltet den nächsten Rang frei, damit bessere Schiffe.
- **Drei Fraktionen:** Union (starke Schilde), Dominat (hoher Schaden, schnell), Vael (Hülle heilt, baut schneller). Jede hat eigene Schiffsbilder, eine eigene Werft und ein eigenes Spezialschiff.
- **Anlagen:** Flak-, Plasma- und Raketenturm, höchstens 6 Anlagen je eigenem Planeten. Ein Schildgenerator legt eine Kuppel um den Planeten: Er fängt Treffer auf die Anlagen ab und verhindert die Eroberung, bis er überlastet oder zerstört ist. Bergwerke fördern Erz und stehen nur auf Erzbrocken bei eigenen Planeten, je Brocken eines. Minenfelder treffen größere Schiffe, Korvetten räumen sie.
- **Aufholen:** Wer viel weniger Planeten hält als der Gegner, bekommt von der Heimatwelt bis zu doppelt so viel Erz.
- **Sieg:** „Zerstörung“ (feindliche Werft fällt) oder „Vorherrschaft“ (wer weniger Planeten hält, verliert Punkte).
- **Auswahl vor dem Start:** Fraktionen, 9 Sonnensysteme, „Neu würfeln“, 4 Schwierigkeiten, Siegart, Startflotte und Startkapital. Bestzeiten je Karte und Stufe werden gespeichert.

## Maus und Tastatur

Am PC (`scripts/app/desk.gd`, `Desk.on`) wählt die linke Maustaste aus und zieht Rahmen, die rechte schickt los, greift an und dreht beim Ziehen die Front. Was gesetzt werden soll, folgt dem Mauszeiger schon vor dem Klick. Alle Tasten stehen im Spiel unter Einstellungen, Tasten (`Desk.KEYS`). Texte schreibt `Desk.say` von „Tippe“ auf „Klicke“ um. Zum Ausprobieren unter Linux: `EISENORBIT_PC=1 godot --path .`, geprüft wird mit `test/pc.tscn`.

## Landung auf Planeten (Probe)

Vor dem Gefecht steht der Schalter „Bodenkampf: Ohne / Mit Landung“ (`Menu.with_ground`). Ohne bleibt das Gefecht, wie es war. Mit Landung gibt es eigene Systeme (`Catalog.GROUND`, `data/maps/veltheim.tres` und fünf weitere), immer eins gegen eins (`Menu.HELD`, Ausgleich in `Menu.BOOST`, gemessen mit `test/boden_balance.tscn`). Wer angreift, kommt ohne Planeten an, nur mit Mutterschiff, Bauschiffen und Flotte, und baut zuerst eine Werft an einem freien Planeten (`scripts/sim/camp.gd`). Mutanten sitzen nur auf einer Welt, die keinem gehört, und sind Feinde von allen. Das System ist von Anfang an vermessen, jeder Planet lässt sich anklicken, auch in der Vorschau.

Ein Klick auf einen Planeten zeigt seinen Steckbrief (`scripts/ui/planet_card.gd`): Größe, Landschaft, Wetter, Gefahren, Garnison. Alles folgt aus der Zahl des Sonnensystems (`scripts/model/world_info.gd`), derselbe Planet bleibt also gleich. Gelandet wird überall erst, wenn die Raumstation des Gegners zerstört ist (`BattleView.station_shields`). Läuft das Gefecht danach noch weiter, braucht es eine Fregatte in der Nähe und genug Lufthoheit (`BattleView.landing_block`, `BattleView.sky`). Auch im Orbit nach dem Sieg landet niemand ohne Fregatte: Die nächste fliegt von selbst zum Planeten, und ist keine mehr da, lässt sich eine für Erz anfordern (`BattleView.order_frigate`). Gebaut wird an einem Planeten erst, wenn unten keine fremde Garnison mehr steht. Unten und oben laufen gleichzeitig, oben mit 60 % der Zeit, solange man unten ist (`BattleView.BELOW_PACE`): Der Knopf „Zum Boden“ und am Boden „Zum Weltraum“ wechselt hin und her und zeigt die Lufthoheit. Geht sie verloren, kommt weniger Nachschub und kein neues Schiff. Der Gegner landet ebenfalls wieder. Nach dem Sieg im Weltraum führt „Planeten erobern“ in den Orbit (`scripts/ui/orbit_hud.gd`). `scripts/app/landing.gd` zeigt so lange den Bodenkampf. Sind alle Garnisonen gefallen, gehört das System dem Spieler.

Singleplayer, „Bodenkampf“ startet nur den Kampf am Boden: Planet, eigene Fraktion, Gegner, Auftrag und Schwierigkeit frei gewählt. „Ich verteidige“ ist im Gefecht mit Landung noch gesperrt. Nicht dabei sind bisher Galaxis, Verteidigung und Mehrspieler. Test der Seiten: `res://test/boden_menue.tscn`.

- Der Bodenkampf entsteht in `tools/boden/`. `python tools/boden_einbauen.py` kopiert ihn nach `boden/`, dort nichts von Hand ändern. `--pruefen` sagt, ob die Kopie noch passt.
- Die kleine Engine der fertigen Pakete ist ohne 3D gebaut (`disable_3d` in `tools/engine_options.py`). Darum geht die Landung bisher nur mit dem normalen Godot: `Eisenorbit.bat`. Vor einer Veröffentlichung braucht die Engine 3D. Ein Handy mit der alten App kann das Update dann nicht einfach nachladen, es braucht einmal die neue App (`NEEDS_APK` in `scripts/app/updater.gd`).
- Zum Ausprobieren auf dem Handy baut `python tools/spiel_handy.py` das ganze Spiel mit Bodenkampf als eigene App „Eisenorbit Test“ (`build/Eisenorbit-Test.apk`). Sie liegt neben dem normalen Spiel, holt keine Updates und wird nicht veröffentlicht.
- Der Stand im Orbit wird noch nicht eingefroren: Wer das Spiel dort schließt, fängt neu an.
- Test: `godot --headless --path . res://test/landing.tscn`, mit `-- bilder` und Fenster auch Bilder.

## Updates

- **Handy:** Das installierte Spiel sucht beim Start nach einer neuen Version, lädt nur das Spielpaket (rund 12 MB), prüft die Signatur und zeigt „Update ist da“. Ohne Internet startet es normal. Startet ein Update zweimal nicht, nimmt das Spiel die alte Version. Code: `scripts/app/updater.gd` und `tools/engine.patch`.
- **PC:** `Scan.bat` im Projektordner starten und offen lassen. Sie gleicht jede Minute mit GitHub ab: eigene Änderungen gehen hoch, neue kommen herunter. Hochgeladen werden nur die Spielordner und `ideen/` (für Bilder und Notizen), weil hier alles öffentlich ist.
- **GitHub:** `.github/workflows/apk.yml` testet jede Änderung und veröffentlicht `Eisenorbit.apk`, `spiel.pck` und `update.json` als Release. Dafür muss das Repository öffentlich sein.
- **PC:** `Eisenorbit.exe` ist Engine und Spiel in einer Datei (`tools/build_pc.sh`) und aktualisiert sich genauso, mit demselben signierten Paket. Alles liegt unter `%APPDATA%\Godot\app_userdata\Eisenorbit`. Die Engine dazu ist `windows/engine.exe.xz` (`tools/build_engine_windows.sh`).
- **Trefferzonen:** Großschiffe und Werften haben bis zu vier Teile (`Unit.Part`, `parts`, `lost`). `BattleSim._aimed` sagt, worauf ein Schiff zielt, `_wound` verteilt den Schaden, nach 40 s ohne Treffer flickt die Mannschaft ein Teil. Zerstörte Großschiffe bleiben als Wrack liegen: ein `OreField` mit `hulk`, aus dem Drohnen Erz holen.
- **Flughöhen:** Große Schiffe schubsen sich nicht. `BattleSim._meet` sieht enge Stellen zweieinhalb Sekunden voraus, `_climb` sucht eine freie Höhe (`Unit.deck`, `lift`) oder wartet, `_march` hält eine Flotte unterwegs in ihrer Aufstellung.
- **Rechenkern (nur PC):** `tools/kern` ist ein C++-Modul in der Windows-Engine. Es rechnet und zeichnet Schiffe und Schüsse nach denselben Regeln wie `battle_sim.gd` und `battle_view.gd`, nur viel schneller, darum liegt das Flottenlimit dort bei 2500 (`TeamState.wide`). Fehlt es, wie am Handy, macht alles GDScript. Wer eine Regel ändert, die in beiden steht, ändert beide, erhöht `Kern::VERSION` und `BattleSim.KERN` und baut die Windows-Engine neu. Installierte PC-Versionen tauschen ihre exe dann selbst aus (`updater.gd`). `EISENORBIT_KERN=0` schaltet den Kern ab, `test/kern.gd` vergleicht beide, `test/mass.gd` und `test/flood.tscn` messen das Tempo.
- Eine neue APK von Hand ist nur nötig, wenn sich die Engine ändert. Dann `android/engine.txt` hochzählen und `tools/build_engine.sh` laufen lassen.

Der Signaturschlüssel liegt nicht im Repository, sondern nur im Secret `SIGNING` (Base64 von `tar cz release.jks keystore.properties`).

## Verteidigung

Singleplayer, „Verteidigung“, das Hauptspiel: ein Heimatplanet auf einer riesigen, leeren Karte mit höchstens drei weiteren Welten, bei jedem Start neu gewürfelt. Nach 3, 5 oder 10 Minuten Vorbereitung kommt der Mutanten-Schwarm in 10, 20, 30 oder endlos vielen Wellen von einer Seite, auf Wunsch von allen Seiten. Seine Welt liegt Lichtjahre entfernt und schießt Asteroiden voller Brut herüber. Verloren ist es, wenn die Heimatwelt aufgefressen ist oder die Werft fällt.

- Anlagen darf man überall bauen. **Ionenwälle** spannen sich zwischen zwei Pfeilern (den Weg mit dem Finger ziehen), halten Tiere auf, verbrennen sie und fangen Schüsse ab, bis der Pfeiler überlastet ist.
- Die **Dyson-Sphäre** entsteht aus fünf Segmenten um die Sonne. Jedes bringt Erz, das vollständige Bauwerk feuert die Sonnenlanze.
- **Vorposten** weit draußen reparieren Schiffe und eröffnen einen **Handelsweg**. Frachter bringen Erz zur Werft, vollzählige Geleite heben die Stufe des Wegs, Verluste senken sie. Ein Teil der Rudel macht Jagd auf sie (`scripts/sim/trade.gd`).
- **Eigene Aufträge** statt Blockade und Sperrkreis: einen Planeten halten, bis zu sechs Sektoren halten, überall eingreifen (`scripts/sim/mission.gd`).
- **Auto-Bau** setzt Anlagen von selbst, je Sorte abschaltbar, auch im normalen Gefecht (`scripts/sim/foreman.gd`).
- Das Flottenlimit gilt nur hier je Schiff und lässt sich bis 999 ausbauen (`TeamState.flat`), am PC gibt es bis 2500 keins.

Regeln in `scripts/sim/siege.gd`, Karten `data/maps/heimat_*.tres`. `scripts/sim/swarm.gd` ist die Grundlage (Wellen, Verhalten der Tiere) und trägt noch Spielstände der alten Fassung mit vielen Planeten.

## Säuberung

Steht seit dem Bodenkampf nicht mehr im Menü, eingefrorene Einsätze laufen weiter. Man kommt nur mit dem Mutterschiff, ein paar Begleitern und zwei Bauschiffen in ein unbekanntes System mit 8 bis 24 Welten. Zuerst muss eine alte Station gefunden und von Bauschiffen zur Werft ausgebaut werden, vorher gibt es keine Ausbauten. Befallene Planeten setzen Sporen aus, die im All reifen, sich vermehren und zu Rudeln werden, die weitere Planeten befallen. Ein Planet ist sauber, wenn seine Brutstöcke zerstört sind und jemand seinen Ring hält. Der Brutplanet ist durch seine Brutstöcke geschützt. In Nebeln und Asteroidenfeldern lauern Rudel, Signale bergen Erz, Schiffe, Sternkarten oder Fallen. Verloren ist es, wenn Mutterschiff und Werft weg sind. Regeln in `scripts/sim/purge.gd`.

## Galaxis

Singleplayer, „Galaxis“: ein Sternenhimmel mit 50 Systemen, drei Fraktionen und dem Schwarm. Die Zeit läuft in Tagen und lässt sich anhalten oder beschleunigen. Gewonnen ist mit 30 eigenen Systemen oder wenn alle Gegner besiegt oder Handelspartner sind, verloren ohne eigenes System.

- Jedes System hat Bauplätze für Bergwerk, Werft, Festung, Handelshafen und Labor, alles in drei Stufen. Schäden aus Schlachten werden mit der Zeit oder gegen Erz behoben. **Auto-Bau** übernimmt das auf Wunsch.
- Flotten fliegen auf Sternenrouten. Trifft eine auf Gegner, spielt man die Schlacht selbst im System, lässt sie berechnen oder zieht sich zurück. Was dort überlebt, fliegt auf der Karte weiter.
- Mit jeder Fraktion herrscht Krieg, Frieden oder Handel. Handelshäfen verbinden sich zu **Handelsrouten**, Frachter fliegen sichtbar, Kriege und Feindgebiet unterbrechen sie.
- Regeln in `scripts/galaxy/galaxy.gd` (ohne Grafik, eigener Spielstand `user://galaxis.bin`), Sternkarte in `scripts/galaxy/galaxy_view.gd`.

## Multiplayer übers WLAN

`scripts/net`: `lan.gd` findet Spiele (UDP-Anfrage an jede Adresse im eigenen Netz, Anschluss 45454) und hält die Verbindungen (TCP), `link.gd` hält das Gefecht gleich, `mirror.gd` übersetzt Spielobjekte in Nummern. Beim Gastgeber läuft das echte Gefecht samt KI. Die Mitspieler rechnen dieselben Regeln mit und bekommen je Schritt ein Paket: Befehle aller Spieler, was entstanden und was zerstört ist, und reihum den genauen Zustand aller Objekte (jedes gut einmal je Sekunde). So stört es nicht, dass Handy und PC nicht aufs letzte Bit gleich rechnen.

- Wer im Gefecht etwas befiehlt, ruft `sim.tell(&"name", [...])` statt der Funktion selbst, neue Befehle gehören in `Link.CALLS`.
- Die eigene Mannschaft heißt `sim.me`, ihre Seite `sim.eye`, nie fest 0.
- `sim.echo` ist beim Mitspieler gesetzt: Dort entsteht und stirbt nichts von selbst.
- Neue Spielobjekte gehören in die Liste in `Mirror._prepare()`.

## Kampfnebel

In jedem Gefecht kennt der Spieler am Anfang nur die eigene Heimat und die Sonne. Planeten und Gegner erscheinen, sobald jemand hinschaut, danach gilt der letzte bekannte Stand. `scripts/sim/fog.gd` führt die Karte in Feldern von 100 Einheiten, `scripts/view/fog.gdshader` malt den Rauch. Die KI kennt die Karte, sieht Schiffe aber auch nur mit ihren Sensoren.

## Steuerung

| Geste | Wirkung |
|---|---|
| Schiff antippen, dasselbe doppelt antippen | genau dieses eine auswählen (auch wenn es zu einem Verband gehört), alle sichtbaren desselben Typs auswählen |
| Eigenes Schiff kurz halten, dann ziehen | graue Geisterschiffe zeigen den Platz, loslassen schickt es hin, auf einem Gegner greift es an |
| Beim Ziehen stillhalten | der Platz rastet ein, der Finger dreht die Front |
| Filmkamera unter der Minikarte | Kinomodus: Die Kamera fliegt selbst: Totalen, Sturzflüge, Überflüge dicht über große Schiffe, Tippen schneidet zum nächsten Bild, ✕ beendet |
| Verband von der Leiste auf die Karte ziehen | Verband fliegt dorthin, auf einem Gegner losgelassen greift er ihn an |
| Alle / Klein / Mittel / Groß (links) | ganze Gruppe auswählen, nochmal tippen hebt auf, lange drücken nimmt nur, was im Bild ist |
| Auf freier Fläche halten und ziehen, oder „Rahmen“ | Auswahlrahmen |
| Reiter Schiffe / Anlagen / Ausbau / Spezial (links unten, solange nichts ausgewählt ist) | wechselt, was die Karten darunter zeigen |
| Leiste unten, solange Schiffe ausgewählt sind | zeigt die gewählten Sorten: antippen behält nur diese, lange drücken nimmt sie heraus. Das Kreuz links darüber hebt alles auf und holt die Bauliste zurück |
| „+ Verband“ (oben links, sobald etwas ausgewählt ist) | macht aus der Auswahl einen festen Verband, bis zu sechs |
| Verband antippen (oben links oder sein Schild auf der Karte) | ganzen Verband auswählen, zweimal kurz tippen springt hin |
| Verband lange drücken | ausgewählte Schiffe kommen dazu, ohne andere Auswahl löst er sich auf |
| Karte antippen | Auswahl fliegt in Formation dorthin, ohne sich aufhalten zu lassen |
| Gegner antippen | Fokusfeuer |
| „Aufträge“ (rechts unten, sobald etwas ausgewählt ist) | klappt Blockade, Sperrkreis, Begleiten und Patrouille auf: antippen und dann auf die Karte tippen, oder die Taste gleich dorthin ziehen |
| Formation (daneben) | klappt die fünf Formationen auf |
| Bauen, Ausbauen, Einspringen | hebt die Auswahl auf, damit danach niemand aus Versehen losfliegt |
| Leuchten und Druckwellen | Nachbearbeitung über dem Gefecht (`scripts/view/glare.gdshader`, `BattleView._shock`), am PC an, am Handy mit Grafik „Hoch“ (`App.glare`) |
| Cheats (Stern unter der Karte) | Testmenü: Regeln abschalten, Flotten herbeirufen. Zählt nicht für die Bilanz, abschaltbar in den Einstellungen (`scripts/ui/cheats.gd`). Auf der Sternkarte gibt es ein eigenes, oben rechts (`GalaxyView._make_cheats`, `Galaxy.cheat`) |
| Wischen, zwei Finger | Karte schieben, zoomen (auch mit dem zweiten Daumen, während der erste zielt) |
| Freie Fläche doppelt antippen, Taste mit vier Ecken unter der Karte | Ort heranholen, ganzes System zeigen und zurück |
| Tempoknopf | 1×, 2×, ½×. Beim Zielen läuft die Zeit langsamer (abschaltbar) |
| Zurück-Taste | bricht erst das Angefangene ab, dann Pause |
| Baukarte lange drücken | letzten Auftrag abbrechen, sonst Schiffsdaten zeigen |
| Wartendes Schiff (schmale Reihe unten, hinter den drei Winkeln) ziehen | Geisterschiff folgt dem Finger, Loslassen lässt es dort einspringen |
| Wartendes Schiff antippen | danach springt es beim Tippen auf die Karte ein, „Alle“ setzt die ganze Verstärkung |
| Karte im Reiter Anlagen | Anlage wählen, dann den Platz antippen |
| Auto-Sprung | Schalter: An, dann Ort antippen, und neue Schiffe springen dort von selbst ein. Aus, und jedes wartet auf dich |
| Module (klein über den gewählten Schiffen) | antippen: alle bereiten Schiffe setzen es ein. Mit Ziel: danach auf die Karte tippen oder gleich dorthin ziehen. Lange drücken: Erklärung, Automatik an oder aus |
| Rangfeld oben | zeigt, was für den nächsten Rang fehlt |

## Ordner

```
data/            alle Spielwerte als .tres, im Godot-Inspektor änderbar
  ships/         15 Schiffstypen (3 davon Sonderschiffe der Fraktionen, 3 aus dem Labor), 6 Anlagen, Drohne, Werft
  modules/       17 Schiffsmodule
  factions/      3 Fraktionen mit ihren Vor- und Nachteilen
  upgrades/      10 Ausbauten der Werft
  maps/          9 Sonnensysteme
scripts/
  model/         Datenmodelle (ShipDef, WeaponDef, UpgradeDef, MapDef) und Catalog
  galaxy/        Galaxis: Regeln und Sternkarte
  sim/           Gefechtslogik ohne Grafik: BattleSim, StarSystem, ControlPoint, Unit, TeamState, Formation, Mission, Modules, AiCommander
  view/          Darstellung: BattleView, BattleInput (Gesten), Squads (Verbände), Globe (Planeten, Sonnen), SectorLayer, HullBatch (Schiffe mit Höhe und Schatten), Portraits (Bilder für Knöpfe), SpriteBatch, FxPool, Shader
  ui/            Kit (Farben, Schriften, Platten), Hud, ModulePanel, Menu, Stage (Flottenbild dahinter), Dialog, Cheats
  app/           Einstellungen, Bilanz, Ton, Updates, eingefrorene Gefechte
assets/          Atlas, Hintergrund, Schriften, Töne (aus tools/)
tools/           relief/ (alle Modelle, Feuer, Nebel, Wolken), ui/ (Platten der Oberfläche, Flottenbilder, Schriftzug), icon.tscn (App-Symbol), build_art.py (Symbole, Effekte),
                 build_worlds.py, build_audio.py (Musik, Töne), build_bodenmusik.py (Musik im Bodenkampf, läuft in Blender), build_sounds.py mit sounds/ (Waffentöne aus Aufnahmen), build_apk.sh, build_engine.sh
test/            automatische Prüfungen
android/         schlanke Engine (engine-arm64.apk), lokal auch der Signaturschlüssel
```

## Datenmodelle

**ShipDef**: Klasse (`tier`), Reihe in der Formation, Baukosten, Bauzeit, Flottenlimit, nötiger Rang, Hülle, Schild, Tempo, Wendigkeit, Sichtweite, Ausweichchance, Waffenliste, optionaler Hangar.
**WeaponDef**: Art (Laser, Plasma, Flak, Rakete, Strahl), Schaden, Salve, Nachladezeit, Reichweite, Turmpositionen und Faktoren gegen kleine, mittlere, große Ziele und Stationen. Daraus entsteht das Kontersystem.
**UpgradeDef**: Kosten und Dauer je Stufe. Die Wirkung steht in `TeamState` und `BattleSim`.
**FactionDef**: Faktoren auf alle Schiffe, Spezialschiff, Wappen. `Catalog.fleet(f)` rechnet daraus fertige Baupläne.
**MapDef**: Größe, Planeten je Umlaufbahn, Sonnenart, Erzfelder, Nebel, Asteroidengürtel und Farbton. `StarSystem` rechnet daraus Plätze, Routen und Gebiete, spiegelbildlich für beide Seiten.

Neue Schiffe: `.tres` anlegen, in `scripts/model/catalog.gd` eintragen, in `tools/relief/models.py` für jede Fraktion als `u_<id>`, `d_<id>` und `v_<id>` bauen (siehe `tools/relief/README.md`). Die Mannschaftsfarbe malt der Shader auf die markierten Flächen (`Kit.PAINT`). Bauleiste und KI-Vorlieben sind auf zehn Typen ausgelegt und müssen dann mitwachsen.

## KI-Schleife (`scripts/sim/ai_commander.gd`)

Alle 0,5 bis 2,6 Sekunden, je nach Schwierigkeit:

1. **Lage:** gesichtete Feinde zählen, deren Stärke und Mischung merken
2. **Wirtschaft:** Ausbau oder Schiff wählen, Schiffstypen gegen die gesehene Mischung gewichten
3. **Stoßtrupps:** bis zu drei kleine Gruppen erobern Planeten, sperren Routen (ab „Normal“) und jagen Drohnen
4. **Anlagen:** Geschütze, Schilde und Minen an der Front, Bergwerke im Hinterland
5. **Hauptflotte:** Sammeln, Angriff, Verteidigung, Rückzug. Verstärkung springt beim Angriff gleich hinter der Flotte ein

Drei Charaktere: Schwarm, Linie, Belagerer. Die KI nutzt dieselben Befehle wie der Spieler und sieht nur, was ihre Sensoren sehen. Schwierigkeit ändert Einkommen und Denkpause.

## Leistung

- Die Anzeige wächst mit der Pixeldichte (`App.hud_scale`): `Hud` und `Menu` sind Ebenen mit `scale = k` und rechnen in eigenen Maßen (`room()`), mindestens 1240 x 590. Berührungen kommen in Bildschirmmaßen an, dafür `get_global_transform_with_canvas()` nehmen.
- Logik läuft mit festen 30 Schritten pro Sekunde, die Anzeige interpoliert auf 60 Bilder.
- Geschosse liegen in einem festen Feld mit 800 Plätzen, ohne Neuanlage im Gefecht.
- Alle Schiffe, Schüsse und Balken laufen über wenige `MultiMesh`-Aufrufe mit einem gemeinsamen Atlas.
- Schiffe, Türme und Felsen sind Höhenbilder: `hull.gdshader` tastet sie Bildpunkt für Bildpunkt ab und rechnet Seitenwände, Sonnenlicht, Schatten und den Schein naher Explosionen. Alles in zwei Aufrufen, ohne 3D-Engine.
- Partikel liegen in Ringpuffern (1200 leuchtend, 420 Trümmer, 260 Feuerbälle) und werden im Shader animiert.
- `test/frames.tscn` misst die Zeit je Bild bei drei Vergrößerungen und allen Sparstufen. Fällt das Handy unter 42 Bilder, schaltet das Spiel selbst eine Stufe zurück.
- Schäden, Bruchkanten der Wracks und die Mannschaftsfarben entstehen im Shader aus demselben Schiffsbild.
- Zielsuche und Sichtprüfung sind über mehrere Schritte verteilt.
- Planeten, Sonnen, Schildkuppeln und schwarze Löcher sind je ein Rechteck mit eigenem Shader, gezeichnet wird nur, was im Bild ist.

## Schlanke Engine

`android/engine-arm64.apk` ist die Android-Exportvorlage von Godot 4.7.2 ohne 3D, Vulkan, Physik, Netzwerk und 32-Bit-Teil. Das drückt die APK von 55 auf 19 MB, an der Grafik ändert sich nichts. Neu bauen: `tools/build_engine.sh`, Optionen in `tools/engine_options.py`.

## APK bauen

Voraussetzungen: Godot 4.7.2 (Exportvorlagen sind unnötig, die schlanke Engine liegt bei), JDK 17 oder neuer, Android SDK mit `platform-tools` und `build-tools`.

```sh
ANDROID_HOME=/pfad/zum/sdk JAVA_HOME=/pfad/zum/jdk tools/build_apk.sh
```

Oder im Editor:

1. Projekt öffnen, `Editor > Exportvorlagen verwalten`, Vorlagen laden
2. `Editor-Einstellungen > Export > Android`: SDK- und Java-Pfad setzen
3. `Projekt > Exportieren > Android`: unter „Keystore“ `android/release.jks` eintragen, Benutzer und Passwort stehen in `android/keystore.properties`
4. „Mit Debug exportieren“ abwählen und exportieren

Die Nummern vergibt GitHub: Jede Änderung auf `main` ist einen Schritt weiter, 1.0.0.1, 1.0.0.2 und so fort. **Den Schlüssel sicher aufbewahren und nicht veröffentlichen:** Updates lassen sich nur mit demselben Schlüssel über die installierte Version spielen.

## Prüfen

```sh
godot --headless --path . -s test/sim.gd -- 6 1 1        # KI gegen KI: Partien, Stufe Rot, Stufe Blau
godot --headless --path . -s test/balance.gd -- 0 1       # Fraktion 0 gegen 1 auf allen Karten
godot --headless --path . -s test/escape.gd                # Rückzug aus dem Kampf
godot --headless --path . -s test/sun.gd                   # Sperrgebiet Sonne: Kein Schiff fliegt über sie, alle kommen trotzdem an
godot --headless --path . -s test/haul.gd                  # Händler kommen durch jede Flotte: außen herum oder unten durch
godot --headless --path . -s test/stand.gd                 # Große Schiffe bleiben stehen, nur Jäger jagen
godot --headless --path . -s test/crowd.gd -- grenze=2    # Schiffe weichen einander aus, ohne sich zu überdecken
godot --headless --path . -s test/zones.gd                 # Trefferzonen und Wracks
godot --headless --path . -s test/travel.gd -- reise n=200   # lange Flüge großer Flotten: zählt Berührungen und Geschubse (reise, kehrt, kreuzen, begegnen, sammeln, durch, gemischt)
godot --headless --path . -s test/modules.gd               # Schiffsmodule
godot --headless --path . -s test/teams.gd                 # Karten für drei und vier Mannschaften, mit „-- 0,0,1,1 3“ ein Gefecht
godot --headless --path . -s test/fog.gd                   # Kampfnebel
godot --headless --path . -s test/swarm.gd -- 1 1 0 1     # Verteidigung durchspielen: Stufe, Können, Fraktion, Startwert, Wellen, Vorbereitung
godot --headless --path . -s test/siege.gd -- 1 1 0 1 10 300   # Heimatverteidigung durchspielen: Stufe, Können, Fraktion, Startwert, Wellen, Vorbereitung, 1 = alle Seiten
godot --headless --path . -s test/purge.gd -- 1 1 1 0 1   # Säuberung durchspielen: Stufe, Größe, Können, Fraktion, Startwert
godot --headless --path . -s test/fort.gd -- 1000 150 40   # Riesenfestung: keine Obergrenze, Rechenzeit
godot --headless --path . -s test/galaxy.gd -- 1,3,600,1  # Galaxis durchspielen: Stufe, Wurf, Tage, Können
godot --headless --path . res://test/freeze.tscn          # Einfrieren und Auftauen, bitgenau
godot --headless --path . res://test/link.tscn            # Multiplayer: zwei Gefechte im selben Programm bleiben gleich
godot --path . res://test/duo.tscn -- host                # und mit zwei Programmen, das zweite mit „-- gast“, große Schlacht mit „kampf“
godot --headless --path . res://test/sound.tscn           # Waffentöne: Dateien da, Explosionen gehen nicht unter
godot --path . --resolution 1600x720 res://test/ui.tscn  # Bedienung mit künstlichen Berührungen
godot --path . res://test/perf.tscn                      # Rechenzeit einer Großschlacht
godot --path . --resolution 1600x720 res://test/shots.tscn -- fight bild.png   # Bildschirmfotos
```

## Lizenzen

Grafik und die meisten Töne sind für dieses Spiel erzeugt (`tools/`). Die Waffentöne beruhen auf Aufnahmen von **Michel Baradari** ([apollo-music.de](http://apollo-music.de), gefunden auf opengameart.org), Lizenz [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), gekürzt und angepasst mit `tools/build_sounds.py`. Musik im Gefecht: „Twisted Sky“ von **Trevor Lentz**, [opengameart.org](https://opengameart.org/content/twisted-sky), CC BY 3.0, gekürzt und leiser gemacht. Menümusik: „Background Space Track“ von yd, [opengameart.org](https://opengameart.org/content/background-space-track). Einzelheiten in `assets/audio/QUELLEN.txt`, im Spiel unter Einstellungen, Mitwirkende. Schrift: Barlow (SIL OFL 1.1, Text in `assets/fonts/`). Godot Engine: MIT.
