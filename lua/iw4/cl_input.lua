local IW4 = IW4

local RealTime = RealTime
local bit_bor = bit.bor
local math_floor = math.floor

local Stance = IW4.Stance
local BUTTON = IW4.BUTTON
local INT = IW4.STATE_INT
local IN_PRONE = IW4.IN_PRONE
local IN_SPRINT_KEY = IW4.IN_SPRINT_KEY

local STAND, CROUCH, PRONE = Stance.STAND, Stance.CROUCH, Stance.PRONE
local STANCE_HOLD_TIME = 0.3

local Input = {}
IW4.Input = Input

local stance = STAND
local stanceHeld = false
local stanceBefore = STAND
local stanceHeldAt = 0
local duckWasDown = false
local jumpWasDown = false
local jumpSwallowed = false
local holdProne = false
local holdCrouch = false
local lastEventSeq

function Input.GetStance()
    if holdProne then return PRONE end
    if holdCrouch then return CROUCH end
    return stance
end

function Input.StanceButtons()
    if holdProne then return bit_bor(BUTTON.PRONE, BUTTON.DOWN) end
    if holdCrouch then return bit_bor(BUTTON.CROUCH, BUTTON.DOWN) end
    if stance == PRONE then return BUTTON.PRONE end
    if stance == CROUCH then return BUTTON.CROUCH end
    return 0
end

local function SetStance(value)
    if holdProne or holdCrouch then return end
    stance = value
end

local function CanChangeStance()
    return not GW4X.Rules.CountdownLocked()
end

concommand.Add("iw4_togglecrouch", function() if CanChangeStance() then SetStance(stance ~= CROUCH and CROUCH or STAND) end end)
concommand.Add("iw4_toggleprone", function() if CanChangeStance() then SetStance(stance ~= PRONE and PRONE or STAND) end end)
concommand.Add("iw4_gocrouch", function() if CanChangeStance() then SetStance(CROUCH) end end)
concommand.Add("iw4_goprone", function() if CanChangeStance() then SetStance(PRONE) end end)
concommand.Add("+iw4_prone", function() holdProne = CanChangeStance() end)
concommand.Add("-iw4_prone", function() holdProne = false end)
concommand.Add("+iw4_movedown", function() holdCrouch = CanChangeStance() end)
concommand.Add("-iw4_movedown", function() holdCrouch = false end)

local sprintKeyCode
local sprintKeyCheckedAt = -1

function Input.SprintKeyDown()
    local now = RealTime()
    if now - sprintKeyCheckedAt > 1 then
        sprintKeyCheckedAt = now
        local binding = input.LookupBinding("+speed")
        sprintKeyCode = binding and input.GetKeyCode(binding) or nil
    end
    if sprintKeyCode == nil or vgui.CursorVisible() then return false end
    return input.IsButtonDown(sprintKeyCode)
end

local function Reset()
    stance = STAND
    stanceHeld = false
    jumpSwallowed = false
end

local function ReadStanceEvents(ply)
    local event = ply:GetDTInt(INT.stanceEvent)
    local seq = math_floor(event / 64)
    if lastEventSeq == nil then
        lastEventSeq = seq
        return
    end
    if seq == lastEventSeq then return end
    lastEventSeq = seq
    local forced = math_floor(event / 16) % 4
    SetStance(forced)
    hook.Run("IW4_StanceEvent", forced, event % 16)
end

local function UpdateStanceKey(cmd, now)
    local duckDown = cmd:KeyDown(IN_DUCK)
    if duckDown and not duckWasDown then
        stanceBefore = stance
        stanceHeld = true
        stanceHeldAt = now
        SetStance(CROUCH)
    elseif not duckDown and duckWasDown then
        if stanceHeld and stanceBefore == CROUCH then SetStance(STAND) end
        stanceHeld = false
    end
    if stanceHeld and now - stanceHeldAt >= STANCE_HOLD_TIME then
        SetStance(stanceBefore ~= PRONE and PRONE or STAND)
        stanceHeld = false
    end
    duckWasDown = duckDown
end

local function UpdateJumpKey(cmd)
    local jumpDown = cmd:KeyDown(IN_JUMP)
    if jumpDown and not jumpWasDown and Input.GetStance() ~= STAND then
        SetStance(STAND)
        jumpSwallowed = true
    end
    if not jumpDown then jumpSwallowed = false end
    if jumpSwallowed then cmd:RemoveKey(IN_JUMP) end
    jumpWasDown = jumpDown
end

hook.Add("CreateMove", "IW4_Input", function(cmd)
    local ply = LocalPlayer()
    if not IsValid(ply) or not IW4.ShouldSimulate(ply) or not CanChangeStance() then
        Reset()
        return
    end

    if GW4X.Controls and GW4X.Controls.ApplyMove and GW4X.Controls.ApplyMove(cmd) then return end
    ReadStanceEvents(ply)
    UpdateStanceKey(cmd, RealTime())
    UpdateJumpKey(cmd)

    cmd:RemoveKey(IN_SPRINT_KEY)
    if cmd:KeyDown(IN_SPEED) or Input.SprintKeyDown() then
        cmd:SetButtons(bit_bor(cmd:GetButtons(), IN_SPRINT_KEY))
    end

    cmd:RemoveKey(IN_DUCK)
    cmd:RemoveKey(IN_PRONE)
    local want = Input.GetStance()
    if want == CROUCH then
        cmd:SetButtons(bit_bor(cmd:GetButtons(), IN_DUCK))
    elseif want == PRONE then
        cmd:SetButtons(bit_bor(cmd:GetButtons(), IN_PRONE))
    end
end)
