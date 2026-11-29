-- Round entry is a server-owned team -> class -> spawn transaction.
GW4X = GW4X or {}
local D = GW4X.Deployment or {}
GW4X.Deployment = D
local pending = D.Pending or {}
D.Pending = pending
local generation = D.Generation or 0
for _, name in ipairs({"GW4X_DeployState", "GW4X_DeployTeam", "GW4X_DeployBack", "GW4X_DeployRequest"}) do util.AddNetworkString(name) end

function D.IsPending(ply) return pending[ply] ~= nil end
function D.HasPending() return next(pending) ~= nil end

local function send(ply)
    if not IsValid(ply) or ply:IsBot() then return end
    local state = pending[ply]
    net.Start("GW4X_DeployState")
    net.WriteUInt(state and state.phase or 0, 2)
    net.WriteUInt(state and state.generation or generation, 16)
    local factions = state and state.factions or {}
    net.WriteUInt(#factions, 3)
    for _, faction in ipairs(factions) do net.WriteString(faction) end
    net.Send(ply)
end

local function setPhase(ply, state, phase)
    state.revision = (state.revision or 0) + 1
    state.phase = phase
    ply:SetNW2String("GW4X_DeploymentPhase", phase == 1 and "team" or "class")
    send(ply)
end

local function factionPool()
    local factions, seen = {}, {}
    local valid = CoDHUD.Factions.validfactions.mw2
    for _, id in ipairs(CoDHUD.Factions.ActivePool or {}) do
        if valid[id] and not seen[id] then factions[#factions + 1], seen[id] = id, true end
    end
    if #factions == 0 then
        for _, id in ipairs({"arab", "taskforce141", "rangers", "ussr", "seals", "militia"}) do
            if valid[id] then factions[#factions + 1] = id end
        end
        local limit = GetConVar("codhud_autofaction_limit"):GetInt()
        if limit > 0 then while #factions > limit do table.remove(factions) end end
    end
    return factions
end

function D.SendRoundStart(ply)
    if not IsValid(ply) or ply:IsBot() then return end
    local remaining = CoDHUD_RoundStarting and math.max(0, math.ceil((CoDHUD_RoundStartTimer or CurTime()) - CurTime())) or 0
    CoDHUD_SendRoundStart(ply, remaining, GetConVar("codhud_time_limit"):GetInt())
end

local function spawnDeployedPlayer(ply)
    ply:UnSpectate()
    ply:Spawn()
    GW4X.Rules.ResetCountdownView(ply)
    ply:Freeze(CoDHUD_RoundStarting == true)
end

function D.HoldForRoundEnd(ply)
    if not IsValid(ply) then return end
    if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply, false) end
    ply:Freeze(false)
    if ply:Alive() then ply:KillSilent() end
    ply:StripWeapons()
    ply:Spectate(OBS_MODE_FIXED)
    ply:Freeze(true)
end

local function canFollow(observer, target, faction)
    return IsValid(target) and target ~= observer and target:Alive() and target:Team() ~= TEAM_SPECTATOR
        and (CoDHUD_ActiveGamemode == "dm" or target:GetNW2String("CoDHUD_Faction", "") == faction)
end

function D.UpdateSpectator(ply, step)
    local rule = GW4X.Rules.Value("spectating")
    if rule ~= 0 then
        local mode = rule == 1 and OBS_MODE_ROAMING or OBS_MODE_FIXED
        if ply:GetObserverMode() ~= mode then ply:Spectate(mode) end
        return
    end
    local faction = ply.CoDHUD_StoredFaction
    local pool = CoDHUD.Factions.ActivePool or {}
    if not table.HasValue(pool, faction) then faction = pool[1] end

    local target = ply:GetObserverTarget()
    if not step and ply:GetObserverMode() == OBS_MODE_IN_EYE and canFollow(ply, target, faction) then return end
    step = step or 1
    local _, players = player.Iterator()
    local index = table.KeyFromValue(players, target) or (step > 0 and 0 or 1)
    for offset = 1, #players do
        local other = players[(index - 1 + offset * step) % #players + 1]
        if canFollow(ply, other, faction) then
            ply:Spectate(OBS_MODE_IN_EYE)
            ply:SpectateEntity(other)
            return
        end
    end
    if ply:GetObserverMode() ~= OBS_MODE_FIXED then ply:Spectate(OBS_MODE_FIXED) end
end

function D.Spectate(ply)
    if not IsValid(ply) or ply:IsBot() or not CoDHUD_RoundActive or CoDHUD_RoundEnding
        or GW4X.Rules.Value("spectating") == 2 then return false end
    pending[ply] = nil
    ply:SetNW2String("GW4X_DeploymentPhase", "")
    if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply, false) end
    if GW4X.Killcam and GW4X.Killcam.Stop then GW4X.Killcam.Stop(ply) end
    ply:SetNW2String("GW4X_SpectatorFaction", ply.CoDHUD_StoredFaction or "")
    ply:SetTeam(TEAM_SPECTATOR)
    ply:SetNW2String("CoDHUD_Faction", "spectator")
    if ply:Alive() then ply:KillSilent() end
    ply:StripWeapons()
    ply:Freeze(false)
    D.UpdateSpectator(ply)
    hook.Run("GW4XFactionChanged", ply, "spectator")
    send(ply)
    D.SendRoundStart(ply)
    return true
end

function D.Begin(ply)
    if not IsValid(ply) then return end
    if ply:Team() == TEAM_SPECTATOR then
        ply:SetTeam(TEAM_UNASSIGNED)
        ply:SetNW2String("CoDHUD_Faction", "")
    end
    if GW4X.LoadoutActions then GW4X.LoadoutActions.Cancel(ply, false) end
    generation = (generation + 1) % 65536
    D.Generation = generation
    local state = { phase = 1, generation = generation, factions = factionPool() }
    pending[ply] = state
    ply:SetNW2String("GW4X_DeploymentPhase", "team")
    ply:Freeze(false)
    if ply:Alive() then ply:KillSilent() end
    ply:StripWeapons()
    ply:Spectate(OBS_MODE_FIXED)
    ply:Freeze(true)
    if ply:IsBot() then
        local id = CoDHUD.Factions.PickBalancedFromPool(state.factions) or state.factions[1]
        if id then
            ply.CoDHUD_StoredFaction = id
            ply:SetNW2String("CoDHUD_Faction", id)
            hook.Run("GW4XFactionChanged", ply, id)
        end
        pending[ply] = nil
        ply:SetNW2String("GW4X_DeploymentPhase", "")
        spawnDeployedPlayer(ply)
        return
    end
    send(ply)
end

function D.ChooseTeam(ply, id, token)
    local state = pending[ply]
    if not state or state.phase ~= 1 or token ~= state.generation or not CoDHUD_RoundActive or CoDHUD_RoundEnding then return false end
    if id == "spectator" then return D.Spectate(ply) end
    if id == "auto" then id = CoDHUD.Factions.PickBalancedFromPool(state.factions) or state.factions[1] end
    if not table.HasValue(state.factions, id) then return false end
    ply.CoDHUD_StoredFaction = id
    ply:SetNW2String("CoDHUD_Faction", id)
    hook.Run("GW4XFactionChanged", ply, id)
    if GW4X.Rules.Value("classes") == 0 then
        -- Class Selection disabled: skip the picker and spawn with the last selected class.
        state.revision, state.phase = (state.revision or 0) + 1, 2
        hook.Run("GW4XLoadoutClassSelected", ply)
        return true
    end
    setPhase(ply, state, 2)
    return true
end

net.Receive("GW4X_DeployTeam", function(length, ply)
    if not IsValid(ply) or length > 512 then return end
    local token, id = net.ReadUInt(16), net.ReadString()
    D.ChooseTeam(ply, id, token)
end)
net.Receive("GW4X_DeployBack", function(_, ply)
    local state = pending[ply]
    local token = net.ReadUInt(16)
    if state and state.phase == 2 and token == state.generation then setPhase(ply, state, 1) end
end)
net.Receive("GW4X_DeployRequest", function(_, ply)
    if not IsValid(ply) or CurTime() < (ply.GW4XDeploymentRequestAt or 0) then return end
    ply.GW4XDeploymentRequestAt = CurTime() + 0.5
    send(ply)
end)

hook.Add("GW4XLoadoutClassSelected", "GW4X.Deployment.ClassAccepted", function(ply)
    local state = pending[ply]
    if not state or state.phase ~= 2 then return end
    local revision = state.revision
    -- The loadout handler finishes saving/sending its response before spawning.
    timer.Simple(0, function()
        if not IsValid(ply) or pending[ply] ~= state or state.phase ~= 2 or state.revision ~= revision
            or not CoDHUD_RoundActive or CoDHUD_RoundEnding then return end
        pending[ply] = nil
        ply:SetNW2String("GW4X_DeploymentPhase", "")
        ply:Freeze(false)
        spawnDeployedPlayer(ply)
        send(ply)
        D.SendRoundStart(ply)
    end)
end)

function D.CancelAll()
    for ply in pairs(pending) do
        pending[ply] = nil
        if IsValid(ply) then
            ply:SetNW2String("GW4X_DeploymentPhase", "")
            ply:Freeze(false)
            send(ply)
        end
    end
end
hook.Add("GW4XRoundEnded", "GW4X.Deployment.Cancel", D.CancelAll)
hook.Add("PlayerDisconnected", "GW4X.Deployment.Disconnect", function(ply) pending[ply] = nil end)
hook.Add("PlayerDeathThink", "GW4X.Deployment.HoldRespawn", function(ply)
    if pending[ply] or ply:Team() == TEAM_SPECTATOR then return false end
end)
hook.Add("KeyPress", "GW4X.Deployment.SpectatorCycle", function(ply, key)
    if ply:Team() ~= TEAM_SPECTATOR or not CoDHUD_RoundActive or CoDHUD_RoundEnding then return end
    if key == IN_ATTACK or key == IN_ATTACK2 then D.UpdateSpectator(ply, key == IN_ATTACK and 1 or -1) end
end)
hook.Add("PlayerSpawn", "GW4X.Deployment.GuardSpawn", function(ply)
    local state = pending[ply]
    if not state and not CoDHUD_RoundEnding and ply:Team() ~= TEAM_SPECTATOR then return end
    timer.Simple(0, function()
        if not IsValid(ply) then return end
        if CoDHUD_RoundEnding then D.HoldForRoundEnd(ply) return end
        if ply:Team() == TEAM_SPECTATOR then
            if ply:Alive() then ply:KillSilent() end
            ply:StripWeapons()
            D.UpdateSpectator(ply)
            return
        end
        if pending[ply] ~= state then return end
        if not state then return end
        if ply:Alive() then ply:KillSilent() end
        ply:StripWeapons()
        ply:Spectate(OBS_MODE_FIXED)
        ply:Freeze(true)
    end)
end)
