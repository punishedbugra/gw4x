local IW4 = IW4

local CurTime = CurTime
local IsValid = IsValid
local math_floor = math.floor
local math_frexp = math.frexp
local math_ldexp = math.ldexp
local math_max = math.max
local math_random = math.random
local pairs = pairs

local FRAME_MS = 50
local FRAMES_PER_SECOND = 20
local TRUNCATE_EPSILON = 9.313225746154785e-10
local FLOAT_MANTISSA = 16777216

local HARDCORE_MAX_HEALTH = 30
local REGEN_DISABLED_WAIT = 3
local MIN_KEPT_HEALTH = 2
local BREATHING_STOP_DELAY = 6000
local BREATHING_NEVER = -10000
local VERY_HURT_RAMP_DELAY = 3000
local BREATHING_FIRST_WAIT = 2
local BREATHING_POLL_WAIT = 0.2
local BREATHING_CLIP_WAIT = 0.784
local BREATHING_GAP_WAIT = 0.1
local BREATHING_GAP_RANDOM = 0.8

local function Float32(value)
    if value == 0 then return 0 end
    local mantissa, exponent = math_frexp(value)
    return math_ldexp(math_floor(mantissa * FLOAT_MANTISSA + 0.5) / FLOAT_MANTISSA, exponent)
end

local VERY_HURT_RATIO = Float32(0.55)
local REGEN_RATE = Float32(0.1)
local BREATHING_HURT_RATIO = Float32(0.35)

local states = {}

local function WaitTime(seconds)
    local frames = math_floor(Float32(Float32(seconds) * FRAMES_PER_SECOND) + TRUNCATE_EPSILON)
    if frames == 0 and seconds ~= 0 then frames = 1 end
    return frames * FRAME_MS
end

local function LevelTime()
    return math_floor(CurTime() * 1000)
end

local function Enabled()
    if not IW4.Enabled() then return false end
    return IW4.Setting("iw4_health_regen")
end

local function MaxHealth()
    if CoDHUD_RoundActive and GW4X.Rules then
        return GW4X.Rules.Value("hardcore") == 1 and HARDCORE_MAX_HEALTH or GW4X.Rules.Value("health")
    end
    if IW4.Setting("iw4_hardcore") then return HARDCORE_MAX_HEALTH end
    return math_floor(IW4.SettingNumber("iw4_max_health"))
end

local function RegenDelay()
    if CoDHUD_RoundActive and GW4X.Rules and (GW4X.Rules.Value("regen") == 0 or GW4X.Rules.Value("hardcore") == 1) then return 0 end
    if IW4.Setting("iw4_hardcore") then return 0 end
    return math_floor(IW4.SettingNumber("iw4_health_regen_time")) * 1000
end

local function SetNormalHealth(ply, normal)
    if normal > 1 then normal = 1 end
    local health = math_floor(Float32(normal * ply:GetMaxHealth()) + TRUNCATE_EPSILON)
    if health > 0 then ply:SetHealth(health) end
end

local function KeepHealth(ply)
    local health = math_max(ply:Health(), MIN_KEPT_HEALTH)
    ply:SetMaxHealth(health)
    ply:SetHealth(health)
    ply.IW4AppliedMaxHealth = health
end

