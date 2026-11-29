local IW4 = IW4

local bit_bor = bit.bor
local math_floor = math.floor
local math_max = math.max
local math_min = math.min

local PMF = IW4.PMF
local INT = IW4.STATE_INT
local HasFlag = IW4.HasFlag

local SCALE_STAND = 0.30000001
local SCALE_DUCKED = 0.15000001
local SCALE_PRONE = 0.02
local KNOCKBACK_MAX = 60
local G_KNOCKBACK = 1000
local KNOCKBACK_MASS = 250
local KNOCKBACK_TIME_MIN = 50
local KNOCKBACK_TIME_MAX = 200

local function Applies(ent)
    return ent:IsPlayer() and IW4.ShouldSimulate(ent) and IW4.Setting("iw4_no_bullet_pushback")
end

local function StanceScale(flags)
    if HasFlag(flags, PMF.PRONE) then return SCALE_PRONE end
    if HasFlag(flags, PMF.DUCKED) then return SCALE_DUCKED end
    return SCALE_STAND
end

local function Knockback(ply, dmg)
    local damage = math_floor(dmg:GetDamage())
    if damage <= 0 then return end
    local force = dmg:GetDamageForce()
    if force:IsZero() then return end

    local flags = IW4.GetFlags(ply)
    local knockback = math_min(math_floor(damage * StanceScale(flags)), KNOCKBACK_MAX)
    if knockback == 0 then return end

    ply:SetVelocity(force:GetNormalized() * (G_KNOCKBACK * knockback / KNOCKBACK_MASS))
    if ply:GetDTInt(INT.pmTime) ~= 0 then return end
    ply:SetDTInt(INT.pmTime, math_min(math_max(knockback + knockback, KNOCKBACK_TIME_MIN), KNOCKBACK_TIME_MAX))
    ply:SetDTInt(INT.flags, bit_bor(flags, PMF.KNOCKBACK))
end

hook.Add("EntityTakeDamage", "IW4_Knockback", function(ent)
    if ent.IW4KnockbackPending then
        ent.IW4KnockbackPending = nil
        ent:RemoveEFlags(EFL_NO_DAMAGE_FORCES)
    end
    if not Applies(ent) or ent:IsEFlagSet(EFL_NO_DAMAGE_FORCES) then return end
    ent:AddEFlags(EFL_NO_DAMAGE_FORCES)
    ent.IW4KnockbackPending = true
end)

hook.Add("PostEntityTakeDamage", "IW4_Knockback", function(ent, dmg, took)
    if not ent.IW4KnockbackPending then return end
    ent.IW4KnockbackPending = nil
    ent:RemoveEFlags(EFL_NO_DAMAGE_FORCES)
    if took and ent:Alive() then Knockback(ent, dmg) end
end)
