-- Shared class preview data and registration API for GW4X.

GW4X = GW4X or {}
GW4X.Loadouts = GW4X.Loadouts or {}

local LOADOUTS = GW4X.Loadouts

LOADOUTS.Camouflages = {
	{id = "", name = "None", description = "Standard finish."},
	{id = "desert", name = "Desert", description = "Tan desert camouflage finish."},
	{id = "arctic", name = "Arctic", description = "Arctic camouflage finish."},
	{id = "woodland", name = "Woodland", description = "Green woodland camouflage finish."},
	{id = "digital", name = "Digital", description = "Digital camouflage finish."},
	{id = "red_urban", name = "Urban", description = "Red urban camouflage finish."},
	{id = "blue_tiger", name = "Blue Tiger", description = "Blue tiger stripe camouflage finish."},
	{id = "red_tiger", name = "Red Tiger", description = "Red tiger stripe camouflage finish."},
	{id = "orange_fall", name = "Fall", description = "Orange fall camouflage finish."}
}

local camouflageByID = {}
for _, camo in ipairs(LOADOUTS.Camouflages) do
	if camo.id ~= "" then camo.material = "gw4x_loadout/camos/unlock_camo_" .. camo.id .. ".png" end
	camouflageByID[camo.id] = camo
end

function LOADOUTS.GetCamouflage(id)
	return camouflageByID[id]
end

LOADOUTS.DefaultClass = "grenadier"
-- The standard MW2 classes are built from Modern Wokefare Classic's mg_ weapons (base mwc_base). Without it only
-- the custom classes are offered, and classes can't be reset.
function LOADOUTS.HasMWC() return weapons.GetStored("mwc_base") ~= nil end
function LOADOUTS.UsableClass(classID)
	return LOADOUTS.HasMWC() or isstring(classID) and string.match(classID, "^custom_%d+$") ~= nil
end
function LOADOUTS.FallbackClass() return LOADOUTS.HasMWC() and LOADOUTS.DefaultClass or "custom_1" end
LOADOUTS.ClassOrder = {
	"grenadier",
	"first_recon",
	"overwatch",
	"scout_sniper",
	"riot_control",
	"custom_1",
	"custom_2",
	"custom_3",
	"custom_4",
	"custom_5"
}

LOADOUTS.Classes = {
	grenadier = {
		name = "Grenadier",
		primary = { name = "FAMAS", class = "mg_famas", attachmentArt = {"m203"} },
		secondary = { name = "SPAS-12", class = "mg_spas12", attachmentArt = {"suppressor"} },
		lethal = "Frag",
		tactical = "Stun Grenade x2",
		perks = {
			{ name = "Scavenger Pro", effect = "+ Extra Mags" },
			{ name = "Stopping Power Pro", effect = "+ Extra Damage Vs. Vehicles" },
			{ name = "Commando Pro", effect = "+ No falling damage." }
		},
		deathstreak = "Copycat"
	},
	first_recon = {
		name = "First Recon",
		primary = { name = "UMP45", class = "mg_ump45", attachmentArt = {"eotech"} },
		secondary = { name = ".44 Magnum", class = "mg_magnum", attachmentArt = {"tactical"} },
		lethal = "Semtex",
		tactical = "Flash Grenade x2",
		perks = {
			{ name = "Marathon Pro", effect = "+ Climb Faster" },
			{ name = "Lightweight Pro", effect = "+ Quick Aim After Sprinting" },
			{ name = "Ninja Pro", effect = "+ Silent Footsteps" }
		},
		deathstreak = "Final Stand"
	},
	overwatch = {
		name = "Overwatch",
		primary = { name = "L86 LSW", class = "mg_l86", attachmentArt = {"reflex", "grip"} },
		secondary = { name = "AT4-HS", class = "mg_at4" },
		lethal = "Semtex",
		tactical = "Flash Grenade x2",
		perks = {
			{ name = "Bling Pro", effect = "+ 2 Secondary Attachments" },
			{ name = "Danger Close Pro", effect = "+ Extra Air Support Damage" },
			{ name = "SitRep Pro", effect = "+ Louder Enemy Footsteps" }
		},
		deathstreak = "Painkiller"
	},
	scout_sniper = {
		name = "Scout Sniper",
		primary = { name = "Barrett .50cal", class = "mg_barrett", attachmentArt = {"heartbeat", "fmj"} },
		secondary = { name = "USP .45", class = "mg_usp", attachmentArt = {"suppressor"} },
		lethal = "Tactical Insertion",
		tactical = "Smoke Grenade x1",
		perks = {
			{ name = "Bling Pro", effect = "+ 2 Secondary Attachments" },
			{ name = "Cold-Blooded Pro", effect = "+ No Red Name or Crosshair" },
			{ name = "Scrambler Pro", effect = "+ Delay Claymores" }
		},
		deathstreak = "Copycat"
	},
	riot_control = {
		name = "Riot Control",
		primary = { name = "Riot Shield", class = "mg_riotshield" },
		secondary = { name = "PP2000", class = "mg_pp2000", attachmentArt = {"akimbo"} },
		lethal = "Blast Shield",
		tactical = "Stun Grenade x2",
		perks = {
			{ name = "Marathon Pro", effect = "+ Climb Faster" },
			{ name = "Hardline Pro", effect = "+ Earlier Deathstreaks" },
			{ name = "Commando Pro", effect = "+ No Falling Damage" }
		},
		deathstreak = "Painkiller"
	},
	custom_1 = { name = "Custom Class 1" },
	custom_2 = { name = "Custom Class 2" },
	custom_3 = { name = "Custom Class 3" },
	custom_4 = { name = "Custom Class 4" },
	custom_5 = { name = "Custom Class 5" }
}

