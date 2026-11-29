-- Flare audio is disabled at its entry points, including IW4's separate BASS mixer.
if SERVER then AddCSLuaFile() end
GW4X.FlareAudio = GW4X.FlareAudio or {}
local A = GW4X.FlareAudio
local known = A.known or {
 ["iw8_flare.loop"] = true, ["iw8_flare.ignite"] = true,
 ["iw8_flare.strike"] = true, ["iw8_flare.deploy"] = true, ["iw8_flare.holster"] = true,
 ["mw_infil/shared/iw8_tactical_insert_lp.wav"] = true,
 ["emt_road_flare_burn"] = true,
 ["iw4/mw2/amb_emitters/emt_flare_tacinsert_burn.wav"] = true
}
A.known = known
local owned={}
for _,name in ipairs({"scn_mp_tacinsert_flare_lift","scn_mp_tacinsert_flare_ignite","emt_flare_tacinsert_burn"})do
 local path="gw4x/equipment/"..name..".wav";owned[path]=true;known[path]=nil
end
local function soundPath(path)
 if not isstring(path)then return ""end
 path = string.lower(string.gsub(path, "\\", "/"))
 path = string.gsub(path, "^[%*%#%@%>%<%^%?%!%)]*", "")
 path = string.gsub(path, "^sound/", "")
 return path
end
function A.IsOwnedSound(path)return owned[soundPath(path)]==true end
function A.IsFlareSound(path)
 path=soundPath(path)
 if owned[path]then return false end
 local blocked = known[path] or string.find(path, "flare", 1, true)
  or string.find(path, "tactical_insert", 1, true) or string.find(path, "tacinsert", 1, true)
  or string.find(path,"tacticalinsertion",1,true) or string.find(path,"tac_insert",1,true)
 if blocked then known[path] = true end
 return blocked and true or false
end
-- Older modules use this public name.
A.IsFlareLoop = A.IsFlareSound
local function stopping(flags) return bit.band(flags or 0, SND_STOP or 4) ~= 0 end
local function tactical(ent)
 return isentity(ent) and IsValid(ent) and ent.GetModel and (ent.GetEquipmentKind and ent:GetEquipmentKind()=="tactical_insertion"
  or ent.EquipmentID=="tactical_insertion" or ent:GetModel()=="models/props_junk/flare.mdl")
end
function A.BlocksEvent(data)
 return not stopping(data.Flags) and not A.IsOwnedSound(data.SoundName) and not A.IsOwnedSound(data.OriginalSoundName)
  and (tactical(data.Entity) or A.IsFlareSound(data.OriginalSoundName) or A.IsFlareSound(data.SoundName))
end
hook.Add("EntityEmitSound", "GW4X.Audio.StopFlareLoop", function(data)
 if A.BlocksEvent(data) then return false end
end)

local function stopEntity(ent)
 if not ent or not ent.StopSound then return end
 for path in pairs(known) do pcall(ent.StopSound, ent, path) end
end
function A.StopExisting()
 for _, ent in ipairs(ents.GetAll()) do if IsValid(ent) then stopEntity(ent) end end
 stopEntity(game.GetWorld())
end

A.bridges = A.bridges or {}
local function bridge(owner, key, make)
 if not owner or not isfunction(owner[key]) then return end
 local id = tostring(owner) .. ":" .. key
 if owner[key] == A.bridges[id] then return end
 local wrapped = make(owner[key]); A.bridges[id] = wrapped; owner[key] = wrapped
