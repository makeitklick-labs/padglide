# Vorversuche – Ergebnis

Erzeugt von `spikes/Vorrunde` am 2026-12-24T22:50:05Z, macOS Version 27.2.1 (Build 26B131).

## Umgebung

**Ergebnis:** erfasst

| Messung | Wert |
|---|---|
| macOS | Version 27.2.1 (Build 26B131) |
| Bedienungshilfen erteilt | nein |
| Ereignisse mitlesen erlaubt | nein |
| Ereignisse senden erlaubt | nein |
| Trackpads | eingebaut, Fläche 12480×7680 |

## 1 · Fingerdaten aus MultitouchSupport

**Ergebnis:** Fingerdaten kommen an, ohne Bedienungshilfen

| Messung | Wert |
|---|---|
| Geräte gestartet | 1 |
| Bilder gesamt | 455 |
| Bilder mit aufliegendem Finger | 446 |
| meiste Finger zugleich | 2 |
| gesehene Zustandsnummern | 1: 4×, 3: 4×, 4: 634×, 5: 3×, 7: 4× |
| rechte obere Ecke | x = 0.98, y = 0.97 |
| Bedienungshilfen zu dem Zeitpunkt | nicht erteilt |
| Mitlesen zu dem Zeitpunkt | nicht erlaubt |

## Berechtigung Bedienungshilfen

**Ergebnis:** während der Vorrunde erteilt

| Messung | Wert |
|---|---|
| Ereignisse senden erlaubt | ja |
| Ereignisse mitlesen erlaubt | ja |

## 2 · Mauszeiger anhalten

**Ergebnis:** hält an: Zeiger laufend zurücksetzen

| Messung | Wert |
|---|---|
| ohne Eingriff (Vergleich) | Zeiger höchstens 320 px vom Start, Fingerweg 3.88, Eindruck: – |
| CGAssociateMouseAndMouseCursorPosition | Zeiger höchstens 290 px vom Start, Fingerweg 1.31, Eindruck: Gezittert |
| Zeiger laufend zurücksetzen | Zeiger höchstens 1 px vom Start, Fingerweg 2.70, Eindruck: Ja, ganz |
| Bewegungsereignisse im Abgriff verwerfen | Zeiger höchstens 0 px vom Start, Fingerweg 2.90, Eindruck: Nein |

## 3 · Künstliche Tastendrücke

**Ergebnis:** sauber: ⌃F18, privater Zustand; ⌃F18, HID-Zustand; ⌃F18, ⌘ vorher künstlich loslassen · Schreibtisch-Wechsel geht bei gehaltenem ⌘

| Messung | Wert |
|---|---|
| ⌃F18, privater Zustand | angekommen mit: ⌃ → sauber   (⌘ davor gehalten: ja, danach laut System: ja) |
| ⌃F18, HID-Zustand | angekommen mit: ⌃ → sauber   (⌘ davor gehalten: ja, danach laut System: ja) |
| ⌃F18, ⌘ vorher künstlich loslassen | angekommen mit: ⌃ → sauber   (⌘ davor gehalten: ja, danach laut System: nein) |
| Kürzel „Schreibtisch rechts“ | Taste 124, ⌃, aktiv, aus den Systemeinstellungen |
| Kürzel „Schreibtisch links“ | Taste 123, ⌃, aktiv, aus den Systemeinstellungen |
| Schreibtisch wechseln, ⌘ gehalten, nur Sondertasten | kein Wechsel |
| Schreibtisch wechseln, ⌘ gehalten, mit fn und Ziffernblock | gewechselt |

## 4 · Helligkeit über private Schnittstellen

**Ergebnis:** funktioniert: DisplayServicesSetBrightness, KeyboardBrightnessClient

| Messung | Wert |
|---|---|
| Hauptdisplay eingebaut | ja |
| DisplayServicesGetBrightness | Rückgabe 0, Wert 0.49157423 |
| DisplayServicesSetBrightness | Rückgabe 0, gesetzt 0.59157425, gelesen 0.5915742 → funktioniert |
| Tastatur-Kennungen | 95158272 |
| KeyboardBrightnessClient | vorher 0.56403685, gesetzt 0.26403683, gelesen 0.26403683 → funktioniert |

## 5 · Mission Control, Programmfenster, Schreibtisch

**Ergebnis:** Mission Control: Mission Control.app öffnen · Programmfenster: CoreDock-Mitteilung com.apple.expose.front.awake · Schreibtisch einblenden: CoreDock-Mitteilung com.apple.showdesktop.awake

| Messung | Wert |
|---|---|
| Mission Control: Mission Control.app öffnen | Auf und wieder zu |
| Programmfenster: Mission Control.app mit Argument 2 | Nichts passiert |
| Programmfenster: CoreDock-Mitteilung com.apple.expose.front.awake | Auf und wieder zu |
| Schreibtisch einblenden: Mission Control.app mit Argument 1 | Nichts passiert |
| Schreibtisch einblenden: CoreDock-Mitteilung com.apple.showdesktop.awake | Auf und wieder zu |

