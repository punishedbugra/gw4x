local IW4 = IW4

local CurTime = CurTime
local bit_band = bit.band
local bit_bor = bit.bor
local bit_bnot = bit.bnot
local math_floor = math.floor

IW4.PMF = {
    PRONE = 0x1,
    DUCKED = 0x2,
    MANTLE = 0x4,
    LADDER = 0x8,
    SIGHT_AIMING = 0x10,
    BACKWARDS_RUN = 0x20,
    WALKING = 0x40,
    HARDLANDING = 0x80,
    KNOCKBACK = 0x100,
    PRONE_MOVE_OVERRIDE = 0x200,
    LADDER_FALL = 0x1000,
    JUMPING = 0x2000,
    SPRINTING = 0x4000,
    NO_SPRINT = 0x20000,
    NO_JUMP = 0x40000,
    SPRINT_DELAY = 0x100000,
    SPRINT_BUTTON_UP = 0x200000,
    VIEW_LERP_DOWN = 0x400000,
    PRONE_CHANGE = 0x800000,
    MANTLE_HINT = 0x1000000
}

IW4.BUTTON = {
    ATTACK = 0x1,
    SPRINT = 0x2,
    MELEE = 0x4,
    RELOAD = 0x10,
    PRONE = 0x100,
    CROUCH = 0x200,
    UP = 0x400,
    ADS = 0x800,
    DOWN = 0x1000,
    FRAG = 0x4000,
    OFFHAND = 0x8000
}

IW4.IN_PRONE = IN_BULLRUSH
IW4.IN_SPRINT_KEY = IN_RUN

IW4.DVAR = {
    g_gravity = 800,
    g_speed = 190,
    jump_height = 39,
    bg_fallDamageMinHeight = 128,
    bg_fallDamageMaxHeight = 300,
    player_backSpeedScale = 0.7,
    player_strafeSpeedScale = 0.8,
    player_sprintSpeedScale = 1.5,
    player_sprintStrafeSpeedScale = 0.667,
    player_sprintTime = 4,
    player_sprintMinTime = 1,
    player_sprintRechargePause = 0,
    player_sprintForwardMinimum = 105,
    player_sprintCameraBob = 0.5,
    player_moveThreshhold = 10,
    player_footstepsThreshhold = 0,
    player_runThreshhold = 110,
    player_view_pitch_up = 85,
    player_view_pitch_down = 85,
    player_lastStandCrawlSpeedScale = 0.2,
    perk_sprintMultiplier = 2,
    perk_sprintRecoveryMultiplierActual = 0.6,
    perk_lightWeightViewBobScale = 0.75,
    perk_footstepVolumePlayer = 0.25,
    perk_footstepVolumeAlly = 0.25,
    perk_footstepVolumeEnemy = 4,
    bg_prone_yawcap = 85,
    bg_ladder_yawcap = 100,
    bg_viewBobMax = 8,
    bg_viewBobAmplitudeStanding = {0.007, 0.007},
    bg_viewBobAmplitudeStandingAds = {0.007, 0.007},
    bg_viewBobAmplitudeDucked = {0.0075, 0.0075},
    bg_viewBobAmplitudeDuckedAds = {0.0075, 0.0075},
    bg_viewBobAmplitudeProne = {0.02, 0.005},
    bg_viewBobAmplitudeSprinting = {0.02, 0.014},
    mantle_check_range = 20,
    mantle_check_radius = 0.1,
    mantle_check_angle = 60,
    mantle_view_yawcap = 60,
    mantle_max_vertical_end_velocity = 0,
    player_strafeAnimCosAngle = 0.5,
    player_turnAnims = true,
    player_move_factor_on_torso = 0,
    player_dmgtimer_timePerPoint = 100,
    player_dmgtimer_maxTime = 750,
    player_dmgtimer_flinchTime = 500,
    player_dmgtimer_stumbleTime = 500,
    player_lean_shift_left = 5,
    player_lean_shift_right = 9,
    player_lean_shift_crouch_left = 4,
    player_lean_shift_crouch_right = 15,
    player_lean_rotate_left = 0.8,
    player_lean_rotate_right = 0.4,
    player_lean_rotate_crouch_left = 0.8,
    player_lean_rotate_crouch_right = 0.3,
    bg_legYawTolerance = 20,
    bg_swingSpeed = 0.2
}

local DVAR = IW4.DVAR
local dvarSettings = {}

