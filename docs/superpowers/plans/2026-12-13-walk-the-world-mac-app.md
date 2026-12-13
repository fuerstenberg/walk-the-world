# Walk the World (Mac-App, Stufe 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Native macOS-App, die ein Sportstech sWalk Fold per Bluetooth verbindet und den Benutzer im Tempo seiner Schritte durch Google Street View laufen lässt, mit Profilen und Tracking.

**Architecture:** Die gesamte Logik ohne Oberfläche (Laufband-Protokolle, Bewegungslogik, Session-Zustände, Schätzwerte) liegt im Swift-Package `WalkCore` und wird mit `swift test` geprüft. Die App (SwiftUI) bindet `WalkCore` ein und ergänzt CoreBluetooth, eine `WKWebView` mit der Maps JavaScript API, SwiftData und die Bildschirme. Ein simuliertes Laufband erlaubt Entwicklung und Prüfung ohne Pad.

**Tech Stack:** Swift 6, SwiftUI, macOS 14+, CoreBluetooth, WKWebView + Google Maps JavaScript API (nur Street View), MapKit, SwiftData, XcodeGen (`project.yml`), SPM-Abhängigkeit `sindresorhus/KeyboardShortcuts`.

**Spec:** `docs/superpowers/specs/2026-12-13-walk-the-world-design.md` — vor jeder Aufgabe lesen. Stufe 2 (iPhone-Begleit-App) ist **nicht** Teil dieses Plans.

## Global Constraints

- macOS 14 oder neuer; Bundle-ID `biz.fuerstenberg.WalkTheWorld`; keine Sandbox, kein App Store, lokal aus Xcode gebaut.
- Von Google wird ausschließlich die SKU „Dynamic Street View“ genutzt: **genau ein** `StreetViewPanorama`-Objekt pro App-Lauf, Weitergehen per `setPano`. Keine Google-Karte, kein Google-Geocoding, kein Places.
- Ortssuche über Apples Ortssuche (`MKLocalSearch`), Verlaufskarte über MapKit.
- API-Schlüssel nur im Schlüsselbund (Service `biz.fuerstenberg.WalkTheWorld`, Account `google-maps-key`); nie im Code, nie im Repository.
- Google-Logo/Copyright in der Straßenansicht bleiben sichtbar; es werden keine Bilder gespeichert.
- Das Band startet nur auf ausdrückliche Benutzeraktion. Bei Verbindungsabbruch, Profilwechsel oder Beenden sendet die App keinen Steuerbefehl.
- Tempo-Schrittweite 0,5 km/h, Grenzen laut Gerät.
- Layout A: Leiste am unteren Rand, immer sichtbar, im Vollbild wie im Fenster.
- Oberflächentexte auf Deutsch, mit korrekten Umlauten.
- Commits: `git init` und Commits erst, nachdem René dem zugestimmt hat. Commit-Nachrichten enden mit `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.
- Testbefehl Logik: `swift test --package-path Packages/WalkCore`
- Baubefehl App: `xcodegen generate && xcodebuild -scheme WalkTheWorld -destination 'platform=macOS' build`

## Review Focus

1. **Kein oder ungültiger Google-Schlüssel:** Der Lauf-Bildschirm zeigt statt der Straße einen Hinweis mit Knopf „Einstellungen öffnen“; Pad-Werte, Steuerung und Tracking funktionieren trotzdem. → Task 7, Task 11.
2. **Kaputte oder zu kurze Bluetooth-Pakete:** Der Parser liefert `nil`, nichts stürzt ab, der letzte gültige Wert bleibt stehen. → Task 4.
3. **Internet weg oder Straßenbild lädt nicht während des Laufs:** Distanz wird weiter gezählt; das Guthaben bleibt erhalten und wird nachgeholt, sobald wieder Bilder kommen. → Task 6, Task 7.
4. **Zufallsort oder gesuchter Ort ohne Straßenbild:** bis zu 10 Versuche (Zufall) bzw. Meldung „Hier gibt es keine Straßenansicht“ (Suche); die App bleibt bedienbar. → Task 10.
5. **Bluetooth aus oder Zugriff verweigert:** Die Leiste zeigt den Zustand im Klartext („Bluetooth ist aus“, „Zugriff auf Bluetooth fehlt“) statt endlos „Suche …“. → Task 5, Task 11.

---

## File Structure

```
project.yml                                  XcodeGen-Projekt (App-Target + Package)
README.md                                    Einrichtung, Google-Schlüssel, Kostenlimit
Tools/BLEScan/Package.swift, Sources/BLEScan/main.swift   Scan-Werkzeug (Task 1)
Packages/WalkCore/Package.swift
Packages/WalkCore/Sources/WalkCore/
  Geo.swift                 Coordinate, Winkel- und Distanzrechnung
  Treadmill/Treadmill.swift           Protokoll, TreadmillSample, TreadmillStatus
  Treadmill/SimulatedTreadmill.swift  Laufband ohne Gerät
  Treadmill/FTMSCodec.swift           FTMS lesen/schreiben (Bytes)
  Treadmill/KingSmithCodec.swift      nur falls Task 1 es verlangt
  Navigation/Walker.swift             Meter-Guthaben, Wahl der Verbindung, Kreuzungen
  Tracking/Estimates.swift            Schritte, Kalorien
  Tracking/SessionTracker.swift       Session-Zustände, Distanz-Deltas
  Places/RandomPlaces.swift + Resources/places.json