-- Other GW4X modules can add or replace a class's preview data here.
function LOADOUTS.RegisterClass(classID, definition)
	if not isstring(classID) or not string.match(classID, "^[%w_%-]+$") or not istable(definition) then
		return false
	end

	definition.name = isstring(definition.name) and definition.name or classID
	LOADOUTS.Classes[classID] = definition
	if not table.HasValue(LOADOUTS.ClassOrder, classID) then
		LOADOUTS.ClassOrder[#LOADOUTS.ClassOrder + 1] = classID
	end
	return true
end

function LOADOUTS.GetClass(classID)
	return LOADOUTS.Classes[classID]
end

LOADOUTS.WeaponFamiliesBySlot = {
	primary = {
		assault_rifles = true,
		submachine_guns = true,
		light_machine_guns = true,
		sniper_rifles = true,
		riot_shield = true
	},
	secondary = {
		machine_pistols = true,
		shotguns = true,
		handguns = true,
		launchers = true
	}
}

local function normalizeWeaponLabel(value)
	if not isstring(value) then return "" end
	local normalized = string.lower(string.gsub(value, "[%p_]+", " "))
	return string.Trim(string.gsub(normalized, "%s+", " "))
end

local stockWeapons = {
 weapon_pistol = {"#HL2_Pistol", "handguns"},
 weapon_357 = {"#HL2_357", "handguns"},
 weapon_smg1 = {"#HL2_SMG1", "submachine_guns"},
 weapon_ar2 = {"#HL2_AR2", "assault_rifles"},
 weapon_shotgun = {"#HL2_Shotgun", "shotguns"},
 weapon_crossbow = {"#HL2_Crossbow", "sniper_rifles"},
 weapon_rpg = {"#HL2_RPG", "launchers"}
}
local sandboxTools = {gmod_tool = true, gmod_camera = true, weapon_physgun = true, weapon_physcannon = true,
 weapon_fists = true, weapon_frag = true, weapon_bugbait = true, weapon_medkit = true,
 weapon_crowbar = true, weapon_stunstick = true}

function LOADOUTS.IsWeaponID(class)
 return isstring(class) and #class <= 96 and class:match("^[%w_%-]+$") ~= nil
  and not sandboxTools[class] and not class:StartWith("gw4x_equipment_") and not class:StartWith("weapon_gw4x_")
end

local function weaponRegistry()
 return list.GetForEdit("Weapon", true) or {}
end

function LOADOUTS.GetWeaponDefinition(class)
 if not LOADOUTS.IsWeaponID(class) then return end
 local stock = stockWeapons[class]
 if stock then return {PrintName = stock[1], Spawnable = true, GW4XStockWeapon = true} end
 local stored = weapons.GetStored(class)
 local listed = weaponRegistry()[class]
 if stored and (stored.Spawnable == true or listed and listed.Spawnable == true) then return stored, listed end
 if listed and listed.Spawnable == true then return listed end
end

local attachmentArt = {
 {"m203", "m203", "grenade launcher", "underbarrel_gl", "underbarrel gl"},
 {"reflex", "reflex", "reddot", "red dot", "collimator"},
 {"suppressor", "suppress", "silenc"},
 {"thermal", "thermal"}, {"acog", "acog"}, {"fmj", "fmj", "full metal"},
 {"shotgun", "underbarrel shotgun", "underbarrel_shotgun", "masterkey"},
 {"eotech", "eotech", "holographic", "holo"}, {"heartbeat", "heartbeat"},
 {"akimbo", "akimbo", "dual wield", "magazine_dual"},
 {"mags", "extended", "extmag", "magazine", "mags"},
 {"grip", "att_iw4_grip", "foregrip", "vertical grip"},
 {"tactical", "att_iw4_tactical", "tactical knife", "tactical_knife"}, {"dtap", "double tap", "rapid fire", "att_iw4_rof"}
}

function LOADOUTS.GetAttachmentArt(id, attachment)
 local name = (id .. " " .. tostring(attachment.Name or "")):lower()
 for _, aliases in ipairs(attachmentArt) do
  for i = 2, #aliases do
   if name:find(aliases[i], 1, true) then return aliases[1] end
  end
 end
end

function LOADOUTS.GetWeaponDefinitions()
 local definitions = {}
 for class in pairs(stockWeapons) do definitions[class] = LOADOUTS.GetWeaponDefinition(class) end
 for _, weapon in ipairs(weapons.GetList()) do
  local class = weapon.ClassName
  if LOADOUTS.IsWeaponID(class) and weapon.Spawnable == true then definitions[class] = weapon end
 end
 for class in pairs(weaponRegistry()) do
  if not definitions[class] then definitions[class] = LOADOUTS.GetWeaponDefinition(class) end
 end
 return definitions
end

LOADOUTS.WeaponOverrides = LOADOUTS.WeaponOverrides or {}
function LOADOUTS.IsDefaultLoadoutWeapon(class)
 return class:StartWith("mg_")
end

function LOADOUTS.IsLoadoutWeaponClass(class)
 if not LOADOUTS.IsWeaponID(class) then return false end
 local override = LOADOUTS.WeaponOverrides[class]
 if override ~= nil then return override end
 return LOADOUTS.IsDefaultLoadoutWeapon(class)
end

local function hasWeaponLabel(text, label)
	local padded = " " .. text .. " "
	if string.find(padded, " " .. label .. " ", 1, true) then return true end
	if string.sub(label, -1) ~= "s" then
		return string.find(padded, " " .. label .. "s ", 1, true) ~= nil
	end
	return false
end

-- Explicit IDs keep the selected weapon base independent of spawnmenu labels.
LOADOUTS.WeaponFamilyOverrides = {
 mg_famas="assault_rifles",mg_spas12="shotguns",mg_ump45="submachine_guns",
 mg_magnum="handguns",mg_l86="light_machine_guns",mg_rpg7="launchers",mg_at4="launchers",
 mg_barrett="sniper_rifles",mg_usp="handguns",mg_riotshield="riot_shield",mg_pp2000="machine_pistols",
 mg_fal="assault_rifles",mg_scarh="assault_rifles"
}

function LOADOUTS.GetWeaponFamily(classID, definition, fallbackDefinition)
	if not LOADOUTS.IsWeaponID(classID) then return nil end
	if stockWeapons[classID] then return stockWeapons[classID][2] end
	if LOADOUTS.WeaponFamilyOverrides[classID] then return LOADOUTS.WeaponFamilyOverrides[classID] end

	local registry = weaponRegistry()
	local registeredDefinition = registry[classID]
	local script = not istable(definition) and weapons.Get(classID) or nil
	local primaryDefinition = istable(definition) and definition
		or (istable(script) and script) or registeredDefinition or {}
	local secondaryDefinition = istable(fallbackDefinition) and fallbackDefinition
		or registeredDefinition or {}

	local category = normalizeWeaponLabel(primaryDefinition.Category)
	if category == "" then category = normalizeWeaponLabel(secondaryDefinition.Category) end
	local subcategory = normalizeWeaponLabel(primaryDefinition.SubCategory or primaryDefinition.SubCatType or primaryDefinition.Class)
	if subcategory == "" then
		subcategory = normalizeWeaponLabel(secondaryDefinition.SubCategory or secondaryDefinition.SubCatType)
	end
	local weaponName = primaryDefinition.PrintName
	if not isstring(weaponName) or weaponName == "" then weaponName = secondaryDefinition.PrintName end
	local classAndName = normalizeWeaponLabel(classID .. " " .. tostring(weaponName or ""))

	local source = string.Trim(category .. " " .. subcategory .. " " .. classAndName)
	local function has(label)
		return hasWeaponLabel(source, label)
	end

	if has("riot shield") or has("riotshield") then return "riot_shield" end
	if has("machine pistol") or has("automatic pistol") or has("glock 18") or has("g18")
		or has("raffica") or has("pp2000") or has("tmp") then return "machine_pistols" end
	if has("shotgun") or has("spas12") or has("spas 12") then return "shotguns" end
	if has("rpg") or has("launcher") or has("at4") or has("javelin") or has("stinger") then return "launchers" end
	if has("sniper") or has("marksman rifle") or has("barrett") or has("intervention") then return "sniper_rifles" end
	if has("sub machine gun") or has("submachine gun") or has("smg") or has("ump45") then return "submachine_guns" end
	if has("light machine gun") or has("machine gun") or has("lmg") or has("lsw") or has("rpd") then return "light_machine_guns" end
	if has("assault rifle") then return "assault_rifles" end
	if has("revolver") or has("357") or has("magnum") or has("pistol") or has("handgun") or has("usp") then return "handguns" end
	if primaryDefinition.Slot == 1 then return "handguns" end

	return "assault_rifles"
end

function LOADOUTS.IsWeaponFamilyAllowedForSlot(family, slot)
	if not isstring(family) or not isstring(slot) then return false end
	local allowed = LOADOUTS.WeaponFamiliesBySlot[slot]
	return istable(allowed) and allowed[family] == true
end

function LOADOUTS.AttachmentLimit(classID, record, slot, proEnabled)
 local perks = LOADOUTS.ClassPerks(classID, record)
 local rules = GW4X.Rules
 if rules and rules.Value and rules.Value("perks") == 0 then return 1 end
 if perks.perk1 == "bling" and (slot == "primary" or proEnabled) then return 2 end
 return 1
end

function LOADOUTS.GetClassAttachments(classID, record, slot, class, pro)
 if record.attachments and record.attachments[slot] then
  return LOADOUTS.CleanAttachments(class, record.attachments[slot], LOADOUTS.AttachmentLimit(classID, record, slot, pro))
 end
 local preset = not classID:StartWith("custom_") and LOADOUTS.Classes[classID]
 local weapon = preset and preset[slot]
 local result = {}
 if not weapon or not weapon.attachmentArt then return result end
 local options, used = LOADOUTS.AttachmentOptions(class), {}
 for _, art in ipairs(weapon.attachmentArt) do
  for _, option in ipairs(options) do
   if option.art == art and not used[option.slot] then
    result[#result + 1] = option.id
    used[option.slot] = true
    break
   end
  end
 end
 return result
end

function LOADOUTS.CleanAttachments(class, requested, limit)
 local result, used, options = {}, {}, {}
 if not istable(requested) or #requested == 0 or limit <= 0 then return result end
 for _, entry in ipairs(LOADOUTS.AttachmentOptions(class)) do options[entry.id] = entry end
 for _, id in ipairs(requested) do
  local option = isstring(id) and options[id]
  if option and not used[option.slot] then
   result[#result + 1] = id
   used[option.slot] = true
   if #result == limit then break end
  end
 end
 return result
end
