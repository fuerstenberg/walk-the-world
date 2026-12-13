# Walk the World – Konzept

Stand: 13.12.2026

## Absicht

René hat ein Walking Pad (Sportstech sWalk Fold) unter dem Schreibtisch und nutzt es kaum noch.
Er läuft, während er am Mac arbeitet. Auf einem zweiten Monitor soll dabei eine Straßenansicht
laufen, durch die er sich im Tempo seiner echten Schritte bewegt – an beliebigen Orten der Welt.
Das soll ihn (und die Familie) wieder regelmäßig aufs Pad bringen.

Vorbild für Bedienung und Umfang ist die Mac-App Walking Mate (https://walkingmate.zendit.fi):
Bluetooth-Verbindung zum Pad, Live-Werte, Steuerung der Geschwindigkeit.
Neu ist die Straßenansicht als Hauptbild, mehrere Benutzer und ein sauberer Weg zu Apple Health.

## Ziele

- Native macOS-App, die das Pad per Bluetooth verbindet, Werte anzeigt und das Tempo steuert.
- Google Street View füllt das Fenster; die Ansicht bewegt sich so weit, wie tatsächlich gelaufen wurde.
- Vollbild und normaler Fenstermodus.
- Startort: weiterlaufen, wo man aufgehört hat (Standard) / Ort suchen / Zufall.
- An Kreuzungen geht es ohne Eingabe geradeaus; per Pfeiltaste kann man abbiegen.
- Mehrere Benutzerprofile mit je eigenem Standort, eigenen Sessions, eigener Statistik.
- Alles wird getrackt: pro Session und als Gesamtwerte.
- Stufe 2: iPhone-Begleit-App, die Sessions eines Profils in das Apple Health dieser Person schreibt.

## Nicht-Ziele

- Feste Routen von A nach B (mögliche spätere Ausbaustufe).
- Meilenstein-Benachrichtigungen, CSV-Export, Menüleisten-Symbol.
- Vollwertige iPhone/iPad-App mit eigener Straßenansicht.
- Konten, Cloud-Speicherung, Ranglisten.
- Unterstützung anderer Laufbänder als des sWalk Fold wird nicht gezielt getestet
  (fällt bei FTMS aber weitgehend von selbst ab).

## Anti-Ziele (wäre ein Fehlschlag, auch wenn es technisch läuft)

- Die App lenkt beim Arbeiten ab oder verlangt regelmäßig Eingaben.
- Es entstehen unbemerkt Google-Kosten.
- Das Band bewegt sich, ohne dass der Benutzer es ausgelöst hat, oder ändert unerwartet das Tempo.
- Gelaufene Strecke geht verloren (Absturz, Verbindungsabbruch, Mac schläft ein).

## Rahmenbedingungen

- **Gerät:** Sportstech sWalk Fold (Bluetooth-Name vermutlich mit „664“). Läuft mit Walking Mate,
  das das KingSmith-Protokoll und den offenen Standard FTMS unterstützt. Welches der beiden das
  sWalk Fold spricht, ist nicht öffentlich dokumentiert → erster Bauschritt ist ein Scan des Geräts.
- **Bluetooth erlaubt nur eine Verbindung:** Walking Mate und die Hersteller-App müssen getrennt sein.
- **Apple Health:** Mac-Apps können nicht in Health schreiben. Deshalb Stufe 2 über das iPhone.
- **Google Street View:** Maps JavaScript API, SKU „Dynamic Street View“. Abgerechnet wird pro
  erzeugtem Panorama-Objekt; 5.000 pro Monat frei, danach 14 $ pro 1.000
  (https://developers.google.com/maps/billing-and-pricing/sku-details/maps).
  Annahme: Weitergehen innerhalb desselben Panorama-Objekts (`setPano`) kostet nichts.
  Das ist nicht ausdrücklich dokumentiert und wird früh mit echtem Schlüssel im Nutzungsbericht geprüft.
- **Google-Nutzungsbedingungen:** Google-Logo/Copyright in der Ansicht bleiben sichtbar;
  Bilder werden nicht gespeichert. Gespeichert werden nur eigene Positionen (Koordinaten, Blickrichtung).
- **Apple Look Around** wurde verworfen: lässt sich in eigenen Apps nicht programmgesteuert
  schrittweise bewegen, lückenhafte Abdeckung.

## Ansätze

**A – Nur Mac-App, ohne Health.** Schnellster Weg, Health bleibt außen vor.

**B – Mac-App, danach schlanke iPhone-Begleit-App für Health (gewählt).**
Die Mac-App ist allein voll nutzbar. Die Begleit-App holt später die Sessions *eines* Profils ab
und schreibt sie in das Health dieser Person. Jedes Familienmitglied koppelt sein eigenes iPhone.
Gewählt, weil René beim Arbeiten am Mac läuft (zweiter Monitor, Tastatur) und Health so auch für
mehrere Personen funktioniert.

**C – Mac-App plus vollwertige iPhone/iPad-App.** Etwa doppelter Oberflächen-Aufwand, für Renés
Alltag ohne Nutzen.

Verworfen: reine iPhone-App mit AirPlay auf den Mac (kein Fenstermodus, keine Mac-Tastatur);
Browser-App mit Web Bluetooth (globale Tastenkürzel und stabile Hintergrundverbindung schwach).

## Was René entschieden hat

- Google Street View statt Apple Look Around.
- Vollbild **und** Fenstermodus.
- Mehrere Benutzer.
- Kreuzungen: geradeaus als Standard, Abbiegen optional per Pfeiltaste.
- Ansatz B.
- Bildschirm-Layout A: eine Leiste am unteren Rand, immer sichtbar
  (Mockup: `.superpowers/brainstorm/45951-1797122623/content/lauf-bildschirm.html`).
- Funktionsumfang wie unten beschrieben (von Claude vorgeschlagen, von René bestätigt).

## Stufe 1: Mac-App

### Bildschirme

1. **Profilwahl** (beim Start): Kacheln mit Name und Farbe, „Profil anlegen“. Kein Passwort.
   Profil: Name, Farbe, optional Größe und Gewicht.
2. **Startort** (nach Profilwahl, und jederzeit aus der Leiste erreichbar):
   „Weiterlaufen“ (vorausgewählt, zeigt letzten Ort) · „Ort suchen“ (Adresse/Stadt) · „Zufall“.
3. **Lauf-Bildschirm:** Straßenansicht füllt das Fenster. Leiste unten:

   ```
   ┌──────────────────────────────────────────────────────────────────────────┐
   │                         Straßenansicht                                    │
   │                    ↰        ↑        ↱      (nur vor Kreuzungen)          │
   │ ┌──────────────────────────────────────────────────────────────────────┐ │
   │ │ 3,5 km/h  2,04 km  00:36:13  2.491   112 kcal  📍 Rua Augusta   − ▶ + │ │
   │ │ Tempo     Distanz  Dauer     Schritte Energie     Lissabon            │ │
   │ └──────────────────────────────────────────────────────────────────────┘ │
   └──────────────────────────────────────────────────────────────────────────┘
   ```
4. **Verlauf** (pro Profil): Gesamtwerte, Liste der Sessions, Karte mit den gelaufenen Wegen.
5. **Einstellungen:** Google-API-Schlüssel, Tastenkürzel, Pad koppeln/vergessen, Profile verwalten.

### Bewegung durch die Straßenansicht

- Gelaufene Meter kommen vom Pad (gemeldete Distanz; ersatzweise Tempo × Zeit).
- Die App hält ein „Meter-Guthaben“. Sobald es für den Abstand zum nächsten Straßenbild reicht,
  wechselt sie dorthin und zieht den Abstand ab. Der Blick folgt der Laufrichtung.
- Nächstes Bild = die Verbindung, deren Richtung der aktuellen Laufrichtung am nächsten liegt.
- **Kreuzung** = mehr als eine Verbindung nach vorn. Kurz davor erscheinen Pfeile; ←/→/↑ wählt vor.
  Ohne Eingabe: geradeaus.
- Sackgasse oder Ende der Abdeckung: automatisch umdrehen.
- Mit der Maus kann man sich umsehen; nach einigen Sekunden dreht der Blick zurück in Laufrichtung.
- Steht das Band, steht das Bild.

### Startort

- **Weiterlaufen:** letzte Position und Laufrichtung des Profils.
- **Ort suchen:** Texteingabe → Koordinate → nächstgelegenes Straßenbild (nur Außenaufnahmen).
- **Zufall:** mitgelieferte Liste von mindestens 200 Orten weltweit; daraus zufällig einer,
  auf das nächstgelegene Straßenbild eingerastet. Kein Treffer → nächster Versuch.

### Pad-Steuerung

- Start/Stopp, Tempo ± (Schrittweite 0,5 km/h, Grenzen laut Gerät) in der Leiste.
- Globale Tastenkürzel dafür, die auch gelten, wenn eine andere App im Vordergrund ist.
- Sicherheit: Das Band startet nur auf ausdrückliche Benutzeraktion. Bei Verbindungsabbruch,
  Profilwechsel oder Beenden der App sendet die App keine Tempoänderung.
- Verbindung: automatisch wieder verbinden; Zustand in der Leiste sichtbar.

### Tracking

- Eine **Session** beginnt, wenn das Band mit aktivem Profil läuft, und endet bei Stopp plus
  längerer Pause oder beim Profilwechsel/Beenden.
- Gespeichert je Session: eindeutige ID, Profil, Beginn, Ende, Dauer, Distanz, Schritte, Kalorien,
  Startort, gelaufene Strecke (Koordinatenfolge), Ortsbezeichnung.
- Laufend gesichert (mindestens alle paar Sekunden), damit nichts verloren geht.
- Schritte: vom Pad, falls gemeldet; sonst geschätzt aus Distanz und Schrittlänge (aus Größe).
- Kalorien: vom Pad, falls gemeldet; sonst geschätzt aus Gewicht, Tempo und Dauer.
- Der Mac schläft während einer laufenden Session nicht ein (Bildschirm bleibt an).

### Mehrere Benutzer

- Genau ein Profil ist aktiv. Wechsel beendet die Session.
- Daten liegen lokal auf dem Mac, getrennt pro Profil.

## Stufe 2: iPhone-Begleit-App für Apple Health

Bekommt eine eigene kurze Konzeptrunde, sobald Stufe 1 läuft. Fest steht:

- Die App koppelt sich mit genau einem Profil der Mac-App und schreibt dessen Sessions als
  Geh-Training (Dauer, Distanz, Schritte, Energie) in Health. Keine doppelten Einträge (Session-ID).
- Stufe 1 muss dafür nichts umbauen: Sessions haben eine stabile ID sowie Beginn und Ende als Zeitstempel.
- Offen (Stufe-2-Konzept): Übertragungsweg (lokales Netz oder iCloud), Kopplungsablauf.

## Technik (Claudes Entscheidungen, von René nicht einzeln abgestimmt)

- Swift / SwiftUI, macOS 14 oder neuer, ein Xcode-Projekt.
- Bluetooth über CoreBluetooth hinter einer gemeinsamen Schnittstelle „Laufband“ mit Umsetzungen
  für FTMS und – falls der Scan es verlangt – das KingSmith-Protokoll.
- **Simuliertes Laufband** als dritte Umsetzung, damit sich die App ohne Pad entwickeln und prüfen lässt.
- Street View in einer eingebetteten Web-Ansicht (Maps JavaScript API, **ein** Panorama-Objekt pro
  App-Lauf, Weitergehen per `setPano`), Brücke zwischen Swift und JavaScript.
- Die Bewegungslogik (Meter-Guthaben, Wahl der Verbindung, Kreuzungserkennung) ist reine Logik
  ohne Oberfläche und wird mit Tests abgedeckt.
- API-Schlüssel unverschlüsselt in den App-Einstellungen (Renés Wunsch, damit macOS nicht nach dem Passwort fragt); nie im Code oder im Repository.
- Kostenschutz: Tageslimit für die API im Google-Konto; Anleitung dazu in der App/README.

## Klärungen nach dem Gegenlesen (Claudes Entscheidungen, von René zu prüfen)

- **Nur privat:** Die App läuft auf Renés eigenem Mac für ihn und die Familie. Keine Weitergabe,
  kein App Store, keine Notarisierung; lokal aus Xcode gebaut. Ein Google-Schlüssel (Renés) für alle Profile.
  Unter dieser Annahme ist das Speichern eigener Positionen vertretbar. Bei einer späteren
  Veröffentlichung müssten Datenmodell und Google-Bedingungen neu geprüft werden.
- **Abbiegen beim Arbeiten:** Hat die App den Fokus, gelten die Pfeiltasten direkt. Aus anderen Apps
  heraus gelten globale Kürzel mit Zusatztasten (Vorschlag: ⌃⌥← / ⌃⌥→ / ⌃⌥↑), ebenso
  ⌃⌥Leertaste für Start/Stopp und ⌃⌥+ / ⌃⌥− fürs Tempo. Alle in den Einstellungen änderbar.
- **Nur eine Google-SKU:** Von Google wird ausschließlich Street View genutzt. „Ort suchen“ läuft über
  Apples Ortssuche, die Verlaufskarte über Apples Karten (MapKit). Beides kostenlos; so bleibt der
  Kostenschutz auf eine einzige Stelle beschränkt.
- **Prüfungen am echten Gerät:** Der Bluetooth-Scan und der Steuertest laufen auf Renés Mac. René muss
  dafür das Pad einschalten und Walking Mate beenden. Den Google-Schlüssel (mit Abrechnungskonto und
  Tageslimit) legt René selbst an; dafür gibt es eine Schritt-für-Schritt-Anleitung. Bis der Schlüssel
  da ist, wird mit simuliertem Laufband und – soweit möglich – Googles Demoschlüssel gearbeitet.
  Im Plan sind das ausdrückliche Wartepunkte.
- **Strecke ohne Mitzählen:**
  - Verbindungsabbruch während einer Session: Nach dem Wiederverbinden wird die vom Pad gemeldete
    Distanz mit dem letzten bekannten Stand verglichen. Lief der Zähler des Pads weiter, wird die
    Differenz der Session gutgeschrieben und in der Straßenansicht zügig nachgeholt.
    Wurde der Zähler zurückgesetzt, verfällt die Lücke.
  - Band läuft, aber kein Profil gewählt: Es wird nichts gezählt. Die Profilwahl zeigt den Hinweis
    „Band läuft – bitte Profil wählen“. Gezählt wird ab der Wahl.
  - App-Neustart mitten im Lauf: Die zuletzt offene Session des zuletzt aktiven Profils wird
    fortgesetzt, wenn sie nicht länger als die Pausenschwelle zurückliegt; sonst beginnt eine neue.

## Dem Umsetzenden überlassen

- Speichertechnik (z. B. SwiftData), Projektstruktur, Bibliothek für globale Tastenkürzel.
- Genaue Schwellen: Kreuzungserkennung (Winkel), Vorlauf der Pfeile, Pausendauer bis Session-Ende,
  Rückdrehzeit des Blicks.
- Übergangseffekt zwischen Straßenbildern.
- Herkunft und Umfang der Zufallsorte-Liste (≥ 200, alle Kontinente).
- Gestaltung im Detail, solange Layout A erkennbar bleibt.

## Risiken und frühe Prüfungen (in dieser Reihenfolge)

1. **Protokoll des sWalk Fold:** Scan der Bluetooth-Dienste. Entscheidet FTMS oder KingSmith.
2. **Lesen und Steuern:** Tempo/Distanz lesen, Start/Stopp/Tempo setzen am echten Gerät.
3. **Google-Abrechnung:** 30 Minuten simuliert laufen, danach Nutzungsbericht prüfen.
   Wird doch pro Schritt abgerechnet, muss vor dem Weiterbau neu entschieden werden.
4. **Qualität der Verbindungen** zwischen Straßenbildern (Sprünge, Sackgassen, Innenaufnahmen).
