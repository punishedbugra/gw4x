---- [ SERVER ROUND START ] ----

util.AddNetworkString("CoDHUD_StartRound")
util.AddNetworkString("CoDHUD_RoundStart")
util.AddNetworkString("CoDHUD_SetGamemode")
util.AddNetworkString("CoDHUD_SetAutoFaction")
util.AddNetworkString("CoDHUD_RestrictFactionChange")
util.AddNetworkString("CoDHUD_SyncFactionPool")
util.AddNetworkString("CoDHUD_RequestRoundState")
util.AddNetworkString("CoDHUD_RoundState")

CreateConVar( "codhud_selected_gamemode", "war", {FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED}, "Which gamemode to start the round on." )
CreateConVar( "codhud_autobalance_on_roundstart", "0", { FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED }, "If enabled, rebalances all factions at the start of each round." )

CoDHUD_RoundStarting = false
CoDHUD_RoundStartTimer = nil
CoDHUD_RoundActive = false

CoDHUD_ActiveGamemode = "dm"
local roundSerial = 0

function CoDHUD_SendRoundStart(recipient, remaining, limit)
    net.Start("CoDHUD_RoundStart")
    net.WriteString(CoDHUD_ActiveGamemode)
    net.WriteInt(math.Clamp(remaining, 0, 31), 6)
    net.WriteInt(limit, 32)
    net.WriteFloat(CoDHUD_RoundEndTimeSV or 0)
    net.WriteUInt(roundSerial, 16)
    net.WriteBool(not CoDHUD_RoundStarting or CoDHUD_RoundStartTimer ~= nil)
    net.WriteBool(CoDHUD_RoundStarting)
    if recipient then net.Send(recipient) else net.Broadcast() end
end

-- cvars.AddChangeCallback("codhud_selected_gamemode", function()
    -- if CoDHUD_RoundStarting or CoDHUD_RoundEnding then
        -- RunConsoleCommand("codhud_selected_gamemode", CoDHUD_ActiveGamemode or "war")
    -- end
-- end)

net.Receive("CoDHUD_SetGamemode", function(len, ply)
    if not IsValid(ply) or not ply:IsAdmin() then return end

    local gm = net.ReadString()

    RunConsoleCommand("codhud_selected_gamemode", gm)
end)

net.Receive("CoDHUD_SetAutoFaction", function(len, ply)
    if not IsValid(ply) or not ply:IsAdmin() then return end

    local val = net.ReadString()

    RunConsoleCommand("codhud_autofaction_limit", val)
end)

local function syncFactionPool(ply)
    local pool = CoDHUD.Factions.ActivePool or {}
    net.Start("CoDHUD_SyncFactionPool")
    net.WriteUInt(#pool, 5)
    for _, id in ipairs(pool) do net.WriteString(id) end
    if ply then net.Send(ply) else net.Broadcast() end
end

net.Receive("CoDHUD_RequestRoundState", function(_, ply)
	if not IsValid(ply) then return end

	local isStarting = CoDHUD_RoundStarting == true
	local remaining = isStarting and math.max((CoDHUD_RoundStartTimer or CurTime()) - CurTime(), 0) or 0

	net.Start("CoDHUD_RoundState")
	net.WriteBool(_G.CoDHUD_RoundActive == true)
	net.WriteBool(isStarting)
	net.WriteBool(CoDHUD_RoundEnding == true)
	net.WriteString(_G.CoDHUD_ActiveGamemode or "dm")
	net.WriteFloat(remaining)
	net.Send(ply)
	syncFactionPool(ply)
end)

-- All entrants choose before spawning.
local function startRound(mode)
    roundSerial = (roundSerial + 1) % 65536
    hook.Run("GW4XRoundStarted")
    CoDHUD_ActiveGamemode = (mode == "dm") and "dm" or "war"
    local matchtimer = math.Clamp(GetConVar("codhud_matchstart_timer"):GetInt(), 0, 31)
    local maxtimer = math.max(GetConVar("codhud_time_limit"):GetFloat(), 0)
    CoDHUD_RoundEndTimeSV = nil
    SetGlobalBool("GW4X_WaitingForTeams",true)
    CoDHUD_FirstBloodOccurred = false
    CoDHUD_RoundStarting = true
    CoDHUD_RoundStartTimer = nil
    _G.CoDHUD_RoundActive = true
    timer.Remove("CoDHUD_RoundStartTime")

    local factions = CoDHUD.Factions
    local mask = factions.SelectionMask()
    if factions.ActivePoolSelection ~= mask or factions.ActivePoolMode ~= CoDHUD_ActiveGamemode
        or GetConVar("codhud_autobalance_on_roundstart"):GetBool() then factions.RebuildPool(mask) end
    syncFactionPool()
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) then
            p.GW4XPostMatch = nil
            if GW4X and GW4X.Deployment then
                if p:Team() == TEAM_SPECTATOR and GW4X.Rules.Value("spectating") ~= 2 then
                    GW4X.Deployment.UpdateSpectator(p)
                else
                    GW4X.Deployment.Begin(p)
                end
            else
                p:UnSpectate()
                p:Spawn()
                if GW4X and GW4X.Rules then GW4X.Rules.ResetCountdownView(p) end
                p:Freeze(true)
            end
            p:SetFrags(0)
            p:SetDeaths(0)
        end
    end
    CoDHUD_SendRoundStart(nil, matchtimer, maxtimer)
    local countdown=false
    timer.Create("GW4X.WaitForTeams",.1,0,function()
        if not CoDHUD_RoundStarting or CoDHUD_RoundEnding then timer.Remove("GW4X.WaitForTeams");return end
        for _,p in ipairs(player.GetHumans()) do
            if p:Team()~=TEAM_SPECTATOR and (not p:Alive() or GW4X.Deployment and GW4X.Deployment.IsPending(p)) then
                timer.Remove("CoDHUD_RoundStartTime")
                countdown=false
                CoDHUD_RoundStartTimer,CoDHUD_RoundEndTimeSV=nil,nil
                SetGlobalBool("GW4X_WaitingForTeams",true)
                return
            end
        end
        if countdown then return end
        countdown=true
        SetGlobalBool("GW4X_WaitingForTeams",false)
        CoDHUD_RoundStartTimer=CurTime()+matchtimer
        CoDHUD_RoundEndTimeSV=maxtimer>0 and CurTime()+matchtimer+1+maxtimer*60 or nil
        CoDHUD_SendRoundStart(nil, matchtimer, maxtimer)
        timer.Create("CoDHUD_RoundStartTime", math.max(matchtimer, 0.15), 1, function()
        CoDHUD_RoundStarting, CoDHUD_RoundStartTimer = false, nil
        SetGlobalBool("GW4X_CountdownLocked", false)
        timer.Remove("GW4X.WaitForTeams")
        for _, p in ipairs(player.GetAll()) do
            if IsValid(p) and not (GW4X and GW4X.Deployment and GW4X.Deployment.IsPending(p)) then p:Freeze(false) end
        end
        end)
    end)
end

function CoDHUD_BeginRound(mode)
    if CoDHUD_RoundStarting or CoDHUD_RoundActive or CoDHUD_RoundEnding then return end
    CoDHUD_RoundStarting = true
    SetGlobalBool("GW4X_CountdownLocked", true)
    game.CleanUpMap(false, {}, function() startRound(mode) end)
end

net.Receive("CoDHUD_StartRound", function(_, ply)
    if not IsValid(ply) or not ply:IsAdmin() then return end
    if _G.CoDHUD_RoundActive or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
    CoDHUD_BeginRound(GetConVar("codhud_selected_gamemode"):GetString())
end)
