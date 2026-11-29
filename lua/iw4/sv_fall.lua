local IW4 = IW4

local fallForce = Vector(0, 0, -1)

function IW4.ApplyFallDamage(ply, damage)
    local world = game.GetWorld()
    local info = DamageInfo()
    info:SetDamage(damage)
    info:SetDamageType(DMG_FALL)
    info:SetAttacker(world)
    info:SetInflictor(world)
    info:SetDamageForce(fallForce)
    info:SetDamagePosition(ply:GetPos())
    ply:TakeDamageInfo(info)
end
