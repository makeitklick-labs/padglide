# Padglide – Design

Stand: 24.12.2026 · Status: freigegeben am 24.12.2026 mit zwei Änderungen (Name Padglide, Bedienung als Feld unter dem Menüleisten-Symbol)
Der erste Arbeitstitel war „Glide" (siehe Abschnitt Name).

## Worum es geht

Eine macOS-App für die Menüleiste. Hält man eine Sondertaste (z. B. ⌘) und wischt auf dem Trackpad, löst das eine Aktion aus: ⌘ halten und am rechten Rand hoch- und runterwischen regelt die Lautstärke. Welche Taste, welcher Bereich des Trackpads und welche Geste was auslöst, stellt man in einem Feld ein, das unter dem Symbol in der Menüleiste aufklappt.

Die App entsteht zuerst in einem privaten Repo und soll später als Open-Source-Tool in der GitHub-Org `makeitklick-labs` veröffentlicht werden.

Der Funktionsumfang orientiert sich an der Aktionsliste aus den drei Screenshots (Trackpad-App von ZincWolf). Übernommen wird der Umfang, nicht Aussehen, Texte oder Symbole.

## Ziele

- Sondertaste halten und am Rand des Trackpads tippen oder gleiten löst eine frei zugeordnete Aktion aus.
- Belegen heißt: sagen, welche Funktion an welchen Rand soll. Die Felder teilen sich den Rand von selbst.
- Alle Aktionen aus den Screenshots sind zuordenbar (Katalog unten).
- Konfiguration im Feld unter dem Menüleisten-Symbol, ohne Datei von Hand zu bearbeiten.
- Sichtbare und spürbare Rückmeldung: Anzeige auf dem Bildschirm, Haptik im Trackpad.
- Oberfläche auf Deutsch und Englisch.
- Das Repo ist so aufgebaut, dass es ohne Umbau veröffentlicht werden kann.

## Nicht in Version 1

- Gesten ohne Sondertaste. Jede Belegung braucht mindestens eine.
- Gesten in der Mitte des Trackpads. Mission Control und die anderen Gesten von macOS bleiben, wie sie sind.
- Gesten mit zwei oder mehr Fingern und Wischgesten. Es gibt nur Tippen und Gleiten mit einem Finger am Rand.
- Helligkeit externer Monitore (DDC).
- Magic Mouse, Maus-Gesten.
- Unterschiedliche Belegungen je App.
- Mac App Store. Die App braucht Zugriff, den die Sandbox nicht erlaubt.
- Automatische Updates (Sparkle). Kommt mit der Veröffentlichung.

## Was nicht passieren darf

- Die App löst etwas aus, während man das Trackpad normal benutzt. Ohne gehaltene Sondertaste greift sie nie ein, und bei gedrückter Maustaste (Klicken, Ziehen) auch nicht.
- Der Mauszeiger oder das Scrollen bleibt hängen. Fällt die App aus oder wird sie beendet, verhält sich das Trackpad sofort wieder normal.
- Die App sendet Daten ins Netz. Kein Tracking, keine Fehlerberichte, kein Sentry.

## Name

Geprüft am 24.12.2026 über GitHub, Homebrew und Websuche:

| Fund | Was es ist | Warum es stört |
|---|---|---|
| `Vatsal057/Glide` | MIT, Swift, „Advanced trackpad gestures for macOS", 59 Sterne, letzter Push 11.12.2026 | gleicher Name, gleiche Kategorie, gleiche Plattform |
| `glide-wm/glide` | Tiling-Window-Manager für macOS, 721 Sterne | belegt `brew install --cask glide` und glidewm.org |
| Glide Browser | Firefox-basierter Browser | belegt `glide-browser` bei Homebrew |
| Glide (glideapps.com) | No-Code-App-Baukasten, Firma | bekannte Softwaremarke; Markenregister nicht geprüft |
| `bumptech/glide`, `cocoatoucher/Glide` | Android-Bildbibliothek, Swift-Spiele-Engine | weitere Treffer bei jeder Suche |

Einschätzung, keine Rechtsberatung: Als Arbeitstitel im privaten Repo ist „Glide" unproblematisch. Für die Veröffentlichung rate ich ab. Es gibt bereits ein offenes Trackpad-Gesten-Tool für den Mac mit genau diesem Namen, der Homebrew-Name ist vergeben, und die App wäre unter dem Namen nicht auffindbar.

Entschieden am 24.12.2026: Die App heißt **Padglide**. Beim Kurzcheck war der Name bei Homebrew frei, auf GitHub gab es nur `Yucobay/PadGlide` (Windows-Tool, Maus per Gamepad, 1 Stern). Markenregister nicht geprüft.

Der Name steht im Code trotzdem an genau einer Stelle (`PRODUCT_NAME` und Bundle-ID in `project.yml`, ein `AppInfo.name` im Code).

## Was es schon gibt

Offene Tools mit Überschneidung: `Vatsal057/Glide` (Mehrfinger-Gesten, keine Sondertasten-Regler), `forkiron/EdgePad` und `0x1p0/kinara` (Ränder für Lautstärke und Helligkeit, ohne Sondertaste, wenige Aktionen). Kommerziell: Slidr, EdgeBar, MacFader, Brink, TrackEdge, die ZincWolf-App.

