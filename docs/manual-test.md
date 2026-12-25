# Test von Hand

Alles, wofür es Finger, Augen oder eine echte Tastatur braucht. Die Tests im Repo decken die Rechenregeln ab. Von Hand sind bisher nur Lautstärke, Helligkeit und die Musiktasten benutzt worden, und das vor dem Umbau der Oberfläche vom 25.12.2026.

Abhaken, was passt. Was nicht passt, mit einem Satz unter den Punkt schreiben. Für Fehler in der Erkennung hilft eine Aufnahme aus dem Touch-Inspektor.

## Vorbereitung

- [ ] Im Ordner des Repos bauen: `xcodebuild -project Padglide.xcodeproj -scheme Padglide -configuration Debug -derivedDataPath .build/xcode build`. Am Ende steht `BUILD SUCCEEDED`. Mit `Local.xcconfig` (siehe README) bleibt die Berechtigung über neue Builds erhalten.
- [ ] Zuerst in der Menüleiste Platz schaffen: Programme mit eigenem Symbol beenden oder Symbole mit gehaltener ⌘-Taste hinausziehen. Ohne Platz zeigt die App statt des Felds nur ein Fenster.
- [ ] Starten: `open .build/xcode/Build/Products/Debug/Padglide.app`. In der Menüleiste steht das Symbol (eine zeichnende Hand), ein Klick öffnet das Feld. Beim allerersten Start erscheint stattdessen das Fenster „Willkommen bei Padglide“, siehe „Begrüßung“.
- [ ] Ohne Berechtigung steht im Feld „Berechtigung „Bedienungshilfen“ fehlt“. Über „Systemeinstellungen öffnen …“ erteilen. Innerhalb von etwa einer Sekunde verschwindet der Hinweis, und die Hand oben im Feld ist nicht mehr blass, ohne Neustart.
- [ ] Falls schon eine Belegung gespeichert ist: in den Einstellungen (Zahnrad unten im Feld) unter „Belegung“ mit „Zurücksetzen …“ anfangen. Standard ist ⌘ mit „Vorheriger Titel“, „Play/Pause“ und „Nächster Titel“ oben, „Helligkeit“ links und „Lautstärke“ rechts.

**Feld oder Fenster:** Das Feld hängt mit einer Spitze unter dem Symbol und hat keine Titelleiste. Das Fenster hat eine Titelleiste „Padglide“ mit rotem Knopf. Punkte mit **(Feld)** gelten nur für das Feld, Punkte mit **(Fenster)** nur für das Fenster, alle anderen für beide. Erscheint trotz freiem Platz beim Start ein Fenster, ist das ein Fehler: notieren und für die Punkte mit **(Feld)** auf das Symbol klicken.

Für Punkte mit eigenem Testordner: erst die App beenden, dann `mkdir -p /tmp/padglide-test` und `open --env PADGLIDE_SUPPORT_DIR=/tmp/padglide-test .build/xcode/Build/Products/Debug/Padglide.app`. So bleibt die echte Konfiguration unberührt.

## Grundfunktion

- [ ] **Lautstärke:** ⌘ halten, am rechten Rand hoch und runter gleiten. Die Lautstärke folgt stufenlos, oben rechts unter der Menüleiste zeigt ein Balken den Wert, und ein Wisch über die ganze Höhe geht etwa von ganz leise bis ganz laut.
- [ ] **Aus der Ecke gleiten:** ⌘ halten, den Finger ganz oben links aufsetzen (über dem Feld „Vorheriger Titel“) und nach unten gleiten. Die Helligkeit folgt. Dasselbe oben rechts regelt die Lautstärke. Tippen in derselben Ecke löst weiter „Vorheriger Titel“ bzw. „Nächster Titel“ aus.
- [ ] **Lautstärke mit Ton:** Musik laufen lassen und langsam wie schnell gleiten. Der Ton wird gleichmäßig lauter und leiser, ohne Sprünge oder Knacken. Dasselbe einmal mit Kopfhörern oder einem anderen Ausgabegerät.
- [ ] **Helligkeit:** ⌘ halten, am linken Rand hoch und runter gleiten. Das eingebaute Display wird heller und dunkler, mit Balken.
- [ ] **Play/Pause:** Bei laufendem Player ⌘ halten und oben in der Mitte tippen. Die Wiedergabe hält an, ein zweites Tippen setzt sie fort; die Anzeige nennt die Funktion.
- [ ] **Nächster Titel:** ⌘ halten, oben rechts tippen. Der nächste Titel läuft.
- [ ] **Vorheriger Titel:** ⌘ halten, oben links tippen. Der Player springt zum Titelanfang oder zum vorherigen Titel.
- [ ] **Zeiger steht:** Beim Gleiten an beiden Seiten bleibt der Mauszeiger dort, wo er beim Aufsetzen war, auch ohne Zittern. Nichts darunter scrollt oder zoomt mit.
- [ ] **Zeiger läuft sofort wieder:** Nach einem Gleiten und nach einem Tippen folgt der Zeiger dem Finger ohne spürbare Pause.
- [ ] **Finger liegt schon:** Einen Finger am rechten Rand ruhen lassen, dann ⌘ drücken und gleiten. Die Lautstärke folgt.
- [ ] **Haptik:** Beim Tippen auf ein Feld tickt das Trackpad einmal, am Anschlag der Lautstärke (0 und 100 %) einmal. Beim gestuften Regler (siehe Aktionen) tickt jeder Schritt.
- [ ] **Erstes Tippen:** Direkt nach dem Start, direkt nach dem Erteilen der Berechtigung und direkt nach dem Entsperren ⌘ halten und oben tippen. Schon das allererste Tippen wirkt. Ein Finger, der schon beim Start der App lag, kann als frisch aufgesetzt zählen. Dann löst er etwas aus, aber nur, wenn ⌘ gehalten ist, er auf einem Tasten-Feld liegt und innerhalb von 0,3 Sekunden nach seinem ersten Bild abhebt.
- [ ] **Zweimal schnell tippen:** Mit eingeschaltetem „Klick durch Tippen“ zweimal rasch nacheinander auf „Nächster Titel“ tippen. Es sollen zwei Titel weitergehen; möglich ist, dass das zweite Tippen verloren geht.
- [ ] **Schräg am inneren Rand:** Am inneren Saum des rechten Randstreifens ansetzen und schräg nach innen gleiten. Die Erkennung darf dann ausbleiben. Notieren, ob das im Alltag stört oder ob gewollte, leicht schräge Wische verloren gehen (Schwellen sind noch nie mit Fingern geprüft).

