-- Replace known stock events while preserving Source's routing and playback flags.
local A = {}
GW4X.Audio = A
local enabled = CreateConVar("gw4x_mw2_audio", "1", {FCVAR_ARCHIVE, FCVAR_REPLICATED}, "Replace matching stock sounds with MW2 audio.")
local map = include("gw4x/sh_audio_map.lua")
local prefix = "gw4x/audio/"
local cache, normalizedPaths = {}, {}
local cachedPathCount = 0
local loopSamples = {}
local spatialSamples = {}
local weaponCycleEvent = "Player.WeaponSelectionMoveSlot"
local weaponCycleKey = weaponCycleEvent:lower()
local silentCycle = "gw4x/silent/weapon_cycle.wav"

sound.Add({name = weaponCycleEvent, channel = CHAN_ITEM, volume = 0.32,
 level = 0, pitch = 100, sound = silentCycle})

local function sample(stem)
 return prefix .. stem .. ".wav"
end
for _, stem in pairs(map.loops) do loopSamples[sample(stem)] = true end
for stem in pairs(map.spatial) do spatialSamples[sample(stem)] = true end
local function normalized(path)
 local known=normalizedPaths[path]
 if known then return known end
 if cachedPathCount>=512 then
  cache,normalizedPaths={},{}
  cachedPathCount=0
 end
 local key=path:lower():gsub("\\", "/"):gsub("^[%)%^%*#@<>%!%?]+", ""):gsub("^sound/", "")
 normalizedPaths[path]=key
 cachedPathCount=cachedPathCount+1
 return key
end

local function isWeaponCycle(path)
 local key = path:lower()
 return key == weaponCycleKey or key:find("wpn_moveselect.wav", 1, true) and normalized(key) == "common/wpn_moveselect.wav"
end
local function variant(rule, number)
 if type(rule) == "table" then return rule[(number - 1) % #rule + 1] end
 local format, count, first, width = rule:match("^(.-):(%d+):?(%d*):?(%d*)$")
 if not format then return rule end
 local index = (number - 1) % tonumber(count) + (tonumber(first) or 1)
 local value = width ~= "" and string.format("%0" .. width .. "d", index) or tostring(index)
 return (format:gsub("%*", value))
end

function A.Resolve(path)
 if type(path) ~= "string" then return end
 local known = cache[path]
 if known ~= nil then return known or nil end
 local key = normalized(path):match("^(.-)%.wav$")
 if not key then cache[path]=false;return end
 if key == "common/wpn_moveselect" then cache[path]=silentCycle;return silentCycle end
 local stem = map.exact[key] or map.loops[key]
 if not stem then
  local base, number = key:match("^(.-)(%d+)$")
  local rule = base and map.families[base .. "*"]
  if rule then stem = variant(rule, tonumber(number)) end
 end
 local result = stem and sample(stem)
 cache[path] = result or false
 return result
end
local function fromScript(name)
 if not sound or not sound.GetProperties then return end
 local properties = sound.GetProperties(name)
 local waves = properties and properties.sound
 if type(waves) == "string" then return A.Resolve(waves) end
 if type(waves) ~= "table" or #waves == 0 then return end
 -- A mixed script can select an unmatched sample. Only resolve aliases whose
 -- entire sample list belongs to mapped events, using a stable start/stop path.
 local first = A.Resolve(waves[1])
 if not first then return end
 for i = 2, #waves do
  local replacement = A.Resolve(waves[i])
  if not replacement or loopSamples[replacement] or loopSamples[first] then return end
 end
 return first
end
local function resolveEvent(path)
 if type(path) ~= "string" then return end
 if isWeaponCycle(path) then return silentCycle end
 return A.Resolve(path) or (not path:find("/", 1, true) and fromScript(path))
end

function A.EffectiveSound(path)
 return enabled:GetBool() and resolveEvent(path) or path
end

local interfaceRoots = {ui=true, garrysmod=true, buttons=true, common=true}
function A.InterfaceSound(path)
 if type(path) ~= "string" or not enabled:GetBool() then return path end
 local name = normalized(path)
 if interfaceRoots[name:match("^([^/]+)/")] then return A.Resolve(path) or path end
 return path
end

function A.LoopingSound(path)
 local replacement = enabled:GetBool() and resolveEvent(path)
 return replacement and loopSamples[replacement] and replacement or path
end

local function allowReplacement(data)
 local flare = GW4X.FlareAudio
 if flare and flare.BlocksEvent and flare.BlocksEvent(data) then return false end
 if CLIENT then
  local scene = GW4X.MenuScene
  if scene and scene.IsActive and scene.IsActive() then return false end
  local replay = GW4X.Killcam
  if replay and replay.IsActive() then return false end
 end
 return true
end

local stopping = SND_STOP or 4
local pickupSounds = {
 ["player.pickupweapon"] = true,
 ["basecombatcharacter.ammopickup"] = true,
 ["items/ammo_pickup.wav"] = true,
 ["items/ammopickup.wav"] = true,
 ["items/gunpickup2.wav"] = true,
 ["items/itempickup.wav"] = true
}
function A.IsStockPickup(path)
 return isstring(path) and pickupSounds[normalized(path)] == true
end
hook.Add("EntityEmitSound", "GW4X.Audio.StockEquivalents", function(data)
 local name = data.SoundName
 if A.IsStockPickup(name) or A.IsStockPickup(data.OriginalSoundName) then
  return false
 end
 if name and isWeaponCycle(name) then
  data.SoundName = silentCycle
  return true
 end
 if not enabled:GetBool() or not allowReplacement(data) then return end
 local replacement = resolveEvent(data.SoundName)
 if not replacement then return end
 if not loopSamples[replacement] and bit.band(data.Flags or 0, stopping + (SND_CHANGE_VOL or 1) + (SND_CHANGE_PITCH or 2)) ~= 0 then return end
 local spatial = spatialSamples[replacement] or data.SoundName:sub(1, 1) == ")"
 data.SoundName = spatial and ")" .. replacement or replacement
 local detail = GW4X.Killcam and GW4X.Killcam.Detail
 if detail and detail.RecordNative then detail.RecordNative(data) end
 return true
end)
