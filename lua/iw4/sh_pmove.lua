local IW4 = IW4

local FrameTime = FrameTime
local GetConVar = GetConVar
local IsValid = IsValid
local bit_band = bit.band
local bit_bnot = bit.bnot
local bit_bor = bit.bor
local bit_lshift = bit.lshift
local bit_rshift = bit.rshift
local math_abs = math.abs
local math_cos = math.cos
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_rad = math.rad
local math_sin = math.sin

local PMF = IW4.PMF
local BUTTON = IW4.BUTTON
local DVAR = IW4.DVAR
local HULL = IW4.HULL
local VIEW = IW4.VIEW_HEIGHT
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag
local Weapons = IW4.Weapons
local Sprint = IW4.Sprint
local Stance = IW4.Stance
local Walk = IW4.Walk
local Ladder = IW4.Ladder
local Mantle = IW4.Mantle
local Footsteps = IW4.Footsteps
local Anim = IW4.Anim

local IN_PRONE = IW4.IN_PRONE
local IN_SPRINT_KEY = IW4.IN_SPRINT_KEY

local Pmove = {}
IW4.Pmove = Pmove

local states = setmetatable({}, {__mode = "k"})
local inputs = setmetatable({}, {__mode = "k"})
local contexts = setmetatable({}, {__mode = "k"})
local evaluation = {}
local evalInput = {}

local svGravity = GetConVar("sv_gravity")
local HULL_MINS = Vector(-HULL.WIDTH, -HULL.WIDTH, 0)
local hullMaxs = Vector(HULL.WIDTH, HULL.WIDTH, HULL.STAND)
local viewOffset = Vector()
local idealVelocity = Vector()
local flatForward, flatRight = Vector(), Vector()

local BUTTON_BITS = 0xFFFF
local OVERRIDE_HOLD = {[6] = true, [13] = true, [14] = true, [15] = true, [16] = true, [17] = true, [18] = true,
    [19] = true, [20] = true, [21] = true, [29] = true, [30] = true}

local function SignedByte(value)
    if value >= 128 then return value - 256 end
    return value
end

local function Clamp127(value)
    value = Walk.Truncate(value * 127 / 10000)
    if value > 127 then return 127 end
    if value < -127 then return -127 end
    return value
end

local FULL_MOVE = 10000

local function MoveInput(ply, forward, side)
    if not ply:IsBot() then return forward, side end
    local largest = math_max(math_abs(forward), math_abs(side))
    if largest == 0 then return forward, side end
    return forward * FULL_MOVE / largest, side * FULL_MOVE / largest
end

local function ApplyGravity(ply)
    local engineGravity = svGravity:GetFloat()
    if engineGravity > 0 then ply:SetGravity(DVAR.g_gravity / engineGravity) end
end

local function FirstTime()
    return SERVER or IsFirstTimePredicted()
end

local function UsesAdsButton(wep)
    return IsValid(wep) and Weapons.BaseOf(wep) ~= nil
end