for _, setting in ipairs(IW4.Settings.SERVER) do
    if setting.dvar ~= nil then dvarSettings[#dvarSettings + 1] = setting end
end

function IW4.SyncDvars()
    for i = 1, #dvarSettings do
        local setting = dvarSettings[i]
        DVAR[setting.dvar] = setting.cvar:GetFloat()
    end
end

IW4.SyncDvars()
hook.Add("Tick", "IW4_Dvars", IW4.SyncDvars)

IW4.VIEW_HEIGHT = {
    STAND = 60,
    CROUCH = 40,
    PRONE = 11,
    LAST_STAND = 22,
    DEAD = 8
}

IW4.HULL = {
    WIDTH = 15,
    STAND = 70,
    CROUCH = 50,
    PRONE = 30
}

local INT = {
    flags = 16,
    pmTime = 17,
    commandTime = 18,
    jumpTime = 19,
    sprintStart = 20,
    sprintEnd = 21,
    sprintMaxLen = 22,
    vhTarget = 23,
    vhLerpTime = 24,
    vhLerpTarget = 25,
    bobCycle = 26,
    buttons = 27,
    mantleTimer = 28,
    mantleTrans = 29,
    landTime = 30,
    stanceEvent = 31
}

local FLOAT = {
    vhCurrent = 16,
    jumpOriginZ = 17,
    proneDirection = 18,
    proneDirectionPitch = 19,
    proneTorsoPitch = 20,
    mantleYaw = 21,
    landChange = 22,
    movementDir = 23,
    legsAnim = 24,
    torsoAnim = 25,
    legsTimer = 26,
    torsoTimer = 27,
    damageTimer = 28,
    damageDuration = 29,
    flinchYawAnim = 30
}

local VECTOR = {
    ladderNormal = 16
}

local BOOL = {
    thirdPersonSwap = 16
}

IW4.STATE_INT = INT
IW4.STATE_FLOAT = FLOAT
IW4.STATE_VECTOR = VECTOR
IW4.STATE_BOOL = BOOL

function IW4.Now()
    return math_floor(CurTime() * 1000 + 0.5)
end

function IW4.HasFlag(flags, flag)
    return bit_band(flags, flag) ~= 0
end

function IW4.SetFlag(flags, flag, on)
    if on then
        return bit_bor(flags, flag)
    end
    return bit_band(flags, bit_bnot(flag))
end

function IW4.ShouldSimulate(ply)
    if not IW4.Enabled() or not ply:Alive() or ply:IsFrozen() or ply:InVehicle() then return false end
    if IsValid(ply:GetNW2Entity("GW4X_StreakView")) then return false end
    if ply:GetObserverMode() ~= OBS_MODE_NONE or ply:WaterLevel() >= 2 then return false end
    local moveType = ply:GetMoveType()
    if moveType == MOVETYPE_WALK then return true end
    if moveType == MOVETYPE_LADDER then return bit_band(ply:GetDTInt(16), 0x8) ~= 0 end
    return moveType == MOVETYPE_NOCLIP and bit_band(ply:GetDTInt(16), 0x4) ~= 0
end

function IW4.NewState()
    return {
        flags = 0,
        pmTime = 0,
        commandTime = 0,
        jumpTime = 0,
        sprintStart = 0,
        sprintEnd = 0,
        sprintMaxLen = 0,
        vhTarget = IW4.VIEW_HEIGHT.STAND,
        vhLerpTime = 0,
        vhLerpTarget = 0,
        bobCycle = 0,
        buttons = 0,
        mantleTimer = 0,
        mantleTrans = 0,
        landTime = 0,
        stanceEvent = 0,
        vhCurrent = IW4.VIEW_HEIGHT.STAND,
        jumpOriginZ = 0,
        proneDirection = 0,
        proneDirectionPitch = 0,
        proneTorsoPitch = 0,
        mantleYaw = 0,
        landChange = 0,
        movementDir = 0,
        legsAnim = 0,
        torsoAnim = 0,
        legsTimer = 0,
        torsoTimer = 0,
        damageTimer = 0,
        damageDuration = 0,
        flinchYawAnim = 0,
        ladderNormal = Vector(),
        thirdPersonSwap = false
    }
end

function IW4.LoadState(ply, ps)
    for key, slot in pairs(INT) do
        ps[key] = ply:GetDTInt(slot)
    end
    for key, slot in pairs(FLOAT) do
        ps[key] = ply:GetDTFloat(slot)
    end
    for key, slot in pairs(VECTOR) do
        ps[key] = ply:GetDTVector(slot)
    end
    for key, slot in pairs(BOOL) do
        ps[key] = ply:GetDTBool(slot)
    end
    if ps.vhTarget == 0 then
        ps.vhTarget = IW4.VIEW_HEIGHT.STAND
        ps.vhCurrent = IW4.VIEW_HEIGHT.STAND
    end
    return ps
end

function IW4.SaveState(ply, ps)
    for key, slot in pairs(INT) do
        ply:SetDTInt(slot, ps[key])
    end
    for key, slot in pairs(FLOAT) do
        ply:SetDTFloat(slot, ps[key])
    end
    for key, slot in pairs(VECTOR) do
        ply:SetDTVector(slot, ps[key])
    end
    for key, slot in pairs(BOOL) do
        ply:SetDTBool(slot, ps[key])
    end
end

function IW4.ResetState(ply)
    IW4.SaveState(ply, IW4.NewState())
end

function IW4.GetFlags(ply)
    return ply:GetDTInt(INT.flags)
end

function IW4.GetViewHeightTarget(ply)
    local target = ply:GetDTInt(INT.vhTarget)
    return target ~= 0 and target or IW4.VIEW_HEIGHT.STAND
end
