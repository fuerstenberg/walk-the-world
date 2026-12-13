# Bluetooth-Scan des Sportstech sWalk Fold (13.12.2026)

**Entscheidung: FTMS.** Das KingSmith-Protokoll wird nicht gebraucht.

- Name: `sWalk Fold-664`, Hersteller `FITHOME`, Modell `JJ-BT2-DL`, Hardware 2.0, Firmware 1.023
- FTMS-Dienst `1826` mit `2ACD` (notify), `2AD9` (write, indicate), `2AD4` (read), `2ADA`, `2AD3`, `2ACC`
- Weitere Dienste: `180D` (Puls), `FFF0`, `F100`, `AE00` (herstellereigen, ungenutzt)
- Tempobereich `2AD4`: `64 00 58 02 0A 00` → 1,0 bis 6,0 km/h, Schritt 0,1
- Funktionen `2ACC`: `04 16 00 00 01 00 00 00` → Zieltempo steuerbar
- Meldung im Stand, etwa zweimal pro Sekunde: `84 05 00 00 00 00 00 00 00 00 00 00 00 00 00`
  → Flags `0584`: Tempo, Distanz, Energie, Puls, Laufzeit. Keine Schritte; die App schätzt sie.
- Der Scan gelang, während Walking Mate lief: Beide Apps teilen sich auf demselben Mac die Verbindung.
