# Mechadendrite 0.3.1

Mit ./build.sh bauen. Mechadendrite.app im Finder starten. Der Test --check simuliert Eingaben ohne sie zu senden. Sensorstart im eingeschränkten Build-Prozess kann mit 0xe00002e2 scheitern.

Beim ersten Start ist die Klickbelegung aus. Erst nach Freigabe der Bedienungshilfen und Einschalten von „Klickbelegung aktiv“ verarbeitet sie Klicks. Beim Beenden endet die Verarbeitung. Der Schalter wird nach erfolgreicher Änderung gespeichert. Ohne Freigabe bleibt die App pausiert. Profile liegen in UserDefaults unter profiles.v2. Beim ersten Start wird nur das bisherige Mausprofil übernommen.

Internes Trackpad standardmäßig nativ. Externe Familie 112 entspricht der getesteten Maus. Andere externe Geräte bleiben nativ. Nach Gerätewechsel neu starten. Die private Schnittstelle setzt ein 96-Byte-Kontaktformat voraus. Physische Klicks werden über zeitnahen Kontakt eines einzelnen Sensors zugeordnet. Eine zweite Maus ohne Touchsensor kann bei gleichzeitig aufliegenden Fingern fehlzugeordnet werden. Native Tippgesten können mit eigenen konkurrieren. Vor allem bei eigenen Trackpad-Belegungen auf Doppelaktionen prüfen.

Test im Browser mit einem Link: Zwei Finger tippen, dann klicken (Kontextmenü). Drei Finger tippen, dann klicken (je ein neuer Tab). Trackpad auf Scrollen, Zoom, Mission Control und normale Klicks prüfen. Bei Konflikten den Schalter ausschalten oder die App mit ⌘Q beenden.

## Menüleiste und Anmeldung

Die App startet standardmäßig ohne Dock-Symbol. „Im Dock anzeigen“ schaltet die Anzeige direkt um und bleibt über Neustarts gespeichert. Bei ausgeblendetem Dock-Symbol lässt sich das Fenster über das Handsymbol in der Menüleiste öffnen.

Das Handsymbol öffnet das Menü zum Pausieren, Fortsetzen und Öffnen der Einstellungen. Das rote Schließen-Symbol schließt nur das Fenster. Zum Beenden im Menü „Mechadendrite beenden“ wählen. „Bei der Anmeldung starten“ verwendet SMAppService und ist unabhängig vom Aktivierungsstatus. Bei ausstehender Zustimmung öffnet die App auf Wunsch die Anmeldeobjekte. Nach einem Gerätewechsel die App neu starten.

## Lokale Signatur

Ohne Zertifikat verwendet build.sh eine Ad-hoc-Signatur. Dann kann nach jedem Neubau eine neue Freigabe nötig sein. Mit einer gültigen Codesigning-Identität aus dem Schlüsselbund kann dauerhaft dieselbe Identität verwendet werden. Mit `security find-identity -v -p codesigning` den Fingerabdruck ermitteln und mit `SIGN_IDENTITY='FINGERABDRUCK' ./build.sh` bauen. Bei ungültiger Angabe bricht der Build ab. Signiert und streng geprüft wird im temporären Verzeichnis. Nach dem Kopieren wird die Signatur erneut geprüft, ohne die vom Finder gesetzten erweiterten Attribute zu verändern.
