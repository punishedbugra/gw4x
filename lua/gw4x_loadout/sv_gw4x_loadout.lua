-- Server-owned class edits and spawn-time weapon application.

if not SERVER then return end

local LOADOUTS = GW4X.Loadouts
local REQUEST_NET = "GW4X_Loadout_Request"
local STATE_NET = "GW4X_Loadout_State"
local EDIT_NET = "GW4X_Loadout_Edit"
local PERK_POPUP_NET = "GW4X_Loadout_ShowPerks"
local PROFILE_KEY = "gw4x_loadout_profile_v1"
local LEGACY_CLASS_KEY = "gw4x_loadout_class"
local MAX_NET_DATA = 60000
local PORTABLE_PROFILE_LIMIT = 16384

local ACTION_SELECT_CLASS = 0
local ACTION_SET_WEAPON = 1
local ACTION_RENAME = 2
local ACTION_RESET = 3
local ACTION_SET_PERK = 4
local ACTION_SET_DEATHSTREAK = 5
local ACTION_SET_EQUIPMENT = 6
local ACTION_SET_WEAPON_ATTACHMENTS = 7
local EDIT_WINDOW_SECONDS = 7
local applyLoadout

util.AddNetworkString(REQUEST_NET)
util.AddNetworkString(STATE_NET)
util.AddNetworkString(EDIT_NET)
util.AddNetworkString(PERK_POPUP_NET)

resource.AddSingleFile("resource/localization/en/gw4x_loadout.properties")
resource.AddSingleFile("resource/localization/tr/gw4x_loadout.properties")
for _, path in ipairs({"models/weapons/throwback/c_cod4_frag.mdl", "models/weapons/throwback/item/cod4_m67_frag.mdl",
 "materials/models/weapons/throwback/cod4/cod4_grenades/m67_frag.vmt",
 "materials/models/weapons/throwback/cod4/cod4_grenades/m67_frag_s.vtf",
 "sound/gw4x/silence.wav"}) do resource.AddFile(path) end
for _, folder in ipairs({"reticles", "grenades", "camos"}) do
 for _, name in ipairs(file.Find("materials/gw4x_loadout/" .. folder .. "/*.png", "GAME")) do
  resource.AddFile("materials/gw4x_loadout/" .. folder .. "/" .. name)
 end
end

for _, filename in ipairs(file.Find("materials/gw4x_loadout/perks/*.png", "GAME")) do
	resource.AddFile("materials/gw4x_loadout/perks/" .. filename)
end
for _, filename in ipairs(file.Find("materials/gw4x_loadout/deathstreaks/*.png", "GAME")) do
	resource.AddFile("materials/gw4x_loadout/deathstreaks/" .. filename)
end

for _, filename in ipairs(file.Find("materials/gw4x_loadout/equipment/*.png", "GAME")) do
	resource.AddFile("materials/gw4x_loadout/equipment/" .. filename)
end
for _, filename in ipairs(file.Find("materials/gw4x_loadout/equipment_hud/*.png", "GAME")) do
	resource.AddFile("materials/gw4x_loadout/equipment_hud/" .. filename)
end

local function isKnownClass(classID)
	return isstring(classID) and istable(LOADOUTS.Classes[classID])
end

local function isCustomClass(classID)
	return isstring(classID) and string.match(classID, "^custom_%d+$") ~= nil
end

local function findPerk(slotID, perkID)
	for _, slotData in ipairs(LOADOUTS.PerkRoster or {}) do
		if slotData.id == slotID then
			for _, perk in ipairs(slotData.perks or {}) do
				if perk.id == perkID then return perk end
			end
			return nil
		end
	end
	return nil
end

local function findDeathstreak(deathstreakID)
	for _, entry in ipairs(LOADOUTS.DeathstreakRoster or {}) do
		if entry.id == deathstreakID then return entry end
	end
	return nil
end

local function defaultClassRecord(classID)
	local definition = LOADOUTS.Classes[classID]
	local record = {
		name = definition and definition.name or classID
	}
	-- Preset classes are predetermined and immutable. Carrying their weapon
	-- classes in the record lets PlayerLoadout apply them on spawn while the
	-- editor continues to reject edits to these slots.
	if istable(definition) and not isCustomClass(classID) then
		for _, slot in ipairs({ "primary", "secondary" }) do
			local weapon = definition[slot]
			if istable(weapon) and isstring(weapon.class) and weapon.class ~= "" then
				record[slot] = weapon.class
			end
		end
	end
	for _, slot in ipairs({ "equipment", "tactical" }) do
		local equipment = LOADOUTS.GetClassEquipment(classID, nil, slot)
        if equipment then record[slot] = equipment.id end
	end
	return record
