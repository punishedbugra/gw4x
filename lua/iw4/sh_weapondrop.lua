local IW4 = IW4

local CurTime = CurTime
local IsValid = IsValid
local ents_FindInSphere = ents.FindInSphere
local ipairs = ipairs
local util_TraceLine = util.TraceLine

local USE_RADIUS = 128
local VIEW_SCORE = 256
local NOT_GRABBABLE_SCORE = 10000
local ACTIVATE_DELAY = 1
local PRIMARY_LIMIT = 2

local NEVER_DROP = {
    weapon_physgun = true,
    weapon_physcannon = true,
    gmod_tool = true,
    gmod_camera = true,
    weapon_fists = true,
    weapon_medkit = true,
    weapon_bugbait = true
}

local WeaponDrop = {}
IW4.WeaponDrop = WeaponDrop

WeaponDrop.ACTIVATE_DELAY = ACTIVATE_DELAY

local visibility = {output = {}}

function WeaponDrop.MayDrop(wep)
    return IsValid(wep) and wep:IsWeapon() and not wep.GW4XFinalStandTemporary
        and not NEVER_DROP[wep:GetClass()] and wep:GetPrimaryAmmoType() >= 0
end

function WeaponDrop.IsDropped(ent)
    return IsValid(ent) and ent:IsWeapon() and not IsValid(ent:GetOwner()) and ent:GetNW2Bool("IW4Dropped", false)
end

function WeaponDrop.IsActive(ent)
    return CurTime() >= ent:GetNW2Float("IW4DropActive", 0)
end

function WeaponDrop.PrimaryCount(ply)
    local count = 0
    for _, wep in ipairs(ply:GetWeapons()) do
        if WeaponDrop.MayDrop(wep) then count = count + 1 end
    end
    return count
end

function WeaponDrop.InventoryFull(ply)
    return WeaponDrop.PrimaryCount(ply) >= PRIMARY_LIMIT
end

function WeaponDrop.CanUse(ply, ent)
    return WeaponDrop.IsActive(ent) and not ply:HasWeapon(ent:GetClass())
end

local function Visible(ply, eye, ent)
    visibility.start = eye
    visibility.endpos = ent:WorldSpaceCenter()
    visibility.filter = {ply, ent}
    visibility.mask = MASK_SOLID
    return not util_TraceLine(visibility).Hit
end

function WeaponDrop.UseTarget(ply)
    local eye = ply:EyePos()
    local forward = ply:GetAimVector()
    local best, bestScore
    for _, ent in ipairs(ents_FindInSphere(eye, USE_RADIUS)) do
        if WeaponDrop.IsDropped(ent) then
            local delta = ent:GetPos() - eye
            local distance = delta:Length()
            if distance <= USE_RADIUS and distance > 0 and Visible(ply, eye, ent) then
                local dot = delta:Dot(forward) / distance
                local score = (1 - (dot + 1) * 0.5) * VIEW_SCORE + distance
                if not WeaponDrop.CanUse(ply, ent) then score = score + NOT_GRABBABLE_SCORE end
                if bestScore == nil or score < bestScore then
                    best, bestScore = ent, score
                end
            end
        end
    end
    if best ~= nil and WeaponDrop.CanUse(ply, best) then return best, bestScore end
end

local UseList = {}
IW4.UseList = UseList

function UseList.Best(ply)
    if ply:GetNW2Bool("IW4UseDisabled", false) then return nil end
    local best
    if IW4.Enabled() and IW4.Setting("iw4_weapon_pickup") then
        local weapon, score = WeaponDrop.UseTarget(ply)
        if weapon ~= nil then best = {Entity = weapon, Score = score, Weapon = true, Hint = {Kind = "item"}} end
    end
    local candidates = {}
    hook.Run("IW4_UseCandidates", ply, candidates)
    for _, candidate in ipairs(candidates) do
        if best == nil or candidate.Score < best.Score then best = candidate end
    end
    return best
end
