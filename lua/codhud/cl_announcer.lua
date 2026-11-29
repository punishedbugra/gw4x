---- [ CLIENT ANNOUNCER & MUSIC ] ----

-- Queue system
CoDHUD_AnnouncerQueue = CoDHUD_AnnouncerQueue or {}
CoDHUD_AnnouncerPlaying = CoDHUD_AnnouncerPlaying or false
CoDHUD_AnnouncerNextTime = CoDHUD_AnnouncerNextTime or 0
CoDHUD_ActiveAnnouncerChannel = CoDHUD_ActiveAnnouncerChannel or nil

-- Cache
CoDHUD_AnnouncerCache = {}

-- Music check
CoDHUD_CurrentMusic = CoDHUD_CurrentMusic or nil
CoDHUD_MusicVolumeScale = CoDHUD_MusicVolumeScale or 1

local ANNOUNCER_COOLDOWN = 1 -- small gap between lines

local Subtitles = {}
local announcerRequest, musicRequest = 0, 0
local announcerScope, musicScope, suspendedMusic
local countdownMusic, countdownRequest = nil, 0

local function menuActive()
	local scene = GW4X and GW4X.MenuScene
	return scene and scene.IsActive() or false
end

local function audioDisabled()
	local disabled = GetConVar("codhud_quickdisable_audio")
	return disabled and disabled:GetBool() or false
end

function CoDHUD_StopCountdownMusic()
	countdownRequest = countdownRequest + 1
	if IsValid(countdownMusic) then countdownMusic:Stop() end
	countdownMusic = nil
end

function CoDHUD_PlayCountdownMusic(path)
	local enabled = GetConVar("codhud_enable_music")
	if audioDisabled() or not enabled:GetBool() then return end
	CoDHUD_StopCountdownMusic()
	local request = countdownRequest
	-- This cue plays through the transition into the match and any round-end audio.
	sound.PlayFile("sound/codhud/" .. path, "noplay", function(channel)
		if not IsValid(channel) then return end
		if request ~= countdownRequest or audioDisabled() or not enabled:GetBool() then
			channel:Stop()
			return
		end
		countdownMusic = channel
		channel:SetVolume(GetConVar("snd_musicvolume"):GetFloat())
		channel:Play()
	end)
end

hook.Add("ShutDown", "CoDHUD.CountdownMusic", CoDHUD_StopCountdownMusic)

function CoDHUD_AddSubtitle(speaker, text, duration)
    table.insert(Subtitles, {
        speaker = speaker,
        text = text,
        spawnTime = CurTime(),
        dieTime = CurTime() + duration + 1
    })
end

function CoDHUD_AddSubtitleFromSound(path, duration)
    local hud = CoDHUD_GetHUDType()

    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    local faction = ply:GetNW2String("CoDHUD_Faction", "")

    if faction == "" then
        faction = cookie.GetString("CoDHUD_SelectedFaction", "rangers")
    end

    -- filename without extension
    local key = string.GetFileFromFilename(path)
    key = string.StripExtension(key)

    -- folder before filename
    local folder = string.GetPathFromFilename(path)
    folder = string.TrimRight(folder, "/")

    local group = string.GetFileFromFilename(folder)

    local subtitleKey = string.format( "CoDHUD.Sub.%s.%s.%s", hud, group, string.lower(key) )
    local speakerKey = string.format( "CoDHUD.SubName.%s.%s", hud, faction )
    local subtitle = language.GetPhrase(subtitleKey)

    if subtitle == subtitleKey then return end

    local speaker = language.GetPhrase(speakerKey)

    CoDHUD_AddSubtitle(speaker, subtitle, duration or 2)
	-- print(speaker, subtitle, duration)
end

local function CoDHUD_FinishAnnouncer()
	announcerRequest = announcerRequest + 1
	if IsValid(CoDHUD_ActiveAnnouncerChannel) then
		CoDHUD_ActiveAnnouncerChannel:Stop()
	end

	CoDHUD_ActiveAnnouncerChannel = nil
	CoDHUD_AnnouncerPlaying = false
	announcerScope = nil
	CoDHUD_AnnouncerNextTime = CurTime() + ANNOUNCER_COOLDOWN
end