end

local function cleanClassRecord(classID, input)
	local record = defaultClassRecord(classID)
	-- Preset classes are immutable, including any legacy saved overrides.
	if not isCustomClass(classID) or not istable(input) then return record end

	for _, slot in ipairs({ "primary", "secondary" }) do
		local weaponClass = input[slot]
		if LOADOUTS.IsWeaponID(weaponClass) then
			-- Keep saved selections when a host disables or unmounts a weapon.
			record[slot] = weaponClass
			local camo = istable(input.camos) and LOADOUTS.GetCamouflage(input.camos[slot])
			if camo and camo.material then
				record.camos = record.camos or {}
				record.camos[slot] = camo.id
			end
			if istable(input.attachments) and istable(input.attachments[slot]) then
				record.attachments = record.attachments or {}
				record.attachments[slot] = {}
				for _, id in ipairs(input.attachments[slot]) do
					if isstring(id) and #id <= 96 then
						table.insert(record.attachments[slot], id)
						if #record.attachments[slot] == 2 then break end
					end
				end
			end
		end
	end

	for _, slot in ipairs({ "equipment", "tactical" }) do
		local entry = LOADOUTS.GetEquipmentEntry(slot, input[slot])
		if entry then record[slot] = entry.id end
	end

	record.perks = {}
	if istable(input.perks) then
		for _, perkSlot in ipairs(LOADOUTS.PerkRoster or {}) do
			local perkID = input.perks[perkSlot.id]
			if perkID == "none" then
				record.perks[perkSlot.id] = "none"
			elseif isstring(perkID) and findPerk(perkSlot.id, perkID) then
				record.perks[perkSlot.id] = perkID
			end
		end
	end
	if input.deathstreak == "none" then
		record.deathstreak = "none"
	elseif isstring(input.deathstreak) and findDeathstreak(input.deathstreak) then
		record.deathstreak = input.deathstreak
	end

	if isstring(input.name) then
		local name = string.gsub(input.name, "%c", "")
		name = string.Trim(string.sub(name, 1, 40))
		if name ~= "" then record.name = name end
	end

	return record
end

local function cleanProfile(decoded, fallback)
    local activeClass = istable(decoded) and decoded.activeClass or fallback
	if not isKnownClass(activeClass) or not LOADOUTS.UsableClass(activeClass) then activeClass = LOADOUTS.FallbackClass() end

	local profile = {
		activeClass = activeClass,
		classes = {}
	}

	for _, classID in ipairs(LOADOUTS.ClassOrder) do
		local savedClass = istable(decoded) and istable(decoded.classes) and decoded.classes[classID] or nil
		profile.classes[classID] = cleanClassRecord(classID, savedClass)
	end

    return profile
end

local function loadProfile(ply)
    if istable(ply.GW4XLoadoutProfile) then return ply.GW4XLoadoutProfile end
    local decoded = util.JSONToTable(ply:GetPData(PROFILE_KEY, "") or "")
    local profile = cleanProfile(decoded, ply:GetPData(LEGACY_CLASS_KEY, LOADOUTS.DefaultClass))
    ply.GW4XLoadoutProfile = profile
    return profile
end

local function saveProfile(ply, profile)
	if not IsValid(ply) then return false end
	local json = util.TableToJSON(profile)
	if not isstring(json) then return false end

	ply.GW4XLoadoutProfile = profile
	ply:SetNW2String("GW4X_LoadoutClass", profile.activeClass)
	local persisted = ply:SetPData(PROFILE_KEY, json)
	-- Keep the old key readable by addons that used the earlier selection-only API.
	ply:SetPData(LEGACY_CLASS_KEY, profile.activeClass)
	return persisted == true
end

local function isAllowedWeapon(ply, weaponClass, slot)
	if not LOADOUTS.IsLoadoutWeaponClass(weaponClass) then return false end
	local definition, listed = LOADOUTS.GetWeaponDefinition(weaponClass)
	if not definition then return false end
	if (definition.AdminOnly or listed and listed.AdminOnly) and not ply:IsAdmin() then return false end
	if slot and not LOADOUTS.IsWeaponFamilyAllowedForSlot(
		LOADOUTS.GetWeaponFamily(weaponClass, nil, definition), slot) then return false end
	return true