## Was nicht passieren darf

- [ ] **Ohne ⌘:** Ohne Sondertaste an allen Rändern tippen, gleiten und normal arbeiten. Es passiert nie etwas von der App.
- **Zu den nächsten beiden Punkten:** Die App glaubt den Ereignissen der Sondertasten und fragt nicht beim System nach, ob die Taste wirklich noch gehalten ist. Die Punkte prüfen, ob ihr dabei ein Loslassen entgehen kann. Die Nachfrage ist gebaut, aber ausgeschaltet (`docs/spikes.md`, Nachträge). Scheitert einer der beiden Punkte, ist das der Grund, sie nach einer Messung mit echten Tasten einzuschalten.
- [ ] **Nach „Apps wechseln“ ohne Taste:** „Apps wechseln“ an einen Rand legen und mit ⌘ gleiten. ⌘ loslassen, bevor der Finger abhebt, dann abheben. Jetzt keine Taste halten und am rechten Rand gleiten: Die Lautstärke bleibt, der Zeiger läuft normal.
- [ ] **Nach einem Passwortfeld ohne Taste:** In ein Passwortfeld klicken, dort ⌘ drücken und loslassen, das Feld verlassen und ohne Taste an einem Rand gleiten. Es passiert nichts. Dasselbe im Terminal, während dort im Menü „Terminal“ der Punkt „Sichere Tastatureingabe“ eingeschaltet ist (danach wieder ausschalten). Hält man danach ⌘, gehen die Gesten wie gewohnt.
- [ ] **Zweimal tippen, ohne ⌘ loszulassen:** „Nächster Tab“ (⌃⇥) an den oberen Rand legen, in Safari mehrere Tabs öffnen. ⌘ halten und zweimal nacheinander auf das Feld tippen, ohne ⌘ loszulassen. Auch das zweite Tippen wirkt. Dasselbe mit „Wiederholen“ (⇧⌘Z).
- [ ] **Andere Sondertaste:** ⌘ und Umschalt zusammen halten und gleiten. Es passiert nichts, solange es dafür keine Belegung gibt. Eine der beiden Tasten loslassen startet auch keine Geste.
- [ ] **⌘-Klick mit dem Daumen:** Zuerst „Kopieren“ an den unteren Rand legen. ⌘ halten und unten mit dem Daumen das Trackpad durchdrücken, z. B. auf einen Link. Es ist ein normaler ⌘-Klick, „Kopieren“ wird nicht ausgelöst.
- [ ] **Klicken und Ziehen:** ⌘ halten, am rechten Rand klicken und ziehen. Die Lautstärke ändert sich nicht.
- [ ] **Scrollen mit zwei Fingern:** ⌘ halten und mit zwei Fingern scrollen, aus der Mitte und vom Rand aus. Es scrollt (oder zoomt) wie gewohnt, die App tut nichts.
- [ ] **Aufliegender Daumen:** Den Daumen am unteren Rand ruhen lassen, ⌘ halten und mit dem Zeigefinger am rechten Rand gleiten. Das sind zwei Finger, es passiert also mit Absicht nichts. Notieren, was geschieht und ob das im Alltag stört.
- [ ] **Zweiter Finger beim Gleiten:** Während des Gleitens einen zweiten Finger aufsetzen und dann zoomen oder scrollen. Die Geste endet, danach verhält sich das Trackpad normal.
- [ ] **Zeiger am Rand:** ⌘ halten und den Zeiger vom Rand aus quer in die Mitte bewegen. Der Zeiger läuft normal, kein Regler springt.
- [ ] **⌘C mit aufliegendem Finger:** Finger am rechten Rand liegen lassen, ⌘C drücken und gleiten. Es wird kopiert, die Lautstärke bleibt. Erst nach Loslassen aller Sondertasten geht wieder etwas.
- [ ] **Ruhender Finger:** Finger länger als eine Sekunde oben liegen lassen, mit ⌘, und abheben. Nichts wird ausgelöst.
- [ ] **Kein Klick beim Tippen oben:** Mit eingeschaltetem „Klick durch Tippen“ den Zeiger auf einen Knopf oder Link stellen, ⌘ halten, oben auf ein Feld tippen. Die Funktion läuft, unter dem Zeiger wird nichts angeklickt, auch nicht verzögert. Ein Klick eine Sekunde später geht normal.
- [ ] **Andere Trackpad-Werkzeuge:** Falls BetterTouchTool oder Ähnliches läuft: Während einer Geste darf es nicht zusätzlich reagieren. Verworfene Ereignisse sehen solche Werkzeuge möglicherweise trotzdem.
- [ ] **Beenden beim Gleiten:** In einem Terminal `sleep 5; osascript -e 'quit app id "de.pg-development.padglide"'` starten und währenddessen am Rand gleiten. Die App beendet sich ohne Absturz, Zeiger und Scrollen sind sofort normal (nachsehen in der Konsole unter „Absturzberichte“).
- [ ] **Sofort abgeschossen:** Dasselbe mit `sleep 5; pkill -9 -x Padglide`. Zeiger und Scrollen sind sofort normal.
- [ ] **Mehrmals beenden beim Gleiten:** Den Befehl aus „Beenden beim Gleiten“ einige Male wiederholen und die App jedes Mal neu starten. Kein Absturz, nichts hängt.