function CoDHUD_StopAnnouncerScope(scope)
	for i = #CoDHUD_AnnouncerQueue, 1, -1 do
		if CoDHUD_AnnouncerQueue[i].scope == scope then table.remove(CoDHUD_AnnouncerQueue, i) end
	end
	if announcerScope == scope then
		CoDHUD_FinishAnnouncer()
		Subtitles = {}
	end
	if musicScope == scope then
		musicRequest = musicRequest + 1
		local channel = CoDHUD_CurrentMusic
		CoDHUD_CurrentMusic, musicScope = nil, nil
		if suspendedMusic == channel then suspendedMusic = nil end
		if IsValid(channel) then channel:Stop() end
	end
end

local function CoDHUD_ProcessAnnouncerQueue()
	if menuActive() or audioDisabled() then return end
	if CoDHUD_AnnouncerPlaying then return end
	if #CoDHUD_AnnouncerQueue == 0 then return end
	if CurTime() < CoDHUD_AnnouncerNextTime then return end

	local entry = table.remove(CoDHUD_AnnouncerQueue, 1)

	if not entry then return end

	CoDHUD_AnnouncerPlaying = true
	announcerScope = entry.scope
	announcerRequest = announcerRequest + 1
	local request = announcerRequest

	sound.PlayFile("sound/" .. entry.path, "noplay", function(chan, errCode, errStr)
		if request ~= announcerRequest then
			if IsValid(chan) then chan:Stop() end
			return
		end
		if menuActive() or audioDisabled() or not GetConVar("codhud_enable_announcer"):GetBool() then
			if IsValid(chan) then chan:Stop() end
			CoDHUD_FinishAnnouncer()
			return
		end
		if not IsValid(chan) then
			CoDHUD_FinishAnnouncer()
			return
		end

		CoDHUD_ActiveAnnouncerChannel = chan

		chan:SetVolume(1)
		chan:Play()

		local duration = chan:GetLength()

		-- MP3 safety fallback
		if not duration or duration <= 0 then
			duration = 2
		end
		
		CoDHUD_AddSubtitleFromSound(entry.path, duration)

		-- failsafe timeout
		timer.Simple(duration + 0.1, function()
			if CoDHUD_ActiveAnnouncerChannel ~= chan then
				return
			end

			CoDHUD_FinishAnnouncer()
		end)

		if chan.SetEndCallback then
			chan:SetEndCallback(function()
				if CoDHUD_ActiveAnnouncerChannel ~= chan then
					return
				end

				CoDHUD_FinishAnnouncer()
			end)
		end
	end)
end

hook.Add("Think", "CoDHUD_AnnouncerQueue_Think", CoDHUD_ProcessAnnouncerQueue)

-- Helper to play sounds with toggle checks
function CoDHUD_PlayAnnouncerSound(path, isMusic, volume, scope, interrupt)
	if not isstring(path) or path == "" or menuActive() or audioDisabled() then return end
	CoDHUD_MusicVolumeScale = GetConVar("snd_musicvolume"):GetFloat() or 1

	if isMusic then

		if not GetConVar("codhud_enable_music"):GetBool() then
			return
		end
		musicRequest = musicRequest + 1
		local request = musicRequest
		musicScope = scope

		-- stop previous music immediately
		if IsValid(CoDHUD_CurrentMusic) then
			CoDHUD_CurrentMusic:Stop()
			CoDHUD_CurrentMusic = nil
		end

		sound.PlayFile("sound/codhud/" .. path, "noplay", function(chan, errCode, errStr)
			if request ~= musicRequest then
				if IsValid(chan) then chan:Stop() end
				return
			end
			if menuActive() or audioDisabled() or not GetConVar("codhud_enable_music"):GetBool() then
				if IsValid(chan) then chan:Stop() end
				return
			end
			if not IsValid(chan) then
				return
			end

			CoDHUD_CurrentMusic = chan


			chan:SetVolume( (CoDHUD_MusicVolumeScale or 1) * (volume or 1) )
			chan:Play()

			-- cleanup when finished
			if chan.SetEndCallback then
				chan:SetEndCallback(function()

					if CoDHUD_CurrentMusic == chan then
						CoDHUD_CurrentMusic = nil
						musicScope = nil
					end
				end)
			end
		end)

		return
	else
		if not GetConVar("codhud_enable_announcer"):GetBool() then
			return
		end
	end

	if interrupt then
		table.Empty(CoDHUD_AnnouncerQueue)
		CoDHUD_FinishAnnouncer()
		CoDHUD_AnnouncerNextTime = 0
		Subtitles = {}
	end
	table.insert(CoDHUD_AnnouncerQueue, { path = path, scope = scope })
	if interrupt then CoDHUD_ProcessAnnouncerQueue() end
