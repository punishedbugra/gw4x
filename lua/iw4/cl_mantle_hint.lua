if SERVER then
    resource.AddFile("materials/vgui/iw4/hint_mantle.png")
    return
end

CreateClientConVar("iw4_mantle_hint", "1", true, false,
    "Show the 'Press [jump] to Mantle' prompt when a ledge is climbable.")
local hintMat = Material("vgui/iw4/hint_mantle.png", "smooth")
surface.CreateFont("IW4_MantleHint", {
    font = "Conduit ITC Light", size = 52, weight = 300, antialias = true, shadow = true,
})
local KEY_COLOR = Color(255, 209, 0)
local TEXT_COLOR = Color(255, 255, 255)
local jumpKey, nextKeyCheck = "SPACE", 0
local function GetJumpKey()
    if CurTime() >= nextKeyCheck then
        nextKeyCheck = CurTime() + 1
        local code = GW4X.Controls and GW4X.Controls.Code(GW4X.Controls.Rows.movement[5])
        local k = code and code > 0 and input.GetKeyName(code) or input.LookupBinding("+jump") or input.LookupBinding("jump")
        jumpKey = k and string.upper(k) or "SPACE"
    end
    return jumpKey
end

hook.Add("HUDPaint", "IW4_MantleHint", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if IW4.PresentationBlocked() or not GetConVar("iw4_mantle_hint"):GetBool() then return end

    local ply = LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    if not (IW4Mantle and IW4Mantle.IsAvailable and IW4Mantle.IsAvailable(ply)) then return end

    local key = GetJumpKey()
    local pre, mid = "Press ", " to "

    surface.SetFont("IW4_MantleHint")
    local wPre, th = surface.GetTextSize(pre)
    local wKey = surface.GetTextSize(key)
    local wMid = surface.GetTextSize(mid)
    local iconSize = math.floor(th * 1.45)
    local gap = math.max(2, math.floor(th * 0.12))
    local totalW = wPre + wKey + wMid + gap + iconSize

    local cy = math.floor(ScrH() * 0.84)
    local x = math.floor(ScrW() * 0.5 - totalW * 0.5)
    draw.SimpleText(pre, "IW4_MantleHint", x, cy, TEXT_COLOR, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    x = x + wPre
    draw.SimpleText(key, "IW4_MantleHint", x, cy, KEY_COLOR, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    x = x + wKey
    draw.SimpleText(mid, "IW4_MantleHint", x, cy, TEXT_COLOR, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    x = x + wMid + gap

    surface.SetMaterial(hintMat)
    surface.SetDrawColor(255, 255, 255, 255)
    surface.DrawTexturedRect(x, math.floor(cy - iconSize * 0.5), iconSize, iconSize)
end)