## Oberfläche

### Öffnen und schließen

- [ ] **(Feld)** Ein Klick auf das Symbol öffnet das Feld, ein zweiter schließt es, ebenso ein Klick daneben (auch in einer anderen App) und Esc.
- [ ] **(Feld)** Nach dem Schließen hat die vorher benutzte App wieder den Fokus: Tastatureingaben landen dort, ohne dass man erst hineinklickt.
- [ ] Alle Knöpfe im Feld reagieren auf den ersten Klick.
- [ ] Erster Start (Testordner, vorher mit `rm -rf /tmp/padglide-test` leeren): Statt des Felds erscheint die Begrüßung, siehe „Begrüßung“.

### Hinzufügen, ziehen, entfernen

- [ ] Die Felder füllen ihren Rand ganz, ohne Lücke am Ende. Geht der Zeiger auf einen Rand, rücken dessen Felder federnd zusammen, und an dem Ende, dem der Zeiger näher ist, erscheint ein „+“: oben und unten links oder rechts, an den Seiten oben oder unten. Wandert der Zeiger über die Mitte des Rands, wechselt das „+“ das Ende. Verlässt er den Rand, füllen die Felder ihn wieder. An einem vollen Rand passiert nichts.
- [ ] Das „+“ wird unter dem Zeiger etwas kräftiger, aber nicht blau. Beim Öffnen des Felds ist kein „+“ vorausgewählt und keines blau umrandet.
- [ ] Ein Feld, das über das „+“ am Anfang eines Rands entsteht, steht vor den anderen; eines über das „+“ am Ende dahinter. Während ein Feld gezogen wird, ist keines zu sehen. Eine Belegung ganz ohne Felder zeigt alle vier.
- [ ] Mit dem Zeiger auf einen Rand gehen und auf das „+“ klicken. Die Funktionsliste schiebt sich flüssig herein, das Feld behält dabei seine Größe, das Suchfeld hat den Fokus. Auch zwischen den Schritten der Liste (etwa bei „Eigenes Tastenpaar“ oder einer Funktion mit Angabe) ändert das Feld seine Größe nicht.
- [ ] „laut“ suchen und die Eingabetaste drücken: „Lautstärke“ wird gewählt, die Liste schließt sich.
- [ ] Die Liste erneut öffnen und etwas suchen: Das erste Esc leert nur die Suche, das zweite schließt die Liste.
- [ ] Der Pfeil zurück oben links leert nicht erst die Suche: Im ersten Schritt schließt es die Liste sofort. In einem späteren Schritt (z. B. nach „Ein Link …“) geht es einen Schritt zurück.
- [ ] Ein neues Feld wächst aus dem „+“, die Nachbarn rücken federnd zusammen, das Trackpad tickt. Es fühlt sich flüssig an.
- [ ] Oben auf sechs Felder auffüllen. Jedes der sechs lässt sich mit ⌘ und Tippen einzeln treffen; danach erscheint dort kein „+“ mehr. Links und rechts passen je zwei.
- [ ] Ein Feld mit der Maus an eine andere Stelle und an einen anderen Rand ziehen. Die anderen weichen aus, eine Lücke zeigt das Ziel, das Ergebnis bleibt.
- [ ] Ein Feld auf einen vollen Rand ziehen: Dessen Felder wackeln, nichts ändert sich. Loslassen außerhalb eines Rands bringt das Feld zurück.
- [ ] Ein Feld wählen, mit „Entfernen“, mit der Rückschritttaste und mit Entf löschen. Es schrumpft, die Nachbarn füllen die Lücke.
- [ ] „Nach vorn“ und „Nach hinten“ (die beiden Pfeile) vertauschen die Felder. „Andere Funktion …“ ersetzt die Funktion an derselben Stelle.
- [ ] „Empfindlichkeit“ ganz nach links und ganz nach rechts: Der Regler wird träger beziehungsweise schneller. In der Mitte rastet der Schieber ein.
- [ ] „Richtung umkehren“ einschalten: Gleiten wirkt andersherum.
- [ ] Mit „Bewegung reduzieren“ (Systemeinstellungen → Bedienungshilfen → Anzeige) wird nur ein- und ausgeblendet, das Ziehen geht trotzdem.

### Belegungen

- [ ] Das „+“ neben den Belegungen legt eine Belegung für ⌥ an. Sie ist leer: über das „+“ am rechten Rand z. B. „Stummschalten“ hinzufügen. ⌥ halten und rechts tippen schaltet stumm, ⌘ halten und rechts gleiten regelt weiter die Lautstärke.
- [ ] Die gewählte Belegung trägt einen kleinen Pfeil nach unten. Ein Klick auf sie öffnet ihr Menü neben dem Feld. Sondertasten ändern geht, das Feld darunter bleibt offen. Schon vergebene Kombinationen sind ausgegraut.
- [ ] „Belegung löschen …“ fragt „Diese Belegung mit allen Feldern löschen?“. Die Frage blendet weich an die Stelle der Tasten, das Menü behält seine Größe. „Abbrechen“ und „Löschen“ tun, was sie sagen. Bei nur einer Belegung ist der Knopf ausgegraut.
- [ ] Eine gelöschte Belegung schrumpft weg, eine neue wächst an ihrer Stelle, und die anderen rücken federnd nach.

### Angaben, Dateidialog, Kürzelaufnahme

