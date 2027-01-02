# Eisenorbit – Bodenprobe für Windows

## Die Runde: von der Landung bis zur Fabrik

`Bodengefecht.bat` im Stammordner doppelklicken. Die Fregatte kommt aus dem Weltall herunter, die Rampe geht auf und die Runde läuft.

**Ziel:** die Fabrik ganz im Osten zerstören oder fünfzehn Sekunden allein halten. Ein Schild liegt als große Kuppel über dem ganzen Werksgelände. Kein Schuss geht hinein oder heraus, hindurchlaufen kann man. Er hält, bis drei der vier Flaggen genommen sind, und bleibt danach unten. Wer der offenen Fabrik zu nahe kommt, trifft auf das letzte Aufgebot: mehrere Trupps und Panzer auf einmal. Sie hält rund dreißig Panzertreffer aus und zerfällt sichtbar: Bei zwei Dritteln kippt der erste Schlot, bei einem Drittel der nächste, dann greift der Gegner noch einmal an. Oben steht, wie viel Prozent noch stehen.

**Zweiter Auftrag, Verteidigen:** Im Menü oder nach der Runde auf „Flagge B halten“ stellen. Flagge A und B gehören dir, um B stehen schon Straßensperren, MG-Nester, ein Bunker und Panzersperren. Du hast zweieinhalb Minuten zum Eingraben, dann kommen zwölf Minuten lang Angriffswellen, auch von den Seiten. Fällt B, bleiben sechzig Sekunden für den Gegenstoß. Die Angreifer stürmen in Sprüngen und unter Rauch. Aufgeriebene Trupps laufen heim und verstärken die nächste Welle, angeschlagene Gegnerpanzer werden an ihrer Flagge geflickt und kommen wieder.

**Schwierigkeit:** Leicht, Normal oder Hart, im Menü und nach jeder Runde. Sie ändert, wie gut der Gegner trifft und beißt, wie schnell seine Panzer laden, wie oft er angreift und wie viel Nachschub du bekommst. Wer leergeschossen ist, lädt an einer eigenen Flagge langsam nach (18 m Umkreis), der Gegner genauso. Zugleich führst du höchstens 12 Fahrzeuge und 96 Soldaten. Jede eigene Flagge bringt Nachschub und kostet den Gegner Verstärkung, und nach jeder Eroberung kommt ein Gegenangriff. Nach sechzig Minuten trifft die Gegenflotte ein, dann ist die Runde verloren. Ein Rückzug mit der Fregatte rettet alle, die an Bord sind.

**Rückzug:** Ein Klick ruft alle Soldaten und Fahrzeuge zum Schiff, sie steigen wirklich ein. Eine Uhr läuft. Man kann sofort abfliegen, 30 Sekunden länger warten oder abbrechen. Wer noch draußen ist, wenn die Fregatte abhebt, bleibt zurück.

**Ducken:** Die Haltung richtet sich nach der Höhe der Deckung. Hinter flachen Dingen kniet man, hinter Sandsäcken taucht man nur zum Schießen so weit auf, wie nötig, an hohen Wänden tritt man an der Ecke heraus. Nach jedem Feuerstoß verschwindet der Mann zum Nachladen und ist dann kaum zu treffen. Die Vorschau zeigt jede Haltung und färbt den Platz: grün ist Deckung, orange ist offenes Feld.

**Panzer:** Sie halten Abstand, suchen sich selbst Stellungen und drehen die Front zur Gefahr. Wird ein eigener Panzer ohne Befehl getroffen, rangiert er in der Nähe in Deckung.

**Seiten:** Eigene Fraktion (`fraktion`: Union, Dominat, Vael) und Gegner (`volk`) sind frei wählbar, jede bringt ihre eigenen Soldaten, Fahrzeuge, Flaggen und ihr Schiff mit. Was sie besonders kann, steht in `TRAITS` in `volk.gd`. Tragen beide Seiten dieselbe Fraktion, bekommt der Gegner andere Farben.

**Gegner:** Im Menü oben rechts oder nach der Runde wählbar. Das Hauptspiel setzt ihn mit `get_tree().set_meta("volk","vael")`.

| Gegner | Kampfweise |
| --- | --- |
| Dominat | Soldaten mit Taktik: Deckung, Umgehen, Panzer |
| Vael | heilen sich im Kampf, springen nah heran, schweben |
| Union | wie das Dominat, etwas besser geordnet |
| Mutanten (`schwarm`) | keine Deckung, keine Angst, keine Patrouille, nur Masse und Angriff |

