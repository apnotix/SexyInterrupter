- Fix: "attempt to index local 'name' (a nil value)" in `GetInterrupter` (utils.lua) when the game does not know a player name yet (loading screen, zone change, cooldown event right after login): no entry is returned instead of an error.
- The default of "Max rows of interrupters" is 8 instead of 5 (only for new profiles; with several kicks per player the rows fill up faster).
- The "offline" label in the interrupter list is gone: the disconnect icon at the right of the row is enough.
- Fix: a kick of a player without the addon that is matched in combat (unreadable spell) no longer always counts as the class's typical kick: a warrior's Shield Bash is tracked as well. Among the kicks he has not been seen using yet, tanks get the lower one first (Shield Bash), everyone else the higher one (Pummel); a kick already running is skipped.
- The kicks of one player always stand together: the player sits where his best kick sits, his other kicks directly below (before, a running kick or the fixed rotation mode could separate the two rows). The kicks of one player are in a fixed order: the ready one first, then the one that is ready sooner, otherwise by spell ID (Shield Bash before Pummel). Before, two ready kicks of the same player could swap places, or another player's row could land between them.
- Fix: a player with more than one kick shows all of them: on Forever a warrior shows Shield Bash and Pummel (a rogue, mage, shaman and warlock their one), as soon as his level allows it; before only the typical kick (Pummel) was shown until he used the other one. Your own row shows every kick you have really learned. Talent kicks (priest Silence, druid Feral Charge) still appear after their first use.
- Fix: group members without SexyInterrupter now get a row: until now an entry was only created from the reply of the other addon, so players without it never showed up and their kicks were neither shown nor matched. The entry is created from the unit (class, assigned role) and refined as soon as an addon reply arrives.
- The cooldown of other players' kicks is measured: if a player kicks again before the assumed cooldown is over (talents, cooldown reductions), the shorter measured time is used for him and that spell from then on (until /reload; never below 60 % of the standard time; guessed kicks do not count). Your own cooldown still comes from the game.
- Kicks of players with an unreadable spell (in combat) are matched more reliably: only players who can kick and have a ready kick count as candidates for an interrupt, so a healer or a player whose kick is on cooldown no longer makes the match ambiguous.
- Console commands: `/si hide`, `/si show`, `/si toggle` and `/si list` hide, show or list the windows of the addon; add a window name (or part of it) to address a single window. Needs the new SexyEditMode.
- Fix: "attempted to index a table that cannot be indexed with secret keys" (ui.lua, UpdateMark) when the spell name of a cast is a secret value: it counts as unreadable and the "Mute spell" button stays hidden.
- Fix: "attempt to perform boolean test on a secret boolean value" (utils.lua) when a role comes back as a secret value from the game: the role is treated as unknown ('NONE') instead of erroring, in the own entry, the role change, the info sent to the group and the roster scan
- The kick icon in the rows is less pale: your own (real) kick is drawn fully opaque, the guess from the class for other players at 80 % instead of 55 %
- Fix: a low-level warrior no longer shows Pummel (or another kick he cannot have yet): a kick only counts as known if the game reports it as learned and its learn level is not above your level. Your own row shows the kick you really have instead of the class's typical one
- The "N ready" badge of the list is green now (tone "ok") instead of amber; the badge tone follows the state (needs SexyEditMode 1.0.10 for the Stars look: a tinted label with a fine border)
- New: on/off switch at the top right of each window in the settings window (/sem), next to the title: list of interrupters (off = hidden and not drawn, the sync with the group keeps running), "Interrupt now" card (same option as "Show message") and enemy marks (off = no search for marked enemies, nothing drawn). The setup tiles use the same options
- Fix: after the window moved to frame level 100 the bars and the click buttons (fixed level 3) lay behind the window and the rows looked empty. Their level is relative to the row now.
- Fix: a player row with the kick of another class (e.g. a priest with the shaman's Earth Shock, left over from an old mix-up of characters with the same name) is cleaned up: every kick knows its class (`SI.spellClass`) and is dropped from entries of other classes, so the second "Apnotix" row of the priest is gone
- Fix: "ADDON_ACTION_BLOCKED ... SetSize()" on the status bars at the start of a fight: the secure click button is anchored to the bar, so its size is only set outside of combat now
- The role icon and the spell icon in the rows are smaller (bar height minus 12 px, 10 to 16 px; before bar height minus 8, 12 to 20 px) and vertically centered in the bar.
- `/si debug` also prints blocked actions ("Interface action failed because of an AddOn") with addon and function name, to find which call the game blocks in combat.
- The highlight of your own row is a light shimmer (white, 12 %) instead of gold (25 %); the gold tinted the bar of white classes (priest) yellow. Still switchable ("Highlight own row").
- Players are identified by their full name (name and realm) now, shown is still only the first name: players with the same name on different realms (e.g. your second character) stay separate. Looking up by first name alone takes the player of your own realm if the name exists more than once.
- Fix: your own entry drops kicks your character does not know (e.g. the rogue's Kick that an earlier version merged into the entry of a same-named priest). Before, such a row stayed "ready" forever next to the real kick and the rotation showed the wrong one.
- Fix: a character with the same name on another realm (e.g. your second character) is a different player now: the own entry no longer removes it or takes over its learned kicks. Before, the priest showed the rogue's Kick, and both characters fought over one row.
- New diagnostic `/si roster`: lists all stored entries (name, class, role, active, can interrupt, learned spells) and the rows shown in the window, to find stale entries after a character switch.
- The interrupter list and the enemy marks lie on the frame strata MEDIUM like Daylight UI (frame level 100, above its unit frames), the "Interrupt now" card on DIALOG, so they are no longer hidden behind the unit and group frames of other addons (Daylight UI).
- First-time setup (SexyEditMode, `/sem setup SexyInterrupter`; opens once after the update): switch the interrupter list, the "Interrupt now" card, the enemy marks, sound, speech, "show in combat only" and "ignore healers" on or off, each window on a tile with its preview inside (dimmed when off). Needs the new SexyEditMode.
- The badge in the title band ("2 ready", "N active") uses the shared badge look of SexyEditMode (`lib.Style:Badge`).
- Badges and pills (also the badge in the title band) have a light black 1 px outline.
- Window titles in the title bands have a black outline.
- With "Adopt Daylight UI" (SexyEditMode, shared style) the "Interrupt now" card gets Daylight UI's window shell and a neutral title band; the red glow and the warning colors stay.
- Kicks with unknown spell IDs now count too: if a cast is not in the interrupt list, it is matched by spell name to the known families (e.g. Earth Shock, Shield Bash, Kick, Pummel, Spell Lock). Fixes missing shaman kicks when Forever uses other Earth Shock IDs. `/si debug` still shows the real spell ID.
- Default opacity of all windows is now 100 % (before 96 %); the opacity sliders stay. Saved values are kept; the settings dialog, the ledgers and the title bands are opaque by default too. The window fill is now a solid texture: the tooltip texture used before was translucent even at 100 %.
- Settings of the enemy marks in the same scheme: Content, Size and spacing, Colors and bars, then the cast bar and the symbols as before.
- Settings of the "Interrupt now" card in the same scheme: "Look" with Content, Size and spacing, Font, Colors and bars; "Notification" split into "When to report" (only healing spells, other nearby enemies, short casts, pause when solo) and "How to report" (message, flash, sound, chat).
- Settings of the interrupter list ordered like in all Sexy addons: "Look" with the sections Content, Size and spacing, Font, Colors and bars; "Ignore healers" and "Fixed rotation order" moved to "Behavior" (they change who is next, not the look). In the previews of the list, the card and the enemy marks, parts now also light up for the other settings they belong to (bars: texture, bar colors, own row; names: font, outline, text colors; cast bars: their colors and highlight; glow: its color; marker symbols: "Show marker icon").
- Kicks of group members without SexyInterrupter now also count in combat. Forever keeps both their spell ID and the interrupter of an enemy cast secret there, so a kick is matched by time: if exactly one group member casts a (secret) spell and in the same moment (0.4 s) an enemy cast is interrupted by someone (secret but present; for fear or stuns it is empty), it was them. Your own kicks are readable and rule that moment out; if two members cast at the same time, nothing is counted. The spell is a known kick of the player that was ready, else the typical kick of the class. `/si debug` shows each matching ("Kick zugeordnet" or why not).
- `/si debug` also shows why a cast of a group member did or did not count as a kick: "counted" with spell and cooldown, or the reason (spell ID secret in combat, player not in the interrupter list, no cooldown known for the spell). The line before it still shows the spell ID and whether it is in the interrupt list.
- New command `/si comm` (on/off): prints every addon message received from group members. Kicks show sender, channel, spell, cooldown and the result ("applied", "ignored: running cooldown still x s", "dropped: player not in the interrupter list" or "dropped: implausible values"); versions, info requests and player infos show too. Your own messages are marked "(du)".
- Shared style: the font size of the rows is no longer taken from it; "Font size" stays the own setting (visible with the shared style too). The style still sets the font and the size of the titles.
- Bars (interrupter rows, enemy marks, the cast bar on the card) use the bar texture of the shared style of SexyEditMode while SexyInterrupter uses it; the own "Statusbar" choice is hidden then.
- Window titles and the spell name on the card use the game font Morpheus (before: Marcellus), like all Sexy windows.
- Fix: "Also report casts of other nearby enemies" reported every enemy in combat, also mobs that fought strangers and that you never attacked. A nameplate cast now only counts when the enemy fights you or your group: you, your pet or a group member (or their pet) is on its threat list (`UnitThreatSituation`), or its target is you, your pet or a group member. If these values are secret in combat, you at least have to be in combat yourself. `/si debug` prints for each nameplate cast whether it counted ("Kampf mit dir/Gruppe: ja / nein / nicht lesbar").
- Fix: the preview of the card showed no spell icon and its cast bar no texture (texture paths with single backslashes, which Lua drops).
- Alarm sound: choice and playback come from SexyEditMode (`SEM:SoundOptions`, `SEM:PlaySound`), the same list as in the other Sexy addons. The own sound "SexyInterrupter: Interrupt now" (in `sounds/`, unused so far) is registered in LibSharedMedia, so it shows up in the other addons too. The old default is a game file, which LibSharedMedia does not accept (newer versions raise an error for it); SexyEditMode lists it itself as "Flag taken (PvP)". Saved values (LibSharedMedia name, file path, `kit:NAME`) keep working.
- Shared style (SexyEditMode): new tick "Use the shared style (SexyEditMode)" at the top of the look settings of the interrupt list. While it is on, font, font size (13 plus the style's difference), window border, the frame of the ability icons, background color and opacity come from the page "Shared style" in SexyEditMode (also for the enemy marks and in the previews); the own settings for font, font size and window opacity are hidden (they stay saved). Titles and badges switch their font completely after /reload.
- `/si debug` shows a small box at the top of the screen for every cast: the spell name and "FREUNDLICH (Heilung?)" (green) or "feindlich" (grey), i.e. whether the spell targets allies (`C_Spell.IsSpellHelpful`, which also takes a secret spell ID; for enemies that is practically always a heal or buff). In combat the answer is secret and cannot be printed, but it drives the opacity of the two labels (`SetAlphaFromBoolean`), so the box shows it anyway; this is the same value "Only report healing spells" uses for the card and the flash. With a readable ID the bottom line adds what the spell description says. The debug chat line also prints "freundlich=".
- New command `/si important` checks which spells Blizzard marks as important on this client: out of combat it asks `C_Spell.IsSpellImportant` for every spell ID up to 1,500,000 (a few thousand per frame, stops when combat starts) and prints the hits with name, then the number of checked and marked spells. `/si important <ID>` checks one spell. Result on Forever: 32,486 spells checked, none marked (not even Healing Wave; the call is the same as in NorthernSkyRaidTools and Platynator). That is why the setting "Only report important spells" from an earlier build of this version is gone again (it hid every hint), together with the on-screen debug box for it.
- Kicks of other players are also recognised when they stop a channeled spell: the game names the interrupter in `UNIT_SPELLCAST_CHANNEL_STOP` (until now only `UNIT_SPELLCAST_INTERRUPTED` of normal casts was read). The interrupter is found through their unit as well (`UnitTokenFromGUID`), so a pet's kick (Spell Lock) counts for its owner, and a kick that shows up for several units of the same enemy (target, focus, nameplate) counts once. Measured on Forever: in combat the game hands the interrupter over as a secret value, so this only works out of combat; kicks of group members with the addon still arrive through its messages.
- New setting "Color the cast bar by your interrupt" (card and enemy marks, on by default): an interruptible cast is gold while your interrupt is ready and red while it is on cooldown (`C_Spell.GetSpellCooldownDuration`, works in combat with secret values through `C_CurveUtil.EvaluateColorFromBoolean`). The marks have their own color for it. A kick that is bound to the global cooldown counts as not ready during it.
- Ideas from NaowhForever's focus cast bar.
- Cast bars (the card "Interrupt now" and the enemy marks) now run on the duration object of the game (`UnitCastingDuration`/`UnitChannelDuration` with `StatusBar:SetTimerDuration`): the bar and the remaining time work with secret times in combat too (the enemy marks showed a full bar there before), and a channeled spell drains the bar. The card reads the cast of the right unit also for casts of other enemies (nameplate). Without that API the old way is used.
- `/si debug` also prints for every cast whether the game treats the spell as secret: the base value of the spell (`C_Secrets.GetSpellCastSecrecy`: never / always / contextually secret) and whether it is secret right now for that unit (`C_Secrets.ShouldUnitSpellCastBeSecret`), together with the caster, the readable name, the ID and whether you are in combat.
- `/si debug` also prints whether Blizzard marks the cast as "important" (`C_Spell.IsSpellImportant`, which also accepts a secret spell ID; a secret result is read through the opacity of a helper frame when possible). Only a measurement for now, nothing is filtered by it yet.
- New setting "Also report casts of other nearby enemies" (on by default): the hint now also comes for casts of enemies that are not your target, read from their nameplates the way LittleWigs does it for trash. Only enemies (no players) in combat, at most one hint every two seconds; your target is reported as before. The card shows the name of the caster.
- New command `/si add <spell name>` adds a spell to the list of your current instance (usable in a macro, e.g. `/si add Lesser Heal`). Without a name it takes the spell your target (else focus, mouseover) is casting right now; in combat the name is often a secret value, then give the name. `/si kicklist` shows the list.
- New setting "Sound and speech even if the spell kind is unknown" (next to "Only report healing spells", on by default): in combat the spell ID is often a secret value, so the addon cannot tell whether a cast is a heal and keeps sound and speech off. With the setting on they play for every cast in that case, while the card and the flash stay filtered to heals.
- Spell list per instance: the lists are saved for the whole account now (all characters and all profiles share them), not inside the profile any more. Lists that still sit in a profile (older version, or a profile you switch to or import) are merged into the account lists automatically: new spells are added, settings already in the account stay.
- Spell list per instance: new page layout with the instances on the left (the one you are in first, marked green, with the number of spells) and the spells of the chosen instance on the right: tick a spell to report or mute it, "x" removes it, the field above filters while you type and adds the text as a new spell with Enter or "Add spell"; the footer shows the count and "active here". Needs the new SexyEditMode (without it the old list stays).
- Enemy marks: the cards are different heights now: a card without a cast ends under the health bar and the cards below move up, a card with a cast grows by the cast bar. In combat the layout stays as it was (the click areas cannot move there); a cast that starts on a small card replaces the health bar for its duration. Name and percent use a font two points smaller than the list.
- Fix enemy marks: the click areas over the cards were never laid out (the function was never called), so a click on a card did not target the enemy. They sit over the cards now and follow their heights.
- Enemy marks: new card look. Every enemy is a card (default 40 px, 6 px apart) with a stripe in the color of its marker, marker, name and health percent on top and a health bar below. While the enemy casts, a cast bar (default 14 px) appears at the bottom with the spell name on the left and the remaining time at the far right inside the bar; without a cast there is no cast bar and the card ends under the health bar (the cards below move up; in combat the layout stays as it was so the click areas keep their place, and a cast that starts there replaces the health bar for its duration). An interruptible cast turns the bar and the card border gold. The default health color is brighter, the default highlight strength 12 %.
- Enemy marks: the cast bar sits below the health bar now (the row gets taller by its height) instead of on top of it, so a tall cast bar no longer covers the name.
- Settings window: the enemy marks window has its own preview window now (health drops, casts loop; width, rows, header, cast bars, highlight, sorting and the symbol selection apply at once). The settings sit in the first group (look, with the symbols); behavior is the second.
- Enemy marks: new look settings (row height, row spacing, window opacity, active counter, marker icon, health percent, frame around the target, health color, cast bar height, cast name, interruptible / not interruptible colors, highlight color and strength), all shown in the preview.
- New look settings, all shown in the preview: list (row spacing, window opacity, ready counter, square bars, separate role icon and spell icon, cooldown number, text outline) and "Interrupt now" card (width, icon size, name size, badge, spell label, time label, cast bar, pulsing glow with color). "Interrupt now" has its own preview window now. The look settings sit in the first group; behavior settings in the second.
- Settings window: the list preview is its own window with its own logic (samples.lua): the example players are sorted like the real list, the bars and times count down smoothly, and the settings (width, bar height, rows, colors, class icon, ignore healers, fixed rotation, header) apply at once. New file: needs a full client restart.
- The preview rows now make sense: ten invented players with their class, role, kick and cooldown, sorted like the real list (ready first, then by remaining time, ties: tank before damage before healer). The bars count down and the preview starts over after 40 seconds.
- The preview rows (Edit Mode and settings window) use invented names (Brom, Selene, Kael, ...) and the target "Gloomtooth Mage" instead of "Preview ...".
- Settings window: the list, "Interrupt now" and the enemy marks show the real window with the Edit Mode sample data in the preview on the right (hover a part, click to jump to its setting).
- "Hide header" for the "Interrupt now" card and the enemy marks window as well (the list had it already).
- The list window is now called "Interrupter" (was "Interrupts" / "Unterbrechungen").
- New checkbox "Hide header" for the list window: the title band disappears and the rows move up.
- "Only report healing spells" also works with secret spell IDs where the client allows it: the card and the flash are shown or hidden through the secret value (sound and speech cannot follow, so they stay off in that case).
- New setting "Only report healing spells": the hint only comes for heals. The addon reads the spell description (heal words, German and English) and, if that is not available, asks whether the spell targets friends. If the spell cannot be read (secret values in combat) it is reported as before. `/si debug` prints the result and the method used.
- Less nagging when playing solo: new setting "Pause between hints when solo" (default 8 s) so a mob that casts quickly one after another does not trigger "Interrupt now" every time, and "Ignore casts shorter than" for casts too short to kick.
- The list rows have a small gap (3 px) between them. Class colors are slightly muted (the rogue yellow was very bright).
- Kicks of players without the addon are now also detected from the "spell interrupted" event, if the client says who interrupted (`/si debug` prints every event with the name or `nil`/`SECRET`). The ability is the one already seen for that player, otherwise the typical kick of the class.
- A player whose kick has not been seen yet now shows the typical interrupt of his class (e.g. Pummel for warriors) as a dimmed icon; as soon as he really kicks, the real spell and cooldown replace it.
- Interrupters out of range: the row is dimmed less (60 % instead of 40 %) and the name no longer gets an extra fade, so you can still read who it is.
- List text is white with a black outline (class colors for the names are off by default; existing profiles are switched once, you can turn them back on in the settings). The rounded corners stay clean on mouse-over.
- Bars have a glassy gloss like the XP bar, the list rows have rounded corners. The Edit Mode preview rows now show an ability icon with frame in every row, like the real list.
- SexyEditMode is now a required dependency (CurseForge installs it automatically).
- Docking: every window can be docked to another window (also of other Sexy addons), with side and alignment (needs the SexyEditMode addon).
- Minimap button / /si lock: Edit Mode only for the windows of SexyInterrupter (needs the SexyEditMode addon).
- Edit Mode: the three windows (list, Interrupt now, enemy marks) have tabs at the top of their dialog (needs the SexyEditMode addon).
- The "Interrupts" window no longer stays visible when it has no rows (it used to count every known player, even those filtered out, e.g. by "Ignore healers" or "Active when solo").
- With the SexyEditMode addon the Edit Mode dialogs of the windows show only visual options (look, size, position, visibility); behavior options (when it shows, sounds, speech, minimap icon, symbols, ...) are in the shared settings window. Without the addon everything stays in the dialogs.
- Minimap button: with the SexyEditMode addon, left click opens the settings window at SexyInterrupter, right click toggles Edit Mode (without it, as before). The options with assignments and profiles still open with /si.
- "Interrupt now" sound: the game sounds of "Quests nearby" (quest list, ready check, raid warning, ...) are offered at the top of the sound list, before the LibSharedMedia sounds.
- The sound list no longer offers "None"; the "Play sound" checkbox switches the sound off.
- New text field "Spoken phrase" (Edit Mode / shared settings, Speech): type the sentence that is spoken when it is your turn. Empty or the default text means "Interrupt!". It is used for "Phrase" and "Phrase and spell name"; "Test speech" speaks it too.
- "Test speech" works again: the text-to-speech call used an old parameter order, so speed and volume were shifted. A failing call now shows its error in the chat.
- The spell list per instance is its own page in the shared settings window (SexyEditMode, /sem) instead of a section in the "Interrupt now" dialog.
- Voice selection: the voice names are shortened ("Hedda - German" instead of "Microsoft Hedda Desktop - German"), and long entries no longer run out of the list.
- Registers with the new SexyEditMode addon: if it is installed, the windows (list, Interrupt now card, enemy marks) also appear in its shared settings window (/sem). Nothing changes without it.
- Font selection: every font in the list is shown in its own typeface, and so is the current choice.

3.0.48

- The screen flash has an adjustable color (Edit Mode, "Interrupt now" dialog) and a test button; the default stays blue
- "Interrupt now" card: spell name, icon and cast progress show up again. In combat the client hands these over as protected values; they were thrown away and the card stayed empty. They are now passed straight to the display (text, icon, progress bar) and only calculated inside protected calls, so a protected value no longer breaks the card

3.0.47

- Positions: when switching to the new Edit Mode dialog the old position of some players was not taken over and the window sat at its start position again. The Interrupt window could even be moved back about 2 seconds after loading. The takeover now retries later, falls back to the layout the window was moved in, no longer deletes the old data and no longer lets the computed start position win. Windows that were already reset need to be placed once more
- Speech (text to speech): optionally speaks "Interrupt!" (or the spell name, or both) when it is your turn, with voice, speed and volume and a test button. Only offered if the client knows text to speech
- Spell list per instance: every spell your target casts inside a dungeon or raid is remembered and listed (Edit Mode, "Spell list per instance"), one collapsible section per instance with a check box per spell. With the option "Respect the spell list in instances" unticked spells no longer trigger the card, sound, flash or speech there. You can add your own spells by name and clear a list. The "Interrupt now" card has a button to mute or re-enable the current spell. /si kicklist prints the list

3.0.46

- Edit Mode: Oben im Dialog verweisen Links auf zusammengehörige Fenster (Interrupts, Unterbrich jetzt, Gegner-Marker); ein Klick zeigt deren Einstellungen
- Solo (keine Rolle bekannt): Der Name beginnt links, ohne Platz für das fehlende Rollen-Symbol
- New Edit Mode dialog in the look of the other Sexy addons with collapsible sections (behavior, look, text, position and size, visibility) from the own SexyEditMode library; EditModeExpanded and LibUIDropDownMenu are gone. New: hide, hide in combat and show only on mouseover per window. Font, statusbar and sound lists are scrollable menus (without live font previews). Settings stay in the profile; the saved position is kept
- Interrupt window polish: flat bar texture ("Flat", new default), no text outline (soft shadow instead), icons scale with the bar height and sit 6 px from the right edge, default bar height 26
- Background and border color can no longer be changed (the "Background color" and "Border color" options are gone); saved choices are no longer used
- Edit Mode: the interrupt window keeps its top edge when the row count changes ("Grow direction: Downward" is applied once per profile, the option stays selectable), and the saved position now remembers the height it belongs to, so the window no longer ends up at the bottom of the preview frame
- Own-row highlight: only the golden tint stays, the 3 px golden strip on the left is gone
- Interrupt bars match the frame: gold-brown fill (ready) and dark brown (cooldown), a thin border in the window border color around every bar, and a border around the ability icon on the right
- "Interrupt now" card: pulsing red glow around the card (same glow as the winner card in SexyLoot)
- New look like SexyQuestHelper and SexyLoot for all windows: dark brown panel with the same gold tooltip-style frame as SexyQuestHelper, title band with a badge, card rows with dividers and colored status labels
- Interrupt window: band "Interrupts" with the number of ready kicks; each row shows a label (dead / offline) or the cooldown number, the bar turns amber while the cooldown runs
- "Interrupt now" is now a card with a red frame: icon and cast name of the target, remaining cast time, target name in large type. The display time now follows the cast length in seconds (it used milliseconds before)
- Enemy marks window: title band with the number of marked enemies shown
- New fonts: Marcellus for titles, Inter for text (bundled, SIL Open Font License, registered with LibSharedMedia; Inter is the new default font). Russian, Korean and Chinese clients keep the game font
- The "Background" and "Border" texture options are gone (flat panel); background, border, bar and font colors stay adjustable
- New default colors for new profiles and for settings that were never changed (gold border, dark brown background, bars colored by state, class-colored names)
- Enemy marks window is back, now styled like the interrupt window (same backdrop, border, bar height, texture, fonts and colors)
- Enemy marks: rows stay in fixed slots in combat so a click always targets the mob shown in that row; hidden window no longer leaves invisible clickable areas
- Interrupt window: no more size/anchor changes in combat (avoids blocked-action errors)
- "Show display glow/flash" option renamed; the flash now also ends on target change/cast stop when "Show message" is off, and stops immediately when the option is switched off
- Teammates are only listed as interrupters once their client reports a learned interrupt (fixes fresh characters like new druids showing up)
- New command /si probe: logs symbol/death/health readability of marked enemies in combat (diagnostics)

3.0.44

- Shaman Frost Shock and Flame Shock now count as Earth Shock usage (shared cooldown)
- Own interrupt cooldowns are now also detected actively (SPELL_UPDATE_COOLDOWN) and broadcast to the group

3.0.43

- Enemy marks window temporarily disabled while click/death detection was unreliable in combat

3.0.42

- Fixed a Lua error when opening Edit Mode caused by unnamed click buttons in the interrupt window

3.0.22 - 3.0.41

- New enemy marks window: unit frames of enemies carrying a raid symbol, with health bar, cast bar (interruptible casts highlighted), Edit Mode position and options (show/combat only/cast bars/symbols/sorting/max rows/width)
- Works with "secret values" in combat: raid symbol taken from the nameplate, dead mobs detected via UnitIsDead, duplicates merged via GUID/nameplate, group members' targets used as fallback
- Click a mob row to target it (/targetexact for nameplate units); click a player row in the interrupt window to target that player; hover shows the unit tooltip
- White border around the row of your current target in both windows
- New diagnostics: /si marks, /si marks reset

3.0.21

- Spell ranks of the same ability (e.g. Pummel 1/2, Earth Shock 1-10) are shown as one row per player

3.0.20

- Fixed a Lua error when dead/offline/AFK state came back as a secret value in combat

3.0.17 - 3.0.19

- "Show message", "Play sound", "Flash display" and "Show chat message" are now enabled by default (existing profiles are migrated once)

3.0.16

- Range check works in combat, revived players lose the red name, fixed duplicate entries, new /si range command

3.0.15

- Pet interrupts (e.g. Warlock Spell Lock) are credited to the owner

3.0.14

- More Classic interrupt ranks (Shield Bash, Kick, Pummel, Spell Lock)

3.0.13

- Fixed an expired cooldown staying at 0.0

3.0.12

- Highlight own row, fixed rotation order mode, offline rows stay visible, Earth Shock ranks, /si debug

3.0.11

- New Edit Mode checkbox "Ignore healers" for the interrupt rotation

3.0.10

- Solo: only your own entry counts, new checkbox "Active when solo"
- Minimap icon uses the addon icon

3.0.9

- Addon icon registered in the TOC

3.0.8

- Fixed a client crash (access violation) when closing Edit Mode: the preview message is no longer shown inside the message frame

3.0.1

- Fixed a client crash ("Access denied") when dragging the Edit Mode window
- Fixed the window resetting to its default position after /reload
- Fixed group member bars briefly disappearing on zone change
- Fixed role changes not syncing immediately to the group

2.4

- Config fixes
- Range kick cooldown sync fix
