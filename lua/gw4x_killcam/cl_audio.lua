-- MWC's alias mixer plays resolved samples through BASS, outside EntityEmitSound.
-- Observe the loaded channel after the mixer applies its actual random pitch/volume.
local K=GW4X.Killcam
local D=K.Detail
local tracked,files={},{}
local catalogs={}
local serial=0
local function path(value) return isstring(value) and value:gsub("^sound/","") or "" end
local function indexAliases()
    for _,aliases in pairs({mwc_iw4_sound and mwc_iw4_sound.ALIASES or false,
        IW4 and IW4.SOUND_ALIASES or false}) do
        if istable(aliases) and not catalogs[aliases] then
            catalogs[aliases]=true
            for _,alias in pairs(aliases) do
                if istable(alias) then
                    for _,entry in ipairs(alias) do
                        if istable(entry) and D.SafeSound(entry[1]) then files[path(entry[1])]={loop=alias.Loop==true} end
                    end
                end
            end
        end
    end
end
local function record(item,flags)
    if not D.RecordAudio or K.IsActive() or not K.DetailedRecording() then return end
    local ply=LocalPlayer()
    if not IsValid(ply) or not ply:Alive() then return end
    if GW4X.MenuScene and GW4X.MenuScene.IsActive() then return end
    D.RecordAudio({CurTime(),item.path,item.volume,item.pitch,0,flags or 0,
        item.pos.x,item.pos.y,item.pos.z,item.loop,item.id,item.spatial})