local function BuildInput(ply, input, buttons, forward, side, angles, ps, wep)
    local mapped = 0
    if bit_band(buttons, IN_ATTACK) ~= 0 then mapped = bit_bor(mapped, BUTTON.ATTACK) end
    if bit_band(buttons, IN_SPRINT_KEY) ~= 0 then mapped = bit_bor(mapped, BUTTON.SPRINT) end
    if bit_band(buttons, IN_RELOAD) ~= 0 then mapped = bit_bor(mapped, BUTTON.RELOAD) end
    if bit_band(buttons, IN_PRONE) ~= 0 then
        mapped = bit_bor(mapped, BUTTON.PRONE)
    elseif bit_band(buttons, IN_DUCK) ~= 0 then
        mapped = bit_bor(mapped, BUTTON.CROUCH)
    end
    if bit_band(buttons, IN_JUMP) ~= 0 then mapped = bit_bor(mapped, BUTTON.UP) end
    if bit_band(buttons, IN_GRENADE1) ~= 0 then mapped = bit_bor(mapped, BUTTON.FRAG) end
    if bit_band(buttons, IN_GRENADE2) ~= 0 then mapped = bit_bor(mapped, BUTTON.OFFHAND) end
    if Weapons.IsAiming(wep) or (bit_band(buttons, IN_ATTACK2) ~= 0 and UsesAdsButton(wep)) then
        mapped = bit_bor(mapped, BUTTON.ADS)
    end
    input.buttons = mapped
    input.rawButtons = mapped
    local old = ps.buttons
    input.oldButtons = bit_band(old, BUTTON_BITS)
    input.oldForward = SignedByte(bit_band(bit_rshift(old, 16), 0xFF))
    input.oldRight = SignedByte(bit_band(bit_rshift(old, 24), 0xFF))
    input.forwardmove = Clamp127(forward)
    input.rightmove = Clamp127(side)
    input.rawForward = input.forwardmove
    input.rawRight = input.rightmove
    input.angles = angles
    input.speed = ply:GetNW2Float("IW4Speed", DVAR.g_speed)
    input.wishX, input.wishY, input.wishSpeed = 0, 0, 0

    local yaw = math_rad(angles.y)
    local cy, sy = math_cos(yaw), math_sin(yaw)
    flatForward:SetUnpacked(cy, sy, 0)
    flatRight:SetUnpacked(sy, -cy, 0)
    input.flatForward = flatForward
    input.flatRight = flatRight
    return input
end

local function UpdateSightAiming(ply, ps, input, wep)
    local aiming = Weapons.IsAiming(wep)
    ps.flags = SetFlag(ps.flags, PMF.SIGHT_AIMING, aiming)
    local walking = aiming
        and bit_band(input.buttons, BUTTON.ADS) ~= 0
        and not HasFlag(ps.flags, PMF.PRONE)
        and not Weapons.IsReloading(wep)
        and not IW4.HasPerk(ply, "specialty_stalker")
    ps.flags = SetFlag(ps.flags, PMF.WALKING, walking)
end

local function TakeOver(ply)
    if ply.IW4Saved ~= nil then return end
    ply.IW4Saved = {
        duck = ply:GetDuckSpeed(),
        unduck = ply:GetUnDuckSpeed(),
        view = ply:GetViewOffset(),
        viewDucked = ply:GetViewOffsetDucked(),
        friction = ply:GetFriction(),
        gravity = ply:GetGravity(),
        stepSize = ply:GetStepSize()
    }
    ply:SetDuckSpeed(0.01)
    ply:SetUnDuckSpeed(0.01)
end

function Pmove.Release(ply)
    local saved = ply.IW4Saved
    if saved == nil then return end
    ply.IW4Saved = nil
    local moveType = ply:GetMoveType()
    local flags = IW4.GetFlags(ply)
    if (moveType == MOVETYPE_LADDER and HasFlag(flags, PMF.LADDER)) or (moveType == MOVETYPE_NOCLIP and HasFlag(flags, PMF.MANTLE)) then
        ply:SetMoveType(MOVETYPE_WALK)
    end
    ply:ResetHull()
    ply:SetDuckSpeed(saved.duck)
    ply:SetUnDuckSpeed(saved.unduck)
    ply:SetViewOffset(saved.view)
    ply:SetViewOffsetDucked(saved.viewDucked)
    ply:SetFriction(saved.friction)
    ply:SetGravity(saved.gravity)
    ply:SetStepSize(saved.stepSize)
end