- [ ] Bei „Eine App …“, „Eine Datei …“ und „Ein Ordner …“ erscheint der Dateidialog **über** dem Feld, das Feld bleibt offen. Wählen und Abbrechen gehen beide, danach hat das Feld wieder den Fokus.
- [ ] „Ein Link …“, „Text, der getippt wird …“ und „Bildschirmfotos …“ fragen ihre Angabe ab. „Übernehmen“ ist erst bei brauchbarer Eingabe aktiv; ⌘V funktioniert in den Textfeldern. Ein Link braucht seinen Anfang: `localhost:3000` und `example.com:8080/x` werden nicht angenommen, `http://localhost:3000` und `mailto:name@example.com` schon.
- [ ] „Beliebiges Tastenkürzel …“: „Zum Aufnehmen klicken“, dann ein Kürzel auf der echten Tastatur drücken. Es wird richtig beschriftet, das Feld bleibt während der Aufnahme offen, Esc bricht ab, eine Taste ohne Sondertaste wird nicht übernommen. Wechselt man während der Aufnahme in eine andere App, endet die Aufnahme, und das Feld lässt sich danach wie sonst schließen.
- [ ] Kürzel mit Funktionstaste: In den Systemeinstellungen unter Tastatur → Tastaturkurzbefehle → App-Kurzbefehle für TextEdit beim Menüpunkt „Alles auswählen“ ⌃⌥F6 eintragen (der Menütitel muss genau stimmen). TextEdit beenden und neu öffnen und dort ⌃⌥F6 einmal auf der Tastatur drücken: Erst wenn das den ganzen Text markiert, geht es weiter. Dann ⌃⌥F6 als „Beliebiges Tastenkürzel …“ aufnehmen (am MacBook dafür eventuell zusätzlich fn halten, VoiceOver aus) und in TextEdit über das Feld auslösen. Der ganze Text wird markiert, wie beim Drücken auf der Tastatur. Danach den Eintrag in den Systemeinstellungen wieder löschen.
- [ ] „Zwei eigene Aktionen …“ fragt erst die eine Richtung („Nach rechts gleiten“ bzw. „Nach oben gleiten“), dann die andere. Beide wirken beim Gleiten.

### Tastatur und VoiceOver

- [ ] Mit eingeschalteter Tastaturnavigation alle Bedienelemente mit ⇥ erreichen, im Feld und im Einstellungsfenster.
- [ ] Mit VoiceOver (⌘F5) durch das Feld gehen: Felder, „+“-Knöpfe, Belegungen, Schalter und Schieber werden verständlich angesagt. Dasselbe im Einstellungsfenster und in der Begrüßung.

## Kopf des Felds und Einstellungen

Das Einstellungsfenster öffnet das Zahnrad unten im Feld, oder ⌘, solange das Feld oder ein Fenster der App vorn ist. Es hat die Teile „Allgemein“, „Belegung“, „Berechtigungen“, „Touch-Inspektor“ und „Info“.

- [ ] Im Feld über „…“ → „Gesten pausieren“: Im Feld steht „Die Gesten sind pausiert.“, die Hand oben ist blass, keine Geste wirkt. „Gesten fortsetzen“ im Hinweis oder im Menü: Der Hinweis verschwindet, alles geht. Der Schalter „Gesten“ in den Einstellungen unter „Allgemein“ tut dasselbe und zeigt denselben Stand.
- [ ] **(Feld)** Solange der Schalter aus ist, ist das Symbol in der Menüleiste ausgegraut.
- [ ] Hinweise im Feld: Die Berechtigung entziehen → Hinweis „Berechtigung „Bedienungshilfen“ fehlt“, wieder erteilen → kein Hinweis. Zwei weitere Hinweise lassen sich am MacBook nicht gezielt herbeiführen: „Kein Trackpad gefunden, oder es meldet keine Finger“ (das eingebaute Trackpad ist immer da; geht nur an einem Mac ohne eigenes, wenn das Magic Trackpad getrennt ist) und „Die Sondertasten lassen sich nicht lesen“. Taucht einer von beiden auf, notieren, was vorher war.
- [ ] „Anzeige beim Regeln“ aus: keine Anzeige mehr oben rechts. „Haptik im Trackpad“ aus: kein Ticken.
- [ ] „Breite der Ränder“ ganz schmal und ganz breit: Der Bereich, in dem eine Geste beginnt, ändert sich spürbar.
- [ ] Etwas ändern, die App beenden und neu starten: Die Änderung ist noch da.
- [ ] „Exportieren …“ (unter „Belegung“) schlägt `Padglide-<Datum>.json` vor. Die Datei entsteht.
- [ ] Belegung und „Breite der Ränder“ ändern, dann „Importieren …“ mit dieser Datei: Beides ist wieder wie beim Export. Eine beliebige andere JSON-Datei ergibt „Diese Datei ist als Belegung nicht verwendbar. Es wurde nichts geändert.“
- [ ] Der Import lässt die Schalter in Ruhe: Die App ausschalten und „Anzeige beim Regeln“ und „Haptik im Trackpad“ umlegen, exportieren, alle drei wieder zurückstellen und die Datei importieren. Die App bleibt eingeschaltet, Anzeige und Haptik bleiben, wie sie sind.
- [ ] Eine Datei ohne Belegung wird abgelehnt: `echo '{"version":1,"isEnabled":true,"layers":[],"edgeWidth":0.18,"showsHUD":true,"hapticsEnabled":true}' > /tmp/leer.json`, dann `/tmp/leer.json` importieren (im Dialog ⇧⌘G). Es erscheint dieselbe Meldung, und nichts ändert sich.
- [ ] Solange der Dialog für Export oder Import offen ist, lässt sich im Einstellungsfenster nichts anklicken. Danach geht alles wieder.
- [ ] „Zurücksetzen …“ fragt „Auf die Standardbelegung zurücksetzen?“. „Abbrechen“ und Esc ändern nichts, „Zurücksetzen“ stellt den Standard her.
- [ ] „Bei der Anmeldung starten“ einschalten: Die App steht unter Systemeinstellungen → Allgemein → Anmeldeobjekte, und nach Ab- und Anmelden läuft sie. Ausschalten entfernt sie.
- [ ] Den Eintrag in den Systemeinstellungen ändern und zum Einstellungsfenster zurückkehren: Der Schalter zeigt den neuen Stand.
- [ ] Verlangt macOS nach dem Umlegen des Schalters in der App eine Freigabe, steht sofort darunter der Hinweis auf „Anmeldeobjekte“. Er verschwindet, sobald man woanders war und zurückkommt. Zum Aufräumen (eingetragen ist der Testbuild) den Eintrag in den Systemeinstellungen unter Allgemein → „Anmeldeobjekte“ entfernen; der Schalter in der App steht in diesem Fall schon auf aus.
- [ ] Unter „Berechtigungen“ zeigt die Zeile „Bedienungshilfen“ passend „Erteilt“ mit grünem oder „Fehlt“ mit orangem Punkt. Unter „Info“ öffnet „Quellcode auf GitHub“ den Browser.
- [ ] Ein Klick auf einen Teil in der Seitenleiste: Die Markierung gleitet zur neuen Zeile, deren Symbol hüpft einmal, der alte Inhalt blendet aus und der neue kommt kurz danach von unten herein. Die beiden Inhalte scheinen nicht durcheinander.
- [ ] Unter „Info“ kommen Hand, Name und Text nacheinander herein. Ein Klick auf die Hand lässt sie hüpfen.

