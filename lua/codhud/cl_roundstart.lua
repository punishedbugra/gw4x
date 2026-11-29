---- [ CLIENT ROUND START ] ----


local CFG = {
    HEADER_X         = 960,
    HEADER_Y         = 150,
    HEADER_WRITE     = 2.1,
    HEADER_ERASE     = 0.7,

    ICON_X    = 896,
    ICON_Y    = 180,
    ICON_SIZE = 134,
    ICON_FADE = 1.0,

    TIMER_X          = 960,
    TIMER_Y          = 540,
    STATIC_Y_OFFSET  = -85,

    OBJ_X         = 960,
    OBJ_Y         = 205,
    OBJ_WRITE     = 2.1,
    OBJ_HANG      = 3.0,
    OBJ_ERASE     = 0.7,
}

local OBJ_GLOW           = Color(0, 220, 80)
local COUNTDOWN_DURATION = 5

local rs_active      = false
local rs_phase       = "idle"
local rs_ready       = false
local rs_seq_start   = 0
local rs_phase_start = 0

local rs_short      = ""
local rs_glow       = Color(255, 255, 255)
local rs_icon_mat   = nil
local rs_icon_alpha = 0

local rs_remaining = 0
local rs_last_dig  = -1
local rs_dig_scale = 1.0

local rs_bw         = 0
local rs_boost_done = false
local roundSerial, factionRound, announcedRound, musicRound, objectiveRound, startMessage
CoDHUD_ActiveGamemodeCL	= "dm"
CoDHUD_RoundActiveCL = false
CoDHUD_RoundStartingCL = false
CoDHUD_RoundStartReadyTimeCL = 0
CoDHUD_RoundStateKnownCL = false

local rs_header = nil
local rs_objective = nil

CoDHUD_RoundEndTime = 0
CoDHUD_MatchMaxTime = 0

local sb_open = false

hook.Add("ScoreboardShow", "CoDHUD_RS_SBShow", function() sb_open = true  end)
hook.Add("ScoreboardHide", "CoDHUD_RS_SBHide", function() sb_open = false end)

local function DrawSqueezedText(text, font, x, y, color, squeeze, squeezeOne, align, squeezeOneBefore, outlineW)
    local str = tostring(text)
    surface.SetFont(font)

    local totalW = 0
    for i = 1, #str do
        local char     = str:sub(i, i)
        local nextChar = str:sub(i + 1, i + 1)
        local w = surface.GetTextSize(char)
        totalW = totalW + w
        if i < #str then
            local gap = (char == "1") and squeezeOne or (nextChar == "1" and squeezeOneBefore or squeeze)
            totalW = totalW + gap
        end
    end

    local runX = (align == 1) and (x - totalW/2) or (align == 2 and x or x - totalW)

    for i = 1, #str do
        local char     = str:sub(i, i)
        local nextChar = str:sub(i + 1, i + 1)
        local o        = outlineW or 0
        local outlineCol = Color(0, 0, 0, color.a)

		draw.SimpleTextOutlined( char, font, runX, y, color, 0, 1, o, outlineCol )

        local w = surface.GetTextSize(char)
        if i < #str then
            local gap = (char == "1") and squeezeOne or (nextChar == "1" and squeezeOneBefore or squeeze)
            runX = runX + w + gap
        end
    end
end

local function CoDHUD_RS_Start(gamemode, timestart, ready)
    local lp = LocalPlayer()
    if not IsValid(lp) then return end

    local fkey = lp:GetNW2String("CoDHUD_Faction", "rangers")
    if not CoDHUD.Factions[CoDHUD_GetHUDType()][fkey] then fkey = "rangers" end
    local fdata = CoDHUD.Factions[CoDHUD_GetHUDType()][fkey]

	local matchtimestart = timestart

	if _G.CoDHUD_MedalSystem then _G.CoDHUD_MedalSystem.Clear() end

	-- prevent suspense music from interfering with spawn theme
	timer.Remove("CoDHUD_SuspenseTimer")

    rs_active      = true
    rs_phase       = "faction"
    rs_ready       = ready
    rs_seq_start   = CurTime()
    rs_phase_start = CurTime()
    rs_boost_done  = false
	CoDHUD_ActiveGamemodeCL    = gamemode

    rs_short      = fdata.spawntheme
    rs_glow       = fdata.glow
    rs_icon_mat   = Material(fdata.spawnIcon, "smooth")
    rs_icon_alpha = 0

    rs_remaining = matchtimestart
    rs_last_dig  = -1
    rs_dig_scale = 1.0

    rs_bw = 1

    _G.CoDHUD_RoundActiveCL = true
	_G.CoDHUD_RoundStartingCL = true
	_G.CoDHUD_RoundStateKnownCL = true
	_G.CoDHUD_RoundStartReadyTimeCL = CurTime() + math.max(tonumber(matchtimestart) or 0, 0.15)

	if ready and factionRound ~= roundSerial and CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].RoundStart then
		factionRound = roundSerial
		CoDHUD[CoDHUD_GetHUDType()].RoundStart(fdata.name, rs_glow, rs_icon_mat, fdata.short)
	end

