local IW4 = IW4

local bit_band = bit.band
local bit_bnot = bit.bnot
local bit_bor = bit.bor
local bit_lshift = bit.lshift
local IsValid = IsValid
local isfunction = isfunction
local isstring = isstring
local math_atan2 = math.atan2
local math_ceil = math.ceil
local math_deg = math.deg
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_NormalizeAngle = math.NormalizeAngle
local math_sqrt = math.sqrt
local string_find = string.find
local string_lower = string.lower
local unpack = unpack
local util_SharedRandom = util.SharedRandom

local DATA = IW4.ANIM_DATA
local ANIMS = DATA.anims
local lastStandClips = {}
for index, clip in ipairs(ANIMS) do
    if clip.name == "pb_laststand_idle" then lastStandClips.idle = index end
    if clip.name == "pt_laststand_pullout_pose" then lastStandClips.draw = index end
    if clip.name == "pb_laststand_death" then lastStandClips.death = index end
end
local PMF = IW4.PMF
local DVAR = IW4.DVAR
local VIEW = IW4.VIEW_HEIGHT
local FLOAT = IW4.STATE_FLOAT
local INT = IW4.STATE_INT
local HasFlag = IW4.HasFlag
local Weapons = IW4.Weapons

local Anim = IW4.Anim or {}
IW4.Anim = Anim

local TOGGLE = 0x200
local INDEX = 0x1FF
local NO_ANIM_TIMER = 50

local BODY = {LEGS = 1, TORSO = 2, BOTH = 3}
local FLAG = {
    LADDER_RATE = 0x2,
    FIRE = 0x8,
    STRAFE_LEFT = 0x10,
    STRAFE_RIGHT = 0x20,
    NO_RATE = 0x40,
    LOOP = 0x80,
    KNIFE = 0x100
}
local COND = {
    PLAYERANIMTYPE = 0,
    WEAPONCLASS = 1,
    MOUNTED = 2,
    MOVETYPE = 3,
    CROUCHING = 4,
    FIRING = 5,
    WEAPON_POSITION = 6,
    STRAFING = 7,
    PERK = 8,
    DAMAGETYPE = 9,
    HITLOCATION = 10,
    HITDIRECTION = 11,
    AKIMBO = 12,
    DIVEDIRECTION = 13,
    RIOTSHIELDNEXT = 14,
    PLAYERANIMTYPEPRIMARY = 15,
    FASTMANTLE = 16,
    SCRIPTED = 17
}
local COND_COUNT = 18
local MASK_COND = {[0] = true, [1] = true, [3] = true, [15] = true}
local MOVETYPE = {
    IDLE = 1,
    IDLECR = 2,
    IDLEPRONE = 3,
    WALK = 4,
    RUN = 10,
    RUNBK = 11,
    RUNCR = 12,
    RUNCRBK = 13,
    TURNRIGHT = 14,
    TURNLEFT = 15,
    TURNRIGHTCR = 16,
    TURNLEFTCR = 17,
    CLIMBUP = 18,
    CLIMBDOWN = 19,
    SPRINT = 20,
    MANTLE_ROOT = 21,
    FLINCH_FORWARD = 32,
    STUMBLE_SPRINT_FORWARD = 42,
    IDLELASTSTAND = 51
}
local EVENT = {
    PAIN = 0,
    DEATH = 1,
    FIREWEAPON = 2,
    JUMP = 3,
    JUMPBK = 4,
    LAND = 5,
    DROPWEAPON = 6,
    RAISEWEAPON = 7,
    CLIMBMOUNT = 8,
    CLIMBDISMOUNT = 9,
    RELOAD = 10,
    CROUCH_TO_PRONE = 11,
    PRONE_TO_CROUCH = 12,
    STAND_TO_CROUCH = 13,
    CROUCH_TO_STAND = 14,
    STAND_TO_PRONE = 15,
    PRONE_TO_STAND = 16,
    MELEEATTACK = 17,
    KNIFE_MELEE = 18,
    KNIFE_MELEE_CHARGE = 19,
    SHELLSHOCK = 20,
    STUNNED = 21
}
local ANIM_TYPE = {
    none = 0,
    other = 1,
    pistol = 2,
    smg = 3,
    autorifle = 4,
    mg = 5,
    sniper = 6,
    rocketlauncher = 7,
    explosive = 8,
    grenade = 9,
    turret = 10,
    c4 = 11,
    m203 = 12,
    hold = 13,
    briefcase = 14,
    riotshield = 15,
    laptop = 16,
    throwingknife = 17
}
local WEAPON_CLASS = {
    rifle = 0,
    sniper = 1,
    mg = 2,
    smg = 3,
    spread = 4,
    pistol = 5,
    grenade = 6,
    rocketlauncher = 7,
    turret = 8,
    throwingknife = 9,
    ["non-player"] = 10,
    item = 11
}