local function RegenStep(ply, state, now)
    if IW4.InLastStand(ply) then return FRAME_MS end
    if state.keepPending then
        state.keepPending = false
        KeepHealth(ply)
        return FRAME_MS
    end

    local health, maxHealth = ply:Health(), ply:GetMaxHealth()
    if health >= maxHealth then
        state.oldHealth = maxHealth
        state.veryHurt = false
        return FRAME_MS
    end
    if health <= 0 then return nil end

    local ratio = Float32(health / maxHealth)
    if ratio <= VERY_HURT_RATIO then
        if not state.veryHurt then state.hurtTime = now end
        state.veryHurt = true
    end

    if health < state.oldHealth then
        state.oldHealth = health
        state.hurtTime = now
        state.breathingStopTime = now + BREATHING_STOP_DELAY
        return FRAME_MS
    end
    local delay = RegenDelay()
    if now - state.hurtTime < delay then return FRAME_MS end
    if delay <= 0 then
        if CoDHUD_RoundActive then return FRAME_MS end
        state.keepPending = true
        return WaitTime(REGEN_DISABLED_WAIT)
    end

    if now - state.recoverSoundTime > delay then
        state.recoverSoundTime = now
        IW4.PlayLocalSound(ply, IW4.Voice.Alias(ply, "breathing_better"))
    end

    local normal = 1
    if state.veryHurt then
        normal = ratio
        if now > state.hurtTime + VERY_HURT_RAMP_DELAY then normal = Float32(normal + REGEN_RATE) end
    end
    if normal >= 1 then normal = 1 end
    SetNormalHealth(ply, normal)
    state.oldHealth = ply:Health()
    return FRAME_MS
end

local function Breathes(state, now)
    return RegenDelay() > 0 or now <= state.breathingStopTime
end

local function BreathingStep(ply, state, now)
    if ply:Health() <= 0 then return false end
    local wait = WaitTime(BREATHING_POLL_WAIT)
    if ply:Health() < state.breathingCap and Breathes(state, now) then
        IW4.PlayLocalSound(ply, IW4.Voice.Alias(ply, "breathing_hurt"))
        wait = WaitTime(BREATHING_CLIP_WAIT) + WaitTime(BREATHING_GAP_WAIT + math_random() * BREATHING_GAP_RANDOM) + wait
    end
    state.nextBreathing = now + wait
    return true
end

local function Begin(ply, now)
    if ply:Health() <= 0 then
        states[ply] = nil
        return
    end
    local maxHealth = ply:GetMaxHealth()
    states[ply] = {
        oldHealth = maxHealth,
        veryHurt = false,
        hurtTime = 0,
        recoverSoundTime = 0,
        breathingStopTime = BREATHING_NEVER,
        keepPending = false,
        breathingCap = Float32(maxHealth * BREATHING_HURT_RATIO),
        nextRegen = now + WaitTime(FRAME_MS / 1000),
        nextBreathing = now + WaitTime(BREATHING_FIRST_WAIT) + WaitTime(BREATHING_POLL_WAIT)
    }
end

local function Run(ply, state, now)
    while state.nextRegen <= now do
        local wait = RegenStep(ply, state, state.nextRegen)
        if wait == nil then return false end
        state.nextRegen = state.nextRegen + wait
    end
    while state.nextBreathing <= now do
        if not BreathingStep(ply, state, state.nextBreathing) then return false end
    end
    return true
end

local DEFAULT_MAX_HEALTH = 100

local function ApplyMaxHealth(ply)
    local current = ply:GetMaxHealth()
    if current ~= DEFAULT_MAX_HEALTH and current ~= ply.IW4AppliedMaxHealth then return end
    local maxHealth = MaxHealth()
    ply:SetMaxHealth(maxHealth)
    ply:SetHealth(maxHealth)
    ply.IW4AppliedMaxHealth = maxHealth
end

hook.Add("PlayerSpawn", "IW4_HealthRegen", function(ply)
    local spawnTime = LevelTime()
    timer.Simple(0, function()
        if not IsValid(ply) then return end
        if IW4.Enabled() and ply:Alive() then ApplyMaxHealth(ply) end
        Begin(ply, spawnTime)
    end)
end)

hook.Add("PostPlayerDeath", "IW4_HealthRegen", function(ply)
    states[ply] = nil
end)

hook.Add("PlayerDisconnected", "IW4_HealthRegen", function(ply)
    states[ply] = nil
end)

hook.Add("Tick", "IW4_HealthRegen", function()
    local now = LevelTime()
    local enabled = Enabled()
    for ply, state in pairs(states) do
        if not IsValid(ply) or not ply:Alive() then
            states[ply] = nil
        elseif not enabled then
            state.nextRegen = now + FRAME_MS
            state.nextBreathing = now + FRAME_MS
        elseif not Run(ply, state, now) then
            states[ply] = nil
        end
    end
end)