**Mutanten:** Sie haben keine Flaggen, keine Fabrik, keinen Schild und keine Geschütze (`brut.gd`). Statt Flaggen stehen vier Sporenschlote, statt der Fabrik sitzt dort die Brutmutter. Gewonnen ist, wenn sie tot ist. Jede lebende Spore heilt sie und brütet Meuten aus, die Brutmutter legt Eier (schlüpfen nach 24 Sekunden) und spuckt Säure, ein roter Kreis warnt. Die Meuten lauern still. Riecht eine Beute, greift die ganze Umgebung an und sucht sich danach immer die nächste. Trupps und Panzer feuern von selbst auf Sporen und Brutmutter, wenn sonst nichts zu tun ist. Der Befall auf Boden, Straßen und Häusern kommt aus dem globalen Shaderwert `befall` und den Herden in `boden.gdshader`. Stirbt eine Spore, weicht er dort zurück.

**Sabotage:** Die drei Orbitalgeschütze feuern auch selbst (`missionen.gd`, `cannon`). Erst laden sie auf, dann zeigt ein roter Kreis sechs Sekunden lang, wo das Geschoss einschlägt. Gezielt wird auf die dichteste Ansammlung. Nah an einem Geschütz ist man sicher, jedes zerstörte lässt die übrigen länger warten.

**Karte:** Drei Schlachtfelder, im Menü oder nach der Runde wählbar: Kreuzung, Zwei Wege und Serpentine. Sie stehen in `ortsplan.gd`, ein neues braucht nur vier Orte und die Straßen dazwischen. Das Hauptspiel wählt mit `karte` im Einsatz (0, 1, 2). Dazu gibt es „Zufall“: `wuerfel.gd` macht aus einer Zahl (`wurf` im Einsatz) immer dieselbe Karte mit eigenen Flaggen, Straßen, Häusern und eigenem Bewuchs. `gefahren.gd` bringt Stürme, Nebel, Dämmerung, Trümmerregen und Minen dazu (`gefahren`) und regelt die Stärke der Besatzung (`staerke`).

**Größe:** Kompakt, Klein, Mittel oder Groß (`groesse` im Einsatz, Tabelle `SIZES` in `ortsplan.gd`). Auf großen Welten rücken Landezone, Werk und Flaggen weiter auseinander, Orte und Häuser bleiben gleich groß. Alles, was am Rand hängt, rechnet mit `front.more`. Gewürfelte Karten haben ohne Angabe ihre eigene Größe, zwischen zwei Flaggen liegen dort mindestens 68 Meter.

**Dauerfeuer:** Taste R oder der Knopf, dann eine Stelle anklicken. Trupps und Panzer schießen dort ohne Pause hin (`dauerfeuer.gd`), halten Gegner nieder und zerlegen Deckung. Bei einem Viertel der Munition ist Schluss. Noch einmal R heißt normales Feuer.

**Selbst steuern:** Taste Y. Die Kamera hängt fest am Panzer, das Mausrad zoomt, die mittlere Maustaste dreht. V wechselt in die Panzeransicht dicht hinter dem Turm (`lenkung.gd`, Anzeige in `panzeranzeige.gd`). Ohne Selbststeuern fährt ein Panzer rückwärts, wenn das Ziel nah hinter ihm liegt.

**Sandsäcke:** Jeder Soldat trägt zwei, ein Pionier fünf, ein Abschnitt Wall braucht zwei. Neue gibt es an Munitionskisten und langsam an eigenen Flaggen.

**Deckungsplätze:** `stellungssuche.gd` verteilt die Leute mit 1,15 m Abstand hinter alles in 9 m Umkreis. An Hauswänden bleiben alle auf der Seite, auf die gezeigt wird. Grün heißt Deckung, Orange heißt offenes Feld.

**Häuser:** Erdgeschoss und Zwischenboden stehen in `ruine.gd`, darüber setzt `haus.gd` ein zweites Stockwerk mit Dach, acht Bauarten. Von außen ist ein Haus ganz zu. Sind eigene oder gesehene Leute drin, geht alles auf, was den Blick in den Raum verdeckt, und die Sonne scheint hinein (`offen` im Shader). Steht jemand oben, bleibt der Zwischenboden unter ihm. Nur ein kleines Stück geht auf, wenn man mit Ausgewählten darauf zeigt oder wenn Ausgewählte dahinter stehen. Angeschlagene Wandstücke zeigen Löcher, zerstörte werden zu Stümpfen mit Schutt. Gibt eine Hausseite nach, fällt das Dach, die Ruine bleibt begehbar. Fährt ein Panzer hinein, bricht die Wand schon am Bug und bremst ihn (`ram` in `fahrwege.gd`). Fährt er unter dem Zwischenboden durch, stürzt der mit ein. Schon der erste schwere Treffer reißt ein Loch mit Ruß ins obere Stockwerk (`wound`), der nächste bringt die Seite zum Einsturz.

**Gräben:** Echte Löcher im Boden (`graben.gd`, `graben.gdshader`): Boden, Straße und Gras werden dort ausgeschnitten, darin steht ein Erdgitter mit Wall, Bohlen und Laufbrettern. Wer hineingeht, steht 92 cm tiefer und schützt sich nach vorn am besten von allen Deckungen. Nur Pioniere graben, ein Volltreffer verschüttet das getroffene Stück. Panzer fahren darüber. Vor jeder Flagge liegt ein Graben mit einem Trupp (`front.gd`, `trench`).

