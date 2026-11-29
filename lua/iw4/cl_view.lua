local IW4 = IW4

local CurTime = CurTime
local FrameNumber = FrameNumber
local IsValid = IsValid
local LocalPlayer = LocalPlayer
local RealTime = RealTime
local math_min = math.min
local math_sin = math.sin
local math_sqrt = math.sqrt

local PMF = IW4.PMF
local DVAR = IW4.DVAR
local VIEW = IW4.VIEW_HEIGHT
local INT = IW4.STATE_INT
local FLOAT = IW4.STATE_FLOAT
local HasFlag = IW4.HasFlag
local Weapons = IW4.Weapons

local PI = 3.141592741012573
local TWO_PI = 6.283185482025146
local HALF_PI = 1.570796370506287
local HORIZONTAL, VERTICAL = 1, 2
local LADDER_BOB_DELAY = 500
local LAND_DIP_IN = 150
local LAND_DIP_OUT = 300
local VIEWMODEL_LAND_SCALE = 0.25
local EYE_FLOOR = 8
local CYCLE_SIZE = 256
local CYCLE_HALF = 128
local MW_VIEWMODELS = {mg_viewmodel = true, mwc_viewmodel = true}

local cameraOffset = Vector()
local offsetFrame = -1

local displayFrom, displayTo, displayAt, lastRaw = 0, 0, 0, nil

local function DisplayCycle(raw)
    local now = RealTime()
    local span = engine.TickInterval()
    if lastRaw == nil then
        lastRaw, displayFrom, displayTo, displayAt = raw, raw, raw, now
    elseif raw ~= lastRaw then
        local delta = (raw - lastRaw) % CYCLE_SIZE
        if delta > CYCLE_HALF then delta = delta - CYCLE_SIZE end
        local t = math_min((now - displayAt) / span, 1)
        displayFrom = displayFrom + (displayTo - displayFrom) * t
        displayTo = displayTo + delta
        displayAt = now
        lastRaw = raw
    end
    local t = math_min((now - displayAt) / span, 1)
    return (displayFrom + (displayTo - displayFrom) * t) % CYCLE_SIZE
end

local function Amplitude(flags, target, ads, speed, lightweight, axis)
    local amplitude
    if target == VIEW.PRONE then
        amplitude = DVAR.bg_viewBobAmplitudeProne[axis]
    elseif target == VIEW.CROUCH then
        amplitude = ads * DVAR.bg_viewBobAmplitudeDuckedAds[axis] + (1 - ads) * DVAR.bg_viewBobAmplitudeDucked[axis]
    elseif HasFlag(flags, PMF.SPRINTING) then
        amplitude = DVAR.bg_viewBobAmplitudeSprinting[axis]
    else
        amplitude = ads * DVAR.bg_viewBobAmplitudeStandingAds[axis] + (1 - ads) * DVAR.bg_viewBobAmplitudeStanding[axis]
    end
    amplitude = amplitude * speed
    if lightweight then amplitude = DVAR.perk_lightWeightViewBobScale * amplitude end
    if DVAR.bg_viewBobMax < amplitude then amplitude = DVAR.bg_viewBobMax end
    return amplitude
end

local function BobSpeed(ply, flags, now)
    local vel = ply:GetVelocity()
    if HasFlag(flags, PMF.LADDER) then
        if now - ply:GetDTInt(INT.jumpTime) >= LADDER_BOB_DELAY then return vel.z end
        return 0
    end
    return math_sqrt(vel.x * vel.x + vel.y * vel.y)
end

local function LandFraction(ply, now)
    local elapsed = now - ply:GetDTInt(INT.landTime)
    if elapsed <= 0 then return 0 end
    if elapsed < LAND_DIP_IN then return elapsed / LAND_DIP_IN end
    if elapsed < LAND_DIP_IN + LAND_DIP_OUT then return 1 - (elapsed - LAND_DIP_IN) / LAND_DIP_OUT end
    return 0
end

local function BobScale(wep)
    if IsValid(wep) and wep.GetViewBobScale ~= nil then return wep:GetViewBobScale() end
    return 1
end

local function FirstPerson(ply)
    return ply == LocalPlayer() and IW4.ShouldSimulate(ply) and not ply:ShouldDrawLocalPlayer()
end

hook.Add("CalcView", "IW4_ViewBob", function(ply, origin, angles)
    if IW4.PresentationBlocked() or IsValid(ply:GetNW2Entity("GW4X_StreakView"))
        or CoDHUD_RoundActiveCL and GW4X.Rules and GW4X.Rules.Value("thirdperson") == 1 then return end
    if not FirstPerson(ply) then return end
    local now = CurTime() * 1000
    local flags = ply:GetDTInt(INT.flags)
    local target = ply:GetDTInt(INT.vhTarget)
    local wep = ply:GetActiveWeapon()
    local ads = Weapons.AimFraction(wep)
    local speed = BobSpeed(ply, flags, now)
    local lightweight = IW4.HasPerk(ply, "specialty_lightweight")

    local cycle = DisplayCycle(ply:GetDTInt(INT.bobCycle))
    local phase = cycle / 255 * PI + cycle / 255 * PI + TWO_PI
    local scale = BobScale(wep)
    local vertical = (math_sin(phase + phase) + math_sin(phase * 4 + HALF_PI) * 0.2) * 0.75
        * Amplitude(flags, target, ads, speed, lightweight, VERTICAL)
    local horizontal = math_sin(phase) * Amplitude(flags, target, ads, speed, lightweight, HORIZONTAL)

    local startX, startY, startZ = origin.x, origin.y, origin.z
    origin.z = origin.z + vertical * scale
    if horizontal ~= 0 then
        local right = angles:Right()
        horizontal = horizontal * scale
        origin.x = right.x * horizontal + origin.x
        origin.y = right.y * horizontal + origin.y
        origin.z = horizontal * right.z + origin.z
    end

    origin.z = origin.z + LandFraction(ply, now) * ply:GetDTFloat(FLOAT.landChange)
    local floor = ply:GetPos().z + EYE_FLOOR
    if origin.z < floor then origin.z = floor end
    cameraOffset:SetUnpacked(origin.x - startX, origin.y - startY, origin.z - startZ)
    offsetFrame = FrameNumber()

    local effects = IW4.ViewEffects
    if effects ~= nil then effects.Apply(ply, angles, origin) end
end)

hook.Add("CalcViewModelView", "IW4_ViewBob", function(_, vm, _, _, pos)
    local ply = LocalPlayer()
    if pos == nil or not FirstPerson(ply) then return end
    if not IsValid(vm) or not MW_VIEWMODELS[vm:GetClass()] then
        if offsetFrame == FrameNumber() then pos:Add(cameraOffset) end
        return
    end
    local fraction = LandFraction(ply, CurTime() * 1000)
    if fraction == 0 then return end
    pos.z = ply:GetDTFloat(FLOAT.landChange) * VIEWMODEL_LAND_SCALE * fraction + pos.z
end)
