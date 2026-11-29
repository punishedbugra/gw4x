local IW4 = IW4

local CurTime = CurTime
local IsValid = IsValid
local ipairs = ipairs
local isfunction = isfunction
local string_find = string.find
local string_lower = string.lower

local Weapons = {}
IW4.Weapons = Weapons

local MG = "mg"
local TFA_BASE = "tfa"
local ARC9_BASE = "arc9"
local ARCCW_BASE = "arccw"

local IMPACT_TYPES = {
    bullet_small = "bullet_small",
    bullet_large = "bullet_large",
    bullet_ap = "bullet_ap",
    shotgun = "bulletspray_small"
}
local CLASS_IMPACT = {pistol = "bullet_small", spread = "bulletspray_small", rifle = "bullet_large"}
local PISTOL_CATEGORIES = {"pistol", "submachine", "smg"}
local PISTOL_HOLD_TYPES = {pistol = true, revolver = true, duel = true, smg = true}

local function BaseOf(wep)
    if wep.HasFlag ~= nil and wep.GetBreathingSwayAngle ~= nil then return MG end
    if wep.IsTFAWeapon then return TFA_BASE end
    if wep.ARC9 then return ARC9_BASE end
    if wep.ArcCW then return ARCCW_BASE end
end

Weapons.BaseOf = BaseOf

function Weapons.IsAiming(wep)
    if not IsValid(wep) then return false end
    local base = BaseOf(wep)
    if base == MG then
        return wep:HasFlag("Aiming") == true or wep:GetAimDelta() > 0
    elseif base == TFA_BASE then
        return isfunction(wep.GetIronSights) and wep:GetIronSights() == true
    elseif base == ARC9_BASE then
        return isfunction(wep.GetInSights) and wep:GetInSights() == true
    elseif base == ARCCW_BASE then
        return isfunction(wep.GetState) and ArcCW ~= nil and wep:GetState() == ArcCW.STATE_SIGHTS
    end
    return false
end

function Weapons.AimFraction(wep)
    if not IsValid(wep) then return 0 end
    local base = BaseOf(wep)
    if base == MG then
        return wep:GetAimDelta()
    elseif base == TFA_BASE and isfunction(wep.GetIronSightsProgress) then
        return wep:GetIronSightsProgress()
    elseif base == ARC9_BASE and isfunction(wep.GetSightAmount) then
        return wep:GetSightAmount()
    end
    return Weapons.IsAiming(wep) and 1 or 0
end

function Weapons.IsReloading(wep)
    if not IsValid(wep) then return false end
    local base = BaseOf(wep)
    if base == MG then
        return wep:HasFlag("Reloading") == true
    elseif base == TFA_BASE and isfunction(wep.GetStatus) and TFA ~= nil and TFA.Enum ~= nil then
        local status = wep:GetStatus()
        return status == TFA.Enum.STATUS_RELOADING or status == TFA.Enum.STATUS_RELOADING_WAIT
    elseif base == ARC9_BASE and isfunction(wep.GetReloading) then
        return wep:GetReloading() == true
    elseif base == ARCCW_BASE and isfunction(wep.GetReloading) then
        return wep:GetReloading() == true
    end
    return false
end

function Weapons.IsMeleeOrOffhand(ply, wep)
    if IW4.Offhand ~= nil and IW4.Offhand.IsActive(ply) then return true end
    if not IsValid(wep) then return false end
    return BaseOf(wep) == MG and (wep:HasFlag("Meleeing") == true or wep:HasFlag("Offhanding") == true)
end

local STATE = {
    READY = 0,
    RAISING = 1,
    DROPPING = 3,
    FIRING = 6,
    RECHAMBERING = 7,
    RELOADING = 8,
    RELOAD_END = 12,
    MELEE = 13,
    OFFHAND = 16
}
Weapons.STATE = STATE

local MG_TASK_STATES = {
    PrimaryFire = STATE.FIRING,
    Rechamber = STATE.RECHAMBERING,
    Melee = STATE.MELEE,
    QuickKnife = STATE.MELEE,
    Offhand = STATE.OFFHAND,
    Deploy = STATE.RAISING,
    Holster = STATE.DROPPING,
    Reload = STATE.RELOADING,
    ReloadEnd = STATE.RELOAD_END
}

local function TaskState(name)
    return name ~= nil and MG_TASK_STATES[name] or STATE.READY
end

function Weapons.State(ply, wep)
    if IW4.Offhand ~= nil and IW4.Offhand.IsActive(ply) then return STATE.OFFHAND, STATE.READY end
    if not IsValid(wep) then return STATE.READY, STATE.READY end
    if BaseOf(wep) == MG then
        local task = wep.Tasks ~= nil and wep.Tasks[wep:GetCurrentTask()] or nil
        local left = isfunction(wep.GetLeftHandTask) and wep:GetLeftHandTask() or nil
        return TaskState(task ~= nil and task.Name or nil), TaskState(left)
    end
    if Weapons.IsReloading(wep) then return STATE.RELOADING, STATE.READY end
    if CurTime() < wep:GetNextPrimaryFire() then return STATE.FIRING, STATE.READY end
    return STATE.READY, STATE.READY
