---- [ SERVER FACTION CHANGE ] ----

util.AddNetworkString("CoDHUD_RequestFactionChange")

net.Receive("CoDHUD_RequestFactionChange", function(len, ply)
    if len > 512 or not IsValid(ply) or ply.GW4XPostMatch or CoDHUD_RoundEnding then return end
    local deployment = GW4X and GW4X.Deployment
    if deployment and deployment.IsPending(ply) then return end

    local faction = net.ReadString() or ""
    if faction == "spectator" then
        if deployment then deployment.Spectate(ply) end
        return
    end
    local hudType = CoDHUD_GetHUDType()

    if not CoDHUD.Factions[hudType] or not CoDHUD.Factions[hudType][faction] then
        return
    end

	if not CoDHUD.Factions.CanPlayerChooseFaction(ply, faction) then
		print("[CoDHUD] Blocked faction change for", ply:Nick(), "->", faction)
		net.Start("CoDHUD_KillfeedMessage")
		net.WriteString("CoDHUD.System.Faction.NotNow")
		net.Send(ply)
		return
	end

    if ply:Team() == TEAM_SPECTATOR then
        if deployment and CoDHUD_RoundActive then
            deployment.Begin(ply)
            local state = deployment.Pending[ply]
            if state then deployment.ChooseTeam(ply, faction, state.generation) end
            return
        end
        ply:SetTeam(TEAM_UNASSIGNED)
        ply:UnSpectate()
    end

    -- store faction
	ply.CoDHUD_StoredFaction = faction
	ply:SetNW2String("CoDHUD_Faction", faction)
    hook.Run("GW4XFactionChanged", ply, faction)

    -- reset SCORE CONTRIBUTION (important distinction)
    -- Option A: reset frags
    ply:SetFrags(0)
    -- ply:SetDeaths(0)

    -- force death + respawn
    if ply:Alive() then
        ply:KillSilent()
    end

    timer.Simple(0.1, function()
        if IsValid(ply) and not ply.GW4XPostMatch and not CoDHUD_RoundEnding then
            ply:Spawn()
        end
    end)
	
	print("[CoDHUD] " .. ply:Nick() .. " changed teams to " .. CoDHUD.Factions.GetFactionName(faction))
	
	local textstr = "MW2_GAME_CHANGEDTO"
	local factionName = CoDHUD.Factions[CoDHUD_GetHUDType()][faction].name

	net.Start("CoDHUD_PlayerAutoBalanced")
	net.WriteString(textstr)
	net.WriteString(ply:Nick())
	net.WriteString(factionName)
	net.Broadcast()
end)
