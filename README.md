# MultiPaster

Eine kleine native macOS-Menüleisten-App, die eine **Zwischenablage-Historie** bereitstellt —
ähnlich dem Verlauf unter Windows (⊞ Win + V). Öffnen per Hotkey, Eintrag auswählen,
automatisch einfügen. Unterstützt **Text und Bilder**.

Keine Abhängigkeiten außer den Xcode Command Line Tools.

## Funktionen

- Merkt sich die letzten 50 kopierten Einträge (Text & Bitmap-Bilder)
- Globaler Hotkey **⌘⇧V** zum Öffnen
- Automatisches Einfügen des gewählten Eintrags
- Läuft unsichtbar als Menüleisten-Programm (📋), kein Dock-Icon
- Autostart beim Anmelden

## Tastenkürzel (im offenen Fenster)

| Taste      | Aktion                    |
|------------|---------------------------|
| `⌘⇧V`      | Öffnen / Schließen        |
| `↑` / `↓`  | Navigieren                |
| `↵`        | Auswählen & einfügen      |
| `1`–`9`    | Direktauswahl             |
| `esc`      | Schließen                 |
| `⌘⌫`       | Komplette Historie leeren |

## Installation

Voraussetzung: Xcode Command Line Tools (`xcode-select --install`).

```bash
./install-autostart.sh
```

Das Script baut die App, kopiert sie nach `/Applications` und trägt sie als
Login Item (Autostart) ein.

Beim ersten Start unter **Systemeinstellungen → Datenschutz & Sicherheit →
Bedienungshilfen** die App aktivieren (nötig fürs automatische Einfügen).

## Nur bauen (ohne Installation)

```bash
./build.sh
open build/MultiPaster.app
```

## Konfiguration

In [`main.swift`](main.swift) oben:

- `maxHistoryCount` — Anzahl gemerkter Einträge (Standard: 50)
- `pollInterval` — Prüfintervall der Zwischenablage in Sekunden

## Hinweise

- Die Historie liegt im Arbeitsspeicher und ist nach einem Neustart leer.
- Erfasst werden Text und Bitmap-Bilder (Screenshots, Bildkopien), keine
  im Finder kopierten Dateien.
