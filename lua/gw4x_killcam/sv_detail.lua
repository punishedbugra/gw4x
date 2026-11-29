local K = GW4X.Killcam
local D = K.Detail
util.AddNetworkString(D.RequestName)
util.AddNetworkString(D.UploadName)
util.AddNetworkString(D.DownloadName)
local requests = {}
local incoming = setmetatable({},{__mode="k"})
local validModels = {}

function D.Request(kill)
    local attacker=kill.attacker.entity
    if not IsValid(attacker) or not attacker:IsPlayer() or attacker:IsBot() then return end
    local now=CurTime()
    local active=0
    for _,request in pairs(requests) do
        if request.owner==attacker and now-request.time<4 then active=active+1 end
    end
    if active>=4 then return end
    kill.detailExpected=true
    local request={owner=attacker,time=now,kill=kill,revision=0,frames={},viewers=setmetatable({},{__mode="k"})}
    requests[kill.id]=request
    local function preserveFrames()
        for _,frame in pairs(kill.attacker.history.frames) do
            if frame[1]>=kill.time-K.DetailLead-.2 and frame[1]<=kill.time+K.PostTime+.2 then
                request.frames[frame[1]]=frame
            end
        end
    end
    if K.DetailedRecording() then
        preserveFrames()
        timer.Simple(K.PostTime+.1,preserveFrames)
    end
    net.Start(D.RequestName)
    net.WriteUInt(kill.id,16)
    net.WriteFloat(kill.time-K.DetailLead)
    net.WriteFloat(kill.time+K.PostTime)
    net.WriteUInt(kill.victim.meta.entity,13)
    net.WriteString(kill.victim.meta.model)
    net.Send(attacker)
end
function D.Deliver(kill,recipient)
    local request=requests[kill.id]
    if kill.detail and request and request.viewers[recipient]==kill.detailRevision then return end
    if request and not request.viewers[recipient] then request.viewers[recipient]=0 end
    local packed=kill.delta and (D.Delivered(recipient,kill.id,1) or request and request.viewers[recipient]==1) and kill.delta or kill.detail
    if packed and D.Send(D.DownloadName,kill.id,kill.detailRevision,packed,recipient,packed==kill.delta) and request then
        request.viewers[recipient]=kill.detailRevision
    end
end
net.Receive(D.UploadName,function(bits,ply)
    if not incoming[ply] then incoming[ply]={} end
    local token,revision,packed=D.ReadChunk(bits,incoming[ply],function(id,rev)
        local request=requests[id]
        return request and request.owner==ply and CurTime()-request.time<10 and rev>request.revision
    end,ply)
    if not packed then return end
    local request=requests[token]
    local data=D.Unpack(packed)
    local delta=data and data.append and packed
    if data and data.append then data=D.Append(request.data,data) end
    if not data or #data.frames<2 and not data.world and #(data.hud or {})==0 then return end
    if not K.DetailedRecording() and (#data.audio>0 or data.world) then return end
    if data.world then
        local victim=request.kill.victim
        if data.world.entity~=victim.meta.entity or data.world.model~=victim.meta.model then return end
        for _,frame in ipairs(data.world.frames) do
            if frame[1]>K.DetailLead+K.PostTime+.06 then return end
            local position=Vector(frame[2],frame[3],frame[4])
            local distance=math.huge
            if frame[11] then
                if frame[1]<K.DetailLead-.15 then return end
                distance=position:DistToSqr(Vector(victim.frame[2],victim.frame[3],victim.frame[4]))
                if distance>2048^2 then return end
            else
                for _,base in pairs(victim.history.frames) do
                    if math.abs(base[1]-(request.kill.time-K.DetailLead+frame[1]))<.2 then
                        distance=math.min(distance,position:DistToSqr(Vector(base[2],base[3],base[4])))
                    end
                end
                if distance>192^2 then return end
            end
        end
    end
    local weapons=request.kill.attacker.history.weapons
    for _,frame in ipairs(data.hud or {}) do
        if frame[1]>K.DetailLead+K.PostTime+.06 or frame[2].weapon and not weapons[frame[2].weapon.class] then return end
    end
    for _,definition in ipairs(data.definitions) do
        if not weapons[definition.class] then return end
        if not K.DetailedRecording() and not definition.compact then return end
        for _,node in ipairs(definition.nodes) do
            if validModels[node.model]==nil then validModels[node.model]=util.IsValidModel(node.model) end
            if not validModels[node.model] then return end
        end
    end
    local first=request.kill.time-K.DetailLead
    for _,frame in ipairs(data.frames) do
        if frame[1]>K.DetailLead+K.PostTime+.06 then return end
        if data.definitions[frame[2]].compact then
            for _, state in ipairs(frame[3]) do if #state[12]>0 then return end end
            if next(frame[4]) then return end
        end
        local camera=frame[5]
        local position=Vector(camera[1],camera[2],camera[3])
        -- Camera uploads remain close to an authoritative recorded attacker position.
        local nearest=math.huge
        for _,base in pairs(request.frames) do
            if math.abs(base[1]-(first+frame[1]))<.15 then
                nearest=math.min(nearest,position:DistToSqr(Vector(base[8],base[9],base[10])))
            end
        end
        -- The first upload can include frames recorded since the request.
        if nearest==math.huge then
            for _,base in pairs(request.kill.attacker.history.frames) do
                if math.abs(base[1]-(first+frame[1]))<.15 then
                    nearest=math.min(nearest,position:DistToSqr(Vector(base[8],base[9],base[10])))
                end
            end
        end
        if nearest>192^2 then return end
    end
    local full=delta and D.Pack(data) or packed
    if not full and data.world then data.world=nil;delta=nil;full=D.Pack(data) end
    if not full then return end
    request.revision=revision
    request.data=data
    request.kill.detail=full
    request.kill.delta=delta
    request.kill.detailRevision=revision
    for recipient in pairs(request.viewers) do
        if IsValid(recipient) and K.IsActive(recipient) then D.Deliver(request.kill,recipient) end
    end
end)
timer.Create("GW4X.Killcam.DetailRequests",2,0,function()
    local now=CurTime()
    for token,request in pairs(requests) do
        if now-request.time>12 or not IsValid(request.owner) then requests[token]=nil end
    end
    for _,pending in pairs(incoming) do
        for key,record in pairs(pending) do if now-record.created>10 then pending[key]=nil end end
    end
end)
hook.Add("PostCleanupMap","GW4X.Killcam.ClearDetailRequests",function()
    requests={};incoming=setmetatable({},{__mode="k"})
end)

