local IW4 = IW4

local Angle = Angle
local CurTime = CurTime
local FrameNumber = FrameNumber
local FrameTime = FrameTime
local IsValid = IsValid
local Matrix = Matrix
local ClientsideModel = ClientsideModel
local Vector = Vector
local bit_band = bit.band
local math_abs = math.abs
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local ipairs = ipairs
local pairs = pairs
local table_remove = table.remove
local table_sort = table.sort

local Anim = IW4.Anim
local FLOAT = IW4.STATE_FLOAT
local FLAG = Anim.FLAG
local INDEX = Anim.INDEX

local LEGS_SLOTS = {GESTURE_SLOT_GRENADE, GESTURE_SLOT_JUMP}
local TORSO_SLOTS = {GESTURE_SLOT_SWIM, GESTURE_SLOT_FLINCH}
local STANCE_BLEND = 400
local NULL_BLEND = 200
local BLEND_INTO_MOVING = 120
local BLEND_OUT_OF_MOVING = 250
local BLEND_DEFAULT = 170
local PHASE_PAD = 200
local PHASE_FALLBACK = 1000
local PHASE_PER_CLIENT = 0.36
local LEGS_UNDER_TORSO = 0.01
local RATE_LOW = 0.1
local RATE_STOP = 0.01
local RATE_HIGH = 2
local RATE_LADDER_HIGH = 4
local RATE_SLOW_HIGH = 3
local RATE_FAST_SPEED = 150
local RATE_SLOW_SPEED = 20
local RATE_SPAN = 130
local PRONE_MASK = 0x308
local CROUCH_MASK_LO = 0xC4
local CROUCH_MASK_HI = 0x300
local LAYER_CYCLE_END = 0.999
local LENGTH_MIN = 0.001

local states = setmetatable({}, {__mode = "k"})

local function NewLerp()
    return {anim = 0, info = nil, current = nil, entries = {}, rate = 1, rateTime = 0, ratePos = Vector()}
end

local function NewState()
    return {
        legs = NewLerp(),
        torso = NewLerp(),
        torsoNode = {weight = 0, goal = 0, speed = 0},
        legsNode = {weight = 1, goal = 1, speed = 0},
        stanceWindow = 0,
        slots = {},
        frame = -1,
        time = 0,
        active = false
    }
end

local function Looping(info)
    return bit_band(info.flags, FLAG.LOOP) ~= 0
end

local function IsProne(info)
    return info ~= nil and bit_band(info.movetypes[1], PRONE_MASK) ~= 0
end

local function IsCrouch(info)
    return info ~= nil and (bit_band(info.movetypes[1], CROUCH_MASK_LO) ~= 0 or bit_band(info.movetypes[2], CROUCH_MASK_HI) ~= 0)
end

local function SetGoal(node, goal, blend)
    node.goal = goal
    if blend <= 0 then
        node.weight = goal
        node.speed = 0
        return
    end
    node.speed = math_abs(goal - node.weight) / (blend * 0.001)
end

local function StepWeight(node, dt)
    local weight, goal = node.weight, node.goal
    if weight == goal then return end
    local step = node.speed * dt
    if weight < goal then
        node.weight = math_min(weight + step, goal)
    else
        node.weight = math_max(weight - step, goal)
    end
end

local function FindEntry(lf, index)
    local entries = lf.entries
    for i = 1, #entries do
        if entries[i].index == index then return entries[i] end
    end
end

