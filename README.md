<div align="center">

# 🔥 SexyInterrupter

**Zauber unterbrechen. Kicks teilen. Nie wieder „Wer ist dran?“**
Ein schlanker Unterbrechungs-Koordinator: Das Addon erkennt, wer in deiner Gruppe oder deinem Schlachtzug unterbrechen kann, zeigt die Abklingzeiten aller Spieler live an und meldet dir genau dann „Jetzt unterbrechen!“, wenn du an der Reihe bist. Alles frei einstellbar im Edit Mode.

![WoW Forever](https://img.shields.io/badge/WoW-Forever-e8c26a?style=for-the-badge)
![Retail](https://img.shields.io/badge/WoW-Retail-c8a24a?style=for-the-badge)
![Interface](https://img.shields.io/badge/Interface-120100%20%7C%2016001-3b2b12?style=for-the-badge)
![Edit Mode](https://img.shields.io/badge/Edit%20Mode-ja-4fc16a?style=for-the-badge)

[🇬🇧 English version](README.en.md)

</div>

---

Keine Tabellen, kein Chat-Spam, kein „Ich dachte, du machst das!“ – nur eine saubere Rotation auf deinem Bildschirm.

---

## ✨ Features

### 🎯 Intelligente Unterbrechungs-Rotation
- Baut automatisch eine **Kick-Reihenfolge** für die ganze Gruppe bzw. den Schlachtzug
- Sortiert nach **wer zuerst bereit ist**, danach nach Rollenpriorität (🛡️ Tank → ⚔️ Schaden → 💚 Heiler)
- Der nächste Spieler steht immer ganz oben
- Im Look von SexyQuestHelper und SexyLoot: Goldrand, Titelband mit Anzahl der **bereiten Kicks**, Etiketten „tot“ und „offline“, Cooldown als Zahl bei bernsteinfarbener Leiste

### 📣 „Jetzt unterbrechen!“-Hinweis
- Meldungskarte mit rotem Rand: **Name deines Ziels** groß, dazu Zaubersymbol, Zaubername und Restzeit, sobald es zaubert und du an der Reihe bist
- Optionaler **Soundalarm** 🔔 (Spielsound oder beliebiger Sound aus LibSharedMedia, gemeinsame Auswahl mit den anderen Sexy-Addons, mit Vorschau)
- Optionaler **Bildschirm-Flash** ⚡, damit du es nicht übersiehst
- Die Meldung verschwindet automatisch, wenn der Zauber endet oder du das Ziel wechselst

### 🧠 Lernt Unterbrechungen selbstständig
- Erkennt die Unterbrechung jedes Spielers, **sobald sie benutzt wird** – keine manuelle Einrichtung
- Unterstützt Spieler mit **mehreren Unterbrechungen** (jede bekommt eigene Zeile, eigenes Symbol und eigene Abklingzeit)
- Mit der Maus über das Zaubersymbol siehst du die genaue Fähigkeit
- Funktioniert für alle Klassen, auch 🐉 **Rufer (Quell)**

### 🔄 Gruppen-Synchronisation in Echtzeit
- Abklingzeiten werden unter allen Spielern mit dem Addon geteilt (Gruppe, Schlachtzug, Instanzgruppe)
- Rollen- und Spezialisierungswechsel werden sofort übertragen
- Spieler verschwinden nur, wenn sie **wirklich weg sind** – nicht bei jedem Ladebildschirm
- Spieler außerhalb der Reichweite werden **abgedunkelt** 👻, damit du siehst, wer das Ziel überhaupt erreicht

### 🎨 Vollständig konfigurierbar – direkt im Bearbeitungsmodus
Alles findest du im **Bearbeitungsmodus (Edit Mode)** von Blizzard: Fenster ziehen und anklicken, der Dialog hat einklappbare Abschnitte (Verhalten, Aussehen, Text, Position und Größe, Sichtbarkeit) und eine Live-Vorschau.

| | |
|---|---|
| 📐 **Layout** | Fensterbreite, Balkenhöhe, maximale Zeilen, Wachstumsrichtung (oben / unten) |
| 🔤 **Schrift** | Schriftart, Größe und Farbe (mit Live-Vorschau; Fenstertitel in Morpheus, Text im mitgelieferten Inter) |
| 🖼️ **Textur** | Statusbalkentextur (über SharedMedia) |
| 🌈 **Farben** | Balken- und Schriftfarbe, optional **Klassenfarben** (Hintergrund und Rahmen sind fest) |
| 🔔 **Benachrichtigung** | Meldung, Sound (mit Vorschau), Bildschirm-Flash |
| 💬 **Chat-Ansage** | Optional eigene Unterbrechungen in Sagen / Schreien / Gruppe / Schlachtzug ansagen |
| 👁️ **Sichtbarkeit** | Nur im Kampf anzeigen, Minimap-Symbol an/aus |

Einstellungen werden pro Profil gespeichert und überstehen `/reload` sowie Wechsel des Edit-Mode-Layouts.

### 🥇 Prioritätszuweisung
- Gruppenleiter können die **Priorität einzelner Spieler überschreiben**
- So legst du für knifflige Bosskämpfe genau fest, wer zuerst kickt

### 🔊 Sprachausgabe und Zauberliste
- **Sprachausgabe (Text-zu-Sprache):** Spricht auf Wunsch „Unterbrechen!“, den Zaubernamen oder beides, wenn du dran bist. Stimme, Tempo und Lautstärke einstellbar, mit Testknopf. Nur, wenn dein Client Text-zu-Sprache kennt.
- **Zauberliste je Instanz:** Jeder Zauber, den dein Ziel in einem Dungeon oder Raid wirkt, wird gemerkt und im Edit Mode aufgelistet, mit einem einklappbaren Abschnitt je Instanz und einem Haken je Zauber. Nimm bei den lästigen den Haken weg, dann lösen sie mit „Zauberliste in Instanzen beachten“ weder Karte noch Ton, Blitz oder Sprache aus. Eigene Zauber fügst du per Namen hinzu, und auf der Karte stellt ein Knopf den aktuellen Zauber stumm oder wieder an. `/si kicklist` zeigt die Liste im Chat.

### 🧭 Extras
- 🗺️ **Minimap-Symbol** – Linksklick öffnet den Bearbeitungsmodus, Rechtsklick die Einstellungen
- 🌍 **Lokalisiert** auf Deutsch und Englisch
- 🪶 Schlank, keine zusätzlichen Abhängigkeiten (alle Bibliotheken sind enthalten)
- ✅ Ein Download für **Retail** und **World of Warcraft: Forever**

---

## 🧭 Ersteinrichtung

Nach dem ersten Start öffnet sich ein Fenster: je eine Kachel für die Interrupter-Liste, die Karte „Jetzt unterbrechen“ und die Gegner-Markierungen mit ihrer Vorschau (Klick = ein/aus), dazu Ton, Sprachausgabe, „Nur im Kampf zeigen“ und „Heiler ignorieren“. Mit `/sem setup SexyInterrupter` kommst du jederzeit zurück.

## 🎨 Gemeinsamer Stil
Mit dem Haken **„Gemeinsamen Stil nutzen (SexyEditMode)“** oben in der Darstellung kommen Schriften, Titelgröße, Balkentextur, Fensterrahmen, Icon-Rahmen der Fähigkeiten, Hintergrund und Deckkraft aus SexyEditMode (/sem › SexyEditMode › Gemeinsamer Stil). Die Schriftgröße des Inhalts bleibt die eigene. Die eigenen Optionen für den Rest sind dann ausgeblendet und gelten wieder, sobald der Haken aus ist.

---

## 🚀 Los geht's

1. SexyInterrupter installieren – am besten haben auch deine Gruppenmitglieder das Addon
2. Einloggen – das Fenster erscheint, sobald du in einer Gruppe bist
3. **Bearbeitungsmodus** öffnen (`/si lock` oder Minimap-Symbol), um das Fenster zu verschieben und zu gestalten
4. Unterbrechen. 💥

## ⌨️ Chat-Befehle

| Befehl | Wirkung |
|---|---|
| `/si` | Einstellungen öffnen |
| `/si lock` | Bearbeitungsmodus öffnen, um das Fenster zu verschieben und zu gestalten |
| `/si comm` | Empfangene Nachrichten der Mitspieler im Chat zeigen (an/aus): Kicks mit Zauber, Abklingzeit und ob sie übernommen wurden, dazu Versionen und Spielerinfos |
| `/si kick` | Eigene Unterbrechung manuell als benutzt markieren (Reserve, falls die automatische Erkennung eine verpasst) |
| `/si important [ID]` | Zeigt, welche Zauber Blizzard auf diesem Client als „wichtig“ markiert (ohne ID: Suche über alle Zauber, außerhalb des Kampfes) |
| `/si version` | Installierte Version anzeigen |

---

## ❓ FAQ

**Müssen alle Gruppenmitglieder das Addon haben?**
Alle, die es haben, teilen ihre Abklingzeiten. Spieler ohne Addon können nicht erfasst werden – je mehr es nutzen, desto besser die Rotation.

**Wo sind die Optionen hin?**
Fast alle Optionen sind in den Bearbeitungsmodus umgezogen, damit du jede Änderung sofort siehst. Die normale Einstellungsseite enthält noch die Prioritätszuweisung und die Profile.

**Etwas funktioniert nicht / ich habe eine Idee!**
Bitte eröffne ein Issue auf [GitHub](https://github.com/apnotix/SexyInterrupter/issues) – Fehlerberichte und Wünsche sind willkommen.

---

## 🙏 Credits

Entwickelt mit [Ace3](https://www.wowace.com/projects/ace3), LibSharedMedia-3.0, LibDBIcon, LibDataBroker und der eigenen Bibliothek SexyEditMode (Edit-Mode-Dialog).

**Mit ❤️ von apnotix – viel Spaß beim Kicken!**
