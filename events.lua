local LSM = LibStub("LibSharedMedia-3.0");
local L = LibStub("AceLocale-3.0"):GetLocale("SexyInterrupter", false);

local lastVersionBroadcast;
local rosterRetryPending = false;
local rosterRetryCount = 0;
local isRosterRetry = false;
local MAX_ROSTER_RETRIES = 5;

-- GetSpellBaseCooldown can return nil (unknown spell / client without the
-- data) or 0; returns the base cooldown in seconds or nil.
local function GetBaseCooldownSeconds(spellId)
	local cooldownMs = GetSpellBaseCooldown and GetSpellBaseCooldown(spellId);

	if not cooldownMs or cooldownMs <= 0 then
		return nil;
	end

	return cooldownMs / 1000;
end

-- Besitzer-Token zu einem Pet-Token ("pet" -> "player", "partypetN" -> "partyN",
-- "raidpetN" -> "raidN"); nil für alles andere.
local function PetOwnerUnit(unit)
	if unit == "pet" then
		return "player";
	end

	local n = unit:match("^partypet(%d+)$");

	if n then
		return "party" .. n;
	end

	n = unit:match("^raidpet(%d+)$");

	if n then
		return "raid" .. n;
	end

	return nil;
end

-- /si debug: wenn das Spiel eine Aktion eines Addons blockt ("Interface action failed because of an AddOn"), steht im Chat, welches Addon und
-- welche Funktion es war (die Meldung selbst nennt beides nicht)
do
	local blocked = CreateFrame("Frame");
	blocked:RegisterEvent("ADDON_ACTION_BLOCKED");
	blocked:RegisterEvent("ADDON_ACTION_FORBIDDEN");
	blocked:SetScript("OnEvent", function(_, event, addon, func)
		if SexyInterrupter.debug then
			DEFAULT_CHAT_FRAME:AddMessage("SI debug: " .. event .. ": Addon " .. tostring(addon) .. ", Funktion " .. tostring(func) .. ", Kampf " .. tostring(InCombatLockdown()), 1, 0.3, 0.3);
		end
	end);
end

-- Eintrag für ein Gruppenmitglied aus den Einheitendaten anlegen oder auffrischen. Spieler ohne SexyInterrupter antworten nie auf
-- "requestuser", ohne diesen Weg gäbe es für sie keinen Eintrag, und ihre Kicks würden weder angezeigt noch zugeordnet. Bekommt
-- ein Eintrag später doch eine Antwort (ReceiveUserInformation), überschreibt die genauere Rolle/Klasse diese Werte.
function SexyInterrupter:EnsureUnitEntry(unit, interrupter, name, realm)
	local fullname = (realm and realm ~= "") and (name .. '-' .. realm) or name;
	local class, classEN = UnitClass(unit);

	if not classEN or (issecretvalue and issecretvalue(classEN)) then
		return interrupter;
	end

	if not interrupter then
		interrupter = {
			name = name,
			realm = realm,
			fullname = fullname,
			class = class,
			classEN = classEN,
			classColor = RAID_CLASS_COLORS[classEN],
			cooldown = 0,
			readyTime = 0,
			inrange = true,
			overrideprio = false,
		};

		tinsert(SI_Globals.interrupters, interrupter);
	end

	interrupter.level = UnitLevel(unit);   -- für die Kicks, die die Klasse ab einer Stufe hat (SI.classKicks)

	-- Rolle/Klasse nur auffrischen, solange keine Addon-Antwort (talents) vorliegt
	if interrupter.talents == nil then
		interrupter.class = interrupter.class or class;
		interrupter.classEN = interrupter.classEN or classEN;
		interrupter.classColor = interrupter.classColor or RAID_CLASS_COLORS[classEN];
		interrupter.role = SexyInterrupter:PlainRole(UnitGroupRolesAssigned(unit)) or interrupter.role or 'NONE';

		if interrupter.classEN and interrupter.role ~= 'NONE' then
			interrupter.canInterrupt = SexyInterrupter:GuessCanInterrupt(interrupter);
		else
			interrupter.canInterrupt = true;
		end

		if interrupter.role == 'HEALER' then
			interrupter.prio = 3;
		elseif interrupter.role == 'DAMAGER' then
			interrupter.prio = 2;
		elseif interrupter.role == 'TANK' then
			interrupter.prio = 1;
		end
	end

	return interrupter;
end

