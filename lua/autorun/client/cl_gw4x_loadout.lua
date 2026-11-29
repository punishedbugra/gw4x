local function upper(value)return GW4X and GW4X.UpperText and GW4X.UpperText(value)or string.upper(value)end
local function tightText(...)local C=GW4X.Callsign;return(C and C.DrawTightText or draw.SimpleText)(...)end
GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- GW4X Edit Class screen, opened from the pause menu's Choose Class page.

if SERVER then return end

GW4X = GW4X or {}
GW4X.Loadouts = GW4X.Loadouts or {}
GW4X.LoadoutMenu = GW4X.LoadoutMenu or {}

local LOADOUTS = GW4X.Loadouts
local MENU = GW4X.LoadoutMenu
if not GW4X.MenuScene and file.Exists("gw4x_pausemenu/cl_menu_scene.lua", "LUA") then
	include("gw4x_pausemenu/cl_menu_scene.lua")
end
local SCENE = GW4X.MenuScene
local REQUEST_NET = "GW4X_Loadout_Request"
local PROFILE_FILE = "gw4x_loadout_profile.json"
local PROFILE_LIMIT = 16384
local portableProfile
local STATE_NET = "GW4X_Loadout_State"
local EDIT_NET = "GW4X_Loadout_Edit"
local ACTION_SELECT_CLASS = 0
local ACTION_RENAME = 2
local ACTION_RESET = 3
local ACTION_SET_PERK = 4
local ACTION_SET_DEATHSTREAK = 5
local ACTION_SET_EQUIPMENT = 6
local ACTION_SET_WEAPON_ATTACHMENTS = 7
local HOVER_SOUND = "gw4x/pausemenu/ui_over_v2.mp3"
local SELECT_SOUND = "gw4x/pausemenu/ui_select_hz_1.mp3"
local HOVER_PULSE_SECONDS = 1.7
local OPEN_FADE_SECONDS = 0.18
local TITLE_FONT = "GW4XLoadoutTitle"
local ITEM_FONT = "GW4XLoadoutItem"
local SMALL_FONT = "GW4XLoadoutSmall"
local HEADER_FONT = "GW4XLoadoutHeader"
local MW2_CURSOR = Material("gw4x/pausemenu/mw2/3_cursor3.png", "smooth")

local WHITE = Color(245, 246, 242)
local MUTED = Color(193, 196, 194)
local SUBTLE = Color(218, 221, 219)
local YELLOW = Color(235, 218, 44)
local GREEN = Color(123, 219, 144)
local PICKER_DIMMED = Color(170, 170, 170)
local PICKER_OVERVIEW_ALPHA = 144

local frame
local pauseMenuAttached = false
local pauseMenuReturnRoute = "private_match"
local renameDialog
local resetConfirmOverlay
local activeClassID = LOADOUTS.DefaultClass or "grenadier"
local activeSection = "overview"
local state = { activeClass = activeClassID, classes = {} }
local weaponCatalog = {}
local weaponByClass = {}
local weaponCatalogBuilt = false
local statusText, statusError = "", false
local centerHeading = "CREATE A CLASS"
local centerLines = {}
local previewCanvas
local classPreviewPanel
local weaponPickerOverlay
local perkPickerOverlay
local equipmentPickerOverlay
local equipmentPickerSlot
local equipmentPickerEntry
local deathstreakPickerOverlay
local weaponFamilyList
local weaponItemList
local weaponPickerMode
local weaponPickerSlot
local perkPickerSlot
local perkPickerList
local deathstreakPickerList
local deathstreakPickerEntry
local classActionButtons = {}
local activeWeaponFamily
local weaponIconImage
local weaponInfoPanel
local weaponStatsPanel
local weaponPickerTitle = ""
local attachmentWeaponName
local weaponPickerLines = {}
local attachmentPreview
local perkPickerEntry
local perkMaterialCache = {}
local showClassOverview
local leftRailWidth = 0
local centerX = 0
local centerWidth = 0
local previewX = 0
local previewWidth = 0

local WEAPON_FAMILY_ORDER = {
	primary = { "assault_rifles", "submachine_guns", "light_machine_guns", "sniper_rifles", "riot_shield" },
	secondary = { "machine_pistols", "shotguns", "handguns", "launchers" }
}

local WEAPON_FAMILY_LABELS = {
	assault_rifles = "Assault Rifles",
	submachine_guns = "Sub Machine Guns",
	light_machine_guns = "Light Machine Guns",
	sniper_rifles = "Sniper Rifles",
	machine_pistols = "Machine Pistols",
	shotguns = "Shotguns",
	handguns = "Handguns",
	launchers = "Launchers",
	riot_shield = "Riot Shield"
}

local ATTACHMENT_ORDER = {}
for index, art in ipairs({"m203","reflex","suppressor","acog","fmj","shotgun","eotech",
 "heartbeat","thermal","mags","grip","akimbo","tactical","dtap"}) do ATTACHMENT_ORDER[art] = index end

local function createFonts()
 local s=ScrH()/1080
  for _,entry in ipairs({{TITLE_FONT,"BankGothic Md BT",48},{HEADER_FONT,"BankGothic Md BT",34},{ITEM_FONT,"Conduit ITC",38},{SMALL_FONT,"Conduit ITC",37}})do
  GW4X.CreateFont(entry[1],{font=entry[2],size=math.Round(entry[3]*s),weight=500,antialias=true})
 end
end
createFonts()
hook.Add("OnScreenSizeChanged","GW4X.Loadout.Fonts",createFonts)

local function T(english)
	return GW4X.Translate("gw4x.loadout",english)
end

local function TMessage(english)
	local key = "gw4x.loadout.message." .. string.gsub(string.lower(english), "[^%w]+", ".")
	key = string.gsub(key, "%.$", "")
	local translated = language.GetPhrase(key)
	return translated ~= key and translated or english
end