end

local function CoDHUD_RS_End()
    rs_active     = false
    rs_phase      = "idle"
end

hook.Add("Think", "CoDHUD_RS_Think", function()
    if not _G.CoDHUD_RoundActiveCL then return end
    if not rs_active then return end

    local now = CurTime()

	if rs_header then
		rs_header:Update()
	end

	if rs_objective then
		rs_objective:Update()
	end

    if rs_phase == "faction" then
		if not rs_ready or GetGlobalBool("GW4X_WaitingForTeams",false) then return end
		local elapsed = now - rs_seq_start
		local exact_time_left = math.max(0, rs_remaining - elapsed)
        if musicRound ~= roundSerial and exact_time_left <= 16 and not CoDHUD_IsRoundEnding and rs_short ~= "" then
            musicRound = roundSerial
            CoDHUD_PlayCountdownMusic("music/" .. CoDHUD_GetHUDType() .. "/" .. rs_short)
        end
        if announcedRound ~= roundSerial and not (GW4X.MenuScene and GW4X.MenuScene.IsActive()) then
            announcedRound = roundSerial
            local hud = CoDHUD_GetHUDType()
            local modes = CoDHUD.Gamemodes[hud]
            local sound = CoDHUD_GetAnnouncerSound(modes.Callouts[CoDHUD_ActiveGamemodeCL] or modes.Callouts.war)
            if sound then CoDHUD_PlayAnnouncerSound(sound,false,nil,"round_start") end
        end

        if exact_time_left > 3 then
            rs_bw = 1
        elseif exact_time_left > 0 then
            rs_bw = exact_time_left / 3
        else
            rs_bw = 0
        end

        if exact_time_left <= 0 then
            rs_phase       = "erase_faction"
            rs_phase_start = now
			_G.CoDHUD_RoundStartingCL = false
        end

    elseif rs_phase == "erase_faction" then
        local erase_t = math.max(0.01, CFG.HEADER_ERASE)
        local elapsed = now - rs_phase_start

        if not rs_boost_done and objectiveRound ~= roundSerial and not (GW4X.MenuScene and GW4X.MenuScene.IsActive()) then
            rs_boost_done = true
            objectiveRound = roundSerial
            local serial = roundSerial
			timer.Simple( 0.1, function()
				if roundSerial ~= serial or CoDHUD_IsRoundEnding or not CoDHUD_RoundActiveCL then return end
				local sound = CoDHUD_GetAnnouncerSound({ CoDHUD.Gamemodes[CoDHUD_GetHUDType()].Boosts[CoDHUD_ActiveGamemodeCL] or CoDHUD.Gamemodes[CoDHUD_GetHUDType()].Boosts["war"] })
				if sound then CoDHUD_PlayAnnouncerSound(sound, false, nil, "round_start") end
			end)
        end

        if elapsed >= erase_t then
            rs_phase       = "objective"
            rs_phase_start = now

			if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].ChallengeComplete then
				CoDHUD[CoDHUD_GetHUDType()].RoundStartObjective(CoDHUD.Gamemodes[CoDHUD_GetHUDType()].Hints[CoDHUD_ActiveGamemodeCL] or CoDHUD.Gamemodes[CoDHUD_GetHUDType()].Hints["war"])
			end
        end

	elseif rs_phase == "objective" then
		if rs_objective and rs_objective:IsDone() then
			CoDHUD_RS_End()
		end
	end
end)

hook.Add("HUDPaint", "CoDHUD_RS_Draw", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if CoDHUD.InReplay then return end
    if GW4X and GW4X.CODPauseMenu and GW4X.CODPauseMenu.IsOpen and GW4X.CODPauseMenu.IsOpen() then return end
    if not rs_active then return end
    if sb_open then return end
    if not IsValid(LocalPlayer()) then return end
	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

    if rs_phase == "faction" then
        local elapsed = CurTime() - rs_seq_start
		local disp = math.max(0, math.ceil(rs_remaining - elapsed))

		if CoDHUD[CoDHUD_GetHUDType()] and CoDHUD[CoDHUD_GetHUDType()].RoundStartTimer then
			local waiting = not rs_ready or GetGlobalBool("GW4X_WaitingForTeams",false)
			CoDHUD[CoDHUD_GetHUDType()].RoundStartTimer(waiting and -1 or disp)
		end
    end
end)

