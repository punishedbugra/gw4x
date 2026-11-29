---- [ SERVER HITMARKER & XP ] ----

-- Network Strings
util.AddNetworkString("CoDHUD_HitNotification")

local protection = setmetatable({}, {__mode = "k"})
hook.Add("EntityTakeDamage", "GW4X.Hitmarker.Protection", function(target, damage)
 if not target:IsPlayer() then return end
 local kind
 if target:GetNW2String("GW4X_Deathstreak", "") == "painkiller"
  and target:GetNW2Float("GW4X_DeathstreakUntil", 0) > CurTime() then
  kind = 2
 elseif target:GetNW2Bool("GW4X_BlastShield", false) then
  kind = 1
 end
 protection[target] = kind and {kind, CurTime(), damage:GetAttacker()} or nil
end)
function CoDHUD.GetDamageFeedback(target, attacker)
 local hit = protection[target]
 return hit and hit[2] == CurTime() and hit[3] == attacker and hit[1] or 0
end
for _, suffix in ipairs({"", "_blastshield", "_endgame"}) do
 resource.AddFile("materials/mw2/icons/damage_feedback" .. suffix .. ".png")
end

function CoDHUD.SendHitFeedback(attacker, target, isKill)
    if not IsValid(attacker) or not attacker:IsPlayer() or attacker == target then return end
    net.Start( "CoDHUD_HitNotification" )
        net.WriteBool( isKill )
        net.WriteUInt(CoDHUD.GetDamageFeedback(target, attacker), 2)
    net.Send( attacker )
    hook.Run("GW4XHitFeedbackSent",target,attacker)
end

hook.Add("CoDHUD_OnDamage", "CoDHUD_OnDamage_HitMarker", function(target, attacker, isKill)
    CoDHUD.SendHitFeedback(attacker, target, isKill)
end)
