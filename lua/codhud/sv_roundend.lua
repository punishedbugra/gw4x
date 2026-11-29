---- [ SERVER ROUND END ] ----

local RE_Triggered     = false
local RE_ThinkThrottle = 0
local postMatchID = 0

CoDHUD_RoundEnding = false
CoDHUD_RoundEndTimeSV = nil
util.AddNetworkString("GW4X_PostMatch")
util.AddNetworkString("GW4X_PostMatchResume")

local function resumeSandbox(ply)
    ply.GW4XPostMatch = nil
    if ply:Team() == TEAM_SPECTATOR or ply:Alive() then return end
    ply:UnSpectate()
    ply:Spawn()
end

net.Receive("GW4X_PostMatchResume", function(bits, ply)
    if bits ~= 16 or not IsValid(ply) or not ply.GW4XPostMatch then return end
    if net.ReadUInt(16) ~= ply.GW4XPostMatch or CoDHUD_RoundActive or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
    resumeSandbox(ply)
end)

local function CoDHUD_DoRoundEnd(winnerFaction, loserFaction, winnerScore, loserScore, forcedEnd)
    if RE_Triggered then return end
	RE_Triggered = true
    CoDHUD_RoundEnding = true
    CoDHUD_RoundStarting, CoDHUD_RoundStartTimer = false, nil
    SetGlobalBool("GW4X_CountdownLocked", false)
    SetGlobalBool("GW4X_WaitingForTeams",false)
    timer.Remove("GW4X.WaitForTeams")
    timer.Remove("CoDHUD_RoundStartTime")
    hook.Run("GW4XRoundEnded", winnerFaction)
    local killcam=GW4X and GW4X.Killcam
    local finalDuration=killcam and killcam.FinalDuration and killcam.FinalDuration()or 0
    local scores = {}
    for _, ply in ipairs(player.GetAll()) do
        local played, longestLife, distance = CoDHUD.MatchStats.AccoladeActivity(ply)
        if ply:Team() == TEAM_SPECTATOR and not played then continue end
        scores[#scores + 1] = {ply = ply, name = ply:Nick(), kills = CoDHUD.MatchStats.KillColumn(ply), score = CoDHUD.MatchStats.Score(ply),
            rawKills = CoDHUD.MatchStats.Kills(ply), rescues = CoDHUD.MatchStats.Rescues(ply),
            deaths = CoDHUD.MatchStats.Deaths(ply), assists = ply:GetNWInt("Assists", 0),
            streak = ply.GW4XMatchBestStreak or 0,
            faction = CoDHUD_ActiveGamemode ~= "dm" and (ply:Team() == TEAM_SPECTATOR
                and (ply.CoDHUD_StoredFaction or "") or ply:GetNW2String("CoDHUD_Faction", "")) or "",
            xp = ply:GetNW2Float("CoDHUD_XP", 0), prestige = ply:GetNW2Int("CoDHUD_Prestige", 0), played = played, longestLife = longestLife, distance = distance}
    end

	timer.Simple( 0.05, function()
		net.Start("CoDHUD_RoundEnd")
			net.WriteString(winnerFaction or "")
			net.WriteString(loserFaction or "")
			net.WriteInt(winnerScore or 0, 32)
			net.WriteInt(loserScore or 0, 32)
            net.WriteBool(forcedEnd)
            net.WriteFloat(finalDuration)
		net.Broadcast()
		
		CoDHUD_RoundEnding = true
		
		for _, ply in ipairs(player.GetAll()) do
            if IsValid(ply) then
                if ply:Alive() then
                    ply:Freeze(true)
                end
            end
        end
	end)
	
    -- Calculate the approximate center of the map
    local spawns = ents.FindByClass("info_player_start")
    table.Add(spawns, ents.FindByClass("info_player_terrorist"))
    table.Add(spawns, ents.FindByClass("info_player_counterterrorist"))
    if #spawns == 0 then
        for _, p in ipairs(player.GetAll()) do
            table.insert(spawns, p)
        end
    end

    local mapCenter = Vector(0, 0, 0)
    if #spawns > 0 then
        for _, spawn in ipairs(spawns) do
            mapCenter = mapCenter + spawn:GetPos()
        end
        mapCenter = mapCenter / #spawns
    end

    -- Delay the kill and camera placement by 6 seconds
    timer.Simple(6, function()
        for _, ply in ipairs(player.GetAll()) do
            if IsValid(ply) then
                if ply:Alive() then
					ply:Freeze(false) -- To be safe
                    ply:StripWeapons()
                    ply:KillSilent()
                end
                
                ply:Spectate(OBS_MODE_ROAMING)
                
                if #spawns > 0 then
                    local randEnt = spawns[math.random(1, #spawns)]
                    if IsValid(randEnt) then
                        -- Target 800 units above the spawn point
                        local targetPos = randEnt:GetPos() + Vector(0, 0, 800)
                        
                        -- Trace upwards to prevent putting the camera out of bounds/in the skybox
                        local tr = util.TraceLine({
                            start = randEnt:GetPos(),
                            endpos = targetPos,
                            mask = MASK_SOLID_BRUSHONLY
                        })
                        
                        -- Place slightly below the ceiling hit
                        local finalPos = tr.HitPos - Vector(0, 0, 64)
                        ply:SetPos(finalPos)
                        
                        -- Angle the camera down towards the calculated map center
                        local dir = (mapCenter - finalPos):GetNormalized()
                        ply:SetEyeAngles(dir:Angle())
                    end
                end
            end
        end
        if finalDuration>0 and killcam and killcam.PlayFinal then killcam.PlayFinal()end
    end)
			
	CoDHUD_RoundEndTimeSV = nil

    local function showSummary()
        postMatchID = (postMatchID + 1) % 65536
        for _, ply in ipairs(player.GetAll()) do
            ply.GW4XPostMatch = postMatchID
            ply:Freeze(false)
        end
        CoDHUD_ActiveGamemode = "dm"
        CoDHUD_RoundActive = false
		RE_Triggered = false
		CoDHUD_RoundEnding = false
        net.Start("GW4X_PostMatch")
        net.WriteUInt(postMatchID, 16)
        net.WriteUInt(#scores, 16)
        for _, row in ipairs(scores) do
            net.WriteEntity(IsValid(row.ply) and row.ply or NULL)
            net.WriteString(row.name)
            net.WriteInt(row.kills, 32)
            net.WriteInt(row.score, 32)
            net.WriteInt(row.deaths, 32)
            net.WriteInt(row.assists, 32)
            net.WriteInt(row.rawKills, 32)
            net.WriteInt(row.rescues, 32)
            net.WriteUInt(math.min(row.streak, 65535), 16)
            net.WriteString(row.faction)
            net.WriteFloat(row.xp)
            net.WriteUInt(row.prestige, 4)
        end
        for _, row in ipairs(scores) do
            net.WriteBool(row.played)
            net.WriteFloat(row.longestLife)
            net.WriteFloat(row.distance)
        end
        net.Broadcast()
    end
    local function finishRound()
        if killcam and killcam.IsFinalPlaying and killcam.IsFinalPlaying() then timer.Simple(.25,finishRound);return end
        game.CleanUpMap(false, {}, showSummary)
    end
    timer.Simple(math.max(15,6+finalDuration+3),finishRound)
end

hook.Add("GW4XEndRoundForFaction","GW4X.Round.KillstreakWin",function(faction)
 if CoDHUD_RoundActive and not RE_Triggered then CoDHUD_DoRoundEnd(faction,"",0,0,false)end
end)
net.Receive("CoDHUD_EndRound", function(_, ply)
    if not IsValid(ply) or not ply:IsAdmin() then return end
    if not _G.CoDHUD_RoundActive then return end
	if CoDHUD_RoundStarting and not (GW4X and GW4X.Deployment and GW4X.Deployment.HasPending()) then return end
    if RE_Triggered then return end
    local factionScores = {}

    for _, ply in ipairs(player.GetAll()) do
        if not IsValid(ply) then continue end
        local faction = CoDHUD.Factions.MatchFaction(ply, "rangers")
        if faction == "" then continue end
        local score   = CoDHUD.MatchStats.Kills(ply)
        factionScores[faction] = (factionScores[faction] or 0) + score
    end

    local winnerFaction, winnerScore = nil, -1

    for faction, score in pairs(factionScores) do
        if score > winnerScore then
            winnerFaction = faction
            winnerScore = score
        end
    end

    local loserFaction, loserScore = "", 0

    for faction, score in pairs(factionScores) do
        if faction ~= winnerFaction then
            loserFaction = faction
            loserScore = score
            break
        end
    end

    CoDHUD_DoRoundEnd(winnerFaction, loserFaction, winnerScore, loserScore, true)
end)

hook.Add("Think", "CoDHUD_RoundEnd_ScoreCheck", function()
    if not _G.CoDHUD_RoundActive then return end
    if CoDHUD_RoundStarting then return end
    if not GetConVar("codhud_enable_roundend"):GetBool() then return end
    if RE_Triggered then return end

    local now = CurTime()
    if now < RE_ThinkThrottle then return end
    RE_ThinkThrottle = now + 0.5
    local rules=GW4X.Rules
    if rules and rules.Value("lives")>0 then
        local alive,entered={},{}
        for _,p in ipairs(player.GetAll()) do
            if p:Team()==TEAM_SPECTATOR then continue end
            local faction=p:GetNW2String("CoDHUD_Faction","")
            local key=CoDHUD_ActiveGamemode=="dm" and p or faction
            entered[key]=true
            if p:Alive() or (p.GW4XRoundDeaths or 0)<rules.Value("lives") then alive[key]=p end
        end
        if table.Count(entered)>1 and table.Count(alive)<=1 then
            local _,winner=next(alive)
            local faction=IsValid(winner) and winner:GetNW2String("CoDHUD_Faction","") or ""
            CoDHUD_DoRoundEnd(faction,"",IsValid(winner) and CoDHUD.MatchStats.Kills(winner) or 0,0)
            return
        end
    end

    local limitCV = GetConVar("codhud_score_limit")
    if not limitCV then return end

    local scoreLimit = limitCV:GetInt()
    if scoreLimit <= 0 then
        return
    end

    local isDM = (_G.CoDHUD_ActiveGamemode == "dm")

    -- Free-for-all
    if isDM then
        local winnerPly = nil
        local winnerScore = 0

        local secondPly = nil
        local secondScore = 0

        for _, ply in ipairs(player.GetAll()) do
            if not IsValid(ply) then continue end

            local score = CoDHUD.MatchStats.Kills(ply)

            -- Track top 2 players
            if score > winnerScore then
                secondPly = winnerPly
                secondScore = winnerScore

                winnerPly = ply
                winnerScore = score
            elseif score > secondScore then
                secondPly = ply
                secondScore = score
            end
        end

        if not winnerPly then return end
        if winnerScore < scoreLimit then return end

        local winnerFaction = CoDHUD.Factions.MatchFaction(winnerPly, "rangers")
        local loserFaction = secondPly and CoDHUD.Factions.MatchFaction(secondPly, "") or ""

        CoDHUD_DoRoundEnd( winnerFaction, loserFaction, winnerScore, secondScore )

        return
    end

    -- TDM
    local factionScores = {}

    for _, ply in ipairs(player.GetAll()) do
        if not IsValid(ply) then continue end

        local faction = CoDHUD.Factions.MatchFaction(ply, "rangers")
        if faction == "" then
            if ply:Team() == TEAM_SPECTATOR then continue end
            faction = "rangers"
        end

        local score = CoDHUD.MatchStats.Kills(ply)

        factionScores[faction] = (factionScores[faction] or 0) + score
    end

    local winnerFaction = nil
    local winnerScore = 0

    for faction, score in pairs(factionScores) do
        if score >= scoreLimit then
            winnerFaction = faction
            winnerScore = score
            break
        end
    end

    if not winnerFaction then return end

    local loserFaction = ""
    local loserScore = 0

    for faction, score in pairs(factionScores) do
        if faction ~= winnerFaction and score > loserScore then
            loserFaction = faction
            loserScore = score
        end
    end

    CoDHUD_DoRoundEnd( winnerFaction, loserFaction, winnerScore, loserScore )
end)

hook.Add("Think", "CoDHUD_RoundEnd_TimeLimit", function()
    if not _G.CoDHUD_RoundActive then return end
	if CoDHUD_RoundStarting then return end
    if not GetConVar("codhud_enable_roundend"):GetBool() then return end
    if RE_Triggered then return end
	if not CoDHUD_RoundEndTimeSV then return end
	if CurTime() < CoDHUD_RoundEndTimeSV then return end

    local factionScores = {}

    for _, ply in ipairs(player.GetAll()) do
        if not IsValid(ply) then continue end
        local faction = CoDHUD.Factions.MatchFaction(ply, "rangers")
        if faction == "" then continue end
        local score   = CoDHUD.MatchStats.Kills(ply)
        factionScores[faction] = (factionScores[faction] or 0) + score
    end

    local winnerFaction, winnerScore = nil, -1

    for faction, score in pairs(factionScores) do
        if score > winnerScore then
            winnerFaction = faction
            winnerScore = score
        end
    end

    local loserFaction, loserScore = "", 0

    for faction, score in pairs(factionScores) do
        if faction ~= winnerFaction then
            loserFaction = faction
            loserScore = score
            break
        end
    end

    CoDHUD_DoRoundEnd(winnerFaction, loserFaction, winnerScore, loserScore)
end)

hook.Add("PlayerDeathThink", "CoDHUD_RE_PreventRespawn", function(ply)
    if RE_Triggered or ply.GW4XPostMatch then return false end
end)