## Aussehen und Live-Bild

Seit dem 25.12.2026 neu. Nichts davon hat bisher jemand am laufenden Programm gesehen; die Bilder aus `--render-previews` zeigen kein Glas und graue Schalter.

- [ ] Feld, Seitenleiste der Einstellungen und Anzeige liegen auf Glas: Der Hintergrund scheint durch, Text bleibt hell wie dunkel gut lesbar. Über einem sehr hellen und einem sehr bunten Fenster prüfen.
- [ ] Schalter und der Knopf „Weiter“ sind in der Akzentfarbe, solange das Feld oder Fenster vorn ist.
- [ ] Das Symbol in der Menüleiste ist auf heller wie dunkler Menüleiste gut zu erkennen und sitzt auf der Höhe der anderen Symbole.
- [ ] Das App-Icon (helle Fläche, dunkler Umriss einer Hand mit gestrecktem Finger, blauer Bogen links daneben, im Stil des Symbols der Menüleiste) erscheint im Finder und in den Systemeinstellungen unter „Bedienungshilfen“. Unter „Info“ steht stattdessen die zeichnende Hand auf einer runden Fläche, wie in der Begrüßung.
- [ ] **Live-Bild:** Das Feld öffnen, ⌘ halten und einen Finger aufs Trackpad legen: Im Bild sitzt ein blauer Punkt an derselben Stelle. Am rechten Rand gleiten: Das Feld „Lautstärke“ bekommt einen Rahmen, seine Füllung folgt dem Wert, in der Mitte steht der Wert in Prozent. Oben auf „Play/Pause“ tippen: Das Feld blitzt kurz auf, in der Mitte steht kurz „Play/Pause“.
- [ ] Das Live-Bild ruckelt nicht, und die App braucht bei offenem Feld und bewegtem Finger keine auffällige Rechenzeit (Aktivitätsanzeige).
- [ ] Ist eine andere Belegung gewählt als die, deren Tasten gehalten sind, zeigt das Bild keine Finger.
- [ ] Der Menüknopf „…“ unten im Feld öffnet sein Menü beim ersten Klick, auch gleich nach dem Öffnen des Felds. „Touch-Inspektor …“, „Begrüßung zeigen …“ und „Padglide beenden“ tun, was sie sagen. Das Feld schließt sich, sobald ein Fenster der App aufgeht.
- [ ] Die Anzeige sitzt oben rechts unter der Menüleiste, etwa dort, wo macOS Lautstärke und Helligkeit zeigt, und überdeckt deren Anzeige nicht störend, wenn beide zugleich erscheinen.

## Begrüßung

Mit eigenem Testordner starten (siehe „Vorbereitung“), damit die App den Start für den ersten hält. Später über „…“ → „Begrüßung zeigen …“.

- [ ] Beim allerersten Start erscheint das Fenster in der Bildschirmmitte und vor allen anderen Fenstern, auch wenn die App aus dem Terminal gestartet wurde und eine andere App mit großem Fenster vorn ist. Das Feld bleibt zu. Es ist aus demselben Material wie das Feld: Der Schreibtisch scheint durch, der Text bleibt hell wie dunkel gut lesbar. Schritt 1 zeigt die Gestenhand.
- [ ] Schritt 2 ohne Berechtigung: „Noch nicht erteilt“ mit orangem Punkt. „Systemeinstellungen öffnen …“ öffnet sie, und die App steht dort in der Liste. Nach dem Erteilen wechselt die Zeile binnen etwa einer Sekunde auf „Erteilt“, und der Knopf heißt „Weiter“. „Später“ schließt das Fenster.
- [ ] Schritt 3: ⌘ halten und am Rand gleiten oder tippen. Das Bild folgt den Fingern wie im Feld, und darunter erscheint „Mehr ist es nicht.“ „Fertig“ schließt das Fenster.
- [ ] Der Zeilenschalter löst den blauen Knopf aus. Das Fenster lässt sich an seiner Fläche verschieben.
- [ ] Die Knöpfe liegen in allen drei Schritten auf derselben Höhe. Beim Weiterschalten springt nichts.
- [ ] Beim Öffnen und bei jedem Schritt kommt zuerst das Symbol mit einem kleinen Federn herein, dann nacheinander Titel und Text von unten. Der alte Schritt geht vorher nach links weg, die beiden stehen nie übereinander. Der Punkt des offenen Schritts ist ein kurzer Strich, der mitwandert.
- [ ] Wird die Berechtigung erteilt, während Schritt 2 offen ist, hüpft die Hand einmal, der Punkt wird grün, und „Später“ blendet aus, während aus „Systemeinstellungen öffnen …“ „Weiter“ wird.
- [ ] In Schritt 3 erscheint „Mehr ist es nicht.“ beim ersten Gleiten oder Tippen mit einem kleinen Federn.
- [ ] Mit „Bewegung reduzieren“ (Systemeinstellungen → Bedienungshilfen → Anzeige) ist alles sofort da, ohne Bewegung.

