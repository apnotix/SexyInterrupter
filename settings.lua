local addonName, addon = ...
local SI = SexyInterrupter;
local LSM = LibStub("LibSharedMedia-3.0");
local L = LibStub("AceLocale-3.0"):GetLocale("SexyInterrupter", false);

local function GetSIAddOnMetadata(name, field)
	if C_AddOns and C_AddOns.GetAddOnMetadata then
		local ok, result = pcall(C_AddOns.GetAddOnMetadata, name, field)
		if ok then return result end
	end

	if GetAddOnMetadata then
		local ok, result = pcall(GetAddOnMetadata, name, field)
		if ok then return result end
	end

	return nil
end

SI.Version = GetSIAddOnMetadata("SexyInterrupter", "Version") or "3.0.64";

SI.outputchannels = {
    ['SAY'] = 'SAY',    
    ['YELL'] = 'YELL',
    ['PARTY'] = 'PARTY',
    ['RAID'] = 'RAID'
};

SI.interruptSpells = { 
    1766, 		-- Roque Kick
    2139, 		-- Mage Counterspell
    6552, 		-- Warrior Pummel
    15487, 		-- Priest Silence
    31935,		-- Paladin Avenger's Shield
    47528, 		-- DK Mind Freeze
    47476, 		-- DK Strangulate
    57994, 		-- Shaman Wind Shear
    8042,       -- Shaman Earth Shock (Classic/Forever, Rang 1-10)
    8044,
    8045,
    8046,
    10412,
    10413,
    10414,
    25454,
    49230,
    49231,
    78675, 		-- Druid Solar beam
    96231, 		-- Paladin Rebuke
    116705,  	-- Monk Spear Hand Strike
    106839,		-- Druid Skull Bash
    119910,		-- Warlock Spell Lock
    119911,		-- Warlock Optical Blast
    132409,		-- Warlock Spell Lock
    147362, 	-- Hunter Counter Shot
    171138,		-- Warlock Shadow Lock,
    183752,     -- DH Consume Magic
    115750,     -- Paladin Blinding Light
    351338,     -- Evoker Quell
    72,         -- Warrior Shield Bash (Classic/Forever, Rang 1-3)
    1671,
    1672,
    1767,       -- Rogue Kick Rang 2-4 (+ TBC Rang 5)
    1768,
    1769,
    38768,
    6554,       -- Warrior Pummel Rang 2
    19244,      -- Warlock Spell Lock (Felhunter, Rang 1-2)
    19647
};

-- Ränge desselben Zaubers -> eine gemeinsame Familie (eine Zeile pro Spieler).
SI.spellFamily = {};

for _, family in ipairs({
    { 8042, 8044, 8045, 8046, 10412, 10413, 10414, 25454, 49230, 49231 },
    { 72, 1671, 1672 },
    { 1766, 1767, 1768, 1769, 38768 },
    { 6552, 6554 },
    { 19244, 19647 },
    { 119910, 132409 },
}) do
    for _, spellId in ipairs(family) do
        SI.spellFamily[spellId] = family[1];
    end
end

-- Welche Klasse einen Interrupt überhaupt hat: ein Eintrag mit dem Kick einer anderen Klasse (z. B. der Priester mit Erdschock, aus einer alten
-- Vermischung gleichnamiger Charaktere) wird bereinigt (GetCurrentInterrupters)
SI.spellClass = {};

for class, spells in pairs({
    ROGUE = { 1766, 1767, 1768, 1769, 38768 },
    MAGE = { 2139 },
    WARRIOR = { 6552, 6554, 72, 1671, 1672 },
    PRIEST = { 15487 },
    PALADIN = { 31935, 96231, 115750 },
    DEATHKNIGHT = { 47528, 47476 },
    SHAMAN = { 57994, 8042, 8044, 8045, 8046, 10412, 10413, 10414, 25454, 49230, 49231 },
    DRUID = { 78675, 106839 },
    WARLOCK = { 119910, 119911, 132409, 171138, 19244, 19647 },
    MONK = { 116705 },
    HUNTER = { 147362 },
    DEMONHUNTER = { 183752 },
    EVOKER = { 351338 },
}) do
    for _, spellId in ipairs(spells) do
        SI.spellClass[spellId] = class;
    end
