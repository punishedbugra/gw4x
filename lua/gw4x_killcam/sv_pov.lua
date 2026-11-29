local K = GW4X.Killcam
local P = K.POV
local recorders = setmetatable({}, {__mode = "k"})
util.AddNetworkString(P.message)

local function finite(value)
    return value == value and math.abs(value) < 1000000
end

local function accept(ply, recorder, frame, now)
    local stamp, weapon = frame[1], frame[2]
    local latency=math.Clamp((ply.Ping and ply:Ping() or 0)/1000+.25,.8,2)
    if not finite(stamp) or stamp < now - latency or stamp > now + 0.2 or stamp <= recorder.last then return end
    if not IsValid(weapon) or weapon ~= ply:GetActiveWeapon() and (not weapon.GetOwner or weapon:GetOwner()~=ply) then return end
    if not finite(frame[3]) or not finite(frame[4]) or not finite(frame[5]) then return end
    local eye=K.EyeAt and K.EyeAt(ply,stamp) or ply:EyePos()
    if Vector(frame[3], frame[4], frame[5]):DistToSqr(eye) > 128 ^ 2 then return end
    if frame[9] < 1 or frame[9] > 150 or frame[10] < 1 or frame[10] > 165 then return end
    if #frame[20] > 16 then return end
    -- MWC's client rig can have a different sequence table from the server model.
    if frame[17]<0 or frame[17]>4095 then return end
    frame[2] = weapon:GetClass()
    recorder.last = stamp
    recorder.head = recorder.head % P.capacity + 1
    recorder.frames[recorder.head] = frame
    recorder.count = math.min(recorder.count + 1, P.capacity)
end

net.Receive(P.message, function(bits, ply)
    if bits < 600 or bits > 2200 or not ply:Alive() then return end
    if not (GetConVar("gw4x_killcam_enable"):GetBool() or GetConVar("gw4x_final_killcam_enable"):GetBool()) then return end
    local now = CurTime()
    local r = recorders[ply]
    if not r then
        r = {frames = {}, head = 0, count = 0, last = -1, refill = now, tokens = 5}
        recorders[ply] = r
    end
    r.tokens = math.min(5, r.tokens + math.max(0, now - r.refill) * 18)
    r.refill = now
    if r.tokens < 1 then return end
    r.tokens = r.tokens - 1
    local first, used = P.Read(bits)
    if not first then return end
    local second, remainder = P.Read(bits - used)
    if not second or used + remainder ~= bits then return end
    accept(ply, r, first, now)
    accept(ply, r, second, now)
end)

function P.Recorder(entity) return recorders[entity] end
function P.Slice(recorder, first, last)
    if not recorder then return end
    local output = {}
    for i = 1, recorder.count do
        local index = (recorder.head - recorder.count + i - 1) % P.capacity + 1
        local frame = recorder.frames[index]
        if frame[1] >= first - 0.05 and frame[1] <= last + 0.05 then
            local copy = table.Copy(frame)
            copy[1] = math.Round(frame[1] - first, 4)
            output[#output+1] = copy
        end
    end
    if #output >= 2 then return output end
end
hook.Add("PlayerSpawn", "GW4X.Killcam.ResetPOV", function(ply) recorders[ply] = nil end)
hook.Add("PostCleanupMap", "GW4X.Killcam.ClearPOV", function() recorders = setmetatable({}, {__mode = "k"}) end)