local function ApplyBody(ply, mv, ps)
    local height = Stance.HullHeight(ps)
    local buttons = bit_band(mv:GetButtons(), bit_bnot(IN_JUMP + IN_DUCK))
    if height < HULL.STAND then buttons = bit_bor(buttons, IN_DUCK) end
    mv:SetButtons(buttons)

    hullMaxs.z = height
    ply:SetHull(HULL_MINS, hullMaxs)
    ply:SetHullDuck(HULL_MINS, hullMaxs)

    viewOffset:SetUnpacked(0, 0, ps.vhCurrent)
    ply:SetViewOffset(viewOffset)
    ply:SetViewOffsetDucked(viewOffset)
    ply:SetStepSize(HasFlag(ps.flags, PMF.PRONE) and 10 or 18)
end

local groundInfo = {normal = Vector(0, 0, 1)}

local function GroundTrace(origin, height)
    local tr = Stance.Trace(origin.x, origin.y, origin.z + 0.25, origin.x, origin.y, origin.z - 0.25, HULL.WIDTH, 0, height)
    groundInfo.plane = not tr.StartSolid and tr.Fraction < 1
    groundInfo.walkable = groundInfo.plane and tr.HitNormal.z >= 0.7
    groundInfo.normal:Set(tr.HitNormal)
    groundInfo.surfaceProps = tr.SurfaceProps
    groundInfo.matType = tr.MatType
    return groundInfo
end

local LEDGE_PROBE = 64

local function LeftGround(ply, ps, input, origin, vel)
    if vel.z > 0 then
        Anim.LeftGround(ply, ps, input, true)
        return
    end
    local tr = Stance.Trace(origin.x, origin.y, origin.z, origin.x, origin.y, origin.z - LEDGE_PROBE, HULL.WIDTH, 0,
        Stance.HullHeight(ps))
    if tr.Fraction == 1 then Anim.LeftGround(ply, ps, input, false) end
end

local function PackButtons(input)
    return bit_bor(bit_band(input.rawButtons, BUTTON_BITS), bit_lshift(bit_band(input.rawForward, 0xFF), 16),
        bit_lshift(bit_band(input.rawRight, 0xFF), 24))
end

local function WeaponIdle(state)
    return state < 6 or state == 8
end

local function SetsOverride(state)
    return (state >= 1 and state <= 6) or (state >= 13 and state <= 21)
end

local function Increased(new, old)
    return new ~= old and math_abs(old) < math_abs(new)
end

local function UpdateProneOverride(ps, input, wep, state, leftState)
    if not HasFlag(ps.flags, PMF.PRONE) or Weapons.HasScopeOverlay(wep) then
        ps.flags = SetFlag(ps.flags, PMF.PRONE_MOVE_OVERRIDE, false)
        return false
    end
    if Increased(input.rawForward, input.oldForward) or Increased(input.rawRight, input.oldRight) then
        if OVERRIDE_HOLD[state] or OVERRIDE_HOLD[leftState] then return false end
        ps.flags = SetFlag(ps.flags, PMF.PRONE_MOVE_OVERRIDE + PMF.SIGHT_AIMING, false)
        return true
    end
    if not HasFlag(ps.flags, PMF.SIGHT_AIMING) and WeaponIdle(state) and WeaponIdle(leftState) then
        ps.flags = SetFlag(ps.flags, PMF.PRONE_MOVE_OVERRIDE, false)
    end
    return false
end

local function ProneMoveLocked(ps, wep)
    if ps.vhTarget ~= VIEW.PRONE and ps.vhTarget ~= VIEW.LAST_STAND then return false end
    if HasFlag(ps.flags, PMF.SIGHT_AIMING) and not Weapons.HasScopeOverlay(wep) then return true end
    return HasFlag(ps.flags, PMF.PRONE_MOVE_OVERRIDE)
end

function Pmove.ActiveState(ply)
    local context = contexts[ply]
    if context == nil or not context.active then return nil end
    return context.ps
end

function Pmove.CommandStart(ply)
    local context = contexts[ply]
    if context == nil or not IW4.ShouldSimulate(ply) then return nil end
    return context.startOnGround, context.startVelocity
end

