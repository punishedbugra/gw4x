if SERVER then AddCSLuaFile() end

local L = GW4X.Loadouts
local slots = {}
for index, slot in ipairs(L.PerkRoster) do
    for _, perk in ipairs(slot.perks) do slots[perk.id] = "GW4X_Perk_" .. index end
end

function L.HasPerk(ply, id, pro)
    local slot = slots[id]
    return slot ~= nil and IsValid(ply) and ply:IsPlayer()
        and ply:GetNW2String(slot, "") == id
        and (not pro or L.HasUnlockedPro(ply,id))
        and (not GW4X.Rules or GW4X.Rules.Value("perks") == 1)
end

hook.Add("EntityFireBullets", "GW4X.Perks.SteadyAim", function(shooter, bullet)
    if not L.HasPerk(shooter, "steadyaim") or not bullet.Spread or bullet.Spread:IsZero() then return end
    local weapon = shooter:GetActiveWeapon()
    local aiming = IW4 and IW4.Weapons and IW4.Weapons.AimFraction(weapon) > 0
    if aiming or shooter:KeyDown(IN_ATTACK2) then return end
    bullet.Spread = bullet.Spread * .65
    return true
end)

local speedStats = {
    {"GetProcessedValue", "ReloadTime", "AimDownSightsTime"},
    {"GetBuff_Mult", "Mult_ReloadTime", "Mult_SightTime"}
}

local function wrapWeaponStats(weapon)
    if not IsValid(weapon) or not weapon:IsWeapon() or weapon.GW4XPerkStats then return end
    local function useTimings(method, reloadStat, aimStat)
        local original = weapon[method]
        weapon[method] = function(self, stat, ...)
            local value = original(self, stat, ...)
            if not isnumber(value) then return value end
            if stat == reloadStat and L.HasPerk(self:GetOwner(), "sleightofhand") then return value * .5 end
            if stat == aimStat and L.HasPerk(self:GetOwner(), "sleightofhand", true) then return value * .5 end
            return value
        end
    end
    for _, timing in ipairs(speedStats) do
        if weapon[timing[1]] then
            useTimings(timing[1], timing[2], timing[3])
            weapon.GW4XPerkStats = true
            return
        end
    end
    if weapon.GetAnimation and weapon.GetAnimLength and weapon:GetClass():StartWith("mg_") then
        local original = weapon.GetAnimation
        weapon.GetAnimation = function(self, name, ...)
            local animation = original(self, name, ...)
            if not animation or not isstring(name) or not name:lower():StartWith("reload")
                or not L.HasPerk(self:GetOwner(), "sleightofhand") then return animation end
            local faster = setmetatable({Fps = (animation.Fps or 30) * 2}, {__index = animation})
            return faster
        end
        weapon.GW4XPerkStats = true
    end
end

hook.Add("OnEntityCreated", "GW4X.Perks.WeaponStats", function(ent)
    if ent:IsWeapon() then timer.Simple(0, function() wrapWeaponStats(ent) end) end
end)
hook.Add("PlayerSwitchWeapon", "GW4X.Perks.WeaponStats", function(_, _, ent) wrapWeaponStats(ent) end)
if CLIENT then
    hook.Add("NetworkEntityCreated", "GW4X.Perks.WeaponStats", wrapWeaponStats)
end

hook.Add("TFA_GetStat", "GW4X.Perks.TFAWeaponStats", function(weapon, stat, value)
    if stat == "ProceduralReloadTime" and isnumber(value) and L.HasPerk(weapon:GetOwner(), "sleightofhand") then
        return value * .5
    end
end)

