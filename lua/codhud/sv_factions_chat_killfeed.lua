---- [ SERVER FACTIONS, CHAT & KILLFEED ] ----
CoDHUD = CoDHUD or {}
CoDHUD.Factions = CoDHUD.Factions or {}

util.AddNetworkString("CoDHUD_ChatMessage")
util.AddNetworkString("CoDHUD_KillfeedMessage")
util.AddNetworkString("CoDHUD_PlayerChangeTeam")
util.AddNetworkString("CoDHUD_PlayerAutoBalanced")
util.AddNetworkString("CoDHUD_RestrictFactionsSync")

CreateConVar("codhud_autofaction_limit", "2", { FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED }, "Max number of active factions before enforcing auto-balance.")
CreateConVar("codhud_restrictfactions", "1", {FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED}, "Restrict when players can change factions: 0 = disabled, 1 = free, 2 = pool only")

-- [[ 1. FACTION RELATED ]]
-- Faction Name Mapping
CoDHUD.Factions.validfactions = {
    ["mw2"] = {
        ["rangers"] = "Army Rangers",
        ["taskforce141"] = "Task Force 141",
        ["seals"] = "Navy SEALs",
        ["ussr"] = "Spetsnaz",
        ["arab"] = "OpFor",
        ["militia"] = "Militia"
    }
}

function CoDHUD.Factions.GetFactionName(factionID)
    if factionID == "spectator" then return "Spectator" end
    return CoDHUD.Factions.validfactions.mw2[factionID]
end

function CoDHUD.Factions.CanPlayerChooseFaction(ply, faction)
    local mode = GetConVar("codhud_restrictfactions"):GetInt()

    if CoDHUD_RoundEnding then return false end
    if CoDHUD_RoundActive and not CoDHUD.Factions.IsSelectedFaction(faction, CoDHUD.Factions.ActivePoolSelection or 0) then return false end
    if ply:Team() == TEAM_SPECTATOR then
        return not CoDHUD_RoundActive or table.HasValue(CoDHUD.Factions.ActivePool or {}, faction)
    end
    if CoDHUD_RoundStarting then return false end

    -- 0 = cannot change
    if mode == 0 then
        return false
    end

    -- 1 = free
    if mode == 1 then
        return true
    end

    -- 2 = only from pool
    if mode == 2 then
        local pool = CoDHUD.Factions.ActivePool or {}
        return table.HasValue(pool, faction)
    end

    return true
end

function CoDHUD.Factions.GetFactionCounts()
    local counts = {}

    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Team() ~= TEAM_SPECTATOR then
            local f = ply:GetNW2String("CoDHUD_Faction", "rangers")
            counts[f] = (counts[f] or 0) + 1
        end
    end

    return counts
end

