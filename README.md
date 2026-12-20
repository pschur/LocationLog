# Location Log

Location Log ist eine iOS-App, die Aufenthalte automatisch erkennt und als persönliches Standortprotokoll speichert. Die App läuft auf iPhone und iPad, ist komplett auf Deutsch und kommt ohne eigenen Server, Tracking oder Werbung aus.

## Funktionen

- **Automatische Erkennung von Aufenthalten** über Apples Visit-Monitoring (`CLVisit`), auch im Hintergrund, wenn die App nicht geöffnet ist.
- **Tagesprotokoll:** Einträge sind nach Tagen gruppiert, mit Ankunft, Abfahrt, Dauer und Adresse (per Reverse-Geocoding ermittelt).
- **Detailseite:** Karte mit Pin und Genauigkeitskreis, Button zum Öffnen in Apple Karten oder Google Maps, und ein Feld für eine eigene Bemerkung.
- **Zeiten nachtragen:** In den Einstellungen lässt sich die Bearbeitung von Ankunft und Abfahrt aktivieren, zum Beispiel wenn eine Abfahrt nicht erkannt wurde.
- **Mehrere Geräte:** Einträge werden per iCloud (CloudKit) zwischen den eigenen Geräten synchronisiert und speichern, von welchem Gerät sie stammen. Sobald mehrere Geräte Einträge haben, erscheint oben eine Geräteauswahl.
- **iPad-Layout:** Liste links, Details rechts, wie in Mail.

## Technik

| Bereich | Umsetzung |
|---|---|
| UI | SwiftUI, `NavigationSplitView` |
| Daten | SwiftData, Sync über CloudKit (privater Datenbereich) |
| Standort | Core Location (`CLVisit`, Berechtigung „Immer“) |
| Karten | MapKit (Vorschau, Adressermittlung) |
| Minimum | iOS 26.5 |
| Bundle-ID | `io.pschur.LocationLog` |
| iCloud-Container | `iCloud.io.pschur.LocationLog` |

Es gibt keine externen Abhängigkeiten, nur Apple-Frameworks.

## Projektstruktur

```
LocationLog/
├── App/
│   └── LocationLogApp.swift          App-Einstieg, ModelContainer (CloudKit), Logger
├── Models/
│   └── LocationEntry.swift           SwiftData-Modell eines Aufenthalts
├── Services/
│   ├── LocationLogger.swift          Visit-Monitoring, Speichern, Geocoding, Debug-Helfer
│   └── DeviceIdentity.swift          Geräte-ID und -Name für die Gerätezuordnung
└── Views/
    ├── ContentView.swift             Liste, Geräteauswahl, Split-View
    ├── LocationEntryDetailView.swift Karte, Maps-Link, Bemerkung, Zeitbearbeitung
    ├── AboutView.swift               Einstellungen und Datenschutz-Link
    └── OnboardingView.swift          Willkommensseite
LocationLogTests/                     Unit-Tests (Swift Testing)
datenschutz.md                        Datenschutzerklärung
```

### Wie es zusammenspielt

1. `LocationLogApp` erzeugt beim Start den `ModelContainer` mit CloudKit-Anbindung und sofort den `LocationLogger`. So startet die Standortüberwachung auch bei einem Neustart der App im Hintergrund.
2. Der `LocationLogger` bekommt von iOS Ankunfts- und Abfahrtsereignisse. Bei einer Ankunft legt er einen offenen Eintrag an, bei einer Abfahrt schließt er den passenden (Abstand unter 200 m). Fehlt der offene Eintrag, wird ein vollständiger angelegt. Danach holt er per Reverse-Geocoding die Adresse.
3. Die Views lesen die Einträge per `@Query` und zeigen sie an.

## Einstellungen in der App

Über das Info-Symbol erreichst du:

- **Gerätename:** wird in der Geräteauswahl angezeigt, gilt für neue Einträge.
- **Karte öffnen in:** Apple Karten (Standard) oder Google Maps. Die Kartenvorschau nutzt immer Apple Karten.
- **Zeiten bearbeiten:** erlaubt, Ankunft und Abfahrt nachträglich zu ändern.
- **Datenschutzerklärung:** öffnet [`datenschutz.md`](datenschutz.md) im Browser.

## Bauen und Testen

Voraussetzung: Xcode mit iOS-26.5-SDK.

1. `LocationLog.xcodeproj` in Xcode öffnen.
2. Schema `LocationLog` und ein Simulator oder Gerät wählen, dann ausführen.
3. Tests laufen mit Cmd+U.

Für den CloudKit-Sync braucht es ein iCloud-Konto (im Simulator unter *Einstellungen → Apple-ID* anmelden) und Signing mit dem eigenen Entwicklerteam. Ohne iCloud-Konto speichert die App nur lokal.

### Debug-Menü

In Debug-Builds gibt es oben links ein Ameisen-Symbol mit:

- Ankunft und Abfahrt simulieren
- **Beispiel-Log importieren** (fügt Testeinträge aus München hinzu, teils von einem erfundenen zweiten Gerät)
- alle Einträge löschen

Im Release-Build ist das Menü nicht enthalten.

## Hinweise für Releases

- Neue Felder im Datenmodell (zuletzt `note`, `deviceID`, `deviceName`) müssen im CloudKit Dashboard mit **Deploy Schema Changes** nach Production übernommen werden, sonst synchronisieren sie in der Release-Version nicht.
- `ITSAppUsesNonExemptEncryption` ist auf `NO` gesetzt, die App nutzt nur Standard-Verschlüsselung des Betriebssystems.
- Für den App Store wird die Datenschutzerklärung öffentlich erreichbar gebraucht. Die URL steht in `Views/AboutView.swift` und zeigt auf die Datei im GitHub-Repository, das dafür öffentlich sein muss.
- In den App-Datenschutzdetails in App Store Connect ist nur „Standort“ anzugeben, nicht mit dem Nutzer verknüpft und nicht für Tracking.
- Builds laufen über Xcode Cloud (Konfiguration in `LocationLog.xcodeproj/xcshareddata/xcodecloud`).

## Datenschutz

Alle Daten bleiben auf dem Gerät und im privaten iCloud-Bereich der Nutzerin oder des Nutzers. Details stehen in der [Datenschutzerklärung](datenschutz.md).

## Lizenz

Copyright (C) 2026 Paul Schur

Location Log ist freie Software und steht unter der **GNU General Public License, Version 3** (GPL-3.0). Den vollständigen Text findest du in der Datei [`LICENSE`](LICENSE).

Kurz gesagt: Du darfst den Code nutzen, ändern und weitergeben. Wer eine veränderte oder unveränderte Version weitergibt, muss sie ebenfalls unter der GPL-3.0 veröffentlichen und den Quellcode bereitstellen. Eine Weitergabe als Closed-Source-Programm ist nicht erlaubt. Das ist keine Rechtsberatung, maßgeblich ist der Lizenztext.