**Gegner erkennen:** Sichtbare Gegner haben einen roten Umriss, aus der Ferne dazu einen Punkt (`taktik.gd`, `rim`).

**Im Hauptspiel:** Nach jeder Änderung hier `python tools/boden_einbauen.py` starten, sonst merkt das Hauptspiel nichts davon.

**Landschaft:** Grasland, Wüste oder Eis, im Menü oder nach der Runde wählbar, gilt ab der nächsten Runde. Karte und Deckung bleiben gleich, aber Häuser, Pflanzen, Licht und Wetter ändern sich (Lehmbau und Wüstenstation, Polarstation und Blockhütte, Tabelle `LOOKS` in `ruine.gd`): In der Wüste kommen vor allem Staubstürme, im Eis Nebel und Schneestürme, die Fahrzeuge bremsen. Das Hauptspiel setzt sie mit `welt` im Einsatz (0, 1, 2). Alle Oberflächen lesen sie aus dem globalen Shaderwert `welt` in `project.godot`.

**Deine Kompanie:** Wer eine Schlacht überlebt, ist in der nächsten wieder dabei, mit Namen, Rang und Abschüssen. Nach einem Rückzug kommen nur die heim, die am Schiff standen. Nach einer Niederlage kommt niemand heim, nur wer gar nicht gelandet ist, bleibt der Kompanie.

**Trümmer aus dem Orbit:** Alle paar Minuten stürzt ein brennendes Wrackteil der Raumschlacht auf freies Feld (`absturz.gd`), höchstens vier je Runde. Es sucht sich einen Platz ohne Leute, Straßen und Häuser, schlägt einen Krater und bleibt als harte Deckung für beide Seiten liegen.

**Kameraden:** In jedem Trupp gehören immer zwei zusammen. Fällt einer, trauert der andere und kämpft danach gut eine Minute verbissener. In ruhigen Momenten reden die Leute über Wetter, Gegend und Verluste.

**Anschluss ans Hauptspiel:** Eingang ist `set_meta("einsatz",{...})`, Ausgang das Signal `round_over(bericht)` und `get_meta("bericht")`. Alle Felder stehen oben in `kompanie.gd`.

### Tasten im Gefecht

| Taste | Wirkung |
| --- | --- |
| Linksklick, Rahmen | auswählen |
| Rechtsklick | gehen, angreifen, einsteigen, Deckung nehmen; der Mauszeiger zeigt, was passiert |
| Strg und 1 bis 9 | Auswahl als Gruppe merken |
| 1 bis 9 | Gruppe zurückholen, zweimal tippen springt hin |
| Y | Panzer oder Geschütz selbst steuern |
| E | Graben mit der Maus ziehen |
| B | Sandsäcke mit der Maus ziehen, beim Panzer: reparieren |
| G | Granate |
| C, Z | ducken, hinlegen |
| Alt halten | Reichweiten, Sichtfelder und liegende Ausrüstung zeigen |
| WASD, Mausrad | Kamera |
| P | Pause |
| M | Ton aus und an |

Selbst steuern: W und S fahren, A und D drehen, Maus zielen, links Kanone, rechts MG, 1 Spreng, 2 Panzergranate, 3 Bunkerbrecher, Q Nebel, Y oder Escape beendet.

### Was wo steckt

