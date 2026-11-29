local IW4 = IW4

local ipairs = ipairs

local Shellshock = {}
IW4.Shellshock = Shellshock

local SHOCKS = IW4.SHOCK_DATA or {}
local MOVEMENT_SCALE = 0.4000000059604645
local NW_INDEX, NW_TIME, NW_DURATION = "IW4ShockIndex", "IW4ShockTime", "IW4ShockDuration"
local SCREEN_FLASHED = "flashed"
local FLASHBANG = "flashbang_mp"

local byName = {}
for index, shock in ipairs(SHOCKS) do
    shock.index = index
    shock.flashed = shock.screenType == SCREEN_FLASHED
    byName[shock.name] = shock
end

Shellshock.MOVEMENT_SCALE = MOVEMENT_SCALE

function Shellshock.Get(ply)
    local shock = SHOCKS[ply:GetNW2Int(NW_INDEX, 0)]
    if shock == nil then return nil, 0, 0 end
    return shock, ply:GetNW2Int(NW_TIME, 0), ply:GetNW2Int(NW_DURATION, 0)
end

function Shellshock.Active(ply, now)
    local shock, start, duration = Shellshock.Get(ply)
    return shock ~= nil and now <= start + duration
end

function Shellshock.SlowsMovement(ply, now)
    local shock, start, duration = Shellshock.Get(ply)
    return shock ~= nil and shock.movement and now <= start + duration
end

function Shellshock.FlashedTime(ply, now)
    local shock, start, duration = Shellshock.Get(ply)
    if shock == nil or not shock.flashed then return 0 end
    local remaining = start + duration - now
    return remaining > 0 and remaining or 0
end

if CLIENT then return end

local math_floor = math.floor
local bit_band = bit.band

local MAX_DURATION = 60000
local TRUNCATE_EPSILON = 9.313225746154785e-10
local DAMAGE_THRESHOLD = 10
local ON_DAMAGE_SHOCK = "frag_grenade_mp"
local ON_DAMAGE_SECONDS = 0.5

function Shellshock.Start(ply, name, seconds)
    local shock = byName[name]
    local ms = math_floor(seconds * 1000 + TRUNCATE_EPSILON)
    if shock == nil or ms < 0 or ms > MAX_DURATION then return false end
    local now = IW4.Now()
    ply:SetNW2Int(NW_INDEX, shock.index)
    ply:SetNW2Int(NW_TIME, now)
    ply:SetNW2Int(NW_DURATION, ms)
    if name == FLASHBANG then ply.IW4FlashEndTime = now + ms end
    if ply:Alive() then
        local Anim = IW4.Anim
        if Anim ~= nil and Anim.Drives ~= nil and Anim.Drives(ply) then Anim.Event(ply, Anim.EVENT.SHELLSHOCK, false, true) end
    end
    return true
end

function Shellshock.Stop(ply)
    ply:SetNW2Int(NW_INDEX, 0)
    ply:SetNW2Int(NW_TIME, 0)
    ply:SetNW2Int(NW_DURATION, 0)
    ply.IW4FlashEndTime = nil
end

function Shellshock.Flashbanged(ply)
    local ends = ply.IW4FlashEndTime
    return ends ~= nil and IW4.Now() < ends
end

local function Enabled()
    return IW4.Enabled() and IW4.Setting("iw4_shellshock")
end

local function Explosive(dmg)
    return dmg:IsExplosionDamage() or bit_band(dmg:GetDamageType(), DMG_BLAST_SURFACE) ~= 0
end

hook.Add("PostEntityTakeDamage", "IW4_Shellshock", function(victim, dmg, took)
    if not victim:IsPlayer() then return end
    if IW4.Enabled() and dmg:IsExplosionDamage() then victim:SetDSP(0, false) end
    if not took or not victim:Alive() or not Enabled() then return end
    if not Explosive(dmg) or dmg:GetDamage() <= DAMAGE_THRESHOLD then return end
    if Shellshock.Flashbanged(victim) then return end
    if IW4.HasPerk(victim, "_specialty_blastshield") or hook.Run("IW4_ShellshockOnDamage", victim, dmg) == false then return end
    Shellshock.Start(victim, ON_DAMAGE_SHOCK, ON_DAMAGE_SECONDS)
end)

hook.Add("PlayerSpawn", "IW4_Shellshock", Shellshock.Stop)