local lockProbe = {flags = 0, vhTarget = 0}

function Pmove.HasCrawlInput(ply)
    local flags = IW4.GetFlags(ply)
    if not HasFlag(flags, PMF.PRONE) then return false end
    if bit_rshift(ply:GetDTInt(IW4.STATE_INT.buttons), 16) == 0 then return false end
    lockProbe.flags = flags
    lockProbe.vhTarget = ply:GetDTInt(IW4.STATE_INT.vhTarget)
    return not ProneMoveLocked(lockProbe, ply:GetActiveWeapon())
end

local function SetProneOverride(ps, wep, condition)
    if not condition or not HasFlag(ps.flags, PMF.PRONE) or Weapons.HasScopeOverlay(wep) then return end
    ps.flags = SetFlag(ps.flags, PMF.PRONE_MOVE_OVERRIDE, true)
end

hook.Add("StartCommand", "IW4_StartCommand", function(ply, cmd)
    if not IW4.ShouldSimulate(ply) then return end
    if CLIENT and cmd:KeyDown(IN_SPEED) then
        cmd:SetButtons(bit_bor(cmd:GetButtons(), IN_SPRINT_KEY))
    end

    local ps = IW4.LoadState(ply, evaluation)
    local wep = ply:GetActiveWeapon()
    local forward, side = MoveInput(ply, cmd:GetForwardMove(), cmd:GetSideMove())
    local input = BuildInput(ply, evalInput, cmd:GetButtons(), forward, side, cmd:GetViewAngles(), ps, wep)

    UpdateSightAiming(ply, ps, input, wep)
    Sprint.Update(ply, ps, input, wep, IW4.Now())
    if HasFlag(ps.flags, PMF.SPRINTING) then
        cmd:SetButtons(bit_bor(cmd:GetButtons(), IN_SPEED))
    else
        cmd:RemoveKey(IN_SPEED)
    end

    local adsDown = bit_band(cmd:GetButtons(), IN_ATTACK2) ~= 0
    if HasFlag(ps.flags, PMF.PRONE) and not Weapons.HasScopeOverlay(wep) then
        local state, leftState = Weapons.State(ply, wep)
        SetProneOverride(ps, wep, SetsOverride(state) or SetsOverride(leftState))
        local broke = UpdateProneOverride(ps, input, wep, state, leftState)
        local moving = not ProneMoveLocked(ps, wep) and (input.rawForward ~= 0 or input.rawRight ~= 0)
        if broke or (moving and adsDown and ply.IW4AdsHeld == true) then
            cmd:RemoveKey(IN_ATTACK2)
            Weapons.ExitAim(wep)
        end
    end
    ply.IW4AdsHeld = adsDown

    if HasFlag(ps.flags, PMF.LADDER) or Mantle.LowersWeapon(ps) then
        cmd:RemoveKey(IN_ATTACK)
        cmd:RemoveKey(IN_ATTACK2)
        cmd:RemoveKey(IN_RELOAD)
    end

    local angles = cmd:GetViewAngles()
    local pitch, yaw = Stance.ClampView(ps, angles)
    yaw = Ladder.ClampView(ps, yaw, ply:OnGround())
    yaw = Mantle.ClampView(ps, yaw)
    if pitch ~= angles.p or yaw ~= angles.y then
        angles.p, angles.y = pitch, yaw
        cmd:SetViewAngles(angles)
    end
end)

