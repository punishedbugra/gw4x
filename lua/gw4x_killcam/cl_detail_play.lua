local K = GW4X.Killcam
local D = K.Detail
local incoming, ready = {}, {}
-- Client-only model indices are not reliable engine sound emitters. Use the
-- world anchor with an explicit replay scope so live-world muting cannot eat
-- our own PlayEx/ChangePitch callbacks (whose Entity can also be NULL).
function D.AudioCall(fn,...)
    local previous=D.PlayingAudioEvent
    D.PlayingAudioEvent=true
    local ok,result=pcall(fn,...)
    D.PlayingAudioEvent=previous
    if not ok then ErrorNoHalt("[GW4X] Replay audio: "..tostring(result).."\n");return end
    return result
end
function D.Has(token) return ready[token]~=nil end
local function session()
    return K.GetSession and K.GetSession()
end
local function v(a,b,index,t)
    return Vector(Lerp(t,a[index],b[index]),Lerp(t,a[index+1],b[index+1]),Lerp(t,a[index+2],b[index+2]))
end
local function angles(a,b,index,t)
    return LerpAngle(t,Angle(a[index],a[index+1],a[index+2]),Angle(b[index],b[index+1],b[index+2]))
end
function D.Release(s)
    if D.ReleaseChannels then D.ReleaseChannels(s) end
    for _,model in ipairs(s.detailModels or {}) do if IsValid(model) then model:Remove() end end
    for _,sound in pairs(s.detailSounds or {}) do sound.patch:Stop() end
    s.detailModels,s.detailSounds={},{}
    s.detailDefinition=nil
end
function D.Bind(s)
    local item=ready[s.clip.id]
    if not item or item.revision<=(s.detailRevision or 0) then return end
    s.detailData=item.data
    s.detailRevision=item.revision
    s.opticClock=nil
    s.detailAudioClock=s.detailAudioClock or (s.clock+K.DetailLead-s.clip.death-.05)
end
net.Receive(D.DownloadName,function(bits)
    local token,revision,packed=D.ReadChunk(bits,incoming)
    if not packed then return end
    local prior=ready[token]
    if prior and prior.revision>=revision then return end
    local data=D.Unpack(packed)
    if data and data.append then data=D.Append(prior and prior.data,data) end
    if not data then return end
    ready[token]={revision=revision,data=data,time=CurTime()}
    local s=session()
    if s and s.clip.id==token then D.Bind(s) end
    if K.DetailReady then K.DetailReady(token) end
end)
timer.Create("GW4X.Killcam.DetailDownloads",5,0,function()
    for key,item in pairs(incoming) do if CurTime()-item.created>10 then incoming[key]=nil end end
    for token,item in pairs(ready) do
        local s=session()
        if CurTime()-item.time>15 and not (s and s.clip.id==token) then ready[token]=nil end
    end
end)
function D.Sample(s)
    if not s.detailData then D.Bind(s) end
    if not s.detailData then return end
    local clock=s.clock+K.DetailLead-s.clip.death
    local frames=s.detailData.frames
    if #frames<2 or clock<frames[1][1] or clock>frames[#frames][1]+.12 then return end
    local a,b,t=K.Sample(frames,clock)
    if b[1]-a[1]>.2 then return end
    if a[2]~=b[2] then b,t=a,0 end
    return a,b,t
end
function D.Camera(s)
    local a,b,t=D.Sample(s)
    if not a then return end
    if s.detailData.definitions[a[2]].compact then return end
    local ca,cb=a[5],b[5]
    return {origin=v(ca,cb,1,t),angles=angles(ca,cb,4,t),fov=Lerp(t,ca[7],cb[7]),drawviewer=false},
        Lerp(t,ca[8],cb[8])
end
-- The engine cannot write invalid or unused bones on a replay model.
function D.CanWriteBone(entity,index)
    local validity=entity.GW4XReplayWritableBones
    if not validity then
        validity={}
        entity.GW4XReplayWritableBones=validity
    end
    if validity[index]==nil then
        validity[index]=index<entity:GetBoneCount()
            and entity:GetBoneName(index)~="__INVALIDBONE__"
            and entity:BoneHasFlag(index,BONE_USED_BY_ANYTHING)
    end
    return validity[index] and entity:GetBoneMatrix(index)~=nil
end

