local IW4 = IW4

local bit_band = bit.band
local math_floor = math.floor
local math_max = math.max
local math_min = math.min

local PMF = IW4.PMF
local BUTTON = IW4.BUTTON
local DVAR = IW4.DVAR
local Weapons = IW4.Weapons
local Shellshock = IW4.Shellshock
local HasFlag = IW4.HasFlag
local SetFlag = IW4.SetFlag

local Sprint = {}
IW4.Sprint = Sprint

local MAX_SPRINT_MS = 0x3FFF
local END_FLAGS = bit.bor(PMF.LADDER, PMF.SIGHT_AIMING)
local START_FLAGS = bit.bor(PMF.MANTLE, PMF.LADDER, PMF.SIGHT_AIMING)
local END_BUTTONS = 0xCF35
local START_BUTTONS = 0xCC35

function IW4.HasPerk(ply, perk)
    return ply:GetNW2Bool("IW4Perk_" .. perk, false)
end

function IW4.InLastStand(ply)
    return ply:GetNW2Bool("IW4LastStand", false)
end

local function Unlimited(ply)
    return IW4.Setting("iw4_sprint_unlimited") or IW4.HasPerk(ply, "specialty_marathon")
end

function Sprint.MaxTime(ply, wep)
    local ms = Weapons.SprintDurationScale(wep) * (DVAR.player_sprintTime * 1000)
    if IW4.HasPerk(ply, "specialty_longersprint") then
        ms = DVAR.perk_sprintMultiplier * ms
    end
    return math_min(math_floor(ms), MAX_SPRINT_MS)
end

function Sprint.TimeLeft(ply, ps, wep, now)
    local maxTime = Sprint.MaxTime(ply, wep)
    if Unlimited(ply) then return maxTime end
    local left = maxTime
    local start = ps.sprintStart
    if start ~= 0 then
        if start <= ps.sprintEnd then
            local refill = ps.sprintMaxLen - 2 * ps.sprintEnd
            if HasFlag(ps.flags, PMF.SPRINT_DELAY) then
                refill = refill - math_floor(DVAR.player_sprintRechargePause * 1000)
            end
            left = now + start + refill
        else
            left = start + ps.sprintMaxLen - now
        end
    end
    return math_min(math_max(left, 0), maxTime)
end

local function EndingConditions(ps, input, wep, ply, now)
    if bit_band(ps.flags, END_FLAGS) ~= 0 or Shellshock.Active(ply, now) then return true end
    if input.forwardmove <= DVAR.player_sprintForwardMinimum then return true end
    if bit_band(input.buttons, END_BUTTONS) ~= 0 then return true end
    if ply.m_MWCLeaning then return true end
    return Weapons.IsMeleeOrOffhand(ply, wep)
end

local function StartBlocked(ps, input, wep, ply, now)
    if bit_band(ps.flags, START_FLAGS) ~= 0 or Shellshock.Active(ply, now) then return true end
    if input.forwardmove <= DVAR.player_sprintForwardMinimum then return true end
    if bit_band(input.buttons, START_BUTTONS) ~= 0 then return true end
    if ply.m_MWCLeaning then return true end
    if HasFlag(ps.flags, PMF.JUMPING) and ps.pmTime == 0 then return false end
    return Weapons.IsMeleeOrOffhand(ply, wep)
end

local function EndSprint(ps, input, now)
    if not HasFlag(ps.flags, PMF.SPRINTING) then return end
    ps.flags = SetFlag(ps.flags, PMF.SPRINT_DELAY, false)
    ps.sprintEnd = now
    ps.flags = SetFlag(ps.flags, PMF.SPRINTING, false)
    if bit_band(input.buttons, BUTTON.SPRINT) ~= 0 then
        ps.flags = SetFlag(ps.flags, PMF.SPRINT_BUTTON_UP, true)
    end
end

Sprint.End = EndSprint

local function ThirdPersonAim(ply, ps, input, wep, sprintHeld)
    local ads = Weapons.AimFraction(wep)
    if ads <= 0 or not (CoDHUD_RoundActive or CoDHUD_RoundActiveCL) or not GW4X.Rules or GW4X.Rules.Value("thirdperson") ~= 1 then return false end
    if ads >= 1 and sprintHeld and bit_band(input.oldButtons, BUTTON.SPRINT) == 0 and not Weapons.HasScopeOverlay(wep) then
        ps.thirdPersonSwap = not ps.thirdPersonSwap
    end
    return true
end

function Sprint.Update(ply, ps, input, wep, now)
    local sprintHeld = bit_band(input.buttons, BUTTON.SPRINT) ~= 0
    if HasFlag(ps.flags, PMF.SPRINT_BUTTON_UP) and not sprintHeld then
        ps.flags = SetFlag(ps.flags, PMF.SPRINT_BUTTON_UP, false)
    end
    if ThirdPersonAim(ply, ps, input, wep, sprintHeld) and not HasFlag(ps.flags, PMF.SPRINTING) then return end

    if IW4.InLastStand(ply) or Sprint.MaxTime(ply, wep) <= 0 then
        EndSprint(ps, input, now)
        return
    end

    if HasFlag(ps.flags, PMF.SPRINTING) then
        if Unlimited(ply) or now - ps.sprintStart < ps.sprintMaxLen then
            if EndingConditions(ps, input, wep, ply, now) then
                EndSprint(ps, input, now)
            elseif sprintHeld and bit_band(input.oldButtons, BUTTON.SPRINT) == 0 then
                EndSprint(ps, input, now)
                ps.flags = SetFlag(ps.flags, PMF.SPRINT_BUTTON_UP, true)
            end
        else
            EndSprint(ps, input, now)
            ps.flags = SetFlag(ps.flags, PMF.SPRINT_DELAY, true)
        end
        return
    end

    if HasFlag(ps.flags, PMF.SPRINT_DELAY) and DVAR.player_sprintRechargePause * 1000 > now - ps.sprintEnd then return end
    if not sprintHeld or HasFlag(ps.flags, PMF.NO_SPRINT) or HasFlag(ps.flags, PMF.SPRINT_BUTTON_UP) then return end
    if StartBlocked(ps, input, wep, ply, now) or not IW4.Stance.HasStandRoom(ply, ps) then return end

    local left = Sprint.TimeLeft(ply, ps, wep, now)
    if DVAR.player_sprintMinTime * 1000 < left then
        ps.sprintMaxLen = left
        ps.sprintStart = now
        ps.flags = SetFlag(ps.flags, PMF.SPRINTING, true)
    end
end

function Sprint.IsActive(ply)
    return HasFlag(IW4.GetFlags(ply), PMF.SPRINTING)
end

function Sprint.GetStamina(ply)
    if not IsValid(ply) then return 1 end
    local ps = IW4.LoadState(ply, Sprint.scratch or {})
    Sprint.scratch = ps
    local wep = ply:GetActiveWeapon()
    local maxTime = Sprint.MaxTime(ply, wep)
    if maxTime <= 0 then return 0 end
    return Sprint.TimeLeft(ply, ps, wep, IW4.Now()) / maxTime
end