hook.Add("SetupMove", "IW4_SetupMove", function(ply, mv, cmd)
    local context = contexts[ply]
    if context ~= nil then context.active = false end

    if not IW4.ShouldSimulate(ply) then
        Pmove.Release(ply)
        return
    end
    TakeOver(ply)

    local ps = states[ply]
    if ps == nil then
        ps = IW4.NewState()
        states[ply] = ps
    end
    IW4.LoadState(ply, ps)

    local input = inputs[ply]
    if input == nil then
        input = {wishX = 0, wishY = 0, wishSpeed = 0}
        inputs[ply] = input
    end

    if context == nil then
        context = {startOrigin = Vector(), startVelocity = Vector()}
        contexts[ply] = context
    end

    local now = IW4.Now()
    local msec = math_min(math_max(now - ps.commandTime, 1), 200)
    ps.commandTime = now
    local frametime = FrameTime()
    local wep = ply:GetActiveWeapon()
    local origin = mv:GetOrigin()
    local vel = mv:GetVelocity()
    local onGround = ply:OnGround()
    local gravity = DVAR.g_gravity

    local forward, side = cmd:GetForwardMove(), cmd:GetSideMove()
    if forward == 0 and side == 0 and ply:IsBot() then forward, side = mv:GetForwardSpeed(), mv:GetSideSpeed() end
    forward, side = MoveInput(ply, forward, side)
    BuildInput(ply, input, mv:GetButtons(), forward, side, mv:GetAngles(), ps, wep)
    context.startOrigin:Set(origin)
    context.startVelocity:Set(vel)
    context.startOnGround = onGround
    context.jumped = false
    context.ladder = false
    context.mantle = false
    context.gravity = gravity
    context.now = now
    context.msec = msec
    context.active = true

    local animate = Anim.Enabled()
    local ground = GroundTrace(origin, Stance.HullHeight(ps))
    ground.onGround = onGround
    Stance.UpdateProneDirection(ply, ps, input, origin, onGround, msec)
    UpdateSightAiming(ply, ps, input, wep)
    if animate then Anim.UpdateConditions(ply, ps) end
    Sprint.Update(ply, ps, input, wep, now)
    local stanceBefore = Anim.StanceIndex(ps)
    Stance.Check(ply, ps, input, wep, origin, onGround, now, frametime)
    if animate then Anim.StanceChanged(ply, ps, stanceBefore, Anim.StanceIndex(ps)) end
    Stance.UpdateProneOrientation(ps, origin, ground, input.angles, frametime)
    Walk.DropTimers(ps, msec)

    if HasFlag(ps.flags, PMF.MANTLE) or Mantle.Check(ply, ps, input, vel, origin, wep) then
        Mantle.Move(ply, ps, origin, vel, msec, wep)
        if animate then Anim.Mantle(ply, ps, Mantle.AnimIndex(ps)) end
        context.mantle = true
        ply:SetMoveType(HasFlag(ps.flags, PMF.MANTLE) and MOVETYPE_NOCLIP or MOVETYPE_WALK)
        mv:SetOrigin(origin)
        mv:SetVelocity(vel)
        ply:SetGroundEntity(NULL)
        ps.buttons = PackButtons(input)
        ApplyGravity(ply)
        ApplyBody(ply, mv, ps)
        context.ps = ps
        IW4.SaveState(ply, ps)
        return
    end

    Ladder.Check(ply, ps, input, origin, onGround, now)

    local weaponState, leftState = Weapons.State(ply, wep)
    SetProneOverride(ps, wep, SetsOverride(weaponState) or SetsOverride(leftState))
    if UpdateProneOverride(ps, input, wep, weaponState, leftState) then Weapons.ExitAim(wep) end
    if ProneMoveLocked(ps, wep) then
        input.forwardmove, input.rightmove = 0, 0
    end
    SetProneOverride(ps, wep, HasFlag(ps.flags, PMF.SIGHT_AIMING))

    local onLadder = HasFlag(ps.flags, PMF.LADDER)
    if not Weapons.IsLunging(wep) then
        if onLadder then
            context.jumped = Ladder.Move(ply, ps, input, vel, origin, onGround, now, frametime)
            context.ladder = not context.jumped
            context.ground = ground
        elseif onGround then
            context.jumped = Walk.WalkMove(ply, ps, input, wep, vel, origin, gravity, now, frametime)
            if not context.jumped then ps.damageTimer = math_max(ps.damageTimer - msec, 0) end
        else
            Walk.AirMove(ply, ps, input, vel, frametime)
        end
        mv:SetVelocity(vel)
        mv:SetForwardSpeed(0)
        mv:SetSideSpeed(0)
        mv:SetUpSpeed(0)
        ply:SetFriction(0)
    else
        ply:SetFriction(1)
    end

    if context.jumped then
        ply:SetGroundEntity(NULL)
        if animate then Anim.Jumped(ply, ps, input, onLadder) end
        if IsFirstTimePredicted() then ply:DoAnimationEvent(PLAYERANIMEVENT_JUMP) end
        Footsteps.Jump(ply, onLadder, Footsteps.Surface(ply, ground))
        hook.Run("IW4_JumpStart", ply, FirstTime())
    end
    mv:SetOrigin(origin)

    local moveType = ply:GetMoveType()
    if context.ladder and moveType ~= MOVETYPE_LADDER then
        ply:SetMoveType(MOVETYPE_LADDER)
    elseif not context.ladder and moveType == MOVETYPE_LADDER then
        ply:SetMoveType(MOVETYPE_WALK)
    end

    ps.buttons = PackButtons(input)
    ApplyGravity(ply)
    ApplyBody(ply, mv, ps)
    context.ps = ps
    IW4.SaveState(ply, ps)
end)