| Datei | Inhalt |
| --- | --- |
| `front.gd` | Karte, Flaggen, Gegenangriffe, Sieg, Niederlage, Zeitlimit |
| `volk.gd`, `volk_modelle.gd` | die drei Gegner |
| `soldat.gd`, `soldat.gdshader`, `soldat_haltung.*` | Soldaten und ihre Bewegungen |
| `fahrzeuge.gd`, `stahl.gdshader` | Kampffahrzeuge von Union und Dominat |
| `volk_fahrzeuge.gd`, `wesen.gdshader` | Großeinheiten der Vael und der Mutanten, Brutmutter, Sporen, Eier |
| `brut.gd` | Sporen, Eier, Brutmutter, Wellen und Verhalten der Mutanten |
| `gras.gd`, `erde.gdshader`, `pflanzen.gd`, `laub.gdshader` | Gras, Boden, Bäume, Büsche, Felsen |
| `leuchtend.gdshader` | gemeinsame Oberfläche aller gebauten Dinge |
| `schiff.gdshader` | Außenhaut der Fregatte |
| `wagen.gd` | liegen gebliebene Schwebewagen |
| `rueckzug.gd` | Rückzug zur Fregatte mit Uhr |
| `panzerposten.gd` | Panzer suchen Stellungen |
| `kuppel.gdshader` | Schild über dem Werksgelände |
| `ducken.gd`, `vorschau.gdshader` | Haltung je nach Deckung, Vorschau |
| `symbole.gd` | alle Befehlssymbole |
| `halten.gd` | Auftrag Verteidigen |
| `ortsplan.gd` | die drei Schlachtfelder |
| `kompanie.gd` | Überlebende und Gefallene über mehrere Schlachten, Anschluss ans Hauptspiel |
| `hilfe.gd` | kurze Hilfe für die ersten Runden, im Menü abschaltbar |
| `klang.gd` | Musik in drei Spuren je nach Gefecht (`tools/build_bodenmusik.py`), Wetterklang, Waffenklang je Volk |
| `missionen.gd` | Aufträge Sabotage, Rettung, Bergung, Grundlage für alle weiteren |
| `konvoi.gd` | Auftrag „Konvoi“: dreimal zwei Laster auf der Straße zum Verladeplatz, vier müssen brennen |
| `jagd.gd` | Auftrag „Kopfgeld“: der Kommandant zieht umher, flieht bei Gefahr und wird nach einer Frist abgeholt |
| `himmel.gdshader` | Himmel, Ringplanet, Berge |
| `landeschiff.gd`, `anflug.gd` | Fregatte, Landung, Ersatzschiff |
| `bauwerk.gd` | Gräben und Sandsäcke ziehen |
| `truemmer.gd`, `wucht.gd` | örtliche Zerstörung, Einschläge, Ton |
| `wetter.gd` | Wetter mit Wirkung auf Sicht, Zielen und Tempo |
| `absturz.gd` | Wrackteile aus dem Orbit, Sturz, Einschlag und Deckung |
| `lenkung.gd` | selbst steuern |
| `leben.gd`, `bergung.gd` | Namen, Verluste, Verwundete, Sanitäter |
| `abwehr.gd`, `lage.gd`, `beschuss.gd` | Verhalten der Gegner |
| `baukasten.gd` | zwölf eigene Kartenteile |

**Soldaten:** Jede Panzerplatte hängt an einem von fünfzehn Knochen. Der Shader liest die Haltung aus `soldat_haltung.bin`, darum kostet ein ganzer Trupp nur einen Zeichenaufruf. Die Folgen heißen ruhe, zielen, lauf, sprint, gang, knien, schleichen, liegen, kriechen, sitzen, sterben, arbeit, wurf, treffer und hocke. `hocke` ist stufenlos von tief bis aufrecht und entsteht mit `python haltung_ducken.py`.

**Kartenbaukasten:** Im Testmenü ein Teil wählen und platzieren. „Karte sichern" behält die eigenen Teile für dieses Schlachtfeld (jedes hat seine eigene Sicherung), sie sind dann in jeder neuen Runde dabei und man kann daran weiterbauen, „Eigene Teile löschen" räumt sie ab. „Wetter wechseln" schaltet durch alle Wetterlagen.

**Quellen:** Die Bewegungen stammen aus der Universal Animation Library 1 und 2 von Quaternius (CC0). Liegen, Kriechen und die Waffenhaltung sind selbst gebaut. Alle Modelle entstehen per Code.

### Prüfen

Alle Dateien `*_test.gd` laufen einzeln und enden mit einer Zeile, in der OK steht:

    godot --headless --path tools/boden -s front_test.gd

Eine ganze Runde ohne Bild simulieren (`volk` 0 Dominat, 1 Vael, 2 Schwarm):

    godot --headless --path tools/boden -s runde_test.gd -- volk=1 seed=2 zeit=2400 echt=480

Ein Bild aufnehmen, es landet unter `user://bild_probe.png`:

    godot --path tools/boden -s bild.gd -- name=probe ort=0,0 weite=30 wetter=Regen volk=schwarm welt=0

Die folgenden Abschnitte beschreiben die älteren Probeszenen und einzelne Bausteine.

## Alter Grafiktest

Bodenprobe.bat im Stammordner doppelklicken. Bei einer frischen Kopie die Standardversion Godot_v4.7.2-stable_win64.exe vorher unter build ablegen. Alternativ tools/boden/project.godot mit Godot 4.7.2 öffnen und F5 drücken. Die Szene verwendet den Compatibility-Renderer.

Nach dem ersten automatischen Schuss kannst du selbst testen.

- 1 wählt den Trupp, 2 den Panzer. Rechtsklick gibt das Bewegungsziel vor.
- Linksklick auf den Boden markiert das Ziel. F oder Leertaste feuert.
- WASD verschiebt die Kamera. Mit gedrücktem Mausrad drehen, durch Scrollen zoomen. R setzt die Kamera zurück.
- P oder Escape pausiert, F11 wechselt das Vollbild.
- Die Zahlenknöpfe wechseln zwischen 8, 100, 300, 600 und 1.000 Soldaten.

Die Masse testet ausschließlich die Darstellung. Es gibt noch keine Einzelwegfindung, Kollisionen oder Kampf-KI. Die FPS sind keine Prognose für fertige Gefechte.

