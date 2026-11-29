local VO = GW4X.Battlechatter
if VO.StopAll then VO.StopAll() end
local enabled = CreateClientConVar("gw4x_battlechatter_enable", "1", true, false, "Enable faction soldier battlechatter.")
local volume = CreateClientConVar("gw4x_battlechatter_volume", "1", true, false, "Battlechatter volume.", 0, 1)
local playing = {}

local function suppressed()
    if GW4X.Killcam and GW4X.Killcam.IsActive and GW4X.Killcam.IsActive() then return true end
    if not enabled:GetBool() then return true end
    local quickDisable = GetConVar("codhud_quickdisable_audio")
    if quickDisable and quickDisable:GetBool() then return true end
    local serverEnabled = GetConVar("gw4x_battlechatter_server")
    if serverEnabled and not serverEnabled:GetBool() then return true end
    local scene = GW4X.MenuScene
    if scene and scene.IsActive and scene.IsActive() then return true end
    local pause = GW4X.CODPauseMenu
    if pause and pause.IsOpen and pause.IsOpen() then return true end
    local loadout = GW4X.LoadoutMenu
    return loadout and loadout.IsOpen and loadout.IsOpen() or false
end

function VO.StopAll()
    for speaker, entry in pairs(playing) do
        entry.sound:Stop()
        playing[speaker] = nil
    end
end

net.Receive("GW4X.Battlechatter.Play", function()
    local speaker = net.ReadEntity()
    local factionID, eventID, variant = net.ReadUInt(3), net.ReadUInt(5), net.ReadUInt(5)
    local faction, event = VO.Factions[factionID], VO.Events[eventID]
    if suppressed() or not IsValid(speaker) or not speaker:IsPlayer() or not speaker:Alive() then return end
    local clips = event and VO.Sounds[faction] and VO.Sounds[faction][event.key]
    local path = clips and clips[variant]
    if not path then return end
    if playing[speaker] then playing[speaker].sound:Stop() playing[speaker] = nil end
    local patch = CreateSound(speaker, path)
    if not patch then return end
    local gain = math.Clamp(volume:GetFloat(), 0, 1)
    patch:SetSoundLevel(75)
    patch:PlayEx(gain, 100)
    playing[speaker] = { sound = patch, gain = gain }
end)

hook.Add("Think", "GW4X.Battlechatter.Playback", function()
    -- Stop clips that began before opening any menu; never replay stale chatter
    -- when returning to the match. No world sounds or unrelated channels change.
    if suppressed() then VO.StopAll() return end
    local gain = math.Clamp(volume:GetFloat(), 0, 1)
    for speaker, entry in pairs(playing) do
        if not IsValid(speaker) or not speaker:Alive() or not entry.sound:IsPlaying() then
            entry.sound:Stop()
            playing[speaker] = nil
        elseif gain ~= entry.gain then
            entry.sound:ChangeVolume(gain)
            entry.gain = gain
        end
    end
end)
hook.Add("ShutDown", "GW4X.Battlechatter.Stop", VO.StopAll)
