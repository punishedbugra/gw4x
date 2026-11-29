local IW4 = IW4

local math_abs = math.abs
local math_sqrt = math.sqrt
local table_sort = table.sort
local util_TraceHull = util.TraceHull

local PMF = IW4.PMF
local HasFlag = IW4.HasFlag
local Walk = IW4.Walk

local Slide = {}
IW4.Slide = Slide

local MAX_PLANES = 8
local MAX_BUMPS = 4

local traceData = {mask = MASK_PLAYERSOLID}
local traceResult = {}
traceData.output = traceResult
local traceStart, traceEnd = Vector(), Vector()

local function Trace(ply, sx, sy, sz, ex, ey, ez, mins, maxs)
    traceStart:SetUnpacked(sx, sy, sz)
    traceEnd:SetUnpacked(ex, ey, ez)
    traceData.start = traceStart
    traceData.endpos = traceEnd
    traceData.mins = mins
    traceData.maxs = maxs
    traceData.filter = ply
    util_TraceHull(traceData)
    return traceResult
end

Slide.Trace = Trace

local function Dot(ax, ay, az, b)
    return ax * b[1] + ay * b[2] + az * b[3]
end

local function ClipOver(vx, vy, vz, n)
    local d = vx * n[1] + vy * n[2] + vz * n[3]
    local backoff = d - math_abs(d) * 0.001000000047497451
    return vx - n[1] * backoff, vy - n[2] * backoff, vz - n[3] * backoff
end

local planes = {}
for i = 1, MAX_PLANES + 1 do planes[i] = {0, 0, 0} end
local order = {}
local dots = {}
local function ByDot(a, b) return dots[a] < dots[b] end

function Slide.SlideMove(ply, state, frametime, ground, mins, maxs, gravity)
    local ox, oy, oz = state.x, state.y, state.z
    local vx, vy, vz = state.vx, state.vy, state.vz
    local px, py, pz = vx, vy, vz
    local ex, ey, ez = vx, vy, vz
    if gravity ~= nil then
        ez = ez - gravity * frametime
        vz = (vz + ez) * 0.5
        pz = ez
        if ground ~= nil and ground.plane then
            vx, vy, vz = ClipOver(vx, vy, vz, {ground.normal.x, ground.normal.y, ground.normal.z})
        end
    end

    local count = 0
    if ground ~= nil and ground.plane then
        count = 1
        planes[1][1], planes[1][2], planes[1][3] = ground.normal.x, ground.normal.y, ground.normal.z
    end
    local length = math_sqrt(vx * vx + vy * vy + vz * vz)
    count = count + 1
    if length > 0 then
        planes[count][1], planes[count][2], planes[count][3] = vx / length, vy / length, vz / length
    else
        planes[count][1], planes[count][2], planes[count][3] = 0, 0, 0
    end

    local timeLeft = frametime
    local bumps = 0
    while true do
        local tr = Trace(ply, ox, oy, oz, vx * timeLeft + ox, vy * timeLeft + oy, timeLeft * vz + oz, mins, maxs)
        if tr.AllSolid then
            state.x, state.y, state.z = ox, oy, oz
            state.vx, state.vy, state.vz = vx, vy, 0
            return true
        end
        local frac = tr.Fraction
        if frac > 0 then
            ox, oy, oz = tr.HitPos.x, tr.HitPos.y, tr.HitPos.z
        end
        if frac == 1 then break end

        timeLeft = timeLeft - frac * timeLeft
        if count >= MAX_PLANES then
            state.x, state.y, state.z = ox, oy, oz
            state.vx, state.vy, state.vz = 0, 0, 0
            return true
        end

        local n = tr.HitNormal
        local nx, ny, nz = n.x, n.y, n.z
        local repeated = false
        for i = 1, count do
            if Dot(nx, ny, nz, planes[i]) > 0.9990000128746033 then
                vx, vy, vz = ClipOver(vx, vy, vz, {nx, ny, nz})
                vx, vy, vz = vx + nx, vy + ny, vz + nz
                repeated = true
                break
            end
        end

        if not repeated then
            count = count + 1
            planes[count][1], planes[count][2], planes[count][3] = nx, ny, nz
            for i = 1, count do
                order[i] = i
                dots[i] = Dot(vx, vy, vz, planes[i])
            end
            for i = count + 1, #order do order[i] = nil end
            table_sort(order, ByDot)

            if dots[order[1]] < 0.1000000014901161 then
                local first = planes[order[1]]
                local cx, cy, cz = ClipOver(vx, vy, vz, first)
                local dx, dy, dz = ClipOver(ex, ey, ez, first)
                local stopped = false
                for j = 2, count do
                    local plane = planes[order[j]]
                    if Dot(cx, cy, cz, plane) < 0.1000000014901161 then
                        cx, cy, cz = ClipOver(cx, cy, cz, plane)
                        dx, dy, dz = ClipOver(dx, dy, dz, plane)
                        if Dot(cx, cy, cz, first) < 0 then
                            local rx = first[2] * plane[3] - first[3] * plane[2]
                            local ry = first[3] * plane[1] - first[1] * plane[3]
                            local rz = plane[2] * first[1] - first[2] * plane[1]
                            local rl = math_sqrt(rx * rx + ry * ry + rz * rz)
                            if rl > 0 then rx, ry, rz = rx / rl, ry / rl, rz / rl end
                            local d = vz * rz + vx * rx + vy * ry
                            cx, cy, cz = rx * d, ry * d, d * rz
                            local de = ry * ey + rx * ex + rz * ez
                            dx, dy, dz = rx * de, ry * de, de * rz
                            for k = 2, count do
                                if k ~= j and Dot(cx, cy, cz, planes[order[k]]) < 0.1000000014901161 then
                                    stopped = true
                                    break
                                end
                            end
                            if stopped then break end
                        end
                    end
                end
                if stopped then
                    state.x, state.y, state.z = ox, oy, oz
                    state.vx, state.vy, state.vz = 0, 0, 0
                    return true
                end
                vx, vy, vz = cx, cy, cz
                ex, ey, ez = dx, dy, dz
            end
        end

        bumps = bumps + 1
        if bumps >= MAX_BUMPS then break end
    end

    if gravity ~= nil then
        vx, vy, vz = ex, ey, ez
    end
    if state.pmTime ~= 0 then
        vx, vy, vz = px, py, pz
    end
    state.x, state.y, state.z = ox, oy, oz
    state.vx, state.vy, state.vz = vx, vy, vz
    return bumps ~= 0