Die Kombination aus Sondertaste als Auslöser, frei belegbaren Bereichen und dem vollen Aktionskatalog gibt es als offenes Tool nicht. Die drei offenen Projekte nutzen dieselbe Technik für die Fingerpositionen wie hier vorgesehen (MIT-lizenziert, als Referenz lesbar).

## Wege, es zu bauen

**A · Rohdaten des Trackpads lesen (gewählt).** Das private Apple-Framework `MultitouchSupport` liefert für jeden Finger Position und Zustand. Damit kennt die App den Bereich („rechter Rand"), die Fingerzahl und auch Ein-Finger-Bewegungen. So arbeiten BetterTouchTool und die drei offenen Projekte oben. Preis: private Schnittstelle, kein App Store, kann mit einem macOS-Update brechen.

**B · Nur Scroll-Ereignisse abfangen.** Öffentliche Schnittstelle (`CGEventTap`). Die App sähe nur Zwei-Finger-Scrollen bei gehaltener Taste, ohne Position. „Rechts am Trackpad" ginge nicht, je Tastenkombination gäbe es höchstens einen Regler pro Richtung. Verworfen, weil es den Kern der Idee nicht abbildet.

**C · Eigener Treiber (DriverKit/HID).** Voller Zugriff, aber Entitlement von Apple nötig, Wochen Aufwand. Verworfen.

Gewählt ist A. Die Eingabe sitzt hinter einem Protokoll (`TouchSource`). Sollte `MultitouchSupport` auf macOS 27 nicht funktionieren (Vorversuch 1), wird B als Ersatz hinter demselben Protokoll gebaut, mit dem Bereich „überall" als einzigem Bereich.

## Begriffe

- **Belegung**: was das Trackpad tut, solange eine bestimmte Kombination von Sondertasten gehalten wird. Sie besteht aus den Feldern an den vier Rändern.
- **Feld**: ein Stück eines Rands mit genau einer Funktion.
- **Regler**: Funktion, die mit der Fingerbewegung mitläuft (Lautstärke). Ihr Feld ist ein Schieber, bedient durch Gleiten.
- **Taste**: Funktion, die einmal passiert (Play/Pause). Ihr Feld wird angetippt.

## Belegung und Felder

| Teil | Werte |
|---|---|
| Sondertasten | ⌘ ⌥ ⌃ ⇧, mindestens eine, beliebig kombiniert. Verglichen wird exakt: ⌘ und ⌘⇧ sind verschiedene Belegungen. fn/Globus ist nicht dabei: Loslassen löst die Globus-Aktion von macOS aus. |
| Ränder | oben und unten je bis zu 6 Felder nebeneinander, links und rechts je bis zu 2 übereinander |
| Feld | eine Funktion aus dem Katalog; bei Reglern dazu Empfindlichkeit und „Richtung umkehren" |

Es gibt keine Einstellung für die Zahl der Felder. Ein Rand hat so viele Felder, wie Funktionen auf ihm liegen, und teilt sich gleichmäßig unter ihnen auf. Ein Rand ohne Funktion ist kein Bereich: Dort verhält sich das Trackpad normal.

Die Art der Bedienung folgt aus der Funktion, man wählt sie nicht: Tasten werden angetippt, Regler durch Gleiten entlang des Rands bedient (oben und unten waagerecht, links und rechts senkrecht). Jede Funktion des Katalogs kann an jedem Rand liegen.

Beim ersten Start gibt es eine Belegung für ⌘. Weitere Belegungen für andere Kombinationen lassen sich anlegen; jede Kombination gibt es höchstens einmal.

Regeln:

- Ränder sind Streifen mit einstellbarer Breite (Standard 18 % der Trackpad-Höhe bzw. -Breite, einstellbar 10 bis 30 %). Oberer und unterer Rand reichen über die ganze Breite, linker und rechter liegen dazwischen. Hat der obere bzw. untere Rand keine Felder, reichen linker und rechter Rand bis in die Ecke. Eine Gleitbewegung entlang des Seitenrands, die in einer Ecke des oberen oder unteren Rands beginnt, gilt dem Regler daneben: dem ersten Feld des Seitenrands an einer oberen Ecke, dem letzten an einer unteren. Tippen in der Ecke gilt weiter dem Feld oben bzw. unten. (Ergänzt am 25.12.2026 nach dem ersten Test von Hand.)
- Das Feld steht mit dem Aufsetzen des Fingers fest. Oben und unten zählen die Felder von links, links und rechts von oben.
- Es zählt genau ein Finger. Setzt ein zweiter auf, bevor etwas erkannt ist, passiert nichts (Scrollen bei gehaltenem ⌘ bleibt, wie es ist). Setzt er während des Gleitens auf, endet die Geste.
- Eine Geste beginnt, wenn die Sondertasten zu einer Belegung passen und ein Finger in einem Feld aufsetzt oder schon aufliegt. Sie endet, wenn der Finger abhebt oder die Tasten losgelassen werden.
- Wird bei gehaltener Sondertaste eine andere Taste gedrückt (⌘C, ⌘⇥), ist die Erkennung gesperrt, bis alle Sondertasten losgelassen sind.
- Ein physischer Klick (Trackpad drücken) löst nie etwas aus. Er bricht eine laufende Geste ab und geht normal durch; bei gedrückter Maustaste wird nichts erkannt. So bleibt ⌘-Klick mit dem Daumen am unteren Rand, was er ist.
- Gleiten auf einem Tasten-Feld und Tippen auf einem Regler-Feld tun nichts.
- Während des Gleitens stehen Mauszeiger und Scrollen still. Die kleine Bewegung bis zur Erkennung wird zurückgesetzt. Ein Regler läuft weiter, auch wenn der Finger sein Feld verlässt.
- Löst Tippen eine Funktion aus, wird der Klick verschluckt, den macOS bei eingeschaltetem „Klick durch Tippen" direkt danach erzeugt (Fenster 350 ms).

Schwellen (Startwerte, alle als Konstanten an einer Stelle, Feinabstimmung nach dem ersten Test mit echten Fingern):

- Tippen: Aufsetzen bis Abheben unter 300 ms, Bewegung unter 3 % der Randlänge.
- Gleiten erkannt ab 3 % Bewegung entlang des Rands; die Bewegung entlang des Rands muss die quer dazu überwiegen.
- Stufenlose Regler: die ganze Länge des Rands entspricht dem ganzen Wertebereich, mal Empfindlichkeit (0,25 bis 4, Standard 1).
- Gestufte Regler: ein Schritt je 8 % Weg, mal Empfindlichkeit.

## Aktionskatalog

Der Katalog hier ist die vollständige Liste, übertragen aus den Screenshots. Technischer Weg je Aktion. „Tastenkürzel" heißt: ein künstlicher Tastendruck über `CGEvent`.

**Musik und Ton**
| Aktion | Weg |
|---|---|
| Play/Pause, Nächster Titel, Vorheriger Titel | Medientasten als System-Ereignis |
| Stummschalten | CoreAudio, `kAudioDevicePropertyMute` am Standard-Ausgabegerät |

**Bildschirm**
| Aktion | Weg |
|---|---|
| Ruhezustand für Display | `pmset displaysleepnow` |
| Bildschirm sperren | Tastenkürzel ⌃⌘Q |
| Bildschirmfotos | Tastenkürzel, wählbar ⇧⌘3, ⇧⌘4, ⇧⌘5 (Standard ⇧⌘5) |

**Dein Mac**
| Aktion | Weg |
|---|---|
| Mission Control | Mission Control.app öffnen |
| Programmfenster, Schreibtisch einblenden | `CoreDockSendNotification` (siehe Ergebnis der Vorrunde) |
| Spotlight | hinterlegtes Tastenkürzel, Standard ⌘Leertaste |

**Bearbeiten**
Kopieren ⌘C, Einsetzen ⌘V, Ausschneiden ⌘X, Widerrufen ⌘Z, Wiederholen ⇧⌘Z, Alles auswählen ⌘A.

**Tabs und Fenster**
Neuer Tab ⌘T, Tab schließen ⌘W, Nächster Tab ⌃⇥, Zurück ⌘[, Vorwärts ⌘], Neu laden ⌘R, Minimieren ⌘M, Vollbildmodus ⌃⌘F. „Zur letzten App wechseln" aktiviert die zuvor aktive App über `NSWorkspace` (die App merkt sich die Reihenfolge der Aktivierungen).

**Etwas öffnen**
Eine App, eine Datei, ein Ordner, ein Link. Alles über `NSWorkspace`, Auswahl im Feld über Dateidialog bzw. Textfeld.

**Alles andere**
| Aktion | Weg |
|---|---|
| Beliebiges Tastenkürzel | Aufnahmefeld beim Anlegen des Felds, Ausführung als Tastenkürzel |
| Text, der getippt wird | `CGEvent` mit Unicode-Zeichen, in Stücken |
| Kurzbefehl aus „Kurzbefehle" | `/usr/bin/shortcuts list` für die Auswahl, `shortcuts run` zum Ausführen |

**Auf einem Regler**
| Aktion | Art | Weg |
|---|---|---|
| Lautstärke | stufenlos | CoreAudio, Hauptlautstärke des Standard-Ausgabegeräts |
| Helligkeit | stufenlos | privates `DisplayServices`, eingebautes Display. Ersatz: Helligkeitstasten in Schritten |
| Tastaturhelligkeit | stufenlos | privater `KeyboardBrightnessClient`. Ersatz: Beleuchtungstasten in Schritten |
| Scrollen | stufenlos | künstliche Scroll-Ereignisse |
| Deine Stelle im Titel | stufenlos | AppleScript an Music und Spotify (`player position`). Gelesen wird einmal je Gleiten. Gesetzt wird mit einem Apple Event abseits des Hauptthreads, und es wartet immer nur die neueste Stelle: Music braucht je Stelle rund 550 ms (gemessen am 25.12.2026, gestreamter Titel). Andere Player nicht. Grund: Apples MediaRemote ist seit macOS 15.4 für fremde Apps gesperrt |
| Zoomen | gestuft | ⌘+ und ⌘- |
| Apps wechseln | gestuft | ⌘ halten, je Schritt ⇥ bzw. ⇧⇥, ⌘ loslassen am Ende der Geste |
| Tabs wechseln | gestuft | ⌃⇥ und ⌃⇧⇥ |
| Schreibtische wechseln | gestuft | hinterlegte Tastenkürzel, Standard ⌃← und ⌃→ |
| Widerrufen & Wiederholen | gestuft | ⌘Z und ⇧⌘Z |
| Zwei eigene Aktionen | gestuft | je Richtung eine beliebige Tasten-Funktion, pro Schritt einmal |

Künstliche Tastendrücke tragen genau die Sondertasten der Aktion, nicht die gerade gehaltenen des Auslösers. Sonst würde aus „Nächster Tab" bei gehaltenem ⌘ ein ⌘⌃⇥ (Vorversuch 3). Pfeiltasten brauchen zusätzlich die Kennzeichen für fn und Ziffernblock und müssen auf HID-Ebene gesendet werden, sonst greifen System-Kürzel wie ⌃← nicht.

Wirkt bei Helligkeit oder Tastaturhelligkeit weder der direkte Weg noch der Ersatz, erscheint die Aktion auf diesem Gerät nicht in der Auswahl.

Kann eine Aktion gerade nicht wirken (Ausgabegerät ohne Lautstärkeregler, kein eingebautes Display, kein Player läuft), zeigt die Anzeige das kurz an. Es passiert sonst nichts.

## Oberfläche

Die ganze Bedienung sitzt in einem Feld, das unter dem Symbol in der Menüleiste aufklappt (oben rechts). Ein eigenes Einstellungsfenster gibt es nicht. Vorlage zum Durchklicken: `docs/mockups/popover.html`.

**Symbol in der Menüleiste:** bei pausierter App ausgegraut. Ein Klick öffnet das Feld, ein Klick daneben schließt es. Solange ein Dateidialog oder die Aufnahme eines Tastenkürzels läuft, bleibt es offen.

**Das aufklappende Feld**, etwa 400 Punkte breit:

```
┌────────────────────────────────────────┐
│ Padglide                         (an)  │
│ [   Gesten   ][   Allgemein   ]        │
│ Beim Halten von [⌘] +                  │
│ ┌────────────────────────────────────┐ │
│ │ [ ⏮ ][ ⏯ ][ ⏭ ]                [+] │ │
│ │ ┌──┐                          ┌──┐ │ │
│ │ │☀ │   ⌘ halten, dann am      │🔊│ │ │
│ │ │▓▓│   Rand tippen oder       │▓▓│ │ │
│ │ └──┘   gleiten.               └──┘ │ │
│ │ [+]                           [+]  │ │
│ │ [               +                ] │ │
│ └────────────────────────────────────┘ │
│ Lautstärke                     ‹  ›    │
│ Rechter Rand · Feld 1 von 1 · gleiten  │
│ Empfindlichkeit        ───●─────       │
│ Richtung umkehren               ( )    │
│ Andere Funktion …           Entfernen  │
│ Version 0.1          Padglide beenden  │
└────────────────────────────────────────┘
```

- **Kopf:** Name, Zustand, Schalter für an/aus. Fehlt die Berechtigung „Bedienungshilfen", steht darunter ein Hinweis mit Knopf zu den Systemeinstellungen.
- **„Beim Halten von":** die Belegungen als Tastenkappen. Ein Klick wechselt die Belegung, „+" legt eine neue an, ein Klick auf die gewählte ändert ihre Sondertasten oder löscht sie.
- **Abbild des Trackpads:** An jedem Rand liegen seine Felder als Kacheln, dahinter ein „+", solange noch Platz ist. Tasten sehen wie Tasten aus (Symbol, bei genug Platz mit Name), Regler wie Schieber. Die Mitte ist leer und sagt, was zu tun ist.
- **Hinzufügen:** Klick auf „+" öffnet im selben Feld die Liste der Funktionen mit Suchfeld, gegliedert nach den Gruppen des Katalogs, je mit dem Vermerk „tippen" oder „gleiten". Ein Klick auf eine Funktion legt das Feld an. Funktionen mit Angaben (App, Datei, Ordner, Link, Tastenkürzel, Text, Kurzbefehl, zwei eigene Aktionen) fragen diese direkt danach ab.
- **Bewegung:** Ein neues Feld wächst aus dem „+" heraus, die Nachbarn rücken mit einer federnden Bewegung zusammen. Beim Entfernen schrumpft das Feld, die Nachbarn füllen die Lücke. Felder lassen sich mit der Maus an eine andere Stelle oder an einen anderen Rand ziehen; die übrigen weichen aus. Ist ein Rand voll, nimmt er kein weiteres Feld an.
- **Feld gewählt:** Unter dem Abbild stehen Name, Ort, bei Reglern Empfindlichkeit und „Richtung umkehren", dazu „Andere Funktion …" und „Entfernen".
- **Reiter „Allgemein":** Bei Anmeldung starten, Anzeige an/aus, Haptik an/aus, Randbreite, Belegung exportieren und importieren, auf Standard zurücksetzen, Stand der Berechtigung, Touch-Inspektor öffnen, Version, Lizenz und Link zum Repo.
- **Fuß:** Version, „Padglide beenden".

**Erster Start:** Das Feld klappt von selbst auf und erklärt, wofür die Bedienungshilfen-Berechtigung gebraucht wird, mit Knopf dorthin. Danach gibt es eine Belegung für ⌘: oben Vorheriger Titel, Play/Pause, Nächster Titel; links Helligkeit; rechts Lautstärke; unten leer.

**Anzeige (HUD):** kleines schwebendes Feld unten in der Bildschirmmitte, das den Fokus nicht nimmt. Bei Reglern Symbol und Balken, bei Tasten-Funktionen Symbol und Name für einen Moment.

**Haptik:** über `MTActuator`; ein Tick je Schritt bei gestuften Reglern, an den Enden stufenloser Regler und beim Auslösen einer Tasten-Funktion.

**Touch-Inspektor:** das einzige eigene Fenster. Es zeigt die Finger live auf dem Trackpad-Abbild zeigt, dazu den erkannten Bereich und den Zustand der Erkennung. Er kann Gesten aufnehmen und als Datei speichern. Aufnahmen dienen als Testdaten und zum Abstimmen der Schwellen.

Das Aussehen ist nicht abgestimmt. Die Umsetzung hält sich an die Systemoptik von macOS (SwiftUI-Standardbausteine, SF Symbols, hell und dunkel).

### Nachtrag vom 25.12.2026: neue Oberfläche

José hat am 25.12.2026 aus drei Wegen in einem HTML-Entwurf „C“ gewählt: die ganze neue Oberfläche, nur noch für macOS 26 und neuer. Ein Icon hat er nicht genannt; umgesetzt ist Icon A („Kante“). Dieser Nachtrag ersetzt, was oben anders steht.

**Die drei Wege:** A hätte nur das Feld aufgeräumt und macOS 14 behalten. B hätte Einstellungsfenster und Begrüßung dazugenommen und Glas nur dort gezeigt, wo das System es hat. C verlangt macOS 26 und nutzt dessen Glas überall, ohne zweite Optik für ältere Systeme. Der Preis von C: Die App startet auf macOS 14 und 15 nicht mehr.

**Regel für das Aussehen:** Glas kommt von den Behältern (Feld, Fenster, Seitenleiste, Anzeige). Der Inhalt nutzt Systembausteine und halbtransparente Flächen in der Textfarbe. Ein Zeichen trägt die App: die Hand, die gleitet. In der Menüleiste und in den Fenstern ist es Apples Symbol `hand.draw`. Im App-Icon und im Logo der README ist es eine eigene Zeichnung, weil Apple seine Symbole dort nicht erlaubt: derselbe Umriss einer nach links geneigten Hand mit gestrecktem Finger und einem Bogen links daneben, im App-Icon blau. `docs/assets/readme/make-pictures.py` schreibt beide aus denselben Linien. Das Abbild des Trackpads zeigt die Platte mit ihren Rändern. Im Feld steht alles mittig.

- **Feld:** 360 Punkte breit, ohne Reiter. Oben die Hand, darunter die Belegungen als Kapseln, das Abbild des Trackpads, das gewählte Feld, unten zwei runde Knöpfe: Zahnrad (Einstellungen) und „…“ (Gesten pausieren, Touch-Inspektor, Begrüßung, Beenden). Einen Text für den Normalzustand gibt es nicht; nur wenn etwas nicht geht oder die Gesten pausiert sind, steht ein Hinweis im Feld. Der Schalter für an und aus liegt im Menü „…“ und in den Einstellungen unter „Allgemein“. So von José am 25.12.2026 am laufenden Programm verlangt: Hand statt eigenem Symbol, kein „Gesten sind an“, kein Schalter im Kopf, alles mittig.
- **Abbild des Trackpads:** Regler sehen aus wie im Kontrollzentrum (Rille mit weißer Füllung, Symbol auf der Füllung), Tasten wie Tasten, „+“ als leiser runder Knopf. Die Felder füllen ihren Rand ganz und machen dem „+“ nur dort Platz, wo der Zeiger steht: an dem Ende des Rands, dem er näher ist. Das neue Feld landet an diesem Ende (eine Belegung ohne Felder zeigt an jedem Rand ein „+“). Die Funktionsliste nimmt genau den Platz der Felder ein, damit das Feld beim Wechsel seine Größe behält. Solange die Sondertasten der gezeigten Belegung gehalten sind, zeigt das Abbild die Finger als Punkte, das berührte Feld mit Rahmen und in der Mitte, was die Funktion meldet.
- **Einstellungsfenster** statt Reiter „Allgemein“: Allgemein (Anmeldung, Randbreite, Anzeige, Haptik), Belegung (Export, Import, Zurücksetzen), Berechtigungen, Touch-Inspektor, Info. ⌘, öffnet es.
- **Erster Start:** ein Fenster mit drei Schritten (was die App tut, die Berechtigung, einmal ausprobieren) statt des aufklappenden Felds. Die Knöpfe liegen in jedem Schritt an derselben Stelle, in einer eigenen Zeile über den Punkten.
- **Anzeige:** eine Glaskapsel oben rechts unter der Menüleiste, wo macOS seit Version 26 Lautstärke und Helligkeit zeigt.
- **Bewegung in Begrüßung und Einstellungen:** Was neu erscheint, kommt in Teilen herein (Symbol mit Federn, Text von unten), nachdem das Alte gegangen ist. In der Seitenleiste gleitet die Markierung. Mit „Bewegung reduzieren“ entfällt das alles.
- **Funktionsliste:** jede Gruppe hat eine Farbe, jede Funktion ihr Symbol auf einer Kachel in dieser Farbe.
- **Mindestens macOS 26** für die App. Das Paket `PadglideKit` bleibt bei macOS 14, weil es nichts aus dem neueren System braucht.

Nicht am laufenden Programm geprüft sind das Glas, die Farbe der Schalter und das Live-Bild. `docs/manual-test.md` führt sie unter „Aussehen und Live-Bild“ und „Begrüßung“.

## Aufbau

Swift 6, SwiftUI mit AppKit, wo SwiftUI nicht reicht (HUD-Panel, Ereignis-Abgriff). Mindestens macOS 14 (seit dem 25.12.2026 für die App: macOS 26, siehe Nachtrag unter „Oberfläche“). Nicht in der Sandbox, Hardened Runtime an.

```
Padglide/
├── project.yml              XcodeGen-Beschreibung, daraus Padglide.xcodeproj (beides im Repo)
├── App/                     App-Ziel: Start, Menüleiste, Fenster, HUD, Assets, Texte (de/en)
├── Packages/PadglideKit/      Swift-Paket mit der gesamten Logik
│   ├── Sources/
│   │   ├── CMultitouch/     C-Deklarationen für MultitouchSupport
│   │   ├── PadglideCore/    Modelle, Konfiguration, Gestenerkennung (rein, ohne Systemzugriff)
│   │   ├── PadglideInput/   TouchSource, Sondertasten, Ereignis-Abgriff und -Unterdrückung
│   │   └── PadglideActions/ Aktionskatalog, Ausführung, Systemzugriffe hinter Protokollen
│   └── Tests/
├── docs/                    dieses Dokument, Vorversuche, Test-Checkliste
└── .github/workflows/       CI
```

Die Teile und ihre Aufgaben:

- **TouchSource** liefert Bilder der Fingerlage: Zeitstempel und je Finger Kennung, Position von 0 bis 1, Zustand. Startet nach Ruhezustand und beim An- und Abstecken eines Trackpads neu.
- **ModifierMonitor** kennt die gerade gehaltenen Sondertasten und den Zustand der Maustaste.
- **GestureEngine** ist ein Zustandsautomat ohne Systemzugriff. Hinein gehen Fingerbilder, Tastenstand und die Belegungen, heraus kommen Ereignisse: Geste begonnen, Regler bewegt um Δ, Tasten-Funktion ausgelöst, Geste beendet. Weil sie rein ist, lässt sie sich mit erzeugten und aufgenommenen Bildern vollständig testen.
- **EventSuppressor** hält Mauszeiger und Scrollen an, solange eine Geste läuft. Schaltet macOS den Abgriff ab (Timeout), schaltet er sich wieder ein. Beim Beenden der App wird alles freigegeben.
- **ActionRunner** führt Aktionen aus. Jeder Systemzugriff (Ton, Helligkeit, Tastendruck, Prozessstart, AppleScript) liegt hinter einem Protokoll mit einer Testattrappe.
- **ActionCatalog** beschreibt jede Aktion: Kennung, Gruppe, Art, Symbol, Titel, Parameter. Die Oberfläche baut die Auswahl daraus. Ein Test prüft, dass jede Aktion aus dem Katalog einen Ausführer hat.
- **ConfigStore** speichert die Belegungen als JSON unter `~/Library/Application Support/<Name>/config.json`, mit Versionsnummer für spätere Umstellungen. Eine unlesbare Datei wird beiseitegelegt und durch den Standard ersetzt, mit Hinweis im Menü.

Abweichungen vom Team-Standard „Stack Apple", jeweils mit Grund:

- Das Xcode-Projekt entsteht über XcodeGen statt von Hand in Xcode, damit die Sitzung ohne Handgriffe laufen kann. Es liegt trotzdem im Repo.
- Kein fastlane und kein TestFlight. Die App kann nicht in den App Store. Verteilung später als signiertes, notarisiertes DMG über GitHub Releases und einen eigenen Homebrew-Tap.
- Kein Sentry, siehe „Was nicht passieren darf".

## Berechtigungen

- **Bedienungshilfen:** nötig, um Ereignisse abzufangen und Tastendrücke zu senden. Ohne sie läuft nichts, die App sagt das deutlich.
- **Eingabeüberwachung:** nur falls Vorversuch 1 zeigt, dass macOS 27 sie für die Fingerdaten verlangt.
- **Automation (Music, Spotify):** nur für „Deine Stelle im Titel", macOS fragt beim ersten Gebrauch. Braucht das Entitlement `com.apple.security.automation.apple-events` und `NSAppleEventsUsageDescription` in der Info.plist, sonst scheitert es unter Hardened Runtime stumm.

Signiert wird beim Entwickeln mit der vorhandenen Apple-Development-Identität, nicht ad hoc. Sonst vergisst macOS die erteilte Berechtigung nach jedem Build. Team-ID und Identität stehen in einer lokalen, nicht eingecheckten `Local.xcconfig`.

## Vorversuche

Sieben Punkte sind unsicher. Das Ergebnis steht in `docs/spikes.md`.

1. Liefert `MultitouchSupport` auf macOS 27 Fingerbilder, und braucht es dafür eine Berechtigung? Wenn nein: Weg B. *(braucht einen Finger)*
2. Wie hält man den Mauszeiger an? Reihenfolge: `CGAssociateMouseAndMouseCursorPosition`, dann Zeiger je Bild zurücksetzen, zuletzt Bewegungsereignisse im Abgriff verwerfen (wirkt vermutlich nicht, der Zeiger bewegt sich unterhalb des Abgriffs). *(braucht einen Finger)*
3. Kommen künstliche Tastendrücke mit genau den gesetzten Sondertasten an, während eine andere physisch gehalten wird, auch ⌃← und ⌃→? Ersatz: gehaltene Taste kurz künstlich loslassen und danach wieder drücken. *(braucht eine gehaltene Taste)*
4. Funktionieren `DisplayServices` und `KeyboardBrightnessClient` auf diesem Gerät? Ersatz: die Tasten. *(geht ohne Mensch)*
5. Wie löst man Mission Control, Programmfenster und Schreibtisch aus? *(geht ohne Mensch, braucht Bedienungshilfen)*
6. Kommt Haptik an, wenn die App nicht im Vordergrund ist? Ersatz: keine Haptik, Schalter ausgeblendet. *(braucht einen Finger)*
7. Öffnet sich die Mitteilungszentrale, wenn man bei gehaltener Sondertaste mit zwei Fingern am rechten Rand ansetzt, und lassen sich Zoomen und Drehen im Abgriff verschlucken? *(braucht Finger)*

Stand 24.12.2026: Die App, in der die Sitzung läuft, hat weder Bedienungshilfen noch Eingabeüberwachung. Ohne die laufen 2, 3 und 5 gar nicht, und 1, 2, 3, 6 und 7 brauchen ohnehin einen Menschen am Gerät.

Entschieden am 24.12.2026: Es gibt eine Vorrunde am Gerät. Das Prüfprogramm liegt in `spikes/Vorrunde` (Start: `swift run --package-path spikes/Vorrunde Vorrunde docs/spikes.md`). Es fragt die sieben Punkte nacheinander ab und schreibt das Ergebnis nach `docs/spikes.md`. Die Sitzung baut dann nur die Wege, die dort als funktionierend stehen. Fehlt für einen Punkt ein Ergebnis, baut sie dessen Wege umschaltbar und wählt den oben zuerst genannten als Standard.

### Ergebnis der Vorrunde (24.12.2026, macOS 27.2.1, eingebautes Trackpad)

Vollständig in `docs/spikes.md`. Die Ergebnisse sind vorläufig: Nach deiner Rückmeldung hat in der Vorrunde nicht alles geklappt, welcher Punkt betroffen ist, ist offen. Jeder Punkt steht deshalb noch einmal auf der Checkliste für den Test von Hand, und die betroffenen Teile (Zeiger anhalten, Tastendruck, Haptik, Mission Control) liegen je hinter einem Protokoll, sodass ein anderer Weg nur eine Stelle ändert. Was vorläufig daraus folgt:

1. **Fingerdaten:** `MultitouchSupport` liefert sie, ohne jede Berechtigung. Weg A gilt, Weg B entfällt. Zustand 4 heißt „liegt auf" (3 aufsetzen, 5 abheben). Der Ursprung liegt unten links: rechte obere Ecke = (0,98 / 0,97). Sensorfläche 12480×7680.
2. **Mauszeiger:** Nur das laufende Zurücksetzen mit `CGWarpMouseCursorPosition` hält ihn an (höchstens 1 px). `CGAssociateMouseAndMouseCursorPosition` wirkt aus dem Hintergrund nicht. Das Verwerfen der Bewegungsereignisse hält den sichtbaren Zeiger nicht an.
3. **Tastendrücke:** Mit privatem Ereigniszustand und gesetzten Sondertasten kommen sie sauber an, auch bei gehaltenem ⌘. Künstliches Loslassen ist unnötig. Pfeiltasten brauchen die Kennzeichen fn und Ziffernblock, sonst wechselt der Schreibtisch nicht.
4. **Helligkeit:** `DisplayServices` und `KeyboardBrightnessClient` funktionieren. Die Ersatzwege über Tasten entfallen.
5. **Mission Control:** Mission Control.app öffnen. **Programmfenster:** `CoreDockSendNotification("com.apple.expose.front.awake")`. **Schreibtisch einblenden:** `CoreDockSendNotification("com.apple.showdesktop.awake")`. Die Aufrufe mit Argument 1 und 2 tun nichts.
6. **Haptik:** `NSHapticFeedbackManager` ist aus dem Hintergrund nicht spürbar. `MTActuator` (Kennung 3) funktioniert.
7. **Systemgesten:** Die Mitteilungszentrale öffnet sich trotz gehaltenem ⌘. Das spielt seit dem 25.12. keine Rolle mehr, weil es nur noch Ein-Finger-Gesten gibt. Der Abgriff sieht bei der Zoom-Geste Ereignisse vom Typ 29 und 31. Ob Verwerfen das Zoomen stoppt, ist nicht gemessen und steht auf der Checkliste für den Test von Hand.

Die App, in der die Sitzung läuft, braucht die Berechtigung „Bedienungshilfen" (Systemeinstellungen → Datenschutz & Sicherheit). Programme, die die Sitzung direkt startet, erben sie.

## Prüfen

- Tests mit Swift Testing im Paket, ausgeführt mit `swift test`. Schwerpunkt Gestenerkennung (alle Regeln aus „Auslöser" als Testfälle), Regler-Rechnung, Konfiguration lesen/schreiben/umstellen, Katalog vollständig, Aktionen gegen Attrappen.
- Tests, die echte Systemwerte ändern (Lautstärke setzen und zurücklesen), laufen nur mit gesetzter Umgebungsvariable und stellen den alten Wert wieder her.
- CI: `swift test` bei Pull Requests, App-Build nur auf `main`. macOS-Runner zählen bei privaten Repos zehnfach. Für reine Textänderungen (`docs/`, `*.md`) läuft nichts, ein neuerer Push bricht den Lauf davor ab, und kein Job läuft länger als 10 bzw. 15 Minuten.
- `docs/manual-test.md`: Checkliste für alles, was Finger braucht.

Grenze der unbeaufsichtigten Sitzung: Sie kann keinen Finger aufs Trackpad legen und sich keine Berechtigung selbst erteilen. Erkennung und Aktionen sind danach durch Tests abgedeckt, das Gefühl (Schwellen, Empfindlichkeit, Zeiger-Stillstand) ist erst nach einem Test von Hand bestätigt. Der Abschlussbericht trennt klar zwischen „durch Test belegt", „von der Sitzung am laufenden Programm gesehen" und „von Hand zu prüfen".

## Reihenfolge

1. Repo und Gerüst: privates Repo in der Org, XcodeGen, Paket, CI, README-Rumpf, Lizenz.
2. Vorversuche 1 bis 6, Ergebnisse festhalten, Ersatzwege wählen.
3. Kern: Modelle, Konfiguration, Gestenerkennung, testgetrieben.
4. Eingabe: TouchSource, ModifierMonitor, EventSuppressor.
5. Aktionen: Systemzugriffe, dann der ganze Katalog.
6. App-Hülle: Menüleiste, erster Start, Berechtigungen, HUD, Haptik.
7. Feld unter dem Menüleisten-Symbol nach `docs/mockups/popover.html`.
8. Touch-Inspektor mit Aufnahme, Texte deutsch und englisch.
9. Rest: Start bei Anmeldung, Neustart nach Ruhezustand, Export/Import.
10. README (englisch), Checkliste, Abschlussprüfung, Abschlussbericht.

## Entscheidungen, die ich getroffen habe

Nicht mit dir abgestimmt, bitte beim Lesen prüfen:

- Sondertaste ist Pflicht, fn ist kein Auslöser.
- Mehrere Belegungen für verschiedene Sondertasten-Kombinationen bleiben möglich; beim Start gibt es nur die für ⌘.
- „Klicks" habe ich als Tippen verstanden. Ein physischer Klick löst nichts aus, damit ⌘-Klick nicht versehentlich eine Funktion trifft.
- Die Art der Bedienung (tippen oder gleiten) ergibt sich aus der Funktion und wird nicht gewählt.
- Jede Funktion darf an jeden Rand, auch ein Regler in ein Sechstel des oberen Rands.
- Felder lassen sich nicht einzeln abschalten, nur entfernen.
- Eine andere gedrückte Taste sperrt die Erkennung bis zum Loslassen der Sondertasten.
- XcodeGen wird per `brew install xcodegen` installiert.
- Standard beim ersten Start nach deinem Bild (Lautstärke rechts, Helligkeit links, oben drei Tasten für die Musik, mit ⌘).
- Randbreite 18 % statt 20 %, damit die Mitte groß bleibt.
- Eigene Anzeige statt der macOS-Lautstärkeanzeige, weil die Lautstärke stufenlos direkt gesetzt wird.
- Mindestens macOS 14. Seit dem 25.12.2026 für die App macOS 26, von José mit Weg C entschieden.
- Bundle-ID `de.pg-development.padglide`.
- Lizenz MIT, Datei liegt von Anfang an im Repo.
- Entwicklungssprache Englisch (Code, README), Oberfläche deutsch und englisch.
- „Deine Stelle im Titel" nur für Music und Spotify.

## Von dir entschieden (24.12.2026)

1. Name: Padglide, auch für den Ordner.
2. Repo: schlicht, privat, `makeitklick-labs/padglide`. Kein nonlinear-Projekt.
3. Vorrunde am Gerät vor dem Bauen.
4. Bedienung als Feld unter dem Menüleisten-Symbol statt eines Einstellungsfensters.
5. Ränder haben mehrere Felder, jedes mit eigener Funktion (dein Bild: oben Previous, Play/Pause, Next).
6. Die Ergebnisse der Vorrunde gelten als vorläufig. Du hast gemeldet, dass nicht alles geklappt hat; geprüft wird später von Hand.
7. (25.12.2026) Felder entstehen von selbst: Funktion hinzufügen, der Rand teilt sich auf. Oben und unten bis zu sechs, links und rechts bis zu zwei. Es soll sich modern anfühlen.
8. (25.12.2026) Vorerst nur Tippen und Gleiten an den Rändern. Die Mitte bleibt frei, die Gesten von macOS bleiben unberührt.