Anim.BODY = BODY
Anim.FLAG = FLAG
Anim.COND = COND
Anim.MOVETYPE = MOVETYPE
Anim.EVENT = EVENT
Anim.ANIM_TYPE = ANIM_TYPE
Anim.WEAPON_CLASS = WEAPON_CLASS
Anim.TOGGLE = TOGGLE
Anim.INDEX = INDEX

local STANCE_STAND = 0
local STANCE_PRONE = 1
local STANCE_CROUCH = 2
local STANCE_LASTSTAND = 3
local BACKWARDS = 4
local IDLE_MOVETYPES = {[0] = MOVETYPE.IDLE, MOVETYPE.IDLEPRONE, MOVETYPE.IDLECR, MOVETYPE.IDLELASTSTAND}
local TURN_MOVETYPES = {
    [STANCE_STAND] = {MOVETYPE.TURNRIGHT, MOVETYPE.TURNLEFT},
    [STANCE_CROUCH] = {MOVETYPE.TURNRIGHTCR, MOVETYPE.TURNLEFTCR}
}
local TURN_STANCES = {[STANCE_CROUCH] = true}
local MOVING_MOVETYPES = {
    [0] = 10, 36, 4, 38, 8, 8, 8, 8, 12, 40, 6, 40, 52, 52, 52, 52,
    11, 37, 5, 39, 9, 9, 9, 9, 13, 41, 7, 41, 53, 53, 53, 53
}
local IDLE_MAX_SPEED = 120
local LADDER_ANIM_DELAY = 300
local DIRECTION_CLAMP = 90
local LADDER_DIRECTION_CLAMP = 75
local DIRECTION_MIN_SPEED = 5

local CATEGORY_TYPES = {
    {"shotgun", "other", "spread"},
    {"sniper", "sniper", "sniper"},
    {"marksman", "sniper", "sniper"},
    {"light machine", "autorifle", "mg"},
    {"lmg", "autorifle", "mg"},
    {"machine gun", "autorifle", "mg"},
    {"special", "autorifle", "mg"},
    {"submachine", "smg", "smg"},
    {"smg", "smg", "smg"},
    {"machine pistol", "smg", "smg"},
    {"pistol", "pistol", "pistol"},
    {"handgun", "pistol", "pistol"},
    {"launcher", "rocketlauncher", "rocketlauncher"},
    {"rocket", "rocketlauncher", "rocketlauncher"},
    {"shield", "riotshield", "rifle"},
    {"grenade", "grenade", "grenade"},
    {"equipment", "hold", "grenade"},
    {"rifle", "autorifle", "rifle"}
}
local HOLD_TYPES = {
    pistol = {"pistol", "pistol"},
    revolver = {"pistol", "pistol"},
    duel = {"pistol", "pistol"},
    smg = {"smg", "smg"},
    ar2 = {"autorifle", "rifle"},
    rifle = {"autorifle", "rifle"},
    shotgun = {"other", "spread"},
    crossbow = {"sniper", "sniper"},
    boltaction = {"sniper", "sniper"},
    rpg = {"rocketlauncher", "rocketlauncher"},
    grenade = {"grenade", "grenade"},
    slam = {"hold", "grenade"},
    physgun = {"autorifle", "rifle"}
}
local NONE_INFO = {ANIM_TYPE.none, WEAPON_CLASS.rifle, false}
local OFFHAND_TYPES = {
    [ANIM_TYPE.grenade] = true,
    [ANIM_TYPE.hold] = true,
    [ANIM_TYPE.throwingknife] = true,
    [ANIM_TYPE.c4] = true,
    [ANIM_TYPE.explosive] = true
}