## Aktionen

Zum Testen eine Funktion auf ein freies Feld legen und mit ⌘ tippen oder gleiten. Bei deutscher Tastatur prüfen.

### Musik und Ton, Bildschirm, Dein Mac

- [ ] „Stummschalten“ schaltet den Ton aus und wieder ein. Hat das Ausgabegerät keinen Regler (manche HDMI-Monitore), steht in der Anzeige „Das Ausgabegerät hat keinen Lautstärkeregler“, und auch die Lautstärke meldet das.
- [ ] Lautstärke bei stummem Ton: Stummschalten, dann nach unten gleiten – es bleibt stumm. Nach oben gleiten – der Ton ist wieder da, wie bei den Lautstärketasten.
- [ ] Lautstärke und Helligkeit mit eingeschalteter „Anzeige beim Regeln“ mehrere Sekunden lang zügig hin und her regeln. Der Balken läuft ohne Ruckeln mit, der Zeiger steht dabei still und bewegt sich danach flüssig.
- [ ] „Ruhezustand für Display“ macht den Bildschirm dunkel. Danach gehen die Gesten weiter.
- [ ] „Bildschirm sperren“ sperrt (⌃⌘Q). Nach dem Entsperren gehen die Gesten weiter.
- [ ] „Bildschirmfotos“ in allen drei Arten: „Ganzer Bildschirm“ (⇧⌘3), „Ausgewählter Bereich“ (⇧⌘4), „Leiste mit allen Optionen“ (⇧⌘5).
- [ ] „Mission Control“ öffnet und schließt sich beim zweiten Tippen.
- [ ] „Programmfenster“ und „Schreibtisch einblenden“ tun das, beim zweiten Tippen wieder zurück.
- [ ] „Spotlight“ öffnet die Suche. Ist das Kürzel in den Systemeinstellungen ausgeschaltet, sagt die Anzeige das.

### Bearbeiten, Tabs und Fenster

- [ ] „Widerrufen“ und „Wiederholen“ in TextEdit, mit deutscher Tastatur (Z und Y dürfen nicht vertauscht sein).
- [ ] „Kopieren“, „Einsetzen“, „Ausschneiden“, „Alles auswählen“ in einem Textfeld.
- [ ] „Zurück“ und „Vorwärts“ in Safari und im Finder, mit deutscher Tastatur (⌘[ und ⌘]).
- [ ] „Neuer Tab“, „Nächster Tab“, „Tab schließen“, „Neu laden“, „Minimieren“, „Vollbildmodus“ in Safari.
- [ ] „Zur letzten App wechseln“ holt die zuvor benutzte App nach vorn. Notieren, ob eine App ohne offenes Fenster dabei ein neues öffnet.
- [ ] Die Tastaturbelegung in den Systemeinstellungen (oder über das Menü) auf „US“ umstellen, ohne die App neu zu starten. „Widerrufen“ und „Zurück“ wirken weiter; danach zurückstellen.

### Etwas öffnen, Alles andere

- [ ] Eine App, eine Datei, ein Ordner und ein Link öffnen sich. Ist das Ziel gelöscht, sagt die Anzeige „Das Ziel gibt es nicht mehr“.
- [ ] Ein aufgenommenes Tastenkürzel wirkt in der App im Vordergrund, ohne dass das gehaltene ⌘ dazukommt (z. B. im Feld ⌃A aufnehmen, dann in einem Textfeld über das Feld auslösen: Der Cursor springt an den Zeilenanfang).
- [ ] „Text, der getippt wird“ mit einem langen Text samt Umlauten, Emoji und Zeilenumbruch in TextEdit: Er kommt vollständig und in der richtigen Reihenfolge an.
- [ ] „Kurzbefehl aus „Kurzbefehle““: Die Liste zeigt die eigenen Kurzbefehle, der gewählte läuft.

### Auf einem Regler

- [ ] „Tastaturhelligkeit“ (bei gedämpftem Licht und offenem Deckel): Die Tasten werden heller und dunkler. Das hat über diesen Code noch nie sichtbar funktioniert. Regelt macOS die Beleuchtung gerade selbst ab, steht in der Anzeige „Die Tastaturbeleuchtung ist nicht verfügbar“. Vorher nachsehen, ob sie dunkler steht als gewohnt (Entwicklungstests haben sie verstellt).
- [ ] „Scrollen“ senkrecht: Finger nach oben bewegt die Ansicht nach oben. Waagerecht (Feld oben oder unten): Finger nach rechts bewegt die Ansicht nach rechts. Notieren, ob sich eine Richtung falsch anfühlt.
- [ ] „Zoomen“ in Safari: nach oben oder rechts größer (⌘+), andersherum kleiner (⌘−).
- [ ] „Apps wechseln“, ⌘ die ganze Zeit gehalten: Der Umschalter erscheint, jeder Schritt wandert weiter oder zurück.
- [ ] Bei „Apps wechseln“ den Finger abheben und ⌘ noch gehalten lassen. Was dann passiert, ist nie gemessen worden. Erwartet: Der Umschalter schließt sich und die gewählte App kommt nach vorn, danach hängt keine Taste. Alles andere ist ein echter Fehler. Notieren: Was tat der Umschalter beim Abheben, was beim anschließenden Loslassen von ⌘, welche App war dann vorn, und verhalten sich Tippen und Klicken danach normal?
- [ ] Bei „Apps wechseln“ zuerst ⌘ loslassen, während der Finger noch liegt: Der Umschalter schließt sich, nichts bleibt hängen.
- [ ] Dasselbe mit einer Belegung auf ⌥, in die „Apps wechseln“ gelegt ist.
- [ ] „Tabs wechseln“ geht Tab für Tab vor und zurück.
- [ ] „Schreibtische wechseln“ (mindestens zwei Schreibtische): nach rechts gleiten geht zum rechten Schreibtisch, nach links zurück, obwohl ⌘ gehalten ist.
- [ ] „Widerrufen & Wiederholen“: nach links bzw. unten widerruft, nach rechts bzw. oben wiederholt, Schritt für Schritt.
- [ ] Mitten im Gleiten bei „Apps wechseln“ die App beenden (Befehl wie bei „Beenden beim Gleiten“) und in einem zweiten Durchgang den Mac zuklappen. ⌘ bleibt nicht hängen.

