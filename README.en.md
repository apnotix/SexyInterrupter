<div align="center">

# 🔥 SexyInterrupter

**Stop the cast. Share the kick. Never argue about "who's next?" again.**
A lightweight group-interrupt coordinator: it tracks who in your party or raid can interrupt, shows every player's interrupt cooldown live and tells you the moment it's your turn to kick. Everything is adjustable in Edit Mode.

![WoW Forever](https://img.shields.io/badge/WoW-Forever-e8c26a?style=for-the-badge)
![Retail](https://img.shields.io/badge/WoW-Retail-c8a24a?style=for-the-badge)
![Interface](https://img.shields.io/badge/Interface-120100%20%7C%2016001-3b2b12?style=for-the-badge)
![Edit Mode](https://img.shields.io/badge/Edit%20Mode-yes-4fc16a?style=for-the-badge)

[🇩🇪 Deutsche Version](README.md)

</div>

---

No spreadsheets, no chat spam, no "I thought you had it!" — just a clean rotation on your screen.

---

## ✨ Features

### 🎯 Smart interrupt rotation
- Automatically builds a **kick order** for your whole group or raid
- Sorted by **who's ready first**, then by role priority (🛡️ Tank → ⚔️ Damage → 💚 Healer)
- The next player in line is always at the top of the list
- Styled like SexyQuestHelper and SexyLoot: gold frame, title band with the number of **ready kicks**, labels "dead" and "offline", cooldown as a number on an amber bar

### 📣 "Interrupt now!" prompt
- Alert card with a red frame: **your target's name** in large type plus spell icon, spell name and remaining cast time, when it starts casting and it's *your* turn
- Optional **sound alert** 🔔 (a game sound or any sound from LibSharedMedia, same choice as in the other Sexy addons, with preview)
- Optional **screen flash** ⚡ so you can't miss it
- Message disappears automatically when the cast ends or you change target

### 🧠 Learns interrupts on its own
- Detects every player's interrupt **as they use it** — no manual setup
- Supports players with **multiple interrupts** (each gets its own row, icon and cooldown)
- Hover the spell icon to see the exact ability
- Works for all classes, including 🐉 **Evoker (Quell)**

### 🔄 Real-time group sync
- Cooldowns are shared between everyone running the addon (party, raid, instance groups)
- Role changes and spec swaps are synced instantly
- Players are only removed when they've **really left**, not on every loading screen
- Out-of-range players are **dimmed** 👻 so you know who can actually reach the target

### 🎨 Fully configurable — right in Edit Mode
Everything lives in **Blizzard's Edit Mode** dialog — drag the window where you want it and tweak it on the spot, with a live preview:

| | |
|---|---|
| 📐 **Layout** | Window width, bar height, max rows, grow direction (up / down) |
| 🔤 **Fonts** | Font, size and colour (with live font previews; window titles in Morpheus, text in the bundled Inter) |
| 🖼️ **Texture** | Status bar texture (via SharedMedia) |
| 🌈 **Colours** | Bar and font colours, optional **class colours** (background and border are fixed) |
| 🔔 **Notifications** | Message, sound (with preview), screen flash |
| 💬 **Chat announce** | Optionally announce your interrupts in Say / Yell / Party / Raid |
| 👁️ **Visibility** | Show in combat only, minimap button on/off |

Settings are saved per profile and survive `/reload` and Edit Mode layout changes.

### 🥇 Priority assignments
- Group leaders can **override the priority** of individual players
- Fine-tune who kicks first for tricky encounters

### 🔊 Speech and spell list
- **Speech (text to speech):** optionally speaks "Interrupt!", the spell name or both when it is your turn — voice, speed and volume adjustable, with a test button. Only offered if your client knows text to speech.
- **Spell list per instance:** every spell your target casts in a dungeon or raid is remembered and listed in Edit Mode, one collapsible section per instance with a check box per spell. Untick the noisy ones and, with "Respect the spell list in instances", they no longer trigger the card, sound, flash or speech. Add your own spells by name; the card has a button to mute or re-enable the current spell. `/si kicklist` prints the list.

### 🧭 Extras
- 🗺️ **Minimap button** — left-click opens Edit Mode, right-click opens the settings
- 🌍 **Localized** in English and German
- 🪶 Lightweight, no dependencies you have to install (all libraries are bundled)
- ✅ One download for **Retail** and **World of Warcraft: Forever**

---

## 🧭 First-time setup

After the first start a window opens: one tile each for the interrupter list, the "Interrupt now" card and the enemy marks with their preview (click = on/off), plus sound, speech, "show in combat only" and "ignore healers". `/sem setup SexyInterrupter` brings it back any time.

## 🎨 Shared style
With the tick **"Use the shared style (SexyEditMode)"** at the top of the look settings, fonts, title size, bar texture, window border, the frame of the ability icons, background and opacity come from SexyEditMode (/sem › SexyEditMode › Shared style). The font size of the content stays your own. The own options for the rest are hidden then and apply again once the tick is off.

---

## 🚀 Getting started

1. Install SexyInterrupter and make sure your group members have it too (it works best when everyone does!)
2. Log in — the window appears as soon as you're in a group
3. Open **Edit Mode** (`/si lock` or click the minimap button) to move and style it
4. Kick things. 💥

## ⌨️ Slash commands

| Command | What it does |
|---|---|
| `/si` | Open the settings |
| `/si lock` | Open Edit Mode to move & style the window |
| `/si comm` | Show the messages received from group members in chat (on/off): kicks with spell, cooldown and whether they were applied, plus versions and player infos |
| `/si kick` | Manually mark your interrupt as used (backup if auto-detection misses one) |
| `/si important [ID]` | Shows which spells Blizzard marks as "important" on this client (without ID: searches all spells, out of combat) |
| `/si version` | Show the installed version |

---

## ❓ FAQ

**Do all my group members need the addon?**
Everyone who has it shares their cooldowns. Players without it can't be tracked, so the more people run it, the better the rotation.

**Where did the options go?**
Almost all options moved into Edit Mode so you can see every change instantly. The regular settings page keeps the priority assignments and profiles.

**Something isn't right / I have an idea!**
Please open an issue on [GitHub](https://github.com/apnotix/SexyInterrupter/issues) — bug reports and feature requests are very welcome.

---

## 🙏 Credits

Built with [Ace3](https://www.wowace.com/projects/ace3), LibSharedMedia-3.0, LibDBIcon, LibDataBroker and the own SexyEditMode library (Edit Mode dialog).

**Made with ❤️ by apnotix — happy kicking!**
