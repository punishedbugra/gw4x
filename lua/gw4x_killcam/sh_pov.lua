-- Indices are shared by the wire codec, the bounded history and the renderer.
local K = GW4X.Killcam
K.POV = {
    rate = 30, capacity = 300, message = "GW4X_KillcamPose",
    time = 1, class = 2, eye = 3, angles = 6, fov = 9, weaponFov = 10,
    offset = 11, rotation = 14, sequence = 17, cycle = 18, animation = 19,
    poses = 20, skin = 21, groups = 22, hidden = 23
}
local P = K.POV
function P.FovAtAspect(horizontal, fromAspect, toAspect)
    return math.deg(2 * math.atan(math.tan(math.rad(horizontal) / 2) * toAspect / fromAspect))
end

function P.Cycle(a, b, fraction)
    if a[P.class] ~= b[P.class] or a[P.sequence] ~= b[P.sequence] or a[P.animation] ~= b[P.animation] then
        return a[P.cycle]
    end
    local last = b[P.cycle]
    if last < a[P.cycle] then
        if a[P.cycle] - last < 0.5 then return a[P.cycle] end
        last = last + 1
    end
    local value = Lerp(fraction, a[P.cycle], last)
    return value > 1 and value - 1 or value
end

function P.Write(frame)
    net.WriteFloat(frame[1])
    net.WriteEntity(frame[2])
    for i = 3, 5 do net.WriteFloat(frame[i]) end
    for i = 6, 10 do net.WriteInt(math.Round(frame[i] * 100), 16) end
    for i = 11, 13 do net.WriteInt(math.Round(frame[i] * 64), 16) end
    for i = 14, 16 do net.WriteInt(math.Round(frame[i] * 100), 16) end
    net.WriteUInt(frame[17], 12)
    net.WriteUInt(math.Round(frame[18] * 4095), 12)
    net.WriteUInt(frame[19], 12)
    net.WriteUInt(#frame[20], 5)
    for _, value in ipairs(frame[20]) do net.WriteUInt(value, 8) end
    net.WriteUInt(frame[21], 8)
    net.WriteUInt(#frame[22], 5)
    for i = 1, #frame[22] do net.WriteUInt(tonumber(frame[22]:sub(i, i), 36), 6) end
    net.WriteBool(frame[23])
    net.WriteUInt(frame[24], 8)
end

-- A packet contains exactly two frames. Check each variable-length segment before reading it.
function P.Read(bits)
    local minimum = 367 + MAX_EDICT_BITS
    if bits < minimum then return end
    local f = {net.ReadFloat(), net.ReadEntity()}
    for i = 3, 5 do f[i] = net.ReadFloat() end
    for i = 6, 10 do f[i] = net.ReadInt(16) / 100 end
    for i = 11, 13 do f[i] = net.ReadInt(16) / 64 end
    for i = 14, 16 do f[i] = net.ReadInt(16) / 100 end
    f[17] = net.ReadUInt(12)
    f[18] = net.ReadUInt(12) / 4095
    f[19] = net.ReadUInt(12)
    f[20] = {}
    local poses = net.ReadUInt(5)
    local used = minimum + poses * 8
    if poses > 16 or bits < used then return end
    for i = 1, poses do f[20][i] = net.ReadUInt(8) end
    f[21] = net.ReadUInt(8)
    local groups = {}
    local count = net.ReadUInt(5)
    used = used + count * 6
    if bits < used then return end
    for i = 1, count do
        local index = math.min(net.ReadUInt(6), 35) + 1
        groups[i] = string.sub("0123456789abcdefghijklmnopqrstuvwxyz", index, index)
    end
    f[22] = table.concat(groups)
    f[23] = net.ReadBool()
    f[24] = net.ReadUInt(8)
    return f, used
end
