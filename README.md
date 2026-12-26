# Lichtwahl 2.1

Native App für Apple Silicon ab macOS 14. Der Build ist lokal signiert und nicht notarisiert. Die App liegt auf diesem Mac im persönlichen Programme-Ordner.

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

Im Terminal im Quellcodeordner schaltet `./Autostart.command off` den Helfer ab. `./Autostart.command` installiert die danebenliegende App und schaltet den Helfer wieder ein. Die App vorher beenden.

## Entwicklung

Mit Xcode im Quellordner ausführen. Das Build-Skript ersetzt die danebenliegende Lichtwahl.app.

```sh
./build.sh
swiftc -O Preview.swift Dates.swift Test.swift -o /tmp/LichtwahlTest
swiftc -O Preview.swift Dates.swift History.swift Library.swift Preflight.swift -o /tmp/LichtwahlPreflight
swiftc -O Preview.swift Dates.swift History.swift Check.swift -o /tmp/LichtwahlCheck
/tmp/LichtwahlTest /Volumes/CARD/DCIM
/tmp/LichtwahlPreflight /Volumes/CARD/DCIM
/tmp/LichtwahlCheck /Volumes/CARD/DCIM
```

Die Tests prüfen Vorschauen, Original-URLs und Kapitelgrenzen ohne Schreibzugriff auf Fotos.
