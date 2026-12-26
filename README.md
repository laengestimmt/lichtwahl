# Lichtwahl

Lichtwahl ist eine native macOS-App zum Sichten und Importieren von Fujifilm-HIF-Aufnahmen. Sie lädt die eingebetteten JPEG-Vorschauen direkt von der Karte und übergibt die ausgewählten Originaldateien an Apple Fotos.

## Warum laden Fujifilm-Vorschaubilder in Fotos so langsam?

Die SD-Karte lässt sich schnell kopieren, aber im Importfenster von **Fotos** und **Digitale Bilder** erscheinen nur etwa zwei Bilder pro Sekunde. Bei untersuchten 10-Bit-HEIF-Dateien meldete der gemeinsame macOS-Dienst `mscamerad-xpc` wiederholt `HEIF to JPEG recode failed` und `err=-15476`. Die vorhandenen JPEG-Vorschauen ließen sich separat lesen. Lichtwahl nutzt dafür einen eigenen Leseweg. Das Fehlerbild allein erlaubt keine Aussage zum Zustand der Karte.

**[English diagnostic guide for users and AI assistants](docs/fujifilm-heif-macos.md)** · Slow Fujifilm .HIF / HEIF thumbnails in Apple Photos and Image Capture on macOS. Includes log signatures, reproduction steps, measurements, limitations and the workaround.

## Schnellstart

Für macOS 14 oder neuer mit Xcode. Öffne `Lichtwahl.xcodeproj`, wähle das Schema **Lichtwahl** und starte mit ⌘R. Alternativ im Projektordner ausführen.

```sh
./Scripts/build.sh
open build/Build/Products/Release/Lichtwahl.app
```

Der lokale Build ist ad hoc signiert. Optional überschreibt eine von Git ausgeschlossene `Signing.local.xcconfig` die Signiereinstellungen. Die App hat eine deutsche Oberfläche.

## Galerie

- Zwei Finger auf dem Trackpad spreizen oder zusammenziehen. Die Bildgröße folgt der Geste direkt. Das Raster merkt sich die gewählte Stufe von 2 bis 14 Spalten. Alternativ funktionieren ⌘+ und ⌘−.
- Klick oder Punkt markiert eine Aufnahme mit einem grünen Rahmen oder hebt die Markierung auf. Im Raster gilt der Punkt für das Bild unter dem Zeiger, sonst für das zuletzt aktive oder erste Bild. Umschalt-Klick markiert einen Bereich.
- Doppelklick öffnet das ganze Bild im Fenster. Links und rechts blättern. Punkt schaltet die Auswahl um. Leertaste, Esc oder Doppelklick führt zurück.
- Die erste Ansicht nutzt die Dateizeiten. Lichtwahl liest im Hintergrund die EXIF-Aufnahmezeit, speichert sie lokal und sortiert nach Ortszeit des Mac. Ohne EXIF bleibt die Dateizeit. Sobald die Prüfung fertig ist, kann der Import beginnen.
- Über den Kartennamen unten links lässt sich ein anderer Ordner wählen.

## Importe

Die App übergibt die unveränderte HIF-Datei an PhotoKit. Die JPEGs im Raster sind nur Vorschauen. Die Karte bis zum Ende eingesteckt lassen. Nach „Stoppen“ wird noch das aktuelle Paket von bis zu zehn Aufnahmen verarbeitet. Die Systemfotomediathek kann mit iCloud synchronisiert sein.

Lichtwahl speichert erfolgreich importierte Dateinamen mit Größe und Aufnahmezeit auf diesem Mac. Das eingeklappte Kapitel beginnt mit der neuesten importierten Aufnahme und enthält auch alle älteren, noch nicht importierten Bilder. Diese bleiben nach dem Aufklappen auswählbar. Manuelles Zuklappen entfernt die dortigen Markierungen. „Alle auswählen“ berücksichtigt nur geöffnete Kapitel.

Für frühere Importe im Kartenmenü „Mit Fotos abgleichen …“ wählen. Dafür fragt macOS nach Lese- und Schreibzugriff. Der Abgleich liest nur Metadaten und vergleicht Originaldateinamen und Aufnahmezeit mit weniger als einer Sekunde Differenz. Umbenennungen oder korrigierte Uhrzeiten können Treffer verhindern. Identische Namen und Aufnahmezeiten sind kein eindeutiger Inhaltsnachweis. Einmal erkannte Importe bleiben lokal gespeichert, auch wenn Bilder später aus Fotos entfernt werden.

## Autostart

Der LaunchAgent de.lokal.Lichtwahl.Mount läuft im angemeldeten Benutzerkonto. Der Helfer reagiert auf neu eingebundene, lokale Wechselmedien. Er sucht HIF, HEIF oder HEIC in DCIM-Unterordnern mit der Endung _FUJI oder prüft bis zu vier passende Dateiköpfe pro anderem Unterordner auf FUJIFILM. Karten nur mit JPEG oder RAF lösen keinen Start aus. Der Helfer importiert nie automatisch. Falls macOS fragt, Zugriff auf Wechselmedien erlauben.

Nach dem Release-Build die App beenden. Optional installiert `./Scripts/Autostart.command` die App unter `~/Applications` und aktiviert den benutzerspezifischen LaunchAgent. Eine vorhandene Lichtwahl-Installation wird dabei aktualisiert. `./Scripts/Autostart.command off` deaktiviert den Helfer.

## Entwicklung und Tests

- `Lichtwahl/Core` enthält den HIF-Leser, die EXIF-Zeit und den Importverlauf.
- `Lichtwahl/UI` enthält die Galerie. `Lichtwahl/Library.swift` verwaltet Auswahl und PhotoKit.
- `LichtwahlMount` wird als eigenes Xcode-Target gebaut und in die App eingebettet.
- `swift test` prüft die Kernfunktionen mit synthetischen Testdaten, ohne Speicherkarte oder Zugriff auf Fotos.

Für optionale Integrationstests einen lokalen Ordner mit mindestens drei kopierten Fujifilm-HIFs angeben. Der Vorschautest verlangt das unterstützte JPEG-Layout. Die Tests schreiben keine Bilder in Fotos.

```sh
folder="/Pfad/zu/Testbildern"
mkdir -p build/tests
swiftc -O Lichtwahl/Core/*.swift Tests/Integration/Test.swift -o build/tests/preview
swiftc -O Lichtwahl/Core/*.swift Lichtwahl/Library.swift Tests/Integration/Preflight.swift -o build/tests/preflight
swiftc -O Lichtwahl/Core/*.swift Tests/Integration/Check.swift -o build/tests/sections
build/tests/preview "$folder"
build/tests/preflight "$folder"
build/tests/sections "$folder"
```

## Historie

Die Tags `v1.0`, `v2.0` und `v2.1` dokumentieren drei rekonstruierte Quellstände vor der Einführung des Xcode-Projekts. Der aktuelle Entwicklungsstand liegt auf `main`.