local function localizeServerMessage(message)
	local warning = "Changes will last for this session; server saving failed."
	if string.sub(message, -#warning) == warning then
		local base = string.Trim(string.sub(message, 1, #message - #warning))
		return TMessage(base) .. " " .. TMessage(warning)
	end
	return TMessage(message)
end

local function IsOpen()
	return IsValid(frame)
end

local function setBlankCursorTree(panel)
	if not IsValid(panel) then return end
	panel:SetCursor("blank")
	for _, child in ipairs(panel:GetChildren()) do
		setBlankCursorTree(child)
	end
end

local function drawClassMenuAtmosphere(width,height)SCENE.PaintMenuBackground(width,height)end

local function isKnownClass(classID)
	return isstring(classID) and istable(LOADOUTS.Classes[classID])
end

local function isCustomClass(classID)
	return isstring(classID) and string.match(classID, "^custom_%d+$") ~= nil
end

local WEAPON_NAME_OVERRIDES = {
	-- Some IW4 weapon scripts expose their internal token as PrintName.
	-- Keep the actual in-game name in the loadout UI in that case.
	iw4rpg = "RPG-7",
 mgfamas="FAMAS",mgspas12="SPAS-12",mgump45="UMP45",mgmagnum=".44 Magnum",mgl86="L86 LSW",mgrpg7="RPG-7",mgbarrett="Barrett .50cal",mgusp="USP .45",mgriotshield="Riot Shield",mgpp2000="PP2000",
	weaponrpg = "RPG-7",
 mgfamas="FAMAS",mgspas12="SPAS-12",mgump45="UMP45",mgmagnum=".44 Magnum",mgl86="L86 LSW",mgrpg7="RPG-7",mgbarrett="Barrett .50cal",mgusp="USP .45",mgriotshield="Riot Shield",mgpp2000="PP2000",
	rpg = "RPG-7",
 mgfamas="FAMAS",mgspas12="SPAS-12",mgump45="UMP45",mgmagnum=".44 Magnum",mgl86="L86 LSW",mgrpg7="RPG-7",mgbarrett="Barrett .50cal",mgusp="USP .45",mgriotshield="Riot Shield",mgpp2000="PP2000"
}

local function normalizeWeaponLabel(value)
	if not isstring(value) then return "" end
	value = string.lower(string.Trim(value))
	value = string.gsub(value, "^#", "")
	return string.gsub(value, "[^%w]", "")
end

local function stripWeaponClassPrefix(classID)
	local name = string.lower(tostring(classID or ""))
	if string.sub(name,1,3)=="mg_" then
  name=string.sub(name,4)
 elseif string.sub(name, 1, 4) == "iw4_" then
		name = string.sub(name, 5)
	elseif string.sub(name, 1, 7) == "weapon_" then
		name = string.sub(name, 8)
	end
	return name
end

local function getWeaponNameOverride(classID)
	local normalized = normalizeWeaponLabel(classID)
	if WEAPON_NAME_OVERRIDES[normalized] then return WEAPON_NAME_OVERRIDES[normalized] end
	local withoutPrefix = stripWeaponClassPrefix(classID)
	return WEAPON_NAME_OVERRIDES[normalizeWeaponLabel(withoutPrefix)]
end

local function resolveWeaponPhrase(value)
	if not isstring(value) or string.Trim(value) == "" then return nil end
	local original = string.Trim(value)
	local key = string.gsub(original, "^#", "")
	local phrase = language.GetPhrase(key)
	if isstring(phrase) and phrase ~= "" and phrase ~= key and phrase ~= original then
		return phrase
	end
	-- Some addons store a literal phrase token with a leading #. Try that form
	-- too, but don't let an unresolved token become the visible weapon name.
	if string.sub(original, 1, 1) ~= "#" then
		phrase = language.GetPhrase("#" .. original)
		if isstring(phrase) and phrase ~= "" and phrase ~= original and phrase ~= "#" .. original then
			return phrase
		end
	end
	if string.sub(original, 1, 1) ~= "#" then return original end
	return nil
end

local function cleanWeaponName(classID, scriptDefinition, registryDefinition)
	local normalizedClass = normalizeWeaponLabel(classID)
	local normalizedShortClass = normalizeWeaponLabel(stripWeaponClassPrefix(classID))
	for _, definition in ipairs({ scriptDefinition or {}, registryDefinition or {} }) do
		for _, field in ipairs({ "AbbrevName", "PrintName" }) do
			local resolved = resolveWeaponPhrase(definition[field])
			local normalizedName = normalizeWeaponLabel(resolved)
			if resolved and normalizedName ~= normalizedClass and normalizedName ~= normalizedShortClass
				and not WEAPON_NAME_OVERRIDES[normalizedName] then
				return resolved
			end
		end
	end
	return getWeaponNameOverride(classID) or string.NiceName(stripWeaponClassPrefix(classID))
end

local function normalizeWeaponIconPath(path)
	if not isstring(path) or string.Trim(path) == "" then return nil end
	path = string.gsub(string.Trim(path), "\\", "/")
	path = string.gsub(path, "^materials/", "")
	path = string.gsub(path, "^/", "")
	local extension = string.match(path, "%.([%w]+)$")
	local base = string.gsub(path, "%.[%w]+$", "")
	local candidates = extension and { path } or { base .. ".png", base .. ".vmt", base .. ".vtf" }
	for _, candidate in ipairs(candidates) do
		if file.Exists("materials/" .. candidate, "GAME") then
			if string.match(string.lower(candidate), "%.png$") then return candidate end
			return string.gsub(candidate, "%.[%w]+$", "")
		end
	end
	return nil
end

-- Weapon icons are the spawn icons, i.e. what the spawn menu shows for the weapon: its IconOverride, otherwise
-- entities/<class>.png, then the older vgui/entities/<class> material the spawn menu falls back to. HUD, pickup
-- and weapon-selection sprites (vgui/hud/..., WepSelectIcon, HudImage and similar) are deliberately not used.
local function getWeaponIcon(definitions, classID)
	for _, definition in ipairs(definitions) do
		if istable(definition) then
			local path = normalizeWeaponIconPath(definition.IconOverride)
			if path then return path end
		end
	end

	local className = tostring(classID or "")
	for _, candidate in ipairs({ "entities/" .. className .. ".png", "vgui/entities/" .. className }) do
		local path = normalizeWeaponIconPath(candidate)
		if path then return path end
	end
	return ""
end

local function buildWeaponCatalog()
	weaponCatalog = {}
	weaponByClass = {}
	weaponCatalogBuilt = true
	local registry = LOADOUTS.GetWeaponDefinitions()
	local ply = LocalPlayer()
	local admin = IsValid(ply) and ply:IsAdmin()

	for classID, definition in pairs(registry) do
		local _, listed = LOADOUTS.GetWeaponDefinition(classID)
		local mounted = not LOADOUTS.ServerWeaponClasses or LOADOUTS.ServerWeaponClasses[classID]
		if mounted and LOADOUTS.IsLoadoutWeaponClass(classID) and (admin or not definition.AdminOnly and not (listed and listed.AdminOnly)) then
			local weaponScript = weapons.GetStored(classID)
			local scriptDefinition = istable(weaponScript) and weaponScript or {}
			local displayDefinition = istable(weaponScript) and weaponScript or definition
			local icon = getWeaponIcon({ scriptDefinition, definition }, classID)
			local family = LOADOUTS.GetWeaponFamily(classID, displayDefinition, definition)
			if family and (LOADOUTS.IsWeaponFamilyAllowedForSlot(family, "primary")
				or LOADOUTS.IsWeaponFamilyAllowedForSlot(family, "secondary")) then
				local entry = {
					class = classID,
					name = cleanWeaponName(classID, scriptDefinition, definition),
					family = family,
					icon = icon,
     description=displayDefinition.Purpose or displayDefinition.Description,
     definition=displayDefinition
				}
				weaponCatalog[#weaponCatalog + 1] = entry
				weaponByClass[classID] = entry
			end
		end
	end

	table.sort(weaponCatalog, function(a, b)
		local nameA, nameB = string.lower(a.name), string.lower(b.name)
		if nameA == nameB then return a.class < b.class end
		return nameA < nameB
	end)
end

local function ensureWeaponCatalog()
	if not weaponCatalogBuilt then buildWeaponCatalog() end
end

function MENU.GetWeaponRuleGroups()
 local lists = {[false] = {}, [true] = {}}
 local groupsBySide = {[false] = {}, [true] = {}}
 local titles = LOADOUTS.ServerWeaponGroups or {}
 for class, record in pairs(LOADOUTS.ServerWeaponClasses or {}) do
  local allowed = LOADOUTS.IsLoadoutWeaponClass(class)
  local id = record.group
  local key = id or ""
  local group = groupsBySide[allowed][key]
  if not group then
   local title = titles[key]
   group = {id = id, name = resolveWeaponPhrase(title) or title or T("Other Weapons"), weapons = {}}
   groupsBySide[allowed][key] = group
   lists[allowed][#lists[allowed] + 1] = group
  end
  local definition, listed = LOADOUTS.GetWeaponDefinition(class)
  definition, listed = definition or {}, listed or {}
  group.weapons[#group.weapons + 1] = {
   class = class,
   name = cleanWeaponName(class, definition, {PrintName = listed.PrintName or record.name}),
   icon = getWeaponIcon({definition, listed}, class),
   model = definition.WorldModel or listed.WorldModel
  }
 end
 for _, groups in pairs(lists) do
  table.sort(groups, function(a, b)
   if not a.id or not b.id then return a.id ~= nil end
   local left, right = a.name:lower(), b.name:lower()
   if left == right then return a.id < b.id end
   return left < right
  end)
  for _, group in ipairs(groups) do
   table.sort(group.weapons, function(a, b)
    local left, right = a.name:lower(), b.name:lower()
    if left == right then return a.class < b.class end
    return left < right
   end)
  end
 end
 return lists
end

local function getClassName(classID)
	local definition = LOADOUTS.Classes[classID]
	local record = state.classes[classID]
	if isCustomClass(classID) and istable(record) and isstring(record.name) and record.name ~= ""
		and (not definition or record.name ~= definition.name) then
		return record.name
	end
	local key = "gw4x.loadout.class." .. tostring(classID or "unknown")
	local translated = language.GetPhrase(key)
	if translated ~= key then return translated end
	return definition and definition.name or T("Unknown Class")
end

local function getWeaponName(classID)
	if not isstring(classID) or classID == "" then return T("Not selected") end
	local entry = weaponByClass[classID]
	return entry and entry.name or cleanWeaponName(classID, nil, nil)
end

local function findWeaponByName(name)
	local wanted = normalizeWeaponLabel(name)
	if wanted == "" then return nil end
	for _, entry in ipairs(weaponCatalog) do
		if normalizeWeaponLabel(entry.name) == wanted
			or normalizeWeaponLabel(entry.class) == wanted
			or normalizeWeaponLabel(getWeaponNameOverride(entry.class) or "") == wanted then
			return entry
		end
	end
	return nil
end

local function getClassWeapon(classID, slot)
	local definition = LOADOUTS.Classes[classID] or {}
	local record = state.classes[classID]
	local selected = istable(record) and record[slot] or nil
	if isstring(selected) then
		if selected == "" then return { name = T("Not selected"), class = "" } end
		return { name = getWeaponName(selected), class = selected }
	end

	local baseValue = definition[slot]
	if istable(baseValue) then
		local entry = isstring(baseValue.class) and weaponByClass[baseValue.class] or nil
		entry = entry or findWeaponByName(baseValue.name)
		return {
			name = entry and entry.name or baseValue.name or T("Not selected"),
			class = baseValue.class or (entry and entry.class) or "",
			icon = entry and entry.icon or ""
		}
	end
	return { name = T("Select a weapon"), class = "" }
end

local function getCosmeticData(classID)
	return LOADOUTS.Classes[classID] or {}
end

local function getPerkSlot(slotID)
	for _, slotData in ipairs(LOADOUTS.PerkRoster or {}) do
		if slotData.id == slotID then return slotData end
	end
	return nil
end

local function getPerkByID(perkID)
	if not isstring(perkID) then return nil end
	for _, slotData in ipairs(LOADOUTS.PerkRoster or {}) do
		for _, perk in ipairs(slotData.perks or {}) do
			if perk.id == perkID then return perk end
		end
	end
	return nil
end

local function perkText(perk, phraseField, fallbackField)
	if not istable(perk) then return "" end
	local phrase = perk[phraseField]
	if isstring(phrase) and phrase ~= "" then
		local translated = language.GetPhrase(phrase)
		if translated ~= phrase then return translated end
	end
	return isstring(perk[fallbackField]) and T(perk[fallbackField]) or ""
end

local function getDeathstreakByID(deathstreakID)
	if not isstring(deathstreakID) then return nil end
	for _, entry in ipairs(LOADOUTS.DeathstreakRoster or {}) do
		if entry.id == deathstreakID then return entry end
	end
	return nil
end

local function getDeathstreakByName(name)
	if not isstring(name) then return nil end
	local wanted = string.lower(string.Trim(name))
	for _, entry in ipairs(LOADOUTS.DeathstreakRoster or {}) do
		if string.lower(entry.name) == wanted then return entry end
	end
	return nil
end

local function getPerkByName(name)
	if not isstring(name) then return nil, false end
	local wanted = string.lower(string.Trim(name))
	local isPro = string.match(wanted, "%s+pro$") ~= nil
	wanted = string.gsub(wanted, "%s+pro$", "")
	for _, slotData in ipairs(LOADOUTS.PerkRoster or {}) do
		for _, perk in ipairs(slotData.perks or {}) do
			if string.lower(perk.name) == wanted then return perk, isPro end
		end
	end
	return nil, isPro
end

local function deathstreakText(entry, field, fallback)
	return perkText(entry, field, fallback)
end

local function getClassPerkDisplay(classID, index)
	local slotID = "perk" .. tostring(index)
	local record = state.classes[classID]
	local selectedID = istable(record) and istable(record.perks) and record.perks[slotID] or nil
	if selectedID == "none" then
		return { name = T("Not configured"), effect = T("Cosmetic preview") }
	end
	local perk = getPerkByID(selectedID)
	if perk then
		local isPro = LOADOUTS.HasUnlockedPro(LocalPlayer(),perk.id)
		local displayName = perkText(perk, "namePhrase", "name")
		local effect = perkText(perk, "descriptionPhrase", "description")
		if isPro then
			displayName = displayName .. " " .. T("Pro")
			effect = perkText(perk, "proDescriptionPhrase", "proDescription")
		end
		return { name = displayName, effect = effect, icon = isPro and perk.proIcon or perk.icon }
	end

	local defaults = getCosmeticData(classID).perks
	local default = istable(defaults) and defaults[index] or nil
	if not istable(default) then return nil end
	local rosterPerk = getPerkByName(default.name)
	if not rosterPerk then return default end
	local isPro=LOADOUTS.HasUnlockedPro(LocalPlayer(),rosterPerk.id)
	local displayName = perkText(rosterPerk, "namePhrase", "name")
	local effect = perkText(rosterPerk, "descriptionPhrase", "description")
	if isPro then
		displayName = displayName .. " " .. T("Pro")
		effect = perkText(rosterPerk, "proDescriptionPhrase", "proDescription")
	end
	return {
		name = displayName,
		effect = effect,
		icon = isPro and rosterPerk.proIcon or rosterPerk.icon
	}
end

local function getClassDeathstreakDisplay(classID)
	local record = state.classes[classID]
	local selectedID = istable(record) and record.deathstreak or nil
	if selectedID == "none" then
		return { name = T("Not configured"), description = T("Cosmetic preview") }
	end

	local entry = getDeathstreakByID(selectedID)
	local fallbackName = getCosmeticData(classID).deathstreak
	if not entry then entry = getDeathstreakByName(fallbackName) end
	if not entry then
		return isstring(fallbackName) and { name = T(fallbackName), description = T("Cosmetic preview") }
			or { name = T("Not configured"), description = T("Cosmetic preview") }
	end

	return {
		id = entry.id,
		name = deathstreakText(entry, "namePhrase", "name"),
		description = deathstreakText(entry, "descriptionPhrase", "description"),
		unlock = deathstreakText(entry, "unlockPhrase", "unlock"),
		icon = entry.icon
	}
end

-- Option explanations live in the free space at the bottom left, right above where the pause menu shows its map art.
local EXPLANATION_LINE_HEIGHT = math.Round(40*ScrH()/1080)
local EXPLANATION_HEADING_HEIGHT = 38

local function fitExplanationText(text, font, maxWidth)
	surface.SetFont(font)
	if surface.GetTextSize(text) <= maxWidth then return text end
	for cut = #text - 1, 1, -1 do
		local nextByte = string.byte(text, cut + 1) or 0
		if nextByte < 0x80 or nextByte >= 0xC0 then
			local candidate = string.sub(text, 1, cut) .. "..."
			if surface.GetTextSize(candidate) <= maxWidth then return candidate end
		end
	end
	return "..."
end

local function wrapExplanation(text, font, maxWidth)
	surface.SetFont(font)
	local lines, current = {}, ""
	for word in string.gmatch(tostring(text or ""), "%S+") do
		local candidate = current == "" and word or (current .. " " .. word)
		if current ~= "" and surface.GetTextSize(candidate) > maxWidth then
			lines[#lines + 1] = current
			current = word
		else
			current = candidate
		end
	end
	if current ~= "" then lines[#lines + 1] = current end
	return lines
end

-- Wraps the text to the width of the map art, narrowed where menu labels would otherwise run into it.
local function layoutExplanation(panel, heading, lines)
	local screenW, screenH = panel:GetWide(), panel:GetTall()
	local baseX = math.floor(screenW * 0.075)
	local bottom = math.floor(screenH * 0.51) - 14
	local maxWidth = math.floor(screenW * 0.255)
	local headingHeight = heading ~= "" and EXPLANATION_HEADING_HEIGHT or 0

	local obstacles = {}
	local menu = panel.GW4XClassMenu
	if IsValid(menu) then
		surface.SetFont(ITEM_FONT)
		local _, menuY = menu:GetPos()
		for _, child in ipairs(menu:GetChildren()) do
			if child.GW4XRailLabel then
				local _, childY = child:GetPos()
				obstacles[#obstacles + 1] = {
					top = menuY + childY,
					bottom = menuY + childY + child:GetTall(),
					left = leftRailWidth - 18 - surface.GetTextSize(T(child.GW4XRailLabel))
				}
			end
		end
	end

	-- Start at the left edge of the map art; if a label gets in the way, narrow the block, and on narrow screens
	-- slide it left (down to 16px) rather than let it run into the label.
	local x, width = baseX, maxWidth
	local wrapped
	for _ = 1, 6 do
		wrapped = {}
		for _, line in ipairs(lines) do
			for _, part in ipairs(wrapExplanation(line, SMALL_FONT, width)) do wrapped[#wrapped + 1] = part end
		end
		local top = bottom - headingHeight - #wrapped * EXPLANATION_LINE_HEIGHT
		local rightLimit = baseX + maxWidth
		for _, obstacle in ipairs(obstacles) do
			if obstacle.bottom > top and obstacle.top < bottom then
				rightLimit = math.min(rightLimit, obstacle.left - 24)
			end
		end
		local newX = baseX
		if rightLimit - newX < 130 then newX = math.max(16, rightLimit - 130) end
		local available = math.max(130, rightLimit - newX)
		if newX == x and available >= width then break end
		x, width = newX, math.min(width, available)
	end
	return { x = x, bottom = bottom, headingHeight = headingHeight, lines = wrapped,
		heading = heading ~= "" and fitExplanationText(heading, HEADER_FONT, width) or "" }
end

local function isPickerOpen()
	return IsValid(weaponPickerOverlay) or IsValid(perkPickerOverlay) or IsValid(deathstreakPickerOverlay) or IsValid(equipmentPickerOverlay)
end

local function drawExplanation(panel)
	if isPickerOpen() then return end

	local paint = panel.CenterPaint or {}
	local heading = (paint.heading and paint.heading ~= "") and upper(T(paint.heading)) or ""
	local lines = {}
	for _, line in ipairs(istable(paint.lines) and paint.lines or {}) do lines[#lines + 1] = T(line) end
	if heading == "" and #lines == 0 then return end

	local key = heading .. "\n" .. table.concat(lines, "\n") .. "|" .. panel:GetWide() .. "x" .. panel:GetTall()
	local block = panel.GW4XExplanation
	if not block or block.key ~= key then
		block = layoutExplanation(panel, heading, lines)
		block.key = key
		panel.GW4XExplanation = block
	end

	local top = block.bottom - block.headingHeight - #block.lines * EXPLANATION_LINE_HEIGHT
	if block.heading ~= "" then
		draw.SimpleText(block.heading, HEADER_FONT, block.x, top + block.headingHeight * 0.5, WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	for index, line in ipairs(block.lines) do
		draw.SimpleText(line, SMALL_FONT, block.x, top + block.headingHeight + (index - 1) * EXPLANATION_LINE_HEIGHT,
			MUTED, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

local function drawSelector(width, height, railWidth)
 SCENE.DrawSelection("popup",0,4,width,height-8,false,railWidth)
end

local function clearChildren(parent)
	if not IsValid(parent) then return end
	for _, child in ipairs(parent:GetChildren()) do
		child:Remove()
	end
end

local function getWeaponIconPath(entry, classID)
	local icon = entry and entry.icon or ""
	if isstring(icon) and icon ~= "" then return icon end
	return getWeaponIcon({}, classID)
end

local function setWeaponIcon(image, entry, classID)
	if not IsValid(image) then return false end
	local path = getWeaponIconPath(entry, classID)
	if not isstring(path) or path == "" then
		image:SetVisible(false)
		return false
	end
	image:SetImage(path)
	image:SetKeepAspect(true)
	if GW4X.ClassPreview then image.Paint=function(_,w,h)GW4X.ClassPreview.DrawImage(path,0,0,w,h)end end
	image:SetVisible(true)
	return true
end

local function getClassEquipment(classID, slot)
 return LOADOUTS.GetClassEquipment(classID, state.classes[classID], slot)
end

local function refreshPreview()
 if not IsValid(previewCanvas) or not GW4X.ClassPreview or not MENU.GetClassDisplayData then return end
 clearChildren(previewCanvas)
 local draft = IsValid(weaponPickerOverlay) and weaponPickerOverlay.GW4XWeaponDraft
 local panel=GW4X.ClassPreview.Create(previewCanvas,MENU.GetClassDisplayData(activeClassID, draft))
 panel:Dock(TOP)
 panel:SetTall(math.floor(ScrH()*0.8))
end

local function setStatus(message, failed)
	statusText = isstring(message) and message or ""
	statusError = failed == true
end

local function sendEdit(action, classID, slot, value)
	if not isstring(classID) then return end
	net.Start(EDIT_NET)
	net.WriteUInt(action, 3)
	net.WriteString(classID)
	net.WriteString(isstring(slot) and slot or "")
	net.WriteString(isstring(value) and value or "")
	net.SendToServer()
end

local function updateCenterPaint()
	if not IsValid(frame) then return end
	frame.CenterPaint = {
		heading = centerHeading,
		lines = centerLines
	}
end

local function updateCenterInfo(title, lines)
	centerHeading = title
	centerLines = lines or {}
	updateCenterPaint()
end

local function createPickerList(parent, top, width, height)
	local list = vgui.Create("DScrollPanel", parent)
	list:SetPos(0, top)
	list:SetSize(width, height)
	list.Paint = nil
	local bar = list:GetVBar()
	bar:SetWide(math.max(3, 5 * ScrH() / 1080))
	bar.Paint = function() end
	bar.btnUp.Paint = function() end
	bar.btnDown.Paint = function() end
	bar.btnGrip.Paint = function(self, w, h)
		surface.SetDrawColor(235, 235, 230, self:IsHovered() and 170 or 95)
		surface.DrawRect(0, 0, w, h)
	end
	return list
end

local function addPickerAction(parent, label, callback, onHover, enabled, familyRow, isSelected, shortcut)
	local button = vgui.Create("DButton", parent)
	button:Dock(TOP)
	button:DockMargin(0, 0, 0, 0)
	button:SetTall(ScrH()/24)
	button:SetText("")
	button:SetEnabled(enabled ~= false)
	button:SetCursor("blank")
	button.OnCursorEntered = function()
		if not button:IsEnabled() then return end
		button.GW4XHoverStartedAt = SysTime()
		surface.PlaySound(HOVER_SOUND)
		if onHover then onHover() end
	end
	button.Paint = function(self, width, height)
		local selected = isSelected and isSelected()
		if selected == 1 then
			local s = ScrH()/1080
			local left, right, top, bottom = width*.22, width-4*s, 4*s, height-4*s
			draw.NoTexture()
			surface.SetDrawColor(160,127,57,105)
			surface.DrawRect(0, top, left-5*s, bottom-top)
			surface.DrawPoly({{x=left,y=top},{x=right-8*s,y=top},{x=right-26*s,y=bottom},{x=left,y=bottom}})
			surface.SetDrawColor(228,172,52,255)
			surface.DrawPoly({{x=right-4*s,y=top},{x=right+4*s,y=top},{x=right-14*s,y=bottom},{x=right-22*s,y=bottom}})
		elseif self:IsHovered() or selected == 2 then
			drawSelector(width,height,width)
		end
		local color = self:IsEnabled() and color_white or PICKER_DIMMED
		local name = T(label)
		local x = math.floor(ScrW() * .0797)
		if shortcut then
			local keyWidth = draw.SimpleText(shortcut, ITEM_FONT, x, height / 2, YELLOW, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			x = x + keyWidth + 8 * ScrH() / 1080
			name = "- " .. upper(name)
		end
		draw.SimpleText(familyRow and upper(name) or name, ITEM_FONT, x, height / 2, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	button.DoClick = function()
		if not button:IsEnabled() then return end
		surface.PlaySound(SELECT_SOUND)
		if callback then callback() end
	end
	return button
end

local function wrapPickerText(text, font, maxWidth)
	surface.SetFont(font)
	local lines = {}
	local line = ""
	for word in string.gmatch(tostring(text or ""), "%S+") do
		local candidate = line == "" and word or (line .. " " .. word)
		if line ~= "" and surface.GetTextSize(candidate) > maxWidth then
			lines[#lines + 1] = line
			line = word
		else
			line = candidate
		end
	end
	if line ~= "" then lines[#lines + 1] = line end
	return table.concat(lines, "\n")
end


local populateWeaponFamilies
local populateWeaponItems
local showWeaponDetails
local function setWeaponPickerInfo(title, lines)
	weaponPickerTitle = title or ""
	weaponPickerLines = lines or {}
end
local function actionTop(actionID)
 local _, railY = frame.GW4XClassMenu:GetPos()
 local _, rowY = classActionButtons[actionID]:GetPos()
 return railY+rowY
end

local function pickerHeader(width,height,label,parentLabel,grandparentLabel,firstLabel)
 local row=ScrH()/24
 local header=row*(firstLabel and 4 or grandparentLabel and 3 or parentLabel and 2 or 1)
 SCENE.DrawSubmenuBackground(0,header,width,height-header,nil,true)
 SCENE.DrawSubmenuHeader(0,0,leftRailWidth,header)
 local x=math.floor(width*.0797)
 if firstLabel then tightText(upper(T(firstLabel)),HEADER_FONT,x,row/2,PICKER_DIMMED,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER) end
 if grandparentLabel then tightText(upper(T(grandparentLabel)),HEADER_FONT,x,header-row*2.5,PICKER_DIMMED,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER) end
 if parentLabel then tightText(upper(T(parentLabel)),HEADER_FONT,x,header-row*1.5,PICKER_DIMMED,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER) end
 tightText(upper(T(label)),HEADER_FONT,x,header-row/2,color_white,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
end

local function layoutWeaponPicker(count)
 local scale=frame:GetTall()/1080
 local row=45*scale
 local camo=weaponPickerMode=="camo"
 local header=row*(camo and 4 or weaponPickerMode=="attachments" and 3 or activeWeaponFamily and 2 or 1)
  weaponPickerOverlay.GW4XHeaderHeight=header
 local height
 if weaponPickerMode == "families" then
  height = math.max(279, #WEAPON_FAMILY_ORDER[weaponPickerSlot] * 45 + 54) * scale
 elseif weaponPickerMode == "attachments" then
  height = math.Clamp((count or 0) * 45 + 18, 414, 594) * scale
 elseif camo then
  height = ((count or 0)*45+9)*scale
 else
  height = math.Clamp((count or 0) * 45 + 18, 348, 432) * scale
 end
 local listTop=header+9*scale
 weaponPickerOverlay:SetPos(0,math.min(weaponPickerOverlay.GW4XAnchorY,math.max(0,frame:GetTall()-header-height-72*scale)))
 weaponPickerOverlay:SetTall(header+height)
 for _,panel in ipairs({weaponFamilyList,weaponItemList}) do
  panel:SetPos(0,listTop);panel:SetTall(height-9*scale)
 end
 weaponInfoPanel:SetPos(weaponInfoPanel:GetX(),header)
 weaponInfoPanel:SetWide(frame:GetWide()*(camo and .31875 or .24))
 weaponInfoPanel:SetTall(height)
 weaponStatsPanel:SetPos(weaponStatsPanel:GetX(),header)
 weaponStatsPanel:SetTall(height)
end

local function showCamos(weaponClass, attachments, title, onBack)
 local classID, slot = activeClassID, weaponPickerSlot
 local record = state.classes[classID] or {}
 local savedCamo = record[slot] == weaponClass and record.camos and record.camos[slot] or ""
 local draft = {slot = slot, class = weaponClass, attachments = attachments, camo = savedCamo}

 weaponPickerMode = "camo"
 attachmentWeaponName = weaponByClass[weaponClass].name
 weaponPickerOverlay.GW4XCamoTitle = title
 weaponPickerOverlay.GW4XWeaponDraft = draft
 weaponPickerOverlay.GW4XBackFromCamo = onBack
 weaponPickerOverlay.Think = nil
 local camos = LOADOUTS.Camouflages
 layoutWeaponPicker(#camos)
 weaponIconImage:SetVisible(false)
 weaponStatsPanel:SetVisible(false)
 local parent=weaponItemList:GetCanvas()
 clearChildren(parent)
 weaponItemList:GetVBar():SetScroll(0)
 local function preview(camo)
  attachmentPreview = camo
  setWeaponPickerInfo(camo.name, {camo.description})
 end
 local function commit(camo)
  sendEdit(ACTION_SET_WEAPON_ATTACHMENTS, classID, slot,
   util.TableToJSON({class = weaponClass, attachments = attachments, camo = camo}))
  draft.camo = camo or savedCamo
  refreshPreview()
  showClassOverview()
 end
 weaponPickerOverlay.GW4XCommitWeapon = commit
 preview(LOADOUTS.GetCamouflage(savedCamo) or camos[1])
 for _,camo in ipairs(camos) do
  addPickerAction(parent,camo.name,function()
   commit(camo.id)
  end,function() preview(camo) end)
 end
 refreshPreview()
end

local function closeWeaponPicker()
	if IsValid(weaponPickerOverlay) then weaponPickerOverlay:Remove() end
	weaponPickerOverlay = nil
	weaponFamilyList = nil
	weaponItemList = nil
	weaponPickerMode = nil
	weaponPickerSlot = nil
	activeWeaponFamily = nil
	weaponIconImage = nil
	weaponInfoPanel = nil
	weaponStatsPanel = nil
	weaponPickerTitle = ""
	weaponPickerLines = {}
	attachmentPreview = nil
end

showWeaponDetails = function(classID)
	local entry = weaponByClass[classID]
	if not entry or not IsValid(frame) then return end
	setWeaponPickerInfo(entry.name, isstring(entry.description) and {entry.description} or {})
	if IsValid(weaponIconImage) then
		setWeaponIcon(weaponIconImage, entry, classID)
	end
	if IsValid(weaponInfoPanel) then weaponInfoPanel:SetVisible(true) end
	if IsValid(weaponStatsPanel) then weaponStatsPanel:SetVisible(true) end
 if IsValid(weaponStatsPanel) then
  local d=entry.definition or {}
  local bullet=istable(d.Bullet) and d.Bullet or {}
  local primary=istable(d.Primary) and d.Primary or {}
  local stand=istable(d.IWSpread) and d.IWSpread.Stand
  local spread=istable(stand) and tonumber(stand[1])
  local damage=bullet.Damage or primary.Damage or d.Damage or d.DamageMax
  if istable(damage)then damage=damage[1]end
  damage=tonumber(damage)
  local delay=tonumber(primary.Delay) or tonumber(d.Delay)
  local rpm=tonumber(primary.RPM) or tonumber(d.RPM) or delay and delay>0 and 60/delay
  local range=tonumber(bullet.DropOffStartRange)
  local moveSpeed=tonumber(d.MoveSpeedMultiplier) or tonumber(d.SpeedMult)
  weaponStatsPanel.GW4XStats={
   spread and math.Clamp(1-spread/10,0,1)or false,
   damage and math.Clamp(damage/100,0,1)or false,
   range and math.Clamp((range+(tonumber(bullet.EffectiveRange) or 0))/200,0,1)or false,
   rpm and math.Clamp(rpm/1200,0,1)or false,
   moveSpeed and math.Clamp(moveSpeed/1.25,0,1)or false
  }
 end
end

local function chooseAttachments(weaponClass, previousAttachments)
 local slot = weaponPickerSlot
 local classID = activeClassID
 local record = state.classes[classID] or {}
 local options = LOADOUTS.AttachmentOptions(weaponClass)
 if #options == 0 then
  showCamos(weaponClass, {}, "No Attachment", function() populateWeaponItems(activeWeaponFamily) end)
  return
 end
 table.sort(options, function(a, b)
  local first, second = ATTACHMENT_ORDER[a.art] or 99, ATTACHMENT_ORDER[b.art] or 99
  if first == second then return a.name < b.name end
  return first < second
 end)
 local pro = LOADOUTS.HasUnlockedPro(LocalPlayer(),"bling")
 local limit = LOADOUTS.AttachmentLimit(classID, record, slot, pro)
 local existing = record[slot] == weaponClass and record.attachments and record.attachments[slot]
 local selected = LOADOUTS.CleanAttachments(weaponClass, previousAttachments or existing, limit)
 local slots = {}
 for _, option in ipairs(options) do slots[option.id] = option.slot end

 weaponPickerMode = "attachments"
 attachmentWeaponName = weaponByClass[weaponClass].name
 layoutWeaponPicker(#options + (limit > 1 and 2 or 1))
 showWeaponDetails(weaponClass)
 weaponIconImage:SetVisible(false)
 local function previewOption(option)
  attachmentPreview = option and GW4X.ClassPreview.AttachmentMaterial(option.id, weaponClass)
  setWeaponPickerInfo(option and option.name or "No Attachment",
   {option and isstring(option.description) and option.description or (not option and "No attachment" or "")})
 end
 local function commit(attachmentName)
  showCamos(weaponClass, selected, limit > 1 and "Bling" or attachmentName or "No Attachment",
   function() chooseAttachments(weaponClass,selected) end)
 end
 previewOption()
 local parent = weaponItemList:GetCanvas()
 clearChildren(parent)
 weaponItemList:GetVBar():SetScroll(0)
 if limit > 1 then
  addPickerAction(parent, "Done", commit, function()
   attachmentPreview=nil
   setWeaponPickerInfo("Done",{"Open camouflage selection menu."})
  end)
 else
  addPickerAction(parent, "No Attachment", function()
   table.Empty(selected)
   commit()
  end, function() previewOption() end)
 end
 for _, option in ipairs(options) do
  local id, name, attachmentSlot = option.id, option.name, option.slot
  addPickerAction(parent, name, function()
   if limit == 1 then selected = {id} commit(name) return end
   local index = table.KeyFromValue(selected, id)
   if index then
    table.remove(selected, index)
   else
    for i, current in ipairs(selected) do
     if slots[current] == attachmentSlot then index = i break end
    end
    if index or #selected < limit then selected[index or #selected + 1] = id end
    if #selected == limit then commit() end
   end
  end, function() previewOption(option) end, true, false, function() return table.KeyFromValue(selected, id) end)
 end
 if limit > 1 then
  local function clear()
   table.Empty(selected)
   previewOption()
  end
  addPickerAction(parent,"Clear Attachments",clear,nil,true,false,nil,"F1")
  local held=input.IsKeyDown(KEY_F1)
  weaponPickerOverlay.Think=function()
   if weaponPickerMode~="attachments" then return end
   local pressed=input.IsKeyDown(KEY_F1)
   if pressed and not held then clear();surface.PlaySound(SELECT_SOUND) end
   held=pressed
  end
 end
end

populateWeaponItems = function(family)
	if not IsValid(weaponPickerOverlay) or not IsValid(weaponItemList) then return end
	activeWeaponFamily = family
	weaponPickerMode = "weapons"
	weaponPickerOverlay.Think=nil
	weaponPickerOverlay.GW4XWeaponDraft=nil
	weaponPickerOverlay.GW4XCommitWeapon=nil
	weaponPickerOverlay.GW4XBackFromCamo=nil
	attachmentPreview = nil
	local familyLabel = WEAPON_FAMILY_LABELS[family] or "Weapons"
	setWeaponPickerInfo(familyLabel)
	local parent = weaponItemList:GetCanvas()
	clearChildren(parent)
	weaponFamilyList:SetVisible(false)
	weaponItemList:SetVisible(true)
	weaponInfoPanel:SetVisible(true)
	weaponStatsPanel:SetVisible(false)
	weaponIconImage:SetVisible(false)
	local slot = weaponPickerSlot
	local current = state.classes[activeClassID] or {}
	local otherSlot = slot == "primary" and "secondary" or "primary"

	local count = 0
	for _, entry in ipairs(weaponCatalog) do
		if entry.family == family and LOADOUTS.IsWeaponFamilyAllowedForSlot(entry.family, slot) then
			local weaponEntry = entry
			local alreadyUsed = current[otherSlot] == weaponEntry.class
			local label = upper(weaponEntry.name)
			if alreadyUsed then label = label .. "  ·  " .. T("Already in other slot") end
			addPickerAction(parent, label, function()
				if alreadyUsed then return end
				chooseAttachments(weaponEntry.class)
			end, function()
				showWeaponDetails(weaponEntry.class)
			end, not alreadyUsed)
			count = count + 1
		end
	end

	layoutWeaponPicker(count)
	if count == 0 then
		local empty = vgui.Create("DPanel", parent)
		empty:Dock(TOP)
		empty:DockMargin(16, 8, 10, 0)
		empty:SetTall(54)
		empty.Paint = function()
			draw.SimpleText(T("No compatible weapons are available."), SMALL_FONT, 0, 0,
				MUTED, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end
	end
	if count > 0 then
		local defaultClass
		if isstring(current[slot]) and weaponByClass[current[slot]]
			and weaponByClass[current[slot]].family == family then
			defaultClass = current[slot]
		end
		for _, entry in ipairs(weaponCatalog) do
			if entry.family == family and LOADOUTS.IsWeaponFamilyAllowedForSlot(entry.family, slot) then
				defaultClass = defaultClass or entry.class
			end
		end
		if defaultClass then showWeaponDetails(defaultClass) end
	end
end

populateWeaponFamilies = function()
	if not IsValid(weaponPickerOverlay) or not IsValid(weaponFamilyList) then return end
	activeWeaponFamily = nil
	weaponPickerMode = "families"
	layoutWeaponPicker()
	local families = WEAPON_FAMILY_ORDER[weaponPickerSlot] or {}
	weaponPickerTitle = WEAPON_FAMILY_LABELS[families[1]] or ""
	weaponPickerLines = {}
	local parent = weaponFamilyList:GetCanvas()
	clearChildren(parent)
	weaponFamilyList:SetVisible(true)
	weaponItemList:SetVisible(false)
	weaponIconImage:SetVisible(false)
	weaponStatsPanel:SetVisible(false)
	for _, family in ipairs(families) do
		local selectedFamily = family
		local label = WEAPON_FAMILY_LABELS[selectedFamily] or "Weapons"
		addPickerAction(parent, label, function()
			populateWeaponItems(selectedFamily)
		end, function()
			weaponPickerTitle = label
			weaponPickerLines = {}
		end, true, true)
	end
end

local function showWeaponPicker(slot)
	if not isCustomClass(activeClassID) then return end
	if IsValid(weaponPickerOverlay) then weaponPickerOverlay:Remove() end
	activeSection = slot
	weaponPickerSlot = slot
	weaponPickerMode = "families"
	local screenW, screenH = frame:GetWide(), frame:GetTall()
	local overlayHeight = math.floor(screenH * 0.383)
	local overlayY = actionTop(slot)
	local listWidth = leftRailWidth
	local infoX = math.floor(screenW * 0.4375)
	local infoWidth = math.floor(screenW * 0.24)
	local statsX = math.floor(screenW * 0.775)
	local statsWidth = math.floor(screenW * 0.140625)

	weaponPickerOverlay = vgui.Create("DPanel", frame)
 frame.GW4XClassMenu:SetAlpha(PICKER_OVERVIEW_ALPHA);classPreviewPanel:SetAlpha(PICKER_OVERVIEW_ALPHA)
	weaponPickerOverlay:SetPos(0, overlayY)
	weaponPickerOverlay.GW4XAnchorY=overlayY
	weaponPickerOverlay:SetSize(screenW, overlayHeight)
	weaponPickerOverlay:SetZPos(100)
	weaponPickerOverlay.Paint = function(self, width, height)
		local slotLabel = slot == "primary" and "Primary" or "Secondary"
		local familyLabel = activeWeaponFamily and WEAPON_FAMILY_LABELS[activeWeaponFamily]
		if weaponPickerMode == "camo" then
			pickerHeader(width,height,self.GW4XCamoTitle,attachmentWeaponName,familyLabel,slotLabel)
		elseif weaponPickerMode == "attachments" then
			pickerHeader(width,height,attachmentWeaponName,familyLabel,slotLabel)
		else
			pickerHeader(width,height,familyLabel or slotLabel,familyLabel and slotLabel)
		end
	end

	weaponFamilyList = createPickerList(weaponPickerOverlay, 0, listWidth, overlayHeight)
	weaponItemList = createPickerList(weaponPickerOverlay, 0, listWidth, overlayHeight)
	weaponItemList:SetVisible(false)

	weaponInfoPanel = vgui.Create("DPanel", weaponPickerOverlay)
	weaponInfoPanel:SetPos(infoX, 0)
	weaponInfoPanel:SetSize(infoWidth, overlayHeight)
	local s = screenH / 1080
	local wrappedLines, lastLines, lastLanguage, lastWidth = {}, nil, nil, nil
	local languageCVar = GetConVar("gmod_language")
	weaponInfoPanel.Paint = function(self, width)
		if weaponPickerTitle ~= "" then
			if weaponPickerMode == "camo" then SCENE.DrawRightFade(0, 0, width, 54*s, 234, 234, 239, 120) end
			tightText(upper(T(weaponPickerTitle)), HEADER_FONT, 0, 23*s, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		if weaponPickerMode == "camo" then
			local y, h = 54*s, 225*s
			SCENE.DrawRightFade(0, y, width, h, 20, 20, 20, 105)
			GW4X.ClassPreview.DrawCamo(attachmentPreview, 0, y, width, h, 235, true)
		elseif weaponPickerMode == "attachments" and type(attachmentPreview) == "IMaterial" then
			SCENE.DrawImage(attachmentPreview, 8*s, 51*s, width*.86, 150*s)
		end
		local locale = languageCVar:GetString()
		if lastLines ~= weaponPickerLines or lastLanguage ~= locale or lastWidth ~= width then
			lastLines, lastLanguage, lastWidth = weaponPickerLines, locale, width
			for i, line in ipairs(weaponPickerLines) do wrappedLines[i] = T(line) end
			for i = #wrappedLines, #weaponPickerLines + 1, -1 do wrappedLines[i] = nil end
			self.GW4XWrappedText = wrapPickerText(table.concat(wrappedLines, " "), SMALL_FONT, width)
		end
		local textTop = weaponPickerMode == "camo" and 286 or 244
		draw.DrawText(self.GW4XWrappedText, SMALL_FONT, 0, textTop*s, MUTED, TEXT_ALIGN_LEFT)
	end
	weaponIconImage = vgui.Create("DImage", weaponInfoPanel)

	weaponIconImage:SetPos(0,40*screenH/1080)
	weaponIconImage:SetSize(infoWidth*.9,196*s)
	weaponIconImage:SetMouseInputEnabled(false)
	weaponIconImage:SetVisible(false)

	weaponStatsPanel = vgui.Create("DPanel", weaponPickerOverlay)
	weaponStatsPanel:SetPos(statsX, 64)
	weaponStatsPanel:SetSize(statsWidth, overlayHeight - 90)
	weaponStatsPanel:SetVisible(false)
	local labels = {"Accuracy", "Damage", "Range", "Fire Rate", "Mobility"}
	weaponStatsPanel.Paint = function(self, width)
		for index, label in ipairs(labels) do
			local y = (49 + (index - 1) * 59)*s
			draw.SimpleText(T(label), SMALL_FONT, width, y - 6*s, MUTED, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
			surface.SetDrawColor(0, 0, 0, 232)
			surface.DrawRect(0, y, width, 8*s)
			local amount = self.GW4XStats and self.GW4XStats[index]
			if amount and amount > 0 then
				local fill = width*amount
				surface.SetDrawColor(229, 232, 222, 255)
				surface.DrawRect(0, y, fill, 5*s)
				SCENE.DrawRightFade(0, y, fill, 5*s, 162, 228, 154, 235)
			end
		end
	end

	populateWeaponFamilies()
end

local function showCosmeticSection(sectionID, label)
	activeSection = sectionID
	local definition = getCosmeticData(activeClassID)
	local value
	if sectionID == "equipment" then
		value = definition.equipment or definition.lethal or "Not configured"
	elseif sectionID == "special_grenade" then
		value = definition.specialGrenade or definition.tactical or "Not configured"
	elseif sectionID == "deathstreak" then
		value = definition.deathstreak or "Not configured"
	elseif string.match(sectionID, "^perk%d$") then
		local index = tonumber(string.sub(sectionID, 5))
		local perk = definition.perks and definition.perks[index]
		value = istable(perk) and (tostring(perk.name or "Perk") .. " — " .. (perk.effect or "")) or "Not configured"
	end

	updateCenterInfo(label, {
		T("This slot is display-only for now."),
		T("Current preview") .. ": " .. T(value or "Not configured"),
		T("Its gameplay effect will be connected with the equipment and perk systems later.")
	})
end

local function closePerkPicker()
	if IsValid(perkPickerOverlay) then perkPickerOverlay:Remove() end
	perkPickerOverlay = nil
	perkPickerList = nil
	perkPickerSlot = nil
	perkPickerEntry = nil
end

local function closeDeathstreakPicker()
	if IsValid(deathstreakPickerOverlay) then deathstreakPickerOverlay:Remove() end
	deathstreakPickerOverlay = nil
	deathstreakPickerList = nil
	deathstreakPickerEntry = nil
end


local perkArrow = Material("gw4x/pausemenu/mw2/mapselect_arrow.png", "smooth")
local function drawPerkChevrons(x,y,size)
 surface.SetMaterial(perkArrow)
 for index=0,2 do
  surface.SetDrawColor(255,255,255,28+index*30)
  -- The artwork is offset upward in the source texture before rotation.
  surface.DrawTexturedRectRotated(x+size*((index-1)*.49+11/64),y,size,size,90)
 end
end

local function perkMaterial(path)
 if not isstring(path) or path=="" then return nil end
 if perkMaterialCache[path]==nil then
  local material=Material(path,"noclamp smooth")
  perkMaterialCache[path]=not material:IsError() and material
 end
 return perkMaterialCache[path] or nil
end

local function perkPhrase(key, fallback, ...)
 local value=language.GetPhrase(key)
 local args={...}
 return ((value==key and fallback or value):gsub("&&(%d)",function(i) return tostring(args[tonumber(i)]) end))
end

local function showPerkPicker(slotID)
	if not isCustomClass(activeClassID) then return end
	local slotData = getPerkSlot(slotID)
	if not slotData then return end
	if IsValid(weaponPickerOverlay) then closeWeaponPicker() end
	closePerkPicker()
	activeSection = slotID
	perkPickerSlot = slotID

	local screenW, screenH = frame:GetWide(), frame:GetTall()
	local s = screenH/1080
	local overlayHeight = 414*s
	local overlayY = actionTop(slotID)
 local baseTitleX,proTitleX=screenW*.383,screenW*.621
 local columnGap=proTitleX-baseTitleX
 local iconSize=math.min(144*s,columnGap*.37)
 local iconY=90*s
 local baseIconX,proIconX=baseTitleX-9*s,proTitleX+3*s
 local columnWidth=columnGap-30*s

	local classRecord = state.classes[activeClassID] or {}
	local chosen = istable(classRecord.perks) and classRecord.perks[slotID] or nil
	for _, entry in ipairs(slotData.perks or {}) do
		if entry.id == chosen then perkPickerEntry = entry break end
	end
	perkPickerEntry = perkPickerEntry or (slotData.perks and slotData.perks[1])

	perkPickerOverlay = vgui.Create("DPanel", frame)
 frame.GW4XClassMenu:SetAlpha(PICKER_OVERVIEW_ALPHA);classPreviewPanel:SetAlpha(PICKER_OVERVIEW_ALPHA)
	perkPickerOverlay:SetPos(0, overlayY)
	perkPickerOverlay:SetSize(screenW, overlayHeight)
	perkPickerOverlay:SetZPos(150)
 local lockedIcon=perkMaterial("gw4x_loadout/perks/specialty_locked.png")
 local details
 local function closeDetails()
  if not IsValid(details) then return false end
  details:Remove()
  details=nil
  return true
 end
 local function toggleDetails()
  if closeDetails() then return end
  local entry=perkPickerEntry
  if not entry or LOADOUTS.LockedPerkRank(LocalPlayer(),entry.id) or LOADOUTS.HasUnlockedPro(LocalPlayer(),entry.id) then return end
  local challenge=LOADOUTS.ProChallenges[entry.id]
  if not challenge then return end
  details=vgui.Create("DPanel",frame)
  details:SetSize(screenW,screenH)
  details:SetZPos(990)
  details:SetCursor("blank")
  details.Paint=function(_,w,h)
   local cx=w*.5
   surface.SetDrawColor(0,0,0,172)
   surface.DrawRect(0,0,w,h)
   SCENE.DrawSummaryBackground(0,405*s,w,270*s,45*s,0)
   local title=perkText(entry,"namePhrase","name").." "..T("Pro")..": IV"
   draw.SimpleText(title,HEADER_FONT,cx,427.5*s,WHITE,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
   local font=GW4X.Callsign.Font(34*s)
   local objective=GW4X.Text("MW2_CHALLENGE_"..challenge[2],challenge[1])
   draw.DrawText(wrapPickerText(objective,font,w*.8),font,cx,453*s,SUBTLE,TEXT_ALIGN_CENTER)
   local progress=math.floor(LOADOUTS.ProProgress(LocalPlayer(),entry.id))
   local count=perkPhrase("gw4x.perk.progress","Progress: &&1/&&2",progress,challenge[1])
   local reward=perkPhrase("gw4x.perk.reward","Reward XP: &&1",LOADOUTS.ProRewardXP)
   draw.SimpleText(count,font,cx,562.5*s,SUBTLE,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
   draw.SimpleText(reward,font,cx,607.5*s,SUBTLE,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
  end
 end
 perkPickerOverlay.OnRemove=closeDetails
 perkPickerOverlay.GW4XCloseDetails=closeDetails
 local f2Held=input.IsKeyDown(KEY_F2)
 perkPickerOverlay.Think=function()
  local pressed=input.IsKeyDown(KEY_F2)
  if pressed and not f2Held then toggleDetails() end
  f2Held=pressed
 end
	perkPickerOverlay.Paint = function(self, width, height)
		pickerHeader(width,height,"PERK "..string.sub(slotID,-1))

		local entry = perkPickerEntry
		if not istable(entry) then return end
		local baseName = perkText(entry, "namePhrase", "name")
		local baseDescription = perkText(entry, "descriptionPhrase", "description")
		local proDescription = perkText(entry, "proDescriptionPhrase", "proDescription")
  local proName=baseName.." "..T("Pro")
  local callsign=GW4X.Callsign
  local unlocked=LOADOUTS.HasUnlockedPro(LocalPlayer(),entry.id)
  local level,rank=LOADOUTS.LockedPerkRank(LocalPlayer(),entry.id)
  local challenge=LOADOUTS.ProChallenges[entry.id]
  if level then
   local rankName=language.GetPhrase(CoDHUD.mw2.LevelData.nameprefix..rank[4])
   baseDescription=perkPhrase("gw4x.perk.unlockrank","Unlocked at &&1 (Lv&&2).",rankName,level)
  end

  local proWidth=width-proTitleX-60*s
  local baseFont=callsign.FitFont(baseName,36*s,columnWidth,"clean")
  local proFont=callsign.FitFont(proName,36*s,proWidth,"clean")
  draw.SimpleText(baseName,baseFont,baseTitleX,68*s,level and SUBTLE or WHITE,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  draw.SimpleText(proName,proFont,proTitleX,68*s,unlocked and WHITE or SUBTLE,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  drawPerkChevrons(baseTitleX+columnGap*.64,iconY+iconSize*.5,math.min(73*s,columnGap*.22))

  SCENE.DrawImage(perkMaterial(entry.icon),baseIconX,iconY,iconSize,iconSize,255,level and 178 or 255)
  SCENE.DrawImage(perkMaterial(entry.proIcon),proIconX,iconY,iconSize,iconSize,255,unlocked and 255 or 139)
  if not unlocked then SCENE.DrawImage(lockedIcon,proIconX+iconSize*.29-40*s,iconY,80*s,40*s) end

  local descriptionY=iconY+iconSize+4*s
  local descriptionFont=callsign.Font(34*s)
  local baseLines=wrapPickerText(baseDescription,descriptionFont,columnWidth)
  local proLines=wrapPickerText(unlocked and "+"..proDescription or T("Unlocked by challenge."),descriptionFont,proWidth)
  draw.DrawText(baseLines,descriptionFont,baseTitleX,descriptionY,WHITE)
  local proTextX=proTitleX+10*s
  draw.DrawText(proLines,descriptionFont,proTextX,descriptionY,unlocked and WHITE or SUBTLE)
  if challenge and not level and not unlocked then
   local _,lines=proLines:gsub("\n","")
   local hintY=descriptionY+(lines+1)*40*s
   local keyWidth=draw.SimpleText("F2",descriptionFont,proTextX,hintY,YELLOW)
   draw.SimpleText("- "..T("Challenge Details"),descriptionFont,proTextX+keyWidth,hintY,WHITE)
  end
	end

	perkPickerList = createPickerList(perkPickerOverlay, 54*s, leftRailWidth, overlayHeight - 54*s)

	local listCanvas = perkPickerList:GetCanvas()
	for _, entry in ipairs(slotData.perks or {}) do
		local perkEntry = entry
		local button = vgui.Create("DButton", listCanvas)
		button:Dock(TOP)
		button:DockMargin(0, 0, 0, 0)
		button:SetTall(45*s)
		button:SetText("")
		button:SetCursor("blank")
		button.OnCursorEntered = function(self)
			self.GW4XHoverStartedAt = SysTime()
			perkPickerEntry = perkEntry
			if GW4X.Barracks then GW4X.Barracks.SeeNew("pro",perkEntry.id) end
			surface.PlaySound(HOVER_SOUND)
		end
		button.OnCursorExited = function(self)
			self.GW4XHoverStartedAt = nil
		end
		button.Paint = function(self, width, height)
			local locked=LOADOUTS.LockedPerkRank(LocalPlayer(),perkEntry.id)
			if self:IsHovered() and not IsValid(details) then drawSelector(width,height,width) end
			draw.SimpleText(perkText(perkEntry,"namePhrase","name")..(LOADOUTS.HasUnlockedPro(LocalPlayer(),perkEntry.id) and " "..T("Pro") or ""), ITEM_FONT,
				math.floor(ScrW()*0.0797), height / 2, locked and PICKER_DIMMED or color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			if locked then
				SCENE.DrawImage(lockedIcon,width*.877-40*s,(height-40*s)/2,80*s,40*s)
			elseif GW4X.Barracks and GW4X.Barracks.HasNew("pro",perkEntry.id) then
				GW4X.Barracks.DrawNew(width-88*s,(height-40*s)/2,s)
			end
		end
		button.DoClick = function()
			if LOADOUTS.LockedPerkRank(LocalPlayer(),perkEntry.id) then return end
			local record = state.classes[activeClassID] or {}
			record.perks = istable(record.perks) and record.perks or {}
			local value = record.perks[slotID] == perkEntry.id and "none" or perkEntry.id
			record.perks[slotID] = value
			state.classes[activeClassID] = record
			setStatus(T("Saving perk selection..."))
			refreshPreview()
			sendEdit(ACTION_SET_PERK, activeClassID, slotID, value)
			surface.PlaySound(SELECT_SOUND)
			closePerkPicker()
			showClassOverview()
		end
	end
end

local function showDeathstreakPicker()
	if not isCustomClass(activeClassID) then return end
	local roster = LOADOUTS.DeathstreakRoster or {}
	if #roster == 0 then return end
	if IsValid(weaponPickerOverlay) then closeWeaponPicker() end
	if IsValid(perkPickerOverlay) then closePerkPicker() end
	closeDeathstreakPicker()
	activeSection = "deathstreak"

	local screenW, screenH = frame:GetWide(), frame:GetTall()
	local s = screenH/1080
	local overlayHeight = 414*s
	local overlayY = actionTop("deathstreak")
	local iconCenterX = math.floor(screenW * 0.47)
	local detailX = math.floor(screenW * 0.44)
	local iconSize = 130*s
	local iconY = 91*s

	local current = getClassDeathstreakDisplay(activeClassID)
	deathstreakPickerEntry = getDeathstreakByID(current.id) or roster[1]

	deathstreakPickerOverlay = vgui.Create("DPanel", frame)
 frame.GW4XClassMenu:SetAlpha(PICKER_OVERVIEW_ALPHA);classPreviewPanel:SetAlpha(PICKER_OVERVIEW_ALPHA)
	deathstreakPickerOverlay:SetPos(0, overlayY)
	deathstreakPickerOverlay:SetSize(screenW, overlayHeight)
	deathstreakPickerOverlay:SetZPos(150)
	deathstreakPickerOverlay.Paint = function(self, width, height)
		pickerHeader(width,height,"DEATH STREAK")

		local entry = deathstreakPickerEntry
		if not istable(entry) then return end
		local name = deathstreakText(entry, "namePhrase", "name")
		local description = deathstreakText(entry, "descriptionPhrase", "description")
		local unlock = deathstreakText(entry, "unlockPhrase", "unlock")
		draw.SimpleText(name, HEADER_FONT, detailX, 68*s, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		local icon = perkMaterial(entry.icon)
		if icon then
			surface.SetMaterial(icon)
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(iconCenterX - iconSize / 2, iconY, iconSize, iconSize)
		end

		local textY = 238*s
		draw.DrawText(wrapPickerText(description, SMALL_FONT, math.floor(width * 0.34)), SMALL_FONT,
			detailX, textY, SUBTLE, TEXT_ALIGN_LEFT)
		draw.SimpleText("(" .. unlock .. ")", SMALL_FONT, detailX, textY + 39*s,
			MUTED, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	deathstreakPickerList = createPickerList(deathstreakPickerOverlay, 54*s, leftRailWidth, overlayHeight - 54*s)

	local listCanvas = deathstreakPickerList:GetCanvas()
	for _, entry in ipairs(roster) do
		local deathstreak = entry
		local button = vgui.Create("DButton", listCanvas)
		button:Dock(TOP)
		button:DockMargin(0, 0, 0, 0)
		button:SetTall(45*s)
		button:SetText("")
		button:SetCursor("blank")
		button.OnCursorEntered = function()
			deathstreakPickerEntry = deathstreak
			surface.PlaySound(HOVER_SOUND)
		end
		button.Paint = function(self, width, height)
			if self:IsHovered() then drawSelector(width,height,width)end
			draw.SimpleText(deathstreakText(deathstreak, "namePhrase", "name"), ITEM_FONT,
				math.floor(ScrW()*0.0797), height / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		button.DoClick = function()
			local record = state.classes[activeClassID] or {}
			record.deathstreak = deathstreak.id
			state.classes[activeClassID] = record
			setStatus(T("Saving death streak..."))
			refreshPreview()
			sendEdit(ACTION_SET_DEATHSTREAK, activeClassID, "deathstreak", deathstreak.id)
			surface.PlaySound(SELECT_SOUND)
			closeDeathstreakPicker()
			showClassOverview()
		end
	end
end

local function closeEquipmentPicker()
 if IsValid(equipmentPickerOverlay) then equipmentPickerOverlay:Remove() end
 equipmentPickerOverlay, equipmentPickerSlot, equipmentPickerEntry = nil, nil, nil
end

local function showEquipmentPicker(slot)
 if not isCustomClass(activeClassID) or not IsValid(frame) then return end
 closeEquipmentPicker()
 equipmentPickerSlot = slot
 local actionID = slot == "equipment" and "equipment" or "special_grenade"
 activeSection = actionID
 local roster = {{id = "", name = "None", description = ""}}
 table.Add(roster, slot == "equipment" and LOADOUTS.EquipmentRoster or LOADOUTS.TacticalRoster)
 local current = getClassEquipment(activeClassID, slot)
 equipmentPickerEntry = current or roster[1]
 local screenW, screenH = frame:GetWide(), frame:GetTall()
 local s = screenH/1080
 local rowHeight = 45*s
	local overlayHeight = (slot == "equipment" and 459 or 324)*s
 local overlayY = actionTop(actionID)
 equipmentPickerOverlay = vgui.Create("DPanel", frame)
 frame.GW4XClassMenu:SetAlpha(PICKER_OVERVIEW_ALPHA);classPreviewPanel:SetAlpha(PICKER_OVERVIEW_ALPHA)
 equipmentPickerOverlay:SetPos(0, overlayY)
 equipmentPickerOverlay:SetSize(screenW, overlayHeight)
 equipmentPickerOverlay:SetZPos(150)
 equipmentPickerOverlay.Paint = function(self, width, height)
  pickerHeader(width,height,slot=="equipment" and "EQUIPMENT" or "SPECIAL GRENADE")
  local entry = equipmentPickerEntry
  if not entry then return end
  local detailX = math.floor(width * 0.44)
  draw.SimpleText(T(entry.name), HEADER_FONT, detailX, 68*s, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
  local size = 136*s
  local icon = perkMaterial(entry.icon)
  if icon then
   local iconX = slot == "tactical" and width*.55-size/2 or detailX
   SCENE.DrawImage(icon,iconX,86*s,size,size)
  end
  draw.DrawText(wrapPickerText(T(entry.description), SMALL_FONT, math.floor(width * 0.43)), SMALL_FONT,
   detailX, 238*s, SUBTLE, TEXT_ALIGN_LEFT)
 end
  local list = createPickerList(equipmentPickerOverlay, 54*s, leftRailWidth, overlayHeight - 54*s)
  local canvas = list:GetCanvas()
 for _, value in ipairs(roster) do
  local entry = value
   local button = vgui.Create("DButton", canvas)
  button:Dock(TOP)
  button:SetTall(rowHeight)
  button:SetText("")
  button:SetCursor("blank")
  button.OnCursorEntered = function()
   equipmentPickerEntry = entry
   surface.PlaySound(HOVER_SOUND)
  end
  button.Paint = function(self, width, height)
   if self:IsHovered() then drawSelector(width,height,width)end
   draw.SimpleText(T(entry.name), ITEM_FONT, math.floor(screenW*0.0797), height / 2,
    color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
  end
  button.DoClick = function()
   setStatus(T("Saving equipment selection..."))
   sendEdit(ACTION_SET_EQUIPMENT, activeClassID, slot, entry.id)
   surface.PlaySound(SELECT_SOUND)
   closeEquipmentPicker()
   showClassOverview()
  end
 end
end

local function showRenameDialog()
 if not isCustomClass(activeClassID)then return end
 frame:SetKeyboardInputEnabled(true)
 renameDialog=SCENE.Dialog(frame,"Rename Class","",{{"OK",function(name)
  local record=state.classes[activeClassID] or {};record.name=name;state.classes[activeClassID]=record
  refreshPreview();sendEdit(ACTION_RENAME,activeClassID,"",name)
 end},{"Cancel"}},{value=getClassName(activeClassID),onclose=function()renameDialog=nil;if IsValid(frame)then frame:SetKeyboardInputEnabled(false)end end})
end

local function showResetDialog()
 if not IsValid(frame)then return end
 local w,h=frame:GetWide(),frame:GetTall();local s=h/1080
 local top=actionTop("reset")
 resetConfirmOverlay=vgui.Create("DPanel",frame);resetConfirmOverlay:SetPos(0,top);resetConfirmOverlay:SetSize(w,270*s);resetConfirmOverlay:SetZPos(150)
 resetConfirmOverlay.Paint=function(_,width,height)
  SCENE.DrawSubmenuBackground(0,0,width,height)
  draw.SimpleText(T("RESET CLASS"),HEADER_FONT,leftRailWidth-6*s,22.5*s,WHITE,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
 end
 for i,preset in ipairs({{"Default Assault","grenadier"},{"Default Spec Ops","first_recon"},{"Default Heavy Gunner","overwatch"},{"Default Sniper","scout_sniper"},{"Default Shield","riot_control"}})do
  local b=vgui.Create("DButton",resetConfirmOverlay);b:SetPos(0,i*45*s);b:SetSize(leftRailWidth+72*s,45*s);b:SetText("");b:SetCursor("blank")
  b.Paint=function(self,bw,bh)if self:IsHovered()then drawSelector(bw,bh,leftRailWidth)end;draw.SimpleText(T(preset[1]),ITEM_FONT,leftRailWidth-6*s,bh/2,WHITE,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)end
  b.DoClick=function()
   resetConfirmOverlay:Remove()
   resetConfirmOverlay=SCENE.Dialog(frame,"RESET CLASS","This will override your current settings\nfor this class. Would you like to proceed?",{{"Yes",function()
    state.classes[activeClassID]=nil;refreshPreview();sendEdit(ACTION_RESET,activeClassID,"",preset[2])
   end},{"No"}},{onclose=function()resetConfirmOverlay=nil end})
  end
 end
end

local function addClassAction(parent, item, y, rightEdge, railWidth)
	local button = vgui.Create("DButton", parent)
	classActionButtons[item.id] = button
	button.GW4XRailLabel = item.label
	button:SetPos(0, y)
	button:SetSize(rightEdge, 45*ScrH()/1080)
	button:SetText("")
	button:SetEnabled(item.enabled ~= false)
	button:SetCursor("blank")
	button.OnCursorEntered = function(self)
		if not self:IsEnabled() then return end
		self.GW4XHoverStartedAt = SysTime()
		surface.PlaySound(HOVER_SOUND)
	end
	button.OnCursorExited = function(self)
		self.GW4XHoverStartedAt = nil
	end
	button.Paint = function(self, width, height)
		local selected = activeSection == item.id
		if selected and isPickerOpen() then return end
		if IsValid(weaponPickerOverlay) then
			local top = parent:GetY()+self:GetY()
			local headerTop = weaponPickerOverlay:GetY()
			if top+height>headerTop and top<headerTop+weaponPickerOverlay.GW4XHeaderHeight then return end
		end
		if not isPickerOpen() and not IsValid(resetConfirmOverlay) and not IsValid(renameDialog)
			and (self:IsHovered() or selected) then drawSelector(width, height, railWidth) end

		local color = self:IsEnabled() and WHITE or Color(148, 151, 149, 160)
		if self:IsHovered() and self:IsEnabled() then
			local elapsed = math.max(0, SysTime() - (self.GW4XHoverStartedAt or SysTime()))
			local dim = (1 - math.cos(elapsed * math.pi * 2 / HOVER_PULSE_SECONDS)) * 0.5
			self.GW4XTextColor = self.GW4XTextColor or Color(242, 244, 241)
			self.GW4XTextColor.r = math.floor(242 - 96 * dim)
			self.GW4XTextColor.g = math.floor(244 - 96 * dim)
			self.GW4XTextColor.b = math.floor(241 - 96 * dim)
			color = self.GW4XTextColor
		end
		draw.SimpleText(T(item.label), ITEM_FONT, railWidth - 6*ScrH()/1080, height / 2, color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
	button.DoClick = function()
		if not button:IsEnabled() then return end
		showClassOverview()
		activeSection = item.id
		setStatus("")
		if item.id == "primary" or item.id == "secondary" then
			showWeaponPicker(item.id)
		elseif item.id == "equipment" or item.id == "special_grenade" then
			showEquipmentPicker(item.id == "equipment" and "equipment" or "tactical")
		elseif string.match(item.id, "^perk[123]$") then
			showPerkPicker(item.id)
		elseif item.id == "deathstreak" then
			showDeathstreakPicker()
		elseif item.id == "rename" then
			showRenameDialog()
		elseif item.id == "reset" then
			showResetDialog()
		else
			showCosmeticSection(item.id, item.label)
		end
		surface.PlaySound(SELECT_SOUND)
	end
	return button
end

local function populateLeftMenu()
	local parent = frame and frame.GW4XClassMenu
	if not IsValid(parent) then return end
	clearChildren(parent)
	classActionButtons = {}

	local items = {
		{ id = "primary", label = "PRIMARY" },
		{ id = "secondary", label = "SECONDARY" },
		{ id = "equipment", label = "EQUIPMENT", dividerBefore = true },
		{ id = "special_grenade", label = "SPECIAL GRENADE" },
		{ id = "perk1", label = "PERK 1", dividerBefore = true },
		{ id = "perk2", label = "PERK 2" },
		{ id = "perk3", label = "PERK 3" },
		{ id = "deathstreak", label = "DEATH STREAK" },
		{ id = "rename", label = "RENAME", dividerBefore = true, enabled = isCustomClass(activeClassID) },
		{ id = "reset", label = "RESET CLASS", enabled = LOADOUTS.HasMWC() }
	}

	local y = 0
	for _, item in ipairs(items) do
		if item.dividerBefore then
			local divider = vgui.Create("DPanel", parent)
			divider:SetPos(math.floor(leftRailWidth * 0.22), y + 2)
			divider:SetSize(math.floor(leftRailWidth * 0.78), 3)
			divider.Paint = function(self, width, height)
				SCENE.DrawDivider(0, 0, width)
			end
		end

		addClassAction(parent, item, y, leftRailWidth + 72, leftRailWidth)
		y = y + 45*ScrH()/1080
	end
end

showClassOverview = function()
	closeEquipmentPicker()
	activeSection = "overview"
 frame.GW4XClassMenu:SetAlpha(255);if IsValid(classPreviewPanel)then classPreviewPanel:SetAlpha(255)end
	activeWeaponFamily = nil
	if IsValid(weaponPickerOverlay) then closeWeaponPicker() end
	if IsValid(perkPickerOverlay) then closePerkPicker() end
	if IsValid(deathstreakPickerOverlay) then closeDeathstreakPicker() end
	populateLeftMenu()
	if IsValid(classPreviewPanel) then classPreviewPanel:SetVisible(true) end
	updateCenterInfo("", {})
end

local function closeMenu()
	if IsValid(renameDialog) then renameDialog:Remove() end
	renameDialog = nil
	if SCENE then SCENE.Release("loadout") end
	local shouldResumePauseMenu = pauseMenuAttached
	local returnRoute = pauseMenuReturnRoute
	if IsValid(frame) then frame:Remove() end
	frame = nil
	resetConfirmOverlay = nil
	previewCanvas = nil
	classPreviewPanel = nil
	weaponPickerOverlay = nil
	perkPickerOverlay = nil
	deathstreakPickerOverlay = nil
	equipmentPickerOverlay, equipmentPickerSlot, equipmentPickerEntry = nil, nil, nil
	weaponFamilyList = nil
	weaponItemList = nil
	perkPickerList = nil
	deathstreakPickerList = nil
	deathstreakPickerEntry = nil
	classActionButtons = {}
	weaponPickerMode = nil
	weaponPickerSlot = nil
	activeWeaponFamily = nil
	weaponIconImage = nil
	weaponInfoPanel = nil
	weaponStatsPanel = nil
	if shouldResumePauseMenu then
		local pauseMenu = GW4X.CODPauseMenu
		pauseMenuAttached = false
		if pauseMenu and isfunction(pauseMenu.ResumeFromLoadout) then
			pauseMenu.ResumeFromLoadout(returnRoute)
		else
			gui.EnableScreenClicker(false)
		end
	else
		gui.EnableScreenClicker(false)
	end
	pauseMenuAttached = false
end

local function Open(requestedClassID, returnRoute)
	if IsOpen() then return end
	if isCustomClass(requestedClassID) and isKnownClass(requestedClassID) then
		activeClassID = requestedClassID
	else
		activeClassID = state.activeClass or LOADOUTS.DefaultClass or "grenadier"
	end
	if not isCustomClass(activeClassID) or not isKnownClass(activeClassID) then return false end
	local pauseMenu = GW4X.CODPauseMenu
	pauseMenuAttached = false
	pauseMenuReturnRoute = returnRoute == "choose_class" and "choose_class" or "private_match"
	if pauseMenu and isfunction(pauseMenu.DetachForLoadout) then
		pauseMenuAttached = pauseMenu.DetachForLoadout() == true
	end

	buildWeaponCatalog()
	activeSection = "overview"
	setStatus(T("Loading saved classes..."))

	local screenW, screenH = ScrW(), ScrH()
	leftRailWidth = math.floor(screenW * 0.328125)
	centerX = leftRailWidth + 72
	previewX = math.floor(screenW * 0.606)
	previewWidth = math.floor(screenW * .31875)
	centerWidth = math.max(300, previewX - centerX - 22)
	local rightEdge = leftRailWidth + 72
	frame = vgui.Create("DFrame")
	frame:SetSize(screenW, screenH)
	frame:SetPos(0, 0)
	frame:SetTitle("")
	frame:ShowCloseButton(false)
	frame:SetDraggable(false)
	frame:SetSizable(false)
	frame:SetDeleteOnClose(true)
	frame:SetAlpha(0)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)
	frame:SetMouseInputEnabled(true)
	frame:SetCursor("blank")
	frame:AlphaTo(255, OPEN_FADE_SECONDS, 0)
	gui.EnableScreenClicker(true)
 frame.GW4XCursorDirty=true
 frame.OnChildAdded=function(self)self.GW4XCursorDirty=true end
 frame.Think=function(self)if self.GW4XCursorDirty then setBlankCursorTree(self);self.GW4XCursorDirty=false end end
	frame.OnRemove = function()
		if SCENE then SCENE.Release("loadout") end
	end

	frame.Paint = function(self, width, height)
		drawClassMenuAtmosphere(width, height)
		draw.RoundedBox(0, 0, 0, leftRailWidth, height, Color(0, 0, 0, 26))
		draw.RoundedBox(0, leftRailWidth, 0, width - leftRailWidth, height, Color(0, 0, 0, 12))
		draw.SimpleText(T("CREATE A CLASS"), TITLE_FONT, leftRailWidth - 6*screenH/1080, 110*screenH/1080,
			isPickerOpen() and PICKER_DIMMED or color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		drawExplanation(self)

		if statusError and statusText ~= "" then
			draw.SimpleText(statusText, SMALL_FONT, centerX, height - 44, YELLOW, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end

		local backKey = "ESC"
		local footerY = math.floor(height*0.904)
		surface.SetFont(ITEM_FONT)
		local keyWidth = surface.GetTextSize(backKey)
		local dashWidth = surface.GetTextSize("-")
		local backText = upper(T("BACK"))
		local backWidth = surface.GetTextSize(backText)
		local keyRight = leftRailWidth - 6
		local keyX = keyRight - keyWidth
		local dashX = keyX - 4 - dashWidth
		local backX = dashX - 4 - backWidth
		self.GW4XBackBounds = { x = backX - 10, y = footerY - 22, w = keyRight - backX + 20, h = 44 }
		draw.SimpleText(backKey, ITEM_FONT, keyRight, footerY, YELLOW, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		draw.SimpleText("-", ITEM_FONT, dashX, footerY, Color(0, 0, 0, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(backText, ITEM_FONT, backX, footerY, WHITE, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
	frame.PaintOver = function(self, width, height)
		local mouseX, mouseY = gui.MousePos()
		if mouseX < 0 or mouseY < 0 then return end
		local pauseMenu = GW4X.CODPauseMenu
		if pauseMenu and isfunction(pauseMenu.DrawCursor) then
			pauseMenu.DrawCursor(mouseX, mouseY, 32)
		elseif not MW2_CURSOR:IsError() then
			surface.SetMaterial(MW2_CURSOR)
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(mouseX - 14.5, mouseY - 14.5, 32, 32)
		end
	end

	local classMenu = vgui.Create("DPanel", frame)
	classMenu:SetPos(0, 144*screenH/1080)
	classMenu:SetSize(rightEdge, screenH - 180)
	classMenu.Paint = nil
	frame.GW4XClassMenu = classMenu

	local preview = vgui.Create("DPanel", frame)
	preview:SetPos(previewX, math.floor(screenH * 0.134))
	preview:SetSize(previewWidth, math.floor(screenH * 0.80))
	preview.Paint = nil
	previewCanvas = preview
	classPreviewPanel = preview
 local backButton = vgui.Create("DButton", frame)
 backButton:SetText("")
 backButton:SetZPos(1000)
 backButton:SetCursor("blank")
 backButton.Paint = function() end
 backButton.Think = function(self)
  local bounds = frame and frame.GW4XBackBounds
  if bounds then self:SetPos(bounds.x, bounds.y) self:SetSize(bounds.w, bounds.h) end
 end
 backButton.DoClick = function() surface.PlaySound(SELECT_SOUND) MENU.Back() end
	if SCENE then SCENE.SetOwner("loadout", frame, pauseMenuReturnRoute ~= "choose_class") end

	populateLeftMenu()
	refreshPreview()
	updateCenterInfo("", {})

	net.Start(REQUEST_NET)
	net.SendToServer()
end

function MENU.IsOpen()
	return IsOpen()
end

function MENU.Open(classID, returnRoute)
	if classID ~= nil then
		if not isKnownClass(classID) or not isCustomClass(classID) then return false end
	end
	return Open(classID, returnRoute)
end

function MENU.Close()
	closeMenu()
end

function MENU.CloseForDeployment()
	pauseMenuAttached = false
	closeMenu()
end

function MENU.Back()
	if IsValid(renameDialog) then renameDialog:Remove() renameDialog = nil return end
	if IsOpen() and IsValid(equipmentPickerOverlay) then
		closeEquipmentPicker()
		showClassOverview()
		return
	end
	if IsOpen() and IsValid(resetConfirmOverlay) then
		resetConfirmOverlay:Remove()
		resetConfirmOverlay = nil
		return
	end
	if IsOpen() and IsValid(deathstreakPickerOverlay) then
		closeDeathstreakPicker()
		showClassOverview()
		return
	end
	if IsOpen() and IsValid(perkPickerOverlay) then
  if perkPickerOverlay.GW4XCloseDetails and perkPickerOverlay:GW4XCloseDetails() then return end
		closePerkPicker()
		showClassOverview()
		return
	end
	if IsOpen() and IsValid(weaponPickerOverlay) then
		if weaponPickerMode == "camo" then
			weaponPickerOverlay.GW4XBackFromCamo()
		elseif weaponPickerMode == "attachments" then
			populateWeaponItems(activeWeaponFamily)
		elseif weaponPickerMode == "weapons" then
			populateWeaponFamilies()
		else
			closeWeaponPicker()
			showClassOverview()
		end
		return
	end
	closeMenu()
end

function MENU.SelectClass(classID)
    if not isKnownClass(classID) then return false end
    if MENU.IsClassDisabled(classID) then
        if GW4X.Notices then GW4X.Notices.Show(TMessage("Edit the disabled slots to use this class on this server.")) end
        return false
    end
	activeClassID = classID
	state.activeClass = classID
	sendEdit(ACTION_SELECT_CLASS, classID, "", "")
	return true
end

function MENU.IsClassDisabled(classID)
    return state.disabled and state.disabled[classID] ~= nil or false
end

function MENU.GetActiveClass()
	return state.activeClass or activeClassID
end

function MENU.GetClassName(classID)
	if not isKnownClass(classID) then return T("Unknown Class") end
	return getClassName(classID)
end

function MENU.GetClassPreview(classID)
	if not isKnownClass(classID) then return {} end
	ensureWeaponCatalog()
	local primary = getClassWeapon(classID, "primary")
	local secondary = getClassWeapon(classID, "secondary")
	return {
		primary = primary and primary.name or T("Not selected"),
		secondary = secondary and secondary.name or T("Not selected")
	}
end

function MENU.GetClassDisplayData(classID, draft)
	if not isKnownClass(classID) then return nil end
	ensureWeaponCatalog()

	local function weaponPreview(slot)
		local editing = draft and draft.slot == slot
		local selected = editing and draft or getClassWeapon(classID, slot)
		local entry = isstring(selected.class) and weaponByClass[selected.class] or nil
		if selected.class == "" then entry = entry or findWeaponByName(selected.name) end
		local definition = LOADOUTS.GetWeaponDefinition(selected.class)
        local hostDisabled = state.disabled and state.disabled[classID]
        local allowed = not (hostDisabled and hostDisabled[slot]) and LOADOUTS.IsLoadoutWeaponClass(selected.class)
		local record = state.classes[classID] or {}
		local pro = LOADOUTS.HasUnlockedPro(LocalPlayer(),"bling")

		local preset = not isCustomClass(classID) and LOADOUTS.Classes[classID][slot]
		return {
			name = preset and preset.name or entry and entry.name or selected.name or T("Not selected"),
			class = entry and entry.class or selected.class or "",
			icon = entry and getWeaponIconPath(entry, entry.class) or getWeaponIcon({definition}, selected.class),
			attachments = allowed and (editing and draft.attachments or LOADOUTS.GetClassAttachments(classID, record, slot, selected.class, pro)) or {},
			camo = editing and draft.camo or record.camos and record.camos[slot],
			blocked = selected.class ~= "" and not allowed
		}
	end

	local perks = {}
	for index = 1, 3 do
		local perk = getClassPerkDisplay(classID, index)
		perk = istable(perk) and perk or {}
		perks[index] = {
			name = isstring(perk.name) and perk.name or (T("Perk") .. " " .. tostring(index)),
			effect = isstring(perk.effect) and perk.effect or T("Not configured"),
			icon = isstring(perk.icon) and perk.icon or ""
		}
	end

    local equipment = getClassEquipment(classID, "equipment")
    local tactical = getClassEquipment(classID, "tactical")
	return {
        equipmentEntry = equipment,
        tacticalEntry = tactical,
		name = getClassName(classID),
		primary = weaponPreview("primary"),
		secondary = weaponPreview("secondary"),
		equipment = equipment and T(equipment.name) or T("Not selected"),
		tactical = tactical and T(tactical.name) or T("Not selected"),
		equipmentIcon = equipment and equipment.icon or "",
		tacticalIcon = tactical and tactical.icon or "",
		perks = perks,
		deathstreak = getClassDeathstreakDisplay(classID)
	}
end

hook.Add("GW4XLoadoutWeaponRulesChanged", "GW4X.Loadout.RefreshWeaponCatalog", function()
 weaponCatalogBuilt = false
 if MENU.RequestState then timer.Simple(.55, MENU.RequestState) end
 local pause = GW4X.CODPauseMenu
 if pause and pause.RefreshClassPage then pause.RefreshClassPage() end
 if not IsOpen() then return end
 ensureWeaponCatalog()
 if IsValid(weaponPickerOverlay) then showClassOverview() end
 refreshPreview()
end)

function MENU.GetEditWindowRemaining()
 local ply = LocalPlayer()
 if not IsValid(ply) or not ply:Alive() then return 0 end
 return math.max(0, ply:GetNW2Float("GW4X_LoadoutEditDeadline", 0) - CurTime())
end

function MENU.RequestState()
    net.Start(REQUEST_NET)
    if not state.portable then
        if portableProfile == nil then portableProfile = file.Read(PROFILE_FILE, "DATA") or "" end
        net.WriteString(#portableProfile <= PROFILE_LIMIT and portableProfile or "")
    end
    net.SendToServer()
end
hook.Add("InitPostEntity", "GW4X.Loadout.ConnectProfile", MENU.RequestState)
cvars.AddChangeCallback("gmod_language",function()
 timer.Simple(0,function()
  if not IsOpen() then return end
  refreshPreview()
  if IsValid(weaponPickerOverlay) then
   if weaponPickerMode ~= "attachments" and weaponPickerMode ~= "camo" then
    if activeWeaponFamily then populateWeaponItems(activeWeaponFamily) else populateWeaponFamilies() end
   end
  end
 end)
end,"GW4X.Loadout.Localization")

net.Receive(STATE_NET, function()
	local accepted = net.ReadBool()
	local message = net.ReadString()
	local size = net.ReadUInt(16)
	if size < 1 or size > 60000 then return end
	local compressed = net.ReadData(size)
	local raw = isstring(compressed) and util.Decompress(compressed, 128 * 1024) or nil
	local received = isstring(raw) and util.JSONToTable(raw) or nil
	if not istable(received) or not istable(received.classes) or not isKnownClass(received.activeClass) then return end

    if accepted and received.portable then
        if not state.portable and istable(received.disabled) and next(received.disabled) and GW4X.Notices then
            GW4X.Notices.Show(TMessage("Edit the disabled slots to use this class on this server."))
        end
        local custom = {}
        for classID, record in pairs(received.classes) do
            if isCustomClass(classID) then custom[classID] = record end
        end
        local json = util.TableToJSON({activeClass = received.activeClass, classes = custom})
        if json and json ~= portableProfile and #json <= PROFILE_LIMIT then
            if file.Write(PROFILE_FILE, json) then portableProfile = json end
        end
    end
	state = received
	-- While the editor is open, activeClassID is the custom class being edited, not the class selected for spawning.
	if not IsOpen() then activeClassID = received.activeClass end
	setStatus(message ~= "" and localizeServerMessage(message) or "", not accepted)

	if IsOpen() then
		refreshPreview()
		if IsValid(equipmentPickerOverlay) then
			showEquipmentPicker(equipmentPickerSlot)
		elseif IsValid(perkPickerOverlay) then
			local slotID = perkPickerSlot
			showPerkPicker(slotID)
		elseif IsValid(deathstreakPickerOverlay) then
			showDeathstreakPicker()
		elseif activeSection == "primary" or activeSection == "secondary" then
			if weaponPickerMode == "attachments" or weaponPickerMode == "camo" then
				return
			elseif activeWeaponFamily then
				populateWeaponItems(activeWeaponFamily)
			else
				showWeaponPicker(activeSection)
			end
		else
			populateLeftMenu()
			updateCenterInfo(centerHeading, centerLines)
		end
	else
		local pauseMenu = GW4X.CODPauseMenu
		if accepted and pauseMenu and isfunction(pauseMenu.ShowClassChangeToast)
			and (string.find(message, "Loadout applied now.", 1, true)
				or string.find(message, "Loadout saved; it applies on your next spawn.", 1, true)) then
			if string.find(message, "Loadout saved; it applies on your next spawn.", 1, true) then
				pauseMenu.ShowClassChangeToast("Your class will change the next time you spawn.")
			end
		end
		if pauseMenu and isfunction(pauseMenu.RefreshClassPage) then
			pauseMenu.RefreshClassPage()
		end
	end
end)

-- Retire the old standalone command so this screen is only reached through Choose Class.
concommand.Remove("gw4x_loadoutmenu")
