---- [ CLIENT ANNOUNCER CALLOUTS ] ----

local LastScoreState = "tied"
local NearEndTriggered = false
local MusicTriggered = false
local timeDeadline, hadAbove60, playedTimeoutMusic, warnedTimeout
CoDHUD_TimerLastPlay = CoDHUD_TimerLastPlay or 0
CoDHUD_ActiveTimerTier = CoDHUD_ActiveTimerTier or nil

local function setupMenuActive()
    return GW4X and GW4X.MenuScene and GW4X.MenuScene.IsActive()
end

local function CoDHUD_GetFactionScores(ply)
    local lpFaction = ply:GetNW2String("CoDHUD_Faction", "")
    if lpFaction == "" then
        lpFaction = cookie.GetString("CoDHUD_SelectedFaction", "rangers")
    end

    local factionScores = {}

    for _, p in player.Iterator() do
        local faction = CoDHUD.Factions.MatchFaction(p)
        if faction == "" and p:Team() == TEAM_SPECTATOR then continue end
        if faction == "" then
            faction = cookie.GetString("CoDHUD_SelectedFaction", "rangers")
        end

        local score = CoDHUD.MatchStats.Kills(p)
        factionScores[faction] = (factionScores[faction] or 0) + score
    end

    local myScore = factionScores[lpFaction] or 0

    local bestEnemyScore = 0
    for faction, score in pairs(factionScores) do
        if faction ~= lpFaction and score > bestEnemyScore then
            bestEnemyScore = score
        end
    end

    return myScore, bestEnemyScore, lpFaction
end

local function CoDHUD_GetDMPlacements()
    local players = {}

    for _, p in player.Iterator() do
        if IsValid(p) then
            table.insert(players, {
                ply = p,
                score = CoDHUD.MatchStats.Kills(p)
            })
        end
    end

    table.sort(players, function(a, b)
        return a.score > b.score
    end)

    return players
end

local function CoDHUD_GetDMPlayerState(ply)
    local placements = CoDHUD_GetDMPlacements()

    local myPlace = nil
    local myScore = CoDHUD.MatchStats.Kills(ply)
    local firstScore = 0

    if placements[1] then
        firstScore = placements[1].score or 0
    end

    for k, v in ipairs(placements) do
        if v.ply == ply then
            myPlace = k
            break
        end
    end

    return myPlace, myScore, firstScore
end

hook.Add("Think", "CoDHUD_Announcer_Score_Think", function()
    if CoDHUD_IsRoundEnding or setupMenuActive() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
	local hudType = CoDHUD_GetHUDType()
	if not CoDHUD or not hudType or not CoDHUD[hudType] then return end

	local voicefile = CoDHUD[hudType].VoiceCallouts
	if not voicefile then return end
    local roundActive = _G.CoDHUD_RoundActiveCL
	local isDM = (CoDHUD_ActiveGamemodeCL == "dm")

	if not roundActive then return end
    local timeLeft = (CoDHUD_RoundEndTime or 0) - CurTime()
    local timeout = timeLeft > 0 and timeLeft <= 14

    -- 1. Retrieve current faction and voice tag
    local currentFaction = ply:GetNW2String("CoDHUD_Faction", "")
    if currentFaction == "" then
        currentFaction = cookie.GetString("CoDHUD_SelectedFaction", "rangers")
    end

    if not CoDHUD.Factions[CoDHUD_GetHUDType()] or not CoDHUD.Factions[CoDHUD_GetHUDType()][currentFaction] then return end

    -- 2. Calculate Scores
	local myScore
	local bestEnemyScore

	if isDM then
        myScore = CoDHUD.MatchStats.Kills(ply)
        bestEnemyScore = myScore
        for _, other in player.Iterator() do
            if other ~= ply and IsValid(other) then
                bestEnemyScore = math.max(bestEnemyScore, CoDHUD.MatchStats.Kills(other))
            end
        end
	else
		myScore, bestEnemyScore = CoDHUD_GetFactionScores(ply)
	end

    -- 3. Reset logic for new rounds
    if myScore == 0 and bestEnemyScore == 0 then
        LastScoreState = "tied"
        NearEndTriggered = false
        MusicTriggered = false
        return
    end

    if roundActive then
        -- 4. Get Replicated Score Limit
        local limit = GetConVar("codhud_score_limit"):GetInt()
        if not limit or limit <= 0 then limit = 75 end

        -- 5. Music Trigger (Passing 'true' to indicate this is music)
        if not MusicTriggered and not timeout then
            if (limit - myScore) <= (limit * 0.25) and myScore > 0 then
                MusicTriggered = true
                CoDHUD_PlayAnnouncerSound(voicefile.winningmusic, true)
            elseif (limit - bestEnemyScore) <= (limit * 0.25) and bestEnemyScore > 0 then
                MusicTriggered = true
                CoDHUD_PlayAnnouncerSound(voicefile.losingmusic, true)
            end
        end

        -- 6. Near End Announcer
        if not NearEndTriggered and not timeout then
            if (limit - myScore) <= (limit * 0.25) and myScore > bestEnemyScore and myScore > 0 then
                NearEndTriggered = true
                local sound = CoDHUD_GetAnnouncerSound(voicefile.winningfight)

                if sound then CoDHUD_PlayAnnouncerSound(sound, false) end

            elseif (limit - bestEnemyScore) <= (limit * 0.25) and bestEnemyScore > myScore and bestEnemyScore > 0 then
                NearEndTriggered = true
                local sound = CoDHUD_GetAnnouncerSound(voicefile.losingfight)
                if sound then CoDHUD_PlayAnnouncerSound(sound, false) end
            end
        end
    end

	if CoDHUD_ActiveGamemodeCL == "dm" then return end

    -- 7. General Score State Triggers
    local currentState = "tied"
    if myScore > bestEnemyScore then 
        currentState = "winning"
    elseif myScore < bestEnemyScore then 
        currentState = "losing"
    end

    if currentState ~= LastScoreState then
        if currentState == "winning" then
			local sound = CoDHUD_GetAnnouncerSound(voicefile.leadtaken)
			if sound then CoDHUD_PlayAnnouncerSound(sound, false) end
        elseif currentState == "losing" then
			local sound = CoDHUD_GetAnnouncerSound(voicefile.leadlost)
			if sound then CoDHUD_PlayAnnouncerSound(sound, false) end
        elseif currentState == "tied" and myScore > 0 and bestEnemyScore > 0 then
			local sound = CoDHUD_GetAnnouncerSound(voicefile.leadtied)
			if sound then CoDHUD_PlayAnnouncerSound(sound, false) end
        end
        
        LastScoreState = currentState
    end
end)