Alle 3D-Modelle entstehen per Code in dieser Probe. Feuer und Ton stammen aus dem vorhandenen Eisenorbit-Ordner assets. Für den Test die Verzeichnisstruktur beibehalten.

Automatischer Grafiktest aus dem Stammordner mit Godot im Suchpfad

    godot --path tools/boden --disable-vsync -s probe.gd

Prüft Treffer, Anzahl der dargestellten Soldaten und Panzerbewegung. Die Bilder probe.png und masse.png liegen danach unter user:// im Godot-Benutzerdatenordner der Bodenprobe.

## PC-Gefecht – Brückenkopf

Bodengefecht.bat startet die eigene Szene gefecht.tscn. Der bisherige Grafiktest bleibt unter Bodenprobe.bat verfügbar.

Freies Testen startet ohne Gegner. Oben rechts lassen sich drei Gegnertrupps spawnen und wieder entfernen. Sektor C und Verluste beenden die Simulation nicht. N setzt die Karte zurück.

1 Schützen, 2 MG, 3 Panzer. Rechtsklick bewegt. Ziele auf eine freie Stelle einer Mauer oder eines Grabens, um die Platzvorschau zu sehen. MG-Feuer verlangsamt und schwächt Trupps. 4 wählt die Pioniere. E aktiviert den Grabenbau. Mit gedrückter linker Maustaste auf freiem Boden oder an einem Grabenende eine Linie ziehen (etwa 9,6 bis 57,6 m). Je 2,4 m kosten 8 Nachschub. Loslassen erteilt den Auftrag. Unter Beschuss pausiert der Bau. Du kannst währenddessen andere Trupps führen. Rechtsklick mit ausgewählten Pionieren bricht den Bau ab und erstattet unverbrauchten Nachschub. Bei Ablösung durch einen Kampftrupp räumen die Pioniere die Stellung. G und Linksklick werfen eine Granate bis 16 m weit. F und Linksklick feuern die Kanone ab 7 m. Explosionen treffen auch Verbündete. P pausiert, R setzt die Kamera zurück, N startet neu.

Die erste Testkarte verwendet Truppbewegung ohne individuelle Wegfindung, feste KI-Vorstöße und einen Unterstützungspanzer. Die Soldaten laufen ihre einzelnen Plätze an. Infanterie umgeht Mauern und Gräben. Ein Kanonentreffer oder zwei Granaten zerstören eine normale Mauer und öffnen den Weg. Gräben bleiben bestehen.

    godot --path tools/boden -s gefecht_test.gd

## Karten

Bodengefecht startet auf einer festen Testkarte. **Neu starten** setzt diese Karte zurück. Die früheren Kartenabläufe werden intern weiterhin als Regressionstests geprüft.

Schützen oder MG in einen Kreis schicken. Nach zehn Sekunden ungestörter Einnahme eines neutralen Sektors liefert er einen Nachschubpunkt pro Sekunde. Beide Seiten im Kreis stoppen den Fortschritt. Der Test läuft auch bei fünf eigenen Sektoren weiter. Hügel und Baumgruppen am Rand sind Kulisse. Die Ruinen im Spielfeld bieten zerstörbare Deckung.

    godot --path tools/boden -s karten_test.gd

## Panzer und Artillerie

H und Linksklick simulieren einen Schuss von der angeklickten Stelle. Die Front hält den Testschuss ab. Von links fällt die Kette aus, von rechts die Kanone und hinten der Motor. Die Richtungen gelten relativ zum Fahrzeug. Die Besatzung verlässt das Fahrzeug bei höchstens 50 Prozent Restzustand. Feinde können das leere Fahrzeug aus der Nähe übernehmen. B schickt die ausgewählte Infanterie zur Reparatur. Pioniere tragen eigene Reparatursets. Andere Soldaten können ein Set aus dem Panzer nutzen. X lässt bei Schäden einen Mechaniker aussteigen, reparieren und zurückkehren. Bei intaktem Panzer steigt die Besatzung aus. Nach deren Ankunft dauert sie fünf Sekunden ohne Beschuss. Wracks bleiben bis zum Neustart.

T und Linksklick rufen externe Artillerie. Sechs Schüsse pro Runde, 2,8 Sekunden Warnzeit, auch eigene Truppen nehmen Schaden. Sicht wird als Entfernung zu eigenen Trupps (26 m) oder dem eigenen Panzer (24 m) geprüft. Krater schützen gegen 35 Prozent des Gewehrschadens. N setzt die Testkarte zurück.

    godot --path tools/boden -s panzer_test.gd

## Freie Gruppen im Bodengefecht