local function BlendTime(state, newInfo, oldInfo, isLegs, now)
    local blend = newInfo ~= nil and newInfo.blendTime or NULL_BLEND
    if isLegs and newInfo ~= nil and (IsProne(oldInfo) ~= IsProne(newInfo) or IsCrouch(oldInfo) ~= IsCrouch(newInfo)) then
        state.stanceWindow = now + STANCE_BLEND
    end
    if oldInfo == nil and isLegs then return 0 end
    local computed = -1
    if newInfo == nil or blend <= 0 then
        if newInfo ~= nil and newInfo.moveSpeed ~= 0 then
            computed = BLEND_INTO_MOVING
        elseif oldInfo ~= nil and oldInfo.moveSpeed ~= 0 then
            computed = BLEND_OUT_OF_MOVING
        else
            computed = BLEND_DEFAULT
        end
    end
    local window = state.stanceWindow - now
    if window > computed then computed = window end
    if blend < computed then blend = computed end
    return blend
end

local function StartTime(lf, newInfo, oldInfo, ply, now)
    if newInfo == nil or newInfo.moveSpeed == 0 or not Looping(newInfo) then return 0 end
    if oldInfo ~= nil and oldInfo.moveSpeed ~= 0 and Looping(oldInfo) then
        local old = lf.current
        if old ~= nil then return old.time end
    end
    local period = oldInfo ~= nil and (oldInfo.length * 1000 + PHASE_PAD) or PHASE_FALLBACK
    local phase = (now % period) / period + (ply:EntIndex() - 1) * PHASE_PER_CLIENT
    return phase - math_floor(phase)
end