hook.Add("Move", "IW4_Move", function(ply, mv)
    local context = contexts[ply]
    if context == nil or not context.active then return end
    if context.mantle then return true end
    if not context.ladder then return end
    Ladder.Collide(ply, context.ps, mv, context.ground, context.startOnGround, FrameTime())
    return true
end)

hook.Add("FinishMove", "IW4_FinishMove", function(ply, mv)
    local context = contexts[ply]
    if context == nil or not context.active then return end
    context.active = false
    local ps = context.ps

    local origin = mv:GetOrigin()
    local vel = mv:GetVelocity()
    local onGround = ply:OnGround()
    local surface = Footsteps.Surface(ply, GroundTrace(origin, Stance.HullHeight(ps)))
    local animate = Anim.Enabled()
    local input = inputs[ply]
    local fallDamage = 0

    if onGround and not context.startOnGround and not context.jumped then
        local height = Walk.FallHeight(context.startOrigin.z, context.startVelocity.z, origin.z, context.gravity)
        if height ~= nil then
            local damage = 0
            if IW4.Setting("iw4_fall_damage") and not (GW4X.Loadouts and GW4X.Loadouts.HasPerk
                and GW4X.Loadouts.HasPerk(ply, "commando", true)) then damage = Walk.FallDamage(height) end
            Walk.CrashLand(ps, vel, height, damage)
            if animate and Walk.LandDip(height) > 0 then Anim.Landed(ply, ps) end
            Footsteps.Land(ply, ps, height, damage, surface, context.now)
            fallDamage = damage
            hook.Run("IW4_Landed", ply, height, damage, FirstTime())
        end
    elseif onGround and context.startOnGround and not context.jumped then
        local stepped = origin.z - context.startOrigin.z
        if math_abs(stepped) > 0.5 then
            local before = GroundTrace(context.startOrigin, Stance.HullHeight(ps))
            local flatBefore = before.plane and before.normal.z > 0.99
            local after = GroundTrace(origin, Stance.HullHeight(ps))
            if flatBefore and after.plane and after.normal.z > 0.99 then
                Walk.StepSlowdown(ps, vel, stepped)
                Footsteps.StepUp(ply, ps, stepped, vel, surface)
            end
        end
    elseif animate and not onGround and context.startOnGround and not context.jumped and not context.ladder
        and not context.mantle then
        LeftGround(ply, ps, input, origin, vel)
    end

    if animate then Anim.UpdateDirection(ps, input, origin, context.startOrigin, onGround, context.msec) end
    if not context.mantle then
        Footsteps.Update(ply, ps, input, ply:GetActiveWeapon(), vel, onGround, surface, context.msec, context.now)
        if animate then Anim.Footsteps(ply, ps, input, vel, onGround, context.now) end
    end

    mv:SetVelocity(vel)
    if not IW4.Setting("iw4_almighty_push") then
        if context.ladder then
            idealVelocity:Set(vel)
        else
            idealVelocity:SetUnpacked(input.wishX * input.wishSpeed, input.wishY * input.wishSpeed, 0)
        end
        mv:SetFinalIdealVelocity(idealVelocity)
    end
    local current = ply:GetCurrentViewOffset()
    current.z = ps.vhCurrent
    ply:SetCurrentViewOffset(current)
    IW4.SaveState(ply, ps)
    if fallDamage > 0 and SERVER then IW4.ApplyFallDamage(ply, fallDamage) end
end)

