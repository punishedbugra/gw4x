---- [ SERVER MEDALS ] ----

if SERVER then
    for _, medal in ipairs({"Headshot","DoubleKill","TripleKill","MultiKill","Longshot",
        "OneShot","FirstBlood","Comeback","Payback","Stuck"}) do
        util.AddNetworkString("CoDHUD_Medal_"..medal)
    end
    util.AddNetworkString("GW4X_CombatMedal")

    hook.Add("GW4XSemtexStuck", "CoDHUD.Medal.Stuck", function(thrower, target)
        if not IsValid(thrower) or not thrower:IsPlayer() then return end
        if CoDHUD.Factions.Relation(thrower, target) ~= "enemy" then return end
        net.Start("CoDHUD_Medal_Stuck")
        net.Send(thrower)
    end)

    -- Track Headshots
    local function MarkHeadshot(ent, hitgroup, dmginfo)
        if not IsValid(ent) then return end
        ent.WasHeadshotByMW2 = hitgroup == HITGROUP_HEAD
        ent.WasLastStandHeadshotByMW2 = hitgroup==HITGROUP_HEAD and ent:GetNW2Bool("IW4LastStand",false)
    end
    hook.Add("ScaleNPCDamage", "CoDHUD_MarkHeadshotNPC", MarkHeadshot)
    hook.Add("ScalePlayerDamage", "CoDHUD_MarkHeadshotPlayer", MarkHeadshot)

    -- Capture damage data for One Shot Kill logic
    hook.Add("EntityTakeDamage", "CoDHUD_CaptureLastDamage", function(target, dmginfo)
        if not IsValid(target) then return end
        local session=target.GW4XEquipmentSession
        target.LastMW2DmgData = {
            health = target:Health(),
            damage = dmginfo:GetDamage(),
            isExplosion = dmginfo:IsExplosionDamage(),
            type = dmginfo:GetDamageType(),
            heldFrag = session and IsValid(session.primed) and GW4X.Grenades and GW4X.Grenades.IsFrag(session.primed)
        }
    end)

    local bursts = setmetatable({}, {__mode = "k"})
    local function getBurst(attacker)
        local burst = bursts[attacker]
        if not burst or CurTime() - burst.last > 1.5 then
            burst = {count = 0, medals = {}, last = CurTime()}
            bursts[attacker] = burst
        end
        return burst
    end

    local function award(attacker, name)
        local burst = getBurst(attacker)
        local duplicate = burst.medals[name] == true
        burst.medals[name] = true
        net.Start("CoDHUD_Medal_" .. name)
        net.WriteBool(duplicate)
        net.Send(attacker)
        if not duplicate and name == "Headshot" and IW4 and IW4.Enabled() and IW4.Setting("iw4_hitsounds") then
            IW4.PlayLocalSound(attacker, "bullet_impact_headshot_2")
        end
    end

    function CoDHUD.AwardCombatMedal(ply,id)
        if not IsValid(ply) or not ply:IsPlayer() or not CoDHUD.ExtraMedals[id]
            or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end
        local burst=getBurst(ply)
        local duplicate=burst.medals[id]==true
        burst.medals[id]=true
        net.Start("GW4X_CombatMedal")
        net.WriteString(id)
        net.WriteBool(duplicate)
        net.Send(ply)
    end

    function CoDHUD.RecordMultiKill(attacker)
        local burst = getBurst(attacker)
        burst.count = burst.count + 1
        burst.last = CurTime()
        timer.Create("CoDHUD_MultiKillTimer_" .. attacker:EntIndex(), 1.5, 1, function()
            if not IsValid(attacker) or bursts[attacker] ~= burst then return end
            bursts[attacker] = nil
            local count = burst.count
            if count < 2 then return end
            if attacker:IsPlayer() then
                net.Start("CoDHUD_Medal_" .. (count == 2 and "DoubleKill" or count == 3 and "TripleKill" or "MultiKill"))
                net.WriteBool(false)
                net.Send(attacker)
            end
            hook.Run("GW4XMultiKill", attacker, count)
        end)
    end
    hook.Add("GW4XRoundStarted", "CoDHUD.ResetMultiKills", function()
        bursts = setmetatable({}, {__mode = "k"})
    end)

    local function CoDHUD_CheckMedals(victim, attacker, inflictor)
        if not IsValid(attacker) or not attacker:IsPlayer() or attacker == victim
            or CoDHUD.Factions.Relation(attacker,victim)~="enemy" or CoDHUD_RoundStarting or CoDHUD_RoundEnding then return end

        local melee=IsValid(inflictor) and (inflictor:GetClass()=="weapon_gw4x_quickknife"
            or inflictor.GetEquipmentKind and inflictor:GetEquipmentKind()=="throwing_knife")
        if melee and inflictor.GW4XBackstabTarget==victim then CoDHUD.AwardCombatMedal(attacker,"backstab") end
        if melee then victim.LastMW2DmgData=nil;return end
        if not attacker:Alive() then CoDHUD.AwardCombatMedal(attacker,"afterlife") end
        if victim:IsPlayer() and GW4X.Killstreaks and GW4X.Killstreaks.NearReward
            and GW4X.Killstreaks.NearReward(victim) then CoDHUD.AwardCombatMedal(attacker,"buzzkill") end

        -- 1. FIRST BLOOD (Only triggers on the first kill of the round/map)
        if not CoDHUD_FirstBloodOccurred then
            award(attacker, "FirstBlood")
            CoDHUD_FirstBloodOccurred = true
        end

        -- 2. PAYBACK (Revenge on the person who last killed you)
        if attacker.codhud_LastKiller == victim then
            award(attacker, "Payback")
            attacker.codhud_LastKiller = nil -- Revenge complete
        end

        -- 3. COMEBACK (Getting a kill after a death streak of 3+)
        attacker.codhud_DeathStreak = attacker.codhud_DeathStreak or 0
        if attacker.codhud_DeathStreak >= 3 then
            award(attacker, "Comeback")
        end
        attacker.codhud_DeathStreak = 0 -- Streak broken by getting a kill

        -- 4. HEADSHOT
        if victim.WasHeadshotByMW2 and victim.LastMW2DmgData
            and bit.band(victim.LastMW2DmgData.type, DMG_BULLET + DMG_BUCKSHOT) ~= 0 then
            if victim.WasLastStandHeadshotByMW2 then CoDHUD.AwardCombatMedal(attacker,"execution")
            else award(attacker, "Headshot") end
        end
        victim.WasHeadshotByMW2 = false
        victim.WasLastStandHeadshotByMW2 = false

        -- 5. LONGSHOT (Distance based)
        local dist = attacker:GetPos():Distance(victim:GetPos())
        if dist > 1200 then
            award(attacker, "Longshot")
        end

        -- 6. ONE SHOT KILL
        local dData = victim.LastMW2DmgData
        if dData then
            if dData.heldFrag then CoDHUD.AwardCombatMedal(attacker,"martyrdoh") end
            local maxHP = victim:GetMaxHealth()
            -- Check if one hit dealt >= Max Health and health was >= Max Health and wasn't melee (DMG_GENERIC only, DMG_CLUB, DMG_SLASH) or explosion
            if not dData.isExplosion and not (dData.type == 0 or bit.band(dData.type, DMG_CLUB+DMG_SLASH) ~= 0) and dData.damage >= maxHP and dData.health >= maxHP then
                award(attacker, "OneShot")
            end
            victim.LastMW2DmgData = nil 
        end

    end

    -- Hook for Player Deaths
    hook.Add("PlayerDeath", "CoDHUD_Medal_PlayerDeath", function(victim, inflictor, attacker)
        -- Track death streak for the victim
        victim.codhud_DeathStreak = (victim.codhud_DeathStreak or 0) + 1
        
        -- Track who killed the victim for Payback logic
        if IsValid(attacker) and attacker:IsPlayer() and attacker ~= victim then
            victim.codhud_LastKiller = attacker
        end

        CoDHUD_CheckMedals(victim, attacker, inflictor)
    end)

    -- Hook for NPC Deaths
    hook.Add("OnNPCKilled", "CoDHUD_Medal_NPCDeath", function(npc, attacker, inflictor)
        CoDHUD_CheckMedals(npc, attacker, inflictor)
    end)
    
    -- Reset First Blood when the map is cleaned up or round resets
    hook.Add("PostCleanupMap", "CoDHUD_ResetFirstBlood", function()
        CoDHUD_FirstBloodOccurred = false
        bursts = setmetatable({}, {__mode = "k"})
    end)
end