end

local function disabledSlots(ply, classID, record)
    local disabled = {}
    if not isCustomClass(classID) or not record then return disabled end
    for _, slot in ipairs({"primary", "secondary"}) do
        local class = record[slot]
        if class and class ~= "" then
            local allowed = isAllowedWeapon(ply, class, slot)
            local attachments = record.attachments and record.attachments[slot]
            if allowed and attachments and #attachments > 0 then
                local limit = LOADOUTS.AttachmentLimit(classID, record, slot, LOADOUTS.HasUnlockedPro(ply,"bling"))
                allowed = #LOADOUTS.CleanAttachments(class, attachments, limit) == #attachments
            end
            if not allowed then disabled[slot] = true end
        end
    end
    return disabled
end

local function effectiveClass(ply, profile)
    local classID = profile.activeClass
    if not LOADOUTS.UsableClass(classID) then return LOADOUTS.FallbackClass() end
    return next(disabledSlots(ply, classID, profile.classes[classID])) and LOADOUTS.FallbackClass() or classID
end

LOADOUTS.GetSelectedClass = function(ply)
	if not IsValid(ply) then return LOADOUTS.FallbackClass() end
	local profile = loadProfile(ply)
	return effectiveClass(ply, profile)
end

local function makeState(ply)
    local profile = loadProfile(ply)
    local disabled = {}
    for classID, record in pairs(profile.classes) do
        local slots = disabledSlots(ply, classID, record)
        if next(slots) then disabled[classID] = slots end
    end
    return {
        portable = ply.GW4XLoadoutPortable == true,
        activeClass = profile.activeClass,
        classes = profile.classes,
        disabled = disabled,
        editDeadline = ply.GW4XLoadoutEditDeadline or 0
    }
end

