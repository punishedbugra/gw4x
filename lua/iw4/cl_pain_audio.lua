local IW4 = IW4

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local SysTime = SysTime
local math_floor = math.floor
local math_frexp = math.frexp
local math_ldexp = math.ldexp
local math_min = math.min

local enabled = IW4.ClientSetting("iw4_cl_pain_audio")

local FLOAT_MANTISSA = 16777216
local TRIGGER_HEALTH = 0.550000011920929
local LERP_OUT_RATE = 0.300000011920929
local LEVEL_DRY = 0.8999999761581421
local PAIN_DRY = 0.5
local FADE_IN = 1
local FADE_OUT = 2
local PAIN_DSP = 14
local NO_DSP = 0
local REAPPLY_DELAY = 0.1

local lastHealth = nil
local reapplyAt = nil

local function ShockOwnsDSP()
    return IW4.ShockOwnsDSP ~= nil and IW4.ShockOwnsDSP()
end

local PainAudio = {}
IW4.PainAudio = PainAudio

local inPain = false
local painValue = 0
local active = false
local dry = LEVEL_DRY
local dryGoal = LEVEL_DRY
local dryRate = 0
local lastTime = nil

local function Float32(value)
    if value == 0 then return 0 end
    local mantissa, exponent = math_frexp(value)
    return math_ldexp(math_floor(mantissa * FLOAT_MANTISSA + 0.5) / FLOAT_MANTISSA, exponent)
end

local function FadeDry(goal, seconds)
    dryGoal = goal
    dryRate = (goal - dry) / seconds
end

local function Start(ply)
    if active then return end
    active = true
    FadeDry(PAIN_DRY, FADE_IN)
    if not ShockOwnsDSP() then ply:SetDSP(PAIN_DSP, false) end
end

local function Stop(ply)
    if not active then return end
    active = false
    FadeDry(LEVEL_DRY, FADE_OUT)
    if not ShockOwnsDSP() then ply:SetDSP(NO_DSP, false) end
end

local function Target(ply)
    if ply:GetObserverMode() ~= OBS_MODE_IN_EYE then return ply end
    local target = ply:GetObserverTarget()
    if IsValid(target) and target:IsPlayer() then return target end
    return ply
end

local function Excluded(ply)
    if IW4.PresentationBlocked() then return true end
    local mode = ply:GetObserverMode()
    if mode ~= OBS_MODE_NONE and mode ~= OBS_MODE_IN_EYE then return true end
    return ply:GetViewEntity() ~= ply
end

local function HealthFraction(target)
    local health, maxHealth = target:Health(), target:GetMaxHealth()
    if health <= 0 or maxHealth <= 0 or not target:Alive() then return 0 end
    return Float32(math_min(health / maxHealth, 1))
end

local function UpdatePain(ply, elapsed)
    local fraction = HealthFraction(Target(ply))
    if not enabled:GetBool() or not IW4.Enabled() or fraction == 0 or Excluded(ply) then
        Stop(ply)
        painValue = 0
        inPain = false
        return
    end

    if inPain then
        if fraction == 1 then Stop(ply) else Start(ply) end
    elseif fraction <= TRIGGER_HEALTH then
        Start(ply)
        inPain = true
    else
        Stop(ply)
        return
    end

    local goal = 1 - fraction
    if goal < painValue then painValue = painValue - LERP_OUT_RATE * elapsed end
    if painValue < goal then painValue = goal end
    if painValue <= 0 then
        Stop(ply)
        painValue = 0
        inPain = false
    end
end

local function UpdateDry(elapsed)
    if dryRate == 0 then return end
    dry = dry + dryRate * elapsed
    if (dryRate > 0 and dry >= dryGoal) or (dryRate < 0 and dry <= dryGoal) then
        dry = dryGoal
        dryRate = 0
    end
end

function PainAudio.DryScale()
    return dry / LEVEL_DRY
end

function PainAudio.EqActive()
    return active
end

function PainAudio.DSP()
    return active and PAIN_DSP or nil
end

hook.Add("Think", "IW4_PainAudio", function()
    local now = SysTime()
    local elapsed = lastTime ~= nil and now - lastTime or 0
    lastTime = now
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    local wasActive = active
    UpdatePain(ply, elapsed)
    UpdateDry(elapsed)
    local health = Target(ply):Health()
    if wasActive and active and lastHealth ~= nil and health < lastHealth then reapplyAt = now + REAPPLY_DELAY end
    lastHealth = health
    if reapplyAt == nil or now < reapplyAt then return end
    reapplyAt = nil
    if active and not ShockOwnsDSP() then ply:SetDSP(PAIN_DSP, false) end
end)
