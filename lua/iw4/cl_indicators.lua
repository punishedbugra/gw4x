local IW4 = IW4

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local math_atan2 = math.atan2
local math_cos = math.cos
local math_deg = math.deg
local math_min = math.min
local math_rad = math.rad
local math_random = math.random
local math_sin = math.sin
local surface_DrawPoly = surface.DrawPoly
local surface_DrawTexturedRect = surface.DrawTexturedRect
local surface_SetDrawColor = surface.SetDrawColor
local surface_SetMaterial = surface.SetMaterial

local Weapons = IW4.Weapons

local VIRTUAL_WIDTH = 640
local VIRTUAL_HEIGHT = 480
local VIRTUAL_ASPECT = 1.333333373069763
local SCOPED_FRACTION = 0.009999999776482582

local DAMAGE_SLOTS = 12
local DAMAGE_WIDTH = 128
local DAMAGE_HEIGHT = 64
local DAMAGE_OFFSET = 128
local DAMAGE_TIME = 6000
local DAMAGE_JITTER = 20

local hitMaterial = Material("iw4/hud/hit_direction.png", "smooth")
local damageDirection = IW4.ClientSetting("iw4_cl_damage_direction")

local scaleX, scaleY, centerX, centerY = 1, 1, 0, 0

local function UpdatePlacement()
    local w, h = ScrW(), ScrH()
    scaleX = math_min(h * VIRTUAL_ASPECT, w) / VIRTUAL_WIDTH
    scaleY = h / VIRTUAL_HEIGHT
    centerX, centerY = w * 0.5, h * 0.5
end

local function AngleNormalize360(angle)
    return angle % 360
end

local function VecToYaw(x, y)
    if x == 0 and y == 0 then return 0 end
    local yaw = math_deg(math_atan2(y, x))
    if yaw < 0 then yaw = yaw + 360 end
    return yaw
end

local quad = {{x = 0, y = 0, u = 0, v = 0}, {x = 0, y = 0, u = 1, v = 0}, {x = 0, y = 0, u = 1, v = 1},
    {x = 0, y = 0, u = 0, v = 1}}

local function DrawRotatedQuad(cx, cy, points, degrees)
    local radians = math_rad(degrees)
    local c, s = math_cos(radians), math_sin(radians)
    local vx, vy = cx / scaleX, cy / scaleY
    for i = 1, 4 do
        local px, py = points[i * 2 - 1] / scaleX, points[i * 2] / scaleY
        local vertex = quad[i]
        vertex.x = (px * c + vx - py * s) * scaleX
        vertex.y = (px * s + vy + py * c) * scaleY
    end
    surface_DrawPoly(quad)
end

local function Scoped(wep)
    return Weapons.HasScopeOverlay(wep) and Weapons.AimFraction(wep) > SCOPED_FRACTION
end

local function Hidden(ply)
    if not IsValid(ply) or not ply:Alive() or ply:InVehicle() or ply:GetObserverMode() ~= OBS_MODE_NONE then return true end
    return gui.IsGameUIVisible() or Scoped(ply:GetActiveWeapon())
end

local hits = {}
for i = 1, DAMAGE_SLOTS do hits[i] = {start = 0, duration = 0, yaw = 0} end

local function ClearHits()
    for i = 1, DAMAGE_SLOTS do
        local hit = hits[i]
        hit.start, hit.duration, hit.yaw = 0, 0, 0
    end
end

net.Receive("IW4_DamageDirection", function()
    local yawByte = net.ReadUInt(8)
    local slot = hits[1]
    for i = 2, DAMAGE_SLOTS do
        if hits[i].start < slot.start then slot = hits[i] end
    end
    slot.start = IW4.Now()
    slot.duration = DAMAGE_TIME
    slot.yaw = AngleNormalize360(yawByte / 255 * 360 + (math_random() - 0.5) * DAMAGE_JITTER)
end)

local damagePoints = {0, 0, 0, 0, 0, 0, 0, 0}

local function DrawDamageDirection(ply, now)
    local halfWidth = DAMAGE_WIDTH * scaleX * 0.5
    local inner = DAMAGE_OFFSET * scaleY
    local outer = DAMAGE_HEIGHT * scaleY + inner
    damagePoints[1], damagePoints[2] = halfWidth, outer
    damagePoints[3], damagePoints[4] = -halfWidth, outer
    damagePoints[5], damagePoints[6] = -halfWidth, inner
    damagePoints[7], damagePoints[8] = halfWidth, inner
    local viewYaw = AngleNormalize360(ply:EyeAngles().y)
    surface_SetMaterial(hitMaterial)
    for i = 1, DAMAGE_SLOTS do
        local hit = hits[i]
        local elapsed = now - hit.start
        if elapsed > 0 and elapsed < hit.duration then
            surface_SetDrawColor(255, 255, 255, math_min(2 - elapsed * 2 / hit.duration, 1) * 255)
            DrawRotatedQuad(centerX, centerY, damagePoints, viewYaw - hit.yaw)
        end
    end
end

local grenades = {}
local motion = {}

hook.Add("HUDPaint", "IW4_Indicators", function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden() then return end
    local ply = LocalPlayer()
    if not IW4.Enabled() or IW4.PresentationBlocked() or not IsValid(ply) or not ply:Alive() or Hidden(ply) then ClearHits() return end
    if hook.Run("HUDShouldDraw", "GW4XDamageDirection") == false then return end
    UpdatePlacement()
    DrawDamageDirection(ply, IW4.Now())
end)