### „Deine Stelle im Titel“

- [ ] Mit laufender Music-App zum ersten Mal auf dem Feld gleiten: macOS fragt nach der Erlaubnis, Music zu steuern, mit dem deutschen Satz „Diese App liest und setzt die Abspielposition in Musik und Spotify.“ Erscheint die Frage nie, ist das ein Fehler. Beim ersten Mal darf noch „In Musik oder Spotify läuft kein Titel“ stehen.
- [ ] Nach dem Erlauben springt die Stelle im Titel beim Gleiten mit, ein Balken zeigt sie, und der Zeiger ruckelt nicht.
- [ ] Der Balken folgt dem Finger ohne Stocken, auch bei einem gestreamten Titel. Music braucht für jede Stelle rund eine halbe Sekunde; die Musik springt deshalb in Schritten nach, landet aber nach dem Loslassen dort, wo der Balken steht.
- [ ] Zweimal kurz hintereinander gleiten: Das zweite Gleiten beginnt dort, wo das erste aufgehört hat, und springt nicht zurück.
- [ ] Ohne laufenden Player zeigt die Anzeige „In Musik oder Spotify läuft kein Titel“, und kein Player wird gestartet.
- [ ] Falls Spotify installiert ist: dasselbe mit Spotify. Weder das Lesen noch das Setzen ist mit Spotify je gelaufen.

## Berechtigung, Ruhezustand, Sperren, Benutzerwechsel

- [ ] Bei laufender App die Berechtigung „Bedienungshilfen“ entziehen. Maus und Tastatur bleiben ohne Hänger bedienbar, das Feld zeigt den Hinweis und „Berechtigung fehlt“. Wieder erteilen: Die Gesten gehen ohne Neustart.
- [ ] Mac zuklappen und wieder öffnen: Alle Gesten gehen weiter.
- [ ] Bildschirm sperren und entsperren: ebenso. Bleiben die Gesten aus, notieren, ob erneutes Sperren und Entsperren oder erst ein Neustart der App hilft.
- [ ] Zu einem anderen Benutzer wechseln und zurück: ebenso. Beim anderen Benutzer tut die App nichts.
- [ ] Beim Gleiten den Mac zuklappen: Nach dem Aufwachen sind Zeiger, Scrollen und ⌘ normal.
- [ ] ⌘-Feld „Play/Pause“ oben: Im Terminal `sleep 5; pmset sleepnow` starten und den Finger auf diesem Feld liegen lassen. Den Mac wecken (und falls nötig entsperren), ohne den Finger zu heben, dann ⌘ halten und abheben. Es soll nichts ausgelöst werden. Geschieht doch etwas, notieren: Ein liegender Finger kann nach dem Neustart des Trackpads wie frisch aufgesetzt wirken.
- [ ] Falls ein Magic Trackpad da ist: anschließen, damit alles wie oben geht (auch Haptik), dann trennen; das eingebaute geht weiter. Kein Absturz, auch nicht beim Trennen während des Gleitens.
- [ ] Mit zwei Trackpads auf beiden gleichzeitig Finger auflegen: Nur eines zählt, die Finger vermischen sich nicht.
- [ ] Magic Trackpad aus- und innerhalb von fünf Sekunden wieder einschalten: Es funktioniert weiter. Bleibt es stumm, bis die App neu startet, notieren.

## Touch-Inspektor und Aufnahme

- [ ] Im Feld über „…“ → „Touch-Inspektor …“ oder in den Einstellungen unter „Touch-Inspektor“ auf „Öffnen …“: Das Fenster des Inspektors kommt nach vorn. „Im Finder zeigen“ ist erst wählbar, wenn es eine Aufnahme gibt, und öffnet dann den Ordner.
- [ ] **(Feld)** Dabei schließt sich das Feld.
- [ ] Die Finger erscheinen an der richtigen Stelle (oben ist oben), folgen ohne Ruckeln und verschwinden beim Abheben. Auch mehrere Finger.
- [ ] „Gehaltene Sondertasten“, „Feld unter dem Finger“, „Erkennung“ („Nicht bereit“, „Bereit“, „Geste läuft“) und „Letzte Ereignisse“ passen zu dem, was man tut.
- [ ] „Aufnehmen“, ein paar Gesten, „Stopp“: Zeit und „Eingaben“ zählen mit, danach stehen „Wird gespeichert …“ (kurz) und der Dateiname da. „Im Finder zeigen“ zeigt die Datei.
- [ ] Während der Aufnahme etwas tippen und dann die Datei ansehen: Es stehen keine Tasten oder Zeichen darin, nur dass bei gehaltener Sondertaste eine Taste gedrückt wurde. Tippen ohne Sondertaste kommt gar nicht vor.
- [ ] Eine Aufnahme laufen lassen und das Fenster schließen; eine zweite laufen lassen und die App beenden. Beide Dateien liegen unter `~/Library/Application Support/Padglide/Recordings`.
- [ ] Eine Aufnahme zehn Minuten laufen lassen: Sie endet von selbst, „Nach zehn Minuten beendet und gespeichert.“
- [ ] Testordner: vor der ersten Aufnahme `touch /tmp/padglide-test/Recordings`, dann aufnehmen und stoppen. Es erscheint „Die Aufnahme ließ sich nicht speichern.“ (danach die Datei löschen).
- [ ] Ohne Berechtigung zeigt der Inspektor die Finger und darunter den Satz, dass ohne „Bedienungshilfen“ keine gehaltenen Tasten zu sehen sind.