hook.Add("RenderScreenspaceEffects", "CoDHUD_RS_BW", function()
    if not rs_active then return end
    if sb_open then return end
    if rs_bw <= 0 then return end

    DrawColorModify({
        ["$pp_colour_addr"]       = 0,
        ["$pp_colour_addg"]       = 0,
        ["$pp_colour_addb"]       = 0,
        ["$pp_colour_brightness"] = 0,
        ["$pp_colour_contrast"]   = 1,
        ["$pp_colour_colour"]     = 1 - rs_bw,
        ["$pp_colour_mulr"]       = 0,
        ["$pp_colour_mulg"]       = 0,
        ["$pp_colour_mulb"]       = 0,
    })
end)

local function StartRoundWhenReady(message)
    if startMessage ~= message or CoDHUD_IsRoundEnding then return end
    if not IsValid(LocalPlayer()) then
        timer.Simple(0.1, function()
            StartRoundWhenReady(message)
        end)
        return
    end

    local gamemode, timestart = message.mode, message.remaining
    if not message.starting then
        CoDHUD_ActiveGamemodeCL = gamemode
        _G.CoDHUD_RoundActiveCL, _G.CoDHUD_RoundStateKnownCL = true, true
        _G.CoDHUD_RoundStartingCL = false
        _G.CoDHUD_RoundStartReadyTimeCL = 0
        return
    end
    if LocalPlayer():Team() == TEAM_SPECTATOR or GW4X and GW4X.Deployment and GW4X.Deployment.IsPending() then
        CoDHUD_RS_End()
        CoDHUD_ActiveGamemodeCL = gamemode
        _G.CoDHUD_RoundActiveCL, _G.CoDHUD_RoundStateKnownCL = true, true
        _G.CoDHUD_RoundStartingCL = timestart > 0
        _G.CoDHUD_RoundStartReadyTimeCL = CurTime() + math.max(timestart, 0)
        return
    end
    CoDHUD_RS_Start(gamemode, timestart, message.ready)
end

net.Receive("CoDHUD_RoundState", function()
	_G.CoDHUD_RoundActiveCL = net.ReadBool()
	_G.CoDHUD_RoundStartingCL = net.ReadBool()
	_G.CoDHUD_IsRoundEnding = net.ReadBool()
	CoDHUD_ActiveGamemodeCL = net.ReadString()
	_G.CoDHUD_RoundStartReadyTimeCL = CurTime() + net.ReadFloat()
	_G.CoDHUD_RoundStateKnownCL = true
end)

hook.Add("InitPostEntity", "CoDHUD_RequestInitialRoundState", function()
	net.Start("CoDHUD_RequestRoundState")
	net.SendToServer()
end)

net.Receive("CoDHUD_RoundStart", function()
    _G.CoDHUD_IsRoundEnding = false
    local menu = GW4X and GW4X.CODPauseMenu
    if menu then menu.PostMatchID = nil end
    local gamemode = net.ReadString()
    local timestart = net.ReadInt(6)
    local maxtimer = net.ReadInt(32)
    CoDHUD_RoundEndTime = net.ReadFloat()
    local serial = net.ReadUInt(16)
    if serial ~= roundSerial then
        timer.Remove("MW2_RE_Music")
        timer.Remove("MW2_RE_Voice")
        CoDHUD_StopAnnouncerScope("round_end")
        CoDHUD_StopAnnouncerScope("round_start")
        CoDHUD_StopAnnouncerScope("round_timeout")
        CoDHUD_StopCountdownMusic()
        roundSerial = serial
    end
    local ready = net.ReadBool()
    local starting = net.ReadBool()
    if starting and CoDHUD.MatchXPStartSerial ~= serial and CoDHUD_GetStats then
        CoDHUD.MatchXPStartSerial = serial
        CoDHUD.MatchXPStart = CoDHUD_GetStats("mw2").xp or 0
        CoDHUD.MatchChallengeXP = 0
    end

	CoDHUD_ActiveGamemodeCL = gamemode

    CoDHUD_MatchMaxTime = math.max(0, maxtimer) * 60

    startMessage = {mode = gamemode, remaining = timestart, ready = ready, starting = starting}
    StartRoundWhenReady(startMessage)
end)

net.Receive("CoDHUD_SyncFactionPool", function()
    local pool = {}
    for i = 1, net.ReadUInt(5) do pool[i] = net.ReadString() end
    CoDHUD.Factions.ActivePool = pool
end)
