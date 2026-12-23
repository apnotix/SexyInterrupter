local LSM = LibStub("LibSharedMedia-3.0");
local L = LibStub("AceLocale-3.0"):GetLocale("SexyInterrupter", false);

SexyInterrupter.role_icon_tcoords = {
	DAMAGER = {0.3125, 0.63, 0.3125, 0.63},
	HEALER  = {0.3125, 0.63, 0.015625, 0.3125},
	TANK    = {0, 0.296875, 0.3125, 0.63},
	LEADER  = {0, 0.296875, 0.015625, 0.3125},
	NONE    = ""
};

function SexyInterrupter:AddIcon()
	local dataobj = LibStub("LibDataBroker-1.1"):NewDataObject("SexyInterrupter", {
		label = "SexyInterrupter",
		type = "launcher",
		icon = "Interface\\AddOns\\SexyInterrupter\\icon.tga",
		text = "SexyInterrupter",
		OnClick = function(self,btn)
		   -- Mit dem Addon SexyEditMode: Linksklick = Einstellungsfenster, Rechtsklick = Edit Mode.
		   -- Ohne: Linksklick = Edit Mode, Rechtsklick = Optionen (wie bisher).
		   local SEM = LibStub("SexyEditMode-1.0", true);
		   local hub = SEM and SEM.OpenHub;

		   if (btn == "RightButton") == (hub and true or false) then
			   SexyInterrupter:LockFrame();
		   elseif hub then
			   SEM:OpenHub("SexyInterrupter");
		   else
			   LibStub("AceConfigDialog-3.0"):Open("SexyInterrupter");
		   end
	   end,
	   OnTooltipShow = function(self)
		   if not self or not self.AddLine then return end
		   self:AddLine("SexyInterrupter");
		   local SEM = LibStub("SexyEditMode-1.0", true);

		   if SEM and SEM.OpenHub then
			   self:AddLine(GetLocale() == "deDE" and "Linksklick: Einstellungen" or "Left click: settings",1,1,1);
			   self:AddLine(GetLocale() == "deDE" and "Rechtsklick: Edit Mode" or "Right click: Edit Mode",1,1,1);
		   else
			   self:AddLine(L["Left click to toggle Frame"],1,1,1);
			   self:AddLine(L["Right click to open settings"],1,1,1);
		   end
	   end
   })

   self.icon:Register("SexyInterrupter", dataobj, self.db.profile.icon);
end

-- GetSpecializationRole/GetSpecialization/GetSpecializationRoleByID/
-- GetInspectSpecialization are Retail-only (the single-specialization
-- system). World of Warcraft: Forever's beta client is built on the Classic
-- client line (talents are still read via the old per-point GetTalentInfo
-- below), where these globals don't exist at all - calling a nil global
-- throws immediately, so the pre-existing "if not interrupter.role then
-- fall back to UnitGroupRolesAssigned" never even got a chance to run.
-- Guard the calls so that fallback actually triggers instead of erroring.
-- Rollen koennen als "secret value" kommen (dann scheitert jeder Vergleich mit
-- "boolean test on a secret boolean value"): als unbekannt (nil) behandeln.
function SexyInterrupter:PlainRole(role)
	if role == nil or (issecretvalue and issecretvalue(role)) or type(role) ~= "string" then
		return nil;
	end

	return role;
end

function SexyInterrupter:GetSpecializationRoleCompat()
	if GetSpecializationRole and GetSpecialization then
		return SexyInterrupter:PlainRole(GetSpecializationRole(GetSpecialization()));
	end

	return nil;
end

function SexyInterrupter:GetSpecializationRoleByIDCompat(fullname)
	if GetSpecializationRoleByID and GetInspectSpecialization then
		return GetSpecializationRoleByID(GetInspectSpecialization(fullname));
	end

	return nil;
end