function SexyInterrupter:GROUP_ROSTER_UPDATE()
	-- Reset everyone first, then re-establish the local player unconditionally
	-- (UpdateOwnInterrupter recomputes canInterrupt for real, including
	-- whether an interrupt spell is actually trained) - solo or grouped.
	-- Previously this only ran the reset/self-update inside the "grouped"
	-- branch, so a stale group-mate entry (or a stale canInterrupt=true for
	-- yourself, from before you'd trained an interrupt) never got cleared
	-- after leaving a group, and the bar/flash kept showing it forever.
	--
	-- Entries are NOT blanket-deactivated up front anymore: that made every
	-- group-mate's bar depend on the name lookup below succeeding again in
	-- this very pass, and it fails whenever a unit's name isn't loaded yet
	-- (loading screens, zone changes) or the realm spelling differs - the
	-- bar then vanished until some later event. Instead, entries are only
	-- deactivated at the end, and only if they are provably not in the group.
	local present = {};
	local unresolved = false;

	-- A real game event (not our own retry timer) starts a fresh retry budget.
	if not isRosterRetry then
		rosterRetryCount = 0;
	end

	isRosterRetry = false;

	SexyInterrupter:UpdateOwnInterrupter();

	present[SexyInterrupter:GetInterrupter(select(1, UnitName("player")) .. '-' .. GetRealmName())] = true;

	if IsInGroup() or IsInRaid() or IsPartyLFG() then
		for i = 1, GetNumGroupMembers() do
			local unit = "party" .. i;

			if IsInRaid() then
				unit = "raid" .. i;
			end
			
			if not UnitExists(unit) then
				-- In a party (not raid) the last slot is the local player, which has
				-- no partyN token. Any OTHER missing token is a member whose unit
				-- isn't loaded yet - can't conclude anything about them.
				if IsInRaid() or i ~= GetNumGroupMembers() then
					unresolved = true;
				end

				unit = 'player';
			end

			local interrupter, nameKnown, name, realm = SexyInterrupter:GetInterrupterByUnit(unit);
			local fullname = name;

			if not nameKnown then
				-- Name not loaded yet: we can't tell who this slot is, so we must
				-- not conclude that anybody has left.
				unresolved = true;
			elseif realm ~= "" and realm ~= nil then
				fullname = name .. '-' .. realm;
			end

			if nameKnown and unit ~= 'player' and not UnitIsUnit(unit, 'player') then
				interrupter = SexyInterrupter:EnsureUnitEntry(unit, interrupter, name, realm);
			end

			if interrupter ~= nil then
				present[interrupter] = true;

				-- Sofort wieder aktiv setzen: der Spieler ist laut aktueller
				-- Gruppen-Iteration JETZT nachweislich noch in der Gruppe, es
				-- muss nicht auf die asynchrone 'requestuser'-Comm-Antwort
				-- unten gewartet werden. Ohne dies blieb active=false (vom
				-- Reset oben) bis die Antwort eintrifft - sichtbar als kurzes
				-- Verschwinden/Neu-Rendern aller Mitspieler-Balken bei JEDEM
				-- GROUP_ROSTER_UPDATE, u.a. bei jedem Gebietswechsel/Ladebild-
				-- schirm (PLAYER_ENTERING_WORLD loest denselben Handler aus).
				interrupter.active = true;

				if not UnitIsConnected(unit) then
					interrupter.offline = true;
				else 
					interrupter.offline = false;
				end
				
				if UnitIsAFK(unit) then
					interrupter.afk = true;
				else
					interrupter.afk = false;
				end
				
				if UnitIsDeadOrGhost(unit) then
					interrupter.dead = true;
				else
					interrupter.dead = false;
				end
				
				local inRange = SexyInterrupter:UnitInRangeCompat(unit);

				if inRange ~= nil then
					interrupter.inrange = inRange;
				end
			end

			-- Only ask for the user info of members we don't know yet (and never
			-- for ourselves): a request per member on EVERY roster update, each
			-- answered by a full 'userinfos' broadcast, meant O(n^2) addon traffic
			-- in raids (and on every zone change).
			if nameKnown and unit ~= 'player' and (interrupter == nil or interrupter.talents == nil) then
				SexyInterrupter:SendMessage("requestuser", fullname);
			end
		end

		-- Version info is only worth broadcasting occasionally.
		local now = GetTime();

		if not lastVersionBroadcast or now - lastVersionBroadcast > 30 then
			lastVersionBroadcast = now;
			SexyInterrupter:SendMessage("versioninfo", SexyInterrupter.Version);
		end
	end

	if unresolved and rosterRetryCount < MAX_ROSTER_RETRIES then
		-- Some slot's name wasn't available: keep everybody as they are and
		-- look again shortly instead of guessing (a bounded number of times -
		-- a slot that never resolves must not keep us polling forever or block
		-- removing members who really left).
		if not rosterRetryPending then
			rosterRetryPending = true;

			C_Timer.After(1.5, function()
				rosterRetryPending = false;
				rosterRetryCount = rosterRetryCount + 1;
				isRosterRetry = true;
				SexyInterrupter:GROUP_ROSTER_UPDATE();
			end);
		end
	else
		for _, value in pairs(SI_Globals.interrupters) do
			if not present[value] then
				value.active = false;
			end
		end
	end

	SexyInterrupter:UpdateInterrupterSettings();

	-- Re-render immediately so leaving a group (or the local canInterrupt
	-- re-check above) takes effect on screen right away, instead of only on
	-- the next comm message or spell cast. UpdateUI()'s own numRows==0 check
	-- already hides the anchor correctly (editing mode is handled there too),
	-- so no separate manual Hide() is needed here.
	SexyInterrupter:UpdateUI();
	SexyInterrupter:UpdateInterrupterStatus();
end

local function GetSpellCooldownCompat(spellId)
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(spellId);

		if info then
			return info.startTime, info.duration;
		end

		return nil, nil;
	elseif GetSpellCooldown then
		return GetSpellCooldown(spellId);
	end

	return nil, nil;
end