hook.Add("Think", "CoDHUD_Announcer_Time_Think", function()
	if _G.CoDHUD_IsRoundEnding or setupMenuActive() then return end
    if not _G.CoDHUD_RoundActiveCL then return end
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
	local hudType = CoDHUD_GetHUDType()
	if not CoDHUD or not hudType or not CoDHUD[hudType] then return end

	local voicefile = CoDHUD[hudType].VoiceCallouts
	if not voicefile then return end
	local isDM = (CoDHUD_ActiveGamemodeCL == "dm")

    local deadline = CoDHUD_RoundEndTime or 0
    local timeLeft = deadline - CurTime()
    local matchTime = CoDHUD_MatchMaxTime or 0
    if matchTime <= 0 or timeLeft <= 0 then return end
    if timeDeadline ~= deadline then
        timeDeadline = deadline
        hadAbove60, playedTimeoutMusic, warnedTimeout = false, false, false
    end

    if matchTime > 60 and timeLeft >= 60 then hadAbove60 = true end
    if hadAbove60 and timeLeft < 60 then
        hadAbove60 = false
        if not isDM then
            local mine,enemy=CoDHUD_GetFactionScores(ply)
            local line=CoDHUD_GetAnnouncerSound(mine>enemy and voicefile.winningfight or voicefile.losingfight)
            if line then CoDHUD_PlayAnnouncerSound(line,false) end
        end
    end

    local startMusic = timeLeft <= 14 and not playedTimeoutMusic
    local warn = timeLeft <= 14 and not warnedTimeout
    if not startMusic and not warn then return end

    local winning, losing
    if isDM then
        local place = CoDHUD_GetDMPlayerState(ply)
        winning, losing = place and place <= 3, place and place > 3
    else
        local mine, enemy = CoDHUD_GetFactionScores(ply)
        winning, losing = mine > enemy, mine < enemy
    end
    if startMusic then
        playedTimeoutMusic, MusicTriggered = true, true
        timer.Remove("CoDHUD_SuspenseTimer")
        local theme = winning and (voicefile.timeoutwinning or voicefile.winningmusic)
            or (voicefile.timeoutlosing or voicefile.losingmusic)
        if theme then CoDHUD_PlayAnnouncerSound(theme, true, 1, "round_timeout") end
    end
    if warn then
        warnedTimeout = true
        local warning = CoDHUD_GetAnnouncerSound(voicefile.lowtime)
        if warning then CoDHUD_PlayAnnouncerSound(warning, false, 1, "round_timeout", true) end
        local key = winning and voicefile.timeoutwinningvoice or losing and voicefile.timeoutlosingvoice
        local status = key and CoDHUD_GetAnnouncerSound(key)
        if status then CoDHUD_PlayAnnouncerSound(status, false, 1, "round_timeout", not warning) end
    end
end)

hook.Add("Think", "CoDHUD_Timer_Tick", function()
    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    local hudtype = CoDHUD_GetHUDType()
    local timerData = CoDHUD[hudtype] and CoDHUD[hudtype].Timer
    if not timerData or not timerData.sound then return end

    local timeLeft = (CoDHUD_RoundEndTime or 0) - CurTime()
    if timeLeft <= 0 then return end

    local now = CurTime()

    -- 1. Find best active tier (lowest threshold that is still active)
    local activeThreshold = nil
    local activeInterval = nil

    for threshold, interval in pairs(timerData.timings or {}) do
        if timeLeft <= threshold then
            if not activeThreshold or threshold < activeThreshold then
                activeThreshold = threshold
                activeInterval = interval
            end
        end
    end

    if not activeThreshold then return end

    -- 2. Switch tier if needed (reset timing when entering new phase)
    if CoDHUD_ActiveTimerTier ~= activeThreshold then
        CoDHUD_ActiveTimerTier = activeThreshold
        CoDHUD_TimerLastPlay = 0
    end

    -- 3. Interval trigger
    if (now - CoDHUD_TimerLastPlay) >= activeInterval then
        CoDHUD_TimerLastPlay = now

        surface.PlaySound(timerData.sound)
    end
end)
