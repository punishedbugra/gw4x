local IW4 = IW4

local PMF = IW4.PMF
local HasFlag = IW4.HasFlag

local PLAYER = FindMetaTable("Player")

local function IsProne(ply)
    return IsValid(ply) and IW4.ShouldSimulate(ply) and HasFlag(IW4.GetFlags(ply), PMF.PRONE)
end

local function IsCrouched(ply)
    return IsValid(ply) and IW4.ShouldSimulate(ply) and HasFlag(IW4.GetFlags(ply), PMF.DUCKED)
end

local function IsSprinting(ply)
    return IsValid(ply) and IW4.ShouldSimulate(ply) and IW4.Sprint.IsActive(ply)
end

local function IsMantling(ply)
    return IsValid(ply) and HasFlag(IW4.GetFlags(ply), PMF.MANTLE)
end

IW4.IsProne = IsProne
IW4.IsCrouched = IsCrouched
IW4.IsSprinting = IsSprinting
IW4.IsMantling = IsMantling

IW4Sprint = {
    IsActive = IsSprinting,
    GetStamina = IW4.Sprint.GetStamina
}

local VIEW = IW4.VIEW_HEIGHT
local INT = IW4.STATE_INT

local function LerpLeg(ply)
    if ply:GetDTInt(INT.vhLerpTime) == 0 then return nil end
    return ply:GetDTInt(INT.vhLerpTarget), HasFlag(IW4.GetFlags(ply), PMF.VIEW_LERP_DOWN)
end

IW4Prone = {
    STATE_NONE = 0,
    STATE_PRONE = 1,
    IsProne = IsProne,
    GetState = function(ply) return IsProne(ply) and 1 or 0 end,
    IsDuckToggled = IsCrouched,
    HasCrawlInput = function(ply)
        return IsValid(ply) and IW4.ShouldSimulate(ply) and IW4.Pmove.HasCrawlInput(ply)
    end,
    GetSpeed = function(ply) return ply:GetNW2Float("IW4Speed", IW4.DVAR.g_speed) * 0.15 end,
    GetEnterTransitionDuration = function() return 0.4 end,
    GetExitTransitionDuration = function() return 0.4 end,
    IsEnteringTransition = function(ply)
        local leg = LerpLeg(ply)
        return leg == VIEW.PRONE
    end,
    IsExitingTransition = function(ply)
        local leg, down = LerpLeg(ply)
        return leg == VIEW.CROUCH and not down and ply:GetDTFloat(IW4.STATE_FLOAT.vhCurrent) < VIEW.CROUCH
    end
}

IW4Mantle = {
    IsMantling = IsMantling,
    IsAvailable = function(ply)
        if not IsValid(ply) or not IW4.ShouldSimulate(ply) then return false end
        local flags = IW4.GetFlags(ply)
        return HasFlag(flags, PMF.MANTLE_HINT) and not HasFlag(flags, PMF.MANTLE)
    end,
    GetState = function(ply) return IW4.Mantle.GetState(ply) end
}

IW4Jump = {
    IsAirborne = function(ply) return not ply:OnGround() end,
    GetPower = function() return 1 end,
    GetLandTime = function(ply) return ply:GetDTInt(INT.landTime) * 0.001 end,
    GetLandingFraction = function(ply)
        local since = IW4.Now() - ply:GetDTInt(INT.landTime)
        if since < 0 or since >= 350 then return 0 end
        return 1 - since / 350
    end
}

IW4Movement = {
    RefreshPlayerMovementSpeeds = function(ply) IW4.Pmove.ApplySpeeds(ply) end
}

function PLAYER:IW4IsProne()
    return IsProne(self)
end

function PLAYER:IW4IsSprintActive()
    return IsSprinting(self)
end

function PLAYER:IW4IsMantling()
    return IsMantling(self)
end