-- UnitInRange(unit) can return a "secret" boolean (Blizzard's newer combat/
-- protected-info guard, same family as the spellId secrecy noted for
-- UNIT_SPELLCAST_SUCCEEDED in events.lua) that addon code is not allowed to
-- branch on directly - doing so throws "attempt to perform boolean test on a
-- secret boolean value". issecretvalue() is the sanctioned way to detect
-- that case without tainting/erroring. Returns nil (meaning "unknown, leave
-- the previous inrange state alone") instead of a real boolean when secret.
function SexyInterrupter:UnitInRangeCompat(unit)
	if unit == "player" then
		return true;
	end

	-- Weit entfernte Einheiten sind für den Client gar nicht sichtbar.
	local visible = UnitIsVisible(unit);

	if not (issecretvalue and issecretvalue(visible)) and not visible then
		return false;
	end

	-- Genaueste Quelle, falls vorhanden und nicht gesperrt: echte Entfernung
	-- (quadriert, in Metern^2). 30 m ~ typische Interrupt-Reichweite.
	if UnitDistanceSquared then
		local distSq, distOk = UnitDistanceSquared(unit);

		if distSq ~= nil and distOk ~= false and not (issecretvalue and (issecretvalue(distSq) or issecretvalue(distOk))) then
			return distSq <= 30 * 30;
		end
	end

	local inRange, checkedRange = UnitInRange(unit);
	local secret = issecretvalue and (issecretvalue(inRange) or issecretvalue(checkedRange));

	-- Ist checkedRange false (oder der Wert gesperrt), ist inRange wertlos
	-- (immer true): dann stattdessen die Follow-Distanz (~28 m) prüfen.
	if secret or checkedRange == false then
		-- Im Kampf ist CheckInteractDistance eingeschränkt und liefert dort
		-- unzuverlässig false: dann keine Aussage (alter Wert bleibt stehen).
		if CheckInteractDistance and not (InCombatLockdown and InCombatLockdown()) then
			local near = CheckInteractDistance(unit, 4);

			if not (issecretvalue and issecretvalue(near)) and near ~= nil then
				return near and true or false;
			end
		end

		if secret then
			return nil;
		end
	end

	return inRange and true or false;
end

-- True if the player actually has at least one of SI.interruptSpells
-- trained (IsSpellKnown), regardless of what the static class+role table in
-- settings.lua guesses is possible for their class/role.
function SexyInterrupter:PlayerKnowsAnyInterruptSpell()
	if not IsSpellKnown then
		return true;
	end

	for _, spellId in pairs(self.interruptSpells) do
		if self:KnowsSpell(spellId) then
			return true;
		end
	end

	return false;
end

-- Hat der Spieler diesen Zauber wirklich gelernt? IsSpellKnown allein meldete auf Forever offenbar auch Kicks, die er laut Stufe noch gar nicht
-- haben kann (z. B. Pummel beim Krieger unter Stufe 38): darum zusätzlich die Stufe, ab der der Zauber gelernt wird. Auch im Pet-Zauberbuch.
function SexyInterrupter:KnowsSpell(spellId)
	if not IsSpellKnown then
		return true;
	end

	if not (IsSpellKnown(spellId) or IsSpellKnown(spellId, true)) then
		return false;
	end

	local fn = GetSpellLevelLearned or (C_Spell and C_Spell.GetSpellLevelLearned);

	if fn then
		local ok, level = pcall(fn, spellId);

		if ok and type(level) == "number" and not (issecretvalue and issecretvalue(level)) and level > UnitLevel("player") then
			return false;
		end
	end

	return true;
end

-- Static "could this class+role ever interrupt" guess. Tolerates unknown
-- classes / missing roles (e.g. a malformed or older-version comm message)
-- instead of indexing nil.
function SexyInterrupter:CanClassRoleInterrupt(classEN, role)
	if not classEN or not role or role == 'NONE' then
		return true;
	end

	local roles = self.unitCanInterrupt[strlower(classEN)];

	if not roles then
		return true;
	end

	return roles[strlower(role)] and true or false;
end

-- Kann dieser (fremde) Spieler kicken? Meldet sein Client selbst, ob er einen
-- Interrupt gelernt hat (knowsInterrupt, aus seinem Zauberbuch), gilt das; sonst
-- (ältere Addon-Version) die grobe Klasse+Rolle-Schätzung.
function SexyInterrupter:GuessCanInterrupt(interrupter)
	if type(interrupter.knowsInterrupt) == "boolean" then
		return interrupter.knowsInterrupt;
	end

	return SexyInterrupter:CanClassRoleInterrupt(interrupter.classEN, interrupter.role);
end

-- Alarmton: Auswahl und Abspielen kommen aus SexyEditMode (Sounds.lua dort: Spielsounds und alle Töne aus LibSharedMedia).
-- notification.soundFile ist "kit:NAME", "lsm:NAME" oder aus älteren Versionen ein LibSharedMedia-Name ohne "lsm:" bzw. ein
-- Dateipfad; SexyEditMode versteht alle Formen. Der Standardton ist eine Spieldatei: LibSharedMedia nimmt nur Dateien unter
-- Interface\ an, darum führt SexyEditMode ihn selbst ("Flagge genommen (PvP)"). Unseren eigenen Ton melden wir bei LibSharedMedia an,
-- so steht er in der Auswahl (auch in den anderen Sexy-Addons).
local DEFAULT_SOUND_PATH = "Sound\\Spells\\PVPFlagTaken.ogg";

LSM:Register("sound", "SexyInterrupter: Interrupt now", "Interface\\AddOns\\SexyInterrupter\\sounds\\InterruptNow.ogg");

function SexyInterrupter:PlayAlertSound(value)
	LibStub("SexyEditMode-1.0"):PlaySound(value or DEFAULT_SOUND_PATH, "Master", DEFAULT_SOUND_PATH);
end

-- Ein Spieler ist durch seinen vollen Namen ("Name-Welt") bestimmt; angezeigt wird nur der Vorname. Gleichnamige Spieler auf verschiedenen Welten
-- (z. B. dein zweiter Charakter) bleiben so getrennt. Gesucht wird erst nach dem vollen Namen (auch ohne Leerzeichen in der Welt), dann nach dem
-- Vornamen: gibt es ihn mehrfach, gilt der Spieler deiner eigenen Welt; mit angegebener Welt nur, wenn der Vorname eindeutig ist.
local function NoSpace(text) return (tostring(text or ""):gsub("%s", "")); end

function SexyInterrupter:GetInterrupter(name, realm)
	-- UnitName() liefert beim Laden oder beim Zonenwechsel kurz nil: dann gibt es (noch) keinen Eintrag
	if type(name) ~= "string" then
		return nil;
	end

	if realm then
		name = name .. '-' .. realm;
	end

	local hasRealm = name:find("-", 1, true) ~= nil;
	local bare = name:match("^([^%-]+)") or name;
	local flat = NoSpace(name);
	local byName, legacy, legacyCount = nil, nil, 0;
	local ownRealm = NoSpace(GetRealmName());
	local sameRealm;

	for _, value in pairs(SI_Globals.interrupters) do
		if value.fullname == name then
			return value;
		end

		if hasRealm and NoSpace(value.fullname) == flat then
			return value;
		end

		local valueBare = value.name or (value.fullname and value.fullname:match("^([^%-]+)"));

		if valueBare == bare then
			byName = byName or value;

			local r = NoSpace(value.realm or (value.fullname and value.fullname:match("^[^%-]+%-(.+)$")));

			if r == "" then
				legacy = legacy or value;   -- alter Eintrag ohne Welt
				legacyCount = legacyCount + 1;
			end

			if r == "" or r == ownRealm then
				sameRealm = sameRealm or value;
			end
		end
	end

	if hasRealm then
		-- mit angegebener Welt: nur ein eindeutiger alter Eintrag ohne Welt passt; ein gleichnamiger Spieler einer anderen Welt nie
		return legacyCount == 1 and legacy or nil;
	end

	return sameRealm or byName;
end

-- Resolves the roster entry for a unit token. Entries are keyed by whatever
-- the sender's client called its realm (GetRealmName(), with spaces), while
-- UnitName() on our side returns a normalized realm - so the exact
-- "Name-Realm" lookup can miss for cross-realm players even though the bare
-- name matches. Try the full name first, then fall back to the bare name.
-- Returns (entry|nil, nameKnown, name, realm); nameKnown is false while the
-- unit's name isn't loaded yet.
function SexyInterrupter:GetInterrupterByUnit(unit)
	local name, realm = UnitName(unit);

	if not name or name == UNKNOWNOBJECT then
		return nil, false;
	end

	local interrupter;

	if realm and realm ~= "" then
		interrupter = SexyInterrupter:GetInterrupter(name .. '-' .. realm);
	else
		interrupter = SexyInterrupter:GetInterrupter(name .. '-' .. GetRealmName());   -- Spieler deiner Welt: UnitName liefert keine Welt
	end

	return interrupter or SexyInterrupter:GetInterrupter(name), true, name, realm;
end

-- Creates/refreshes the local player's own SI_Globals.interrupters entry
-- directly, independent of comm (SendUserInformation/ReceiveUserInformation
-- in communication.lua only run inside a group - a solo player never sends
-- or receives anything there, see SendMessage's channel check) and
-- independent of UpdateInterrupters() (dead code - not called by any loaded
-- file since the events.lua rewrite, see communication.lua's
-- ReceiveUserInformation for the actual live equivalent for OTHER players).
-- Without this, a stale entry from an earlier group session (active=true,
-- canInterrupt=true from before the player ever had an interrupt trained)
-- would keep showing in the bar and triggering the interrupt-now flash/
-- message forever, since nothing ever re-evaluated it once solo.
function SexyInterrupter:UpdateOwnInterrupter()
	local name, realm = UnitName("player");

	-- Always suffix with GetRealmName(), matching exactly what
	-- ReceiveUserInformation's fullname ends up as (it deserializes
	-- GetRealmName() from the comm payload, see SendMessage - never nil).
	-- UnitName("player")'s own realm return is nil/empty for same-realm
	-- units, so using it here (as this used to) produces a DIFFERENT key
	-- ("Name" vs "Name-RealmName") for the exact same character, which
	-- created a second, wrongly-keyed duplicate entry the moment any
	-- 'userinfos' comm message about yourself was processed.
	local fullname = name .. '-' .. GetRealmName();

	local interrupter = SexyInterrupter:GetInterrupter(fullname);

	if interrupter == nil then
		interrupter = {
			name = name,
			realm = GetRealmName(),
			fullname = fullname,
			cooldown = 0,
			readyTime = 0,
			overrideprio = false,
		};

		tinsert(SI_Globals.interrupters, interrupter);
	end

	-- Doppelte Einträge für den eigenen Spieler (z. B. "Name" und
	-- "Name-Realm" aus älteren Versionen/gespeicherten Daten) entfernen und
	-- deren gelernte Fähigkeiten übernehmen. Lookups finden immer nur den
	-- ersten Treffer, ein zweiter aktiver Eintrag blieb sonst als eigene
	-- Zeile stehen.
	for i = #SI_Globals.interrupters, 1, -1 do
		local other = SI_Globals.interrupters[i];

		if other ~= interrupter then
			local otherBase = (other.name or other.fullname or ""):match("^([^%-]+)");

			-- Nur Dubletten derselben Welt: ein gleichnamiger Charakter auf einer anderen Welt (z. B. dein zweiter Charakter) ist ein anderer Spieler
			-- und darf weder entfernt noch mit dessen Fähigkeiten (Kick eines Schurken) in diesen Eintrag gemischt werden.
			local otherRealm = other.realm or (other.fullname and other.fullname:match("^[^%-]+%-(.+)$")) or "";
			local sameRealm = otherRealm == "" or otherRealm:gsub("%s", "") == GetRealmName():gsub("%s", "");

			if otherBase == name and sameRealm then
				for spellId, ability in pairs(other.abilities or {}) do
					interrupter.abilities = interrupter.abilities or {};
					interrupter.abilities[spellId] = interrupter.abilities[spellId] or ability;
				end

				tremove(SI_Globals.interrupters, i);
			end
		end
	end

	-- Eigene Fähigkeiten, die der Charakter gar nicht kennt, weg (z. B. der Kick eines Schurken, der früher in den Eintrag eines gleichnamigen
	-- Charakters gemischt wurde): sonst bleibt eine nie benutzte Zeile "bereit" stehen und die Rotation zeigt den falschen Kick.
	if IsSpellKnown and interrupter.abilities then
		local function Known(id) return SexyInterrupter:KnowsSpell(id); end

		for spellId in pairs(interrupter.abilities) do
			local keep = Known(spellId);

			if not keep and self.spellFamily then
				local family = self.spellFamily[spellId] or spellId;

				for other, fam in pairs(self.spellFamily) do
					if fam == family and Known(other) then
						keep = true;
						break;
					end
				end
			end

			if not keep then
				interrupter.abilities[spellId] = nil;
			end
		end
	end

	local class, englishClass = UnitClass("player");

	interrupter.class = class;
	interrupter.classEN = englishClass;
	interrupter.classColor = RAID_CLASS_COLORS[englishClass];
	interrupter.lastseen = time();
	interrupter.active = true;
	interrupter.role = SexyInterrupter:GetSpecializationRoleCompat();

	if not interrupter.role then
		interrupter.role = SexyInterrupter:PlainRole(UnitGroupRolesAssigned("player")) or 'NONE';
	end

	if interrupter.classEN and interrupter.role ~= 'NONE' then
		interrupter.canInterrupt = SexyInterrupter:CanClassRoleInterrupt(interrupter.classEN, interrupter.role);
	else
		interrupter.canInterrupt = true;
	end

	if interrupter.canInterrupt then
		interrupter.canInterrupt = SexyInterrupter:PlayerKnowsAnyInterruptSpell();
	end

	if interrupter.overrideprio == nil then
		interrupter.overrideprio = false;
	end

	if interrupter.role == 'HEALER' then
		interrupter.prio = 3;
	elseif interrupter.role == 'DAMAGER' then
		interrupter.prio = 2;
	elseif interrupter.role == 'TANK' then
		interrupter.prio = 1;
	end

	interrupter.offline = false;
	interrupter.afk = UnitIsAFK("player") and true or false;
	interrupter.dead = UnitIsDeadOrGhost("player") and true or false;
	interrupter.inrange = true;
end

function SexyInterrupter:GetEntcounterId(targetName)
	local instanceID = EJ_GetCurrentInstance();

	if targetName then 
		for i=1, 25 do
			local name, _, encounterID = EJ_GetEncounterInfoByIndex(i, instanceID)

			if name == targetName then
				return encounterID;
			end
		end
	end

	return 0;
end

-- Returns one row per (player, known interrupt ability) pair - a player with
-- several dynamically-learned interrupt abilities (see UNIT_SPELLCAST_SUCCEEDED
-- in events.lua) gets one row per ability, each with its own icon/cooldown.
-- Players with no ability learned yet still get a single placeholder row so
-- they don't disappear from the rotation before their first known kick.
function SexyInterrupter:GetCurrentInterrupters()
	local rows = {};

	-- Solo gibt es nur den eigenen Eintrag. Alte Gruppenmitglieder aus den
	-- gespeicherten Daten (oder verspätet eingetroffene 'userinfos') dürfen
	-- sonst weiter Zeilen belegen und den Frame aufblähen.
	local solo = not IsInGroup() and not IsInRaid() and not IsPartyLFG();
	local ownFullname = UnitName("player") .. '-' .. GetRealmName();

	local soloDisabled = solo and not self.db.profile.general.activeSolo;

	for cx, interrupter in pairs(SI_Globals.interrupters) do
		interrupter.pos = cx;
		interrupter.sortpos = nil;

		if solo and interrupter.fullname ~= ownFullname then
			interrupter.active = false;
		end

		-- Solo deaktiviert: keine Zeilen -> numInterrupters = 0, wodurch
		-- Anzeige, Warnung, Flash und Sound (alle hängen daran) ruhen.
		local ignored = self.db.profile.general.ignoreHealer and interrupter.role == 'HEALER';

		if interrupter.active and interrupter.canInterrupt and not soloDisabled and not ignored then
			local hasAbilities = false;
			local seenFamilies = {};

			if interrupter.abilities then
				-- Ränge desselben Zaubers (z. B. Pummel Rang 1/2) sind eine
				-- Fähigkeit: pro Familie nur die zuletzt benutzte.
				local byFamily = {};

				for spellId, ability in pairs(interrupter.abilities) do
					-- Kick einer anderen Klasse (z. B. Erdschock beim Priester): gehört nicht zu diesem Spieler, weg
					local owner = self.spellClass and self.spellClass[spellId];

					if owner and interrupter.classEN and owner ~= strupper(interrupter.classEN) then
						interrupter.abilities[spellId] = nil;
					end
				end

				for spellId, ability in pairs(interrupter.abilities) do
					hasAbilities = true;

					-- Normalize an expired cooldown to 0 so it sorts as "ready"
					-- (the UI only zeroes its transient row copy).
					if ability.readyTime and ability.readyTime > 0 and ability.readyTime <= GetTime() then
						ability.readyTime = 0;
					end

					local family = self.spellFamily[spellId] or spellId;
					local existing = byFamily[family];

					if not existing or (ability.readyTime or 0) > (existing.readyTime or 0) then
						byFamily[family] = {
							interrupter = interrupter,
							spellId = spellId,
							cooldown = ability.cooldown,
							readyTime = ability.readyTime,
						};
					end
				end

				for family, row in pairs(byFamily) do
					seenFamilies[family] = true;
					tinsert(rows, row);
				end
			end

			-- Weitere Kicks, die er haben muss, aber noch nicht benutzt hat (z. B. Schildschlag neben Zuschlagen): bereit, Symbol aus dem Zauber
			local isOwn = interrupter.fullname == ownFullname;
			local extras, onlyExtras = self:PlaceholderKicks(interrupter, isOwn, seenFamilies);

			for _, extra in ipairs(extras) do
				hasAbilities = true;
				tinsert(rows, {
					interrupter = interrupter,
					spellId = extra,
					assumed = (not isOwn) and true or nil,   -- dein eigener Kick ist echt, nur die Schätzung für andere ist gedämpft
					cooldown = 0,
					readyTime = 0,
				});
			end

			if not hasAbilities and not onlyExtras then
				-- Noch kein Kick gesehen: das Symbol kommt aus der Klasse (assumed), der Cooldown ist unbekannt (bereit)
				local assumed = interrupter.classEN and self.defaultInterrupt and self.defaultInterrupt[strlower(interrupter.classEN)];

				-- Der eigene Eintrag zeigt den Kick, den du wirklich gelernt hast (nicht den typischen der Klasse)
				local ownKick = isOwn and self:OwnKickSpell() or nil;

				if ownKick then
					assumed = ownKick;
				end

				tinsert(rows, {
					interrupter = interrupter,
					spellId = assumed or nil,
					assumed = (assumed and not ownKick) and true or nil,   -- dein eigener Kick ist echt, nur die Schätzung für andere ist gedämpft
					cooldown = interrupter.cooldown or 0,
					readyTime = interrupter.readyTime or 0,
				});
			end
		end
	end

	-- Fester Rotationsmodus: statt "wer ist am längsten bereit" gilt eine feste
	-- Spielerreihenfolge (Prio, dann Name - auf allen Clients identisch). Wer
	-- zuletzt gekickt hat, rutscht ans Ende; der Nächste in der Reihe ist
	-- oben. Bereite Spieler gehen vor Spielern mit Cooldown (sonst würde die
	-- Rotation stehen, wenn der "Nächste" gerade keinen Kick hat), innerhalb
	-- der beiden Gruppen entscheidet die Reihenfolge.
	local fixedCompare;

	if self.db.profile.general.fixedRotation then
		local order, count = {}, 0;

		for _, row in ipairs(rows) do
			if not order[row.interrupter] then
				count = count + 1;
				order[row.interrupter] = count;
			end
		end

		local players = {};

		for interrupter in pairs(order) do
			tinsert(players, interrupter);
		end

		table.sort(players, function(a, b)
			local pa, pb = a.overridedprio or a.prio or 9, b.overridedprio or b.prio or 9;

			if pa ~= pb then
				return pa < pb;
			end

			return (a.fullname or a.name or "") < (b.fullname or b.name or "");
		end);

		local index = {};

		for i, interrupter in ipairs(players) do
			index[interrupter] = i;
		end

		local kickerIndex = SexyInterrupter.lastKicker and index[SexyInterrupter.lastKicker] or 0;

		local function Rank(interrupter)
			return (index[interrupter] - kickerIndex - 1) % #players;
		end

		local function Class(interrupter)
			if interrupter.offline then return 3; end
			if not interrupter.inrange then return 2; end
			if interrupter.dead then return 1; end

			return 0;
		end

		fixedCompare = function(a, b)
			local ia, ib = a.interrupter, b.interrupter;
			local ca, cb = Class(ia), Class(ib);

			if ca ~= cb then
				return ca < cb;
			end

			local ra, rb = a.readyTime > 0, b.readyTime > 0;

			if ra ~= rb then
				return rb;
			end

			if ia ~= ib then
				return Rank(ia) < Rank(ib);
			end

			if a.readyTime ~= b.readyTime then
				return a.readyTime < b.readyTime;
			end

			return (a.spellId or 0) < (b.spellId or 0);
		end
	end

	-- Gleiche Priorität: nach Spieler (Name), dann nach Zauber-ID. Ohne diese Reihenfolge wären zwei Spieler "gleich" und die Kicks
	-- desselben Spielers dazwischen verstreut (Syntux, Wenokah, Syntux).
	local function PrioLess(a, b)
		local ia, ib = a.interrupter, b.interrupter;
		local pa, pb = ia.overridedprio or ia.prio or 9, ib.overridedprio or ib.prio or 9;

		if pa ~= pb then
			return pa < pb;
		end

		local na, nb = ia.fullname or ia.name or "", ib.fullname or ib.name or "";

		if na ~= nb then
			return na < nb;
		end

		return (a.spellId or 0) < (b.spellId or 0);
	end

	table.sort(rows, fixedCompare or function(a, b)
		local ia, ib = a.interrupter, b.interrupter;
		local retVal = false;

		-- Zwei Kicks desselben Spielers: bereiter zuerst, dann der früher bereite, sonst nach Zauber-ID (feste Reihenfolge,
		-- sonst wechselten sie bei jedem Aktualisieren die Plätze)
		if ia == ib then
			local ra, rb = a.readyTime or 0, b.readyTime or 0;

			if ra ~= rb then
				if ra == 0 then return true; end
				if rb == 0 then return false; end

				return ra < rb;
			end

			return (a.spellId or 0) < (b.spellId or 0);
		end

		if ia.offline then
			retVal = false;
		else
			if ib.offline then
				retVal = true;
			else
				if not ia.inrange then
					retVal = false;
				else
					if not ib.inrange then
						retVal = true;
					else
						if ia.dead then
							retVal = false
						else
							if ib.dead then
								retVal = true;
							else
								if a.readyTime > 0 then
									if a.readyTime == b.readyTime then
										retVal = PrioLess(a, b);
									else
										retVal = a.readyTime < b.readyTime;
									end
								else
									if b.readyTime > 0 then
										retVal = true;
									else
										retVal = PrioLess(a, b);
									end
								end
							end
						end
					end
				end
			end
		end

		return retVal;
	end)

	-- Die Kicks eines Spielers stehen zusammen: der Spieler steht dort, wo sein bester Kick steht (die Reihenfolge von oben), seine weiteren
	-- Kicks direkt darunter. Sonst trennt ein laufender Kick (oder der Rotationsmodus) die beiden Zeilen eines Spielers.
	do
		local byPlayer, placed, grouped = {}, {}, {};

		for _, row in ipairs(rows) do
			byPlayer[row.interrupter] = byPlayer[row.interrupter] or {};
			tinsert(byPlayer[row.interrupter], row);
		end

		for _, row in ipairs(rows) do
			if not placed[row.interrupter] then
				placed[row.interrupter] = true;

				for _, own in ipairs(byPlayer[row.interrupter]) do
					tinsert(grouped, own);
				end
			end
		end

		rows = grouped;
	end

	for cx, row in pairs(rows) do
		row.sortpos = cx;

		-- Mirror the player's best (earliest-ready) row back onto the shared
		-- interrupter object, for code that still reads player-level
		-- sortpos/readyTime/cooldown directly (e.g. ShowInterruptWarning).
		if not row.interrupter.sortpos then
			row.interrupter.sortpos = cx;
			row.interrupter.cooldown = row.cooldown;
			row.interrupter.readyTime = row.readyTime;
		end
	end

	SI_Globals.numInterrupters = table.getn(rows);

	return rows;
end

function SexyInterrupter:UpdateInterrupters()
	local currentMember = {};

	-- Update active state
	for cx, value in pairs(SI_Globals.interrupters) do
		value.active = false;
	end
	
	for i = 1, GetNumGroupMembers() do
		local unit = "party" .. i;

		if IsInRaid() then
			unit = "raid" .. i;
		end
		
		if not UnitExists(unit) then	
			unit = 'player';
		end
		
		local name, realm = UnitName(unit);
		local fullname = name;

		if realm ~= "" and realm ~= nil then 
			fullname = name .. '-' .. realm;
		end

		local interrupter = SexyInterrupter:GetInterrupter(fullname);
		local class, englishClass = UnitClass(unit);			
		local color = RAID_CLASS_COLORS[englishClass];

		
		if interrupter == nil then
			interrupter = {};
			
			interrupter.name = name;
			interrupter.realm = realm;
			interrupter.fullname = fullname;
			interrupter.class = class;
			interrupter.classEN = englishClass;
			interrupter.classColor = color;
			interrupter.cooldown = 0;
			interrupter.readyTime = 0;
			interrupter.overrideprio = false;
			
			tinsert(SI_Globals.interrupters, interrupter);
		end

		interrupter = SexyInterrupter:GetInterrupter(fullname);
				
		interrupter.lastseen = time();
		interrupter.active = interrupter.talents ~= nil;
		
		if unit == 'player' then
			interrupter.active = true;
			interrupter.role = SexyInterrupter:GetSpecializationRoleCompat();
		else
			interrupter.role = SexyInterrupter:PlainRole(SexyInterrupter:GetSpecializationRoleByIDCompat(fullname));
		end

		if not interrupter.role then
			interrupter.role = SexyInterrupter:PlainRole(UnitGroupRolesAssigned(unit)) or 'NONE';
		end

		if not interrupter.classEN then
			interrupter.classEN = englishClass;
		end

		if interrupter.classEN and interrupter.role ~= 'NONE' then
			interrupter.canInterrupt = SexyInterrupter:GuessCanInterrupt(interrupter);
		else
			interrupter.canInterrupt = true;
		end

		-- unitCanInterrupt is a static class+role guess ("this class/role
		-- COULD interrupt"), with no idea whether the interrupt spell is
		-- actually trained yet (e.g. a fresh leveling character below the
		-- level where they learn it). We can verify that for real for the
		-- local player via IsSpellKnown - not for teammates (no reliable
		-- spellbook access to other units), so this only tightens the
		-- player's own row; teammates keep showing as placeholders until
		-- their first confirmed kick, as designed.
		if unit == 'player' and interrupter.canInterrupt then
			interrupter.canInterrupt = SexyInterrupter:PlayerKnowsAnyInterruptSpell();
		end

		if interrupter.overrideprio == nil then
			interrupter.overrideprio = false;
		end

		if interrupter.role == 'HEALER' then
			interrupter.prio = 3;
		elseif interrupter.role == 'DAMAGER' then
			interrupter.prio = 2;
		elseif interrupter.role == 'TANK' then
			interrupter.prio = 1;
		end
		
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

		SexyInterrupter:SendAddonMessage("requesttalents:" .. interrupter.fullname);
	end

	SexyInterrupter:SendAddonMessage("versioninfo:" .. SexyInterrupter.Version);

	if UnitIsGroupLeader("player") then
		SexyInterrupter:SendOverridePrioInfos();
	end
end

function SexyInterrupter:ShowInterruptMessage(destName, spellId, spellName)
	local output = self.db.profile.notification.outputchannel;
	local channel;
	local inGroup, inRaid, inPartyLFG = IsInGroup(), IsInRaid(), IsPartyLFG();
	local msg = string.format("%s's \124cff71d5ff\124Hspell:%d:0\124h[%s]\124h\124r %s!", destName, spellId, spellName, L["interrupted"]);

	if not inGroup then return end;

	if output == 'PARTY' then
		SendChatMessage(msg, inPartyLFG and "INSTANCE_CHAT" or "PARTY");
	elseif output == 'RAID' and inRaid then
		SendChatMessage(msg, inPartyLFG and "INSTANCE_CHAT" or "RAID");
	else
		SendChatMessage(msg, output);
	end
end

-- Farbe des Bildschirm-Blitzes: Die Blizzard-Textur ist von sich aus blau; entsaettigt und mit der gewaehlten
-- Farbe eingefaerbt wird daraus jede Farbe.
function SexyInterrupter:ApplyFlashColor()
	local flasher = SexyInterrupterBlueWarningFrame;

	if not (flasher and flasher.texture and self.db) then
		return;
	end

	local c = self.db.profile.notification.flashcolor or { r = 0.3, g = 0.5, b = 1 };

	flasher.texture:SetDesaturated(true);
	flasher.texture:SetVertexColor(c.r, c.g, c.b);
end

function SexyInterrupter:CreateFlasher(color)
    local frameImage = "None";

    if color == "Blue" then
        frameImage = "Interface\\FullScreenTextures\\OutofControl";
    elseif color == "Red" then
        frameImage = "Interface\\FullScreenTextures\\LowHealth";
    else
        frameImage = nil;
    end

    local frameName = "SexyInterrupter" .. color .. "WarningFrame";

    if frameImage then
        local flasher = CreateFrame("Frame", frameName)

        flasher:SetToplevel(true)
        flasher:SetFrameStrata("FULLSCREEN_DIALOG")
        flasher:SetAllPoints(UIParent)
        flasher:EnableMouse(false)
        flasher.texture = flasher:CreateTexture(nil, "BACKGROUND")
        flasher.texture:SetTexture(frameImage)
        flasher.texture:SetAllPoints(UIParent)
        flasher.texture:SetBlendMode("ADD")
        flasher:Hide()
        SexyInterrupter:ApplyFlashColor()

        flasher:SetScript("OnShow", function(self)
            self.elapsed = 0;
            self:SetAlpha(0);
        end)
		
        flasher:SetScript("OnUpdate", function(self, elapsed)
            elapsed = self.elapsed + elapsed;
            
            local alpha = elapsed % 0.5;

            if elapsed > 0.2 then
                alpha = 0.5 - alpha
            end

            self:SetAlpha(alpha * 3);
            self.elapsed = elapsed;
        end)
    end
 end

-- true while Blizzard's real Edit Mode is open (SexyInterrupterAnchor/
-- SexyInterrupterInterruptNowText are registered with it via the vendored
-- SexyEditMode-1.0 library, see ui.lua's CreateUi - it owns all
-- dragging/positioning now). Only used to decide whether to show test data
-- instead of the live roster while the user is repositioning things.
function SexyInterrupter:IsEditingUi()
	-- Zustand der Bibliothek, nicht Blizzards Flag: Die Bibliothek ruft UpdateFrames() schon beim
	-- Betreten/Verlassen auf, und dann muss die Abfrage bereits den neuen Zustand liefern.
	local SEM = LibStub("SexyEditMode-1.0", true);

	-- hubPreview: Die Vorschau im Einstellungsfenster zeigt die echten Fenster mit den Beispieldaten des Edit Mode
	if self.hubPreview then
		return true;
	end

	return SEM:IsEditing("SexyInterrupter");
end

-- Starts or ends the own move mode of SexyEditMode-1.0 (bound to the "Lock window"/"Open Edit
-- Mode to reposition" option, the minimap icon and `/si lock`), only for the windows of this addon.
function SexyInterrupter:LockFrame()
	LibStub("SexyEditMode-1.0"):ToggleEditMode("SexyInterrupter");
end

-- Instanz, in der du gerade bist (Dungeon oder Raid): Id und Name, sonst nil
function SexyInterrupter:InstanceInfo()
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo();

	if instanceID and (instanceType == "party" or instanceType == "raid") then
		return instanceID, name;
	end
end

-- Alle Zauberlisten pro Instanz: [Instanz-ID] = { name, spells }. Sie liegen im Account-Teil der Datenbank (db.global) und gelten für
-- alle Charaktere und Profile. Listen, die noch im Profil stehen (frühere Fassung, auch aus einem gewechselten oder importierten
-- Profil), werden hier übernommen: neue Zauber kommen hinzu, bestehende Einstellungen im Account bleiben.
function SexyInterrupter:Kicklists()
	local lists = self.db.global.kicklist;
	local old = rawget(self.db.profile, "kicklist");

	if type(old) == "table" then
		for id, entry in pairs(old) do
			if type(entry) == "table" then
				local target = lists[id];

				if not target then
					lists[id] = entry;
				else
					target.spells = target.spells or {};

					for spell, on in pairs(entry.spells or {}) do
						if target.spells[spell] == nil then target.spells[spell] = on; end
					end
				end
			end
		end

		self.db.profile.kicklist = nil;
	end

	return lists;
end

-- Liste der wichtigen Zauber dieser Instanz (create = true legt sie an)
function SexyInterrupter:GetKicklist(create)
	local id, name = self:InstanceInfo();

	if not id then
		return nil;
	end

	local lists = self:Kicklists();
	local entry = lists[id];

	if not entry and create then
		entry = { name = name, spells = {} };
		lists[id] = entry;
	end

	return entry, name;
end

-- Soll dieser Zauber gemeldet werden? Immer, ausser die Option "Zauberliste beachten" ist an, du bist in einer
-- Instanz und der Zauber ist dort abgehakt (stumm geschaltet). Neue Zauber gelten als gemeldet. Ist der Zaubername
-- nicht lesbar (geheimer Wert), wird gemeldet.
function SexyInterrupter:IsImportantCast(castName)
	if not self.db.profile.notification.kickListOnly then
		return true;
	end

	local entry = self:GetKicklist(false);

	if not entry or not castName then
		return true;
	end

	return entry.spells[castName] ~= false;
end

local function Say(text)
	DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: " .. text, 1, 0.5, 0);
end

-- Ist der Zauber ein Heilzauber? Liefert true / false, oder nil, wenn es sich nicht feststellen laesst (Zauber-ID
-- geheim oder unbekannt, keine Beschreibung und keine passende Abfrage). Zweiter Rueckgabewert: die benutzte Methode
-- ("Beschreibung" oder "freundlich"), fuer /si debug.
-- 1. Beschreibungstext des Zaubers nach Heil-Woertern durchsuchen (deutsch und englisch).
-- 2. Sonst C_Spell.IsSpellHelpful: zielt der Zauber auf Verbuendete, ist es bei Gegnern praktisch immer eine Heilung/Staerkung.
local healCache = {};

function SexyInterrupter:IsHealingSpell(spellId)
	if spellId ~= nil and issecretvalue and issecretvalue(spellId) then
		-- Geheime ID: lesen und rechnen geht nicht, aber manche Abfragen nehmen sie an und liefern einen offenen
		-- Wahrheitswert. Probieren; sonst nicht feststellbar.
		local helpful = (C_Spell and C_Spell.IsSpellHelpful) or IsHelpfulSpell;

		if helpful then
			local ok, value = pcall(helpful, spellId);

			if ok and value ~= nil then
				if not issecretvalue(value) then
					return value and true or false, "freundlich (geheime ID)";
				end

				-- Geheimer Wahrheitswert: er laesst sich nicht abfragen, wohl aber an Anzeigen weiterreichen
				-- (SetAlphaFromBoolean). Erst probieren, ob die Transparenz lesbar bleibt; sonst als dritter Wert zurueck.
				SexyInterrupter.healProbe = SexyInterrupter.healProbe or CreateFrame("Frame");
				local probe = SexyInterrupter.healProbe;

				if probe.SetAlphaFromBoolean then
					pcall(probe.SetAlphaFromBoolean, probe, value, 1, 0);
					local a = probe:GetAlpha();

					if type(a) == "number" and not issecretvalue(a) then
						return a > 0.5, "freundlich (geheime ID, ueber Transparenz)";
					end
				end

				return nil, "ID geheim (Wert nur fuer die Anzeige)", value;
			end
		end

		return nil, "ID geheim";
	end

	if type(spellId) ~= "number" then
		return nil;
	end

	local cached = healCache[spellId];

	if cached then
		return cached[1], cached[2];
	end

	local result, method;
	local getDesc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription;

	if getDesc then
		local ok, desc = pcall(getDesc, spellId);

		if ok and type(desc) == "string" and desc ~= "" and not (issecretvalue and issecretvalue(desc)) then
			local lower = strlower(desc);

			result = (strfind(lower, "heal", 1, true) or strfind(lower, "heil", 1, true) or (strfind(lower, "restore", 1, true) or strfind(lower, "stellt", 1, true)) and (strfind(lower, "health", 1, true) or strfind(lower, "gesundheit", 1, true))) and true or false;
			method = "Beschreibung";
		end
	end

	if result == nil then
		local helpful = (C_Spell and C_Spell.IsSpellHelpful) or IsHelpfulSpell;

		if helpful then
			local ok, value = pcall(helpful, spellId);

			if ok and value ~= nil and not (issecretvalue and issecretvalue(value)) then
				result = value and true or false;
				method = "freundlich";
			end
		end
	end

	-- Beschreibungen laden manchmal erst nach dem ersten Abruf: nur feste Ergebnisse merken
	if result ~= nil then
		healCache[spellId] = { result, method };
	end

	return result, method;
end

-- Zauber der Instanz stumm schalten (false) oder wieder melden (true)
function SexyInterrupter:ToggleKicklist(castName)
	if not castName then
		return;
	end

	local entry, name = self:GetKicklist(true);

	if not entry then
		Say(L["Only possible inside an instance."]);
		return;
	end

	if entry.spells[castName] == false then
		entry.spells[castName] = true;
		Say(L["%s is reported again in %s."]:format(castName, name));
	else
		entry.spells[castName] = false;
		Say(L["%s is not reported in %s anymore."]:format(castName, name));
	end
end

-- Zauber merken, den dein Ziel in dieser Instanz wirkt (neue Zauber stehen angehakt in der Liste)
function SexyInterrupter:LearnCast(castName)
	if not castName then
		return;
	end

	local entry = self:GetKicklist(true);

	if entry and entry.spells[castName] == nil then
		entry.spells[castName] = true;
	end
end

-- Eigenen Zauber (Name) zur Liste der aktuellen Instanz hinzufuegen
function SexyInterrupter:AddKickSpell(castName)
	local entry, name = self:GetKicklist(true);

	if not entry then
		Say(L["Only possible inside an instance."]);
		return;
	end

	entry.spells[castName] = true;
	Say(L["%s added to the list for %s."]:format(castName, name));
end

-- /si add [Name]: ohne Namen der Zauber, den Ziel (sonst Fokus, Maus-Ueber) gerade wirkt oder kanalisiert. Im Kampf ist der Name oft
-- ein geheimer Wert und laesst sich nicht lesen: dann den Namen angeben.
function SexyInterrupter:AddKickSpellCommand(castName)
	if castName == "" then
		for _, unit in ipairs({ "target", "focus", "mouseover" }) do
			if UnitExists(unit) then
				local name = UnitCastingInfo(unit) or UnitChannelInfo(unit);

				if name and not (issecretvalue and issecretvalue(name)) and name ~= "" then
					castName = name;
					break;
				end
			end
		end
	end

	if castName == "" then
		Say(L["No readable spell on your target. Use /si add <spell name>."]);
		return;
	end

	self:AddKickSpell(castName);
end

function SexyInterrupter:PrintKicklist()
	local entry, name = self:GetKicklist(false);

	if not name and not entry then
		local id, instanceName = self:InstanceInfo();

		if not id then
			Say(L["Only possible inside an instance."]);
			return;
		end

		name = instanceName;
	end

	local names = {};

	if entry then
		for spell, on in pairs(entry.spells) do
			names[#names + 1] = (on == false and "(-) " or "") .. spell;
		end
	end

	table.sort(names);

	if #names == 0 then
		Say(L["The list for %s is empty."]:format(name or "?"));
	else
		Say(L["List for %s: %s"]:format(name or "?", table.concat(names, ", ")));
	end
end

function SexyInterrupter:ClearKicklist()
	local entry, name = self:GetKicklist(false);

	if entry then
		wipe(entry.spells);
		Say(L["List for %s cleared."]:format(name or "?"));
	else
		Say(L["Only possible inside an instance."]);
	end
end

-- Zauber anderer Gegner (Namensschilder), wie LittleWigs/BigWigs es fuer Trash machen: UNIT_SPELLCAST_* kommt auch fuer "nameplateN".
-- Nur Feinde (keine Spieler) im Kampf, die nicht dein Ziel sind (das Ziel meldet der Hinweis wie bisher), die gegen dich, dein Pet
-- oder deine Gruppe kaempfen (siehe EngagedWithGroup), und hoechstens alle 2 Sekunden. Vorher reichte "im Kampf": dann meldete das
-- Addon auch Mobs, die gegen Fremde kaempften und die du nie angegriffen hattest.
local lastPlateAlert = 0;

local function Readable(value)
	return not (issecretvalue and issecretvalue(value));
end

-- Kaempft der Gegner gegen dich oder deine Gruppe? true / false, nil = nicht feststellbar (geheime Werte im Kampf).
-- 1. Bedrohung: steht jemand aus der Gruppe (auch du oder dein Pet) auf seiner Bedrohungsliste (UnitThreatSituation ~= nil)?
-- 2. Sein Ziel: greift er dich, dein Pet oder ein Gruppenmitglied an?
local function EngagedWithGroup(unit)
	local unknown = false;

	local function OnThreatList(member)
		if not UnitExists(member) then
			return false;
		end

		local ok, situation = pcall(UnitThreatSituation, member, unit);

		if not ok or not Readable(situation) then
			unknown = true;
			return false;
		end

		return situation ~= nil;
	end

	if OnThreatList("player") or OnThreatList("pet") then
		return true;
	end

	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			if OnThreatList("raid" .. i) or OnThreatList("raidpet" .. i) then
				return true;
			end
		end
	elseif IsInGroup() then
		for i = 1, 4 do
			if OnThreatList("party" .. i) or OnThreatList("partypet" .. i) then
				return true;
			end
		end
	end

	local victim = unit .. "target";
	local ok, exists = pcall(UnitExists, victim);

	if ok and Readable(exists) and exists then
		for _, check in ipairs({
			function() return UnitIsUnit(victim, "player"); end,
			function() return UnitIsUnit(victim, "pet"); end,
			function() return UnitInParty(victim); end,
			function() return UnitInRaid(victim); end,
		}) do
			local okCheck, value = pcall(check);

			if not okCheck or not Readable(value) then
				unknown = true;
			elseif value then
				return true;
			end
		end
	elseif not ok or not Readable(exists) then
		unknown = true;
	end

	if unknown then
		return nil;
	end

	return false;
end

function SexyInterrupter:IsPlateCaster(unit)
	if not unit or not self.db.profile.notification.plateCasts or not unit:find("^nameplate%d+$") then
		return false;
	end

	local ok, result = pcall(function()
		return UnitExists(unit) and UnitCanAttack('player', unit) and not UnitIsPlayer(unit) and UnitAffectingCombat(unit)
			and not UnitIsUnit(unit, 'target');
	end);

	if not ok or not result then
		return false;
	end

	-- Nur Gegner, die gegen dich oder deine Gruppe kaempfen. Ist das nicht lesbar (geheime Werte), musst wenigstens du im Kampf sein.
	local engaged = EngagedWithGroup(unit);

	if self.debug then
		DEFAULT_CHAT_FRAME:AddMessage(("SI debug: Namensschild %s zaubert, Kampf mit dir/Gruppe: %s"):format(unit,
			engaged == nil and "nicht lesbar (geheim)" or (engaged and "ja" or "nein")), 1, 0.5, 0);
	end

	if engaged == false or (engaged == nil and not UnitAffectingCombat("player")) then
		return false;
	end

	local now = GetTime();

	if now - lastPlateAlert < 2 then
		return false;
	end

	lastPlateAlert = now;

	return true;
end

-- Sprachausgabe (Text-zu-Sprache), nur wenn der Client sie kennt
local lastSpoken = 0;

function SexyInterrupter:Speak(castName, force)
	local n = self.db.profile.notification;

	if not (force or n.tts) or not (C_VoiceChat and C_VoiceChat.SpeakText) then
		return;
	end

	-- nicht mehrfach hintereinander (jeder Cast, jede Zielwahl loest sonst erneut aus)
	if not force and GetTime() - lastSpoken < 2 then
		return;
	end

	lastSpoken = GetTime();

	local phrase = (n.ttsPhrase and n.ttsPhrase ~= "") and n.ttsPhrase or L["Interrupt!"];
	local text = phrase;

	if n.ttsText == "spell" and castName then
		text = castName;
	elseif n.ttsText == "both" and castName then
		text = phrase .. " " .. castName;
	end

	local voice = n.ttsVoice;

	if not voice and C_TTSSettings and C_TTSSettings.GetVoiceOptionID and Enum.TtsVoiceType then
		voice = C_TTSSettings.GetVoiceOptionID(Enum.TtsVoiceType.Standard);
	end

	-- Alle Clients nutzen jetzt dieselbe Schnittstelle: SpeakText(voiceID, text, rate, volume, allowOverlappedSpeech).
	-- Der frühere Parameter "destination" gibt es nicht mehr, mit ihm verrutschten Tempo und Lautstärke.
	local ok, err = pcall(C_VoiceChat.SpeakText, voice or 0, text, n.ttsRate or 0, n.ttsVolume or 100, false);

	if not ok then
		DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: " .. tostring(err), 1, 0.3, 0.3);
	end
end

-- /si debug: stuft Blizzard diesen Zauber als geheim ein? C_Secrets.GetSpellCastSecrecy (Grundwert je Zauber: nie / immer / je nach
-- Lage geheim) und C_Secrets.ShouldUnitSpellCastBeSecret (jetzt, fuer diese Einheit). Ist die ID selbst geheim, schlagen die Abfragen
-- eventuell fehl: dann steht der Fehler da. Geheime Ergebnisse lassen sich nicht ausgeben ("geheim").
local function SecrecyText(value)
	if value == nil then
		return "nil";
	end

	if issecretvalue and issecretvalue(value) then
		return "geheim";
	end

	if Enum and Enum.SecrecyLevel and type(value) == "number" then
		for key, level in pairs(Enum.SecrecyLevel) do
			if level == value then
				return key .. " (" .. value .. ")";
			end
		end
	end

	return tostring(value);
end

-- Zauberbalken ueber das Dauer-Objekt des Spiels: UnitCastingDuration / UnitChannelDuration liefern ein Objekt, das auch bei geheimen
-- Zeiten gilt, und StatusBar:SetTimerDuration laesst den Balken damit selbst laufen (kein Rechnen, kein SetValue je Bild). Wirken (cast)
-- fuellt den Balken, Kanalisieren (channel) leert ihn. channel = nil: erst Wirken, dann Kanalisieren versuchen.
-- Gibt das Dauer-Objekt zurueck (fuer die Restzeit: dur:GetRemainingDuration()) oder nil, wenn der Client das nicht kann.
function SexyInterrupter:StartCastTimer(bar, unit, channel)
	if not (bar.SetTimerDuration and Enum and Enum.StatusBarInterpolation and Enum.StatusBarTimerDirection) then
		return nil;
	end

	local dur, isChannel;

	if channel ~= true and UnitCastingDuration then
		local ok, value = pcall(UnitCastingDuration, unit);
		dur = ok and value or nil;
	end

	if not dur and channel ~= false and UnitChannelDuration then
		local ok, value = pcall(UnitChannelDuration, unit);
		dur = ok and value or nil;
		isChannel = dur ~= nil;
	end

	if not dur then
		return nil;
	end

	local direction = isChannel and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime;

	if not pcall(bar.SetTimerDuration, bar, dur, Enum.StatusBarInterpolation.Immediate, direction) then
		return nil;
	end

	return dur, isChannel;
end

-- Kicks, die ein Spieler hat, aber noch nicht benutzt hat (seen = schon vorhandene Familien). Eigener Spieler: alle Familien, die du wirklich
-- gelernt hast. Andere: auf Forever die Kicks der Klasse bis zu seiner Stufe (SI.classKicks), sonst keine (dann gilt der typische Kick).
-- Zweites Ergebnis true: die Klasse ist bekannt, aber der Spieler hat (noch) keinen Kick, also keine Platzhalter-Zeile.
local function IsForeverClient()
	local toc = select(4, GetBuildInfo());

	if toc == 16001 then
		return true;
	end

	return WOW_PROJECT_ID and WOW_PROJECT_MAINLINE and WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE or false;
end

function SexyInterrupter:PlaceholderKicks(interrupter, isOwn, seen)
	local out = {};

	if isOwn then
		if IsSpellKnown then
			for _, spellId in ipairs(self.interruptSpells) do
				local family = self.spellFamily[spellId] or spellId;

				if not seen[family] and self:KnowsSpell(spellId) then
					seen[family] = true;
					tinsert(out, spellId);
				end
			end
		end

		return out, false;
	end

	local list = IsForeverClient() and interrupter.classEN and self.classKicks[strlower(interrupter.classEN)];

	if not list then
		return out, false;
	end

	local level = tonumber(interrupter.level);

	for _, kick in ipairs(list) do
		local family = self.spellFamily[kick[1]] or kick[1];

		if not seen[family] and (not level or level >= kick[2]) then
			seen[family] = true;
			tinsert(out, kick[1]);
		end
	end

	return out, #out == 0 and level ~= nil;
end

-- Der eigene Kick: der erste bekannte Zauber aus SI.interruptSpells (auch im Pet-Zauberbuch), gemerkt bis SPELLS_CHANGED
function SexyInterrupter:OwnKickSpell()
	if self.ownKick == nil then
		self.ownKick = false;

		if IsSpellKnown then
			for _, spellId in pairs(self.interruptSpells) do
				if self:KnowsSpell(spellId) then
					self.ownKick = spellId;
					break;
				end
			end
		end
	end

	return self.ownKick or nil;
end

-- Ist dein Kick bereit? C_Spell.GetSpellCooldownDuration liefert ein Dauer-Objekt, IsZero() daraus einen Wahrheitswert, der im
-- Kampf geheim sein kann (dann nur fuer Anzeigen, siehe PaintKickReady). nil: kein Kick bekannt oder der Client kann es nicht.
-- (Wie NaowhForevers Fokus-Zauberbalken. Waehrend der globalen Abklingzeit zaehlt ein Kick, der ihr unterliegt, als nicht bereit.)
function SexyInterrupter:KickReady()
	local spellId = self:OwnKickSpell();

	if not (spellId and C_Spell and C_Spell.GetSpellCooldownDuration) then
		return nil;
	end

	local ok, cd = pcall(C_Spell.GetSpellCooldownDuration, spellId);

	if not ok or not cd or not cd.IsZero then
		return nil;
	end

	local ok2, ready = pcall(cd.IsZero, cd);

	if not ok2 then
		return nil;
	end

	return ready;
end

-- Faerbt einen Zauberbalken: Kick bereit -> ready, sonst cooldown (Tabellen { r, g, b }). Ein geheimer Wahrheitswert geht ueber
-- C_CurveUtil.EvaluateColorFromBoolean in eine Farbe. false, wenn es nichts zu faerben gab (kein Kick bekannt, Client kann es nicht).
function SexyInterrupter:PaintKickReady(bar, ready, cooldown)
	local tex = bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture();

	if not tex then
		return false;
	end

	local state = self:KickReady();

	if issecretvalue and issecretvalue(state) then
		if not (C_CurveUtil and C_CurveUtil.EvaluateColorFromBoolean and CreateColor) then
			return false;
		end

		self.kickColors = self.kickColors or { CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1) };
		self.kickColors[1]:SetRGBA(ready.r, ready.g, ready.b, 1);
		self.kickColors[2]:SetRGBA(cooldown.r, cooldown.g, cooldown.b, 1);

		local ok, color = pcall(C_CurveUtil.EvaluateColorFromBoolean, state, self.kickColors[1], self.kickColors[2]);

		if not ok or not color then
			return false;
		end

		return pcall(function() tex:SetVertexColor(color:GetRGBA()); end);
	end

	if state == nil then
		return false;
	end

	local col = state and ready or cooldown;
	tex:SetVertexColor(col.r, col.g, col.b, 1);

	return true;
end

-- Den Zeitgeber wieder vom Balken nehmen, bevor er mit SetMinMaxValues/SetValue gefuellt wird (Vorschau, alter Weg): sonst laeuft
-- der Balken mit dem alten Dauer-Objekt weiter (ClearTimerDuration, wie NaowhForevers Fokus-Zauberbalken)
function SexyInterrupter:ClearCastTimer(bar)
	if bar and bar.ClearTimerDuration then
		pcall(bar.ClearTimerDuration, bar);
	end
end

-- /si debug: markiert Blizzard den Zauber als "wichtig"? C_Spell.IsSpellImportant (ForeverAuras reicht damit auch geheime IDs durch).
-- Ein geheimer Wahrheitswert wird ueber die Transparenz eines Hilfsrahmens (SetAlphaFromBoolean) lesbar gemacht, falls das geht.
local function BoolText(fn, spellId)
	if not fn then
		return "API fehlt";
	end

	local ok, value = pcall(fn, spellId);

	if not ok then
		return "Fehler: " .. tostring(value);
	end

	if value == nil then
		return "nil";
	end

	if not (issecretvalue and issecretvalue(value)) then
		return tostring(value);
	end

	SexyInterrupter.boolProbe = SexyInterrupter.boolProbe or CreateFrame("Frame");
	local probe = SexyInterrupter.boolProbe;

	if probe.SetAlphaFromBoolean then
		pcall(probe.SetAlphaFromBoolean, probe, value, 1, 0);
		local a = probe:GetAlpha();

		if type(a) == "number" and not (issecretvalue and issecretvalue(a)) then
			return (a > 0.5 and "true" or "false") .. " (ueber Transparenz, Wert geheim)";
		end
	end

	return "geheim (Wert nur fuer die Anzeige)";
end

local function HelpfulFn()
	return (C_Spell and C_Spell.IsSpellHelpful) or IsHelpfulSpell;
end

local function ImportantText(spellId)
	return BoolText(C_Spell and C_Spell.IsSpellImportant, spellId);
end

local function HelpfulText(spellId)
	return BoolText(HelpfulFn(), spellId);
end

-- /si important [ID]: Was markiert Blizzard auf diesem Client ueberhaupt als "wichtig"? Mit ID: nur dieser Zauber. Ohne ID werden
-- alle Zauber-IDs bis SCAN_MAX in Happen je Frame abgefragt (nur ausserhalb des Kampfes, dort ist das Ergebnis lesbar) und die
-- Treffer mit Namen ausgegeben. Stand Forever (Nov. 2026): 32486 Zauber, keiner markiert; darum gibt es keinen Filter danach.
local SCAN_MAX, SCAN_STEP, SCAN_SHOW = 1500000, 8000, 30

local function SpellNameOf(id)
	if C_Spell and C_Spell.GetSpellName then
		return C_Spell.GetSpellName(id);
	end

	return GetSpellInfo and (GetSpellInfo(id)) or nil;
end

function SexyInterrupter:ScanImportantSpells(arg)
	local function Say(text, r, g, b)
		DEFAULT_CHAT_FRAME:AddMessage("SexyInterrupter: " .. text, r or 1, g or 0.5, b or 0);
	end

	if not (C_Spell and C_Spell.IsSpellImportant) then
		Say("C_Spell.IsSpellImportant gibt es auf diesem Client nicht.");
		return;
	end

	local id = tonumber(arg);

	if id then
		Say(string.format("%d %s: wichtig=%s", id, tostring(SpellNameOf(id) or "?"), ImportantText(id)));
		return;
	end

	if self.importantScan then
		Say("Die Suche läuft schon.");
		return;
	end

	if InCombatLockdown() then
		Say("Bitte außerhalb des Kampfes: im Kampf ist das Ergebnis geheim.");
		return;
	end

	local scan = { next = 1, spells = 0, found = 0, secret = 0, errors = 0 };
	self.importantScan = scan;
	Say(string.format("Suche Zauber, die Blizzard als wichtig markiert (IDs 1 bis %d) ...", SCAN_MAX));

	local function Finish(stopped)
		self.importantScan = nil;
		Say(string.format("%s: %d Zauber geprüft, %d als wichtig markiert%s%s.", stopped and "Abgebrochen (Kampf)" or "Fertig",
			scan.spells, scan.found, scan.secret > 0 and (", " .. scan.secret .. " geheim") or "",
			scan.errors > 0 and (", " .. scan.errors .. " Fehler") or ""));

		if not stopped and scan.found == 0 then
			Say("Auf diesem Client markiert Blizzard keinen Zauber als wichtig.");
		elseif scan.found > SCAN_SHOW then
			Say(string.format("(nur die ersten %d gezeigt)", SCAN_SHOW));
		end
	end

	local function Step()
		if InCombatLockdown() then
			Finish(true);
			return;
		end

		local last = math.min(scan.next + SCAN_STEP - 1, SCAN_MAX);

		for i = scan.next, last do
			local name = SpellNameOf(i);

			if name then
				scan.spells = scan.spells + 1;

				local ok, value = pcall(C_Spell.IsSpellImportant, i);

				if not ok then
					scan.errors = scan.errors + 1;
				elseif issecretvalue and issecretvalue(value) then
					scan.secret = scan.secret + 1;
				elseif value then
					scan.found = scan.found + 1;

					if scan.found <= SCAN_SHOW then
						Say(string.format("  %d %s", i, name), 0.3, 0.9, 0.4);
					end
				end
			end
		end

		scan.next = last + 1;

		if scan.next > SCAN_MAX then
			Finish(false);
		else
			C_Timer.After(0, Step);
		end
	end

	Step();
end

-- /si debug: Kaestchen oben auf dem Bildschirm. Zeigt je Zauber den Namen und, ob er auf Verbuendete zielt
-- (C_Spell.IsSpellHelpful: bei Gegnern praktisch immer Heilung oder Staerkung). Das Ergebnis ist im Kampf geheim und laesst
-- sich nicht lesen, wohl aber anzeigen: "FREUNDLICH" (gruen) und "feindlich" (grau) folgen ihm ueber SetAlphaFromBoolean,
-- es ist immer genau eines sichtbar. Darunter, wenn die ID lesbar ist, was die Beschreibung sagt (wie "Nur Heilzauber").
local PROBE_SECONDS = 4

function SexyInterrupter:ShowHelpfulProbe(spellId, castName)
	local f = self.helpfulBox;

	if not f then
		f = CreateFrame("Frame", "SexyInterrupterHelpfulProbe", UIParent);
		f:SetSize(240, 66);
		f:SetPoint("TOP", UIParent, "TOP", 0, -160);
		f:SetFrameStrata("HIGH");
		f.bg = f:CreateTexture(nil, "BACKGROUND");
		f.bg:SetAllPoints();
		f.bg:SetColorTexture(0.06, 0.05, 0.04, 0.85);
		f.spell = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
		f.spell:SetPoint("TOP", f, "TOP", 0, -6);
		f.spell:SetWidth(228);
		f.spell:SetWordWrap(false);
		f.desc = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall");
		f.desc:SetPoint("BOTTOM", f, "BOTTOM", 0, 6);
		f.desc:SetWidth(228);
		f.desc:SetWordWrap(false);

		-- Die beiden Beschriftungen sitzen in eigenen Frames: SetAlphaFromBoolean gibt es sicher an Frames
		local function Label(text, r, g, b)
			local holder = CreateFrame("Frame", nil, f);
			holder:SetAllPoints(f);
			holder.text = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
			holder.text:SetPoint("CENTER", f, "CENTER", 0, 0);
			holder.text:SetTextColor(r, g, b);
			holder.text:SetText(text);
			return holder;
		end

		f.yes = Label("FREUNDLICH (Heilung?)", 0.3, 0.9, 0.4);
		f.no = Label("feindlich", 0.6, 0.6, 0.6);
		f.unknown = Label("?", 0.9, 0.6, 0.3);
		f:Hide();
		self.helpfulBox = f;
	end

	if not pcall(f.spell.SetText, f.spell, castName) then
		f.spell:SetText("?");
	end

	local fn = HelpfulFn();
	local ok, value = false, nil;

	if fn then
		ok, value = pcall(fn, spellId);
	end

	f.yes:SetAlpha(0);
	f.no:SetAlpha(0);
	f.unknown:SetAlpha(0);

	if not ok or value == nil then
		f.unknown.text:SetText(not fn and "API fehlt" or (ok and "keine Antwort" or "Fehler"));
		f.unknown:SetAlpha(1);
	elseif issecretvalue and issecretvalue(value) then
		local shown = f.yes.SetAlphaFromBoolean and pcall(f.yes.SetAlphaFromBoolean, f.yes, value, 1, 0)
			and pcall(f.no.SetAlphaFromBoolean, f.no, value, 0, 1);

		if not shown then
			f.yes:SetAlpha(0);
			f.no:SetAlpha(0);
			f.unknown.text:SetText("geheim, nicht anzeigbar");
			f.unknown:SetAlpha(1);
		end
	else
		f.yes:SetAlpha(value and 1 or 0);
		f.no:SetAlpha(value and 0 or 1);
	end

	-- Zweite Meinung, nur mit lesbarer ID: Beschreibung des Zaubers (dieselbe Pruefung wie "Nur Heilzauber")
	if spellId ~= nil and not (issecretvalue and issecretvalue(spellId)) then
		local heal, method = self:IsHealingSpell(spellId);
		f.desc:SetText(string.format("Heilzauber: %s (%s)", heal == nil and "?" or (heal and "ja" or "nein"), method or "nicht feststellbar"));
	else
		f.desc:SetText("ID geheim: nur die Antwort oben");
	end

	f:Show();
	f.token = (f.token or 0) + 1;

	local token = f.token;

	C_Timer.After(PROBE_SECONDS, function()
		if f.token == token then
			f:Hide();
		end
	end);
end

function SexyInterrupter:DebugSecrecy(unit, spellId, castName)
	self:ShowHelpfulProbe(spellId, castName);
	local secretId = issecretvalue and issecretvalue(spellId);
	local parts = {};

	-- Gemessen auf dem Forever-Client: mit einer geheimen ID lehnen beide Abfragen ab ("Secret values are only allowed during untainted
	-- execution for this argument"). Dann gar nicht erst fragen, die Zeile sagt es kurz.
	if secretId then
		DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: Zauber %s von %s (ID geheim) | Abfrage mit geheimer ID nicht erlaubt | freundlich=%s | wichtig=%s | Kampf=%s",
			(issecretvalue and issecretvalue(castName)) and "geheim" or tostring(castName), unit, HelpfulText(spellId), ImportantText(spellId),
			tostring(InCombatLockdown())), 0.6, 0.8, 1);

		return;
	end

	if C_Secrets and C_Secrets.GetSpellCastSecrecy then
		local ok, value = pcall(C_Secrets.GetSpellCastSecrecy, spellId);
		parts[#parts + 1] = "Grundwert=" .. (ok and SecrecyText(value) or ("Fehler: " .. tostring(value)));
	else
		parts[#parts + 1] = "Grundwert=API fehlt";
	end

	if C_Secrets and C_Secrets.ShouldUnitSpellCastBeSecret then
		local ok, value = pcall(C_Secrets.ShouldUnitSpellCastBeSecret, unit, spellId);
		parts[#parts + 1] = "jetzt geheim=" .. (ok and SecrecyText(value) or ("Fehler: " .. tostring(value)));
	else
		parts[#parts + 1] = "jetzt geheim=API fehlt";
	end

	parts[#parts + 1] = "freundlich=" .. HelpfulText(spellId);
	parts[#parts + 1] = "wichtig=" .. ImportantText(spellId);

	local readable = castName;

	if issecretvalue and issecretvalue(readable) then
		readable = "geheim";
	end

	DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: Zauber %s von %s (ID %s) | %s | Kampf=%s", tostring(readable), unit,
		secretId and "geheim" or tostring(spellId), table.concat(parts, " | "), tostring(InCombatLockdown())), 0.6, 0.8, 1);
end

-- unit: Einheit, die zaubert (Standard "target"; mit der Option "Zauber anderer Gegner melden" auch ein Namensschild "nameplateN")
function SexyInterrupter:ShowInterruptWarning(notInterruptible, startTime, endTime, castName, castTexture, castSpellId, unit)
	unit = unit or 'target';
	-- notInterruptible (from UnitCastingInfo/UnitChannelInfo) can come through
	-- as a "secret" value under the same protected-info guard as spellID
	-- elsewhere - can't be used in a boolean test. When we can't tell, assume
	-- the cast IS interruptible (fail open) so the prompt still fires; the
	-- worst case is one unnecessary "interrupt now" hint, not a missed one.
	local lockedSecret, lockedValue = false, notInterruptible;

	if issecretvalue and issecretvalue(notInterruptible) then
		-- Geheimer Wert: lesen geht nicht. Karte und Blitz folgen ihm unten ueber SetAlphaFromBoolean (bei "nicht
		-- unterbrechbar" bleiben sie unsichtbar); Ton und Sprache koennen ihm nicht folgen und bleiben aus.
		lockedSecret = true;
		notInterruptible = false;
	end

	-- Merken, dass dieser Zauber gesperrt war: wird er mitten im Wirken unterbrechbar, kommt der Hinweis nachtraeglich
	-- (UNIT_SPELLCAST_INTERRUPTIBLE)
	if unit == 'target' then
		self.castLocked = (not lockedSecret) and notInterruptible and true or false;
	end

	-- Name, Symbol und Zeiten des Zaubers koennen im Kampf "geheime Werte" sein. Rechnen und Vergleichen geht
	-- damit nicht, wohl aber das Weiterreichen an Anzeigefunktionen (SetText, SetTexture, SetMinMaxValues).
	-- Darum bleiben sie erhalten (frueher wurden sie weggeworfen, und die Karte zeigte weder Zaubername noch
	-- Symbol noch Zeit). Wo gerechnet wird, steht ein pcall; Liste und Sprache nutzen nur den lesbaren Namen.
	local readableName = castName;

	if issecretvalue and issecretvalue(readableName) then
		readableName = nil;
	end

	if self.debug then
		self:DebugSecrecy(unit, castSpellId, castName);
	end

	if not notInterruptible and UnitCanAttack('player', unit) then
		-- Zauber in der Instanz-Liste vermerken (Name nur, wenn lesbar)
		self:LearnCast(readableName);

		-- Gleicher Bug wie in events.lua's UNIT_SPELLCAST_SUCCEEDED: UnitName()s
		-- Realm-Rückgabe ist für "player" auf diesem Client NICHT zuverlässig
		-- leer (liefert einen internen Token statt nil), wodurch die gebaute
		-- fullname weder mit dem gespeicherten bloßen Namen noch mit dem über
		-- GetRealmName() gebauten "Name-Realm" übereinstimmt - GetInterrupter
		-- lieferte dadurch nil und der Zugriff auf interrupter.sortpos direkt
		-- danach crashte. Erst bloßen Namen probieren, dann GetRealmName()-
		-- Fallback, und (falls beides fehlschlägt) nicht mehr crashen.
		local name = UnitName('player');
		local interrupter = SexyInterrupter:GetInterrupter(name);

		if not interrupter then
			interrupter = SexyInterrupter:GetInterrupter(name .. '-' .. GetRealmName());
		end

		if self.debug then
			-- zeigt, warum (k)ein Hinweis kommt: nur wer in der Liste oben steht und bereit ist, bekommt ihn
			DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: Zauber am Ziel: Platz=%s bereit=%s", interrupter and tostring(interrupter.sortpos) or "?",
				tostring(interrupter ~= nil and (interrupter.readyTime == 0 or interrupter.readyTime == nil))), 0.6, 0.8, 1);
		end

		if interrupter and interrupter.sortpos == 1 and (interrupter.readyTime == 0 or interrupter.readyTime == nil) then
			local timeVisible = 10;
			local castLength;

			-- Anzeigedauer = Zauberlänge in Sekunden (startTime/endTime sind Millisekunden); ist sie nicht lesbar,
			-- bleibt es bei den 10 Sekunden
			if startTime ~= nil and endTime ~= nil then
				pcall(function()
					local length = (endTime - startTime) / 1000;
					castLength = length;

					if length < 10 then
						timeVisible = length;
					end
				end);
			end

			-- Nur Zauber der Liste melden (Option, in Instanzen)? Dann bleibt alles andere still.
			if not self:IsImportantCast(readableName) then
				return;
			end

			-- "Nur Heilzauber melden": ist sicher, dass es keine Heilung ist, bleibt es still; nicht feststellbar (geheime Werte,
			-- keine Abfrage): wie bisher melden
			local hideBySecret;

			if self.db.profile.notification.healOnly then
				local heal, method, secretHeal = self:IsHealingSpell(castSpellId);
				hideBySecret = secretHeal;

				if self.debug then
					DEFAULT_CHAT_FRAME:AddMessage(string.format("SI debug: Heilzauber? spell=%s -> %s (%s)", readableName or "?",
						tostring(heal), method or "nicht feststellbar"), 0.6, 0.8, 1);
				end

				if heal == false then
					return;
				end
			end

			-- Zu kurze Zauber lassen sich nicht rechtzeitig kicken; allein nervt ein Mob, der schnell hintereinander
			-- zaubert, mit jedem Hinweis: dort gilt eine Pause zwischen zwei Hinweisen.
			local cfg = self.db.profile.notification;
			local now = GetTime();

			if castLength and (cfg.minCast or 0) > 0 and castLength < cfg.minCast then
				return;
			end

			local solo = not IsInGroup() and not IsInRaid() and not IsPartyLFG();

			if solo and (cfg.soloGap or 0) > 0 and self.lastAlertAt and now - self.lastAlertAt < cfg.soloGap then
				return;
			end

			self.lastAlertAt = now;

			local tName = UnitName(unit);
			self.alertUnit = unit;

			-- "Nur Heilzauber" bei geheimer ID: ob es eine Heilung ist, wissen nur die Anzeigen (Karte, Blitz) - Ton und Sprache
			-- koennen dem nicht folgen und bleiben deshalb aus
			-- (Option "Ton auch bei unbekannter Zauberart": Ton und Sprache kommen dann bei jedem Zauber, nur die Anzeigen bleiben gefiltert)
			local silent = (hideBySecret ~= nil and not cfg.soundUnknown) or lockedSecret;

			if not silent then
				self:Speak(readableName);
			end

			if self.db.profile.notification.message then
				SexyInterrupterInterruptNowText:ShowAlert(tName, castName, castTexture, endTime, timeVisible, startTime);

				-- "Nur Heilzauber" bei geheimer Zauber-ID: die Karte wird ueber den geheimen Wert ein- oder ausgeblendet
				local card = SexyInterrupterInterruptNowText;
				card:SetAlpha(1);

				-- Zauber nicht unterbrechbar (geheimer Wert): die ganze Karte bleibt unsichtbar
				if lockedSecret and card.SetAlphaFromBoolean then
					pcall(card.SetAlphaFromBoolean, card, lockedValue, 0, 1);
				end

				local panel = SexyInterrupterInterruptNowText.panel;

				if panel then
					panel:SetAlpha(1);

					if hideBySecret ~= nil and panel.SetAlphaFromBoolean then
						pcall(panel.SetAlphaFromBoolean, panel, hideBySecret, 1, 0);
					end
				end
			end

			if self.db.profile.notification.sound and not silent then
				SexyInterrupter:PlayAlertSound(self.db.profile.notification.soundFile);
			end

			if self.db.profile.notification.flash then
				SexyInterrupterBlueWarningFrame:Show();
				SexyInterrupterBlueWarningFrame:SetAlpha(1);

				if lockedSecret and SexyInterrupterBlueWarningFrame.SetAlphaFromBoolean then
					-- nicht unterbrechbar (geheim): kein Blitz; hat Vorrang vor "Nur Heilzauber"
					pcall(SexyInterrupterBlueWarningFrame.SetAlphaFromBoolean, SexyInterrupterBlueWarningFrame, lockedValue, 0, 1);
				elseif hideBySecret ~= nil and SexyInterrupterBlueWarningFrame.SetAlphaFromBoolean then
					pcall(SexyInterrupterBlueWarningFrame.SetAlphaFromBoolean, SexyInterrupterBlueWarningFrame, hideBySecret, 1, 0);
				end
			end
		end
	end
end 

-- /si probe: Diagnose-Logging, ob sich markierte Gegner (Symbol, Tot-Status,
-- Gesundheit) im Kampf auslesen lassen. Gibt jede Sekunde den Zustand aller
-- markierten Einheiten im Chat aus und meldet, wenn eine verschwindet.
local PROBE_UNITS = { "target", "focus", "mouseover", "targettarget", "party1target", "party2target", "party3target", "party4target" };

for i = 1, 40 do
	tinsert(PROBE_UNITS, "nameplate" .. i);
end

local probeFrame;
local probeSeen = {};

local function ProbeSay(text)
	DEFAULT_CHAT_FRAME:AddMessage("SI probe: " .. text, 0.6, 1, 0.6);
end

local function Probe(value)
	if issecretvalue and issecretvalue(value) then
		return "SECRET";
	end

	return tostring(value);
end

local function ProbeScan()
	local combat = tostring(InCombatLockdown());
	local nowMarked = {};

	for _, unit in ipairs(PROBE_UNITS) do
		if UnitExists(unit) then
			local index = GetRaidTargetIndex(unit);
			local marked = false;

			pcall(function()
				if index then
					marked = true;
				end
			end);

			if marked then
				local percent = "n/a";

				if UnitHealthPercent then
					local ok, result = pcall(UnitHealthPercent, unit, false, CurveConstants and CurveConstants.ScaleTo100);

					percent = ok and Probe(result) or "Fehler";
				end

				local line = string.format("%s '%s' sym=%s isDead=%s deadOrGhost=%s hp=%s/%s hp%%=%s canAttack=%s Kampf=%s",
					unit, Probe(UnitName(unit)), Probe(index), Probe(UnitIsDead(unit)), Probe(UnitIsDeadOrGhost(unit)),
					Probe(UnitHealth(unit)), Probe(UnitHealthMax(unit)), percent, Probe(UnitCanAttack("player", unit)), combat);

				nowMarked[unit] = line;
				ProbeSay(line);
			end
		end
	end

	for unit, line in pairs(probeSeen) do
		if not nowMarked[unit] then
			ProbeSay("VERSCHWUNDEN: " .. unit .. " (zuletzt: " .. line .. ")");
		end
	end

	probeSeen = nowMarked;
end

function SexyInterrupter:ToggleProbe()
	if probeFrame and probeFrame.active then
		probeFrame.active = false;
		probeFrame:UnregisterAllEvents();
		probeFrame:SetScript("OnUpdate", nil);
		ProbeSay("aus");
		return;
	end

	if not probeFrame then
		probeFrame = CreateFrame("Frame");
		probeFrame:SetScript("OnEvent", function(_, event, arg1)
			ProbeSay("Event " .. event .. " " .. Probe(arg1));
		end);
	end

	probeFrame.active = true;
	probeFrame.elapsed = 0;
	probeSeen = {};

	for _, event in ipairs({ "RAID_TARGET_UPDATE", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PARTY_KILL" }) do
		pcall(probeFrame.RegisterEvent, probeFrame, event);
	end

	probeFrame:SetScript("OnUpdate", function(self, elapsed)
		self.elapsed = self.elapsed + elapsed;

		if self.elapsed >= 1 then
			self.elapsed = 0;
			ProbeScan();
		end
	end);

	ProbeSay("an - markiere einen Gegner, kämpfe und töte ihn; danach /si probe zum Beenden und die Zeilen im Chat prüfen.");
end