if CLIENT then
    local nextScan, marked = 0, {}
    local kinds = {frag=true, semtex=true, c4=true, claymore=true, tactical_insertion=true}
    hook.Add("PreDrawHalos", "GW4X.Perks.SitRep", function()
        local ply = LocalPlayer()
        if not L.HasPerk(ply, "sitrep") or not ply:Alive() or IW4 and IW4.PresentationBlocked() then return end
        if CurTime() >= nextScan then
            nextScan = CurTime() + .15
            marked = {}
            for _, ent in ipairs(ents.FindByClass("gw4x_equipment_projectile")) do
                local owner = ent:GetEquipmentOwner()
                if not IsValid(owner) then owner=ent:GetOwner() end
                if kinds[ent:GetEquipmentKind()] and IsValid(owner) and owner ~= ply
                    and CoDHUD.Factions.Relation(ply, owner) == "enemy" and ply:GetPos():DistToSqr(ent:GetPos()) < 1100^2 then
                    marked[#marked+1] = ent
                end
            end
        end
        if #marked > 0 then halo.Add(marked, Color(255, 57, 43), 1, 1, 1, true, true) end
    end)
    return
end

hook.Add("EntityTakeDamage", "GW4X.Perks.Damage", function(target, dmg)
    if target:IsPlayer() and target:GetNW2String("GW4X_Deathstreak", "") == "painkiller"
        and target:GetNW2Float("GW4X_DeathstreakUntil", 0) > CurTime() and not dmg:IsFallDamage() then
        if dmg:GetDamage() >= target:Health() then target.GW4XNumbAt = CurTime() end
        dmg:ScaleDamage(1 / 3)
    end
    local attacker = dmg:GetAttacker()
    if attacker ~= target and IsValid(attacker) and attacker:IsPlayer() then
        if dmg:IsBulletDamage() and L.HasPerk(attacker, "stoppingpower") then
            local vehicle = target:IsVehicle() or target:GetClass() == "gw4x_streak_aircraft"
            dmg:ScaleDamage(vehicle and L.HasPerk(attacker, "stoppingpower", true) and 1.65 or 1.4)
        elseif dmg:IsExplosionDamage() and L.HasPerk(attacker, "dangerclose") then
            local source = dmg:GetInflictor()
            local support = IsValid(source) and source:GetClass():StartWith("gw4x_streak_")
            if not support or L.HasPerk(attacker, "dangerclose", true) then dmg:ScaleDamage(1.4) end
        end
    end
    L.TryFinalStand(target, dmg)
end)

local scrambleKey = "GW4X_ScrambleStrength"
local scrambleRadius = 550
timer.Create("GW4X.Perks.Scrambler", .25, 0, function()
    if not CoDHUD_RoundActive or CoDHUD_RoundEnding then return end
    local _, players = player.Iterator()
    local scramblers = {}
    for _, ply in ipairs(players) do
        if ply:Alive() and L.HasPerk(ply, "scrambler") then
            scramblers[#scramblers+1] = {player = ply, position = ply:GetPos()}
        end
    end
    for _, ply in ipairs(players) do
        local strength = 0
        if ply:Alive() and #scramblers > 0 then
            local position, closest = ply:GetPos(), scrambleRadius^2
            for _, source in ipairs(scramblers) do
                local distance = position:DistToSqr(source.position)
                if distance < closest and CoDHUD.Factions.Relation(ply, source.player) == "enemy" then
                    closest = distance
                end
            end
            strength = math.ceil(16 * (1 - math.sqrt(closest) / scrambleRadius))
        end
        if strength ~= ply:GetNW2Int(scrambleKey, 0) then ply:SetNW2Int(scrambleKey, strength) end
    end
end)

hook.Add("GW4XRoundEnded", "GW4X.Perks.ClearScrambler", function()
    for _, ply in player.Iterator() do
        if ply:GetNW2Int(scrambleKey, 0) ~= 0 then ply:SetNW2Int(scrambleKey, 0) end
    end
end)


-- Challenge progress is server-only: the client stops here (util.AddNetworkString below doesn't exist there).
if CLIENT then return end
local progressDir="gw4x_perk_progress"
local dirty={}
file.CreateDir(progressDir)
local debugProgress=CreateConVar("gw4x_perk_debug","0",FCVAR_ARCHIVE,"Print why perk challenge progress is or isn't counted.")
local function saveProgress(ply)
 if not dirty[ply] then return end
 dirty[ply]=nil
 file.Write(ply.GW4XPerkProgressPath,util.TableToJSON(ply.GW4XPerkProgress))
end
-- Loaded on first spawn or on first use. A LAN/offline player without a SteamID64 keeps progress under "local".
local function loadProgress(ply)
 if ply.GW4XPerkProgress or ply:IsBot() then return end
 local id=ply:SteamID64()
 if not id or not id:match("^%d+$") or id=="0" then id="local" end
 local path=progressDir.."/"..id..".json"
 local stored=util.JSONToTable(file.Read(path,"DATA") or "{}") or {}
 ply.GW4XPerkProgressPath,ply.GW4XPerkProgress=path,{}
 for key,challenge in pairs(L.ProChallenges) do
  local value=math.Clamp(tonumber(stored[key]) or 0,0,challenge[1])
  ply.GW4XPerkProgress[key]=value
  if value>0 then ply:SetNW2Float("GW4X_ProProgress_"..key,value) end
 end
end
hook.Add("PlayerInitialSpawn","GW4X.Perks.LoadProgress",loadProgress)
hook.Add("PlayerDisconnected","GW4X.Perks.SaveProgress",saveProgress)
local function flush()
 for ply in pairs(dirty) do saveProgress(ply) end
end
hook.Add("ShutDown","GW4X.Perks.FlushProgress",flush)
timer.Create("GW4X.Perks.SaveProgress",5,0,flush)

util.AddNetworkString("GW4X_ProUnlocked")
util.AddNetworkString("GW4X_ResetAll")
-- Barracks Reset All: wipe this player's Pro challenge progress.
net.Receive("GW4X_ResetAll",function(_,ply)
 if (ply.GW4XResetAt or 0)>CurTime() then return end
 ply.GW4XResetAt=CurTime()+2
 hook.Run("GW4XResetAll",ply)
 loadProgress(ply)
 if not ply.GW4XPerkProgress then return end
 for key in pairs(L.ProChallenges) do ply.GW4XPerkProgress[key]=0;ply:SetNW2Float("GW4X_ProProgress_"..key,0) end
 dirty[ply]=true;saveProgress(ply)
end)

-- MW2's Pro ladder (sv_challenges.lua) for each perk, where its name differs from gw4x's.
local proLadders={oma="onemanarmy",commando="extendedmelee",steadyaim="bulletaccuracy",ninja="deadsilence",sitrep="detectexplosives"}
function L.AddProProgress(ply,id,value)
 local challenge=L.ProChallenges[id]
 if not IsValid(ply) or not ply:IsPlayer() then return end
 loadProgress(ply)
 local blocked=not challenge and "unknown challenge" or not L.HasPerk(ply,id) and "perk not equipped ("..ply:GetNW2String("GW4X_Perk_1","").."/"..ply:GetNW2String("GW4X_Perk_2","").."/"..ply:GetNW2String("GW4X_Perk_3","")..")"
  or not ply.GW4XPerkProgress and "progress not loaded" or not CoDHUD_RoundActive and "no live round"
  or CoDHUD_RoundStarting and "round countdown" or CoDHUD_RoundEnding and "round ending"
 -- Running distance is skipped: it would print four times a second.
 if debugProgress:GetBool() and not (challenge and challenge[3]) then print(("[gw4x] %s %s: %s"):format(ply:Nick(),id,blocked or "counted")) end
 if blocked then return end
 if GW4X.Challenges and GW4X.Challenges.Add then GW4X.Challenges.Add(ply,"ch_"..(proLadders[id] or id).."_pro",value) end
 local progress=ply.GW4XPerkProgress
 local old=progress[id] or 0
 if old>=challenge[1] then return end
 local updated=math.min(old+(value or 1),challenge[1])
 progress[id]=updated
 if not challenge[3] or math.floor(updated*100)~=math.floor(old*100) or updated==challenge[1] then
  ply:SetNW2Float("GW4X_ProProgress_"..id,updated)
 end
 if updated==challenge[1] and not ply:IsBot() then
  net.Start("GW4X_ProUnlocked")
  net.WriteString(id)
  net.Send(ply)
 end
 dirty[ply]=true
end

local milesPerUnit=.0254/1609.344
timer.Create("GW4X.Perks.RunningProgress",.25,0,function()
 for _,ply in player.Iterator() do
  local position=ply:GetPos()
  local previous=ply.GW4XPerkRunPosition
  ply.GW4XPerkRunPosition=position
  local running=ply:Alive() and ply:OnGround() and not ply:InVehicle()
   and ply:GetMoveType()==MOVETYPE_WALK and ply:GetVelocity():Length2D()>=ply:GetWalkSpeed()*.9
  if previous and running then
   local distance=(position-previous):Length2D()
   if distance>0 and distance<=math.max(ply:GetRunSpeed(),ply:GetVelocity():Length2D())*.44 then
    local miles=distance*milesPerUnit
    L.AddProProgress(ply,"marathon",miles)
    L.AddProProgress(ply,"lightweight",miles)
   end
  end
 end
end)
hook.Add("PlayerSpawn","GW4X.Perks.ResetRun",function(ply) ply.GW4XPerkRunPosition=nil end)

hook.Add("EntityTakeDamage","GW4X.Perks.TrackChallengeDamage",function(target,damage)
 local ply=damage:GetAttacker()
 if not IsValid(ply) or not ply:IsPlayer() or not ply.GW4XPerkProgress
  or not (target:IsPlayer() or target:IsNPC() or target:IsNextBot()) then return end
 local source=damage:GetInflictor()
 local weapon=IsValid(source) and source:IsWeapon() and source or ply:GetActiveWeapon()
 local melee=damage:IsDamageType(DMG_SLASH) or damage:IsDamageType(DMG_CLUB)
 local quickknife=IsValid(source) and source:GetClass()=="weapon_gw4x_quickknife"
 local thrownKnife=IsValid(source) and source.GetEquipmentKind and source:GetEquipmentKind()=="throwing_knife"
 local bullet=damage:IsBulletDamage()
 local aiming=IsValid(weapon) and IW4 and IW4.Weapons and IW4.Weapons.IsAiming(weapon)
 target.GW4XProDamage={
  ply=ply,time=CurTime(),explosive=damage:IsExplosionDamage(),melee=(quickknife or melee) and not thrownKnife,
  hip=bullet and not aiming,close=ply:GetPos():DistToSqr(target:GetPos())<=400^2,
  bling=bullet and IsValid(weapon) and (weapon.GW4XLoadoutAttachmentCount or 0)>=2,
  down=ply:GetNW2Bool("IW4LastStand",false)
 }
end)
local function challengeKill(victim,ply)
 local hit=victim.GW4XProDamage
 victim.GW4XProDamage=nil
 if victim==ply or not IsValid(ply) or not ply:IsPlayer() then return end
 local blocked=(not hit or hit.ply~=ply) and "no damage record" or CurTime()-hit.time>.25 and "damage too old"
  or CoDHUD.Factions.Relation(ply,victim)~="enemy" and "victim is "..CoDHUD.Factions.Relation(ply,victim)
 if debugProgress:GetBool() and blocked then print(("[gw4x] %s killed %s: not counted, %s"):format(ply:Nick(),tostring(victim),blocked)) end
 if blocked then return end
 for _,id in ipairs({"sleightofhand","oma","stoppingpower"}) do L.AddProProgress(ply,id) end
 if hit.bling then L.AddProProgress(ply,"bling") end
 if hit.explosive then L.AddProProgress(ply,"dangerclose") end
 if hit.melee then L.AddProProgress(ply,"commando") end
 if hit.hip then L.AddProProgress(ply,"steadyaim") end
 if hit.close then L.AddProProgress(ply,"scrambler");L.AddProProgress(ply,"ninja") end
 if hit.down then L.AddProProgress(ply,"laststand") end
end
hook.Add("PlayerDeath","GW4X.Perks.ChallengeKill",function(victim,_,attacker) challengeKill(victim,attacker) end)
hook.Add("OnNPCKilled","GW4X.Perks.ChallengeKill",challengeKill)
hook.Add("PostEntityTakeDamage","GW4X.Perks.ChallengeNextBot",function(victim,damage,took)
 if took and victim:IsNextBot() and victim:Health()<=0 then challengeKill(victim,damage:GetAttacker()) end
end)

function L.EquipmentDestroyed(ply,equipment)
 if not L.HasPerk(ply,"sitrep") then return end
 local owner=equipment.GW4XThrower or equipment:GetOwner()
 if IsValid(owner) and owner~=ply and CoDHUD.Factions.Relation(ply,owner)=="enemy"
  and ply:GetPos():DistToSqr(equipment:GetPos())<=1100^2 then L.AddProProgress(ply,"sitrep") end
end