end

function Weapons.SprintDurationScale(wep)
    if not IsValid(wep) then return 1 end
    return wep.SprintDurationScale or 1
end

function Weapons.MoveSpeedScale(wep)
    if not IsValid(wep) then return 1 end
    local base = BaseOf(wep)
    if base == MG then
        return wep.MoveSpeedMultiplier or 1
    elseif base == TFA_BASE then
        return wep.RegularMoveSpeedMultiplier or 1
    elseif base == ARCCW_BASE then
        return wep.SpeedMult or 1
    elseif base == ARC9_BASE and isfunction(wep.GetProcessedValue) then
        return wep:GetProcessedValue("SpeedMult", true) or 1
    end
    return 1
end

function Weapons.AdsMoveSpeedScale(wep)
    if not IsValid(wep) then return 0 end
    local base = BaseOf(wep)
    if base == MG then
        if isfunction(wep.GetAdsMoveSpeedMultiplier) then
            return wep:GetAdsMoveSpeedMultiplier()
        end
        return wep.AdsMoveSpeedMultiplier or 0
    elseif base == TFA_BASE then
        return (wep.AimingDownSightsSpeedMultiplier or 0.4) / 0.4
    elseif base == ARCCW_BASE then
        return (wep.SightedSpeedMult or 0.4) / 0.4
    elseif base == ARC9_BASE and isfunction(wep.GetProcessedValue) then
        return (wep:GetProcessedValue("SpeedMultSights", true) or 0.4) / 0.4
    end
    return 0
end

function Weapons.LeanFraction(ply)
    local wep = ply:GetActiveWeapon()
    if not IsValid(wep) or not isfunction(wep.GetLeanFraction) then return 0 end
    return wep:GetLeanFraction()
end

function Weapons.AdsFov(wep, fov)
    if not IsValid(wep) or BaseOf(wep) ~= MG or wep.Zoom == nil then return fov end
    return wep.Zoom.GhostsADSFOV or fov * (wep.Zoom.FovMultiplier or 1)
end

function Weapons.HasScopeOverlay(wep)
    if not IsValid(wep) then return false end
    local base = BaseOf(wep)
    if base == MG then
        local sight = isfunction(wep.GetSight) and wep:GetSight() or nil
        return sight ~= nil and sight.Optic ~= nil and Weapons.AimFraction(wep) > 0
    elseif base == TFA_BASE then
        return wep.Scoped == true and Weapons.AimFraction(wep) > 0
    end
    return false
end

function Weapons.ExitAim(wep)
    if not IsValid(wep) then return end
    local base = BaseOf(wep)
    if base == MG then
        wep:RemoveFlag("Aiming")
    elseif base == TFA_BASE and isfunction(wep.SetIronSightsRaw) then
        wep:SetIronSightsRaw(false)
    elseif base == ARC9_BASE and isfunction(wep.SetInSights) then
        wep:SetInSights(false)
    elseif base == ARCCW_BASE and isfunction(wep.ExitSights) then
        wep:ExitSights()
    end
end

function Weapons.IsLunging(wep)
    return IsValid(wep) and isfunction(wep.IsQuickKnifeLunging) and wep:IsQuickKnifeLunging()
end

function Weapons.PutAway(wep)
    if IsValid(wep) and BaseOf(wep) == MG then wep:Holster(NULL) end
end

function Weapons.TakeOut(wep)
    if IsValid(wep) and BaseOf(wep) == MG then wep:Deploy() end
end

function Weapons.BlocksProne(wep)
    return IsValid(wep) and (wep.IW4ProneBlocked == true or wep.BlocksProne == true)
end

local function WeaponClass(wep)
    local category = string_lower(wep.SubCategory or "")
    if string_find(category, "shotgun", 1, true) then return "spread" end
    for _, word in ipairs(PISTOL_CATEGORIES) do
        if string_find(category, word, 1, true) then return "pistol" end
    end
    local holdType = wep:GetHoldType()
    if holdType == "shotgun" then return "spread" end
    if PISTOL_HOLD_TYPES[holdType] then return "pistol" end
    return "rifle"
end

function Weapons.BulletImpact(wep)
    if not IsValid(wep) or not wep:IsWeapon() then return CLASS_IMPACT.rifle, true end
    local class = WeaponClass(wep)
    local rifleBullet = wep.RifleBullet
    if rifleBullet == nil then rifleBullet = class == "rifle" end
    return IMPACT_TYPES[wep.ImpactType] or CLASS_IMPACT[class], rifleBullet
end