end

-- Schamanen-Schocks (Classic/Forever) teilen sich einen gemeinsamen Cooldown:
-- ein Frost- oder Flammenschock legt auch Erdschock (den Interrupt) lahm. Ein
-- Cast dieser Zauber zählt daher als Nutzung von Erdschock (Rang 1) - ohne
-- selbst als Kick zu gelten.
SI.sharedCooldownSpells = {};

for _, spellId in ipairs({
    8056, 8058, 10472, 10473, 25464, 49235, 49236,                 -- Frostschock
    8050, 8052, 8053, 10447, 10448, 29228, 25457, 49232, 49233,    -- Flammenschock
}) do
    SI.sharedCooldownSpells[spellId] = 8042;
end

-- Fallback-Abklingzeit (Sekunden), falls GetSpellBaseCooldown für den Zauber
-- nichts liefert (Classic-Client ohne diese Daten).
SI.fallbackCooldowns = {};

for _, spellId in ipairs({ 8042, 8044, 8045, 8046, 10412, 10413, 10414, 25454, 49230, 49231 }) do
    SI.fallbackCooldowns[spellId] = 6;
end

for _, spellId in ipairs({ 72, 1671, 1672 }) do
    SI.fallbackCooldowns[spellId] = 12;
end

for _, spellId in ipairs({ 1766, 1767, 1768, 1769, 38768, 6552, 6554 }) do
    SI.fallbackCooldowns[spellId] = 10;
end

for _, spellId in ipairs({ 19244, 19647 }) do
    SI.fallbackCooldowns[spellId] = 24;
end

-- Set keyed by spell ID for O(1) lookups in the (very frequent) cast events.
SI.interruptSpellSet = {};

for _, spellId in ipairs(SI.interruptSpells) do
    SI.interruptSpellSet[spellId] = true;
end

-- Voraussichtlicher Kick je Klasse, solange von einem Spieler noch keiner gesehen wurde (nur fuer das Symbol in der
-- Zeile; sobald er wirklich kickt, gilt der tatsaechlich benutzte Zauber mit echtem Cooldown).
SI.defaultInterrupt = {
    warrior = 6552,       -- Pummel
    deathknight = 47528,  -- Mind Freeze
    druid = 106839,       -- Skull Bash
    shaman = 57994,       -- Wind Shear
    monk = 116705,        -- Spear Hand Strike
    paladin = 96231,      -- Rebuke
    rogue = 1766,         -- Kick
    mage = 2139,          -- Counterspell
    hunter = 147362,      -- Counter Shot
    warlock = 119910,     -- Spell Lock
    demonhunter = 183752, -- Consume Magic
    evoker = 351338,      -- Quell
    priest = 15487,       -- Silence (Schatten)
};

-- Forever (Classic-Linie): welche Kicks eine Klasse hat und ab welcher Stufe (Familien-ID, Stufe). Ohne diese Liste zeigt ein Mitspieler nur den
-- typischen Kick (defaultInterrupt), der Krieger also nur Pummel statt auch Schildschlag. Talent-Kicks (Priester Stille, Druide Wilde Attacke)
-- stehen nicht drin: sie erscheinen erst, wenn der Spieler sie benutzt hat.
SI.classKicks = {
    warrior = { { 72, 12 }, { 6552, 38 } },   -- Schildschlag (Rang 1-3), Zuschlagen
    rogue = { { 1766, 12 } },                 -- Tritt
    mage = { { 2139, 24 } },                  -- Gegenzauber
    shaman = { { 8042, 4 } },                 -- Erdschock
    warlock = { { 19244, 36 } },              -- Zaubersperre (Teufelswache)
};

SI.unitCanInterrupt = {
    priest = {
        healer = false,
        damager = true
    },
    warrior = {
        damager = true,
        tank = true
    },
    shaman = {
        damager = true,
        healer = true
    },
    deathknight = {
        damager = true,
        tank = true
    },
    druid = {
        healer = false,
        damager = true,
        tank = true
    },
    monk = {
        healer = false,
        damager = true,
        tank = true
    },
    paladin = {
        tank = true,
        damager = true
    },
    rogue = {
        damager = true
    },
    mage = {
        damager = true
    },
    hunter = {
        damager = true
    },
    warlock = {
        damager = true
    },
    demonhunter = {
        damager = true,
        tank = true
    },
    evoker = {
        damager = true -- Quell: Devastation/Augmentation; Preservation has no interrupt
    }
};