local conditions = setmetatable({}, {__mode = "k"})
local classInfo = {}
local overrides = setmetatable({}, {__mode = "k"})

local function NewConditions()
    local c = {}
    for i = 0, COND_COUNT - 1 do
        c[i] = {0, 0}
    end
    return c
end

local function Conditions(ply)
    local c = conditions[ply]
    if c == nil then
        c = NewConditions()
        conditions[ply] = c
    end
    return c
end

function Anim.SetConditionBit(ply, cond, value)
    local entry = Conditions(ply)[cond]
    if value >= 32 then
        entry[1], entry[2] = 0, bit_lshift(1, value - 32)
    else
        entry[1], entry[2] = bit_lshift(1, value), 0
    end
end

function Anim.SetConditionMask(ply, cond, lo, hi)
    local entry = Conditions(ply)[cond]
    entry[1], entry[2] = lo, hi
end

function Anim.SetConditionValue(ply, cond, value)
    local entry = Conditions(ply)[cond]
    entry[1], entry[2] = value, 0
end

function Anim.GetCondition(ply, cond)
    local entry = Conditions(ply)[cond]
    return entry[1], entry[2]
end

local function Passes(c, item)
    local conds = item.conds
    for i = 1, #conds do
        local test = conds[i]
        local index = test[1]
        local entry = c[index]
        if MASK_COND[index] then
            if bit_band(entry[1], test[2]) == 0 and bit_band(entry[2], test[3]) == 0 then return false end
        elseif entry[1] ~= test[2] then
            return false
        end
    end
    return true
end

local function FirstValidItem(ply, items)
    local c = Conditions(ply)
    for i = 1, #items do
        local item = items[i]
        if Passes(c, item) then return item end
    end
end

local function Looping(anim)
    return bit_band(ANIMS[anim].flags, FLAG.LOOP) ~= 0
end

local function Toggled(current, anim)
    return bit_bor(bit_band(bit_bnot(current), TOGGLE), anim)
end

local function PlayAnim(ps, anim, bodyPart, forceDuration, setTimer, isContinue, force)
    local duration = forceDuration
    if duration == 0 then duration = ANIMS[anim].duration + NO_ANIM_TIMER end
    local wasSet = false
    if bodyPart == BODY.LEGS or bodyPart == BODY.BOTH then
        if ps.legsTimer < NO_ANIM_TIMER or force then
            if not isContinue or bit_band(ps.legsAnim, INDEX) ~= anim then
                wasSet = true
                ps.legsAnim = Toggled(ps.legsAnim, anim)
                ps.legsAnimDuration = duration
                if setTimer then ps.legsTimer = duration end
            elseif setTimer and Looping(anim) then
                ps.legsTimer = duration
            end
        end
    end
    if bodyPart == BODY.TORSO or bodyPart == BODY.BOTH then
        local torso = bodyPart == BODY.BOTH and 0 or anim
        if ps.torsoTimer < NO_ANIM_TIMER or force then
            if isContinue and bit_band(ps.torsoAnim, INDEX) == torso then
                if setTimer and torso ~= 0 and Looping(torso) then ps.torsoTimer = duration end
            else
                ps.torsoAnim = Toggled(ps.torsoAnim, torso)
                if setTimer then ps.torsoTimer = duration end
            end
        end
    end
    return wasSet and duration or -1
end

local function PlaysLegs(bodyPart)
    return bodyPart == BODY.LEGS or bodyPart == BODY.BOTH
end

local function ExecuteCommand(ps, cmd, setTimer, isContinue, force)
    local duration = -1
    local playedLegs = false
    local firstPart, firstAnim, partDuration, secondPart, secondAnim = unpack(cmd)
    if firstPart ~= nil then
        duration = partDuration + NO_ANIM_TIMER
        local played = PlayAnim(ps, firstAnim, firstPart, duration, setTimer, isContinue, force)
        if PlaysLegs(firstPart) then playedLegs = played > -1 end
    end
    if secondPart ~= nil then
        duration = partDuration + NO_ANIM_TIMER
        local played = PlayAnim(ps, secondAnim, secondPart, duration, setTimer, isContinue, force)
        if PlaysLegs(firstPart) then playedLegs = played > -1 end
    end
    if not playedLegs then return -1 end
    return duration