-- Manual counterpart to COMBAT_LOG_EVENT_UNFILTERED (see RegisterEvents() in
-- core.lua): triggered via the "/si kick" slash command. Scans the player's
-- own known interrupt spells for one that's currently on cooldown
-- (GetSpellCooldown isn't combat-log-restricted) and broadcasts that as
-- "just used" to the group, the same way the old combat-log handler did.
function SexyInterrupter:MarkOwnInterrupt()
	if not SI_Globals or SI_Globals.numInterrupters == 0 then
		return;
	end

	local interrupter = SexyInterrupter:GetInterrupter(select(1, UnitName("player")));

	if not interrupter then
		return;
	end

	local foundSpellId, cooldownLeft, foundDuration;

	for _, spellId in ipairs(self.interruptSpells) do
		local start, duration = GetSpellCooldownCompat(spellId);

		-- Ignore the ~1.5s global cooldown; only a real interrupt cooldown counts.
		if start and start > 0 and duration and duration > 2 then
			-- Remaining time, not the full duration - otherwise running this
			-- some seconds after the kick overstates the cooldown everywhere.
			local remaining = start + duration - GetTime();

			if remaining > 0 then
				foundSpellId = spellId;
				cooldownLeft = remaining;
				foundDuration = duration;
				break;
			end
		end
	end

	if not cooldownLeft then
		DEFAULT_CHAT_FRAME:AddMessage(L["Addon name"] .. ": " .. L["Could not detect an active interrupt cooldown."], 1, 0.5, 0);
		return;
	end

	interrupter.abilities = interrupter.abilities or {};
	interrupter.abilities[foundSpellId] = {
		cooldown = foundDuration,
		readyTime = GetTime() + cooldownLeft,
	};

	SexyInterrupter:UpdateInterrupterStatus();
	SexyInterrupter:SendInterrupt(interrupter.name, foundSpellId, cooldownLeft);
end

-- Aktive Cooldown-Prüfung für die EIGENEN Interrupts: feuert, sobald sich
-- irgendein Cooldown ändert (z. B. auch durch geteilte Cooldowns wie die
-- Schamanen-Schocks oder Cooldown-Verkürzungen) und meldet einen neu aktiven
-- Interrupt-Cooldown an die Gruppe, ohne dass der Interrupt selbst gecastet
-- werden muss. Fremde Cooldowns sind nicht lesbar - die melden deren eigene
-- Clients über denselben Weg.
function SexyInterrupter:SPELL_UPDATE_COOLDOWN()
	if not SI_Globals or SI_Globals.numInterrupters == 0 then
		return;
	end

	-- Das Event feuert sehr oft: höchstens alle 0,2 s prüfen.
	local now = GetTime();

	if self.lastCooldownScan and now - self.lastCooldownScan < 0.2 then
		return;
	end

	self.lastCooldownScan = now;

	local interrupter = SexyInterrupter:GetInterrupter(select(1, UnitName("player")));

	if not interrupter then
		return;
	end

	local seenFamily = {};

	for _, spellId in ipairs(self.interruptSpells) do
		local family = self.spellFamily[spellId] or spellId;

		if not seenFamily[family] then
			local start, duration = GetSpellCooldownCompat(spellId);

			-- Geheime Werte (im Kampf möglich) und die ~1,5 s Global Cooldown überspringen.
			if start and duration and not (issecretvalue and (issecretvalue(start) or issecretvalue(duration)))
				and start > 0 and duration > 2 then
				local readyTime = start + duration;

				if readyTime > now then
					seenFamily[family] = true;

					local known = interrupter.abilities and interrupter.abilities[spellId];

					-- Nur melden, wenn wir diesen Cooldown noch nicht kennen.
					if not known or math.abs((known.readyTime or 0) - readyTime) > 0.5 then
						interrupter.abilities = interrupter.abilities or {};
						interrupter.abilities[spellId] = { cooldown = duration, readyTime = readyTime };

						SexyInterrupter:UpdateInterrupterStatus();
						SexyInterrupter:SendInterrupt(interrupter.name, spellId, readyTime - now);
					end
				end
			end
		end
	end
end

function SexyInterrupter:COMBAT_LOG_EVENT_UNFILTERED()
	local timestamp, event, _, sourceGUID, sourceName, sourceFlags, sourceRaidFlags, destGUID, destName, destFlags, destRaidFlags, extraArg1, extraArg2, extraArg3, extraArg4, extraArg5, extraArg6, extraArg7, extraArg8, extraArg9, extraArg10 = CombatLogGetCurrentEventInfo()

	local spellName = extraArg2;
    local spellId = extraArg1;
	local spells = self.interruptSpells;

	if SI_Globals.numInterrupters > 0 then
		if event == "SPELL_CAST_SUCCESS" then
			if self.interruptSpellSet[spellId] then
				local cooldown = GetBaseCooldownSeconds(spellId);
				local interrupter = SexyInterrupter:GetInterrupter(sourceName);

				if interrupter and cooldown then
					local cooldownLeft = cooldown;
					
					-- Shadowpriest talent
					if spellId == 15487 and interrupter.talents ~= nil and strfind(interrupter.talents, '263716') then
						cooldownLeft = cooldownLeft - 15;
					end

					interrupter.cooldown = cooldownLeft;
					interrupter.readyTime = GetTime() + cooldownLeft;
					
					SexyInterrupter:UpdateInterrupterStatus();

					if UnitName("player") == interrupter.name then
						SexyInterrupter:SendInterrupt(interrupter.name, interrupter.cooldown);
					end
				end
			end
		elseif event == 'SPELL_INTERRUPT' then
			if self.db.profile.notification.interruptmessage and (sourceGUID == UnitGUID('player') or sourceGUID == UnitGUID('pet')) then
				SexyInterrupter:ShowInterruptMessage(destName, extraArg4, extraArg5);
			end
		end
	end
end

function SexyInterrupter:PLAYER_SPECIALIZATION_CHANGED(...)
	local event, unitTarget, arg1, arg2, arg3, arg4 = ...;
	local name, realm = UnitName(unitTarget);
	local interrupter = SexyInterrupter:GetInterrupter(name, realm);

	if interrupter ~= nil then
		-- GetSpecializationRoleCompat() fragt (wie ihr Name andeutet, aber wie
		-- es hier vorher NICHT beachtet wurde) immer den EIGENEN Charakter ab,
		-- unabhaengig von unitTarget - fuer den eigenen unitTarget also korrekt,
		-- fuer JEDEN anderen aber falsch (dessen Rolle wurde faelschlich mit der
		-- eigenen ueberschrieben). Nur fuer unitTarget=='player' verwenden, sonst
		-- direkt UnitGroupRolesAssigned(unitTarget) - vorher stand hier ebenfalls
		-- hart "player" statt unitTarget, derselbe Bug ein zweites Mal.
		if unitTarget == 'player' then
			interrupter.role = SexyInterrupter:GetSpecializationRoleCompat();
		else
			interrupter.role = nil;
		end

		if interrupter.role == nil then
			interrupter.role = SexyInterrupter:PlainRole(UnitGroupRolesAssigned(unitTarget)) or 'NONE';
		end

		if interrupter.classEN and interrupter.role ~= 'NONE' then
			interrupter.canInterrupt = SexyInterrupter:GuessCanInterrupt(interrupter);
		else
			interrupter.canInterrupt = true;
		end

		if unitTarget == 'player' and interrupter.canInterrupt then
			interrupter.canInterrupt = SexyInterrupter:PlayerKnowsAnyInterruptSpell();
		end

		if interrupter.role == 'HEALER' then
			interrupter.prio = 3;
		elseif interrupter.role == 'DAMAGER' then
			interrupter.prio = 2;
		elseif interrupter.role == 'TANK' then
			interrupter.prio = 1;
		end

		-- Eigene Rollenaenderung an die Gruppe broadcasten - sonst erfahren
		-- Mitspieler davon erst beim naechsten vollstaendigen Roster-Sync
		-- (Gruppe verlassen/beitreten, Gebietswechsel). SendUserInformation()
		-- erwartet einen exakt passenden "target"-Namen (intern per erneutem,
		-- eigenem UnitName("player")-Abgleich) - hier reicht es, direkt dieselbe
		-- 'userinfos'-Nachricht zu bauen und ohne den Zielabgleich zu senden,
		-- da wir bereits wissen dass es um uns selbst geht.
		if unitTarget == 'player' then
			local infos = { class = interrupter.class, classEN = interrupter.classEN, role = interrupter.role, talents = '' };
			SexyInterrupter:SendMessage('userinfos', infos);
		end

		-- Und lokal sofort neu rendern (Sortierung nach Prio haengt von der
		-- Rolle ab).
		SexyInterrupter:UpdateUI();
		SexyInterrupter:UpdateInterrupterStatus();
	end
end

function SexyInterrupter:PARTY_MEMBER_DISABLE(...)
	local event, unitTarget, arg1, arg2, arg3, arg4 = ...;
	local name, realm = UnitName(unitTarget);
	local interrupter = SexyInterrupter:GetInterrupter(name, realm);

	if interrupter ~= nil then
		-- PARTY_MEMBER_DISABLE also fires for members that are merely far away
		-- / in another phase - only treat them as offline if they really are.
		interrupter.offline = not UnitIsConnected(unitTarget);
	end	
end

function SexyInterrupter:PARTY_MEMBER_ENABLE(...)
	local event, unitTarget, arg1, arg2, arg3, arg4 = ...;
	local name, realm = UnitName(unitTarget);
	local interrupter = SexyInterrupter:GetInterrupter(name, realm);

	if interrupter ~= nil then
		interrupter.offline = not UnitIsConnected(unitTarget);
	end	
end


function SexyInterrupter:UNIT_SPELLCAST_CHANNEL_START(...) 
	local event, unitTag, castGUID, spellID = ...;

	if (unitTag == "target" or self:IsPlateCaster(unitTag)) and SI_Globals.numInterrupters > 0 then
		local name, text, texture, startTime, endTime, isTradeSkill, notInterruptible, spellID = UnitChannelInfo(unitTag);

		SexyInterrupter:ShowInterruptWarning(notInterruptible, startTime, endTime, name, texture, spellID, unitTag);
	end
end

function SexyInterrupter:UNIT_SPELLCAST_START(...)
	local event, unitTag, castGUID, spellID = ...;

	if (unitTag == "target" or self:IsPlateCaster(unitTag)) and SI_Globals.numInterrupters > 0 then
		local name, text, texture, startTimeMS, endTimeMS, isTradeSkill, castID, notInterruptible, spellId = UnitCastingInfo(unitTag);

		-- Was passing the wrong locals (startTime/endTime, always nil - never
		-- declared in this function) instead of the ones actually captured
		-- above, so ShowInterruptWarning's timeVisible-from-cast-length logic
		-- never triggered and silently always fell back to its 10s default.
		SexyInterrupter:ShowInterruptWarning(notInterruptible, startTimeMS, endTimeMS, name, texture, spellId, unitTag);
	end
end

-- Ein Zauber am Ziel wird mitten im Wirken nicht mehr unterbrechbar (z. B. ein Schild): der Hinweis verschwindet
function SexyInterrupter:UNIT_SPELLCAST_NOT_INTERRUPTIBLE(...)
	local event, unitTag = ...;

	if unitTag == "target" then
		SexyInterrupterBlueWarningFrame:Hide();
		SexyInterrupterInterruptNowText:HideAlert();
	end
end

-- ... oder wird unterbrechbar, nachdem er beim Start gesperrt war: dann kommt der Hinweis nachtraeglich (nur wenn der Start
-- wegen "nicht unterbrechbar" still blieb, sonst gaebe es ihn doppelt)
function SexyInterrupter:UNIT_SPELLCAST_INTERRUPTIBLE(...)
	local event, unitTag = ...;

	if unitTag ~= "target" or not self.castLocked or SI_Globals.numInterrupters <= 0 then
		return;
	end

	local name, text, texture, startMS, endMS, _, castID, notInterruptible, spellId = UnitCastingInfo("target");

	if name == nil then
		name, text, texture, startMS, endMS, _, notInterruptible, spellId = UnitChannelInfo("target");
	end

	if name ~= nil then
		self:ShowInterruptWarning(notInterruptible, startMS, endMS, name, texture, spellId);
	end
end

function SexyInterrupter:UNIT_SPELLCAST_STOP(...)
	local event, unitTag, castGUID, spellID = ...;

    if unitTag == "target" or (unitTag and unitTag == self.alertUnit) then
        self.castLocked = false;

        -- Flash unabhängig vom Text beenden: ist "Show message" aus, wird der Text
        -- nie sichtbar und der Flash blieb sonst endlos stehen.
		SexyInterrupterBlueWarningFrame:Hide();

		SexyInterrupterInterruptNowText:HideAlert();
	end
end

-- Automatic interrupt-cooldown detection, replacing the COMBAT_LOG_EVENT_UNFILTERED
-- handler above (which can't be registered right now). UNIT_SPELLCAST_SUCCEEDED
-- isn't part of the restricted combat-log event family, and fires for any unit
-- we're registered for (we register broadly, like the other UNIT_SPELLCAST_*
-- handlers, and filter by name below) with a plain numeric spellID in normal
-- group content. Mirrors the SPELL_CAST_SUCCESS branch of the old handler.
-- Zaubername -> Rang-1-ID der Familie (einmal aus den bekannten Familien aufgebaut,
-- sprachunabhängig, da der Name vom Client kommt).
-- Gemessene Abklingzeit: Kickt ein Mitspieler (lesbare Zauber-ID) erneut, bevor die angenommene Abklingzeit um ist, aber nicht
-- früher als MIN_RATIO davon, ist seine echte Abklingzeit kürzer (Talente, Verkürzungen). Der Messwert gilt dann für ihn und diesen
-- Zauber, nur bis zum /reload. Geratene Kicks (AttributeKick) setzen keinen Startzeitpunkt, damit ein falscher Treffer nichts verfälscht.
local MIN_RATIO = 0.6
local learnedCooldowns = {}

local function LearnKey(interrupter, spellId)
	return tostring(interrupter.fullname or interrupter.name) .. "#" .. tostring(spellId);
end

-- Abklingzeit des Kicks: gemessener Wert, sonst der angegebene Standardwert. measure = true nur bei sicher erkanntem Kick.
function SexyInterrupter:KickCooldown(interrupter, spellId, base, now, measure)
	local key = LearnKey(interrupter, spellId);
	local previous = interrupter.abilities and interrupter.abilities[spellId];

	if measure and previous and previous.startedAt then
		local measured = now - previous.startedAt;

		if measured >= base * MIN_RATIO and measured < (learnedCooldowns[key] or base) then
			learnedCooldowns[key] = measured;

			if self.debug then
				DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug:   -> Abklingzeit von %s gemessen: %.1f s (Standard %s s)", tostring(interrupter.name), measured, tostring(base)), 1, 0.6, 0.4);
			end
		end
	end

	return learnedCooldowns[key] or base;
end

-- Kommt ein Mitspieler als Kicker in Frage? Nur wer in der Gruppe kicken kann und einen bereiten Kick hat (oder noch keinen
-- gesehen hat).
function SexyInterrupter:CouldKick(name, now)
	local interrupter = SexyInterrupter:GetInterrupter(name);

	if not interrupter or not interrupter.active or not interrupter.canInterrupt then
		return false;
	end

	if interrupter.abilities and next(interrupter.abilities) then
		for _, ability in pairs(interrupter.abilities) do
			if (ability.readyTime or 0) <= now + 1 then
				return true;
			end
		end

		return false;
	end

	return true;
end

local function SpellNameOf(spellId)
	if C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(spellId);
	end

	return GetSpellInfo and (GetSpellInfo(spellId));
end

function SexyInterrupter:RootSpellByName(spellID)
	if not self.nameRoots then
		self.nameRoots = {};

		for _, root in ipairs({ 8042, 72, 1766, 6552, 19244, 119910 }) do
			local n = SpellNameOf(root);

			if n then
				self.nameRoots[n] = root;
			end
		end
	end

	local n = SpellNameOf(spellID);

	return n and self.nameRoots[n] or nil;
end

function SexyInterrupter:UNIT_SPELLCAST_SUCCEEDED(...)
	local event, unitTarget, castGUID, spellID = ...;
	-- /si debug: warum ein Kick eines Gruppenmitglieds nicht gezählt wird (nur für Gruppen-Units, siehe Zeile darunter)
	local groupUnit = unitTarget and (unitTarget == "player" or PetOwnerUnit(unitTarget) or unitTarget:match("^party%d+$") or unitTarget:match("^raid%d+$"));
	local function Why(text)
		if self.debug and groupUnit then
			DEFAULT_CHAT_FRAME:AddMessage("SI debug:   -> " .. text, 1, 0.6, 0.4);
		end
	end

	-- /si debug: Casts von Gruppen-Units im Chat ausgeben, um fehlende/andere
	-- Spell-IDs zu finden.
	if self.debug and unitTarget and (unitTarget == "player" or PetOwnerUnit(unitTarget) or unitTarget:match("^party%d+$") or unitTarget:match("^raid%d+$")) then
		local secret = issecretvalue and issecretvalue(spellID);

		DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: %s (%s) spellID=%s interrupt=%s rows=%s",
			unitTarget, UnitName(unitTarget) or "?",
			secret and "SECRET" or tostring(spellID),
			secret and "?" or tostring(self.interruptSpellSet[spellID] == true),
			tostring(SI_Globals.numInterrupters)), 0.6, 0.8, 1);
	end

	-- spellID (and castGUID) can come through as a "secret" value - Blizzard's
	-- newer protected-info guard - for casts from units outside normal group
	-- content (e.g. nameplate/world units), not just rated PvP as originally
	-- assumed. A secret value can't even be passed into tContains(); there's
	-- no way to tell whether it's one of our interrupt spells, so just skip
	-- this cast instead of erroring.
	if not unitTarget or SI_Globals.numInterrupters == 0 then
		return;
	end

	if issecretvalue and issecretvalue(spellID) then
		-- Mitspieler: über die Zeit einer gleichzeitigen Unterbrechung zuordnen (NoteSecretCast)
		local owner = PetOwnerUnit(unitTarget) or unitTarget;

		if (owner:match("^party%d+$") or owner:match("^raid%d+$")) and not UnitIsUnit(owner, "player") then
			Why("Zauber-ID geheim (im Kampf): Zuordnung über eine gleichzeitige Unterbrechung");
			self:NoteSecretCast(owner);
		else
			Why("Zauber-ID geheim (im Kampf): nicht auswertbar");
		end
		return;
	end

	-- Zauber mit gemeinsamem Cooldown (Schamanen-Schocks) laufen als Nutzung des
	-- Interrupts, ohne selbst ein Kick zu sein.
	local sharedAs = self.sharedCooldownSpells[spellID];

	if not self.interruptSpellSet[spellID] and not sharedAs then
		-- Unbekannte ID (z. B. andere Ränge/IDs auf Forever): über den Zaubernamen
		-- auf die bekannte Familie (Rang 1) abbilden.
		local root = self:RootSpellByName(spellID);

		if not root then
			return;
		end

		spellID = root;
	end

	local isKick = not sharedAs;

	if isKick and (unitTarget == "player" or unitTarget == "pet") then
		self.ownKickAt = GetTime();
	end

	if sharedAs then
		spellID = sharedAs;
	end

	-- Pet-Zauber (z. B. Spell Lock des Wichtels/Teufelsjägers) zählen für den
	-- Besitzer: Pet-Unit auf den Besitzer-Token abbilden und ganz normal
	-- weiterverarbeiten.
	unitTarget = PetOwnerUnit(unitTarget) or unitTarget;

	-- We register for every unit; only group members' own unit tokens count.
	-- Otherwise an enemy/NPC with the same name as a group member (via
	-- nameplateN/target/focus) would start and broadcast that member's
	-- cooldown, and a member who is also our target/focus fires twice.
	if unitTarget ~= "player" then
		if not (unitTarget:match("^party%d+$") or unitTarget:match("^raid%d+$")) or UnitIsUnit(unitTarget, "player") then
			return;
		end
	end

	local name, realm = UnitName(unitTarget);

	if not name then
		return;
	end

	-- UnitName()'s realm return ist NICHT zuverlässig leer für die eigenen
	-- Einträge - auf diesem Client (verbundene Realms?) liefert es für
	-- unitTarget="player" einen internen/abgekürzten Realm-Token (z. B. "Kuh"
	-- statt des echten Realmnamens), der weder mit dem in
	-- UpdateOwnInterrupter() über GetRealmName() gebauten "Name-Realm" noch
	-- mit dem dort gespeicherten bloßen "Name" übereinstimmt - die Suche
	-- schlug dadurch für den eigenen eben genutzten Interrupt IMMER fehl und
	-- SendInterrupt wurde nie aufgerufen. Erst den bloßen Namen probieren
	-- (passt zu value.name in GetInterrupter), dann - falls nötig - mit dem
	-- ECHTEN Realmnamen (GetRealmName(), nicht UnitName()s eigenem
	-- Realm-Rückgabewert) als Fallback.
	local interrupter = SexyInterrupter:GetInterrupter(name);

	if not interrupter and unitTarget == "player" then
		interrupter = SexyInterrupter:GetInterrupter(name .. '-' .. GetRealmName());
	end

	if not interrupter then
		Why(string.format("Kick, aber %s steht nicht in der Interrupter-Liste", tostring(name)));
		return;
	end

	local cooldownLeft = GetBaseCooldownSeconds(spellID) or self.fallbackCooldowns[spellID];

	if not cooldownLeft then
		Why(string.format("Kick von %s, aber keine Abklingzeit für Zauber %s bekannt (GetSpellBaseCooldown leer, kein Ersatzwert)", tostring(name), tostring(spellID)));
		return;
	end

	Why(string.format("gezählt: %s, Zauber %s, Abklingzeit %s s", tostring(name), tostring(spellID), tostring(cooldownLeft)));

	-- Shadowpriest talent
	if spellID == 15487 and interrupter.talents ~= nil and strfind(interrupter.talents, '263716') then
		cooldownLeft = cooldownLeft - 15;
	end

	-- eigene Abklingzeit kommt echt aus SPELL_UPDATE_COOLDOWN; bei den anderen messen (nur bei einem echten Kick)
	local castAt = GetTime();

	if unitTarget ~= "player" then
		cooldownLeft = SexyInterrupter:KickCooldown(interrupter, spellID, cooldownLeft, castAt, isKick);
	end

	interrupter.abilities = interrupter.abilities or {};
	interrupter.abilities[spellID] = {
		cooldown = cooldownLeft,
		readyTime = castAt + cooldownLeft,
		startedAt = isKick and unitTarget ~= "player" and castAt or nil,
	};

	-- Für den festen Rotationsmodus: dieser Spieler hat zuletzt gekickt.
	if isKick then
		SexyInterrupter.lastKicker = interrupter;
	end

	SexyInterrupter:UpdateInterrupterStatus();

	if UnitName("player") == interrupter.name then
		SexyInterrupter:SendInterrupt(interrupter.name, spellID, cooldownLeft);
	end