Packages/WalkCore/Tests/WalkCoreTests/…      je Quelldatei eine Testdatei
App/WalkTheWorldApp.swift, App/AppModel.swift
App/Bluetooth/BluetoothTreadmill.swift       CoreBluetooth-Umsetzung von Treadmill
App/StreetView/streetview.html, StreetViewBridge.swift, StreetViewView.swift
App/Store/Models.swift, KeychainStore.swift
App/UI/ProfilePickerView.swift, StartLocationView.swift, WalkScreen.swift,
       StatsBar.swift, HistoryView.swift, SettingsView.swift
App/Hotkeys/Hotkeys.swift
```

---

### Task 1: Bluetooth-Scan des sWalk Fold (Protokoll klären)

**Wartepunkt:** René schaltet das Pad ein und beendet Walking Mate sowie die Hersteller-App.

**Files:**
- Create: `Tools/BLEScan/Package.swift`, `Tools/BLEScan/Sources/BLEScan/main.swift`
- Create: `docs/superpowers/specs/ble-scan-result.md`

- [ ] **Step 1:** Kommandozeilen-Werkzeug schreiben: scannt 15 s nach allen BLE-Geräten, verbindet sich mit jedem, dessen Name `sWalk`, `664`, `KS-`, `WalkingPad` oder `FS-` enthält oder das den Dienst `0x1826` bewirbt, und gibt alle Dienste und Merkmale (UUID, Eigenschaften read/write/notify/indicate) aus. Abonniert 10 s lang alle notify-Merkmale und gibt die Rohbytes hexadezimal aus.
- [ ] **Step 2:** Ausführen: `swift run --package-path Tools/BLEScan`. Beim ersten Lauf fragt macOS nach Bluetooth-Zugriff für das Terminal.
- [ ] **Step 3:** Ergebnis in `ble-scan-result.md` festhalten: Gerätename, Dienste, und die Entscheidung:
  - Dienst `0x1826` mit `0x2ACD` und `0x2AD9` vorhanden → **FTMS**; Task „KingSmith“ entfällt.
  - Dienst `FE00` mit `FE01`/`FE02` vorhanden → **KingSmith**; in Task 4 zusätzlich `KingSmithCodec` nach dem Muster von `FTMSCodec` umsetzen (Referenz: Open-Source-Projekt `ph4-walkingpad`).
  - Keines von beiden → anhalten und René das Scan-Ergebnis zeigen.
- [ ] **Step 4:** Commit `chore: add BLE scan tool and scan result`

### Task 2: Projektgerüst und Geo-Rechnung

**Files:**
- Create: `project.yml`, `App/WalkTheWorldApp.swift` (leeres Fenster „Walk the World“), `Packages/WalkCore/Package.swift`, `Packages/WalkCore/Sources/WalkCore/Geo.swift`, `Tests/WalkCoreTests/GeoTests.swift`, `.gitignore` (enthält `.superpowers/`, `*.xcodeproj`, `.build/`, `DerivedData/`)

**Interfaces — Produces:**
```swift
public struct Coordinate: Codable, Equatable, Sendable { public var lat: Double; public var lng: Double }
public enum Geo {
  public static func distance(_ a: Coordinate, _ b: Coordinate) -> Double        // Meter, Haversine
  public static func headingDelta(from: Double, to: Double) -> Double           // Grad, -180 … +180, + = rechts
}
```

- [ ] **Step 1: Tests schreiben**
```swift
#expect(abs(Geo.distance(.init(lat: 50.9747, lng: 10.3193), .init(lat: 50.9756, lng: 10.3193)) - 100) < 1)
#expect(Geo.headingDelta(from: 350, to: 10) == 20)
#expect(Geo.headingDelta(from: 10, to: 350) == -20)
#expect(Geo.headingDelta(from: 0, to: 180) == 180)
```
- [ ] **Step 2:** `swift test --package-path Packages/WalkCore` → FAIL (Geo fehlt)
- [ ] **Step 3:** `Geo` umsetzen; `project.yml` mit Target `WalkTheWorld` (macOS 14, Info.plist-Schlüssel `NSBluetoothAlwaysUsageDescription` = „Walk the World verbindet sich mit deinem Walking Pad.“), lokales Package `WalkCore`, SPM-Paket `KeyboardShortcuts`.
- [ ] **Step 4:** Tests → PASS; Baubefehl App → `BUILD SUCCEEDED`
- [ ] **Step 5:** Commit `feat: project skeleton and geo math`

### Task 3: Laufband-Schnittstelle und simuliertes Laufband

**Files:** Create `Treadmill/Treadmill.swift`, `Treadmill/SimulatedTreadmill.swift`, `Tests/…/SimulatedTreadmillTests.swift`

**Interfaces — Produces:**
```swift
public struct TreadmillSample: Equatable, Sendable {
  public var speedKmh: Double
  public var totalDistanceM: Double?   // Zähler des Geräts
  public var steps: Int?
  public var kcal: Double?
  public var elapsedS: Int?
  public var timestamp: Date
}
public enum TreadmillStatus: Equatable, Sendable {
  case bluetoothOff, unauthorized, searching, connecting, connected(name: String), disconnected
}
public struct SpeedRange: Equatable, Sendable { public var minKmh, maxKmh, stepKmh: Double }
public protocol Treadmill: AnyObject {
  var status: AsyncStream<TreadmillStatus> { get }
  var samples: AsyncStream<TreadmillSample> { get }
  var speedRange: SpeedRange { get }            // Standard 0.5 … 6.0, Schritt 0.5
  func connect()
  func start() async throws
  func stop() async throws
  func setSpeed(kmh: Double) async throws       // wird auf speedRange begrenzt
}
public final class SimulatedTreadmill: Treadmill {
  public init(tick: Duration = .seconds(1), clock: any Clock<Duration> = ContinuousClock())
}
```

- [ ] **Step 1: Tests** (mit Testuhr): nach `start()` und `setSpeed(kmh: 3.6)` liefern 10 Ticks à 1 s `totalDistanceM == 10` (±0.01); `setSpeed(kmh: 99)` ergibt `speedKmh == 6.0`; nach `stop()` ist `speedKmh == 0` und `totalDistanceM` steigt nicht mehr; ohne `start()` bleibt `speedKmh == 0`.
- [ ] **Step 2:** Tests → FAIL
- [ ] **Step 3:** Umsetzen
- [ ] **Step 4:** Tests → PASS
- [ ] **Step 5:** Commit `feat: treadmill protocol and simulated treadmill`

### Task 4: FTMS-Codec

**Files:** Create `Treadmill/FTMSCodec.swift`, `Tests/…/FTMSCodecTests.swift`

Vor dem Umsetzen die Feldreihenfolge gegen die FTMS-Spezifikation 1.0 (Treadmill Data `0x2ACD`, Control Point `0x2AD9`, Supported Speed Range `0x2AD4`) und gegen die Rohbytes aus `ble-scan-result.md` prüfen. Erwartete Reihenfolge nach den 2 Flag-Bytes (little endian): Tempo uint16 ×0,01 km/h (wenn Bit 0 = 0) · Bit 1 Durchschnittstempo uint16 · Bit 2 Distanz uint24 m · Bit 3 Steigung sint16 + Winkel sint16 · Bit 4 Höhe + uint16, − uint16 · Bit 5 Pace uint8 · Bit 6 Durchschnitts-Pace uint8 · Bit 7 Energie gesamt uint16 kcal, pro Stunde uint16, pro Minute uint8 · Bit 8 Puls uint8 · Bit 9 MET uint8 · Bit 10 Laufzeit uint16 s · Bit 11 Restzeit uint16 · Bit 12 Kraft sint16 + Leistung sint16.

**Interfaces — Produces:**
```swift
public enum FTMSCodec {
  public static func parseTreadmillData(_ data: Data, at: Date) -> TreadmillSample?
  public static func parseSpeedRange(_ data: Data) -> SpeedRange?
  public static let requestControl = Data([0x00])
  public static let startOrResume  = Data([0x07])
  public static let stop           = Data([0x08, 0x01])
  public static func setTargetSpeed(kmh: Double) -> Data     // [0x02, lo, hi] in 0,01 km/h
}
```

- [ ] **Step 1: Tests**
```swift
// Flags 0x0484 = Distanz + Energie + Laufzeit
let d = Data([0x84,0x04, 0x5E,0x01, 0xF8,0x07,0x00, 0x70,0x00, 0x00,0x00, 0x00, 0x7D,0x08])
let s = FTMSCodec.parseTreadmillData(d, at: .now)!
#expect(s.speedKmh == 3.5); #expect(s.totalDistanceM == 2040)
#expect(s.kcal == 112);     #expect(s.elapsedS == 2173)
#expect(FTMSCodec.parseTreadmillData(Data([0x84]), at: .now) == nil)              // zu kurz
#expect(FTMSCodec.parseTreadmillData(Data([0x84,0x04,0x5E]), at: .now) == nil)    // abgeschnitten
#expect(FTMSCodec.parseTreadmillData(Data(), at: .now) == nil)
#expect(FTMSCodec.setTargetSpeed(kmh: 3.5) == Data([0x02, 0x5E, 0x01]))
#expect(FTMSCodec.parseSpeedRange(Data([0x32,0x00, 0x58,0x02, 0x0A,0x00])) == SpeedRange(minKmh: 0.5, maxKmh: 6.0, stepKmh: 0.1))
```
Zusätzlich ein Test mit einem echten Paket aus `ble-scan-result.md`.
- [ ] **Step 2:** Tests → FAIL
- [ ] **Step 3:** Umsetzen (falls Task 1 „KingSmith“ ergab: `KingSmithCodec` mit denselben vier Fähigkeiten und eigenen Tests aus den gescannten Rohbytes)
- [ ] **Step 4:** Tests → PASS
- [ ] **Step 5:** Commit `feat: FTMS codec`

### Task 5: Bluetooth-Laufband am echten Gerät

**Wartepunkt:** Pad eingeschaltet, Walking Mate beendet, René steht **nicht** auf dem Band beim ersten Steuertest.

**Files:** Create `App/Bluetooth/BluetoothTreadmill.swift`; Modify `App/WalkTheWorldApp.swift` (vorläufige Testansicht)

**Interfaces — Consumes:** `Treadmill`, `FTMSCodec` (bzw. `KingSmithCodec`). **Produces:** `final class BluetoothTreadmill: NSObject, Treadmill` mit `init()`.

- [ ] **Step 1:** Umsetzen: `CBCentralManager`; Zustände `poweredOff → .bluetoothOff`, `unauthorized → .unauthorized`; Scan nach dem in Task 1 gefundenen Dienst; gemerktes Gerät (UUID in `UserDefaults` `treadmillPeripheralID`) bevorzugen; bei Trennung automatisch erneut verbinden, **ohne** Steuerbefehl; vor dem ersten Steuerbefehl `requestControl`; `speedRange` aus `0x2AD4` lesen, sonst Standard.
- [ ] **Step 2:** Vorläufige Testansicht: Status, letztes `TreadmillSample`, Knöpfe Start / Stopp / − / +.
- [ ] **Step 3: Prüfung am Gerät** (App starten): Status wird „Verbunden“; Band per Fernbedienung starten → Tempo und Distanz laufen in der Ansicht mit; „+“ erhöht das Bandtempo um 0,5 km/h; „Stopp“ hält das Band an; Bluetooth am Mac aus → „Bluetooth ist aus“; wieder an → verbindet neu, Band behält sein Tempo.
- [ ] **Step 4:** Abweichungen (z. B. Gerät meldet keine Distanz oder keine Schritte) in `ble-scan-result.md` nachtragen.
- [ ] **Step 5:** Commit `feat: bluetooth treadmill`

### Task 6: Bewegungslogik (Walker)

**Files:** Create `Navigation/Walker.swift`, `Tests/…/WalkerTests.swift`

**Interfaces — Produces:**
```swift
public struct PanoLink: Codable, Equatable, Sendable { public var panoID: String; public var heading: Double }
public struct PanoNode: Codable, Equatable, Sendable {
  public var panoID: String; public var coordinate: Coordinate
  public var links: [PanoLink]; public var description: String?
}
public enum Turn: String, Sendable { case left, straight, right }
public struct Walker: Sendable {
  public static let nominalStepM = 10.0      // ab diesem Guthaben wird weitergegangen
  public static let forwardConeDeg = 100.0   // Verbindungen innerhalb ±100° gelten als „nach vorn“
  public static let straightToleranceDeg = 30.0
  public private(set) var heading: Double
  public private(set) var budgetM: Double
  public var pendingTurn: Turn?
  public init(heading: Double, budgetM: Double = 0)
  public mutating func credit(_ meters: Double)                    // negative Werte ignorieren
  public func options(at node: PanoNode) -> [Turn: PanoLink]
  public func isIntersection(_ node: PanoNode) -> Bool             // options.count >= 2
  public func nextLink(at node: PanoNode) -> PanoLink?             // nil, wenn budgetM < nominalStepM oder keine Links
  public mutating func didMove(from: PanoNode, to: PanoNode, via: PanoLink)
}
```
Regeln: `delta = Geo.headingDelta(from: heading, to: link.heading)`. `straight` = Link nach vorn mit kleinstem `|delta|`, sofern `|delta| <= 30`. `left` = Link nach vorn mit `delta < -30` (bei mehreren der mit kleinstem `|delta|`), `right` entsprechend `> 30`. `nextLink`: `pendingTurn`, falls dafür eine Option existiert; sonst `straight`; sonst der Link nach vorn mit kleinstem `|delta|`; gibt es keinen nach vorn, der Link mit kleinstem `|delta|` überhaupt (Umdrehen). `didMove`: `budgetM -= Geo.distance(from, to)` (darf negativ werden), `heading = via.heading`, `pendingTurn = nil`.

- [ ] **Step 1: Tests**
  - `nextLink` ist `nil` bei `budgetM == 9.9`, liefert einen Link bei `10`.
  - Heading 0, Links 5°/90°/270°/180°: `options` = straight→5°, right→90°, left→270°; `isIntersection == true`; ohne `pendingTurn` wird 5° gewählt, mit `.left` 270°.
  - Heading 0, Links nur 180°: `nextLink` = 180° (Sackgasse, Umdrehen), `isIntersection == false`.
  - Heading 0, Links 60° und 180°: `nextLink` = 60° (leichte Kurve, keine Kreuzung).
  - `pendingTurn = .right` ohne rechte Option → geradeaus.
  - `didMove` über 12 m bei Guthaben 10 → `budgetM ≈ -2`, `pendingTurn == nil`.
  - Knoten ohne Links → `nil`; `credit(-5)` ändert nichts.
  - **Review Focus 3:** `credit` 500 m ohne `didMove` → Guthaben bleibt 500; danach liefert `nextLink` wiederholt Links, bis das Guthaben unter 10 fällt.
- [ ] **Step 2:** Tests → FAIL
- [ ] **Step 3:** Umsetzen
- [ ] **Step 4:** Tests → PASS
- [ ] **Step 5:** Commit `feat: walker navigation logic`

### Task 7: Straßenansicht (Web-Ansicht + Brücke) und Abrechnungsprüfung

**Wartepunkt:** René legt nach `README.md` einen Google-Maps-Schlüssel an (Maps JavaScript API aktiviert, Tageslimit gesetzt) und trägt ihn ein.

**Files:** Create `App/StreetView/streetview.html`, `StreetViewBridge.swift`, `StreetViewView.swift`, `App/Store/KeychainStore.swift`, `README.md`

**Interfaces — Produces:**
```swift
enum KeychainStore { static func googleKey() -> String?; static func setGoogleKey(_ key: String?) }
enum StreetViewEvent { case ready, pano(PanoNode), notFound, failed(String) }   // failed: "auth", "network", …
@MainActor final class StreetViewBridge: NSObject, ObservableObject {
  let webView: WKWebView
  var events: AsyncStream<StreetViewEvent> { get }
  func load(apiKey: String)                       // lädt streetview.html, erzeugt das EINE Panorama-Objekt
  func jump(to: Coordinate, heading: Double?)     // nächstes Außen-Straßenbild im Umkreis von 100 m
  func step(to link: PanoLink)                    // setPano + Blick auf link.heading
  func lookAhead(heading: Double)
}
struct StreetViewView: NSViewRepresentable        // zeigt bridge.webView
```
JavaScript-Seite: `StreetViewService.getPanorama({location, radius: 100, source: OUTDOOR, preference: NEAREST})`; bei `pano_changed`/`links_changed` Nachricht `pano` mit `panoID`, `lat`, `lng`, `links[{panoID, heading}]`, `description`; `gm_authFailure` → `failed("auth")`; Bedienelemente von Google aus (`linksControl`, `addressControl`, `panControl`, `zoomControl`, `fullscreenControl` = false), Klick-Navigation aus (`clickToGo: false`), Ziehen mit der Maus an; 5 s nach dem letzten `pov_changed` durch den Benutzer dreht der Blick zurück auf die zuletzt per `step`/`lookAhead` gesetzte Richtung.

- [ ] **Step 1:** `KeychainStore`, HTML, Brücke und View umsetzen; `README.md` mit Anleitung: Google-Cloud-Projekt, Abrechnungskonto, „Maps JavaScript API“ aktivieren, Schlüssel erzeugen, unter „Kontingente“ ein Tageslimit setzen, Budgetalarm bei 1 €.
- [ ] **Step 2:** Vorläufige Ansicht: `jump` nach Lissabon (38.7108, -9.1390), Knopf „Schritt“, der `Walker.nextLink` mit künstlichem Guthaben nutzt und `step` aufruft.
- [ ] **Step 3: Prüfung in der App:** Straße erscheint; 20 × „Schritt“ läuft die Straße entlang, Blick folgt; mit der Maus umsehen, nach 5 s dreht der Blick zurück; ohne Schlüssel bzw. mit falschem Schlüssel kommt `failed("auth")` und kein Absturz (**Review Focus 1**); WLAN aus → `step` führt zu `failed("network")` oder bleibt ohne `pano`-Ereignis, App bleibt bedienbar (**Review Focus 3**).
- [ ] **Step 4: Abrechnungsprüfung:** mit `SimulatedTreadmill` bei 5 km/h 30 Minuten laufen lassen (ca. 250 Schritte). Am Folgetag in der Google Cloud Console unter „APIs & Dienste → Maps JavaScript API → Messwerte“ die Zahl der abgerechneten „Dynamic Street View“-Ereignisse ablesen. Erwartet: 1 pro App-Start. **Liegt sie in der Größenordnung der Schritte, anhalten und René informieren** (Konzept, Risiko 3). Ergebnis in `README.md` notieren.
- [ ] **Step 5:** Commit `feat: street view bridge`

### Task 8: Schätzwerte und Session-Zustände

**Files:** Create `Tracking/Estimates.swift`, `Tracking/SessionTracker.swift`, Tests dazu

**Interfaces — Produces:**
```swift
public enum Estimates {
  public static func stepLengthM(heightCm: Double?) -> Double                 // heightCm × 0.415 / 100; ohne Angabe 0.70
  public static func steps(distanceM: Double, heightCm: Double?) -> Int
  public static func kcal(speedKmh: Double, seconds: Double, weightKg: Double?) -> Double
  // MET × kg × Stunden; ohne Gewicht 75 kg; MET: <3.2 km/h 2.8 · <4.8 3.5 · <6.4 5.0 · sonst 6.3
}
public struct SessionTotals: Equatable, Sendable { public var distanceM, kcal, durationS: Double; public var steps: Int }
public enum TrackerEvent: Equatable, Sendable { case started, ended }
public struct SessionTracker: Sendable {
  public static let pauseThresholdS: TimeInterval = 300
  public private(set) var totals: SessionTotals
  public private(set) var isActive: Bool
  public private(set) var lastActivity: Date?
  public init(heightCm: Double?, weightKg: Double?, resuming: SessionTotals? = nil, lastActivity: Date? = nil)
  /// Liefert die neu gelaufenen Meter und ggf. ein Ereignis.
  public mutating func ingest(_ s: TreadmillSample) -> (deltaM: Double, event: TrackerEvent?)
  public mutating func end() -> TrackerEvent?
  public static func canResume(lastActivity: Date, now: Date) -> Bool          // ≤ 300 s
}
```
Regeln: Session beginnt beim ersten Sample mit `speedKmh > 0`. Delta: liegt `totalDistanceM` vor, dann Differenz zum letzten Zählerstand; ist der Zähler kleiner als zuvor (Reset), Delta 0 und neu aufsetzen. Liegt er nicht vor: `speedKmh / 3.6 × dt`, `dt` auf höchstens 5 s begrenzt. Das erste Sample setzt nur den Bezugspunkt. Schritte/Kalorien: Gerätewerte als Differenz, sonst `Estimates`. `durationS` zählt nur Zeit mit `speedKmh > 0`. Steht das Band länger als 300 s → `.ended`.

- [ ] **Step 1: Tests**
  - `Estimates.stepLengthM(heightCm: 180) == 0.747`; `steps(distanceM: 747, heightCm: 180) == 1000`; `kcal(speedKmh: 3.5, seconds: 3600, weightKg: 80) == 280`.
  - Zähler 100 → 110 → 125: Deltas 0, 10, 15; erstes Sample mit Tempo > 0 liefert `.started`.
  - **Verbindungslücke:** Zähler 125, 90 s Pause, dann 260 → Delta 135 (wird gutgeschrieben).
  - **Zähler-Reset:** 260 → 3 → 8: Deltas 0, 5.
  - Ohne Zähler, 3,6 km/h, Samples im Abstand 1 s → Delta 1.0; Abstand 60 s → Delta 5.0 (Begrenzung).
  - Tempo 0 über 301 s → `.ended`; über 299 s kein Ereignis, danach läuft dieselbe Session weiter.
  - `canResume` bei 300 s `true`, bei 301 s `false`.
- [ ] **Step 2:** Tests → FAIL
- [ ] **Step 3:** Umsetzen
- [ ] **Step 4:** Tests → PASS
- [ ] **Step 5:** Commit `feat: estimates and session tracker`

### Task 9: Speicher (Profile und Sessions)

**Files:** Create `App/Store/Models.swift`; Test-Target `WalkTheWorldTests/StoreTests.swift` (in `project.yml` ergänzen)

**Interfaces — Produces (SwiftData):**
```swift
@Model final class Profile {
  @Attribute(.unique) var id: UUID
  var name: String; var colorHex: String
  var heightCm: Double?; var weightKg: Double?
  var lastLat: Double?; var lastLng: Double?; var lastHeading: Double?; var lastPlaceName: String?
  var createdAt: Date
  @Relationship(deleteRule: .cascade, inverse: \WalkSession.profile) var sessions: [WalkSession]
}
@Model final class WalkSession {
  @Attribute(.unique) var id: UUID          // stabile ID für Stufe 2
  var profile: Profile?
  var startedAt: Date; var endedAt: Date?; var lastActivityAt: Date
  var distanceM: Double; var steps: Int; var kcal: Double; var durationS: Double
  var startLat: Double?; var startLng: Double?; var placeName: String?
  var trackData: Data                        // JSON-kodiertes [Coordinate]
  var track: [Coordinate] { get set }        // berechnet aus trackData
}
```

- [ ] **Step 1: Tests** (In-Memory-Container): Profil mit zwei Sessions anlegen, neu laden → Summe `distanceM` stimmt; `track` mit 3 Koordinaten übersteht Speichern/Laden; Profil löschen entfernt seine Sessions; zwei Profile sehen jeweils nur ihre eigenen Sessions.
- [ ] **Step 2:** `xcodebuild test -scheme WalkTheWorld -destination 'platform=macOS'` → FAIL
- [ ] **Step 3:** Umsetzen
- [ ] **Step 4:** Tests → PASS
- [ ] **Step 5:** Commit `feat: persistence for profiles and sessions`

### Task 10: Profilwahl, Zufallsorte und Startort

**Files:** Create `Places/RandomPlaces.swift`, `Resources/places.json`, `Tests/…/RandomPlacesTests.swift`, `App/AppModel.swift`, `App/UI/ProfilePickerView.swift`, `App/UI/StartLocationView.swift`

**Interfaces — Produces:**
```swift
public struct Place: Codable, Equatable, Sendable { public var name: String; public var country: String; public var continent: String; public var coordinate: Coordinate }
public enum RandomPlaces {
  public static let all: [Place]                                   // aus places.json, mindestens 200
  public static func pick(using rng: inout some RandomNumberGenerator, excluding: Set<String> = []) -> Place?
}
@MainActor @Observable final class AppModel {
  var activeProfile: Profile?
  var treadmill: any Treadmill            // BluetoothTreadmill, oder SimulatedTreadmill bei Startargument --simulate
  let streetView: StreetViewBridge
  func select(_ profile: Profile)         // beendet eine laufende Session des vorherigen Profils
  func startWalk(at start: StartChoice) async -> StartResult
}
enum StartChoice { case resume, place(Coordinate, name: String), random }
enum StartResult { case ok, noCoverage, noKey }
```
`places.json`: ≥ 200 Einträge, alle sechs bewohnten Kontinente, jeweils Straßen mit bekannter Street-View-Abdeckung (Innenstädte, Promenaden, Landstraßen).

- [ ] **Step 1: Tests** `RandomPlaces.all.count >= 200`; alle Koordinaten gültig (lat −90…90, lng −180…180); Namen eindeutig; `Set(all.map(\.continent)).count >= 6`; `pick` mit `excluding` = alle Namen liefert `nil`; mit festem Zufallsgenerator deterministisch.
- [ ] **Step 2:** Tests → FAIL
- [ ] **Step 3:** `RandomPlaces` und `places.json` umsetzen → Tests PASS
- [ ] **Step 4:** Oberfläche umsetzen:
  - Profilwahl: Kacheln (Name, Farbe), „Profil anlegen“ (Name, Farbe, optional Größe und Gewicht). Läuft das Band ohne gewähltes Profil: Hinweis „Band läuft – bitte Profil wählen“.
  - Startort: „Weiterlaufen“ vorausgewählt mit `lastPlaceName` (bei neuem Profil ausgegraut); „Ort suchen“ mit `MKLocalSearch` und Trefferliste; „Zufall“.
  - `startWalk(.random)`: bis zu 10 Orte versuchen, bis `StreetViewEvent.pano` kommt; danach `.noCoverage` → Meldung „Kein Ort mit Straßenansicht gefunden. Bitte noch einmal versuchen.“ (**Review Focus 4**)
  - `startWalk(.place)` ohne Treffer: „Hier gibt es keine Straßenansicht.“; Auswahl bleibt offen.
- [ ] **Step 5: Prüfung in der App** (`--simulate`): Profil „René“ anlegen; „Zufall“ dreimal → drei verschiedene Orte; Suche „Eisenach Markt“ → Straße erscheint; Suche „Nordpol“ → Meldung, kein Absturz.
- [ ] **Step 6:** Commit `feat: profiles, random places and start location`

### Task 11: Lauf-Bildschirm mit Leiste, Vollbild und Tracking-Anbindung

**Files:** Create `App/UI/WalkScreen.swift`, `App/UI/StatsBar.swift`; Modify `App/AppModel.swift`, `App/WalkTheWorldApp.swift`

**Interfaces — Consumes:** `Walker`, `SessionTracker`, `StreetViewBridge`, `Treadmill`, `Profile`, `WalkSession`.
**Produces (AppModel):** `func turn(_ t: Turn)`, `func toggleBelt() async`, `func changeSpeed(by: Double) async`, `var walker: Walker`, `var totals: SessionTotals`, `var currentNode: PanoNode?`, `var status: TreadmillStatus`, `var streetViewProblem: String?`.

Ablauf in `AppModel`: jedes `TreadmillSample` → `SessionTracker.ingest` → `walker.credit(deltaM)`. Eine Schleife prüft alle 0,7 s `walker.nextLink(at: currentNode)` und ruft `streetView.step`; beim `pano`-Ereignis `walker.didMove`, Koordinate an `session.track` anhängen. Speichern: Session und `profile.last…` alle 5 s und bei jedem Ereignis `.ended`. Bei `.started` neue `WalkSession` oder Fortsetzen der offenen, falls `SessionTracker.canResume`. Während einer aktiven Session hält `ProcessInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated])` den Bildschirm wach.

Leiste (Layout A, von links): Tempo · Distanz · Dauer · Schritte · Energie · 📍 Ort (`currentNode.description`, sonst `placeName`) · Profilpunkt (Klick → Startort/Profil/Verlauf) · − ▶/■ +. Zahlenformat deutsch („2,04 km“, „3,5 km/h“, „00:36:13“, „2.491“). Verbindungszustand links in der Leiste im Klartext: „Bluetooth ist aus“, „Zugriff auf Bluetooth fehlt“, „Suche Pad …“, „Verbinde …“, „Verbunden“, „Verbindung verloren – verbinde neu …“ (**Review Focus 5**). Über der Leiste erscheinen ↰ ↑ ↱ nur, wenn `walker.isIntersection(currentNode)`; die vorgewählte Richtung ist hervorgehoben. Pfeiltasten ←/→/↑ bei fokussiertem Fenster rufen `turn`. `streetViewProblem` gesetzt → statt Straße ein Hinweis mit Knopf „Einstellungen öffnen“, Leiste funktioniert weiter (**Review Focus 1**). Vollbild über den grünen Fensterknopf und ⌃⌘F.

- [ ] **Step 1:** Umsetzen
- [ ] **Step 2: Prüfung mit `--simulate`:** Start → Band läuft mit 3,5 km/h → Straße bewegt sich etwa alle 10 s ein Bild weiter; „+“ zweimal → 4,5 km/h, Bild wechselt schneller; an einer Kreuzung ← drücken → biegt links ab; Stopp → Bild steht, Werte stehen; App beenden und neu starten, „Weiterlaufen“ → gleicher Ort, gleiche Blickrichtung, Session wird fortgesetzt (innerhalb 5 min); Schlüssel im Schlüsselbund löschen → Hinweis statt Straße, Distanz zählt weiter; Vollbild und Fenster zeigen dieselbe Leiste.
- [ ] **Step 3: Prüfung am echten Pad** (Wartepunkt René): 5 Minuten laufen; Distanz in der Leiste stimmt mit der Anzeige des Pads überein (±20 m); Bluetooth am Mac 30 s ausschalten und wieder an → Distanz wird nachgetragen und die Straße holt auf; Band bleibt dabei in seinem Tempo.
- [ ] **Step 4:** Commit `feat: walk screen with stats bar and tracking`

### Task 12: Globale Tastenkürzel und Einstellungen

**Files:** Create `App/Hotkeys/Hotkeys.swift`, `App/UI/SettingsView.swift`; Modify `App/WalkTheWorldApp.swift`

**Interfaces:** `KeyboardShortcuts.Name`: `.turnLeft` (⌃⌥←), `.turnRight` (⌃⌥→), `.goStraight` (⌃⌥↑), `.toggleBelt` (⌃⌥Leertaste), `.speedUp` (⌃⌥+), `.speedDown` (⌃⌥−). Jedes ruft die passende `AppModel`-Methode aus Task 11.

- [ ] **Step 1:** Umsetzen. Einstellungen (⌘,): Google-Schlüssel (sicheres Feld, speichert in `KeychainStore`, lädt die Straßenansicht neu), Tastenkürzel (Recorder von `KeyboardShortcuts`), Pad („Verbunden mit …“, Knopf „Pad vergessen“ löscht `treadmillPeripheralID`), Profile (umbenennen, Größe/Gewicht, löschen mit Rückfrage).
- [ ] **Step 2: Prüfung:** Während eine andere App im Vordergrund ist: ⌃⌥+ erhöht das Tempo, ⌃⌥Leertaste stoppt und startet, ⌃⌥← wählt an einer Kreuzung links vor. Einfache Pfeiltasten in der anderen App bleiben unberührt. Kürzel in den Einstellungen ändern → neue Belegung wirkt sofort.
- [ ] **Step 3:** Commit `feat: global hotkeys and settings`

### Task 13: Verlauf

**Files:** Create `App/UI/HistoryView.swift`; Test `WalkTheWorldTests/HistoryTests.swift`

**Interfaces — Produces:** `struct ProfileTotals { var distanceM, kcal, durationS: Double; var steps: Int; var sessionCount: Int }`, `extension Profile { var totals: ProfileTotals }`.

- [ ] **Step 1: Test:** Profil mit Sessions 1200 m / 800 m → `totals.distanceM == 2000`, `sessionCount == 2`; Profil ohne Sessions → alles 0.
- [ ] **Step 2:** Test → FAIL
- [ ] **Step 3:** Umsetzen: Kopf mit Gesamtwerten; Liste der Sessions (Datum, Ort, Distanz, Dauer), neueste zuerst; Auswahl zeigt die Strecke als Linie auf einer MapKit-Karte, ohne Auswahl alle Strecken. Leerer Zustand: „Noch keine Läufe. Stell dich aufs Band und los.“
- [ ] **Step 4:** Test → PASS; Prüfung: nach zwei simulierten Läufen an verschiedenen Orten erscheinen beide mit Linie; zweites Profil zeigt leeren Zustand.
- [ ] **Step 5:** Commit `feat: history with map`

### Task 14: Gesamtprüfung

- [ ] **Step 1:** `swift test --package-path Packages/WalkCore` und `xcodebuild test -scheme WalkTheWorld -destination 'platform=macOS'` → alles PASS.
- [ ] **Step 2:** Durchlauf am echten Pad nach dem Konzept (Wartepunkt René): Profil wählen → Zufall → 10 Minuten laufen, dabei in einer anderen App arbeiten und per Kürzel einmal abbiegen und das Tempo ändern → stoppen → Verlauf zeigt die Session mit plausibler Distanz und Strecke → zweites Profil anlegen und kurz laufen → Profile haben getrennte Standorte und Werte.
- [ ] **Step 3:** Jede Zeile der Abschnitte „Ziele“ und „Anti-Ziele“ im Konzept abhaken; Abweichungen in `README.md` unter „Bekannte Einschränkungen“ festhalten und René nennen.
- [ ] **Step 4:** `README.md` vervollständigen (Bauen, Starten, `--simulate`, Google-Schlüssel, Kostenlimit, Ergebnis der Abrechnungsprüfung).
- [ ] **Step 5:** Commit `docs: readme and final verification`
