# Walk the World

Mac-App, die ein Walking Pad (Sportstech sWalk Fold) per Bluetooth verbindet und dich im Tempo deiner
Schritte durch Google Street View laufen lässt. Mit Profilen, Verlauf und Steuerung des Bands.

## Bauen und starten

Voraussetzungen: Xcode und [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
./run.sh
```

Ausprobieren ohne Pad, mit eigenem Datenbestand:

```bash
./run.sh --simulate
```

Ausprobieren ohne Pad und ohne Google-Schlüssel (Google zeigt dann Negativbilder und einen Hinweis):

```bash
./run.sh --simulate --no-key
```

Zum Entwickeln: `xcodegen generate` und danach `WalkTheWorld.xcodeproj` öffnen.

## Google-Schlüssel anlegen

1. In der [Google Cloud Console](https://console.cloud.google.com/projectcreate) ein Projekt anlegen und ein
   Abrechnungskonto verknüpfen (Google verlangt das auch für die freie Nutzung).
2. Die [Maps JavaScript API](https://console.cloud.google.com/apis/library/maps-backend.googleapis.com) aktivieren.
3. Unter [Anmeldedaten](https://console.cloud.google.com/google/maps-apis/credentials) einen API-Schlüssel erstellen.
   Einschränken auf: API „Maps JavaScript API“, Websites `https://walk-the-world.localhost/*`.
4. **Kostenschutz:** unter [Kontingente](https://console.cloud.google.com/google/maps-apis/quotas) für die
   Maps JavaScript API ein niedriges Tageslimit setzen und unter
   [Budgets](https://console.cloud.google.com/billing/budgets) einen Alarm bei 1 € anlegen.
5. In der App: Einstellungen (⌘,) → Google → Schlüssel einfügen → Sichern. Er liegt unverschlüsselt in den
   Einstellungen der App (`~/Library/Preferences/biz.fuerstenberg.WalkTheWorld.plist`), nie im Repository.

Google rechnet „Dynamic Street View“ pro erzeugtem Panorama ab (5.000 im Monat frei). Die App erzeugt pro Start
genau eines. **Noch nicht geprüft:** ob das Weitergehen darin wirklich nichts kostet. Nach dem ersten längeren Lauf
am Folgetag die Nutzung in der Console ansehen.

## Pad

Die App spricht den Standard FTMS, den das sWalk Fold beherrscht
([Scan-Ergebnis](docs/superpowers/specs/ble-scan-result.md)). Walking Mate und die Hersteller-App am besten vorher
beenden, damit nicht zwei Apps das Band steuern. Scan wiederholen:

```bash
Tools/BLEScan/scan.sh             # nur lauschen
```

```bash
Tools/BLEScan/scan.sh --connect   # verbinden und Rohdaten mitschneiden, ohne Steuerbefehle
```

## Zufälliger Ort

Der Würfel in der Leiste unten bringt dich sofort an einen zufälligen Ort der Welt, auch mitten im Lauf; der Lauf zählt
weiter. Unter der Straße stehen Land und Ort. Das Land fragt die App bei gesuchten Orten und unterwegs etwa jeden
Kilometer bei Apple ab.

## Schneller durch die Straßen

Einstellungen (⌘,) → Straßenansicht: Faktor 1 bis 5. Bei 5 sind 1 m auf dem Pad 5 m in der Straßenansicht. Distanz,
Schritte und Energie zählen weiter die echte Strecke; die Route auf der Karte im Verlauf ist entsprechend länger.

## Tastenkürzel

| Kürzel | Wirkung |
| --- | --- |
| ← ↑ → | an Kreuzungen abbiegen, wenn das Fenster vorn ist |
| ⌃⌥← ⌃⌥↑ ⌃⌥→ | dasselbe aus jeder anderen App |
| ⌃⌥Leertaste | Band starten / stoppen |
| ⌃⌥+ ⌃⌥− | Tempo um 0,5 km/h ändern |
| ⌃⌘F | Vollbild |

## Tests

```bash
swift test --package-path Packages/WalkCore
```

```bash
xcodegen generate && xcodebuild test -scheme WalkTheWorld -destination 'platform=macOS'
```
