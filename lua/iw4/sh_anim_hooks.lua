local IW4 = IW4

local ACT_INVALID = ACT_INVALID
local CLIENT = CLIENT
local IsValid = IsValid
local SERVER = SERVER
local bit_band = bit.band
local bit_bor = bit.bor
local bit_lshift = bit.lshift
local ipairs = ipairs
local isfunction = isfunction
local math_atan2 = math.atan2
local math_deg = math.deg
local math_floor = math.floor
local math_NormalizeAngle = math.NormalizeAngle
local math_random = math.random
local player_Iterator = player.Iterator

local Anim = IW4.Anim
local Weapons = IW4.Weapons
local FLOAT = IW4.STATE_FLOAT
local EVENT = Anim.EVENT
local INDEX = Anim.INDEX
local ANIM_TYPE = Anim.ANIM_TYPE

local REFERENCE_ANIM = 1
local GRENADE_HOLD = 3
local GRENADE_THROW = 1.5

local sequences = {}

local function SequenceCache(ply)
    local key = ply:GetModel() .. "#" .. ply:GetSequenceCount()
    local cache = sequences[key]
    if cache == nil then
        cache = {}
        sequences[key] = cache
    end
    return cache
end

function Anim.Sequence(ply, index)
    if index == 0 then return -1 end
    local cache = SequenceCache(ply)
    local seq = cache[index]
    if seq == nil then
        local info = Anim.Info(index)
        seq = info and ply:LookupSequence(info.name) or -1
        cache[index] = seq
    end
    return seq
end

function Anim.HasAnimations(ply)
    return Anim.Sequence(ply, REFERENCE_ANIM) >= 0
end

function Anim.Drives(ply)
    return Anim.Active(ply) and Anim.HasAnimations(ply)
end

local function Predicting(ply)
    return SERVER or ply == LocalPlayer()
end

local function DeadBody(ply)
    return not ply:Alive() and Anim.Enabled() and IW4.Enabled()
end

local function ClientUpdate(ply)
    local update = Anim.ClientUpdate
    return update ~= nil and update(ply)
end

hook.Add("CalcMainActivity", "IW4Anim_CalcMainActivity", function(ply)
    if CLIENT then ClientUpdate(ply) end
    if not Anim.Drives(ply) then return end
    local seq = Anim.Sequence(ply, bit_band(ply:GetDTFloat(FLOAT.legsAnim), INDEX))
    if seq < 0 then return end
    return ACT_INVALID, seq
end)

hook.Add("UpdateAnimation", "IW4Anim_UpdateAnimation", function(ply)
    if CLIENT then
        if not ClientUpdate(ply) then return end
        GAMEMODE:GrabEarAnimation(ply)
        GAMEMODE:MouthMoveAnimation(ply)
        return true
    end
    if not Anim.Drives(ply) then return end
    ply:SetPlaybackRate(1)
    return true
end)

local GENERIC_EVENTS = {
    [PLAYERANIMEVENT_ATTACK_PRIMARY] = EVENT.FIREWEAPON,
    [PLAYERANIMEVENT_ATTACK_SECONDARY] = EVENT.FIREWEAPON,
    [PLAYERANIMEVENT_ATTACK_GRENADE] = EVENT.FIREWEAPON,
    [PLAYERANIMEVENT_RELOAD] = EVENT.RELOAD
}
local SWALLOWED_EVENTS = {
    [PLAYERANIMEVENT_JUMP] = true,
    [PLAYERANIMEVENT_RELOAD_LOOP] = true,
    [PLAYERANIMEVENT_RELOAD_END] = true,
    [PLAYERANIMEVENT_CANCEL_RELOAD] = true
}

hook.Add("DoAnimationEvent", "IW4Anim_DoAnimationEvent", function(ply, event)
    if not Anim.Drives(ply) then return end
    if SWALLOWED_EVENTS[event] then return ACT_INVALID end
    local mw2 = GENERIC_EVENTS[event]
    if mw2 == nil then return end
    if Predicting(ply) then Anim.Event(ply, mw2, false, true) end
    return ACT_INVALID
end)

local DROP_REPEAT = 1

hook.Add("PlayerSwitchWeapon", "IW4Anim_DropWeapon", function(ply, old, new)
    if not IsValid(old) or not Anim.Drives(ply) or not Predicting(ply) then return end
    if IW4.Pmove.SwitchBlocked(ply, new) then return end
    local now = CurTime()
    local droppedAt = ply.IW4DropAt
    local repeated = ply.IW4DropTarget == new and droppedAt ~= nil and now > droppedAt
    if repeated and now < droppedAt + DROP_REPEAT then return end
    ply.IW4DropTarget, ply.IW4DropAt = new, now
    Anim.Event(ply, EVENT.DROPWEAPON, false, true)
end)