end

-- Ein Zauber wurde unterbrochen: Wer ihn unterbrochen hat (interruptedBy, eine GUID), liefern neuere Clients mit, bei gewirkten
-- Zaubern in UNIT_SPELLCAST_INTERRUPTED, bei kanalisierten in UNIT_SPELLCAST_CHANNEL_STOP (wie NaowhForevers Fokus-Zauberbalken).
-- So werden Kicks auch von Spielern ohne Addon erkannt, solange wir den Zauber des Gegners sehen. Welcher Zauber benutzt wurde,
-- steht nicht dabei: es zaehlt ein schon gesehener Kick des Spielers, der bereit war, sonst der typische Kick seiner Klasse
-- (SI.defaultInterrupt). /si debug schreibt jedes Ereignis mit. Gemessen auf Forever: im Kampf ist interruptedBy geheim (dann
-- laesst sich niemand zuordnen), ausserhalb des Kampfes lesbar.
function SexyInterrupter:UNIT_SPELLCAST_INTERRUPTED(...)
	local event, unitTarget, castGUID, spellID, interruptedBy = ...;

	self:NoteInterruptedBy(event, unitTarget, interruptedBy);
end

function SexyInterrupter:UNIT_SPELLCAST_CHANNEL_STOP(...)
	local event, unitTarget, castGUID, spellID, interruptedBy = ...;

	self:UNIT_SPELLCAST_STOP(...);

	-- ohne Unterbrecher (nil oder "") endete der Kanal von selbst
	if (issecretvalue and issecretvalue(interruptedBy)) or (interruptedBy and interruptedBy ~= "") then
		self:NoteInterruptedBy(event, unitTarget, interruptedBy);
	end