Links zeigen die Karten die eigenen Gruppen mit Stärke und Gesundheit. Ein Klick auf eine Karte oder ein Doppelklick auf einen Soldaten wählt seine Gruppe. Ein einfacher Linksklick auf einen Soldaten wählt ihn einzeln. Ziehe mit der linken Maustaste einen Rahmen auf oder ergänze die Auswahl mit Umschalt. Umschalt und Klick entfernt auch einzelne Soldaten aus der Auswahl.

U bildet eine gemeinsame Gruppe, I teilt die Auswahl in einzelne Einheiten. Rechtsklick bewegt die Auswahl auch ohne feste Gruppe. Lebenspunkte bleiben beim Wechsel erhalten. Fähigkeiten und Inventar folgen den einzelnen Soldaten in ihre neuen Gruppen. Im Zielmodus und beim Grabenbau ist die Rahmenauswahl ausgesetzt.

Gruppentest mit drei Schützen und einem Pionier aus dem Projektordner

    godot --path tools/boden -s gruppen_test.gd

## Befehle mit der Maus

Panzer wählen und unten auf Aussteigen klicken. Die Besatzung ist danach eine eigene Gruppe. Bei einem leeren Panzer schickt ein Rechtsklick die ersten maximal drei ausgewählten Soldaten zum Einsteigen. Andere bleiben zurück. Die bisherige Besatzung kann weiter zu Fuß kämpfen. Pioniere reparieren bei Schäden per Rechtsklick zuerst. Nach der Reparatur erneut klicken, um einzusteigen.

X schickt bei Schäden und verfügbarem Set einen Mechaniker hinaus, sonst schaltet es zwischen Aussteigen und Wiedereinsteigen um. B bleibt für die Reparatur durch Infanterie verfügbar.

Rechtsklick auf ein fertiges Lager schickt die Auswahl in den Versorgungsbereich. Im Radius von neun Metern heilt Infanterie. Material wird über das Inventar aus dem Bestand des Lagers entnommen.

    godot --path tools/boden -s kontext_test.gd

## Haltung, Feuer und Panzerdeckung

C oder Ducken wechselt die Haltung der ausgewählten Soldaten. Geduckt bewegen sie sich halb so schnell, werden erst aus kürzerer Entfernung beschossen und haben bei jedem Schuss eine zusätzliche Ausweichchance von 50 Prozent. V oder Feuer einstellen hält das automatische Feuer an. Die Auswahl kann sich weiterhin bewegen.

Ziele auf den Boden direkt hinter dem Heck eines eigenen besetzten Panzers. Die Vorschau zeigt die Plätze für bewegliche Deckung. Ein Rechtsklick schickt die Auswahl dorthin. Der Panzer drosselt sein Tempo, solange ihm Infanterie folgt. Seine Wanne schützt die Soldaten, wenn sie in der Schusslinie liegt. Ein Rechtsklick auf ein anderes Ziel beendet das Folgen für die Auswahl. Bei einem beschädigten Panzer hat die Reparatur durch ausgewählte Pioniere Vorrang.

    godot --path tools/boden -s deckung_test.gd

## Inventar

Die Auswahlleiste zeigt die verbleibende Munition. Mit **Inventar öffnen** links siehst du die Bestände eines Soldaten, der gesamten Auswahl oder des Panzers. Wähle einen Gegenstand und danach **Geben**, **Einlagern** oder **Entnehmen**. Klicke anschließend mit links auf einen nahen Kameraden, ein Lager oder einen gelben Fundring. Munition wird in Paketen bis zu 30 Schuss bewegt. Andere Gegenstände werden einzeln übertragen.

Jeder Schütze beginnt mit zwei Handgranaten und 120 Schuss. Der Panzer startet mit 20 Schuss für die Kanone, 600 fürs MG und zwei Reparatursets. Pioniere tragen ein eigenes Set. Verbände, Sandsäcke und Minen können gelagert, weitergegeben und im Feld eingesetzt werden.

    godot --path tools/boden -s inventar_test.gd

## Fregatte und Außenlager

Hinter der eigenen Startlinie steht die Union-Fregatte des Hauptspiels. Ihr 3D-Rumpf stammt aus `tools/relief/flotte.py` und verwendet die gebackenen Originalmaterialien mit Union-Blau. Die Laderampe wurde für das Bodengefecht ergänzt und zeigt auf die eigenen Starttruppen. Der Knopf **Fregatte** springt zur Zentrale und zeigt den Verstärkungsknopf. Das Inventar öffnest du separat. Rechtsklick auf das Schiff führt zur Laderampe. Dort kannst du Material aus dem Hauptlager entnehmen. Drei zusätzliche Schützen kosten 45 Nachschub und steigen an der Rampe aus.

Ein neues Außenlager startet leer. Wähle einen Gegenstand im Inventar, entnimm ihn an der Fregatte, schicke die Einheit zum Außenlager und lagere ihn dort ein. Außenlager fassen beispielsweise acht Handgranaten oder 360 Schuss Gewehrmunition. Der Sektorertrag wird über `deposit_supply()` dem Nachschubkonto der Zentrale gutgeschrieben.

    godot --path tools/boden -s zentrale_test.gd