## 6 · Haptik

**Ergebnis:** nur über MTActuator

| Messung | Wert |
|---|---|
| NSHapticFeedbackManager, App im Hintergrund | Nichts gespürt |
| MTActuator | Gespürt, Rückgaben [0, 0, 0, 0, 0] |

## 7 · Systemgesten bei gehaltener Sondertaste

**Ergebnis:** Mitteilungszentrale öffnet sich trotz ⌘ · Abgriff sieht Gesten-Ereignisse

| Messung | Wert |
|---|---|
| ⌘ + zwei Finger vom rechten Rand | Ging auf |
| Gesten-Ereignisse im Abgriff | Geste (29): 151×, Wischen (31): 48× |

## Nachträge

### 25.12.2026 · Tastaturhelligkeit kann von macOS unterdrückt sein (zu Abschnitt 4)

`setBrightness:forKeyboard:` meldet auch dann Erfolg, wenn macOS die Beleuchtung gerade selbst abschaltet. Der Wert bleibt dabei 0.

| Messung | Wert |
|---|---|
| KeyboardBrightnessClient | vorher 0.0, gesetzt 0.1 (Rückgabe wahr), gelesen 0.0 |
| `isBacklightSuppressedOnKeyboard:` | ja |
| `isAutoBrightnessEnabledForKeyboard:` | ja |
| Deckel laut System (`AppleClamshellState`) | geschlossen |

Ob der Deckel oder die Umgebungshelligkeit der Grund war, ist nicht gemessen. Die App fragt den Zustand vor dem Setzen ab und behandelt die Tastaturhelligkeit so lange als nicht verfügbar.

Das eingebaute Display wurde im selben Zustand weiter als angeschlossen und aktiv geführt, Lesen und Setzen seiner Helligkeit gingen.

### 27.12.2026 · „Unterdrückt“ meldet macOS auch bei Helligkeit 0 (zum Nachtrag vom 25.12.)

Mit offenem Deckel und Tastaturhelligkeit 0 meldet `isBacklightSuppressedOnKeyboard:` ebenfalls „ja“. Setzen wirkt in diesem Zustand, und die Meldung verschwindet sofort.

| Schritt | Gelesene Helligkeit | `backlightLevelForKeyboard:` | Unterdrückt |
|---|---|---|---|
| vorher | 0.0 | 0.0 | ja |
| 0.3 gesetzt (Rückgabe wahr), sofort gelesen | 0.3 | 4.468 | nein |
| 0.0005 gesetzt, sofort gelesen | 0.0005 | 0.10728 | nein |
| 0.0 gesetzt, sofort gelesen | 0.0 | 0.0 | ja |

Die Abfrage vor dem Setzen hat deshalb jedes Einschalten aus 0 verhindert. Die App setzt jetzt zuerst und fragt danach: Ist die Beleuchtung nach einem Wert über 0 noch unterdrückt, hält macOS sie selbst dunkel (`BrightnessControl.setKeyboard`). Der Fall mit geschlossenem Deckel ist am 27.12. nicht erneut gemessen.

### 25.12.2026 · `MTDeviceStart` liefert einen Rückgabewert, Geräte werden wieder freigegeben (zu Abschnitt 1)

Das Prüfprogramm hat `MTDeviceStart` und `MTDeviceStop` als `void` deklariert und die Geräte für die Laufzeit festgehalten. Die App deklariert beide mit `int` (`CMultitouch.h`), wertet beim Start 0 als „läuft“ und gibt die Geräte direkt nach `MTDeviceStop` frei (`MultitouchSource.swift`). Das geschieht beim Beenden, nach dem Ruhezustand und beim An- und Abstecken eines Trackpads.

Der Start mit Rückgabe 0 ist am eingebauten Trackpad gemessen (`--print-status` meldet `touch=true`). Ob das Freigeben auch dann ohne Absturz bleibt, wenn dabei ein Finger gleitet, ist nicht gemessen.

### 25.12.2026 · Mauszeiger und Gesten-Ereignisse (zu den Abschnitten 2 und 7)

Die App setzt den Zeiger mit jedem Bild zurück und verwirft während einer Geste zusätzlich Bewegungs-, Scroll- und Gesten-Ereignisse (Typen 5, 6, 18, 22 und 29 bis 32; `EventSuppressor.swift`, `EventTap.swift`). Beim Loslassen ruft sie `CGAssociateMouseAndMouseCursorPosition(1)` auf. Das soll die Pause von etwa einer Viertelsekunde beenden, in der macOS die Maus nach `CGWarpMouseCursorPosition` ignoriert. Weder diese Wirkung noch die des Verwerfens auf Systemgesten ist mit einem Finger gemessen.

### 25.12.2026 · Reihenfolge der beiden Ereignis-Abgriffe

