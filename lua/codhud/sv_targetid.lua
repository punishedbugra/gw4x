util.AddNetworkString("GW4X_FriendlyDeath")

hook.Add("PlayerDeath", "GW4X.TargetID.FriendlyDeath", function(victim)
 local recipients = victim:IsBot() and {} or {victim}
 if CoDHUD_ActiveGamemode ~= "dm" then
  for _, ply in ipairs(player.GetHumans()) do
   if ply ~= victim and CoDHUD.Factions.Relation(ply, victim) == "friendly" then
    recipients[#recipients + 1] = ply
   end
  end
 end
 if #recipients == 0 then return end
 net.Start("GW4X_FriendlyDeath")
 net.WriteVector(victim:GetPos() + Vector(0, 0, 80))
 net.Send(recipients)
end)
