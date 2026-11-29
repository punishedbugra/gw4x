-- Full first-person presentation is uploaded only when a recorded kill needs it.
local K = GW4X.Killcam
K.Detail = K.Detail or {}
local D = K.Detail
D.MaxRaw = 8 * 1024 * 1024
D.MaxPacked = 512 * 1024
D.ChunkSize = 12288
D.Window = 8
D.MaxFrames = 200
D.MaxNodes = 32
D.MaxBones = 256
D.RequestName = "GW4X_ReplayDetailRequest"
D.UploadName = "GW4X_ReplayDetailUpload"
D.DownloadName = "GW4X_ReplayDetailDownload"
D.AckName = "GW4X_ReplayDetailAck"
if SERVER then util.AddNetworkString(D.AckName) end

local function number(n, limit)
    return isnumber(n) and n == n and math.abs(n) <= limit
end
local function array(value, limit)
    if not istable(value) or #value > limit then return false end
    local count = 0
    for key in pairs(value) do
        if not isnumber(key) or key < 1 or key % 1 ~= 0 or key > #value then return false end
        count = count + 1
    end
    return count == #value
end
function D.SafePath(value, prefix, extension)
    return isstring(value) and #value > 0 and #value <= 192
        and not value:find("..", 1, true) and not value:find("[\\%z\r\n]")
        and (not prefix or value:sub(1,#prefix) == prefix)
        and (not extension or value:sub(-#extension) == extension)
end
function D.SafeSound(value)
    if not D.SafePath(value) then return false end
    if GW4X.Audio and GW4X.Audio.IsStockPickup and GW4X.Audio.IsStockPickup(value) then return false end
    local ext = value:sub(-4):lower()
    if ext ~= ".wav" and ext ~= ".mp3" and ext ~= ".ogg" then return false end
    return not (GW4X.FlareAudio and GW4X.FlareAudio.IsFlareLoop(value))
end
local function transform(t, limit)
    if not array(t,9) or (#t ~= 6 and #t ~= 9) then return false end
    for i=1,#t do if not number(t[i], i <= 3 and limit or i <= 6 and 360 or 32) then return false end end
    return true
end
function D.Validate(data)
    if not istable(data) or data.version ~= 1 or not array(data.frames,D.MaxFrames)
        or not array(data.definitions,128) or not array(data.audio,1024) then return false end
    if data.hud~=nil then
        if not array(data.hud,100) then return false end
        local previous=-.11
        local function fields(value,numeric,strings,booleans)
            if not istable(value) then return false end
            for name in numeric:gmatch("%S+") do if not number(value[name],1000000) then return false end end
            for name in strings:gmatch("%S+") do if not isstring(value[name]) or #value[name]>128 then return false end end
            for name in booleans:gmatch("%S+") do if not isbool(value[name]) then return false end end
            return true
        end
        for _,frame in ipairs(data.hud) do
            if not array(frame,2) or #frame~=2 or not number(frame[1],11) or frame[1]<=previous or not istable(frame[2]) then return false end
            previous=frame[1]
            local w,s,m,c=frame[2].weapon,frame[2].score,frame[2].map,frame[2].cross
            if c then
                if not array(c,5) or #c~=5 or (c[1]~="gun" and c[1]~="grenade" and c[1]~="rpg")
                    or not number(c[2],10) or not number(c[3],1) or not isbool(c[4]) or not array(c[5],4) or #c[5]~=4 then return false end
                for _,n in ipairs(c[5]) do if not number(n,255) then return false end end
            end
            if w then
                if not fields(w,"clip clip2 max max2 primary secondary reserve reserve2 left yaw","class","akimbo reloading underbarrel")
                    or not D.SafePath(w.class) or w.max>1024 or w.max2>1024 or w.clip>1024 or w.clip2>1024 or not istable(w.slots) then return false end
                for _,slot in ipairs({"equipment","tactical"}) do
                    local entry=w.slots[slot]
                    if not array(entry,2) or #entry~=2 or not isstring(entry[1]) or #entry[1]>64 or not number(entry[2],4) then return false end
                end
            end
            if s and (not fields(s,"timeRaw mins clientScore enemyScore","faction timeStr statusText","timeAlive statusLosing")
                or not fields(s.statusCol,"r g b a","","")) then return false end
            if m then
                if not array(m,5) or #m~=5 or not array(m[5],32) then return false end
                for i=1,4 do if not number(m[i],1000000) then return false end end
                for _,point in ipairs(m[5]) do
                    if not array(point,6) or #point~=6 or not isbool(point[5]) then return false end
                    for _,i in ipairs({1,2,3,4,6}) do if not number(point[i],1000000) then return false end end
                end
            end
        end
    end
    for _,definition in ipairs(data.definitions) do
        if not istable(definition) or not D.SafePath(definition.class)
            or definition.compact~=nil and not isbool(definition.compact)
            or not array(definition.nodes,D.MaxNodes) or #definition.nodes < 1 then return false end
        for index,node in ipairs(definition.nodes) do
            if not istable(node) or not D.SafePath(node.model,"models/",".mdl")
                or not number(node.parent,index-1) or node.parent < 0 or node.parent % 1 ~= 0
                or not isbool(node.merge) then return false end
            if node.mask~=nil and node.mask~=1 and node.mask~=2 then return false end
            if node.material~=nil and not D.SafePath(node.material) then return false end
            if node.submaterials~=nil then
                if not array(node.submaterials,64) then return false end
                for _,material in ipairs(node.submaterials) do
                    if not array(material,2) or #material~=2 or not number(material[1],63)
                        or material[1]<0 or material[1]%1~=0 or not D.SafePath(material[2]) then return false end
                end
            end
        end
    end
    local previous = -0.11
    for _,frame in ipairs(data.frames) do
        if not array(frame,5) or #frame ~= 5 or not number(frame[1],11) or frame[1] <= previous
            or not number(frame[2],128) or frame[2] % 1 ~= 0 then return false end
        previous = frame[1]
        local definition = data.definitions[frame[2]]
        if not definition or not array(frame[3],D.MaxNodes) or #frame[3] ~= #definition.nodes
            or not istable(frame[4]) or not array(frame[5],8) or #frame[5]~=8 then return false end
        for i,n in ipairs(frame[5]) do
            if not number(n,i<=3 and 1000000 or i<=6 and 360 or 165) then return false end
        end
        if frame[5][7]<=0 or frame[5][8]<=0 then return false end
        local optics=frame[4]
        if optics.thermal~=nil and not isbool(optics.thermal) then return false end
        if optics.open~=nil and not isbool(optics.open) then return false end
        if optics.thermalStyle~=nil and optics.thermalStyle~="classic" and optics.thermalStyle~="iw7" then return false end
        if optics.dual~=nil and (not number(optics.dual,1) or optics.dual<0) then return false end
        if optics.overlay~=nil and (not number(optics.overlay,1) or optics.overlay<0) then return false end
        if optics.outsideFov~=nil and (not number(optics.outsideFov,165) or optics.outsideFov<=0) then return false end
        if optics.quads~=nil then
            if not array(optics.quads,12) then return false end
            for _,quad in ipairs(optics.quads) do
                if not array(quad,10) or #quad~=10 or not (quad[1]=="" or D.SafePath(quad[1])) then return false end
                for i=2,10 do
                    if not number(quad[i],i<=5 and 32 or i==6 and 720 or 255) then return false end
                    if i>=7 and quad[i]<0 then return false end
                end
            end
        end
        if optics.materials~=nil then
            if not array(optics.materials,12) then return false end
            for _,material in ipairs(optics.materials) do
                if not array(material,4) or #material~=4 or not D.SafePath(material[1])
                    or not D.SafePath(material[2]) or not isbool(material[3]) or not isbool(material[4]) then return false end
            end
        end
        for _,state in ipairs(frame[3]) do
            if not array(state,14) or #state ~= 14 then return false end
            for i=1,9 do if not number(state[i],i<=3 and 8192 or i<=6 and 360 or i==7 and 65535 or i==8 and 1 or 255) then return false end end
            if state[7]<0 or state[7]%1~=0 or state[8]<0 or state[9]<0 or state[9]%1~=0 then return false end
            if not isstring(state[10]) or #state[10]>64 or state[10]:find("[^0-9a-z]")
                or not array(state[11],32) or not array(state[12],D.MaxBones) or not isbool(state[13])
                or not number(state[14],65535) then return false end
            for _,pose in ipairs(state[11]) do if not number(pose,255) or pose<0 then return false end end
            for _,bone in ipairs(state[12]) do
                if not (array(bone,0) or transform(bone,8192)) then return false end
            end
        end
    end
    for _,event in ipairs(data.audio) do
        if not array(event,12) or (#event ~= 9 and #event ~= 12) or not number(event[1],11) or not D.SafeSound(event[2])
            or not number(event[3],1) or event[3]<0 or not number(event[4],255)
            or not number(event[5],255) or not number(event[6],65535) then return false end
        for i=7,9 do if not number(event[i],1000000) then return false end end
        if #event==12 and (not isbool(event[10]) or not number(event[11],65535)
            or event[11]<1 or event[11]%1~=0 or not isbool(event[12])) then return false end
    end
    local world=data.world
    if world~=nil then
        if not istable(world) or not number(world.entity,8191) or world.entity<1 or world.entity%1~=0
            or not D.SafePath(world.model,"models/",".mdl") or not array(world.frames,180) then return false end
        local previous=-.11
        for _,frame in ipairs(world.frames) do
            if not array(frame,11) or #frame~=11 or not number(frame[1],11) or frame[1]<=previous
                or not isbool(frame[11]) or not array(frame[10],128) then return false end
            previous=frame[1]
            for i=2,9 do
                if not number(frame[i],i<=4 and 1000000 or i<=7 and 360 or i==8 and 65535 or 1) then return false end
            end
            for _,bone in ipairs(frame[10]) do
                if not array(bone,6) or (#bone~=0 and not transform(bone,512)) then return false end
            end
        end
    end
    return true
end
function D.Pack(data)
    local raw = util.TableToJSON(data)
    if not raw or #raw>D.MaxRaw then return end
    local packed = util.Compress(raw)
    if packed and #packed <= D.MaxPacked then return packed end
end
function D.Unpack(packed)
    if not isstring(packed) or #packed>D.MaxPacked then return end
    local raw = util.Decompress(packed,D.MaxRaw)
    if not raw or #raw>D.MaxRaw then return end
    local data = util.JSONToTable(raw)
    if D.Validate(data) then return data end
end
function D.Append(base,part)
    if not part.append then return part end
    if not base then return end
    local function equal(a,b)
        if type(a)~=type(b) then return false end
        if not istable(a) then return a==b end
        for key,value in pairs(a) do if not equal(value,b[key]) then return false end end
        for key in pairs(b) do if a[key]==nil then return false end end
        return true
    end
    local merged={version=base.version,definitions={},frames={},audio={},hud={}}
    for i,definition in ipairs(base.definitions) do merged.definitions[i]=definition end
    local remap={}
    for index,definition in ipairs(part.definitions) do
        for existing,current in ipairs(merged.definitions) do
            if equal(definition,current) then remap[index]=existing;break end
        end
        if not remap[index] then
            merged.definitions[#merged.definitions+1]=definition
            remap[index]=#merged.definitions
        end
    end
    for _,key in ipairs({"frames","audio","hud"}) do
        for _,item in ipairs(base[key] or {}) do merged[key][#merged[key]+1]=item end
        for _,item in ipairs(part[key] or {}) do
            if key=="frames" and remap[item[2]]~=item[2] then
                item={item[1],remap[item[2]],item[3],item[4],item[5]}
            end
            merged[key][#merged[key]+1]=item
        end
    end
    if base.world or part.world then
        local world=base.world or part.world
        merged.world={entity=world.entity,model=world.model,frames={}}
        if base.world and part.world and (base.world.entity~=part.world.entity or base.world.model~=part.world.model) then return end
        for _,stream in ipairs({base.world or false,part.world or false}) do
            if stream then
                for _,frame in ipairs(stream.frames) do merged.world.frames[#merged.world.frames+1]=frame end
            end
        end
    end
    if D.Validate(merged) then return merged end
end
-- Bound in-flight data to 96 KiB without paying a round trip for every chunk.
local outgoing = {}
local delivered=setmetatable({},{__mode="k"})
function D.Delivered(peer,token,revision)
 local item=delivered[peer]
 return item and item.token==token and item.revision==revision and RealTime()-item.time<12
end
function D.Send(name, token, revision, packed, recipient, append)
    if not isstring(packed) or #packed==0 or #packed>D.MaxPacked then return false end
    if SERVER and not IsValid(recipient) then return false end
    local peer=SERVER and recipient or "server"
    local queue=outgoing[peer] or {}
    outgoing[peer]=queue
    for i=#queue,1,-1 do
        local item=queue[i]
        if item.token==token and item.revision>=revision then return false end
        if item.token==token and item.index==1 and item.inflight==0 and not append then table.remove(queue,i) end
    end
    if #queue>=8 then return false end
    queue[#queue+1]={name=name,token=token,revision=revision,packed=packed,index=1,
        count=math.ceil(#packed/D.ChunkSize),created=RealTime(),waiting={},acked=0,inflight=0}
    return true
end
net.Receive(D.AckName,function(bits,ply)
    if bits~=24 then return end
    local token,revision,index=net.ReadUInt(16),net.ReadUInt(2),net.ReadUInt(6)
    local peer=SERVER and ply or "server"
    local queue=outgoing[peer]
    local item=queue and queue[1]
    if not item or not item.waiting[index] or item.token~=token or item.revision~=revision then return end
    item.waiting[index]=nil;item.inflight=item.inflight-1;item.acked=item.acked+1
    if item.acked==item.count then
        delivered[peer]={token=token,revision=revision,time=RealTime()}
        table.remove(queue,1)
    end
end)
-- Pacing: each peer gets at most half its connection rate (rate / sv_maxrate) for killcam detail, so a
-- transfer never saturates the channel and starves movement and entity updates (choke shows up as ping).
local budgets,budgetAt=setmetatable({},{__mode="k"}),setmetatable({},{__mode="k"})
local function bytesPerSecond(peer)
    local rate=SERVER and tonumber(peer:GetInfo("rate")) or GetConVarNumber("rate")
    local cap=SERVER and GetConVarNumber("sv_maxrate") or 0
    if cap>0 then rate=math.min(rate or cap,cap) end
    return math.max(16384,(rate or 30000)*.5)
end
hook.Add("Think","GW4X.Killcam.DetailTransport",function()
    local now=RealTime()
    for peer,queue in pairs(outgoing) do
        if SERVER and not IsValid(peer) then outgoing[peer]=nil
        else
            budgets[peer]=math.min(D.ChunkSize,(budgets[peer] or D.ChunkSize)+bytesPerSecond(peer)*(now-(budgetAt[peer] or now)))
            budgetAt[peer]=now
            local item=queue[1]
            if item and now-item.created>15 then
                table.remove(queue,1);item=queue[1]
            end
            if not item then outgoing[peer]=nil
            elseif item.index<=item.count and item.inflight<D.Window then
                for _=1,2 do
                if item.index>item.count or item.inflight>=D.Window then break end
                local chunk=item.packed:sub((item.index-1)*D.ChunkSize+1,item.index*D.ChunkSize)
                if budgets[peer]<#chunk then break end
                budgets[peer]=budgets[peer]-#chunk
                net.Start(item.name)
                net.WriteUInt(item.token,16);net.WriteUInt(item.revision,2)
                net.WriteUInt(item.index,6);net.WriteUInt(item.count,6)
                net.WriteUInt(#chunk,16);net.WriteData(chunk,#chunk)
                if SERVER then net.Send(peer) else net.SendToServer() end
                item.waiting[item.index]=now;item.inflight=item.inflight+1;item.index=item.index+1
                end
            end
        end
    end
end)
hook.Add("PostCleanupMap","GW4X.Killcam.DetailTransportReset",function() outgoing={} end)
function D.ReadChunk(bits, pending, allowed, sender)
    if bits<46 then return end
    local token,revision,index,count,length = net.ReadUInt(16),net.ReadUInt(2),net.ReadUInt(6),net.ReadUInt(6),net.ReadUInt(16)
    if revision<1 or revision>2 or count<1 or count>math.ceil(D.MaxPacked/D.ChunkSize)
        or index<1 or index>count or length<1 or length>D.ChunkSize or bits~=46+length*8 then return end
    if allowed and not allowed(token,revision) then return end
    local key = token .. ":" .. revision
    local record = pending[key]
    if not record then
        record = {parts={},count=count,bytes=0,received=0,created=CurTime(),token=token,revision=revision}
        pending[key] = record
    end
    if count~=record.count or record.parts[index] or record.bytes+length>D.MaxPacked then return end
    record.parts[index] = net.ReadData(length)
    net.Start(D.AckName)
    net.WriteUInt(token,16);net.WriteUInt(revision,2);net.WriteUInt(index,6)
    if SERVER then net.Send(sender) else net.SendToServer() end
    record.bytes = record.bytes+length
    record.received = record.received+1
    if record.received==count then pending[key]=nil;return token,revision,table.concat(record.parts) end
end