end
function A.InstallAliasGuard()
 -- The weapon base also has its own mixer, independent of IW4.SOUND_ALIASES.
 if mwc_iw4_sound then
  local aliases=mwc_iw4_sound.ALIASES
  if aliases and aliases~=A.cleanedMWCAliases then
   for name,alias in pairs(aliases) do
    local blocked=A.IsFlareSound(name)
    if not blocked and istable(alias) then
     for _,entry in ipairs(alias) do if istable(entry) and A.IsFlareSound(entry[1]) then blocked=true;break end end
    end
    if blocked then known[name]=true;aliases[name]=nil end
   end
   A.cleanedMWCAliases=aliases
  end
  for _,key in ipairs({"PlayAt","PlayOn","PlayLocal","Loop"}) do
   local index=(key=="PlayOn" or key=="Loop" or key=="PlayLocal" and SERVER) and 2 or 1
   bridge(mwc_iw4_sound,key,function(previous)
    return function(...)
     if not A.IsOwnedSound(select(index,...))and(tactical(select(1,...)) or tactical(select(3,...)) or A.IsFlareSound(select(index,...)))then
      if key=="Loop" then return {Keep=function()end,Stop=function()end,stopped=true} end
      return
     end
     return previous(...)
    end
   end)
  end
 end
 if not IW4 then return end
 -- The alias mixer caches this table and sound.PlayFile locally. Removing the
 -- flare aliases also stops existing loop handles on its next Think update.
 if IW4.SOUND_ALIASES and IW4.SOUND_ALIASES ~= A.cleanedAliases then
  for name, alias in pairs(IW4.SOUND_ALIASES) do
   local blocked = A.IsFlareSound(name)
   if not blocked and istable(alias) then
    for _, entry in ipairs(alias) do
     if istable(entry) and A.IsFlareSound(entry[1]) then blocked = true break end
    end
   end
   if blocked then known[name] = true; IW4.SOUND_ALIASES[name] = nil end
  end
  A.cleanedAliases = IW4.SOUND_ALIASES
 end
 for _, key in ipairs({"PlayAliasOn", "PlayAliasLoopOn", "PlayAliasAt", "PlayLocalAlias"}) do
  local index = (key == "PlayAliasAt" or key == "PlayLocalAlias") and 1 or 2
  local loop = key == "PlayAliasLoopOn"
  bridge(IW4, key, function(previous)
   return function(...)
    if not A.IsOwnedSound(select(index,...))and(tactical(select(1,...)) or tactical(select(3,...)) or A.IsFlareSound(select(index, ...)))then
     if loop then return {stopped = true, Keep = function() end, Stop = function() end} end
     return
    end
    return previous(...)
   end
  end)
 end
end
function A.Install()
 A.InstallAliasGuard()
 bridge(FindMetaTable and FindMetaTable("Entity"), "EmitSound", function(previous)
  return function(ent, path, level, pitch, volume, channel, flags, ...)
   if not A.IsOwnedSound(path)and(tactical(ent) or A.IsFlareSound(path)) and not stopping(flags) then return end
   return previous(ent, path, level, pitch, volume, channel, flags, ...)
  end
 end)
 bridge(_G, "CreateSound", function(previous)
  return function(ent, path, ...)
   -- A real, silent CSoundPatch preserves callers' Play/Stop/ChangeVolume API.
   if not A.IsOwnedSound(path) and (tactical(ent) or A.IsFlareSound(path)) then
    return previous(ent, "gw4x/silence.wav", ...)
   end
   local audio = GW4X.Audio
   return previous(ent, audio and audio.LoopingSound(path) or path, ...)
  end
 end)
 bridge(sound, "Play", function(previous)
  return function(path, ...) if not A.IsFlareSound(path) then return previous(path, ...) end end
 end)
 if CLIENT then
  bridge(surface, "PlaySound", function(previous)
   return function(path, ...)
    if A.IsFlareSound(path) then return end
    local audio, scene = GW4X.Audio, GW4X.MenuScene
    if audio and (not scene or not scene.IsActive or not scene.IsActive()) then path = audio.InterfaceSound(path) end
    return previous(path, ...)
   end
  end)
  bridge(sound, "PlayFile", function(previous)
   return function(path, flags, callback)
    if A.IsFlareSound(path) then
     if callback then timer.Simple(0, function() callback(nil, 0, "Flare audio disabled") end) end
     return
    end
    return previous(path, flags, callback)
   end
  end)
 end
end
local function refresh() A.Install(); A.StopExisting() end
hook.Add("InitPostEntity", "GW4X.Audio.FlareCleanup", refresh)
hook.Add("OnReloaded", "GW4X.Audio.FlareReload", refresh)
hook.Add("PostCleanupMap", "GW4X.Audio.FlareMapCleanup", refresh)
timer.Simple(0, refresh)
-- Optional addons can initialize after ours; do not scan world entities here.
timer.Create("GW4X.Audio.FlareGuard", 1, 0, A.InstallAliasGuard)