end

-- Name des Spielers hinter einer GUID: ueber seine Einheit (bei Begleitern wie dem Teufelsjaeger die des Besitzers), sonst ueber
-- GetPlayerInfoByGUID / UnitNameFromGUID. Gibt Name und Einheit zurueck (die Einheit nur, wenn sie bekannt ist).
local function NameFromGUID(guid)
	if UnitTokenFromGUID then
		local ok, unit = pcall(UnitTokenFromGUID, guid);

		if ok and type(unit) == "string" and not (issecretvalue and issecretvalue(unit)) then
			unit = PetOwnerUnit(unit) or unit;

			local name = UnitName(unit);

			if name and not (issecretvalue and issecretvalue(name)) then
				return name, unit;
			end
		end
	end

	local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid);

	if ok and name and not (issecretvalue and issecretvalue(name)) then
		return name;
	end

	if UnitNameFromGUID then
		local ok2, name2 = pcall(UnitNameFromGUID, guid);

		if ok2 and name2 and not (issecretvalue and issecretvalue(name2)) then
			return name2;
		end
	end
end

function SexyInterrupter:NoteInterruptedBy(event, unitTarget, interruptedBy)
	local secret = issecretvalue and issecretvalue(interruptedBy);

	if self.debug then
		local who;

		if secret then
			who = "SECRET";
		elseif interruptedBy and interruptedBy ~= "" then
			who = tostring(NameFromGUID(interruptedBy) or interruptedBy);
		else
			who = "nil";
		end

		DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: %s unit=%s interruptedBy=%s",
			tostring(event), tostring(unitTarget), who), 0.6, 0.8, 1);
	end

	if secret and SI_Globals.numInterrupters > 0 then
		self:NoteSecretKick();
		return;
	end

	if secret or not interruptedBy or interruptedBy == "" or SI_Globals.numInterrupters == 0 then
		return;
	end

	-- Der Kick kommt fuer jede Einheit, unter der wir den Gegner sehen (Ziel, Fokus, Namensschild): nur einmal zaehlen
	local now = GetTime();

	if self.lastKickBy == interruptedBy and now - (self.lastKickAt or 0) < 0.5 then
		return;
	end

	self.lastKickBy, self.lastKickAt = interruptedBy, now;

	local name, unit = NameFromGUID(interruptedBy);

	-- eigene Kicks erkennt UNIT_SPELLCAST_SUCCEEDED; NPCs liefern keinen Spielernamen
	if not name or name == UnitName("player") or (unit and UnitIsUnit(unit, "player")) then
		return;
	end

	self:AttributeKick(name, now);
