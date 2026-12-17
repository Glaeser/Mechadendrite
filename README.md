# Mechadendrite 0.2.3

Mit ./build.sh bauen. Mechadendrite.app im Finder starten. Der Test --check simuliert Eingaben ohne sie zu senden. Sensorstart im eingeschränkten Build-Prozess kann mit 0xe00002e2 scheitern.

Die App startet passiv. Erst nach Freigabe der Bedienungshilfen und Einschalten von „Klickbelegung aktiv“ verarbeitet sie Klicks. Beim Beenden endet die Verarbeitung. Der Schalter wird nicht gespeichert. Profile liegen in UserDefaults unter profiles.v2. Beim ersten Start wird nur das bisherige Mausprofil übernommen.

Internes Trackpad standardmäßig nativ. Externe Familie 112 entspricht der getesteten Maus. Andere externe Geräte bleiben nativ. Nach Gerätewechsel neu starten. Die private Schnittstelle setzt ein 96-Byte-Kontaktformat voraus. Physische Klicks werden über zeitnahen Kontakt eines einzelnen Sensors zugeordnet. Eine zweite Maus ohne Touchsensor kann bei gleichzeitig aufliegenden Fingern fehlzugeordnet werden. Native Tippgesten können mit eigenen konkurrieren. Vor allem bei eigenen Trackpad-Belegungen auf Doppelaktionen prüfen.

Test im Browser mit einem Link: Zwei Finger tippen, dann klicken (Kontextmenü). Drei Finger tippen, dann klicken (je ein neuer Tab). Trackpad auf Scrollen, Zoom, Mission Control und normale Klicks prüfen. Bei Konflikten den Schalter ausschalten oder die App mit ⌘Q beenden.
