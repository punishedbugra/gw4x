if SERVER then AddCSLuaFile() end

local loadouts = GW4X.Loadouts
local syncNet = "GW4X_Loadout_WeaponRules"
local editNet = "GW4X_Loadout_EditWeaponRule"
local maxStateBytes = 60000

if SERVER then
 util.AddNetworkString(syncNet)
 util.AddNetworkString(editNet)
 local dataPath = "gw4x_loadout_weapon_rules.json"
 local decoded = util.JSONToTable(file.Read(dataPath, "DATA") or "{}", false, true)
 loadouts.WeaponOverrides = {}
 for class, allowed in pairs(istable(decoded) and decoded or {}) do
  if loadouts.IsWeaponID(class) and isbool(allowed) then loadouts.WeaponOverrides[class] = allowed end
 end

 local addonSources, addonTitles, nextAddonScan
 local function scanWeaponAddons()
  if nextAddonScan and nextAddonScan > CurTime() then return end
  nextAddonScan = CurTime() + 5
  addonSources, addonTitles = {}, {stock = "Half-Life 2"}

  local function indexAddon(id, title, root, path)
   local files, folders = file.Find(root .. "*", path)
   local function index(class)
    if not loadouts.IsWeaponID(class) then return end
    local previous = addonSources[class]
    -- An ambiguous source must not put a SWEP in either addon's bulk action.
    if previous == nil then addonSources[class] = id
    elseif previous ~= id then addonSources[class] = false end
    addonTitles[id] = title
   end
   for _, name in ipairs(files or {}) do index(name:match("^(.+)%.lua$")) end
   for _, name in ipairs(folders or {}) do
    if file.Exists(root .. name .. "/shared.lua", path) or file.Exists(root .. name .. "/init.lua", path) then
     index(name)
    end
   end
  end

  local _, folders = file.Find("addons/*", "MOD")
  for _, folder in ipairs(folders or {}) do
   local root = "addons/" .. folder .. "/"
   if file.IsDir(root .. "lua/weapons", "MOD") then
    local raw = file.Read(root .. "addon.json", "MOD")
    local info = raw and util.JSONToTable(raw)
    local title = istable(info) and info.title
    if not isstring(title) or title == "" then title = string.NiceName((folder:gsub("[_%-]+", " "))) end
    indexAddon("folder:" .. folder, title, root .. "lua/weapons/", "MOD")
   end
  end
  for _, addon in ipairs(engine.GetAddons()) do
   if addon.mounted and isstring(addon.title) and addon.title ~= "" then
    local key = addon.wsid and tostring(addon.wsid) or "0"
    if key == "0" then key = addon.file or addon.title end
    indexAddon("workshop:" .. key, addon.title, "lua/weapons/", addon.title)
   end
  end
 end

 local function getCatalog()
  scanWeaponAddons()
  local classes, groups = {}, {}
  for class, definition in pairs(loadouts.GetWeaponDefinitions()) do
   local name = definition.PrintName
   local folder = isstring(definition.Folder) and definition.Folder:match("weapons/([%w_%-]+)")
   local group = definition.GW4XStockWeapon and "stock" or addonSources[folder or class]
   if group then groups[group] = addonTitles[group] end
   classes[class] = {name = isstring(name) and #name <= 160 and name or class, group = group or nil}
  end
  return classes, groups
 end

 local function packState(overrides, classes, groups)
  local raw = util.TableToJSON({overrides = overrides, classes = classes, groups = groups})
  local packed = raw and util.Compress(raw)
  if packed and #packed <= maxStateBytes then return packed end
 end

 local function sendState(ply, packed)
  if not packed then return end
  net.Start(syncNet)
  net.WriteUInt(#packed, 16)
  net.WriteData(packed, #packed)
  if IsValid(ply) then net.Send(ply) else net.Broadcast() end
 end

 net.Receive(syncNet, function(_, ply)
  if (ply.GW4XNextWeaponRulesRequest or 0) > CurTime() then return end
  ply.GW4XNextWeaponRulesRequest = CurTime() + .25
  local classes, groups = getCatalog()
  sendState(ply, packState(loadouts.WeaponOverrides, classes, groups))
 end)

 net.Receive(editNet, function(bits, ply)
  if not ply:IsAdmin() or bits < 10 or bits > 2600 or (ply.GW4XNextWeaponRuleEdit or 0) > CurTime() then return end
  ply.GW4XNextWeaponRuleEdit = CurTime() + .12
  local isGroup, allowed, id = net.ReadBool(), net.ReadBool(), net.ReadString()
  local classes, groups = getCatalog()
  if (isGroup and not groups[id]) or (not isGroup and not classes[id]) then return end
  local revised = table.Copy(loadouts.WeaponOverrides)
  local changed = false
  for class, entry in pairs(classes) do
   local selected = (isGroup and entry.group == id) or (not isGroup and class == id)
   if selected and loadouts.IsLoadoutWeaponClass(class) ~= allowed then
    revised[class] = nil
    if allowed ~= loadouts.IsDefaultLoadoutWeapon(class) then revised[class] = allowed end
    changed = true
   end
  end
  if not changed then return end
  local packed = packState(revised, classes, groups)
  local raw = util.TableToJSON(revised)
  if not packed or not raw or not file.Write(dataPath, raw) then
   ply:ChatPrint("GW4X could not save the weapon rules.")
   return
  end
  loadouts.WeaponOverrides = revised
  sendState(nil, packed)
 end)
else
 function loadouts.RequestWeaponRules()
  net.Start(syncNet)
  net.SendToServer()
 end

 local function editWeaponRules(id, allowed, isGroup)
  net.Start(editNet)
  net.WriteBool(isGroup)
  net.WriteBool(allowed)
  net.WriteString(id)
  net.SendToServer()
 end

 function loadouts.SetWeaponAllowed(class, allowed)
  editWeaponRules(class, allowed, false)
 end

 function loadouts.SetWeaponAddonAllowed(group, allowed)
  editWeaponRules(group, allowed, true)
 end

 net.Receive(syncNet, function()
  local size = net.ReadUInt(16)
  if size == 0 or size > maxStateBytes then return end
  local raw = util.Decompress(net.ReadData(size), 1024 * 1024)
  local state = raw and util.JSONToTable(raw, false, true)
  if not istable(state) or not istable(state.overrides) or not istable(state.classes) or not istable(state.groups) then return end
  loadouts.WeaponOverrides = state.overrides
  loadouts.ServerWeaponClasses = state.classes
  loadouts.ServerWeaponGroups = state.groups
  hook.Run("GW4XLoadoutWeaponRulesChanged")
 end)
 hook.Add("InitPostEntity", "GW4X.Loadout.RequestWeaponRules", loadouts.RequestWeaponRules)
end