## Spezialisten

Sanitäter und Aufklärer stehen von Anfang an bei den eigenen Truppen. Die Befehlsleiste unten bietet **Verbinden** und bei ausgewählten Sanitätern **Kamerad heilen**. Der Sanitäter heilt schneller und stärker. Bewegung und Beschuss unterbrechen die Behandlung.

Ein ausgewählter MG-Schütze verbraucht für ein MG-Nest einen Satz Sandsäcke. Klicke vor dem MG auf den Boden, um die Schussrichtung festzulegen, und besetze das Nest per Rechtsklick. Das Nest schützt stärker von vorne und verlängert die MG-Reichweite in Schussrichtung.

Pioniere verlegen Schützenminen oder Panzerminen aus ihrem Inventar auf nahem, freiem Boden. Schützenminen treffen gegnerische Infanterie. Panzerminen beschädigen die Kette gegnerischer Fahrzeuge. Aufklärer erkennen nahe gegnerische Minen und entdecken gegnerische Trupps in Büschen. Sie erweitern außerdem die Sicht für Artillerie.

Mit **E** können Pioniere auch vor der Startlinie graben. Ein neuer Abschnitt kann an einem vorhandenen Grabenende beginnen und die Stellung verlängern.

    godot --path tools/boden -s faehigkeiten_test.gd

## Büsche und Sicht

Buschgruppen liegen auf allen Kartentypen entlang der Flanken. Mit **C** duckst du deine Auswahl. Mit **V** stellst du das Feuer ein, damit der Trupp beim Anschleichen seine Position nicht verrät. Die Auswahlleiste meldet **Im Busch**, wenn die gesamte Auswahl in Deckung ist und sich gerade durch keinen Schuss verraten hat.

| Ziel | Normale Beobachter | Aufklärer |
| --- | ---: | ---: |
| Stehend im Freien | 30 m | 45 m |
| Geduckt im Freien | 20 m | 35 m |
| Stehend im Busch | 8 m | 18 m |
| Geduckt im Busch | 4 m | 12 m |
| Hat gerade geschossen | 30 m | 45 m |

Ein Schuss verrät die Position für drei Sekunden. Beide Seiten nutzen dieselbe Erkennung. Die Weltansicht, Minikarte und automatischen Waffen zeigen beziehungsweise erfassen entdeckte Soldaten. Flächenschaden kann auch unentdeckte Einheiten im Einschlagbereich treffen.

    godot --path tools/boden -s sicht_test.gd

## Außen auf dem Panzer mitfahren

Wähle Infanterie und fahre mit der Maus über den Panzer. Das Pfeilsymbol zeigt die Aktion an. Ein Rechtsklick auf einen leeren Panzer lässt die Soldaten als Besatzung einsteigen. Auf einem besetzten eigenen Panzer können bis zu vier Soldaten außen aufsitzen. Der Panzer wartet, solange die Soldaten zu den Einstiegsplätzen laufen.

Mit **Absitzen** oder einem Bewegungsbefehl steigen die ausgewählten Mitfahrer ab. Wenn der Panzer ausgewählt ist, lässt **Absitzen** alle Mitfahrer absteigen. Ein MG-Schütze kann während der Fahrt seine eigene Munition einsetzen und hält sich an **Feuer einstellen**. Außen sitzende Soldaten sind ungeschützt und springen bei einem schweren Treffer ab. Ausgewählte Pioniere reparieren einen beschädigten Panzer weiterhin per Rechtsklick.

    godot --path tools/boden -s aufsitzen_test.gd

## Panzerduelle und Feldgeschütze

Über **Testmenü → Gegner spawnen** kommen ein feindlicher Panzer und eine Feldgeschützmannschaft zum Gefecht dazu. Der Knopf **Gegner: Dominat** wechselt zwischen Dominat-Rot und Vael-Türkis für das nächste Gefecht. Beide nutzen dasselbe Modell wie die Union, mit eigener Besatzung und eigenen Beständen pro Fahrzeug.

Panzer bekämpfen sichtbare gegnerische Fahrzeuge automatisch mit ihrer Kanone. Treffer können Kette, Motor oder Kanone beschädigen. Bei schwerem Schaden steigt die Besatzung aus. Ein Rechtsklick mit Infanterie auf einen verlassenen Panzer übernimmt ihn. Pioniere können ihn reparieren. Ein eroberter Panzer erscheint in der Übersicht und lässt sich separat steuern.

Ein Rechtsklick mit Infanterie auf ein freies Feldgeschütz schickt bis zu zwei ausgewählte Soldaten als Mannschaft dorthin. Ein bemanntes Geschütz schießt automatisch auf sichtbare Ziele. Vor dem Einschlag erscheint ein Warnkreis. Feuer einstellen und das Abziehen der Mannschaft unterbrechen weitere Schüsse. Externe Artillerie bleibt über **T** verfügbar.

    godot --path tools/boden -s gefechtsschwere_test.gd