end

-- Einem Mitspieler einen Kick zuschreiben, dessen Zauber wir nicht kennen (Unterbrecher aus UNIT_SPELLCAST_INTERRUPTED oder
-- zeitgleicher geheimer Zauber, siehe NoteSecretCast): ein bekannter Kick, der bereit war, sonst der typische Kick seiner Klasse.
function SexyInterrupter:AttributeKick(name, now)
	local function Why(text)
		if self.debug then DEFAULT_CHAT_FRAME:AddMessage("SI debug:   -> " .. text, 1, 0.6, 0.4); end
	end

	local interrupter = SexyInterrupter:GetInterrupter(name);

	if not interrupter or not interrupter.active or not interrupter.canInterrupt then
		Why(string.format("Kick von %s nicht gezählt: %s", tostring(name),
			not interrupter and "nicht in der Interrupter-Liste" or (not interrupter.active and "nicht aktiv in der Gruppe" or "kann laut Klasse/Rolle nicht unterbrechen")));
		return;
	end

	-- Welcher Zauber? Ein schon gesehener, der bereit war, dann die Kicks der Klasse, die er noch nicht benutzt hat (Forever, SI.classKicks;
	-- Tanks zuerst der niedrigere Kick, z. B. Schildschlag, alle anderen der höhere, z. B. Zuschlagen), sonst der typische der Klasse.
	local spellId = nil;
	local candidates, seen, known = {}, {}, false;

	if interrupter.abilities and next(interrupter.abilities) then
		known = true;

		local ids = {};

		for id in pairs(interrupter.abilities) do
			tinsert(ids, id);
		end

		table.sort(ids);

		for _, id in ipairs(ids) do
			seen[self.spellFamily[id] or id] = true;

			if (interrupter.abilities[id].readyTime or 0) <= now + 1 then
				tinsert(candidates, id);
			end
		end
	end

	local extras = self:PlaceholderKicks(interrupter, false, seen);

	if interrupter.role ~= 'TANK' then
		for i = 1, math.floor(#extras / 2) do
			extras[i], extras[#extras - i + 1] = extras[#extras - i + 1], extras[i];
		end
	end

	for _, id in ipairs(extras) do
		tinsert(candidates, id);
	end

	spellId = candidates[1];

	if not spellId then
		-- alle bekannten Kicks liefen noch: dieser Kick war ein anderer, unbekannter Zauber - nicht zuordnen
		if known then
			Why(string.format("Kick von %s nicht gezählt: alle bekannten Kicks laufen noch", tostring(name)));
			return;
		end

		spellId = interrupter.classEN and self.defaultInterrupt and self.defaultInterrupt[strlower(interrupter.classEN)];
	end

	if not spellId then
		Why(string.format("Kick von %s nicht gezählt: kein typischer Kick für seine Klasse bekannt", tostring(name)));
		return;
	end

	local cooldown = GetBaseCooldownSeconds(spellId) or self.fallbackCooldowns[spellId];

	if not cooldown then
		Why(string.format("Kick von %s nicht gezählt: keine Abklingzeit für Zauber %s bekannt", tostring(name), tostring(spellId)));
		return;
	end

	cooldown = SexyInterrupter:KickCooldown(interrupter, spellId, cooldown, now, false);   -- gemessener Wert, aber hier nicht neu messen (geraten)

	Why(string.format("Kick zugeordnet: %s, Zauber %s, Abklingzeit %s s", tostring(name), tostring(spellId), tostring(cooldown)));
	interrupter.abilities = interrupter.abilities or {};
	interrupter.abilities[spellId] = {
		cooldown = cooldown,
		readyTime = now + cooldown,
	};
	SexyInterrupter.lastKicker = interrupter;
	SexyInterrupter:UpdateInterrupterStatus();
end

-- Im Kampf hält Forever beides geheim: die Zauber-ID der Mitspieler (UNIT_SPELLCAST_SUCCEEDED) und den Unterbrecher
-- (UNIT_SPELLCAST_INTERRUPTED). Zuordnen lässt sich ein Kick dann nur über die Zeit: Wirkt genau ein Mitspieler einen (geheimen)
-- Zauber und im selben Augenblick wird ein Gegnerzauber von jemandem unterbrochen (Unterbrecher geheim, aber vorhanden; bei
-- Furcht oder Betäubung ist er nil), war er es. Eigene Kicks sind lesbar und schließen den Augenblick aus; ziehen zwei Mitspieler
-- gleichzeitig, bleibt der Kick offen. So zählen Kicks auch von Spielern ohne SexyInterrupter.
local PAIR_WINDOW = 0.4
local secretCasts, secretKicks = {}, {}

local function Prune(list, now)
	for i = #list, 1, -1 do
		if now - list[i].at > PAIR_WINDOW then table.remove(list, i); end
	end
end

function SexyInterrupter:MatchSecretKicks()
	local now = GetTime();
	Prune(secretCasts, now);
	Prune(secretKicks, now);

	for k = #secretKicks, 1, -1 do
		local kick = secretKicks[k];
		local mine = self.ownKickAt and math.abs(self.ownKickAt - kick.at) <= PAIR_WINDOW;
		local names, count = {}, 0;

		for _, cast in ipairs(secretCasts) do
			if math.abs(cast.at - kick.at) <= PAIR_WINDOW and not names[cast.name] and self:CouldKick(cast.name, now) then
				names[cast.name] = true;
				count = count + 1;
			end
		end

		if mine then
			table.remove(secretKicks, k);   -- dein eigener Kick
		elseif count == 1 then
			table.remove(secretKicks, k);
			local name = next(names);

			for i = #secretCasts, 1, -1 do
				if secretCasts[i].name == name then table.remove(secretCasts, i); end
			end

			self:AttributeKick(name, now);
		elseif count > 1 and self.debug then
			table.remove(secretKicks, k);
			DEFAULT_CHAT_FRAME:AddMessage("SI debug:   -> Unterbrechung nicht zuordenbar: mehrere Mitspieler zauberten gleichzeitig", 1, 0.6, 0.4);
		end
	end
end

-- geheimer Zauber eines Mitspielers (UNIT_SPELLCAST_SUCCEEDED, Gruppen-Unit, nicht du)
function SexyInterrupter:NoteSecretCast(unit)
	local name = UnitName(unit);

	if not name or (issecretvalue and issecretvalue(name)) then
		return;
	end

	secretCasts[#secretCasts + 1] = { name = name, at = GetTime() };
	self:MatchSecretKicks();
end

-- Unterbrechung mit geheimem Unterbrecher: kommt für jede Einheit, unter der wir den Gegner sehen, darum nur einmal je Augenblick
function SexyInterrupter:NoteSecretKick()
	local now = GetTime();

	if self.lastSecretKickAt and now - self.lastSecretKickAt < 0.25 then
		return;
	end

	self.lastSecretKickAt = now;
	secretKicks[#secretKicks + 1] = { at = now };
	self:MatchSecretKicks();
end

-- Neuer Zauber gelernt (z. B. Level-Up): der Gruppe melden, sobald sich ändert,
-- ob wir einen Interrupt kennen - sonst zeigen andere uns weiter als
-- "kann nicht kicken" (oder umgekehrt).
function SexyInterrupter:SPELLS_CHANGED()
	self.ownKick = nil;   -- eigenen Kick neu suchen (KickReady)

	local knows = SexyInterrupter:PlayerKnowsAnyInterruptSpell();

	if self.lastKnowsInterrupt == knows then
		return;
	end

	self.lastKnowsInterrupt = knows;

	if IsInGroup() then
		local name, realm = UnitName("player");

		SexyInterrupter:SendUserInformation(name, realm, (realm and realm ~= "") and (name .. '-' .. realm) or name);
	end

	SexyInterrupter:UpdateOwnInterrupter();
end

function SexyInterrupter:PLAYER_TARGET_CHANGED()
    -- Flash unabhängig vom Text beenden (siehe UNIT_SPELLCAST_STOP).
	SexyInterrupterBlueWarningFrame:Hide();

	SexyInterrupterInterruptNowText:HideAlert();
end

function SexyInterrupter:PLAYER_REGEN_DISABLED() 
	if self.db.profile.general.modeincombat then
		SexyInterrupterAnchor:Show();
	end
end

function SexyInterrupter:PLAYER_REGEN_ENABLED()
	if self.db.profile.general.modeincombat and not SexyInterrupter:IsEditingUi() then
		SexyInterrupterAnchor:Hide();
	end
end