hook.Add("Think", "IW4Anim_EndNoclipLayer", function()
    for _, ply in player_Iterator() do
        if ply.m_bWasNoclipping and (ply:GetMoveType() ~= MOVETYPE_NOCLIP or ply:InVehicle()) then
            ply.m_bWasNoclipping = nil
            ply:AnimResetGestureSlot(GESTURE_SLOT_CUSTOM)
            if CLIENT then ply:SetIK(true) end
        end
    end
end)

local function MeleeEvent(ply, wep)
    local animType = Anim.WeaponInfo(ply, wep)
    if animType == ANIM_TYPE.riotshield then return EVENT.MELEEATTACK end
    if Weapons.IsLunging(wep) then return EVENT.KNIFE_MELEE_CHARGE end
    return EVENT.KNIFE_MELEE
end

local function MWBaseEvent(wep, owner, anim)
    local holdTypes = wep.HoldTypes
    local current = holdTypes and holdTypes[wep:GetCurrentHoldType()]
    if current == nil or anim == 0 then return end
    if anim == current.Attack then return EVENT.FIREWEAPON end
    if anim == current.Reload then return EVENT.RELOAD end
    if anim == current.Melee then return MeleeEvent(owner, wep) end
end

local function WrapGesture(original)
    return function(self, slot, anim)
        local owner = self:GetOwner()
        if not IsValid(owner) or not owner:IsPlayer() then return original(self, slot, anim) end
        if DeadBody(owner) then return end
        if not Anim.Drives(owner) then return original(self, slot, anim) end
        local event = MWBaseEvent(self, owner, anim)
        if event ~= nil and Predicting(owner) then Anim.Event(owner, event, false, true) end
    end
end

local wrappedBases = {}

local function WrapEntity(ent)
    if not IsValid(ent) or not ent:IsWeapon() then return end
    for _, pair in pairs(wrappedBases) do
        if ent.PlayerGesture == pair.original then
            ent.PlayerGesture = pair.wrapper
            return
        end
    end
end

local function WrapBaseTable(baseName, base)
    if base == nil or not isfunction(base.PlayerGesture) then return end
    local pair = wrappedBases[baseName]
    if pair == nil or base.PlayerGesture ~= pair.wrapper then
        pair = {original = base.PlayerGesture, wrapper = WrapGesture(base.PlayerGesture)}
        wrappedBases[baseName] = pair
    end
    for _, entry in ipairs(weapons.GetList()) do
        local stored = weapons.GetStored(entry.ClassName)
        if stored ~= nil and stored.PlayerGesture == pair.original then
            stored.PlayerGesture = pair.wrapper
        end
    end
    base.PlayerGesture = pair.wrapper
end

local function WrapMWBase()
    WrapBaseTable("mg_base", weapons.GetStored("mg_base"))
    WrapBaseTable("mwc_base", weapons.GetStored("mwc_base"))
    for _, ent in ents.Iterator() do WrapEntity(ent) end
end

hook.Add("InitPostEntity", "IW4Anim_WrapMWBase", WrapMWBase)
hook.Add("OnReloaded", "IW4Anim_WrapMWBase", WrapMWBase)
hook.Add("OnEntityCreated", "IW4Anim_WrapMWBase", function(ent)
    timer.Simple(0, function() WrapEntity(ent) end)
end)

if CLIENT then
    local function Receiver()
        local slot = net.ReadUInt(2)
        local anim = net.ReadInt(12)
        local ply = net.ReadEntity()
        if not IsValid(ply) or Anim.Drives(ply) or DeadBody(ply) then return end
        ply:AnimRestartGesture(slot, anim, true)
    end

    local function WrapReceiver()
        local receivers = rawget(net, "Receivers")
        if receivers == nil then return end
        if receivers.mgbase_tpanim ~= nil then
            receivers.mgbase_tpanim = Receiver
        end
        if receivers.mwc_tpanim ~= nil then
            receivers.mwc_tpanim = Receiver
        end
    end

    hook.Add("InitPostEntity", "IW4Anim_WrapMWBaseReceiver", WrapReceiver)
    hook.Add("OnReloaded", "IW4Anim_WrapMWBaseReceiver", WrapReceiver)
end

