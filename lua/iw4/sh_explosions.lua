local IW4 = IW4

local Explosions = {}
IW4.Explosions = Explosions

local PROFILES = {
    grenade = {scale = 0.5, duration = 0.75, radius = 800, dirt = true},
    c4 = {scale = 0.4, duration = 0.75, radius = 512, dirt = false},
    car = {scale = 0.3, duration = 2, radius = 500, dirt = false},
    ghosts_grenade = {scale = 0.5, duration = 0.75, radius = 800, dirt = false}
}
local PROFILE_IDS = {"grenade", "c4", "car", "ghosts_grenade"}

local CLASSES = {
    cod_frag = {shake = "grenade", indicator = "frag", radius = 256, exploded = "_exploded"},
    mg_frag_grenade = {shake = "grenade", indicator = "frag", radius = 475},
    npc_grenade_frag = {shake = "grenade", indicator = "frag", radius = 250},
    cod_flash = {indicator = "flash", radius = 0},
    mg_40mm = {shake = "grenade"},
    mwc_40mm = {shake = "grenade"},
    mg_ghosts_gl_grenade = {shake = "grenade"},
    mg_m203_grenade = {shake = "grenade"},
    mg_iw4_missile = {shake = "grenade"},
    mg_iw4_heat_missile = {shake = "grenade"},
    mg_iw4_hs_missile = {shake = "grenade"},
    mg_gpapa25_grenade = {shake = "grenade"},
    grenade_ar2 = {shake = "grenade"},
    rpg_missile = {shake = "grenade"},
    mg_warhead = {shake = "grenade"},
    mg_javelin_warhead = {shake = "grenade"},
    mg_javelin_airstrike_warhead = {shake = "grenade"}
}

Explosions.PROFILES = PROFILES
Explosions.PROFILE_IDS = PROFILE_IDS
Explosions.PROFILE_BITS = 2
Explosions.MENU = {CENTER = 1, LEFT = 2, RIGHT = 4}
Explosions.MENU_BITS = 3

function Explosions.Register(class, info)
    CLASSES[class] = info
end

local gw4xGrenade = {shake = "grenade", exploded = "IW4Exploded"}
local gw4xMine = {shake = "c4", exploded = "IW4Exploded"}
function Explosions.Info(ent)
    local custom = ent.IW4Explosive
    if custom ~= nil then return custom end
    if ent:GetClass() == "gw4x_equipment_projectile" and ent.GetEquipmentKind then
        local kind = ent:GetEquipmentKind()
        if kind == "c4" or kind == "claymore" then return gw4xMine end
        if kind == "frag" or kind == "semtex" then return gw4xGrenade end
    end
    return CLASSES[ent:GetClass()]
end

if CLIENT then return end

local IsValid = IsValid
local ipairs = ipairs
local math_abs = math.abs
local player_Iterator = player.Iterator
local util_TraceLine = util.TraceLine

local MENU = Explosions.MENU
local SHAKE_MARGIN = 128
local DIRT_RANGE = 600
local CENTER_DOT = 0.5
local SIDE_DOT = 0.8659999966621399
local CORNER = 15
local RIOT_SHIELD = "riotshield"

util.AddNetworkString("IW4_Earthquake")
util.AddNetworkString("IW4_Dirt")

local originals = IW4.BlastOriginals or {BlastDamage = util.BlastDamage, BlastDamageInfo = util.BlastDamageInfo}
IW4.BlastOriginals = originals

local cleaning = false
hook.Add("PreCleanupMap", "IW4_Explosions", function() cleaning = true end)
hook.Add("PostCleanupMap", "IW4_Explosions", function() cleaning = false end)

local trace = {mask = MASK_SOLID_BRUSHONLY}
local corners = {{0, 0}, {CORNER, CORNER}, {CORNER, -CORNER}, {-CORNER, CORNER}, {-CORNER, -CORNER}}

local function CanSee(ply, pos)
    local mid = ply:WorldSpaceCenter()
    trace.start = pos
    for _, corner in ipairs(corners) do
        trace.endpos = Vector(mid.x + corner[1], mid.y + corner[2], mid.z)
        if not util_TraceLine(trace).Hit then return true end
    end
    return false
end

Explosions.CanSee = CanSee

local function HoldsRiotShield(ply)
    local wep = ply:GetActiveWeapon()
    return IsValid(wep) and wep:GetClass():find(RIOT_SHIELD, 1, true) ~= nil
end

local function DirtMenus(ply, pos)
    local toBlast = pos - ply:GetPos()
    toBlast:Normalize()
    local yaw = Angle(0, ply:EyeAngles().y, 0)
    local fDot, rDot = toBlast:Dot(yaw:Forward()), toBlast:Dot(yaw:Right())
    local menus = 0
    if fDot > CENTER_DOT and not HoldsRiotShield(ply) then menus = menus + MENU.CENTER end
    if math_abs(fDot) < SIDE_DOT then menus = menus + (rDot > 0 and MENU.RIGHT or MENU.LEFT) end
    return menus
end

local function SendDirt(pos)
    for _, ply in player_Iterator() do
        if ply:Alive() and ply:GetPos():Distance(pos) <= DIRT_RANGE and CanSee(ply, pos) then
            local menus = DirtMenus(ply, pos)
            if menus ~= 0 then
                net.Start("IW4_Dirt")
                net.WriteUInt(menus, Explosions.MENU_BITS)
                net.Send(ply)
            end
        end
    end
end

function Explosions.Explode(pos, profileName)
    local profile = PROFILES[profileName]
    if profile == nil or not IW4.Enabled() then return end
    local recipients = RecipientFilter()
    for _, ply in player_Iterator() do
        if ply:GetPos():Distance(pos) <= profile.radius + SHAKE_MARGIN then recipients:AddPlayer(ply) end
    end
    if recipients:GetCount() > 0 then
        net.Start("IW4_Earthquake")
        net.WriteVector(pos)
        net.WriteUInt(table.KeyFromValue(PROFILE_IDS, profileName) - 1, Explosions.PROFILE_BITS)
        net.Send(recipients)
    end
    if profile.dirt then SendDirt(pos) end
end

local function Exploded(ent, pos)
    if ent.IW4Exploded then return end
    local info = Explosions.Info(ent)
    if info == nil or info.shake == nil then return end
    ent.IW4Exploded = true
    Explosions.Explode(pos, info.shake)
end

local function Projectile(ent)
    return IsValid(ent) and not ent:IsPlayer() and not ent:IsWeapon() and not ent:IsNPC()
end

function util.BlastDamage(inflictor, attacker, pos, radius, damage)
    if Projectile(inflictor) then Exploded(inflictor, pos) end
    return originals.BlastDamage(inflictor, attacker, pos, radius, damage)
end

function util.BlastDamageInfo(dmg, pos, radius)
    local inflictor = dmg:GetInflictor()
    if Projectile(inflictor) then Exploded(inflictor, pos) end
    return originals.BlastDamageInfo(dmg, pos, radius)
end

hook.Add("EntityRemoved", "IW4_Explosions", function(ent)
    if cleaning or ent.IW4Exploded then return end
    local info = Explosions.Info(ent)
    if info == nil or info.shake == nil then return end
    if info.exploded ~= nil and ent[info.exploded] ~= true then return end
    Exploded(ent, ent:GetPos())
end)
