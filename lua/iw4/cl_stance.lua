local deniedMessages = {
    {"Can't Stand Here", "Can't Stand To Use This Weapon Here."},
    {"Can't Crouch Here", "Can't Crouch To Use This Weapon Here."},
    {"Prone Blocked", "Can't Go Prone With This Weapon."}
}
local deniedAt, deniedReason, deniedText
local duration, blink = 1.8, .6

hook.Remove("IW4_StanceEvent", "GW4X.Movement.StanceHint")
hook.Add("IW4_StanceEvent", "GW4X.Movement.StanceHint", function(_, reason)
    local messages = deniedMessages[reason]
    if not messages then return end
    local now = CurTime()
    if deniedReason ~= reason or now - deniedAt >= duration then deniedAt = now end
    deniedReason = reason
    deniedText = GW4X.Text(messages[IW4.Weapons.BlocksProne(LocalPlayer():GetActiveWeapon()) and 2 or 1])
end)

hook.Add("HUDPaint", "GW4X.Movement.Stance", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    local ply = LocalPlayer()
    if not deniedAt or not IW4.Enabled() or not IsValid(ply) or not ply:Alive() or IW4.PresentationBlocked()
        or not IW4.ClientSetting("iw4_cl_stance_hud"):GetBool()
        or hook.Run("HUDShouldDraw", "GW4XStance") == false then return end
    local elapsed = CurTime() - deniedAt
    if elapsed >= duration then return end

    local alpha = 255 * (elapsed % blink) / blink
    draw.SimpleTextOutlined(deniedText, "PerksHudFont", ScrW() / 2, ScrH() * (110 / 480),
        Color(255, 255, 255, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, alpha))
end)
