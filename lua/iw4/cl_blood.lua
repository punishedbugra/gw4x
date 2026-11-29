local IW4 = IW4

local CurTime = CurTime
local IsValid = IsValid
local LocalPlayer = LocalPlayer
local ScrH = ScrH
local ScrW = ScrW
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local render_OverrideBlend = render.OverrideBlend
local surface_DrawTexturedRect = surface.DrawTexturedRect
local surface_SetDrawColor = surface.SetDrawColor
local surface_SetMaterial = surface.SetMaterial

local PMF = IW4.PMF

local enabled = IW4.ClientSetting("iw4_cl_blood_overlay")

local SHADER_REV = "b"
local LERP_RATE = 0.300000011920929
local MSEC_SCALE = 0.001000000047497451
local BYTE_MAX = 255
local TRUNCATE_EPSILON = 9.313225746154785e-10

local material = CreateMaterial("iw4_blood_overlay_" .. SHADER_REV, "screenspace_general", {
    ["$pixshader"] = "iw4_splatter_" .. SHADER_REV .. "_ps30",
    ["$vertexshader"] = "iw4_splatter_" .. SHADER_REV .. "_vs30",
    ["$basetexture"] = "iw4/hud/blood_defocus_color",
    ["$texture1"] = "iw4/hud/blood_defocus_mask",
    ["$linearread_basetexture"] = "1",
    ["$linearread_texture1"] = "1",
    ["$linearwrite"] = "1",
    ["$ignorez"] = "1",
    ["$depthtest"] = "0",
    ["$c0_x"] = "0"
})

local value = 0
local lastTime = nil
local lastTarget = nil
local lastAlive = false

local function Target(ply)
    if ply:GetObserverMode() ~= OBS_MODE_IN_EYE then return ply end
    local target = ply:GetObserverTarget()
    if IsValid(target) and target:IsPlayer() then return target end
    return ply
end

local function Visible(target)
    if not enabled:GetBool() or not IW4.Enabled() or not target:Alive() then return false end
    local moveType = target:GetMoveType()
    if moveType == MOVETYPE_OBSERVER then return false end
    if moveType == MOVETYPE_NOCLIP and not IW4.HasFlag(IW4.GetFlags(target), PMF.MANTLE) then return false end
    return hook.Run("HUDShouldDraw", "IW4BloodOverlay") ~= false
end

local function HealthFraction(target)
    local health, maxHealth = target:Health(), target:GetMaxHealth()
    if health == 0 or maxHealth == 0 then return 0 end
    return math_min(math_max(health / maxHealth, 0), 1)
end

local function Update(fraction, frametime)
    local goal = 1 - fraction
    if goal < value then value = value - frametime * MSEC_SCALE * LERP_RATE end
    if value < goal then value = goal end
end

local function Draw()
    local alpha = math_min(math_max(math_floor(value * BYTE_MAX + TRUNCATE_EPSILON), 0), BYTE_MAX)
    if alpha == 0 then return end
    material:SetFloat("$c0_x", alpha / BYTE_MAX)
    surface_SetMaterial(material)
    surface_SetDrawColor(BYTE_MAX, BYTE_MAX, BYTE_MAX, BYTE_MAX)
    render_OverrideBlend(true, BLEND_ONE, BLEND_ONE_MINUS_SRC_ALPHA, BLENDFUNC_ADD)
    surface_DrawTexturedRect(0, 0, ScrW(), ScrH())
    render_OverrideBlend(false)
end

hook.Add("HUDPaintBackground", "IW4_BloodOverlay", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    if IW4.PresentationBlocked() then return end
    local ply = LocalPlayer()
    if not IsValid(ply) then return end
    local now = math_floor(CurTime() * 1000)
    local frametime = lastTime ~= nil and math_max(now - lastTime, 0) or 0
    lastTime = now

    local target = Target(ply)
    local alive = target:Alive()
    if target ~= lastTarget or (alive and not lastAlive) then value = 0 end
    lastTarget, lastAlive = target, alive
    if not Visible(target) then return end

    Update(HealthFraction(target), frametime)
    if value ~= 0 then Draw() end
end)