local function SetNewAnimation(ply, state, lf, newAnim, isLegs, now)
    local oldInfo = lf.info
    local newIndex = bit_band(newAnim, INDEX)
    local newInfo = newIndex ~= 0 and Anim.Info(newIndex) or nil
    local blend = BlendTime(state, newInfo, oldInfo, isLegs, now)
    local startTime = StartTime(lf, newInfo, oldInfo, ply, now)
    lf.anim = newAnim
    lf.info = newInfo
    local entries = lf.entries
    for i = 1, #entries do
        SetGoal(entries[i], 0, blend)
    end
    lf.current = nil
    if newInfo ~= nil then
        local entry = FindEntry(lf, newIndex)
        if entry == nil then
            entry = {index = newIndex, info = newInfo, weight = 0, goal = 0, speed = 0, time = 0, rate = 1}
            entries[#entries + 1] = entry
        elseif not isLegs then
            entry.time = 0
        end
        if newInfo.moveSpeed ~= 0 and entry.weight == 0 then entry.time = startTime end
        entry.rate = 1
        SetGoal(entry, 1, blend)
        lf.current = entry
    end
    if isLegs then return end
    if newInfo ~= nil then
        SetGoal(state.torsoNode, 1, blend)
        SetGoal(state.legsNode, LEGS_UNDER_TORSO, blend)
    else
        SetGoal(state.torsoNode, 0, blend)
        SetGoal(state.legsNode, 1, blend)
    end
end

local function ClampRate(rate, info)
    if rate < RATE_LOW then
        if rate < RATE_STOP and bit_band(info.flags, FLAG.LADDER_RATE) ~= 0 then return 0 end
        return RATE_LOW
    end
    if rate <= RATE_HIGH then return rate end
    if bit_band(info.flags, FLAG.LADDER_RATE) ~= 0 then return math_min(rate, RATE_LADDER_HIGH) end
    local speed = info.moveSpeed
    if speed > RATE_FAST_SPEED then return RATE_HIGH end
    if speed >= RATE_SLOW_SPEED then return math_min(rate, RATE_SLOW_HIGH - (speed - RATE_SLOW_SPEED) / RATE_SPAN) end
    return math_min(rate, RATE_SLOW_HIGH)
end

local function UpdateRate(lf, pos, now)
    local info = lf.info
    local ratePos = lf.ratePos
    if info == nil or ratePos == nil then return end
    if info.moveSpeed == 0 or lf.rateTime == 0 or bit_band(info.flags, FLAG.NO_RATE) ~= 0 or Anim.IsTurn(info) then
        lf.rate = 1
        lf.rateTime = now
        ratePos:Set(pos)
    elseif now ~= lf.rateTime then
        local distance
        if bit_band(info.flags, FLAG.LADDER_RATE) ~= 0 then
            distance = math_abs(pos.z - ratePos.z)
        else
            distance = pos:Distance(ratePos)
        end
        local speed = distance / ((now - lf.rateTime) * 0.001)
        lf.rate = ClampRate(speed / info.moveSpeed, info)
        lf.rateTime = now
        ratePos:Set(pos)
    end
    if lf.current ~= nil then lf.current.rate = lf.rate end
end

local function Advance(entry, dt)
    local length = entry.info.length
    if length <= 0 then
        entry.time = 1
        return
    end
    local time = entry.time + dt * entry.rate / length
    if Looping(entry.info) then
        time = time - math_floor(time)
    elseif time > 1 then
        time = 1
    end
    entry.time = time
end

local function UpdateLerp(ply, state, lf, anim, isLegs, now, dt, pos)
    if anim ~= lf.anim then SetNewAnimation(ply, state, lf, anim, isLegs, now) end
    UpdateRate(lf, pos, now)
    local entries = lf.entries
    for i = #entries, 1, -1 do
        local entry = entries[i]
        StepWeight(entry, dt)
        Advance(entry, dt)
        if entry.weight <= 0 and entry.goal <= 0 then
            table_remove(entries, i)
            if lf.current == entry then lf.current = nil end
        end
    end
end

local function ResetSlots(ply, state)
    local slots = state.slots
    for slot in pairs(slots) do
        ply:AnimResetGestureSlot(slot)
        slots[slot] = nil
    end
end

local function SetLayer(ply, state, slot, entry, weight)
    local seq = Anim.Sequence(ply, entry.index)
    if seq < 0 or weight <= 0 then
        if state.slots[slot] then
            ply:AnimResetGestureSlot(slot)
            state.slots[slot] = nil
        end
        return
    end
    local cycle = entry.time
    local info = entry.info
    local engineStep = FrameTime() / math_max(info.length, LENGTH_MIN)
    if Looping(info) then
        cycle = cycle - engineStep
        cycle = cycle - math_floor(cycle)
    else
        cycle = math_max(math_min(cycle, LAYER_CYCLE_END) - engineStep, 0)
    end
    ply:AddVCDSequenceToGestureSlot(slot, seq, cycle, false)
    ply:AnimSetGestureWeight(slot, weight)
    state.slots[slot] = true
end

local function ClearLayer(ply, state, slot)
    if not state.slots[slot] then return end
    ply:AnimResetGestureSlot(slot)
    state.slots[slot] = nil
end

local layered = {}

local function SortByWeight(a, b)
    return a.weight > b.weight
end

local function Layers(lf, exclude, count)
    for i = #layered, 1, -1 do layered[i] = nil end
    local entries = lf.entries
    for i = 1, #entries do
        local entry = entries[i]
        if entry ~= exclude and entry.weight > 0 then layered[#layered + 1] = entry end
    end
    table_sort(layered, SortByWeight)
    for i = #layered, count + 1, -1 do layered[i] = nil end
    return layered
end

local function ApplyLegs(ply, state)
    local lf = state.legs
    local current = lf.current
    if current == nil then
        for _, slot in ipairs(LEGS_SLOTS) do ClearLayer(ply, state, slot) end
        return
    end
    ply:SetCycle(current.time)
    local layers = Layers(lf, current, #LEGS_SLOTS)
    local running = current.weight
    for i, slot in ipairs(LEGS_SLOTS) do
        local entry = layers[i]
        if entry == nil then
            ClearLayer(ply, state, slot)
        else
            running = running + entry.weight
            SetLayer(ply, state, slot, entry, running > 0 and entry.weight / running or 0)
        end
    end
end

local function ApplyTorso(ply, state)
    local torsoWeight, legsWeight = state.torsoNode.weight, state.legsNode.weight
    local share = torsoWeight + legsWeight > 0 and torsoWeight / (torsoWeight + legsWeight) or 0
    local layers = Layers(state.torso, nil, #TORSO_SLOTS)
    local total = 0
    for i = 1, #layers do total = total + layers[i].weight end
    if share <= 0 or total <= 0 then
        for _, slot in ipairs(TORSO_SLOTS) do ClearLayer(ply, state, slot) end
        return
    end
    local running = 1 - share
    for i, slot in ipairs(TORSO_SLOTS) do
        local entry = layers[i]
        if entry == nil then
            ClearLayer(ply, state, slot)
        else
            local weight = share * entry.weight / total
            running = running + weight
            SetLayer(ply, state, slot, entry, weight / running)
        end
    end
end


local function Update(ply)
    local frame = FrameNumber()
    local state = states[ply]
    if state == nil then
        state = NewState()
        states[ply] = state
    end
    if state.frame == frame then return end
    state.frame = frame
    local now = CurTime() * 1000
    local dt = state.active and math_max((now - state.time) * 0.001, 0) or 0
    if dt > 0.25 then dt = 0.25 end
    state.time = now
    state.active = true

    local legsAnim, torsoAnim = Anim.GetLegs(ply)
    local pos = ply:GetPos()
    UpdateLerp(ply, state, state.legs, legsAnim, true, now, dt, pos)
    UpdateLerp(ply, state, state.torso, torsoAnim, false, now, dt, pos)
    StepWeight(state.torsoNode, dt)
    StepWeight(state.legsNode, dt)

    local torsoInfo = state.torso.info
    local firing = torsoInfo ~= nil and bit_band(torsoInfo.flags, FLAG.FIRE) ~= 0
    Anim.UpdatePose(ply, Anim.Pose(ply), dt * 1000, state.legs.info, firing)
    Anim.Rig(ply)

    ply:SetPlaybackRate(0)
    ApplyLegs(ply, state)
    ApplyTorso(ply, state)
end

local function Deactivate(ply)
    local state = states[ply]
    if state == nil or not state.active then return end
    ResetSlots(ply, state)
    states[ply] = nil
    Anim.ResetPose(ply)
    ply:SetPlaybackRate(1)
end

function Anim.ClientUpdate(ply)
    if not Anim.Drives(ply) then
        Deactivate(ply)
        return false
    end
    Update(ply)
    return true
end

hook.Add("Think", "IW4Anim_Release", function()
    for ply in pairs(states) do
        if IsValid(ply) and not Anim.Drives(ply) then Deactivate(ply) end
    end
end)

local scratchMatrix = Matrix()

local function BaseTranslation(ent, bone)
    if bone == nil then return nil end
    local m = ent:GetBoneMatrix(bone)
    return m and m:GetTranslation()
end

function Anim.BuildBones(ent, count)
    local state = states[ent]
    if state == nil or not state.active then return end
    local pose = Anim.PeekPose(ent)
    if pose == nil then return end
    local entityYaw, viewYaw = ent:GetRenderAngles().y, ent:EyeAngles().y
    if Anim.PoseIdle(pose, entityYaw, viewYaw) then return end
    local rig = Anim.CachedRig(ent)
    if rig == nil then return end
    local pelvisBase = BaseTranslation(ent, rig.pelvis)
    if pelvisBase == nil then return end
    local composites = Anim.Composites(ent:GetPos(), entityYaw, viewYaw, pose.control, pelvisBase,
        BaseTranslation(ent, rig.low), BaseTranslation(ent, rig.up))
    local groups = rig.groups
    for bone = 0, count - 1 do
        local m = ent:GetBoneMatrix(bone)
        if m ~= nil then
            scratchMatrix:Set(composites[(groups[bone] or 0) + 1])
            scratchMatrix:Mul(m)
            ent:SetBoneMatrix(bone, scratchMatrix)
        end
    end
end

local function BoneCallback(ent, count)
    IW4.Anim.BuildBones(ent, count)
end

local function AddBoneCallback(ent)
    if not IsValid(ent) or not ent:IsPlayer() then return end
    if ent.IW4AnimCallback ~= nil then ent:RemoveCallback("BuildBonePositions", ent.IW4AnimCallback) end
    ent.IW4AnimCallback = ent:AddCallback("BuildBonePositions", BoneCallback)
end

local function AddBoneCallbacks()
    for _, ply in player.Iterator() do AddBoneCallback(ply) end
end

hook.Add("OnEntityCreated", "IW4Anim_BoneCallback", AddBoneCallback)
hook.Add("NetworkEntityCreated", "IW4Anim_BoneCallback", AddBoneCallback)
hook.Add("InitPostEntity", "IW4Anim_BoneCallback", AddBoneCallbacks)
AddBoneCallbacks()

local corpses = {}
local corpseAngles = Angle()
local RAGDOLL_DELAY = 0.2
local RAGDOLL_DEFAULT_FRACTION = 0.35

local function CopyLook(corpse, ply)
    corpse:SetSkin(ply:GetSkin())
    for i = 0, ply:GetNumBodyGroups() - 1 do
        corpse:SetBodygroup(i, ply:GetBodygroup(i))
    end
    if ply.GetPlayerColor then
        local color = ply:GetPlayerColor()
        corpse.GetPlayerColor = function() return color end
    end
end

local function PhysicsBones(ragdoll)
    local bones = {}
    for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local bone = ragdoll:TranslatePhysBoneToBone(i)
        if bone ~= nil and bone >= 0 then bones[#bones + 1] = {physics = i, bone = bone} end
    end
    return bones
end

local function SetFrozen(ragdoll, frozen)
    for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local physics = ragdoll:GetPhysicsObjectNum(i)
        if IsValid(physics) then
            physics:EnableMotion(not frozen)
            if not frozen then physics:Wake() end
        end
    end
end

local function SampleBones(record, dt)
    local corpse = record.corpse
    corpse:SetupBones()
    for _, entry in ipairs(record.bones) do
        local m = corpse:GetBoneMatrix(entry.bone)
        if m ~= nil then
            local pos = m:GetTranslation()
            if entry.previous ~= nil and dt > 0 then
                entry.velocity = (pos - entry.previous) / dt
            end
            entry.previous = pos
            entry.angles = m:GetAngles()
        end
    end
end

local function PoseRagdoll(record)
    local ragdoll = record.ragdoll
    for _, entry in ipairs(record.bones) do
        local physics = ragdoll:GetPhysicsObjectNum(entry.physics)
        if IsValid(physics) and entry.previous ~= nil then
            physics:SetPos(entry.previous, true)
            physics:SetAngles(entry.angles)
        end
    end
end

local function HandOff(record)
    local ragdoll = record.ragdoll
    PoseRagdoll(record)
    SetFrozen(ragdoll, false)
    for _, entry in ipairs(record.bones) do
        local physics = ragdoll:GetPhysicsObjectNum(entry.physics)
        if IsValid(physics) then physics:SetVelocity(entry.velocity or vector_origin) end
    end
    ragdoll:SetNoDraw(false)
    record.corpse:Remove()
end

local function StartCorpse(ply, ragdoll, info, seq)
    local corpse = ClientsideModel(ragdoll:GetModel(), RENDERGROUP_OPAQUE)
    if not IsValid(corpse) then return end
    local pose = Anim.PeekPose(ply)
    corpseAngles.y = pose ~= nil and pose.legsYaw or ply:GetRenderAngles().y
    corpse:SetPos(ply:GetPos())
    corpse:SetAngles(corpseAngles)
    CopyLook(corpse, ply)
    corpse:ResetSequence(seq)
    corpse:SetCycle(0)
    corpse:SetPlaybackRate(0)
    ragdoll:SetNoDraw(true)
    SetFrozen(ragdoll, true)
    local record = {
        corpse = corpse,
        ragdoll = ragdoll,
        start = CurTime(),
        last = CurTime(),
        length = math_max(info.length, LENGTH_MIN),
        ragdollAt = RAGDOLL_DELAY + (info.ragdoll or RAGDOLL_DEFAULT_FRACTION) * info.length,
        bones = PhysicsBones(ragdoll)
    }
    SampleBones(record, 0)
    PoseRagdoll(record)
    corpses[#corpses + 1] = record
end

hook.Add("CreateClientsideRagdoll", "IW4Anim_DeathAnimation", function(ent, ragdoll)
    if not IsValid(ent) or not ent:IsPlayer() or not Anim.Enabled() or not IsValid(ragdoll) then return end
    if ragdoll:GetModel() ~= ent:GetModel() then return end
    local index = bit_band(ent:GetDTFloat(FLOAT.legsAnim), INDEX)
    local info = index ~= 0 and Anim.Info(index) or nil
    if info == nil or bit_band(info.flags, FLAG.NO_RATE) == 0 then return end
    local seq = Anim.Sequence(ent, index)
    if seq < 0 then return end
    StartCorpse(ent, ragdoll, info, seq)
end)

-- Persistent server ragdolls use a local animation model, then reveal their authoritative corpse.
local pending = {}
hook.Add("NetworkEntityCreated", "GW4X.Movement.DeathAnimation", function(ent)
    if ent:GetClass() == "prop_ragdoll" then pending[ent] = CurTime() + .3 end
end)

hook.Add("Think", "IW4Anim_DeathAnimation", function()
    local now = CurTime()
    for ragdoll, deadline in pairs(pending) do
        if not IsValid(ragdoll) or now > deadline then
            pending[ragdoll] = nil
        else
            local index = ragdoll:GetNW2Int("GW4X_DeathAnimIndex", 0)
            local info = index ~= 0 and Anim.Info(index)
            if info then
                pending[ragdoll] = nil
                local visual = ClientsideModel(ragdoll:GetModel(), RENDERGROUP_OPAQUE)
                if IsValid(visual) then
                    visual:SetPos(ragdoll:GetNW2Vector("GW4X_DeathAnimOrigin", ragdoll:GetPos()))
                    visual:SetAngles(Angle(0, ragdoll:GetNW2Float("GW4X_DeathAnimYaw", 0), 0))
                    CopyLook(visual, ragdoll)
                    visual:ResetSequence(ragdoll:GetNW2Int("GW4X_DeathAnimSequence", 0))
                    visual:SetPlaybackRate(0)
                    ragdoll:SetNoDraw(true)
                    corpses[#corpses + 1] = {ragdoll = ragdoll, corpse = visual, start = now,
                        length = math_max(info.length, LENGTH_MIN), persistent = true,
                        ragdollAt = RAGDOLL_DELAY + (info.ragdoll or RAGDOLL_DEFAULT_FRACTION) * info.length}
                end
            end
        end
    end
    for i = #corpses, 1, -1 do
        local record = corpses[i]
        if not IsValid(record.ragdoll) or not IsValid(record.corpse) then
            if IsValid(record.corpse) then record.corpse:Remove() end
            table_remove(corpses, i)
        elseif record.persistent then
            local elapsed = now - record.start
            if elapsed >= record.ragdollAt then
                record.ragdoll:SetNoDraw(false)
                record.corpse:Remove()
                table_remove(corpses, i)
            else
                record.corpse:SetCycle(math_min(elapsed / record.length, 1))
            end
        else
            if #record.bones == 0 then record.bones = PhysicsBones(record.ragdoll) end
            local elapsed = now - record.start
            record.corpse:SetCycle(math_min(elapsed / record.length, 1))
            SampleBones(record, now - record.last)
            record.last = now
            if elapsed >= record.ragdollAt then
                HandOff(record)
                table_remove(corpses, i)
            else
                PoseRagdoll(record)
            end
        end
    end
end)