local function applyBones(entity)
    local a,b,t=entity.GW4XDetailA,entity.GW4XDetailB,entity.GW4XDetailT
    if not a then return end
    local origin,rotation=entity:GetPos(),entity:GetAngles()
    entity.GW4XDetailMatrices=entity.GW4XDetailMatrices or {}
    for index,bone in ipairs(a[12]) do
        if #bone>=6 and D.CanWriteBone(entity,index-1) then
            local nextBone=b[12][index]
            if not nextBone or #nextBone<6 then nextBone=bone end
            local position,orientation=LocalToWorld(v(bone,nextBone,1,t),angles(bone,nextBone,4,t),origin,rotation)
            local matrix=entity.GW4XDetailMatrices[index] or Matrix()
            entity.GW4XDetailMatrices[index]=matrix
            matrix:SetTranslation(position)
            matrix:SetAngles(orientation)
            matrix:SetScale(Vector(Lerp(t,bone[7] or 1,nextBone[7] or 1),Lerp(t,bone[8] or 1,nextBone[8] or 1),Lerp(t,bone[9] or 1,nextBone[9] or 1)))
            entity:SetBoneMatrix(index-1,matrix)
        end
    end
end
local function build(s,definition)
    if s.detailDefinition==definition then return true end
    for _,model in ipairs(s.detailModels or {}) do if IsValid(model) then model:Remove() end end
    s.detailModels={}
    for index,node in ipairs(definition.nodes) do
        if not util.IsValidModel(node.model) then D.Release(s);return false end
        local entity=ClientsideModel(node.model,RENDERGROUP_OPAQUE)
        if not IsValid(entity) then D.Release(s);return false end
        entity:SetNoDraw(true)
        entity.GW4XReplayActor=true
        entity:SetPlaybackRate(0)
        if node.material then entity:SetMaterial(node.material) end
        for _,material in ipairs(node.submaterials or {}) do entity:SetSubMaterial(material[1],material[2]) end
        entity:AddCallback("BuildBonePositions",applyBones)
        s.detailModels[index]=entity
        if node.merge and node.parent>0 then
            entity:SetParent(s.detailModels[node.parent])
            entity:AddEffects(EF_BONEMERGE)
        end
    end
    s.detailDefinition=definition
    return true
end
function D.Draw(s)
    local a,b,t=D.Sample(s)
    if not a then return false end
    local definition=s.detailData.definitions[a[2]]
    if not build(s,definition) then return false end
    local camera,gunFov=D.Camera(s)
    if definition.compact then
        local a,b,t=s.povA,s.povB,s.povT
        local recorded=(s.actors[s.clip.attacker].record.weapons or {})[definition.class]
        if not a or a[2]~=definition.class then return false end
        camera={origin=v(a,b,3,t),angles=angles(a,b,6,t)}
        gunFov=Lerp(t,a[10],b[10])
        if gunFov<=0 then gunFov=recorded and recorded.fov or 65 end
    end
    cam.Start3D(camera.origin,camera.angles,K.POV.FovAtAspect(gunFov,4/3,ScrW()/ScrH()),0,0,ScrW(),ScrH(),1,32768)
    render.DepthRange(0,.1)
    local ok,err=xpcall(function()
        local lens,window
        for index,entity in ipairs(s.detailModels) do
            local first,last=a[3][index],b[3][index]
            local origin,rotation=LocalToWorld(v(first,last,1,t),angles(first,last,4,t),camera.origin,camera.angles)
            entity:SetPos(origin);entity:SetAngles(rotation)
            entity:SetSkin(first[9]);entity:SetBodyGroups(first[10])
            if entity:GetSequence()~=first[7] then entity:ResetSequence(first[7]) end
            local cycle=first[8]
            if first[7]==last[7] and first[14]==last[14] then
                local target=last[8]
                if target<cycle-.5 then target=target+1 end
                if target>=cycle then cycle=Lerp(t,cycle,target)%1 end
            end
            entity:SetCycle(cycle)
            for i,value in ipairs(first[11]) do
                if i<=entity:GetNumPoseParameters() then
                    local low,high=entity:GetPoseParameterRange(i-1)
                    local fraction=Lerp(t,value,last[11][i] or value)/255
                    entity:SetPoseParameter(entity:GetPoseParameterName(i-1),Lerp(fraction,low,high))
                end
            end
            entity.GW4XDetailA,entity.GW4XDetailB,entity.GW4XDetailT=first,last,t
            entity:InvalidateBoneCache()
            entity:SetupBones()
            if definition.nodes[index].mask==1 then lens=entity end
            if definition.nodes[index].mask==2 then window=entity end
        end
        local optics=not definition.compact and D.Optics
        local state=optics and optics.State(a,b,t)
        if optics then optics.Outside(s,state,lens) end
        for index,entity in ipairs(s.detailModels) do
            if a[3][index][13] then entity:DrawModel() end
        end
        if optics then optics.Inside(s,state,lens or window,a,b,t) end
    end,debug.traceback)
    if D.Optics then D.Optics.Clear() end
    render.OverrideDepthEnable(false,false)
    render.DepthRange(0,1)
    cam.End3D()
    if not ok then
        D.Release(s)
        ErrorNoHalt("[GW4X] Replay detail: "..tostring(err).."\n")
        return false
    end
    return true