if SERVER then
    local PMF = IW4.PMF
    local HasFlag = IW4.HasFlag
    local DAMAGE_BULLET = 0
    local DAMAGE_EXPLOSION_LIGHT = 1
    local DAMAGE_EXPLOSION = 2
    local FRAG_CLOSE_SQR = 80 * 80
    local HIT_TORSO = 0
    local HIT_FRONT = 0
    local HIT_LEFT = 1
    local HIT_RIGHT = 2
    local HIT_BACK = 3
    local FACING_DOT_SQR = 0.4998490214347839
    local HIT_LOCATIONS = {
        [HITGROUP_HEAD] = 1,
        [HITGROUP_CHEST] = 2,
        [HITGROUP_LEFTLEG] = 3,
        [HITGROUP_RIGHTLEG] = 3
    }

    local function DamageWeapon(attacker, inflictor)
        if IsValid(inflictor) and inflictor:IsWeapon() then return inflictor end
        if IsValid(attacker) and attacker:IsPlayer() then return attacker:GetActiveWeapon() end
    end

    local function IsFrag(attacker, inflictor)
        if not IsValid(inflictor) or inflictor:IsPlayer() then return false end
        local held = inflictor:IsWeapon() and IsValid(attacker) and attacker:IsPlayer()
        local animType = held and Anim.WeaponInfo(attacker, inflictor) or nil
        if animType == ANIM_TYPE.grenade then return true end
        local class = inflictor:GetClass()
        return class:find("grenade", 1, true) ~= nil or class:find("frag", 1, true) ~= nil
    end

    local function DamageType(ply, dmginfo)
        local attacker, inflictor = dmginfo:GetAttacker(), dmginfo:GetInflictor()
        if IsFrag(attacker, inflictor) then
            return inflictor:GetPos():DistToSqr(ply:GetPos()) < FRAG_CLOSE_SQR and DAMAGE_EXPLOSION or DAMAGE_EXPLOSION_LIGHT
        end
        if dmginfo:IsExplosionDamage() then return DAMAGE_EXPLOSION end
        local weapon = DamageWeapon(attacker, inflictor)
        if IsValid(weapon) and weapon:IsWeapon() then
            local _, weaponClass = Anim.WeaponInfo(attacker, weapon)
            if weaponClass == Anim.WEAPON_CLASS.spread then return DAMAGE_EXPLOSION_LIGHT end
        end
        return DAMAGE_BULLET
    end

    local function HitDirection(ply, dmginfo)
        local direction = dmginfo:GetDamageForce()
        if direction:IsZero() then
            local attacker = dmginfo:GetAttacker()
            if not IsValid(attacker) then return HIT_FRONT end
            direction = ply:GetPos() - attacker:GetPos()
        end
        direction.z = 0
        if direction:IsZero() then return HIT_FRONT end
        direction:Normalize()
        local forward = ply:EyeAngles():Forward()
        local dot = direction.x * forward.x + direction.y * forward.y
        if dot * dot >= FACING_DOT_SQR then return dot >= 0 and HIT_BACK or HIT_FRONT end
        if forward.x * direction.y - forward.y * direction.x <= 0 then return HIT_LEFT end
        return HIT_RIGHT
    end

    local function FallsStraightAway(ply)
        if not ply:OnGround() or ply:GetMoveType() == MOVETYPE_LADDER then return true end
        local flags = IW4.GetFlags(ply)
        return HasFlag(flags, PMF.LADDER) or HasFlag(flags, PMF.MANTLE)
    end

    local EXPLOSION_DEATHS = IW4.ANIM_DATA.explosionDeaths
    local DEATH_EXTENTS = IW4.ANIM_DATA.deathExtents
    local MOVETYPE = Anim.MOVETYPE
    local RUN_MOVETYPES = bit_bor(bit_lshift(1, MOVETYPE.RUN), bit_lshift(1, MOVETYPE.RUNBK),
        bit_lshift(1, MOVETYPE.RUNCR), bit_lshift(1, MOVETYPE.RUNCRBK), bit_lshift(1, MOVETYPE.SPRINT))
    local STEP_UP = Vector(0, 0, 18)
    local BODY_RADIUS = 8
    local BODY_HEIGHT = 40
    local bodyTrace = {
        mask = MASK_PLAYERSOLID,
        mins = Vector(-BODY_RADIUS, -BODY_RADIUS, 0),
        maxs = Vector(BODY_RADIUS, BODY_RADIUS, BODY_HEIGHT),
        output = {}
    }

    local function Running(ply)
        local lo = Anim.GetCondition(ply, Anim.COND.MOVETYPE)
        return bit_band(lo, RUN_MOVETYPES) ~= 0
    end

    local function BodyYaw(ply)
        local pose = Anim.PeekPose(ply)
        return pose ~= nil and pose.legsYaw or ply:EyeAngles().y
    end

    local function BlastYaw(ply, dmginfo)
        local direction = dmginfo:GetDamageForce()
        if direction.x == 0 and direction.y == 0 then
            local inflictor = dmginfo:GetInflictor()
            local source = IsValid(inflictor) and inflictor ~= ply and inflictor:GetPos() or dmginfo:GetDamagePosition()
            direction = ply:GetPos() - source
        end
        if direction.x == 0 and direction.y == 0 then return nil end
        return math_NormalizeAngle(math_deg(math_atan2(direction.y, direction.x)) - BodyYaw(ply))
    end

    local function Quadrant(yaw)
        if yaw > 135 or yaw <= -135 then return "front" end
        if yaw > 45 then return "right" end
        if yaw > -45 then return "back" end
        return "left"
    end

    local function Fits(ply, anim)
        local points = DEATH_EXTENTS ~= nil and DEATH_EXTENTS[anim] or nil
        if points == nil then return true end
        local yaw = Angle(0, BodyYaw(ply), 0)
        local forward, right = yaw:Forward(), yaw:Right()
        local scale = ply:GetModelScale()
        local start = ply:GetPos() + STEP_UP
        bodyTrace.start = start
        bodyTrace.filter = ply
        for i = 1, #points, 2 do
            bodyTrace.endpos = start + forward * (points[i] * scale) - right * (points[i + 1] * scale)
            util.TraceHull(bodyTrace)
            if bodyTrace.output.Hit then return false end
        end
        return true
    end

    local function ExplosionDeath(ply, dmginfo)
        if not IW4.Setting("iw4_explosion_deaths") or EXPLOSION_DEATHS == nil then return false end
        if not dmginfo:IsExplosionDamage() and not IsFrag(dmginfo:GetAttacker(), dmginfo:GetInflictor()) then return false end
        if HasFlag(IW4.GetFlags(ply), PMF.PRONE) or IW4.InLastStand(ply) then return false end
        local yaw = BlastYaw(ply, dmginfo)
        if yaw == nil then return false end
        local clips = EXPLOSION_DEATHS[Running(ply) and "run" or "stand"][Quadrant(yaw)]
        local clip = clips[math_random(#clips)]
        if not Fits(ply, clip.anim) or Anim.Sequence(ply, clip.anim) < 0 then return false end
        Anim.PlayDeath(ply, clip.anim)
        return true
    end

    hook.Add("DoPlayerDeath", "IW4Anim_Death", function(ply, _, dmginfo)
        if not Anim.Enabled() or not IW4.Enabled() or ply:InVehicle() or not Anim.HasAnimations(ply) then return end
        if FallsStraightAway(ply) then
            Anim.Reset(ply)
            return
        end
        if ExplosionDeath(ply, dmginfo) then return end
        Anim.Death(ply, DamageType(ply, dmginfo), HIT_LOCATIONS[ply:LastHitGroup()] or HIT_TORSO, HitDirection(ply, dmginfo))
        if not Fits(ply, bit_band(Anim.GetLegs(ply), INDEX)) then Anim.Reset(ply) end
    end)

    local function DamageDirection(ply, dmginfo)
        if dmginfo:IsFallDamage() then return nil end
        local force = dmginfo:GetDamageForce()
        if not force:IsZero() then return force end
        local attacker = dmginfo:GetAttacker()
        if not IsValid(attacker) or attacker == ply then return nil end
        return ply:GetPos() - attacker:GetPos()
    end

    hook.Add("PostEntityTakeDamage", "IW4Anim_DamageTimer", function(ent, dmginfo, took)
        if not took or not ent:IsPlayer() or not IW4.ShouldSimulate(ent) then return end
        local damage = math_floor(dmginfo:GetDamage())
        if damage <= 0 then return end
        Anim.Damaged(ent, damage, DamageDirection(ent, dmginfo))
    end)
end

IW4DynaBaseGrenade = IW4DynaBaseGrenade or {}

function IW4DynaBaseGrenade.PlayPullPin(ply)
    if not IsValid(ply) or not Anim.Drives(ply) then return false end
    Anim.SetWeaponOverride(ply, "grenade", "grenade", GRENADE_HOLD)
    return true
end

function IW4DynaBaseGrenade.PlayThrow(ply)
    if not IsValid(ply) or not Anim.Drives(ply) then return false end
    Anim.SetWeaponOverride(ply, "grenade", "grenade", GRENADE_THROW)
    if Predicting(ply) then Anim.Event(ply, EVENT.FIREWEAPON, false, true) end
    return true
end

hook.Add("MWC_OffhandState", "IW4Anim_Offhand", function(ply, _, _, state)
    local offhand = _G.mwc_offhand
    if offhand == nil or state ~= offhand.STATE_FIRE or not IsValid(ply) or not Anim.Drives(ply) then return end
    if Predicting(ply) then Anim.Event(ply, EVENT.FIREWEAPON, false, true) end
end)
