local K = GW4X.Killcam
local D = K.Detail
local frames, audio = {}, {}
local head, count, audioHead, audioCount = 0,0,0,0
local definitionKeys = {}
local audioCapacity = 1200
local function rounded(n) return math.Round(n,3) end
local function body(entity)
    local out={}
    for i=0,math.min(entity:GetNumBodyGroups(),64)-1 do
        local n=math.Clamp(entity:GetBodygroup(i),0,35)+1
        out[#out+1]=string.sub("0123456789abcdefghijklmnopqrstuvwxyz",n,n)
    end
    return table.concat(out)
end
local function localTransform(position,angles,origin,rotation,scale)
    local p,a=WorldToLocal(position,angles,origin,rotation)
    local out={rounded(p.x),rounded(p.y),rounded(p.z),rounded(math.NormalizeAngle(a.p)),rounded(math.NormalizeAngle(a.y)),rounded(math.NormalizeAngle(a.r))}
    if scale and (math.abs(scale.x-1)>.001 or math.abs(scale.y-1)>.001 or math.abs(scale.z-1)>.001) then
        out[7],out[8],out[9]=rounded(scale.x),rounded(scale.y),rounded(scale.z)
    end
    return out
end
local function state(entity,view,draw,bones)
    local origin=entity:GetRenderOrigin() or entity:GetPos()
    local rotation=entity:GetRenderAngles() or entity:GetAngles()
    local out=localTransform(origin,rotation,view.origin,view.angles)
    out[7],out[8],out[9],out[10]=math.max(0,entity:GetSequence()),rounded(math.Clamp(entity:GetCycle(),0,1)),entity:GetSkin(),body(entity)
    out[11],out[12],out[13],out[14]={},{},draw,(tonumber(entity.m_Tick) or 0)%65536
    for i=0,math.min(entity:GetNumPoseParameters(),32)-1 do
        out[11][i+1]=math.Round(math.Clamp(entity:GetPoseParameter(entity:GetPoseParameterName(i)),0,1)*255)
    end
    if bones then
        for i=0,math.min(entity:GetBoneCount(),D.MaxBones)-1 do
            local matrix=entity:GetBoneMatrix(i)
            out[12][i+1]=matrix and localTransform(matrix:GetTranslation(),matrix:GetAngles(),origin,rotation,matrix:GetScale()) or {}
        end
    end
    return out
end
local function parts(ply,weapon,vm,view,frame,detailed)
    local definitions,states,seen={},{},{}
    local offhand=vm.m_Offhand
    local knife=vm.m_QuickKnife
    local hideGun=frame[23] or (offhand and offhand.Active and IsValid(offhand.Model))
    local sight=detailed and K.IsModernWarfareWeapon(weapon) and weapon.GetSight and weapon:GetSight()
    local mask=sight and sight.hideModel
    local function add(entity,parent,draw,recursive)
        if not IsValid(entity) or seen[entity] or #definitions>=D.MaxNodes then return end
        local path=entity:GetModel()
        if not D.SafePath(path,"models/",".mdl") then return end
        seen[entity]=true
        local index=#definitions+1
        local merged=parent>0 and entity:IsEffectActive(EF_BONEMERGE)
        definitions[index]={model=path,parent=parent,merge=merged}
        local override=entity:GetMaterial()
        if override and override~="" and D.SafePath(override) then definitions[index].material=override end
        local submaterials={}
        for slot=0,math.min(#entity:GetMaterials(),64)-1 do
            local material=entity:GetSubMaterial(slot)
            if material and material~="" and D.SafePath(material) then submaterials[#submaterials+1]={slot,material} end
        end
        if #submaterials>0 then definitions[index].submaterials=submaterials end
        if entity.CanDraw and not entity:CanDraw() then draw=false end
        if entity==vm.m_Rig then draw=false end
        states[index]=state(entity,view,draw,detailed and not merged)
        if recursive then
            for _,child in ipairs(entity:GetChildren()) do
                if child~=mask and IsValid(child) then add(child,index,not hideGun,true) end
            end
        end
        return index
    end
    add(vm,0,not hideGun,true)
    if weapon.ARC9 and istable(weapon.VModel) then
        for _, entity in ipairs(weapon.VModel) do
            if IsValid(entity) and not entity.IsAnimationProxy and not entity.hidden then
                add(entity,1,not hideGun,false)
            end
        end
    elseif weapon.ArcCW and istable(weapon.VM) then
        for _, element in SortedPairs(weapon.VM) do
            if not element.NoDraw then add(element.Model,1,not hideGun,false) end
        end
    elseif K.UsesExternalAttachmentModels(weapon) then
        local elements = weapon.GetStatRawL and weapon:GetStatRawL("ViewModelElements") or weapon.VElements
        for _, element in SortedPairs(istable(elements) and elements or {}) do
            if not element.hide and element.type == "Model" then
                add(element.curmodel or element.modelEnt,1,not hideGun,false)
            end
        end
    end
    if K.UsesExternalAttachmentModels(weapon) and #definitions > 1 and weapon.UseHands then
        local hands=ply:GetHands()
        if IsValid(hands) and hands:GetParent()==vm then add(hands,1,not hideGun,false) end
    end
    if sight then
        local lens=IsValid(mask) and mask or sight.m_ReticleWindow
        local index=add(lens,0,false,false)
        if index then definitions[index].mask=IsValid(mask) and 1 or 2 end
        -- Reflex sights without a separate window stencil their own housing.
        if not index and sight.Reticle and IsValid(sight.m_Model) then
            for i,node in ipairs(definitions) do
                if node.model==sight.m_Model:GetModel() then node.mask=2;break end
            end
        end
    end
    for _,rig in ipairs({offhand or {},knife or {}}) do
        if rig.Active and IsValid(rig.Model) then
            local parent=add(rig.Model,0,true,false)
            if parent then
                for _,key in ipairs({"Rig","Hands","Gloves"}) do add(rig[key],parent,key~="Rig",false) end
            end
        end
    end
    return definitions,states
end
local function optics(weapon)
    local sight=K.IsModernWarfareWeapon(weapon) and weapon.GetSight and weapon:GetSight()
    if not sight then return {} end
    local optic=sight.Optic or {}
    return {
        thermal=optic.Thermal==true,
        thermalStyle=optic.ThermalStyle=="iw7" and "iw7" or "classic",
        open=mwc_scopes and mwc_scopes.IsLensOpen(weapon,sight)==true or false,
        dual=mwc_scopes and mwc_scopes.DualBlend(weapon) or nil,
        overlay=mwc_scopes and mwc_scopes.Overlay2DFraction(weapon) or 0,
        outsideFov=weapon.Camera and weapon.Camera.DualFov or nil,
        quads=D.OpticQuads and D.OpticQuads(weapon) or {},
        materials=D.OpticMaterials and D.OpticMaterials(weapon) or {}
    }
end
function D.Record(ply,weapon,vm,view,frame,detailed)
    if CurTime()<(D.nextBones or 0)-.001 then return end
    local interval=detailed and .05 or .1
    D.nextBones=math.max(CurTime()-interval,D.nextBones or CurTime())+interval
    local nodes,states=parts(ply,weapon,vm,view,frame,detailed)
    if #nodes==0 then return end
    if not detailed and #nodes<2 then return end
    local definition={class=weapon:GetClass(),nodes=nodes,compact=not detailed}
    local key=util.TableToJSON(definition)
    local saved=definitionKeys[key]
    if not saved then
        saved=definition
        -- Frames retain their definition directly, so pruning this lookup never loses history.
        if table.Count(definitionKeys)>128 then definitionKeys={} end
        definitionKeys[key]=saved
    end
    head=head%D.MaxFrames+1
    local camera={}
    for i=3,10 do camera[#camera+1]=frame[i] end
    frames[head]={frame[1],saved,states,detailed and optics(weapon) or {},camera}
    count=math.min(count+1,D.MaxFrames)
end
local function owns(entity,ply)
    for _=1,5 do
        if not IsValid(entity) then return false end
        if entity==ply then return true end
        local owner=entity.GetStreakOwner and entity:GetStreakOwner() or entity:GetOwner()
        entity=IsValid(owner) and owner or entity:GetParent()
    end
    return false
end
function D.RecordAudio(event)
    audioHead=audioHead%audioCapacity+1
    audio[audioHead]=event
    audioCount=math.min(audioCount+1,audioCapacity)
end
function D.RecordNative(data)
    if data.GW4XReplayRecorded or not K.DetailedRecording() then return end
    local ply=LocalPlayer()
    if K.IsActive() or not IsValid(ply) or not ply:Alive() or not owns(data.Entity,ply) then return end
    if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return end
    local path=GW4X.Audio and GW4X.Audio.EffectiveSound(data.SoundName) or data.SoundName
    if not D.SafeSound(path) then return end
    data.GW4XReplayRecorded=true
    local pos=data.Pos or ply:EyePos()
    D.RecordAudio({CurTime(),path,math.Clamp(data.Volume or 1,0,1),math.Clamp(data.Pitch or 100,0,255),
        math.Clamp(data.Channel or 0,-1,255),math.Clamp(data.Flags or 0,0,65535),rounded(pos.x),rounded(pos.y),rounded(pos.z)})
end
hook.Add("EntityEmitSound","GW4X.Killcam.LocalSoundRecord",D.RecordNative)
local function make(first,last,detailed)
    local out={version=1,frames={},definitions={},audio={},hud=K.HUD and K.HUD.Slice(first,last) or {}}
    local indexes={}
    for i=1,count do
        local f=frames[(head-count+i-1)%D.MaxFrames+1]
        if f[1]>=first-.05 and f[1]<=last+.05 and (detailed or f[2].compact) then
            local id=indexes[f[2]]
            if not id then
                if #out.definitions>=128 then continue end
                id=#out.definitions+1
                out.definitions[id]=f[2]
                indexes[f[2]]=id
            end
            out.frames[#out.frames+1]={rounded(f[1]-first),id,f[3],f[4],f[5]}
        end
    end
    if not detailed then return out end
    for i=1,audioCount do
        local event=audio[(audioHead-audioCount+i-1)%audioCapacity+1]
        if event[1]>=first and event[1]<=last then
            local copy=table.Copy(event);copy[1]=rounded(copy[1]-first)
            out.audio[#out.audio+1]=copy
            if #out.audio==1024 then break end
        end
    end
    return out
end
local requested={}
net.Receive(D.RequestName,function()
    local token,first,last=net.ReadUInt(16),net.ReadFloat(),net.ReadFloat()
    local victim,model=net.ReadUInt(13),net.ReadString()
    local now=CurTime()
    if last-first<0 or last-first>10 or first<now-11 or last>now+3 or requested[token] then return end
    requested[token]=now
    local detailed=K.DetailedRecording()
    local world=detailed and D.WorldHistory and D.WorldHistory(victim,model)
    timer.Simple(math.max(0,last-now)+.08,function()
        if requested[token]~=now then return end
        -- The complete POV and corpse pose are available after the post-roll.
        local data=make(first,last,detailed)
        if world and D.WorldSlice then data.world=D.WorldSlice(world,first,last) end
        local packed=D.Pack(data)
        -- Preserve the first-person rig when a very detailed victim model would
        -- otherwise exceed the existing transport budget. Keep the final pose.
        while not packed and data.world and #data.world.frames>24 do
            local frames=data.world.frames
            local reduced={}
            for i=1,#frames-1,2 do reduced[#reduced+1]=frames[i] end
            reduced[#reduced+1]=frames[#frames]
            data.world.frames=reduced
            packed=D.Pack(data)
        end
        if not packed and data.world then data.world=nil;packed=D.Pack(data) end
        if packed and #packed>192*1024 or not packed then
            -- Keep the rendered parts, attachment materials, optics, and animation cycles for remote clients.
            -- Large rigs can fall back to sequence playback when per-bone poses exceed the network budget.
            for _,frame in ipairs(data.frames) do
                local nodes={}
                for i,state in ipairs(frame[3]) do
                    local copy={unpack(state)}
                    copy[12]={}
                    nodes[i]=copy
                end
                frame[3]=nodes
            end
            packed=D.Pack(data)
        end
        if packed then D.Send(D.UploadName,token,1,packed) end
    end)
end)
timer.Create("GW4X.Killcam.DetailExpiry",5,0,function()
    for token,stamp in pairs(requested) do if CurTime()-stamp>15 then requested[token]=nil end end
end)
hook.Add("PostCleanupMap","GW4X.Killcam.ClearDetailRecording",function()
    frames,audio,definitionKeys,requested={},{},{},{}
    head,count,audioHead,audioCount=0,0,0,0
end)

