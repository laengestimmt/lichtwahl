# Lichtwahl 1.0

Native SwiftUI-App für macOS 14 oder neuer. Der beiliegende Build läuft auf Apple Silicon. Die App ist lokal signiert und nicht notarisiert.

## Bedienung

Bei einer einzelnen erkannten Kamera-Karte öffnet sich DCIM automatisch. Über „Quelle“ lässt sich auch ein Unterordner wählen. Bei einem Kartenwechsel ggf. mit ⌘R neu laden.

- Ein Klick markiert ein Foto. Ein zweiter Klick hebt die Auswahl auf. Umschalt-Klick fügt einen Bereich hinzu.
- Über den Pfeil oben rechts im Bild oder das Kontextmenü öffnet sich die größere Vorschau. Die Pfeiltasten wechseln das Bild, die Leertaste ändert die Auswahl und Esc kehrt zum Raster zurück.
- Die Dateisuche filtert das Raster. Auch ausgeblendete Auswahlen bleiben für den Import markiert.
- „In Fotos importieren“ zeigt vor dem Kopieren Anzahl und Datenmenge. Erlaube das Hinzufügen zu Fotos. Die Systemfotomediathek kann je nach deinen Einstellungen mit iCloud synchronisiert werden.
- Die SD-Karte bis zum Abschluss eingesteckt lassen. Beim Stoppen wird das aktuelle Paket von bis zu zehn Bildern noch verarbeitet. Die App verhindert erneute Importe derselben Dateien nur innerhalb der aktuellen Sitzung. Sie liest die Mediathek nicht aus.

## Umsetzung und Tests

Lichtwahl prüft die JPEG-Einträge 512 und 513 im HIF-Container und ihre thmb-Verweise auf das Primärbild. Für andere Layouts versucht die App eine ImageIO-Vorschau. Beim Import bekommt PhotoKit die URL des Originals als Fotoressource mit Originalnamen und deaktivierter Verschiebung. Die angezeigten JPEGs werden nie als Importquelle verwendet.

Im Quellordner mit installiertem Xcode ausführen. Das Build-Skript ersetzt die daneben liegende Lichtwahl.app.

```sh
./build.sh
swiftc -O Preview.swift Test.swift -o /tmp/LichtwahlTest
/tmp/LichtwahlTest /Volumes/CARD/DCIM
swiftc Preview.swift Library.swift Preflight.swift -o /tmp/LichtwahlPreflight
/tmp/LichtwahlPreflight /Volumes/CARD/DCIM
```

Der erste Test prüft die eingebetteten JPEGs ohne Ersatzvorschauen. Der zweite prüft die Original-URLs und Dateitypen ohne Schreibzugriff auf Fotos. Beide Tests wurden mit Fujifilm-HIF-Dateien ausgeführt. Ein echter Import wurde nicht getestet.