## Befehlsleiste

Unten stehen die Befehle der ausgewählten Einheit. Bei gemischter Auswahl sind die Aktionen aller gewählten Rollen verfügbar und werden bei Bedarf auf zwei Zeilen verteilt. Die Karten mit Gesundheit und das Inventar der Auswahl stehen links. Die Kopfzeile zeigt den Nachschub der Fregatte, den Ertrag und die gehaltenen Sektoren.

Bei ausgewähltem Panzer schaltet **V** das Bord-MG um. Bei Infanterie wechselt **V** ihren Feuerbefehl. Kanone, Besatzung und Mitfahrer haben eigene Knöpfe. Unter **Testmenü** stehen Gegner, Testtreffer und die Platzierung für Testobjekte. **Fregatte** springt zur Zentrale und öffnet dort die Verstärkungsauswahl.

    godot --path tools/boden -s bedienung_test.gd

## Freie Testkarte und Platzierung

Das Bodengefecht startet auf der festen Spielwiese. Im **Testmenü** kannst du eigene oder feindliche Trupps, Panzer und Geschütze platzieren. Die Stückzahl ist frei einstellbar. Häuser mit begehbarem Innenraum, Betonwände, Gräben, MG-Nester, Büsche, Einschlaglöcher, Container, Fässer, Sperren und weitere kleine Objekte stehen in derselben Liste.

Wähle den gewünschten Eintrag, die Anzahl und **Auf Karte platzieren**. Die Vorschau folgt der Maus. Der erste Linksklick setzt den Standort. Drehe mit der Maus oder dem Mausrad und bestätige mit einem weiteren Linksklick. Rechtsklick bricht ab. Rot markierte Plätze sind belegt oder außerhalb der Testfläche.

**C** duckt Soldaten, **Z** lässt sie sich hinlegen. Die Auswahlleiste zeigt die Haltung und Deckung im Busch, an einer Hauswand oder seitlich am Panzer. Hauswände haben Durchgänge zum Innenraum und blockieren direkte Schüsse. Feuer über niedriger Deckung und indirekte Artillerie bleiben möglich. Mit der Panzerkanone lassen sich Büsche, Deckung und Testobjekte beschädigen. Fässer und Kraftstofftanks können weitere Objekte in der Nähe beschädigen. Panzer fahren um Hindernisse herum und halten vor anderen Fahrzeugen oder Infanterie an, wenn der Weg blockiert ist. Mit Rechtsklick auf ein sichtbares Ziel gibst du dem ausgewählten Panzer einen Feuerbefehl.

Die Kampfzeit und der Nachschub laufen über den Gefechtszustand. Die Methode combat_snapshot() liefert eine Kopie der Gefechtsdaten ohne Verweise auf Modelle oder Bedienelemente. Das ist eine interne Schnittstelle für Prüfung und weitere Arbeit am Boden.

    godot --path tools/boden -s testgelaende_test.gd
    godot --path tools/boden -s boden_abschluss_test.gd

## Handyversion

`python tools/boden_handy.py` baut `build/Eisenorbit-Bodenkampf.apk`, nur mit dem Bodenkampf und der Startseite `handy.tscn`. Mit `--emulator` entsteht dieselbe Fassung für das nachgemachte Handy am PC. Die App heißt `de.eisenorbit.bodenkampf` und liegt neben dem Hauptspiel. Sie wird mit einem Testschlüssel aus `build/` unterschrieben und nirgends veröffentlicht.

- **Steuerung** (`finger.gd`): Antippen wählt den Trupp, ein zweiter Tipp nur den einen Mann. Mit Auswahl ist Antippen der Befehl: hingehen, angreifen, einsteigen. Ziehen schiebt die Karte, zwei Finger zoomen und drehen. Halten zeigt die Plätze, loslassen schickt die Leute hin, halten und ziehen wählt mit einem Rahmen aus. Am PC ausprobieren: `-- --touch-test` anhängen. Prüfung: `finger_test.gd`.
- **Anzeige oben:** Bilder je Sekunde, Rechenzeit des Kampfes je Bild und wie fein das 3D-Bild gerade gerechnet wird.
- **Sparstufe:** Ruckelt es, wird zuerst das 3D-Bild gröber, zuletzt gehen die Schatten aus. Braucht der Kampf zu lange, rechnet er nur in jedem zweiten Bild. Gras, Regen und Schwebeteilchen sind von Anfang an weniger, das Leuchten ist aus.
- **Selbst steuern** fehlt am Handy noch.
- **Grundformen** (`formen.gd`): Nie ein fertiges Mesh nach seinen Punkten fragen. Das holt sie von der Grafikkarte zurück und hat das Bauen der Karte auf dem Handy auf über eine Minute gebracht.