Der Abgriff, der Sondertasten, Tasten und Maustaste mitliest, hängt vorn in der Kette (`headInsertEventTap`, `ModifierMonitor.swift`), der verwerfende hinten (`tailAppendEventTap`, `EventSuppressor.swift`). So erfährt die Erkennung auch von einem Klick, der verworfen wird; er könnte ein echter sein. Der Preis steht im Code: Kommt der Klick, den macOS aus einem Tippen macht, erst nach dem Aufsetzen eines schnellen zweiten Tippens an, geht das zweite verloren. Abgriffe anderer Programme, die vor dem verwerfenden liegen, sehen die verworfenen Ereignisse.

### 25.12.2026 · Eigene Tastendrücke ändern die Tastentabellen des Systems (zu Abschnitt 3)

`CGEventSource.flagsState` kennt zwei Tabellen der gehaltenen Sondertasten, `.hidSystemState` und `.combinedSessionState`. Gemessen ohne jemanden an der Tastatur, mit gekennzeichneten F18-Drücken aus einer privaten Quelle, gesendet an `.cghidEventTap`, also so, wie die App ihre Kürzel sendet:

| Messung | `.hidSystemState` | `.combinedSessionState` |
|---|---|---|
| nach F18 mit ⌃ | ⌃ gilt als gehalten | ⌃ gilt als gehalten |
| nach einem weiteren F18 ohne Sondertasten | nichts gehalten | nichts gehalten |
| während der erste F18-Druck mit ⌃ im Abgriff der App ankommt | ⌃ | noch nichts |

Ein eigener Tastendruck hinterlässt seine Sondertasten also in beiden Tabellen, bis das nächste Tastenereignis kommt. Auch die HID-Tabelle zeigt nicht nur die echte Tastatur. Dazu kommt aus Abschnitt 3: Nach einem künstlichen Loslassen von ⌘ zeigt das System ein echt gehaltenes ⌘ nicht mehr, und genau damit endet „Apps wechseln“.

Deshalb ist die Prüfung, ob das System die Sondertasten einer Geste auch für gehalten hält, zwar gebaut (`GestureSession`, `systemModifiers`), aber ausgeschaltet (`AppModel.swift`): Sie würde echte Gesten verwerfen. Vor dem Einschalten ist mit einem echt gehaltenen ⌘ zu messen, was die Tabellen nach eigenen Kürzeln, nach Medientasten und nach „Apps wechseln“ zeigen.

### 25.12.2026 · Verspätete Meldung beim Einschalten eines Abgriffs

macOS legt Abgriffe eingeschaltet an, die App schaltet sie sofort aus und bei Bedarf ein. Die Meldung über das Ausschalten (`tapDisabledByUserInput`) kommt erst danach, wenn der Abgriff schon wieder läuft (`CGEvent.tapIsEnabled` ist dann wahr). Die App hielt das für eine Unterbrechung und las die gehaltenen Sondertasten neu. Jetzt tut sie das nur, wenn der Abgriff wirklich aus war (`EventTap.swift`).

### 25.12.2026 · Lautstärke nicht mit jedem Fingerbild schreiben (zu Abschnitt 4)

Erster Test von Hand am MacBook mit eingebauten Lautsprechern: Die Helligkeit lief flüssig, die Lautstärke sprunghaft. Die App schrieb beide mit jedem Fingerbild, also etwa 120-mal pro Sekunde.

Gemessen im Systemprotokoll während der Versuche: Die geschriebenen Werte folgten dem Finger gleichmäßig (alle 8 ms ein Wert, mittlerer Schritt 0,0085), keine andere Anwendung schrieb die Lautstärke, und `coreaudiod` setzte jeden Wert innerhalb einer Millisekunde als Pegel in Dezibel. Aussetzer meldete das Protokoll nicht. Die Sprünge entstehen also erst in der Tonausgabe.

Hörtest mit einem Dauerton, dieselbe Rampe zwischen 0,25 und 0,65 über `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`:

| Schreiben | Eindruck |
|---|---|
| 120-mal pro Sekunde | sprunghaft |
| 30-mal pro Sekunde | gleichmäßig |
| 120-mal pro Sekunde, bis auf null oder fast auf null | sprunghaft |

Deshalb schreibt die App die Lautstärke höchstens alle 30 ms, bei Fingerbildern im Abstand von 8 ms also mit jedem vierten (`ActionRunner.swift`, `volumeInterval`). Die Anzeige folgt weiter jedem Fingerbild. Ein zurückgehaltener Wert wird mit dem nächsten Fingerbild nachgeholt, sobald die Zeit um ist, spätestens beim Abheben. Warum die Tonausgabe die schnelle Folge nicht gleichmäßig wiedergibt, ist nicht geklärt; andere Ausgabegeräte (Kopfhörer, Bluetooth, HDMI) sind nicht gehört worden.
