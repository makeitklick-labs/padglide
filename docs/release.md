# Download bauen

`scripts/release.sh` baut `Padglide-<Version>.dmg`: für Apple-Chips und Intel, mit einer Developer ID signiert und von Apple notarisiert. Nur so ein Download startet auf einem fremden Mac ohne Warnung von Gatekeeper.

**Stand 25.12.2026:** Das Skript ist nur mit `--local` gelaufen, also ohne Apple. Auf dem Entwicklungsrechner liegt kein „Developer ID“-Zertifikat. Signieren mit Developer ID, Notarisieren und die Prüfung durch Gatekeeper sind deshalb nicht ausprobiert.

## Was Apple dafür verlangt (einmalig)

1. **Mitgliedschaft im Apple Developer Program.** Sie kostet 99 US-Dollar im Jahr. Ohne sie stellt Apple kein „Developer ID“-Zertifikat aus; die kostenlose Mitgliedschaft reicht nicht. Anmelden: <https://developer.apple.com/programs/enroll/>.
2. **Zertifikat „Developer ID Application“.** In Xcode: Settings → Accounts → Team wählen → „Manage Certificates …“ → „+“ → „Developer ID Application“. Anlegen darf es nur der Account Holder des Teams. Das Zertifikat liegt danach im Schlüsselbund dieses Macs. Prüfen: `security find-identity -v -p codesigning` nennt eine Zeile mit „Developer ID Application“.
3. **Zugang zum Notardienst.** Unter <https://account.apple.com> → „Anmeldung und Sicherheit“ → „App-spezifische Passwörter“ ein Passwort anlegen. Dann einmal im Terminal:

   ```sh
   xcrun notarytool store-credentials padglide-notary --apple-id <Apple-ID> --team-id <Team-ID>
   ```

   Der Befehl fragt nach dem app-spezifischen Passwort und legt es im Schlüsselbund ab. Im Skript und im Repo steht es nirgends.

## Bauen

```sh
scripts/release.sh
```

Das Skript bricht vor dem Bau ab, wenn Zertifikat oder Notar-Zugang fehlen. Sonst:

1. baut es die Release-Konfiguration für `arm64` und `x86_64`,
2. signiert die App mit Hardened Runtime, Zeitstempel und `App/Resources/Padglide.entitlements`,
3. schickt die App an Apples Notardienst und heftet das Ticket an,
4. packt die App mit einem Verweis auf „Programme“ in ein Disk-Image, signiert es, lässt es notarisieren und heftet das Ticket an,
5. fragt Gatekeeper (`spctl`) nach App und Disk-Image,
6. nennt die Prüfsumme (SHA-256).

Das Ergebnis liegt in `.build/release/dist/`.

`scripts/release.sh --local` geht dieselben Schritte ohne Apple: ad hoc signiert, nicht notarisiert. Das ist nur zum Ausprobieren des Skripts. Auf jedem anderen Mac weist Gatekeeper so einen Download ab.

## Vor dem Veröffentlichen

- Version setzen: `MARKETING_VERSION` und `CURRENT_PROJECT_VERSION` in `project.yml`, dann `xcodegen generate`.
- Das Disk-Image auf einem zweiten Mac oder in einem frischen Benutzerkonto öffnen, die App nach „Programme“ ziehen und starten. Die Begrüßung muss erscheinen, und die Berechtigung muss sich erteilen lassen.
- Ein Developer-ID-Build ist für macOS eine andere App als ein Entwickler-Build. Wer vorher selbst gebaut hat, muss die Berechtigung „Bedienungshilfen“ neu erteilen. Nicht ausprobiert.

## Veröffentlichen

```sh
gh release create v<Version> .build/release/dist/Padglide-<Version>.dmg --title "Padglide <Version>" --notes "<Was neu ist>"
```

Danach in der README den Abschnitt „Install“ und das Abzeichen „build from source“ anpassen. Die App sucht nicht selbst nach Updates: Wer eine neue Version will, lädt sie von Hand.
