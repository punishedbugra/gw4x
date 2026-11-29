local IW4 = IW4

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local FrameTime = FrameTime
local math_AngleDifference = math.AngleDifference
local math_Clamp = math.Clamp
local sound_PlayFile = sound.PlayFile

local Shellshock = IW4.Shellshock
local ALIASES = IW4.SOUND_ALIASES
local channelScale = IW4.SoundChannelScale

local enabled = IW4.ClientSetting("iw4_cl_explosion_effects")

local ROOM_DSP = {underwater = 14}
local DSP_OFF = 0
local DSP_REFRESH = 0.25
local ROOM_THRESHOLD = 0.5
local LOOP_FILE, LOOP_VOLUME = 1, 3
local ENGINE_CHANNELS = {
    [CHAN_AUTO] = 3,
    [CHAN_WEAPON] = 21,
    [CHAN_VOICE] = 24,
    [CHAN_ITEM] = 18,
    [CHAN_BODY] = 14,
    [CHAN_STREAM] = 32,
    [CHAN_STATIC] = 3,
    [CHAN_VOICE2] = 24,
    [CHAN_VOICE_BASE] = 24
}
local SHOCK_CHANNEL = 36

local roomDSP = DSP_OFF
local nextDSP = 0
local loop = nil
local loopAlias = nil
local endTime = 0

local function ResetMix()
    for channel in pairs(channelScale) do channelScale[channel] = nil end
end

local function BaseDSP()
    local pain = IW4.PainAudio
    return pain ~= nil and pain.DSP() or DSP_OFF
end

local function SetRoom(ply, dsp)
    if dsp == nil then
        if roomDSP == DSP_OFF then return end
        roomDSP = DSP_OFF
        ply:SetDSP(BaseDSP(), false)
        return
    end
    local now = RealTime()
    if dsp == roomDSP and now < nextDSP then return end
    roomDSP = dsp
    nextDSP = now + DSP_REFRESH
    ply:SetDSP(dsp, false)
end

function IW4.ShockOwnsDSP()
    return roomDSP ~= DSP_OFF
end

local function StopLoop()
    if loop ~= nil and IsValid(loop.channel) then loop.channel:Stop() end
    loop = nil
    loopAlias = nil
end

local function PlayLoop(name, silentName, blend)
    local alias = ALIASES[name]
    local entry = alias and alias[1]
    if entry == nil or not entry[LOOP_FILE] then
        StopLoop()
        return
    end
    local silent = ALIASES[silentName]
    local silentVolume = silent and silent[1] and silent[1][LOOP_VOLUME] or 0
    local volume = (entry[LOOP_VOLUME] + (silentVolume - entry[LOOP_VOLUME]) * blend) * (channelScale[SHOCK_CHANNEL] or 1)
    if loopAlias ~= name then
        StopLoop()
        loopAlias = name
        local state = {volume = volume}
        loop = state
        sound_PlayFile("sound/" .. entry[LOOP_FILE], "noplay", function(channel)
            if not IsValid(channel) then return end
            if loop ~= state then
                channel:Stop()
                return
            end
            state.channel = channel
            channel:EnableLooping(true)
            channel:SetVolume(state.volume)
            channel:Play()
        end)
        return
    end
    loop.volume = volume
    if IsValid(loop.channel) then loop.channel:SetVolume(volume) end
end

local function Deactivate(ply)
    ResetMix()
    StopLoop()
    SetRoom(ply, nil)
end

local function MixFraction(shock, elapsed, duration)
    local fadeIn, fadeOut = shock.soundFadeInTime, shock.soundFadeOutTime
    local untilEnd = duration + fadeOut + shock.soundModEndDelay - elapsed
    if elapsed < fadeIn then return elapsed / fadeIn end
    if untilEnd > fadeOut then return 1 end
    if untilEnd > 0 then return untilEnd / fadeOut end
    return 0
end