function Pmove.SwitchBlocked(ply, new)
    return IW4.ShouldSimulate(ply) and HasFlag(IW4.GetFlags(ply), PMF.PRONE) and Weapons.BlocksProne(new)
end

hook.Add("PlayerSwitchWeapon", "IW4_ProneBlocked", function(ply, _, new)
    if Pmove.SwitchBlocked(ply, new) then return true end
end)

hook.Add("GetFallDamage", "IW4_FallDamage", function(ply)
    if IW4.ShouldSimulate(ply) then return 0 end
end)

hook.Add("PlayerSpawn", "IW4_PlayerSpawn", function(ply)
    ply.IW4OwnSpeeds = nil
    IW4.ResetState(ply)
    Pmove.Release(ply)
    if not IW4.Enabled() then return end
    timer.Simple(0, function()
        if not IsValid(ply) then return end
        Pmove.ApplySpeeds(ply)
    end)
end)

function Pmove.ApplySpeeds(ply)
    local walk = DVAR.g_speed
    local run = walk * DVAR.player_sprintSpeedScale
    local result = {hook.Run("IW4_ModifyMovementSpeeds", ply, walk, run)}
    if isnumber(result[1]) and result[1] > 0 then walk = result[1] end
    if isnumber(result[2]) and result[2] > 0 then run = result[2] end
    if ply.IW4OwnSpeeds == nil then
        ply.IW4OwnSpeeds = {ply:GetWalkSpeed(), ply:GetRunSpeed(), ply:GetSlowWalkSpeed(), ply:GetCrouchedWalkSpeed()}
    end
    ply:SetNW2Float("IW4Speed", walk)
    ply:SetWalkSpeed(walk)
    ply:SetRunSpeed(run)
    ply:SetSlowWalkSpeed(walk)
    ply:SetCrouchedWalkSpeed(0.65)
end

function Pmove.RestoreSpeeds(ply)
    local own = ply.IW4OwnSpeeds
    if own == nil then return end
    ply.IW4OwnSpeeds = nil
    ply:SetWalkSpeed(own[1])
    ply:SetRunSpeed(own[2])
    ply:SetSlowWalkSpeed(own[3])
    ply:SetCrouchedWalkSpeed(own[4])
end

if SERVER then
    cvars.AddChangeCallback("iw4_enabled", function(_, _, value)
        local enabled = tonumber(value) ~= 0
        for _, ply in player.Iterator() do
            if not enabled then
                Pmove.RestoreSpeeds(ply)
            elseif ply:Alive() then
                Pmove.ApplySpeeds(ply)
            end
        end
    end, "IW4_EnabledSpeeds")

    cvars.AddChangeCallback("iw4_move_speed", function()
        IW4.SyncDvars()
        if not IW4.Enabled() then return end
        for _, ply in player.Iterator() do
            if ply:Alive() then Pmove.ApplySpeeds(ply) end
        end
    end, "IW4_MoveSpeed")
end
