local IW4 = IW4

local IsValid = IsValid
local bit_band = bit.band
local math_atan2 = math.atan2
local math_deg = math.deg
local math_floor = math.floor
local math_min = math.min
local pairs = pairs

local MAX_COUNT = 127
local YAW_BYTES = 256
local WORLD_DAMAGE = bit.bor(DMG_FALL, DMG_DROWN, DMG_POISON, DMG_RADIATION, DMG_NERVEGAS, DMG_PARALYZE, DMG_DROWNRECOVER)

util.AddNetworkString("IW4_DamageDirection")

local pending = {}

local function IsCharacter(ent)
    return ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()
end

local function FromWorld(victim, dmg)
    if bit_band(dmg:GetDamageType(), WORLD_DAMAGE) ~= 0 then return true end
    if not dmg:GetDamageForce():IsZero() then return false end
    local attacker = dmg:GetAttacker()
    return not IsValid(attacker) or attacker == victim or not IsCharacter(attacker)
end

local function Direction(victim, dmg)
    local dir = dmg:GetDamageForce()
    if not dir:IsZero() then return dir end
    local source = dmg:GetInflictor()
    if not IsValid(source) or source == victim then source = dmg:GetAttacker() end
    if not IsValid(source) or source == victim then return nil end
    return victim:WorldSpaceCenter() - source:WorldSpaceCenter()
end

hook.Add("PostEntityTakeDamage", "IW4_DamageDirection", function(victim, dmg, took)
    if not took or not victim:IsPlayer() or not victim:Alive() or not IW4.Enabled() then return end
    local damage = dmg:GetDamage()
    if damage <= 0 then return end
    local entry = pending[victim]
    if entry == nil then
        entry = {damage = 0}
        pending[victim] = entry
    end
    entry.damage = entry.damage + damage
    entry.dir = not FromWorld(victim, dmg) and Direction(victim, dmg) or nil
end)

local function YawByte(dir)
    local yaw = math_deg(math_atan2(dir.y, dir.x))
    if yaw < 0 then yaw = yaw + 360 end
    return math_floor(yaw / 360 * YAW_BYTES) % YAW_BYTES
end

hook.Add("Tick", "IW4_DamageDirection", function()
    for victim, entry in pairs(pending) do
        pending[victim] = nil
        if IsValid(victim) and victim:Alive() and entry.dir ~= nil then
            local maxHealth = victim:GetMaxHealth()
            local count = maxHealth > 0 and math_min(math_floor(100 * math_floor(entry.damage) / maxHealth), MAX_COUNT) or 0
            if count > 0 then
                net.Start("IW4_DamageDirection")
                net.WriteUInt(YawByte(entry.dir), 8)
                net.Send(victim)
            end
        end
    end
end)