end

-- BASS channels bypass Source's soundfade. Suspend gameplay music explicitly;
-- discard contextual voice lines rather than replaying stale combat on return.
hook.Add("GW4XMenuSceneChanged", "CoDHUD.MenuAudio", function(active)
	if active then
		CoDHUD_StopAnnouncerScope("round_start")
		musicRequest = musicRequest + 1
		CoDHUD_AnnouncerQueue = {}
		CoDHUD_FinishAnnouncer()
		Subtitles = {}
		if IsValid(CoDHUD_CurrentMusic) then
			suspendedMusic = CoDHUD_CurrentMusic
			suspendedMusic:Pause()
		end
	elseif IsValid(suspendedMusic) then
		if CoDHUD_CurrentMusic == suspendedMusic and not audioDisabled()
			and GetConVar("codhud_enable_music"):GetBool() then
			suspendedMusic:Play()
		else
			suspendedMusic:Stop()
		end
		suspendedMusic = nil
	end
end)

-- Resolve announcer sound with language + suffix fallback
function CoDHUD_GetAnnouncerSound(keys)

	if isstring(keys) then
		keys = { keys }
	end
	if not istable(keys) then return end

	local ply = LocalPlayer()
	if not IsValid(ply) then return nil end

	local faction = ply:GetNW2String("CoDHUD_Faction", "")

	if faction == "" then
		faction = cookie.GetString( "CoDHUD_SelectedFaction", "rangers" )
	end

	local hud = CoDHUD_GetHUDType()
	local factions = CoDHUD.Factions[hud]
	local voice = factions and (factions[faction] or factions.rangers)
	if not voice or not voice.voicepath then return end
	local voicePath = voice.voicepath
	local lang = GetConVar("gmod_language"):GetString() or "en"
	local forceEnglish = GetConVar("codhud_enable_announcer_english"):GetBool()

	if forceEnglish then
		lang = "en"
	end

	local function tryLang(l)
		for _, key in ipairs(keys) do
			local cacheKey = hud .. "|" .. voicePath .. "|" .. l .. "|" .. key

			-- build cache once
			if not CoDHUD_AnnouncerCache[cacheKey] then
				local folder = "codhud/announcer/" .. hud .. "/" .. l .. "/" .. string.GetPathFromFilename(voicePath)
				local prefix = string.lower(string.GetFileFromFilename(voicePath) .. key)
				local candidates, seen = {}, {}
				for _, extension in ipairs({".wav", ".mp3"}) do
					local files = file.Find("sound/" .. folder .. "*" .. extension, "GAME") or {}
					for _, filename in ipairs(files) do
						local stem = string.StripExtension(string.lower(filename))
						local suffix = stem:sub(#prefix + 1)
						if not seen[stem] and string.StartWith(stem, prefix)
							and (suffix == "" or suffix:match("^_?%d+$")) then
							seen[stem] = true
							candidates[#candidates + 1] = folder .. filename
						end
					end
				end

				CoDHUD_AnnouncerCache[cacheKey] = candidates
			end

			local candidates =
				CoDHUD_AnnouncerCache[cacheKey]

			if candidates and #candidates > 0 then
				local selected = candidates[math.random(#candidates)]

				return selected
			end
		end

		return nil
	end

	return tryLang(lang) or (lang ~= "en" and tryLang("en") or nil)
end

local function CoDHUD_ShouldHideHUD()
    if gui.IsGameUIVisible() then return true end
    if gui.IsConsoleVisible() then return true end
    if vgui.CursorVisible() then return true end
    if IsValid(ScoreBoard) then return true end -- fallback safety
    if CoDHUD_ScoreboardOpened then return true end -- fallback safety
    return false
end

-- [[ RENDERING ]]
hook.Add("DrawOverlay", "CoDHUD_Subtitles_Draw", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if CoDHUD.InReplay then return end
    if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
    if (not GetConVar("codhud_enable_subtitles"):GetBool()) or GetConVar("codhud_quickdisable_hud"):GetBool() then return end

    if CoDHUD_ShouldHideHUD() then return end

	if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].Subtitles then
		CoDHUD[CoDHUD_GetHUDType()].Subtitles(Subtitles)
	end
end)