## Menüleiste und Fenster

- [ ] **Symbol sichtbar:** In der Menüleiste Platz schaffen (andere Symbole entfernen) und die App starten. Das Symbol erscheint, und es öffnet sich **kein** Fenster. Erscheint trotz sichtbarem Symbol ein Fenster, ist das ein Fehler.
- [ ] **Anmeldung:** Mit „Bei der Anmeldung starten“ neu anmelden, auch mit automatisch ausgeblendeter Menüleiste, und die App bei einer App im Vollbild starten. Es soll sich kein Fenster öffnen, solange das Symbol Platz hat.
- [ ] **(Fenster) Menüleiste voll:** Die Menüleiste wieder füllen und die App neu starten (danach wieder Platz schaffen). Beim Start erscheint das Fenster mit demselben Inhalt wie das Feld. Esc schließt das Fenster nicht, der rote Knopf schon.
- [ ] **Erneut öffnen:** Bei laufender App die App noch einmal öffnen (`open` wie oben). Das Fenster kommt, in der Mitte des Bildschirms.
- [ ] **Keine zweite Kopie:** Während die App läuft, `open -n .build/xcode/Build/Products/Debug/Padglide.app` ausführen. Es erscheint kein zweites Symbol, eine Fehlermeldung von `open` ist in Ordnung. Dasselbe mit einer Kopie der App in einem anderen Ordner; notieren, ob auch die abgewiesen wird.
- [ ] In den Einstellungen „Zurücksetzen …“ anklicken, das Fenster mit dem roten Knopf schließen und wieder öffnen: Die Frage steht nicht mehr da.
- [ ] **Fokus nach dem Schließen:** Aus einer anderen App heraus das Fenster öffnen und schließen, ebenso den Touch-Inspektor. Ist kein anderes Fenster der App offen, hat danach die vorige App den Fokus, Tastatureingaben landen dort ohne Klick. Danach erscheinen die Anzeige beim Regeln und das Feld wie gewohnt.
- [ ] **Anzeige überall:** Lautstärke regeln über einer App im Vollbild, auf einem anderen Schreibtisch und auf einem zweiten Bildschirm. Die Anzeige erscheint oben rechts auf dem Bildschirm mit dem Zeiger, nimmt weder Fokus noch Klicks und blendet nach gut einer Sekunde aus.

## Meldungen und Sprache

- [ ] Testordner: App beenden, `echo kaputt > /tmp/padglide-test/config.json`, starten. Oben steht „Die Konfigurationsdatei war nicht verwendbar. …“, die alte Datei liegt als `config.corrupt-….json` daneben, das ✕ entfernt den Hinweis.
- [ ] Testordner: App beenden, in `config.json` bei einem Feld `"id" : "volume"` durch `"id" : "gibtsnicht"` ersetzen, starten. Oben steht, dass ein Feld weggelassen wurde. Erst nach der nächsten Änderung (oder dem ✕) liegt die alte Datei als `config.corrupt-….json` daneben.
- [ ] Testordner: bei laufender App `chmod 500 /tmp/padglide-test`, dann einen Schalter ändern. „Die Konfiguration ließ sich nicht speichern. …“ erscheint. Danach `chmod 700 /tmp/padglide-test`.
- [ ] Auf Deutsch einmal ansehen: die Meldungen oben, die Frage beim Löschen einer Belegung, die Zustände der Aufnahme, die Datei- und Berechtigungsdialoge und die Tooltips (Maus ruhen lassen). Nichts abgeschnitten, nichts englisch.
- [ ] Dasselbe auf Englisch: App beenden und mit `open --env PADGLIDE_SUPPORT_DIR=/tmp/padglide-test .build/xcode/Build/Products/Debug/Padglide.app --args -AppleLanguages "(en)"` starten. Für die Meldung zur Konfigurationsdatei die App vorher beenden, die Datei wie im ersten Punkt kaputt machen und dann gleich mit diesem englischen Befehl starten; die Meldung zum Speichern danach bei laufender App herbeiführen. Nichts abgeschnitten, nichts deutsch (Dialoge des Systems ausgenommen).

## Vorrunde noch einmal

Die sieben Punkte aus `docs/spikes.md`, jetzt mit der fertigen App. Die Ergebnisse von damals gelten als vorläufig.

- [ ] **1 Fingerdaten:** Der Touch-Inspektor zeigt Finger an, ein Finger in der rechten oberen Ecke erscheint rechts oben.
- [ ] **2 Mauszeiger anhalten:** Beim Gleiten steht der Zeiger ganz still, ohne Zittern und ohne Sprung beim Loslassen.
- [ ] **3 Künstliche Tastendrücke:** Bei gehaltenem ⌘ wirken „Nächster Tab“ (⌃⇥, nicht ⌘⌃⇥) und „Schreibtische wechseln“; ⌘ gilt danach weiter als gehalten.
- [ ] **4 Helligkeit:** Display und Tastaturbeleuchtung lassen sich regeln.
- [ ] **5 Mission Control, Programmfenster, Schreibtisch:** Alle drei gehen auf und wieder zu.
- [ ] **6 Haptik:** Das Ticken ist spürbar, während eine andere App im Vordergrund ist.
- [ ] **7 Systemgesten:** Bei gehaltenem ⌘ mit zwei Fingern vom rechten Rand: Die Mitteilungszentrale öffnet sich wie ohne die App. Beim Gleiten mit einem Finger öffnet sich nichts und zoomt nichts.