end

local function CopyState(dst, src)
    dst.x, dst.y, dst.z = src.x, src.y, src.z
    dst.vx, dst.vy, dst.vz = src.vx, src.vy, src.vz
end

local startState, slideState = {}, {}
local clampVelocity = Vector()

function Slide.StepSlideMove(ply, ps, state, frametime, ground, mins, maxs, gravity, onGround)
    local ladder = HasFlag(ps.flags, PMF.LADDER)
    local walking = not ladder and ground ~= nil and ground.plane
    if ladder or (not walking and HasFlag(ps.flags, PMF.JUMPING) and ps.pmTime ~= 0) then
        ps.flags = IW4.SetFlag(ps.flags, PMF.JUMPING, false)
        ps.jumpOriginZ = 0
    end

    state.pmTime = ps.pmTime
    CopyState(startState, state)
    local blocked = Slide.SlideMove(ply, state, frametime, ground, mins, maxs, gravity)
    local stepSize = HasFlag(ps.flags, PMF.PRONE) and 10 or 18
    local jumpStep = false

    if not onGround then
        if HasFlag(ps.flags, PMF.JUMPING) and ps.pmTime ~= 0 then
            ps.flags = IW4.SetFlag(ps.flags, PMF.JUMPING, false)
            ps.jumpOriginZ = 0
        end
        local height = blocked and HasFlag(ps.flags, PMF.JUMPING) and Walk.JumpStepHeight(ps, startState.z) or nil
        if height ~= nil then
            if height < 1 then return end
            stepSize = height
            jumpStep = true
        elseif not ladder or state.vz <= 0 then
            return
        end
    end

    CopyState(slideState, state)
    local up = 0
    if blocked or (walking and ground.normal.z < 0.8999999761581421) then
        local tr = Trace(ply, startState.x, startState.y, startState.z, startState.x, startState.y, startState.z + stepSize + 1, mins, maxs)
        up = (stepSize + 1) * tr.Fraction - 1
        if up >= 1 then
            state.x, state.y, state.z = startState.x, startState.y, startState.z + up
            state.vx, state.vy, state.vz = startState.vx, startState.vy, startState.vz
            Slide.SlideMove(ply, state, frametime, ground, mins, maxs, gravity)
        else
            up = 0
        end
    end

    if walking or up ~= 0 then
        local downZ = state.z - up
        if walking then downZ = downZ - 9 end
        local tr = Trace(ply, state.x, state.y, state.z, state.x, state.y, downZ, mins, maxs)
        if IsValid(tr.Entity) and tr.Entity:IsPlayer() then
            CopyState(state, slideState)
            return
        end
        if tr.Fraction >= 1 then
            if up ~= 0 then state.z = state.z - up end
        else
            if tr.HitNormal.z < 0.7 and (jumpStep or tr.HitNormal.z < 0.300000011920929) then
                CopyState(state, slideState)
                return
            end
            state.x, state.y, state.z = tr.HitPos.x, tr.HitPos.y, tr.HitPos.z
            state.vx, state.vy, state.vz = ClipOver(state.vx, state.vy, state.vz, {tr.HitNormal.x, tr.HitNormal.y, tr.HitNormal.z})
        end
    end

    local stepped = (state.x - startState.x) * startState.vx + (state.y - startState.y) * startState.vy
    local plain = (slideState.x - startState.x) * startState.vx + (slideState.y - startState.y) * startState.vy
    local keep = plain + 0.001000000047497451 < stepped
    if keep and jumpStep and ps.jumpOriginZ + IW4.DVAR.jump_height <= state.z then keep = false end
    if not keep then
        CopyState(state, slideState)
        if walking then
            local tr = Trace(ply, state.x, state.y, state.z, state.x, state.y, state.z - 9, mins, maxs)
            if tr.Fraction < 1 then
                state.x, state.y, state.z = tr.HitPos.x, tr.HitPos.y, tr.HitPos.z
                state.vx, state.vy, state.vz = ClipOver(state.vx, state.vy, state.vz, {tr.HitNormal.x, tr.HitNormal.y, tr.HitNormal.z})
            end
        end
    end
    if jumpStep then
        clampVelocity:SetUnpacked(state.vx, state.vy, state.vz)
        Walk.ClampVelocityAfterJumpStep(ps, clampVelocity, state.z, slideState.z, gravity or IW4.DVAR.g_gravity)
        state.vz = clampVelocity.z
    end
end