end
-- Merge both realms once per clip revision, preserving simultaneous akimbo shots.
function D.AudioEvents(s)
    if s.detailAudioClip==s.clip and s.detailAudioRevision==s.detailRevision then return s.detailAudioEvents end
    local events,used={},{}
    local client=s.detailData and s.detailData.audio or {}
    for _,event in ipairs(client) do events[#events+1]=event end
    for _,event in ipairs(s.clip.audio or {}) do
        local at=event[1]+K.DetailLead-s.clip.death
        local match,delta=nil,.06
        for i,recorded in ipairs(client) do
            local distance=math.abs(at-recorded[1])
            if #recorded==9 and not used[i] and recorded[2]==event[2] and recorded[6]==event[6] and distance<delta then
                match,delta=i,distance
            end
        end
        if match then used[match]=true
        else
            local copy=table.Copy(event);copy[1]=at;events[#events+1]=copy
        end
    end
    table.sort(events,function(a,b)return a[1]<b[1]end)
    s.detailAudioClip,s.detailAudioRevision,s.detailAudioEvents=s.clip,s.detailRevision,events
    if D.SeedChannels then D.SeedChannels(s,events) end
    return events
end
function D.Audio(s)
    local events=D.AudioEvents(s)
    local clock=s.clock+K.DetailLead-s.clip.death
    local previous=math.max(s.detailAudioClock or (clock-.05),clock-.15)
    local actor=s.actors[s.clip.attacker]
    if not actor or not IsValid(actor.entity) then return false end
    s.detailSounds=s.detailSounds or {}
    s.detailPlayed=s.detailPlayed or {}
    local speed=K.Speed(s.clock,s.clip.death,s.clip.final)
    for _,event in ipairs(events) do
        if event[1]>previous and event[1]<=clock then
          if #event==12 and D.PlayChannel then D.PlayChannel(s,event,clock,speed)
          else
            local key=event[5]..":"..event[2]
            local sound=s.detailSounds[key]
            local patch=sound and sound.patch
            if bit.band(event[6],SND_STOP or 4)~=0 then
                if patch then patch:Stop();s.detailSounds[key]=nil end
            elseif bit.band(event[6],3)~=0 then
                if patch then
                    if bit.band(event[6],SND_CHANGE_VOL or 1)~=0 then D.AudioCall(patch.ChangeVolume,patch,event[3],0);sound.volume=event[3] end
                    if bit.band(event[6],SND_CHANGE_PITCH or 2)~=0 then sound.pitch=event[4] end
                end
            else
                if patch then patch:Stop() end
                patch=CreateSound(game.GetWorld(),event[2])
                if patch then
                    patch:SetSoundLevel(0)
                    D.AudioCall(patch.PlayEx,patch,event[3],math.Clamp(event[4]*speed,1,255))
                    s.detailSounds[key]={patch=patch,pitch=event[4],volume=event[3]}
                    s.detailPlayed[event]=patch
                end
            end
          end
        end
    end
    if D.UpdateChannels then D.UpdateChannels(s,clock,speed) end
    for _,sound in pairs(s.detailSounds) do D.AudioCall(sound.patch.ChangePitch,sound.patch,math.Clamp(sound.pitch*speed,1,255),0) end
    s.detailAudioClock=clock
    return true
end

-- Reload/footstep recordings must never suppress an unrecorded gunshot.
function D.CoversShot(s,time,path)
    local events=D.AudioEvents(s)
    local at=time+K.DetailLead-s.clip.death
    local properties=sound.GetProperties and sound.GetProperties(path)
    local choices=properties and properties.sound or path
    if isstring(choices) then choices={choices} end
    if not istable(choices) then return false end
    for _,event in ipairs(events) do
        local channel=#event==12 and s.detailChannels and s.detailChannels[event[11]]
        local played=s.detailPlayed and s.detailPlayed[event]
        if (played and played:IsPlaying() or channel and not channel.failed and not channel.cancelled)
            and math.abs(event[1]-at)<.08 and bit.band(event[6],7)==0 then
            for _,sample in ipairs(choices) do if event[2]==sample then return true end end
        end
    end
    return false
end