end
local bridge
local function install()
    indexAliases()
    if sound.PlayFile==bridge then return end
    local previous=sound.PlayFile
    bridge=function(filename,flags,callback)
        local sample=path(filename)
        local entry=files[sample]
        if not entry then return previous(filename,flags,callback) end
        if K.IsActive() and not D.PlayingAudioEvent then
            if callback then timer.Simple(0,function()callback(nil,0,"Live audio muted during replay")end) end
            return
        end
        if D.PlayingAudioEvent or sample=="iw4/mw2/misc/mp_hit_indication_3c.wav" then return previous(filename,flags,callback) end
        if not K.DetailedRecording() then return previous(filename,flags,callback) end
        return previous(filename,flags,function(channel,...)
            if callback then callback(channel,...) end
            if not IsValid(channel) or channel:GetState()~=GMOD_CHANNEL_PLAYING then return end
            serial=serial%65535+1
            local item={channel=channel,path=sample,loop=entry.loop,id=serial,
                spatial=channel:Get3DEnabled(),pos=channel:GetPos() or EyePos(),
                volume=math.Clamp(channel:GetVolume(),0,1),pitch=math.Clamp(channel:GetPlaybackRate()*100,1,255),
                next=CurTime()+.1,born=CurTime()}
            tracked[#tracked+1]=item
            record(item,0)
        end)
    end
    sound.PlayFile=bridge
end
timer.Simple(0,install)
hook.Add("InitPostEntity","GW4X.Killcam.AliasAudio",install)
hook.Add("OnReloaded","GW4X.Killcam.AliasAudio",install)
timer.Create("GW4X.Killcam.AliasIndex",1,0,indexAliases)
hook.Add("Think","GW4X.Killcam.RecordAliasChannels",function()
    if not K.DetailedRecording() then tracked={};return end
    for i=#tracked,1,-1 do
        local item=tracked[i]
        local channel=item.channel
        if not IsValid(channel) or channel:GetState()==GMOD_CHANNEL_STOPPED then
            record(item,SND_STOP or 4)
            table.remove(tracked,i)
        elseif CurTime()>=item.next then
            item.next=CurTime()+.1
            local volume=math.Clamp(channel:GetVolume(),0,1)
            local pitch=math.Clamp(channel:GetPlaybackRate()*100,1,255)
            local position=channel:GetPos() or item.pos
            if math.abs(volume-item.volume)>.01 or math.abs(pitch-item.pitch)>.5
                or position:DistToSqr(item.pos)>16 then
                item.volume,item.pitch,item.pos=volume,pitch,position
                record(item,bit.bor(SND_CHANGE_VOL or 1,SND_CHANGE_PITCH or 2))
            end
        end
    end
end)
hook.Add("GW4XKillcamChanged","GW4X.Killcam.StopLiveAliases",function(active)
    if not active then return end
    for _,item in ipairs(tracked) do if IsValid(item.channel) then item.channel:Stop() end end
    tracked={}
end)
function D.ReleaseChannels(s)
    for _,item in pairs(s.detailChannels or {}) do
        item.cancelled=true
        if IsValid(item.channel) then item.channel:Stop() end
    end
    s.detailChannels={}
end
local function adjust(item,event,speed)
    item.volume,item.pitch,item.pos=event[3],event[4],Vector(event[7],event[8],event[9])
    local channel=item.channel
    if not IsValid(channel) then return end
    channel:SetVolume(item.volume)
    channel:SetPlaybackRate(item.pitch/100*speed)
    if channel:Get3DEnabled() then channel:SetPos(item.pos) end
end
function D.PlayChannel(s,event,clock,speed)
    s.detailChannels=s.detailChannels or {}
    local key=event[11]
    local item=s.detailChannels[key]
    if bit.band(event[6],SND_STOP or 4)~=0 then
        if item then item.cancelled=true;if IsValid(item.channel) then item.channel:Stop() end end
        s.detailChannels[key]=nil
        return
    end
    if item and bit.band(event[6],3)~=0 then adjust(item,event,speed);return end
    if item then item.cancelled=true;if IsValid(item.channel) then item.channel:Stop() end end
    -- A change event whose start predates the clip cannot establish a sample offset.
    if bit.band(event[6],3)~=0 then return end
    item={volume=event[3],pitch=event[4],pos=Vector(event[7],event[8],event[9]),start=event[1],loop=event[10]}
    s.detailChannels[key]=item
    local function loaded(channel,code,message,spatial)
        if not IsValid(channel) then
            if spatial and not item.cancelled and K.GetSession()==s then
                -- BASS rejects some stereo/looping WAVs in 3D mode. Preserve
                -- the captured volume in a centred channel instead of silence.
                D.AudioCall(sound.PlayFile,"sound/"..event[2],"noplay noblock",function(ch,err,why)loaded(ch,err,why,false)end)
                return
            end
            item.failed=true
            if not item.cancelled and K.GetSession()==s then
                ErrorNoHalt("[GW4X] Replay sample "..event[2]..": "..tostring(message or code).."\n")
            end
            return
        end
        if item.cancelled or K.GetSession()~=s then channel:Stop();return end
        item.channel=channel
        channel:EnableLooping(event[10])
        if channel:Get3DEnabled() then channel:Set3DFadeDistance(1000000,2000000);channel:SetPos(item.pos) end
        local elapsed=math.max(0,s.clock+K.DetailLead-s.clip.death-item.start)*item.pitch/100
        local length=channel:GetLength()
        if length>0 then
            if not event[10] and elapsed>=length then channel:Stop();return end
            channel:SetTime(event[10] and elapsed%length or elapsed)
        end
        channel:SetVolume(item.volume)
        channel:SetPlaybackRate(item.pitch/100*K.Speed(s.clock,s.clip.death,s.clip.final))
        channel:Play()
        if s.audioPaused then channel:Pause() end
    end
    D.AudioCall(sound.PlayFile,"sound/"..event[2],event[12] and "3d noplay noblock" or "noplay noblock",
        function(channel,code,message)loaded(channel,code,message,event[12])end)
end
function D.PauseAudio(s,paused)
    if s.audioPaused==paused then return end
    s.audioPaused=paused
    for _,item in pairs(s.detailChannels or {}) do
        if IsValid(item.channel) then
            if paused then item.channel:Pause() else item.channel:Play() end
        end
    end
    for _,item in pairs(s.detailSounds or {}) do D.AudioCall(item.patch.ChangeVolume,item.patch,paused and 0 or item.volume or 1,0) end
    for _,patch in ipairs(s.sounds or {}) do D.AudioCall(patch.ChangeVolume,patch,paused and 0 or .7,0) end
end
function D.UpdateChannels(s,clock,speed)
    for key,item in pairs(s.detailChannels or {}) do
        if IsValid(item.channel) then
            if item.channel:GetState()==GMOD_CHANNEL_STOPPED then s.detailChannels[key]=nil
            else item.channel:SetPlaybackRate(item.pitch/100*speed) end
        end
    end
end
-- Seek ongoing loops at the beginning of the shorter ordinary clip or a late
-- detail revision. Earlier one-shots are deliberately not replayed in a burst.
function D.SeedChannels(s,events)
    local clock=s.clock+K.DetailLead-s.clip.death
    local loops={}
    for _,event in ipairs(events) do
        if event[1]>clock then break end
        if #event==12 and event[10] then
            local id=event[11]
            if bit.band(event[6],SND_STOP or 4)~=0 then loops[id]=nil
            elseif bit.band(event[6],3)==0 then loops[id]=table.Copy(event)
            elseif loops[id] then
                local loop=loops[id]
                loop[3],loop[4]=event[3],event[4]
                loop[7],loop[8],loop[9]=event[7],event[8],event[9]
            end
        end
    end
    for id,item in pairs(s.detailChannels or {}) do
        if item.loop and not loops[id] then
            item.cancelled=true
            if IsValid(item.channel) then item.channel:Stop() end
            s.detailChannels[id]=nil
        end
    end
    for id,event in pairs(loops) do
        if not s.detailChannels or not s.detailChannels[id] then
            D.PlayChannel(s,event,clock,K.Speed(s.clock,s.clip.death,s.clip.final))
        end
    end
end