function CoDHUD.Factions.BuildFactionPool(factionTable, mask)
    if mask and mask ~= 0 then
        local pool = {}
        for _, choice in ipairs(CoDHUD.Factions.SelectionChoices) do
            if factionTable[choice.id] and bit.band(mask, choice.flag) ~= 0 then pool[#pool + 1] = choice.id end
        end
        return pool
    end
    local limit = GetConVar("codhud_autofaction_limit"):GetInt()

    local all = {}
    for k, _ in pairs(factionTable) do
        table.insert(all, k)
    end

    table.Shuffle(all)

    local pool = {}

    if limit <= 0 or limit >= #all then
        return all -- no restriction
    end
	
	if CoDHUD_ActiveGamemode == "dm" then return all end

    for i = 1, limit do
        table.insert(pool, all[i])
    end

    return pool
end

function CoDHUD.Factions.RebuildPool(mask)
    local factions = CoDHUD.Factions
    factions.ActivePoolSelection = mask or 0
    factions.ActivePoolMode = CoDHUD_ActiveGamemode
    factions.ActivePool = factions.BuildFactionPool(factions.validfactions.mw2, factions.ActivePoolSelection)
    SetGlobalInt("GW4X_ActiveFactionSelection", factions.ActivePoolSelection)
end

hook.Add("Initialize", "CoDHUD_InitPool", function()
    timer.Simple(0.1, function()
        CoDHUD.Factions.RebuildPool()
    end)
end)

function CoDHUD.Factions.IsTwoFactionMode()
    local pool = CoDHUD.Factions.ActivePool
    return pool and #pool == 2
end

function CoDHUD.Factions.GetTwoFactionMap()
    local pool = CoDHUD.Factions.ActivePool
    if not pool or #pool ~= 2 then return nil end

    return {
        [pool[1]] = 1,
        [pool[2]] = 2
    }
end

function CoDHUD.Factions.PickBestFaction(factionTable)
    local counts = CoDHUD.Factions.GetFactionCounts()

    local limit = GetConVar("codhud_autofaction_limit"):GetInt()

    local factions = {}
    for k, _ in pairs(factionTable) do
        table.insert(factions, k)
    end

    local activeFactionCount = 0
    for _, c in pairs(counts) do
        if c > 0 then activeFactionCount = activeFactionCount + 1 end
    end

    if limit > 0 and activeFactionCount < limit then
        return factions[math.random(#factions)]
    end

    local lowestCount = math.huge
    local best = {}

    for _, f in ipairs(factions) do
        local c = counts[f] or 0

        if c < lowestCount then
            lowestCount = c
            best = { f }
        elseif c == lowestCount then
            table.insert(best, f)
        end
    end

    return best[math.random(#best)]
end

function CoDHUD.Factions.PickFromPool(counts)
    local pool = CoDHUD.Factions.ActivePool
    if not pool or #pool == 0 then return "rangers" end

    -- Find empty factions first
    local empty = {}
    for _, f in ipairs(pool) do
        if not counts[f] or counts[f] == 0 then
            table.insert(empty, f)
        end
    end

    -- STEP 1: unique seeding
    if #empty > 0 then
        return empty[math.random(#empty)]
    end

    -- STEP 2: least populated
    local lowest = math.huge
    local best = {}

    for _, f in ipairs(pool) do
        local c = counts[f] or 0

        if c < lowest then
            lowest = c
            best = { f }
        elseif c == lowest then
            table.insert(best, f)
        end
    end

    return best[math.random(#best)]
end

function CoDHUD.Factions.PickBalancedFromPool(pool)
    local counts = CoDHUD.Factions.GetFactionCounts()

    local bestFaction
    local lowest = math.huge

    for _, faction in ipairs(pool) do
        local count = counts[faction] or 0
        if count < lowest then
            lowest = count
            bestFaction = faction
        end
    end

    return bestFaction
end

local function CoDHUD_GetJoinFaction()
    local factionTable = CoDHUD.Factions.validfactions.mw2

    local pool = CoDHUD.Factions.ActivePool
    local limit = GetConVar("codhud_autofaction_limit"):GetInt()

    local counts = CoDHUD.Factions.GetFactionCounts()

    if pool and #pool > 0 then
        return CoDHUD.Factions.PickFromPool(counts)
    end

    local activeFactions = {}

    for f, _ in pairs(factionTable) do
        if (counts[f] or 0) > 0 then
            table.insert(activeFactions, f)
        end
    end

    -- If nobody is in any faction yet → fall back to all factions
    if #activeFactions == 0 then
        local all = {}
        for f, _ in pairs(factionTable) do
            table.insert(all, f)
        end
        return all[math.random(#all)]
    end

    local activeFactionCount = #activeFactions

    -- If only 1 faction is populated AND limit is 0 or >2 → random any faction
    if activeFactionCount == 1 and (limit == 0 or limit > 2) then
        local all = {}
        for f, _ in pairs(factionTable) do
            table.insert(all, f)
        end
        return all[math.random(#all)]
    end

    -- Otherwise: balance between active factions
    local lowest = math.huge
    local best = {}

    for _, f in ipairs(activeFactions) do
        local c = counts[f] or 0

        if c < lowest then
            lowest = c
            best = { f }
        elseif c == lowest then
            table.insert(best, f)
        end
    end

    return best[math.random(#best)]
end

local function CoDHUD_AssignFaction(ply)
    if ply.CoDHUD_StoredFaction then return end

    local faction = CoDHUD_GetJoinFaction()

    ply.CoDHUD_StoredFaction = faction
    ply:SetNW2String("CoDHUD_Faction", faction)
    hook.Run("GW4XFactionChanged", ply, faction)
end

gameevent.Listen( "player_activate" )
hook.Add( "player_activate", "CoDHUD_JoinRoundSync", function(data)
	local id = data.userid				-- Same as Player:UserID() for the speaker
	local ply = Player(id)

    if not IsValid(ply) then return end

	CoDHUD_AssignFaction(ply)

    timer.Simple(0.1, function()
        -- No active round
        if not _G.CoDHUD_RoundActive then return end
        if GW4X and GW4X.Deployment then
            if CoDHUD_RoundEnding then GW4X.Deployment.HoldForRoundEnd(ply)
            else GW4X.Deployment.Begin(ply) end
            return
        end

        local maxtimer = GetConVar("codhud_time_limit"):GetFloat()

        local remaining = 0

        if CoDHUD_RoundStarting and CoDHUD_RoundStartTimer then
            remaining = math.max(0, math.ceil(CoDHUD_RoundStartTimer - CurTime()))
        end

		ply:Spawn() -- Force a respawn, just in case

        if remaining > 0 then
            ply:Freeze(true)
        end

        CoDHUD_SendRoundStart(ply, remaining, maxtimer)

    end)
end)

hook.Add("PlayerDisconnected", "CoDHUD_ResetLateJoinFlag", function(ply)
    if IsValid(ply) then
        ply.CoDHUD_HasSyncedRound = nil
    end
end)

hook.Add("PlayerSelectSpawn", "CoDHUD_TwoFactionSpawns", function(ply)
	if CoDHUD_ActiveGamemode == "dm" then return end
    if not CoDHUD.Factions.IsTwoFactionMode() then return end

    local map = CoDHUD.Factions.GetTwoFactionMap()
    if not map then return end

    local faction = ply.CoDHUD_StoredFaction 
        or ply:GetNW2String("CoDHUD_Faction", "rangers")

    local teamID = map[faction]
    if not teamID then return end

    if teamID == 1 then
        local spawns = ents.FindByClass("info_player_counterterrorist")
        if #spawns > 0 then return table.Random(spawns) end

    elseif teamID == 2 then
        local spawns = ents.FindByClass("info_player_terrorist")
        if #spawns > 0 then return table.Random(spawns) end
    end
end)

local function SyncRestrictFactions()
    net.Start("CoDHUD_RestrictFactionsSync")
    net.WriteUInt(GetConVar("codhud_restrictfactions"):GetInt(), 2)
    net.Broadcast()
end

cvars.AddChangeCallback("codhud_restrictfactions", function()
    SyncRestrictFactions()
end)

hook.Add("PlayerInitialSpawn", "CoDHUD_SendRestrictFactions", function(ply)
    net.Start("CoDHUD_RestrictFactionsSync")
    net.WriteUInt(GetConVar("codhud_restrictfactions"):GetInt(), 2)
    net.Send(ply)
end)

-- [[ 2. CHAT INTERCEPTION ]]
hook.Add("PlayerSay", "CoDHUD_Chat_Interceptor", function(ply, text, teamOnly)
    if text == "" then return "" end

    -- Get faction ID and exact Name
    local factionID = ply:GetNW2String("CoDHUD_Faction", "rangers")
    local factionName = CoDHUD.Factions.GetFactionName(factionID) or "Army Rangers"

    -- Broadcast to relevant players via Net Message
    net.Start("CoDHUD_ChatMessage")
        net.WriteEntity(ply)
        net.WriteString(text)
        net.WriteBool(teamOnly)
        net.WriteString(factionName)
        
    if teamOnly then
        -- TEAM CHAT: Only send to players with the exact same faction
        local targets = {}
        for _, v in ipairs(player.GetAll()) do
            if v:GetNW2String("CoDHUD_Faction", "rangers") == factionID then
                table.insert(targets, v)
            end
        end
        net.Send(targets)
    else
        -- GLOBAL CHAT: Send to everyone
        net.Broadcast()
    end

    -- Suppress the default Garry's Mod chat so we don't get double messages
    -- return "" -- Unnecessary.
end)

-- [[ 3. KILLFEED ]]
util.AddNetworkString("GW4X_DeathCause")
-- Captures the damage type right before death so we know if it was a fall, blast, etc.
hook.Add("EntityTakeDamage", "CoDHUD_Killfeed_CaptureDamage", function(target, dmginfo)
    if target:IsPlayer() or target:IsNPC() then
        target.CoDHUD_LastDamageType = dmginfo:GetDamageType()
        
        -- Check for headshot
        if target:IsPlayer() and target:LastHitGroup() == HITGROUP_HEAD then
            target.CoDHUD_WasHeadshot = true
        else
            target.CoDHUD_WasHeadshot = false
        end
    end
end)
-- The killfeed icon of a killstreak entity, read from its definition (its NW2 reward can be unset on a fresh rocket).
local function streakIcon(ent)
 local killstreaks=GW4X and GW4X.Killstreaks
 if not killstreaks or not IsValid(ent) or not ent.GW4XKillstreak then return end
 return killstreaks.KillfeedIcons[ent.Definition and ent.Definition.id or ent:GetNW2String("GW4X_Reward","")]
end
-- Remember the last killstreak hit too, for deaths whose inflictor is gone by the time the death is reported.
hook.Add("EntityTakeDamage","GW4X.Killfeed.StreakHit",function(victim,damage)
 local icon=streakIcon(damage:GetInflictor())
 if icon then victim.GW4XStreakHit={icon,CurTime()} end
end)
local function sendDeathCause(victim,inflictor)
 local damage=victim.CoDHUD_LastDamageType or 0
 local equipment=IsValid(inflictor) and inflictor.GetEquipmentKind and inflictor:GetEquipmentKind()
 local hit=victim.GW4XStreakHit
 local streakIcon=streakIcon(inflictor) or hit and CurTime()-hit[2]<1 and hit[1]
 -- Any other equipment kill shows that equipment's icon (frag, C4, Claymore...).
 local cause=bit.band(damage,DMG_FALL)~=0 and "falling" or bit.band(damage,DMG_CRUSH)~=0 and "crush"
  or streakIcon or equipment=="throwing_knife" and "impale" or equipment and equipment~="" and "equipment:"..equipment
  or victim.CoDHUD_WasHeadshot and bit.band(damage,DMG_BULLET)~=0 and "headshot" or ""
 net.Start("GW4X_DeathCause");net.WriteEntity(victim);net.WriteString(cause);net.Broadcast()
end
hook.Add("PlayerDeath","GW4X.Killfeed.DeathCause",function(victim,inflictor) sendDeathCause(victim,inflictor) end)
hook.Add("OnNPCKilled","GW4X.Killfeed.DeathCause",function(victim,_,inflictor) sendDeathCause(victim,inflictor) end)