local function UpdateEnd(shock, start, duration, now)
    local ends = start + duration + shock.soundLoopEndDelay
    if now >= ends then
        if ends == endTime then return end
        endTime = ends
        IW4.PlayLocalAlias(shock.soundEnd)
    elseif endTime ~= 0 then
        endTime = 0
        IW4.PlayLocalAlias(shock.soundEndAbort)
    end
end

local function UpdateAudio(ply, now)
    if IW4.PresentationBlocked() then Deactivate(ply) return end
    local shock, start, duration = Shellshock.Get(ply)
    local elapsed = now - start
    if shock == nil or start == 0 or elapsed < 0 or not shock.sound or not enabled:GetBool() then
        Deactivate(ply)
        return
    end

    local mix = MixFraction(shock, elapsed, duration)
    local volumes = shock.volumes
    for i = 1, #volumes do
        channelScale[i - 1] = 1 + (volumes[i] - 1) * mix
    end
    SetRoom(ply, mix >= ROOM_THRESHOLD and ROOM_DSP[shock.soundRoomType] or nil)

    local loopLeft = duration + shock.soundLoopEndDelay + shock.soundLoopFadeTime - elapsed
    if loopLeft > 0 then
        local blend = 0
        local fade = shock.soundLoopFadeTime
        if fade ~= 0 and loopLeft <= fade then blend = 1 - loopLeft / fade end
        PlayLoop(shock.soundLoop, shock.soundLoopSilent, blend)
    else
        StopLoop()
    end
    UpdateEnd(shock, start, duration, now)
end

hook.Add("Think", "IW4_ShockAudio", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    if not IW4.Enabled() then
        Deactivate(ply)
        return
    end
    UpdateAudio(ply, IW4.Now())
end)

hook.Add("EntityEmitSound", "IW4_ShockAudio", function(data)
    if next(channelScale) == nil then return end
    local scale = channelScale[ENGINE_CHANNELS[data.Channel] or 3]
    if scale == nil or scale >= 1 then return end
    data.Volume = (data.Volume or 1) * scale
    return true
end)

local function LookControl(ply, now)
    local shock, start, duration = Shellshock.Get(ply)
    if shock == nil or start == 0 or not shock.lookControl then return nil end
    local elapsed = now - start
    if elapsed < 0 then return nil end
    local remaining = duration - elapsed
    local fade = shock.lookFadeTime
    if remaining >= fade then return shock.lookSensitivity, shock.lookMaxPitchSpeed, shock.lookMaxYawSpeed end
    if remaining <= 0 then return nil end
    local fraction = remaining / fade
    return (shock.lookSensitivity - 1) * fraction + 1, shock.lookMaxPitchSpeed / fraction,
        shock.lookMaxYawSpeed / fraction
end

local function Limit(delta, speed, frameTime)
    if speed <= 0 then return delta end
    local limit = speed * frameTime
    return math_Clamp(delta, -limit, limit)
end

local lastAngles = nil

hook.Add("CreateMove", "IW4_ShockLook", function(cmd)
    if IW4.PresentationBlocked() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    local angles = cmd:GetViewAngles()
    local sensitivity, maxPitch, maxYaw
    if IW4.Enabled() and ply:Alive() then
        sensitivity, maxPitch, maxYaw = LookControl(ply, IW4.Now())
    end
    if sensitivity == nil or lastAngles == nil then
        lastAngles = angles
        return
    end
    local frameTime = FrameTime()
    local pitch = Limit(math_AngleDifference(angles.p, lastAngles.p) * sensitivity, maxPitch, frameTime)
    local yaw = Limit(math_AngleDifference(angles.y, lastAngles.y) * sensitivity, maxYaw, frameTime)
    angles.p = math_Clamp(lastAngles.p + pitch, -89, 89)
    angles.y = lastAngles.y + yaw
    cmd:SetViewAngles(angles)
    lastAngles = angles
end)

hook.Add("ShutDown", "IW4_ShockAudio", function()
    local ply = LocalPlayer()
    if IsValid(ply) then Deactivate(ply) end
end)
