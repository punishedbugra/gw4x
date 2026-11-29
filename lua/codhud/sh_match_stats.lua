local stats = {}
CoDHUD.MatchStats = stats

function stats.Kills(ply)
    return ply:GetNW2Int("GW4X_MatchKills", math.max(0, ply:Frags()))
end

function stats.KillColumn(ply)
    return ply:GetNW2Int("GW4X_MatchKills", ply:Frags()) - ply:GetNW2Int("GW4X_MatchSuicides", 0)
end

function stats.Deaths(ply)
    return ply:GetNW2Int("GW4X_MatchDeaths", ply:Deaths())
end

function stats.Rescues(ply)
    return ply:GetNW2Int("GW4X_MatchRescues", 0)
end

function stats.Score(ply)
    return stats.Kills(ply)*100+stats.Rescues(ply)*CoDHUD.ExtraMedals.rescuer[3]
end

if CLIENT then return end

local damageByVictim, lastEnemyKill = {}, {}
local activity = {}
local assistWindow = 10
local function active()
    return CoDHUD_RoundActive and not CoDHUD_RoundStarting and not CoDHUD_RoundEnding
end

local function finishLife(row, now)
    if not row.lifeStart then return end
    row.longestLife = math.max(row.longestLife, now - row.lifeStart)
    row.lifeStart, row.position = nil, nil
end

function stats.AccoladeActivity(ply)
    local row = activity[ply]
    if not row then return false, 0, 0 end
    finishLife(row, CurTime())
    return true, row.longestLife, row.distance
end

local function increment(ply, key)
    ply:SetNW2Int(key, ply:GetNW2Int(key, 0) + 1)
end

local function reset(ply)
    ply.GW4XMatchLifeKills = 0
    ply.GW4XMatchBestStreak = 0
    ply:SetNW2Int("GW4X_MatchKills", 0)
    ply:SetNW2Int("GW4X_MatchSuicides", 0)
    ply:SetNW2Int("GW4X_MatchDeaths", 0)
    ply:SetNW2Int("GW4X_MatchRescues", 0)
    ply:SetNWInt("Assists", 0)
end

local function enemy(attacker, victim)
    return IsValid(attacker) and attacker:IsPlayer() and attacker ~= victim
        and CoDHUD.Factions.Relation(attacker, victim) == "enemy"
end

hook.Add("GW4XRoundStarted", "GW4X.MatchStats.Reset", function()
    damageByVictim, lastEnemyKill = {}, {}
    activity = {}
    for _, ply in ipairs(player.GetAll()) do reset(ply) end
end)

timer.Create("GW4X.MatchStats.Activity", .25, 0, function()
    if not active() then return end
    local now = CurTime()
    for _, ply in ipairs(player.GetAll()) do
        local row = activity[ply]
        if ply:Alive() and ply:Team() ~= TEAM_SPECTATOR then
            if not row then
                row = {longestLife = 0, distance = 0}
                activity[ply] = row
            end
            row.lifeStart = row.lifeStart or now
            local pos = ply:GetMoveType() ~= MOVETYPE_NOCLIP and ply:GetPos() or nil
            if pos and row.position then
                local distance = (pos - row.position):Length2D()
                if distance <= 260 then row.distance = row.distance + distance end
            end
            row.position = pos
        elseif row then
            finishLife(row, now)
        end
    end
end)

hook.Add("PlayerInitialSpawn", "GW4X.MatchStats.Join", function(ply)
    if CoDHUD_RoundActive then reset(ply) end
end)

hook.Add("PlayerSpawn", "GW4X.MatchStats.Spawn", function(ply)
    damageByVictim[ply],lastEnemyKill[ply] = nil,nil
    local row = activity[ply]
    if row then finishLife(row, CurTime()) end
end)

hook.Add("PlayerDisconnected", "GW4X.MatchStats.Disconnect", function(ply)
    damageByVictim[ply], lastEnemyKill[ply] = nil, nil
    activity[ply] = nil
    for _, hits in pairs(damageByVictim) do hits[ply] = nil end
end)

hook.Add("PostEntityTakeDamage", "GW4X.MatchStats.Hit", function(victim, damage, took)
    if not active() or not took or not victim:IsPlayer() or not victim:Alive() or damage:GetDamage() <= 0 then return end
    local attacker = damage:GetAttacker()
    if not enemy(attacker, victim) then return end
    local hits = damageByVictim[victim] or {}
    hits[attacker] = CurTime()
    damageByVictim[victim] = hits
end)

hook.Add("PlayerDeath", "GW4X.MatchStats.Death", function(victim, _, attacker)
    local hits = damageByVictim[victim]
    damageByVictim[victim] = nil
    if not active() then return end
    local row = activity[victim]
    if row then finishLife(row, CurTime()) end
    increment(victim, "GW4X_MatchDeaths")
    victim.GW4XMatchLifeKills = 0
    if not IsValid(attacker) or attacker:IsWorld() or attacker == victim then
        increment(victim, "GW4X_MatchSuicides")
        local latest, recent = nil, CurTime()-3
        for enemyPlayer, hit in pairs(hits or {}) do
            if hit>=recent and enemy(enemyPlayer,victim) then latest,recent=enemyPlayer,hit end
        end
        if IsValid(latest) then CoDHUD.AwardCombatMedal(latest,"assistedsuicide") end
        return
    end

    if not enemy(attacker, victim) then return end
    increment(attacker, "GW4X_MatchKills")
    attacker.GW4XMatchLifeKills = (attacker.GW4XMatchLifeKills or 0) + 1
    attacker.GW4XMatchBestStreak = math.max(attacker.GW4XMatchBestStreak or 0, attacker.GW4XMatchLifeKills)
    local now=CurTime()
    local avenged=lastEnemyKill[victim]
    lastEnemyKill[victim]=nil
    lastEnemyKill[attacker]={player=victim,time=now}
    if avenged and now-avenged.time<=5 and IsValid(avenged.player) and avenged.player~=attacker
        and CoDHUD.Factions.Relation(attacker,avenged.player)=="friendly" then
        CoDHUD.AwardCombatMedal(attacker,"avenger")
    end
    for teammate, attackers in pairs(damageByVictim) do
        if teammate~=attacker and IsValid(teammate) and teammate:Alive()
            and attackers[victim] and now-attackers[victim]<=3
            and CoDHUD.Factions.Relation(attacker,teammate)=="friendly" then
            increment(attacker,"GW4X_MatchRescues")
            CoDHUD.AwardCombatMedal(attacker,"rescuer")
            break
        end
    end
    if not hits then return end
    local cutoff = CurTime() - assistWindow
    for helper, lastHit in pairs(hits) do
        if helper ~= attacker and lastHit >= cutoff and enemy(helper, victim) then
            helper:SetNWInt("Assists", helper:GetNWInt("Assists", 0) + 1)
            hook.Run("GW4XAssist", helper, victim)
        end
    end
end)