local defaults = {
	profile = {
        versions = {},
        -- LibDBIcon stores the minimap button position in this table.
        icon = {},
		general = {
			modeincombat = false,
			activeSolo = true,
			ignoreHealer = false,
			fixedRotation = false,
			highlightOwn = true,
            maxrows = 8,
            minimapIcon = true
		},
		ui = {            
			-- Standardposition: links neben dem Blizzard-PlayerFrame (eigene
			-- rechte obere Ecke an dessen linke obere Ecke, kleiner Abstand).
			anchorPosition = {
				point = 'TOPRIGHT',
				region = 'PlayerFrame',
				relativePoint = 'TOPLEFT',
				x = -10,
				y = 0
			},
			-- Standardposition: oben mittig auf dem Bildschirm (wie Boss-Emotes/
			-- Raid-Warnungen), statt in der Bildschirmmitte.
			messagePosition = {
				point = 'TOP',
				relativePoint = 'TOP',
				x = 0,
				y = -150
			},
			-- Position/size storage owned entirely by the SexyEditMode-1.0
			-- library (see ui.lua's CreateUi) once a frame is registered with
			-- it - anchorPosition/messagePosition above stop being written to
			-- after that point, kept only so an existing saved position isn't
			-- lost/reset for players upgrading from the pre-Edit-Mode version.
			editModeAnchorDB = {},
			editModeMessageDB = {},
			editModeMarksDB = {},
			font = 'Inter',
			fontsize = 13,
			fontcolor = {
				r = 1,
				g = 1,
				b = 1,
				a = 1
            },
            useclasscolor = false,
			outline = true,           -- Kontur um die Schrift der Zeilen
			window = {
                width = 200,
                -- false = wächst nach unten (obere Kante bleibt fix), true =
                -- wächst nach oben (untere Kante bleibt fix, so hat es sich
                -- bisher automatisch verhalten). "Nach unten" als Standard,
                -- da das eher der Erwartung entspricht (neue Zeilen kommen
                -- unten dazu, wie z. B. bei einer Buff-Liste).
                growUp = false,
                rowgap = 3,           -- Abstand zwischen den Zeilen (Pixel)
                opacity = 1,       -- Deckkraft des Fensterhintergrunds
                showBadge = true,     -- Abzeichen "2 bereit" in der Kopfzeile
                square = false        -- eckige statt runde Leisten
			},
			bars = {
                showclassicon = true,
                useclasscolor = false,
				barheight = 26,
				barcolor = {
					r = 0.40,
					g = 0.32,
					b = 0.13,
					a = 1
				},
				texture = 'Sexy',
				showabilityicon = true,   -- Zaubersymbol rechts (unabhängig vom Rollensymbol)
				showcooldown = true       -- Abklingzeit als Zahl
			}
		},
		marks = {
			enabled = true,
			combatOnly = false,
			showCast = true,
			highlightInterruptible = true,
			maxrows = 8,
			width = 260,
			sort = 'symbol',
			rowGap = 6,                 -- Abstand zwischen den Karten
			castBarHeight = 14,         -- Höhe der Zauberleiste (Name und Zeit stehen in der Leiste); eigener Schlüssel, weil castHeight früher 2-10 px war
			hpColor = { r = 0.70, g = 0.27, b = 0.23 },            -- Gesundheitsleiste
			castColor = { r = 0.91, g = 0.72, b = 0.23 },         -- unterbrechbarer Zauber
			castColorLocked = { r = 0.54, g = 0.54, b = 0.54 },   -- nicht unterbrechbarer Zauber
			kickColor = true,           -- unterbrechbare Zauber nach deinem Kick faerben (bereit / klingt ab)
			castColorCooldown = { r = 0.62, g = 0.30, b = 0.26 }, -- unterbrechbarer Zauber, dein Kick klingt noch ab
			glowColor = { r = 1, g = 0.83, b = 0.3 },             -- Hervorhebung
			glowAlpha = 0.12,
			opacity = 1,             -- Deckkraft des Fensters
			showTarget = true,          -- weißer Rahmen um das Ziel
			showBadge = true,           -- Abzeichen "N aktiv"
			showIcon = true,            -- Raid-Symbol
			showPct = true,             -- Gesundheit in Prozent
			showCastName = true,        -- Name des Zaubers
			-- Raid-Symbol-Index (1 Stern .. 8 Totenkopf) -> anzeigen
			symbols = { true, true, true, true, true, true, true, true },
		},
		notification = {
            sound = true,
            soundFile = "Sound\\Spells\\PVPFlagTaken.ogg",
			flash = true,
			message = true,
			interruptmessage = true,
			outputchannel = 'SAY',
			tts = false,            -- Sprachausgabe, wenn du dran bist
			ttsText = 'phrase',     -- 'phrase' (Satz), 'spell' (Zaubername) oder 'both'
			ttsRate = 2,            -- Tempo -10 .. 10
			ttsVolume = 100,        -- Lautstaerke 0 .. 100
			kickListOnly = false,   -- in Instanzen nur Zauber der Liste melden
			healOnly = false,       -- nur Heilzauber melden (wenn sich das feststellen laesst)
			soundUnknown = true,    -- bei "nur Heilzauber" und geheimer Zauber-ID Ton/Sprache trotzdem fuer jeden Zauber
			plateCasts = true,      -- auch Zauber anderer Gegner (Namensschilder) melden, nicht nur die des Ziels
			kickColor = true,       -- Zauberbalken der Karte nach deinem Kick faerben (bereit: gold, klingt ab: rot)
			soloGap = 8,            -- allein: Sekunden Pause zwischen zwei Hinweisen (0 = aus)
			minCast = 0,            -- Zauber kuerzer als diese Sekunden nicht melden (0 = aus)
			flashcolor = { r = 0.3, g = 0.5, b = 1 },  -- Farbe des Bildschirm-Blitzes (Standard: Blau)
			glow = true,            -- pulsierender Schein um die Karte
			glowcolor = { r = 1, g = 0.3, b = 0.2 },
			cardWidth = 440,
			iconSize = 44,
			nameSize = 26,
			showBar = true,         -- Zauberbalken
			showSpell = true,       -- Etikett mit dem Zaubernamen
			showTime = true,        -- Etikett mit der Restzeit
			showBadge = true        -- Abzeichen "Du bist dran"
		}
	},
	-- Zauberlisten pro Instanz gelten für den ganzen Account, nicht pro Profil (siehe SexyInterrupter:Kicklists)
	global = {
		kicklist = {}               -- [Instanz-ID] = { name = "...", spells = { [Zaubername] = true } }
	}
}

function SexyInterrupter:InitOptions() 
    self.db = LibStub('AceDB-3.0'):New(addonName.."DB", defaults, true);

    -- Profildaten fuer SexyEditMode: das aktuelle Ace-Profil (Einstellungen und Fensterpositionen)
    local SEM = LibStub("SexyEditMode-1.0", true);

    if SEM and SEM.RegisterProfile then
        SEM:RegisterProfile("SexyInterrupter", { db = function() return SexyInterrupter.db and SexyInterrupter.db.profile; end });
    end

    SI.optionsTable = {
        type = "group",
        name = L["Addon name"],
        args = {
            lock = {
                type = "execute",
                name = L["Open Edit Mode to reposition"],
                desc = L["Lock this bar to prevent resizing or moving"],
                order = 1,
                func = function()
                    SexyInterrupter:LockFrame();
                end
            },
            assignments = {
                name = L["Assignments"],
                type = "group",
                childGroups = "tab",
                hidden = function()
                    -- "priority" is currently the only child tab, so an empty
                    -- group here would hand AceGUI's TabGroup a zero-tab row
                    -- and crash it with a division by zero (see priority.hidden below)
                    return not IsInGroup();
                end,
                args = {
                    -- raids = {
                    --     name = L["Spell assignment"],
                    --     type = "group",
                    --     --childGroups = "tab",
                    --     args = {
                            
                    --     }
                    -- },
                    priority = {
                        name = L['Priority assignment'],
                        type = "group",
                        hidden = function() 
                            return not IsInGroup();
                        end,
                        args = {
                        
                        }
                    },
                    -- spell = {
                    --     name = L["Spell assignment"],
                    --     type = "group",
                    --     hidden = true,
                    --     args = {
                        
                    --     }        
                    -- },
                }
            },                 
            -- Everything else (general, look, notification incl. sound file and
            -- output channel) lives in the Edit Mode dialog - see
            -- SexyInterrupter:RegisterEditModeSettings in ui.lua.
        }
    }

    SI.optionsTable.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db);

    function SexyInterrupter:SendOverridePrioInfos()
        -- Collapse ability-rows back down to unique players (see
        -- UpdateInterrupterSettings above for why).
        local seen = {};
        local msg = "overrideprio:";
        local hits = 0;

        for _, row in pairs(SexyInterrupter:GetCurrentInterrupters()) do
            local interrupter = row.interrupter;

            if not seen[interrupter] then
                seen[interrupter] = true;

                if interrupter.overrideprio then
                    hits = hits + 1;

                    msg = msg .. tostring(interrupter.name) .. '+' .. tostring(interrupter.realm) .. '+' .. tostring(interrupter.fullname) .. '+' .. tostring(interrupter.overrideprio) .. '+' .. tostring(interrupter.overridedprio) .. ';';
                end
            end
        end

        if hits > 0 then
            -- NOTE: SexyInterrupter:SendAddonMessage(...) doesn't exist anywhere
            -- in this codebase (a pre-existing bug); routed through the real
            -- comm channel instead. There's currently no handler for this
            -- 'overrideprio' prefix on the receiving end either (see the
            -- commented-out ReceiveOverridePrioInfos in communication.lua) -
            -- this just stops it from throwing, it doesn't finish the feature.
            SexyInterrupter:SendMessage('overrideprio', msg);
        end
    end

    function SexyInterrupter:UpdateInterrupterSettings()
        -- GetCurrentInterrupters() now returns one row per known ability, not
        -- per player (see utils.lua) - collapse back down to unique players
        -- for the priority-assignment tab, since priority is a per-player
        -- concept, not a per-ability one.
        local seen = {};
        local interrupters = {};

        for _, row in pairs(SexyInterrupter:GetCurrentInterrupters()) do
            if not seen[row.interrupter] then
                seen[row.interrupter] = true;
                tinsert(interrupters, row.interrupter);
            end
        end

        SI.optionsTable.args.assignments.args.priority.args = {};
        -- SI.optionsTable.args.assignments.args.spell.args = {};

        for i, interrupter in pairs(interrupters) do
            SI.optionsTable.args.assignments.args.priority.args['partymember_header' .. i] = {
                name = interrupter.name,
                type = "header",
                order = 100 * i,
                width = "full"
            }

            SI.optionsTable.args.assignments.args.priority.args['partymember_override_prio' .. i] = {
                name = L["Override priority"],
                type = "toggle",
                order = 101 * i,
                get = function() return interrupter.overrideprio end,
                set = function() 
                    interrupter.overrideprio = not interrupter.overrideprio; 
                    
                    if not interrupter.overrideprio then
                        interrupter.overridedprio = nil;
                    end

                    SexyInterrupter:SendOverridePrioInfos();
                end,
                disabled = function() return UnitName('player') ~= interrupter.name and not UnitIsGroupLeader("player") end
            }
            
            SI.optionsTable.args.assignments.args.priority.args['partymember_prio' .. i] = {
                name = L["Priority"],
                desc = L["Overwrite the predefined priority (1-3)"],
                type = "range",
                min = 1,
                max = 3,
                step = 1,
                order = 102 * i,
                get = function() return interrupter.overridedprio or interrupter.prio end,
                set = function(self, val)
                    interrupter.overridedprio = val;
                    
                    SexyInterrupter:SendOverridePrioInfos();
                end,
                disabled = function() return (UnitName('player') ~= interrupter.name and not UnitIsGroupLeader("player")) or not interrupter.overrideprio end
            }

            SI.optionsTable.args.assignments.args.priority.args['partymember_prio_cantoverride' .. i] = {
                name = '|cFFFF0000' .. L["Only the group leader can override the priority"],
                type = "description",
                order = 103 * i,
                hidden = function() return UnitName('player') == interrupter.name or UnitIsGroupLeader("player") end
            }

            -- SI.optionsTable.args.assignments.args.spell.args['partymember_header' .. i] = {
            --     name = interrupter.name,
            --     type = "header",
            --     order = 100 * i,
            --     width = "full"
            -- }

            -- SI.optionsTable.args.assignments.args.spell.args['partymember_spells_icon' .. i] = {
            --     name = "",
            --     type = "execute",
            --     width = "half",
            --     order = 102 * i,
            --     hidden = function() 
            --         return not interrupter.spells;
            --     end,
            --     image = function() 
            --         local _, _, icon = GetSpellInfo(interrupter.spells);
                    
            --         return icon and tostring(icon) or "", 18, 18;
            --     end,
            --     disabled = function() return UnitName('player') ~= interrupter.name and not UnitIsGroupLeader("player") end
            -- }

            -- SI.optionsTable.args.assignments.args.spell.args['partymember_spells' .. i] = {
            --     name = L["Spell"],
            --     desc = L["Spell assignment to the player"],
            --     type = "input",
            --     width = "double",
            --     order = 101 * i,
            --     get = function() 
            --         local name = GetSpellInfo(interrupter.spells);

            --         if name then
            --             return name;
            --         else
            --             return L["Invalid Spell Name/ID/Link"];
            --         end                
            --     end,
            --     set = function(self, val) interrupter.spells = val end,
            --     disabled = function() return UnitName('player') ~= interrupter.name and not UnitIsGroupLeader("player") end
            -- }
        end
        
	    LibStub("AceConfigRegistry-3.0"):NotifyChange("SexyInterrupter");
    end

    -- local instance_idx = 1;
    -- local instance_id = EJ_GetInstanceByIndex(instance_idx, true);

    -- while instance_id do
    --     EJ_SelectInstance(instance_id)
    --     local name = EJ_GetInstanceInfo();

    --     SI.optionsTable.args.assignments.args.raids.args['raid_' .. instance_id] = {
    --         name = name,
    --         type = "group",
    --         args = {

    --         }
    --     };

    --     local encounter_idx = 1;
    --     local encounterName, _, encounterId = EJ_GetEncounterInfoByIndex(encounter_idx);

    --     while encounterName do
    --         SI.optionsTable.args.assignments.args.raids.args['raid_' .. instance_id].args['encounter_' .. encounterId] = {
    --             name = encounterName,
    --             type = "group",
    --             args = {

    --             }
    --         };

    --         SI.optionsTable.args.assignments.args.raids.args['raid_' .. instance_id].args['encounter_' .. encounterId].args.assignment = {
    --             name = "Assignment",
    --             type = "input",
    --             width = "double"
    --         };

    --         encounter_idx = encounter_idx + 1;
    --         encounterName, _, encounterId = EJ_GetEncounterInfoByIndex(encounter_idx);
    --     end

    --     instance_idx = instance_idx + 1;
    --     instance_id = EJ_GetInstanceByIndex(instance_idx, true);            
    -- end

    LibStub("AceConfigRegistry-3.0"):RegisterOptionsTable("SexyInterrupter", SI.optionsTable, true);
    SI.optionsFrame = LibStub("AceConfigDialog-3.0"):AddToBlizOptions("SexyInterrupter", "SexyInterrupter");

    SLASH_SEXYINTERRUPTER1, SLASH_SEXYINTERRUPTER2 = '/si', '/sexyinterrupter';

    local function handler(msg, editbox)
        msg = strtrim(msg or '');

        -- hide | show | toggle | list [Fenster]: Fenster ein-/ausblenden (gemeinsam in SexyEditMode)
        local SEM = LibStub("SexyEditMode-1.0", true);

        if SEM and SEM.SlashWindows and SEM:SlashWindows("SexyInterrupter", msg) then return end

        if msg == 'lock' then
            SexyInterrupter:LockFrame();
        elseif msg == 'kicklist' then
            SexyInterrupter:PrintKicklist();
        elseif msg == 'version' then
            DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: Version " .. SI.Version, 1, 0.5, 0);
        elseif msg == 'debug' then
            SexyInterrupter.debug = not SexyInterrupter.debug;
            DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: Debug " .. (SexyInterrupter.debug and "an" or "aus"), 1, 0.5, 0);
        elseif msg == 'comm' then
            -- empfangene Addon-Nachrichten (Kicks, Versionen, Spielerinfos) im Chat zeigen
            SexyInterrupter:ToggleCommLog();
        elseif msg == 'probe' then
            SexyInterrupter:ToggleProbe();
        elseif msg == 'range' then
            -- Rohwerte der Reichweiten-APIs je Gruppenmitglied ausgeben.
            local function S(v)
                if issecretvalue and issecretvalue(v) then return "SECRET"; end
                return tostring(v);
            end

            DEFAULT_CHAT_FRAME:AddMessage("SI range (Kampf: " .. tostring(InCombatLockdown()) .. ")", 1, 0.5, 0);

            for i = 1, math.max(GetNumGroupMembers(), 1) do
                local unit = IsInRaid() and ("raid" .. i) or ("party" .. i);

                if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                    local ir, cr = UnitInRange(unit);
                    local ds, dok;

                    if UnitDistanceSquared then ds, dok = UnitDistanceSquared(unit); end

                    DEFAULT_CHAT_FRAME:AddMessage(string.format(
                        "%s: visible=%s UnitInRange=%s/%s interact4=%s distSq=%s/%s",
                        UnitName(unit) or unit, S(UnitIsVisible(unit)), S(ir), S(cr),
                        CheckInteractDistance and S(CheckInteractDistance(unit, 4)) or "n/a",
                        S(ds), S(dok)), 0.6, 0.8, 1);
                end
            end
        elseif msg == 'marks' or msg == 'marks reset' then
            if SexyInterrupter.DebugMarks then
                SexyInterrupter:DebugMarks(msg == 'marks reset');
            else
                DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: Gegner-Marker-Fenster ist deaktiviert.", 1, 0.5, 0);
            end
        elseif msg == 'roster' then
            -- Diagnose: alle gespeicherten Einträge (SI_Globals.interrupters) und die Zeilen, die daraus entstehen
            local say = function(t) DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: " .. t, 1, 0.5, 0); end
            local solo = not IsInGroup() and not IsInRaid() and not IsPartyLFG();
            say(string.format("Ich: %s-%s (%s), solo=%s, Einträge: %d", UnitName("player"), GetRealmName(), select(2, UnitClass("player")), tostring(solo), #SI_Globals.interrupters));

            for i, v in ipairs(SI_Globals.interrupters) do
                local ab = {};

                for id in pairs(v.abilities or {}) do ab[#ab + 1] = tostring(id); end

                say(string.format("%d: %s (%s, %s) aktiv=%s kann=%s Fähigkeiten=%s", i, tostring(v.fullname or v.name), tostring(v.classEN), tostring(v.role),
                    tostring(v.active), tostring(v.canInterrupt), #ab > 0 and table.concat(ab, ",") or "keine"));
            end

            local rows = SexyInterrupter:GetCurrentInterrupters();
            say("Zeilen im Fenster: " .. #rows);

            for i, r in ipairs(rows) do
                say(string.format("  %d: %s, Zauber %s%s", i, tostring(r.interrupter and (r.interrupter.fullname or r.interrupter.name)), tostring(r.spellId), r.assumed and " (angenommen)" or ""));
            end
        elseif msg == 'kick' then
            SexyInterrupter:MarkOwnInterrupt();
        elseif msg == 'important' or msg:sub(1, 10) == 'important ' then
            -- /si important: alle Zauber nach Blizzards Markierung "wichtig" durchsuchen; /si important <ID>: einen Zauber pruefen
            SexyInterrupter:ScanImportantSpells(strtrim(msg:sub(10)));
        elseif msg == 'add' or msg:sub(1, 4) == 'add ' then
            -- /si add Zaubername: Zauber zur Liste der Instanz; ohne Namen der Zauber, den dein Ziel gerade wirkt (als Makro nutzbar)
            SexyInterrupter:AddKickSpellCommand(strtrim(msg:sub(4)));
        else
            LibStub("AceConfigDialog-3.0"):Open("SexyInterrupter");
        end
    end

    SlashCmdList["SEXYINTERRUPTER"] = handler;
end