local function sendState(ply, accepted, message)
	if not IsValid(ply) then return end
	local compressed = util.Compress(util.TableToJSON(makeState(ply)) or "{}")
	if not isstring(compressed) or #compressed > MAX_NET_DATA then return end

	net.Start(STATE_NET)
	net.WriteBool(accepted == true)
	net.WriteString(isstring(message) and message or "")
	net.WriteUInt(#compressed, 16)
	net.WriteData(compressed, #compressed)
	net.Send(ply)
end

local function setActiveClass(ply, profile, classID)
    if not isKnownClass(classID) then return false, "Unknown class." end
    if not LOADOUTS.UsableClass(classID) then return false, "The standard classes need Modern Wokefare Classic." end
    if next(disabledSlots(ply, classID, profile.classes[classID])) then
        return false, "Edit the disabled slots to use this class on this server."
    end
	profile.activeClass = classID
	return true, "Class selected."
end

local function changeWeapon(ply, profile, classID, slot, weaponClass, attachments, camo)
	if not isKnownClass(classID) then return false, "Unknown class." end
	if not isCustomClass(classID) then return false, "Only custom classes can be edited." end
	if slot ~= "primary" and slot ~= "secondary" then return false, "Unknown weapon slot." end
	if weaponClass ~= "" and not isAllowedWeapon(ply, weaponClass, slot) then
		return false, "That weapon is unavailable or not allowed for this player."
	end
	if camo ~= nil and (not LOADOUTS.GetCamouflage(camo) or (camo ~= "" and weaponClass == "")) then
		return false, "Invalid camouflage selection."
	end

	local record = cleanClassRecord(classID, profile.classes[classID])
	local otherSlot = slot == "primary" and "secondary" or "primary"
	if weaponClass ~= "" and record[otherSlot] == weaponClass then
		return false, "Choose a different weapon for each slot."
	end

	local weaponChanged = record[slot] ~= weaponClass
	local gameplayChanged = weaponChanged
	record.attachments = record.attachments or {}
	if attachments then
		local limit = LOADOUTS.AttachmentLimit(classID, record, slot, LOADOUTS.HasUnlockedPro(ply,"bling"))
		local selected = LOADOUTS.CleanAttachments(weaponClass, attachments, limit)
		if #selected ~= table.Count(attachments) then return false, "Attachment selection is unavailable for this loadout." end
		local previous = record.attachments[slot] or {}
		gameplayChanged = gameplayChanged or previous[1] ~= selected[1] or previous[2] ~= selected[2]
		record.attachments[slot] = selected
	elseif weaponChanged then
		record.attachments[slot] = nil
	end
	if camo and camo ~= "" then
		record.camos = record.camos or {}
		record.camos[slot] = camo
	elseif (weaponChanged or camo == "") and record.camos then
		record.camos[slot] = nil
		if not next(record.camos) then record.camos = nil end
	end
	record[slot] = weaponClass
	profile.classes[classID] = record
	if camo ~= nil and not gameplayChanged then return true, "Class saved.", true end
	return true, "Weapon slot updated; it applies on your next spawn."
end

local function changePerk(ply, profile, classID, slotID, perkID)
	if not isKnownClass(classID) then return false, "Unknown class." end
	if not isCustomClass(classID) then return false, "Only custom classes can be edited." end
	if not isstring(slotID) or not string.match(slotID, "^perk[123]$") then
		return false, "Unknown perk slot."
	end
	if perkID ~= "none" and (not findPerk(slotID, perkID) or LOADOUTS.LockedPerkRank(ply,perkID)) then
		return false, "That perk is unavailable for this slot."
	end

	local record = cleanClassRecord(classID, profile.classes[classID])
	record.perks = istable(record.perks) and record.perks or {}
	record.perks[slotID] = perkID
	profile.classes[classID] = record
	return true, "Perk selection saved; it will be shown on your next spawn."
end

local function changeDeathstreak(profile, classID, deathstreakID)
	if not isKnownClass(classID) then return false, "Unknown class." end
	if not isCustomClass(classID) then return false, "Only custom classes can be edited." end
	if deathstreakID ~= "none" and not findDeathstreak(deathstreakID) then
		return false, "That death streak is unavailable."
	end

	local record = cleanClassRecord(classID, profile.classes[classID])
	record.deathstreak = deathstreakID
	profile.classes[classID] = record
	return true, "Death streak selection saved."
end

local function changeEquipment(profile, classID, slot, id)
 if not isKnownClass(classID) or not isCustomClass(classID) then return false, "Only custom classes can be edited." end
 if slot ~= "equipment" and slot ~= "tactical" then return false, "Unknown equipment slot." end
 local entry = LOADOUTS.GetEquipmentEntry(slot, id)
 if id ~= "" and (not entry or entry.id ~= id) then return false, "Unknown equipment selection." end
 local record = cleanClassRecord(classID, profile.classes[classID])
 record[slot] = entry and entry.id or nil
 profile.classes[classID] = record
 return true, "Equipment selection saved."
end

function LOADOUTS.CanApplyEditsNow(ply)
 return IsValid(ply) and ply:Alive() and not ply:GetNW2Bool("IW4LastStand", false)
  and CurTime() < (ply.GW4XLoadoutEditDeadline or 0)
end

local function renameClass(profile, classID, requestedName)
	if not isCustomClass(classID) or not isKnownClass(classID) then return false, "Only custom classes can be renamed." end
	if not isstring(requestedName) or #requestedName > 96 then return false, "Class name is too long." end

	local name = string.gsub(requestedName, "%c", "")
	name = string.Trim(string.sub(name, 1, 40))
	if name == "" then return false, "Enter a class name." end

	local record = cleanClassRecord(classID, profile.classes[classID])
	record.name = name
	profile.classes[classID] = record
	return true, "Class renamed."
end

local function resetClass(profile, classID, preset)
	if not LOADOUTS.HasMWC() then return false, "Resetting a class needs Modern Wokefare Classic." end
	if not isKnownClass(classID) then return false, "Unknown class." end
	if not isCustomClass(classID) then return false, "Only custom classes can be edited." end
 if preset~="" and (not isKnownClass(preset) or isCustomClass(preset))then return false,"Unknown class."end
 local record=defaultClassRecord(preset~="" and preset or classID)
 if preset~=""then
  record.perks=LOADOUTS.ClassPerks(preset,record)
  record.attachments = {}
  for _, slot in ipairs({"primary", "secondary"}) do
   if record[slot] then record.attachments[slot] = LOADOUTS.GetClassAttachments(preset, {}, slot, record[slot], true) end
  end
  for _,entry in ipairs(LOADOUTS.DeathstreakRoster)do if entry.name==LOADOUTS.Classes[preset].deathstreak then record.deathstreak=entry.id;break end end
 end
 record.name=defaultClassRecord(classID).name
 profile.classes[classID]=record
 return true,"Class reset."
end

hook.Add("PlayerInitialSpawn", "GW4X.Loadouts.RestoreSelection", function(ply)
	timer.Simple(0, function()
		if not IsValid(ply) then return end
		local profile = loadProfile(ply)
		ply:SetNW2String("GW4X_LoadoutClass", profile.activeClass)
	end)
end)

hook.Add("PlayerSpawn", "GW4X.Loadouts.ShowPerks", function(ply)
 ply.GW4XOMASwitch = nil
 ply.GW4XCopycatLife,ply.GW4XCopycatPending=ply.GW4XCopycatPending,nil
 -- Only a real spawn starts this window. Edits and class changes never refresh it.
 ply.GW4XLoadoutEditDeadline = CurTime() + EDIT_WINDOW_SECONDS
 ply:SetNW2Float("GW4X_LoadoutEditDeadline", ply.GW4XLoadoutEditDeadline)
	local profile = loadProfile(ply)
    local classID = effectiveClass(ply, profile)
    local record = profile.classes[classID] or {}
    local perks=LOADOUTS.ClassPerks(classID,record)
    local death=LOADOUTS.ActivateDeathstreak(ply,classID,record)
	local copy=ply.GW4XCopycatLife
	if copy then perks=LOADOUTS.ClassPerks(copy.classID,copy.record) end
	net.Start(PERK_POPUP_NET)
	for index = 1, 3 do
		net.WriteString(perks["perk" .. index] or "")
	end
	net.WriteBool(LOADOUTS.HasUnlockedPro(ply,"bling"))
	net.WriteString(death)
	net.Send(ply)
end)

net.Receive(REQUEST_NET, function(bits, ply)
    if not IsValid(ply) or bits > (PORTABLE_PROFILE_LIMIT + 1) * 8 then return end
    local now = CurTime()
    if ply.GW4XLoadoutLastRequest and now - ply.GW4XLoadoutLastRequest < .5 then return end
    ply.GW4XLoadoutLastRequest = now
    if bits >= 8 and not ply.GW4XLoadoutPortable then
        local raw = net.ReadString()
        local decoded = raw ~= "" and util.JSONToTable(raw, false, true)
        if istable(decoded) and istable(decoded.classes) then
            local profile = cleanProfile(decoded, LOADOUTS.DefaultClass)
            saveProfile(ply, profile)
            if LOADOUTS.CanApplyEditsNow(ply) then applyLoadout(ply) end
        end
        ply.GW4XLoadoutPortable = true
    end
    sendState(ply, true, "")
end)

net.Receive(EDIT_NET, function(length, ply)
	if length > 4096 then return end
	local action = net.ReadUInt(3)
	local classID = net.ReadString()
	local slot = net.ReadString()
	local value = net.ReadString()
	local now = CurTime()
	if ply.GW4XLoadoutEditAfter and now < ply.GW4XLoadoutEditAfter then
		sendState(ply, false, "Please wait before changing another class setting.")
		return
	end
	ply.GW4XLoadoutEditAfter = now + 0.1
	local profile = loadProfile(ply)
	local accepted, message = false, "Unknown loadout action."
	local cosmeticOnly
	local previousClass = profile.activeClass

	if action == ACTION_SELECT_CLASS then
		accepted, message = setActiveClass(ply, profile, classID)
	elseif action == ACTION_SET_WEAPON then
		accepted, message = changeWeapon(ply, profile, classID, slot, value)
	elseif action == ACTION_SET_WEAPON_ATTACHMENTS then
		local selection = util.JSONToTable(value)
		if istable(selection) and isstring(selection.class) and istable(selection.attachments) then
			accepted, message, cosmeticOnly = changeWeapon(ply, profile, classID, slot, selection.class, selection.attachments, selection.camo)
		else
			message = "Invalid attachment selection."
		end
	elseif action == ACTION_RENAME then
		accepted, message = renameClass(profile, classID, value)
	elseif action == ACTION_RESET then
		accepted, message = resetClass(profile, classID, value)
	elseif action == ACTION_SET_PERK then
		accepted, message = changePerk(ply, profile, classID, slot, value)
	elseif action == ACTION_SET_DEATHSTREAK then
		accepted, message = changeDeathstreak(profile, classID, value)
	elseif action == ACTION_SET_EQUIPMENT then
		accepted, message = changeEquipment(profile, classID, slot, value)
	end

	if accepted then
		local persisted = saveProfile(ply, profile)
		if action == ACTION_SELECT_CLASS then
			ply.GW4XCopycatLife=nil
			hook.Run("GW4XLoadoutClassSelected", ply, classID, LOADOUTS.Classes[classID])
		end
  local affectsActive = not cosmeticOnly and classID == profile.activeClass and action ~= ACTION_RENAME
  if affectsActive then
   if LOADOUTS.CanApplyEditsNow(ply) then
    applyLoadout(ply)
    message = "Loadout applied now."
   elseif action == ACTION_SELECT_CLASS and previousClass ~= classID and ply:Alive()
    and CoDHUD_RoundActive and not CoDHUD_RoundStarting and not CoDHUD_RoundEnding and LOADOUTS.HasPerk(ply, "oma") then
    local token = {}
    ply.GW4XOMASwitch = token
    local duration = LOADOUTS.HasPerk(ply, "oma", true) and 3 or 6
    timer.Simple(duration, function()
     if not IsValid(ply) or ply.GW4XOMASwitch ~= token then return end
     ply.GW4XOMASwitch = nil
     if ply:Alive() and CoDHUD_RoundActive and not CoDHUD_RoundEnding
      and profile.activeClass == classID and LOADOUTS.HasPerk(ply, "oma") then applyLoadout(ply) end
    end)
    message = "One Man Army is changing your class."
   else
    message = "Loadout saved; it applies on your next spawn."
   end
  elseif not cosmeticOnly and action ~= ACTION_RENAME then
   message = "Class saved. Select it to use this loadout."
  end
		if not persisted then
			message = message .. " Changes will last for this session; server saving failed."
		end
	end

	sendState(ply, accepted, message)
end)

-- The same path serves PlayerLoadout and the server-owned post-spawn edit window.
applyLoadout = function(ply)
 if not IsValid(ply) or ply:GetNW2Bool("IW4LastStand", false) then return end
 local profile = loadProfile(ply)
 local classID = effectiveClass(ply, profile)
 local record = profile.classes[classID]
 local copy=ply.GW4XCopycatLife
 if copy then classID,record=copy.classID,copy.record end
 if not istable(record) then return end
 local primary = isAllowedWeapon(ply, record.primary, "primary") and record.primary or nil
 local secondary = isAllowedWeapon(ply, record.secondary, "secondary") and record.secondary or nil
 if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply, false) end
 ply:StripWeapons()
 ply:RemoveAllAmmo()
 local perks = LOADOUTS.ClassPerks(classID, record)
 local pro = LOADOUTS.HasUnlockedPro(ply,"bling")
 local function giveWeapon(class, slot)
  if not class then return end
  local weapon = ply:Give(class)
  if not IsValid(weapon) then return end
  local attachments=LOADOUTS.GetClassAttachments(classID,record,slot,class,pro)
   LOADOUTS.ApplyWeaponAttachments(weapon,attachments)
   LOADOUTS.ApplyWeaponCamo(weapon,record.camos and record.camos[slot])
   weapon.GW4XLoadoutAttachmentCount=#attachments
  local ammo, clip = weapon:GetPrimaryAmmoType(), weapon:GetMaxClip1()
  if LOADOUTS.HasUnlockedPro(ply,"scavenger") and perks.perk1 == "scavenger" and ammo >= 0 and clip > 0
   and (not GW4X.Rules or GW4X.Rules.Value("perks") == 1) then ply:GiveAmmo(clip * 2, ammo, true) end
 end
 giveWeapon(primary, "primary")
 giveWeapon(secondary, "secondary")
 for _, slot in ipairs({ "equipment", "tactical" }) do
  local entry = LOADOUTS.GetClassEquipment(classID, record, slot)
  LOADOUTS.SetEquipmentCount(ply, slot, entry and entry.count or 0)
  ply:SetNW2String("GW4X_Loadout_" .. slot, entry and entry.id or "")
 end
 if primary then ply:SelectWeapon(primary)
 elseif secondary then ply:SelectWeapon(secondary) end
 ply.GW4XAppliedLoadout = table.Copy(record)
 ply:SetNW2String("GW4X_AppliedLoadoutClass", classID)
 for i=1,3 do ply:SetNW2String("GW4X_Perk_"..i,perks["perk"..i]) end
 ply:SetNW2Bool("GW4X_PerkPro", pro)
 hook.Run("GW4XLoadoutApplied", ply, classID, table.Copy(record))
 return true
end
LOADOUTS.ApplyLoadout = applyLoadout
hook.Add("PlayerLoadout", "GW4X.Loadouts.ApplyWeaponSlots", applyLoadout)