end

function Anim.ScriptAnimation(ply, ps, movetype, force)
    if not ply:Alive() then return -1 end
    local items = DATA.movetypes[movetype]
    if items == nil then return -1 end
    local item = FirstValidItem(ply, items)
    if item == nil or #item.cmds == 0 then return -1 end
    Anim.SetConditionBit(ply, COND.MOVETYPE, movetype)
    local cmds = item.cmds
    local cmd = cmds[(ply:EntIndex() - 1) % #cmds + 1]
    return ExecuteCommand(ps, cmd, false, true, force) ~= -1 and 1 or 0
end

local function EventChoice(ply, ps, event, count)
    if count == 1 then return 1 end
    local roll = util_SharedRandom("IW4AnimEvent" .. event, 0, count, ps.commandTime + ply:EntIndex())
    return math_min(math_floor(roll), count - 1) + 1
end

function Anim.ScriptEvent(ply, ps, event, isContinue, force)
    if event ~= EVENT.DEATH and not ply:Alive() then return -1 end
    local items = DATA.events[event]
    if items == nil then return -1 end
    local item = FirstValidItem(ply, items)
    if item == nil or #item.cmds == 0 then return -1 end
    local cmds = item.cmds
    return ExecuteCommand(ps, cmds[EventChoice(ply, ps, event, #cmds)], true, isContinue, force)
end

local function ClassInfo(wep)
    local class = wep:GetClass()
    local info = classInfo[class]
    if info ~= nil then return info end
    local animType, weaponClass
    if isstring(wep.IW4AnimType) then
        animType = wep.IW4AnimType
        weaponClass = isstring(wep.IW4WeaponClass) and wep.IW4WeaponClass or "rifle"
    end
    if animType == nil then
        local category = string_lower(wep.SubCategory or wep.Category or "")
        for _, entry in ipairs(CATEGORY_TYPES) do
            if string_find(category, entry[1], 1, true) then
                animType, weaponClass = entry[2], entry[3]
                break
            end
        end
    end
    if animType == nil then
        local holdType = string_lower(isstring(wep.HoldType) and wep.HoldType or wep:GetHoldType() or "")
        local entry = HOLD_TYPES[holdType]
        if entry ~= nil then animType, weaponClass = entry[1], entry[2] end
    end
    info = {ANIM_TYPE[animType or "none"] or ANIM_TYPE.none, WEAPON_CLASS[weaponClass or "rifle"] or WEAPON_CLASS.rifle}
    classInfo[class] = info
    return info
end

local function Akimbo(wep)
    if isfunction(wep.IsAkimbo) then return wep:IsAkimbo() == true end
    return wep:GetHoldType() == "duel"
end

local function OffhandItem(ply)
    local offhand = _G.mwc_offhand
    if offhand == nil or offhand.PlayerItem == nil then return nil end
    return offhand.PlayerItem(ply)
end

function Anim.WeaponInfo(ply, wep)
    local item = OffhandItem(ply)
    if item ~= nil then
        return ANIM_TYPE[item.PlayerAnimType] or ANIM_TYPE.grenade, WEAPON_CLASS[item.WeaponClass] or WEAPON_CLASS.grenade, false
    end
    local override = overrides[ply]
    if override ~= nil and override.expires > CurTime() then
        return override.animType, override.weaponClass, false
    end
    if not IsValid(wep) then return NONE_INFO[1], NONE_INFO[2], NONE_INFO[3] end
    local info = ClassInfo(wep)
    return info[1], info[2], Akimbo(wep)
end

function Anim.SetWeaponOverride(ply, animType, weaponClass, duration)
    if animType == nil then
        overrides[ply] = nil
        return
    end
    overrides[ply] = {
        animType = ANIM_TYPE[animType] or ANIM_TYPE.none,
        weaponClass = WEAPON_CLASS[weaponClass] or WEAPON_CLASS.grenade,
        expires = CurTime() + duration
    }
end

local function PrimaryType(ply, wep, animType)
    if IsValid(wep) and OffhandItem(ply) ~= nil then return ClassInfo(wep)[1] end
    if not OFFHAND_TYPES[animType] then return animType end
    local previous = ply:GetPreviousWeapon()
    if not IsValid(previous) or not previous:IsWeapon() then return animType end
    return ClassInfo(previous)[1]
end

local function Firing(ply, wep)
    if not IsValid(wep) then return false end
    local state, leftState = Weapons.State(ply, wep)
    return state == Weapons.STATE.FIRING or leftState == Weapons.STATE.FIRING
end

function Anim.UpdateConditions(ply, ps)
    local wep = ply:GetActiveWeapon()
    local animType, weaponClass, akimbo = Anim.WeaponInfo(ply, wep)
    Anim.SetConditionBit(ply, COND.PLAYERANIMTYPE, animType)
    Anim.SetConditionBit(ply, COND.WEAPONCLASS, weaponClass)
    Anim.SetConditionBit(ply, COND.PLAYERANIMTYPEPRIMARY, PrimaryType(ply, wep, animType))
    Anim.SetConditionValue(ply, COND.AKIMBO, akimbo and 1 or 0)
    Anim.SetConditionValue(ply, COND.DIVEDIRECTION, 0)
    Anim.SetConditionValue(ply, COND.RIOTSHIELDNEXT, 0)
    Anim.SetConditionValue(ply, COND.WEAPON_POSITION, HasFlag(ps.flags, PMF.SIGHT_AIMING) and 1 or 0)
    Anim.SetConditionValue(ply, COND.MOUNTED, 0)
    Anim.SetConditionValue(ply, COND.CROUCHING, HasFlag(ps.flags, PMF.DUCKED) and 1 or 0)
    Anim.SetConditionValue(ply, COND.FIRING, Firing(ply, wep) and 1 or 0)
    local legs = ANIMS[bit_band(ps.legsAnim, INDEX)]
    if legs == nil then
        Anim.SetConditionValue(ply, COND.STRAFING, 0)
        return
    end
    local flags = legs.flags
    local strafing = 0
    if bit_band(flags, FLAG.STRAFE_LEFT) ~= 0 then
        strafing = 1
    elseif bit_band(flags, FLAG.STRAFE_RIGHT) ~= 0 then
        strafing = 2
    end
    Anim.SetConditionValue(ply, COND.STRAFING, strafing)
    local movetypes = legs.movetypes
    if movetypes[1] ~= 0 or movetypes[2] ~= 0 then
        Anim.SetConditionMask(ply, COND.MOVETYPE, movetypes[1], movetypes[2])
    end
end

local function StanceIndex(ps)
    local target = ps.vhTarget
    if target == VIEW.LAST_STAND then return STANCE_LASTSTAND end
    if target == VIEW.CROUCH then return STANCE_CROUCH end
    if target == VIEW.PRONE then return STANCE_PRONE end
    return STANCE_STAND
end

Anim.StanceIndex = StanceIndex

local function DamageWindow(ps, window)
    return ps.damageTimer > math_max(ps.damageDuration - window, 0)
end

local function Turn(ply, stance, now)
    if not DVAR.player_turnAnims or not TURN_STANCES[stance] then return 0 end
    return Anim.TurnCheck(Anim.Pose(ply), now)
end

local function Idle(ply, ps, stance, now)
    local flinching = DamageWindow(ps, DVAR.player_dmgtimer_flinchTime)
    local turn = Turn(ply, stance, now)
    local result
    if turn ~= 0 then
        local movetypes = TURN_MOVETYPES[stance]
        result = Anim.ScriptAnimation(ply, ps, turn == MOVETYPE.TURNRIGHT and movetypes[1] or movetypes[2], false)
        local pose = Anim.Pose(ply)
        if result > 0 and pose.turnEnd == 0 then pose.turnEnd = ps.legsAnimDuration + now end
    else
        if flinching and stance == STANCE_STAND then
            Anim.ScriptAnimation(ply, ps, MOVETYPE.FLINCH_FORWARD + ps.flinchYawAnim, false)
            return
        end
        result = Anim.ScriptAnimation(ply, ps, IDLE_MOVETYPES[stance], false)
    end
    if result >= 0 then return end
    if stance == STANCE_LASTSTAND then
        Anim.ScriptAnimation(ply, ps, MOVETYPE.IDLELASTSTAND, false)
    elseif stance == STANCE_CROUCH then
        Anim.ScriptAnimation(ply, ps, MOVETYPE.IDLECR, false)
    elseif flinching then
        Anim.ScriptAnimation(ply, ps, MOVETYPE.FLINCH_FORWARD, false)
    else
        Anim.ScriptAnimation(ply, ps, MOVETYPE.IDLE, false)
    end
end

local function SetStrafing(ply, input)
    local forward, right = input.forwardmove, input.rightmove
    local length = math_sqrt(forward * forward + right * right)
    local strafing = 0
    if length > 0 then
        local cosine = forward / length
        local limit = DVAR.player_strafeAnimCosAngle
        if cosine <= limit and cosine >= -limit then
            strafing = right > 0 and 2 or 1
        end
    end
    Anim.SetConditionValue(ply, COND.STRAFING, strafing)
end

local function Moving(ply, ps, input, stance)
    SetStrafing(ply, input)
    local walking = HasFlag(ps.flags, PMF.WALKING) or ply.m_MWCLeaning == true
    local stumbling = DamageWindow(ps, DVAR.player_dmgtimer_stumbleTime)
    local index = stance
    if HasFlag(ps.flags, PMF.BACKWARDS_RUN) then index = index + BACKWARDS end
    local movetype = MOVING_MOVETYPES[4 * index + (walking and 2 or 0) + (stumbling and 1 or 0)]
    if index == STANCE_STAND and HasFlag(ps.flags, PMF.SPRINTING) then
        movetype = stumbling and MOVETYPE.STUMBLE_SPRINT_FORWARD or MOVETYPE.SPRINT
    end
    if Anim.ScriptAnimation(ply, ps, movetype, false) < 0 then
        Anim.ScriptAnimation(ply, ps, MOVETYPE.IDLE, false)
    end
end

local function MovingWithoutInput(ply, ps, stance, xyspeed)
    if xyspeed > IDLE_MAX_SPEED then return end
    if stance ~= STANCE_STAND and Anim.ScriptAnimation(ply, ps, IDLE_MOVETYPES[stance], false) >= 0 then return end
    Anim.ScriptAnimation(ply, ps, MOVETYPE.IDLE, false)
end

function Anim.Footsteps(ply, ps, input, vel, onGround, now)
    if not ply:Alive() then return end
    local stance = StanceIndex(ps)
    if onGround then
        local xyspeed = math_sqrt(vel.x * vel.x + vel.y * vel.y)
        if xyspeed < DVAR.player_moveThreshhold then
            Idle(ply, ps, stance, now)
        elseif input.forwardmove ~= 0 or input.rightmove ~= 0 then
            Moving(ply, ps, input, stance)
        else
            MovingWithoutInput(ply, ps, stance, xyspeed)
        end
        return
    end
    if HasFlag(ps.flags, PMF.LADDER) and now - ps.jumpTime >= LADDER_ANIM_DELAY then
        Anim.ScriptAnimation(ply, ps, vel.z < 0 and MOVETYPE.CLIMBDOWN or MOVETYPE.CLIMBUP, false)
    end
end

local STANCE_EVENTS = {
    [STANCE_PRONE] = {[STANCE_CROUCH] = EVENT.PRONE_TO_CROUCH, [STANCE_STAND] = EVENT.PRONE_TO_CROUCH},
    [STANCE_STAND] = {[STANCE_CROUCH] = EVENT.STAND_TO_CROUCH, [STANCE_PRONE] = EVENT.CROUCH_TO_PRONE},
    [STANCE_CROUCH] = {[STANCE_STAND] = EVENT.CROUCH_TO_STAND, [STANCE_PRONE] = EVENT.CROUCH_TO_PRONE}
}

local FLINCH_FRONT = 0
local FLINCH_BACK = 1
local FLINCH_LEFT = 2
local FLINCH_RIGHT = 3

local function FlinchDirection(dir, viewYaw)
    if dir == nil then return FLINCH_FRONT end
    local yaw = 0
    if dir.x ~= 0 or dir.y ~= 0 then
        yaw = math_deg(math_atan2(dir.y, dir.x))
        if yaw < 0 then yaw = yaw + 360 end
    end
    if viewYaw < 0 then viewYaw = viewYaw + 360 end
    local relative = yaw - math_floor(viewYaw)
    if relative < 0 then relative = relative + 360 end
    if relative >= 315 or relative < 45 then return FLINCH_FRONT end
    if relative >= 135 and relative < 225 then return FLINCH_BACK end
    if relative < 135 then return FLINCH_LEFT end
    return FLINCH_RIGHT
end

function Anim.Damaged(ply, damage, dir)
    local ps = IW4.Pmove.ActiveState(ply)
    local timer = ps ~= nil and ps.damageTimer or ply:GetDTFloat(FLOAT.damageTimer)
    timer = timer + math_floor(DVAR.player_dmgtimer_timePerPoint * damage)
    if timer > DVAR.player_dmgtimer_maxTime then timer = math_floor(DVAR.player_dmgtimer_maxTime) end
    local flinch = FlinchDirection(dir, ply:EyeAngles().y)
    if ps ~= nil then
        ps.damageTimer, ps.damageDuration, ps.flinchYawAnim = timer, timer, flinch
    end
    ply:SetDTFloat(FLOAT.damageTimer, timer)
    ply:SetDTFloat(FLOAT.damageDuration, timer)
    ply:SetDTFloat(FLOAT.flinchYawAnim, flinch)
end

function Anim.StanceChanged(ply, ps, from, to)
    local events = STANCE_EVENTS[from]
    local event = events and events[to]
    if event ~= nil then Anim.ScriptEvent(ply, ps, event, false, false) end
end

function Anim.Jumped(ply, ps, input, fromLadder)
    local event = (input.forwardmove < 0 and not fromLadder) and EVENT.JUMPBK or EVENT.JUMP
    Anim.ScriptEvent(ply, ps, event, false, true)
end

function Anim.LeftGround(ply, ps, input, thrown)
    local event = input.forwardmove < 0 and EVENT.JUMPBK or EVENT.JUMP
    Anim.ScriptEvent(ply, ps, event, false, not thrown)
end

function Anim.Landed(ply, ps)
    Anim.ScriptEvent(ply, ps, EVENT.LAND, false, true)
end

function Anim.Mantle(ply, ps, index, fast)
    Anim.SetConditionValue(ply, COND.FASTMANTLE, fast and 1 or 0)
    Anim.ScriptAnimation(ply, ps, MOVETYPE.MANTLE_ROOT + index, true)
end

local function Truncate(value)
    if value >= 0 then return math_floor(value) end
    return math_ceil(value)
end

local function AngleSubtract(a, b)
    return math_NormalizeAngle(a - b)
end

local function ClampDirection(value, limit)
    value = Truncate(value)
    if value > limit then return limit end
    if value < -limit then return -limit end
    return value
end

function Anim.UpdateDirection(ps, input, origin, startOrigin, onGround, msec)
    local viewYaw = input.angles.y
    if HasFlag(ps.flags, PMF.PRONE) then
        ps.movementDir = ClampDirection(AngleSubtract(ps.proneDirection, viewYaw), DIRECTION_CLAMP)
        return
    end
    if HasFlag(ps.flags, PMF.LADDER) then
        local normal = ps.ladderNormal
        local ladderYaw = math_deg(math_atan2(normal.y, normal.x)) + 180
        ps.movementDir = ClampDirection(AngleSubtract(ladderYaw, viewYaw), LADDER_DIRECTION_CLAMP)
        return
    end
    local dx, dy, dz = origin.x - startOrigin.x, origin.y - startOrigin.y, origin.z - startOrigin.z
    local distance = math_sqrt(dx * dx + dy * dy + dz * dz)
    local idle = input.forwardmove == 0 and input.rightmove == 0
    if idle or not onGround or distance == 0 or msec * 0.001 * DIRECTION_MIN_SPEED >= distance then
        ps.movementDir = 0
        return
    end
    local direction = Truncate(AngleSubtract(math_deg(math_atan2(dy, dx)), viewYaw))
    if input.forwardmove < 0 then direction = math_NormalizeAngle(direction + 180) end
    ps.movementDir = ClampDirection(direction, DIRECTION_CLAMP)
end

local scratch = {}

local function LoadAnimState(ply)
    scratch.legsAnim = ply:GetDTFloat(FLOAT.legsAnim)
    scratch.torsoAnim = ply:GetDTFloat(FLOAT.torsoAnim)
    scratch.legsTimer = ply:GetDTFloat(FLOAT.legsTimer)
    scratch.torsoTimer = ply:GetDTFloat(FLOAT.torsoTimer)
    scratch.flags = ply:GetDTInt(INT.flags)
    scratch.commandTime = ply:GetDTInt(INT.commandTime)
    scratch.vhTarget = ply:GetDTInt(INT.vhTarget)
    return scratch
end

local function SaveAnimState(ply, ps)
    ply:SetDTFloat(FLOAT.legsAnim, ps.legsAnim)
    ply:SetDTFloat(FLOAT.torsoAnim, ps.torsoAnim)
    ply:SetDTFloat(FLOAT.legsTimer, ps.legsTimer)
    ply:SetDTFloat(FLOAT.torsoTimer, ps.torsoTimer)
end

function Anim.BeginLastStand(ply)
    local draw = lastStandClips.draw
    if Anim.Drives(ply) and Anim.Sequence(ply, lastStandClips.idle) >= 0 and Anim.Sequence(ply, draw) >= 0 then
        local ps = IW4.Pmove.ActiveState(ply) or LoadAnimState(ply)
        local duration = ANIMS[draw].duration + NO_ANIM_TIMER
        PlayAnim(ps, lastStandClips.idle, BODY.BOTH, duration, true, false, true)
        PlayAnim(ps, draw, BODY.TORSO, duration, true, false, true)
        Anim.SetConditionBit(ply, COND.MOVETYPE, MOVETYPE.IDLELASTSTAND)
        SaveAnimState(ply, ps)
    end
    return ANIMS[draw].length
end

function Anim.EndLastStand(ply)
    if not Anim.Drives(ply) then return end
    local ps = IW4.Pmove.ActiveState(ply) or LoadAnimState(ply)
    ps.legsTimer, ps.torsoTimer, ps.torsoAnim = 0, 0, 0
    SaveAnimState(ply, ps)
end

function Anim.Event(ply, event, isContinue, force)
    local ps = LoadAnimState(ply)
    Anim.UpdateConditions(ply, ps)
    local result = Anim.ScriptEvent(ply, ps, event, isContinue, force)
    SaveAnimState(ply, ps)
    return result
end

function Anim.Death(ply, damageType, hitLocation, hitDirection)
    if IW4.InLastStand(ply) and Anim.Sequence(ply, lastStandClips.death) >= 0 then
        Anim.PlayDeath(ply, lastStandClips.death)
        return
    end
    local ps = LoadAnimState(ply)
    Anim.UpdateConditions(ply, ps)
    Anim.SetConditionValue(ply, COND.PERK, 0)
    Anim.SetConditionValue(ply, COND.DAMAGETYPE, damageType)
    Anim.SetConditionValue(ply, COND.HITLOCATION, hitLocation)
    Anim.SetConditionValue(ply, COND.HITDIRECTION, hitDirection)
    local result = Anim.ScriptEvent(ply, ps, EVENT.DEATH, false, true)
    SaveAnimState(ply, ps)
    return result
end

function Anim.PlayDeath(ply, anim)
    local ps = LoadAnimState(ply)
    PlayAnim(ps, anim, BODY.BOTH, 0, true, false, true)
    SaveAnimState(ply, ps)
end

function Anim.GetLegs(ply)
    return ply:GetDTFloat(FLOAT.legsAnim), ply:GetDTFloat(FLOAT.torsoAnim)
end

function Anim.GetMovementDir(ply)
    return ply:GetDTFloat(FLOAT.movementDir)
end

function Anim.Info(index)
    return ANIMS[bit_band(index, INDEX)]
end

function Anim.Count()
    return #ANIMS
end

function Anim.Reset(ply)
    SaveAnimState(ply, {legsAnim = 0, torsoAnim = 0, legsTimer = 0, torsoTimer = 0})
    conditions[ply] = nil
end

function Anim.Enabled()
    return IW4.Setting("iw4_animations") == true
end

function Anim.Active(ply)
    return Anim.Enabled() and IW4.ShouldSimulate(ply)
end
