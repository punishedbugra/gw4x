local K=GW4X.Killcam
if K.Stop then K.Stop()end -- Release the previous file's closures before hot reload.
local session
local pendingClip
local allowed=CreateClientConVar("gw4x_killcam_client","1",true,true,"Show ordinary GW4X killcams.")
local hidden=setmetatable({},{__mode="k"})
local victimMarker=Material("mw2/icons/killcamindicator_english.png","smooth")
local copycatIcon=Material("gw4x_loadout/deathstreaks/cardicon_copycat.png","smooth")
local function inMenu()
 local scene=GW4X.MenuScene
 local menu=GW4X.CODPauseMenu
 return scene and scene.IsActive and scene.IsActive()or menu and menu.IsOpen and menu.IsOpen()
end
local function copycatKeyDown()
 return input.IsKeyDown(KEY_1) or input.IsKeyDown(KEY_2)
end
local function text(value,...)
 if GW4X.Text then return GW4X.Text(value,...)end
 return select("#",...)>0 and string.format(value,...)or value
end
local function validModel(path)
 return isstring(path)and string.StartWith(path,"models/")and #path<192 and util.IsValidModel(path)
end
local function model(path)
 if not validModel(path)then return end
 local ent=ClientsideModel(path,RENDERGROUP_OPAQUE)
 if IsValid(ent)then ent:SetNoDraw(true);ent.GW4XReplayActor=true;return ent end
end
local function stopSounds()
 if not session then return end
 for _,patch in ipairs(session.sounds or{})do patch:Stop()end
end
function K.IsActive()return session~=nil or pendingClip~=nil end
function K.GetSession()return session end
function K.ProjectileActive(s)
 s=s or session
 if not s then return end
 local actor=s.clip.projectile and s.actors[s.clip.projectile]
 if actor and actor.a and actor.record.frames[1] and s.clock>=actor.record.frames[1][1] then return actor end
end
local function removeParts(actor)
 for _, part in ipairs(actor.parts or {}) do
  if IsValid(part) then part:Remove() end
 end
 actor.parts = {}
end

local function addPart(actor, definition)
 local vm = actor.viewmodel
 if not IsValid(vm) then return end
 local part = model(definition.model)
 if not IsValid(part) then return end
 actor.parts[#actor.parts+1] = part
 local mount = definition.mount
 if mount then
  local bone = vm:LookupBone(mount[1])
  if not bone then part:Remove() return end
  part:FollowBone(vm, bone)
  part:SetLocalPos(Vector(mount[2], mount[3], mount[4]))
  part:SetLocalAngles(Angle(mount[5], mount[6], mount[7]))
 else
  part:SetParent(vm)
  part:AddEffects(EF_BONEMERGE)
 end
 part:SetSkin(definition.skin or 0)
 if definition.body then part:SetBodyGroups(definition.body) end
end

local function samplePOV(clock)
 local frames = session.clip.pov
 if not frames or #frames < 2 or clock < frames[1][1] or clock > frames[#frames][1] + 0.10 then return end
 local a, b, fraction = K.Sample(frames, clock)
 if b[1] - a[1] > 0.18 then return end
 if a[2] ~= b[2] then b, fraction = a, 0 end
 return a, b, fraction
end

local function anglesBetween(a, b, i, t)
 return LerpAngle(t, Angle(a[i], a[i+1], a[i+2]), Angle(b[i], b[i+1], b[i+2]))
end

local function positionBetween(a, b, i, t)
 return Vector(Lerp(t,a[i],b[i]), Lerp(t,a[i+1],b[i+1]), Lerp(t,a[i+2],b[i+2]))
end

function K.Stop()
 local wasPending=pendingClip~=nil
 pendingClip=nil
 if not session then if wasPending then hook.Run("GW4XKillcamChanged",false)end;return end
 stopSounds()
 if K.Detail then K.Detail.Release(session) end
 for _,actor in pairs(session.actors)do
  removeParts(actor)
  for _,key in ipairs({"entity","weapon","viewmodel","ragdoll"})do if IsValid(actor[key])then actor[key]:Remove()end end
 end
 for entity,noDraw in pairs(hidden)do if IsValid(entity)then entity:SetNoDraw(noDraw)end end
 hidden=setmetatable({},{__mode="k"})
 session=nil
 GW4X.UpdateLivePresentation()
 hook.Run("GW4XKillcamChanged",false)
end
local function skip()
 local clip=session and session.clip or pendingClip and pendingClip.clip
 if not clip or clip.final then return end
 net.Start("GW4X_KillcamSkip");net.WriteUInt(clip.id,16);net.SendToServer()
 K.Stop()
end
local function playbackReady(clip,done)
 net.Start("GW4X_KillcamReady");net.WriteUInt(clip.id,16);net.WriteBool(clip.final);net.WriteBool(done);net.SendToServer()
end
local function validPOV(track, duration)
 if not istable(track) or #track < 2 or #track > K.POV.capacity then return false end
 local previous = -0.1
 for _, f in ipairs(track) do
  if not istable(f) or not isstring(f[2]) or not istable(f[20]) or #f[20] > 16
     or not isstring(f[22]) or #f[22] > 31 or f[22]:find("[^0-9a-z]") then return false end
  for i = 1, 24 do
   if i ~= 2 and i ~= 20 and i ~= 22 and i ~= 23 then
    local n = f[i]
    if not isnumber(n) or n ~= n or math.abs(n) > 1000000 then return false end
   end
  end
  if f[1] <= previous or f[1] > duration + 0.06 or f[9] <= 0 or f[10] <= 0 then return false end
  for _, p in ipairs(f[20]) do if not isnumber(p) or p < 0 or p > 255 then return false end end
  previous = f[1]
 end
 return true
end

local function validate(clip)
 if not istable(clip)or not isnumber(clip.id)or not istable(clip.actors)or #clip.actors>K.MaxActors then return false end
 if not isnumber(clip.length)or clip.length<=0 or clip.length>15 or not isnumber(clip.death)then return false end
 if clip.hits then
  if not istable(clip.hits) or #clip.hits>128 then return false end
  local previous=-1
  for _,hit in ipairs(clip.hits) do
   local stamp = istable(hit) and hit[1] or hit
   if not isnumber(stamp) or stamp~=stamp or stamp<previous or stamp>clip.length then return false end
   if istable(hit) and hit[2]~=0 and hit[2]~=1 and hit[2]~=2 then return false end
   previous=stamp
  end
 end
 if clip.pov and not validPOV(clip.pov, clip.length) then clip.pov=nil end
 local attacker,victim=false,false
 for _,actor in ipairs(clip.actors)do
  if not istable(actor)or not istable(actor.frames)or #actor.frames>K.History+1 then return false end
  for _,frame in ipairs(actor.frames)do
   if not istable(frame)or #frame<18 then return false end
   for _,index in ipairs({1,2,3,4,5,6,7,8,9,10,11,12,13,15,16,17,18})do
    if not isnumber(frame[index])or frame[index]~=frame[index]or math.abs(frame[index])>10000000 then return false end
   end
   if not isstring(frame[14])then return false end
  end
  attacker=attacker or actor.id==clip.attacker;victim=victim or actor.id==clip.victim
 end
 return attacker and victim
end
local function begin(clip,update,bypassWait)
 if not validate(clip)then return end
 if pendingClip and pendingClip.clip.id==clip.id and update then pendingClip.clip=clip;return end
 if session and session.clip.id==clip.id and session.clip.final==clip.final and update then
  session.clip=clip
  for _,record in ipairs(clip.actors)do if session.actors[record.id]then session.actors[record.id].record=record end end
  return
 end
 if update then return end
 local delay=math.max(0,(clip.startAt or CurTime())-CurTime())
 local needsPOV=clip.detailExpected and K.Detail and not K.Detail.Has(clip.id)
 if needsPOV then delay=math.max(delay,K.DetailWait) end
 if not bypassWait and delay>0 then
  K.Stop()
  local startIn=math.max(0,(clip.startAt or CurTime())-CurTime())
  pendingClip={clip=clip,expires=RealTime()+delay,start=RealTime()+startIn}
  RunConsoleCommand("-showscores")
  hook.Run("GW4XKillcamChanged",true)
  return
 end
 K.Stop()
 if not clip.final and not allowed:GetBool()then
  timer.Simple(0.55,function()net.Start("GW4X_KillcamSkip");net.WriteUInt(clip.id,16);net.SendToServer()end);return
 end
 local actors={}
 for _,record in ipairs(clip.actors)do
  local entity=model(record.model)
  if not entity and not record.projectile then entity=model("models/player/kleiner.mdl")end
  if entity then
   entity:SetSkin(record.skin or 0);entity:SetBodyGroups(record.body or "00000000")
  end
  actors[record.id]={entity=entity,record=record}
 end
 session={clip=clip,actors=actors,clock=0,started=RealTime(),last=RealTime(),shot=1,sounds={},weaponClass="",
  copycatHeld=copycatKeyDown()}
 playbackReady(clip,false)
 if K.Detail then K.Detail.Bind(session) end
 GW4X.UpdateLivePresentation()
 RunConsoleCommand("-showscores")
 hook.Run("GW4XKillcamChanged",true)
end
function K.DetailReady(token)
 if pendingClip and pendingClip.clip.id==token and RealTime()>=pendingClip.start then begin(pendingClip.clip,false,true) end
end
net.Receive("GW4X_KillcamClip",function()
 local update,length=net.ReadBool(),net.ReadUInt(16)
 if length<1 or length>K.MaxPacket then return end
 local raw=util.Decompress(net.ReadData(length),K.MaxDecoded)
 if not raw or #raw>K.MaxDecoded then return end
 local clip=util.JSONToTable(raw)
 local ok,err=xpcall(function()begin(clip,update)end,debug.traceback)
 if not ok then K.Stop();ErrorNoHalt("[GW4X] Killcam: "..tostring(err).."\n")end
end)
net.Receive("GW4X_KillcamEnd",function()
 local token=net.ReadUInt(16)
 if session and session.clip.id==token or pendingClip and pendingClip.clip.id==token then K.Stop()end
end)
local function pose(actor,clock)
 local a,b,t=K.Sample(actor.record.frames,clock)
 if not a then return end
 actor.a,actor.b,actor.fraction=a,b,t
 actor.position=K.Position(a,b,t,false)
 actor.angles=LerpAngle(t,Angle(0,a[5],0),Angle(0,b[5],0))
 if actor.record.projectile then actor.angles=LerpAngle(t,Angle(a[11],a[12],0),Angle(b[11],b[12],0))end
 if not IsValid(actor.entity)then return end
 if actor.died then
  -- Keep the last corpse pose across a missing/late sample; never rebuild its
  -- living server sequence and briefly stand the body back up.
  if actor.recordedCorpse and K.ApplyActorDetail then K.ApplyActorDetail(session,actor) end
  return
 end
 actor.entity.GW4XWorldPose=nil
 actor.entity:SetPos(actor.position);actor.entity:SetAngles(actor.angles)
 if actor.entity:GetSequence()~=a[6]then actor.entity:ResetSequence(a[6])end
 local cycle=b[7]
 if a[6]~=b[6] then cycle=a[7]
 elseif cycle<a[7]-0.5 then cycle=cycle+1 end
 actor.entity:SetCycle(Lerp(t,a[7],cycle)%1);actor.entity:SetPlaybackRate(0)
 for i,parameter in ipairs(actor.record.poses or{})do
  local value=Lerp(t,a[18+i]or 0.5,b[18+i]or 0.5)
  actor.entity:SetPoseParameter(parameter[1],Lerp(value,parameter[2],parameter[3]))
 end
 actor.entity:InvalidateBoneCache()
 if not (K.ApplyActorDetail and K.ApplyActorDetail(session,actor)) then actor.entity:SetupBones() end
 local class = a[14]
 if actor.record.id == session.clip.attacker and session.povA then class = session.povA[2] end
 local definition=(actor.record.weapons or {})[class] or {}
 if actor.weaponClass~=class or actor.weaponRevision~=definition.revision then
  actor.viewBody=nil
  actor.weaponClass=class
  actor.weaponRevision=definition.revision
  removeParts(actor)
  if IsValid(actor.weapon)then actor.weapon:Remove()end
  if IsValid(actor.viewmodel)then actor.viewmodel:Remove()end
  actor.weapon=model(definition.world)
  if actor.record.id==session.clip.attacker then
   actor.viewmodel=model(definition.view)
   if IsValid(actor.viewmodel)then
    actor.viewmodel:SetSkin(definition.viewSkin or 0)
    actor.viewmodel:SetBodyGroups(definition.viewBody or "00000000")
    if actor.record.hands then addPart(actor, actor.record.hands) end
    for _, part in ipairs(definition.parts or {}) do addPart(actor, part) end
   end
  end
  if IsValid(actor.weapon)then
   actor.weapon:SetParent(actor.entity)
   actor.weapon:AddEffects(EF_BONEMERGE)
  end
 end
 if actor.record.id==session.clip.victim and clock>=session.clip.death and not actor.died then
  actor.died=true
  if actor.recordedCorpse then return end
  -- Snapshot the evaluated skeleton before creating fallback physics. The
  -- engine alone can otherwise initialize an undrawn client model in bind pose.
  local matrices={}
  for bone=0,actor.entity:GetBoneCount()-1 do matrices[bone]=actor.entity:GetBoneMatrix(bone) end
  actor.ragdoll=actor.entity:BecomeRagdollOnClient()
  if IsValid(actor.ragdoll)then
   actor.ragdoll.GW4XReplayActor=true
   actor.ragdoll:SetSkin(actor.record.skin or 0);actor.ragdoll:SetBodyGroups(actor.record.body or "00000000")
   actor.ragdoll:SetNoDraw(true)
   local frames=actor.record.frames
   local first,last=frames[math.max(1,#frames-1)],frames[#frames]
   local velocity=Vector(last[2]-first[2],last[3]-first[3],last[4]-first[4])/math.max(.025,last[1]-first[1])
   for index=0,actor.ragdoll:GetPhysicsObjectCount()-1 do
    local physics=actor.ragdoll:GetPhysicsObjectNum(index)
    local matrix=matrices[actor.ragdoll:TranslatePhysBoneToBone(index)]
    if IsValid(physics) and matrix then
     physics:SetPos(matrix:GetTranslation());physics:SetAngles(matrix:GetAngles())
     physics:SetVelocity(velocity);physics:Wake()
    end
   end
   local force=actor.record.deathForce
   local physics=actor.ragdoll:GetPhysicsObject()
   if force and IsValid(physics) then
    local push=Vector(force[1],force[2],force[3])
    if push:Length()>12000 then push=push:GetNormalized()*12000 end
    physics:ApplyForceCenter(push)
   end
  end
 end
end
local function shotSound(shot)
 local actor=session.actors[session.clip.attacker]
 if not actor then return end
 local definition=(actor.record.weapons or{})[shot[2]]or{}
 local path=shot[3] and definition.adsSound or definition.sound
 if not isstring(path)or path==""or not IsValid(actor.entity)then return end
 if GW4X.FlareAudio and GW4X.FlareAudio.IsFlareLoop(path)then return end
 local covered=K.Detail and K.Detail.CoversShot and K.Detail.CoversShot(session,shot[1],path)
 local patch=not covered and CreateSound(game.GetWorld(),path)
 if patch then
  patch:SetSoundLevel(0)
  K.Detail.AudioCall(patch.PlayEx,patch,0.7,math.Clamp(K.Speed(session.clock,session.clip.death,session.clip.final)*100,25,100))
  session.sounds[#session.sounds+1]=patch
 end
 local detailRoot=session.detailModels and session.detailModels[1]
 local muzzleModel = IsValid(detailRoot) and detailRoot or IsValid(actor.viewmodel) and actor.viewmodel or actor.weapon
 local muzzle=shot[4] and "muzzle_le" or "muzzle"
 local attachment=IsValid(muzzleModel)and muzzleModel:LookupAttachment(muzzle)or 0
 if attachment and attachment>0 then
  if definition.flash and CoD_MW2FX and CoD_MW2FX.PlayOnEntity then
   CoD_MW2FX.PlayOnEntity(definition.flash,muzzleModel,muzzle,true)
  else
   local effect=EffectData();effect:SetEntity(muzzleModel);effect:SetAttachment(attachment)
   util.Effect("MuzzleFlash",effect)
  end
 end
end
hook.Add("Think","GW4X.Killcam.Playback",function()
 if pendingClip and (RealTime()>=pendingClip.expires or RealTime()>=pendingClip.start
  and K.Detail and K.Detail.Has(pendingClip.clip.id)) then begin(pendingClip.clip,false,true) end
 if not session then return end
 local now=RealTime();local elapsed=math.max(0,now-session.last);session.last=now
 if K.Detail and K.Detail.PauseAudio then K.Detail.PauseAudio(session,inMenu() and true or false) end
 local copycatPressed=copycatKeyDown()
 local copycatEdge=copycatPressed and not session.copycatHeld
 session.copycatHeld=copycatPressed
 if inMenu()then return end
 if session.clip.copycat and copycatEdge and not session.copyRequested
  and not gui.IsGameUIVisible() and not IsValid(vgui.GetKeyboardFocus()) then
  session.copyRequested=true
  net.Start("GW4X_KillcamCopycat");net.WriteUInt(session.clip.id,16);net.SendToServer()
 end
 session.played=(session.played or 0)+elapsed
 session.clock=K.Clock(session.played,session.clip.death,session.clip.final)
 if session.played>=K.Duration(session.clip.death,session.clip.final) then
  local final=session.clip.final
  if final then playbackReady(session.clip,true);K.Stop()else skip()end
  return
 end
 local ok,err=xpcall(function()
  session.povA, session.povB, session.povT = samplePOV(session.clock)
  if K.Detail then K.Detail.Bind(session) end
  for _,actor in pairs(session.actors)do pose(actor,session.clock)end
  if K.Detail then K.Detail.Audio(session) end
  local shots=session.clip.shots or{}
  while shots[session.shot]and shots[session.shot][1]<=session.clock do
   shotSound(shots[session.shot]);session.shot=session.shot+1
  end
  local hits=session.clip.hits or {}
  session.hit=session.hit or 1
  while hits[session.hit] do
   local hit=hits[session.hit]
   local stamp=istable(hit) and hit[1] or hit
   if stamp>session.clock then break end
   session.lastHit, session.hitFeedback=stamp,istable(hit) and hit[2] or 0
   if session.clock-stamp<=.2 and CoDHUD.PlayHitmarkerSound then CoDHUD.PlayHitmarkerSound(true) end
   session.hit=session.hit+1
  end
 end,debug.traceback)
 if not ok then K.Stop();ErrorNoHalt("[GW4X] Killcam playback: "..tostring(err).."\n")end
end)
-- While dead, the key bound to Use skips the killcam, or respawns once it is over. Read the key directly:
-- another addon's PlayerBindPress hook can swallow "+use" before ours runs.
local useDown=false
hook.Add("Think","GW4X.Killcam.UseKey",function()
 local ply=LocalPlayer()
 local code=input.GetKeyCode(input.LookupBinding("+use") or "e")
 local down=IsValid(ply) and not ply:Alive() and code and code>0 and input.IsButtonDown(code)
  and not IsValid(vgui.GetKeyboardFocus()) and not gui.IsGameUIVisible()
 if down and not useDown then
  local clip=session and session.clip or pendingClip and pendingClip.clip
  if clip then skip()
  elseif not IsValid(ply:GetNW2Entity("GW4X_StreakView")) then net.Start("GW4X_KillcamSkip");net.WriteUInt(0,16);net.SendToServer() end
 end
 useDown=down
end)
hook.Add("PlayerBindPress","GW4X.Killcam.Skip",function(_,bind,pressed)
 local clip=session and session.clip or pendingClip and pendingClip.clip
 if clip and not clip.final and pressed and bind=="+use" then skip();return true end
end)
net.Receive("GW4X_KillcamCopycatApplied",function()
 local id=net.ReadUInt(16)
 if not session or session.clip.id~=id then return end
 session.copied=true
 hook.Run("GW4XCopycatUsed")
end)
hook.Add("PrePlayerDraw","GW4X.Killcam.HidePlayers",function()if session then return true end end)
local function hideWorldEntity(entity)
 if not IsValid(entity)or entity.GW4XReplayActor or hidden[entity]~=nil then return end
 hidden[entity]=entity:GetNoDraw();entity:SetNoDraw(true)
end
local function hideCorpse(entity)
 if not session or not IsValid(entity) or entity.GW4XReplayActor then return end
 local class=entity:GetClass()
 if class=="hl2mp_ragdoll" or class=="C_ClientRagdoll" or class=="prop_ragdoll" and entity:GetNW2Bool("GW4X_PersistentCorpse",false) then hideWorldEntity(entity)
 elseif class=="prop_ragdoll" then
  for _,actor in pairs(session.actors) do
   if entity:GetModel()==actor.record.model then hideWorldEntity(entity);break end
  end
 end
end
hook.Add("CreateClientsideRagdoll","GW4X.Killcam.HideLiveCorpse",function(_,ragdoll)hideCorpse(ragdoll)end)
hook.Add("OnEntityCreated","GW4X.Killcam.HideNewCorpse",function(entity)
 if not session then return end
 local class=entity:GetClass()
 if class=="prop_ragdoll" or class=="hl2mp_ragdoll" or class=="C_ClientRagdoll" then
  timer.Simple(0,function()hideCorpse(entity)end)
 end
end)
hook.Add("PreDrawOpaqueRenderables","GW4X.Killcam.HideLiveActors",function(_,sky)
 if not session or sky then return end
 for _,actor in pairs(session.actors)do
  local entity=Entity(actor.record.entity or -1)
  if IsValid(entity)and not entity:IsPlayer()and entity:GetModel()==actor.record.model and entity:GetClass()==actor.record.class then hideWorldEntity(entity)end
 end
 if not session.nextCorpseScan or RealTime()>=session.nextCorpseScan then
  session.nextCorpseScan=RealTime()+.5
  for _,ply in player.Iterator() do hideWorldEntity(ply:GetRagdollEntity()) end
  for _,entity in ipairs(ents.FindByClass("prop_ragdoll")) do hideCorpse(entity) end
 end
end)
local function view()
 if not session then return end
 local projectile=K.ProjectileActive(session)
 if projectile then
  local frames=projectile.record.frames
  local a,b=projectile.a,projectile.b
  if a==b and #frames>1 then a,b=frames[math.max(1,#frames-1)],frames[#frames] end
  local direction=Vector(b[2]-a[2],b[3]-a[3],b[4]-a[4])
  if direction:LengthSqr()>.01 then
   direction:Normalize();session.projectileDirection=direction
  else direction=session.projectileDirection or projectile.angles:Forward() end
  local victim=session.actors[session.clip.victim]
  local target=victim and victim.position+Vector(0,0,38) or projectile.position+direction*128
  if victim and session.clock>=session.clip.death then
   if victim.corpsePosition then target=victim.corpsePosition
   elseif IsValid(victim.ragdoll) then
    local physics=victim.ragdoll:GetPhysicsObject()
    if IsValid(physics) then target=physics:GetPos() end
   end
  end
  local wanted=projectile.position-direction*65+Vector(0,0,18)
  local trace=util.TraceHull({start=projectile.position,endpos=wanted,mins=Vector(-3,-3,-3),
   maxs=Vector(3,3,3),mask=MASK_SOLID_BRUSHONLY})
  local origin=trace.Hit and trace.HitPos+trace.HitNormal*4 or wanted
  local turn=math.Clamp((session.clock-session.clip.death+.25)/.25,0,1)
  local angle=LerpAngle(turn,direction:Angle(),(target-origin):Angle())
  return {origin=origin,angles=angle,fov=75,drawviewer=false}
 end
 if K.Detail then
  local camera=K.Detail.Camera(session)
  if camera then return camera end
 end
 local actor=session.actors[session.clip.attacker]
 if not actor or not actor.a then return end
 local a, b, t = session.povA, session.povB, session.povT
 if a then
  return {origin=positionBetween(a,b,3,t), angles=anglesBetween(a,b,6,t), fov=Lerp(t,a[9],b[9]), drawviewer=false}
 end
 return {origin=K.Position(actor.a,actor.b,actor.fraction,true),
  angles=LerpAngle(actor.fraction,Angle(actor.a[11],actor.a[12],0),Angle(actor.b[11],actor.b[12],0)),
  fov=Lerp(actor.fraction,actor.a[17],actor.b[17]),drawviewer=false}
end
hook.Add("CalcView","GW4X.Killcam.View",view)
hook.Add("PreDrawViewModel","GW4X.Killcam.HideVictimWeapon",function()if session then return true end end)
hook.Add("PostDrawOpaqueRenderables","GW4X.Killcam.DrawActors",function(depth,sky)
 if not session or sky or depth then return end
 for _,actor in pairs(session.actors)do
  local visible=actor.record.id~=session.clip.attacker or K.ProjectileActive(session)
  local born=not actor.record.projectile or actor.a and session.clock>=actor.record.frames[1][1]
  local impacted=actor.record.projectile and session.clock>=session.clip.death
  if visible and born and not impacted then
   if IsValid(actor.entity) and (not actor.died or actor.recordedCorpse) then actor.entity:DrawModel() end
   if IsValid(actor.weapon) and not actor.died then actor.weapon:DrawModel() end
  end
  if IsValid(actor.ragdoll) then actor.ragdoll:DrawModel() end
 end
end)
hook.Add("PostDrawTranslucentRenderables","GW4X.Killcam.DrawWeapon",function(depth,sky)
 if not session or depth or sky or (K.Detail and K.Detail.RenderingWorld) then return end
 if K.ProjectileActive(session) then return end
 local actor=session.actors[session.clip.attacker]
 if K.Detail and K.Detail.Draw(session) then return end
 local camera=view()
 if not camera or not actor or not actor.a or not IsValid(actor.viewmodel) then return end
 local definition=(actor.record.weapons or{})[actor.weaponClass]or{}
 local a, b, t = session.povA, session.povB, session.povT
 if a and a[23] then return end
 local gunFov = a and Lerp(t,a[10],b[10]) or definition.fov or 65
 cam.Start3D(camera.origin,camera.angles,K.POV.FovAtAspect(gunFov,4/3,ScrW()/ScrH()),0,0,ScrW(),ScrH(),1,32768)
 render.DepthRange(0,0.1)
 local ok,err=xpcall(function()
  local vm = actor.viewmodel
  local origin, angles = camera.origin, camera.angles
  local sequence, cycle = actor.a[15], actor.a[16]
  if a then
   origin, angles = LocalToWorld(positionBetween(a,b,11,t), anglesBetween(a,b,14,t), origin, angles)
   sequence, cycle = a[17], K.POV.Cycle(a,b,t)
   if vm:GetSkin() ~= a[21] then vm:SetSkin(a[21]) end
   if actor.viewBody ~= a[22] then vm:SetBodyGroups(a[22]); actor.viewBody = a[22] end
   for i, parameter in ipairs(definition.poseNames or {}) do
    local first = a[20][i]
    if first then
     local v = Lerp(t,first,b[20][i] or first) / 255
     vm:SetPoseParameter(parameter[1], Lerp(v,parameter[2],parameter[3]))
    end
   end
  elseif actor.a[15] == actor.b[15] and actor.a[14] == actor.b[14] then
   local last = actor.b[16]
   if last < cycle - 0.5 then last = last + 1 end
   cycle = Lerp(actor.fraction,cycle,last)
   if cycle > 1 then cycle = cycle - 1 end
  end
  vm:SetPos(origin)
  vm:SetAngles(angles)
  if vm:GetSequence() ~= sequence then vm:ResetSequence(sequence) end
  vm:SetCycle(cycle)
  vm:SetPlaybackRate(0)
  vm:SetupBones()
  vm:DrawModel()
  for _, part in ipairs(actor.parts) do
   if IsValid(part) then part:SetupBones(); part:DrawModel() end
  end
 end,debug.traceback)
 render.DepthRange(0,1)
 cam.End3D()
 if not ok then K.Stop();ErrorNoHalt("[GW4X] Killcam viewmodel: "..tostring(err).."\n")end
end)
hook.Add("HUDShouldDraw","GW4X.Killcam.HideHUD",function(name)
 if not session then return end
 if name~="CHudGMod"and name~="CHudChat"then return false end
end)
hook.Add("EntityEmitSound","GW4X.Killcam.RecordedAudioOnly",function(data)
 if not session or bit.band(data.Flags or 0,SND_STOP or 4)~=0 then return end
 if K.Detail and K.Detail.PlayingAudioEvent then return end
 if IsValid(data.Entity)and data.Entity.GW4XReplayActor then return end
 if inMenu()then return end
 return false
end)
-- Use the shooter's scoped fraction with the installed MG sight's overlay definition.
local scopeMaterials = {}
local function scopeMaterial(layer)
 local path, additive = layer[1], layer[2]
 local key = (additive and "+" or "-") .. path
 if not scopeMaterials[key] then
  local texture = Material(path):GetTexture("$basetexture")
  scopeMaterials[key] = CreateMaterial("gw4x_scope_" .. util.CRC(key), "UnlitGeneric", {
   ["$basetexture"] = texture and texture:GetName() or path, ["$additive"] = additive and 1 or 0,
   ["$translucent"] = additive and 0 or 1, ["$vertexalpha"] = 1, ["$vertexcolor"] = 1, ["$ignorez"] = 1
  })
 end
 return scopeMaterials[key]
end
hook.Add("HUDPaintBackground","GW4X.Killcam.Scope",function()
 if not session then return end
 if K.ProjectileActive(session) then return end
 local detailA,detailB,detailT
 if K.Detail then detailA,detailB,detailT=K.Detail.Sample(session) end
 if not detailA and not session.povA then return end
 local actor = session.actors[session.clip.attacker]
 if not actor then return end
 local class=detailA and session.detailData.definitions[detailA[2]].class or session.povA[2]
 local definition = actor.record.weapons[class]
 local overlay = definition and definition.overlay
 local alpha = detailA and Lerp(detailT,detailA[4].overlay or 0,detailB[4].overlay or 0)*255
     or Lerp(session.povT, session.povA[24], session.povB[24])
 if alpha <= 0 or not overlay then return end
 local sw, sh = ScrW(), ScrH()
 local x = math.floor((sw - overlay.w * math.min(sh * 4 / 3,sw) / 640) / 2)
 local y = math.floor((sh - overlay.h * sh / 480) / 2)
 local w, h = sw-2*x, sh-2*y
 surface.SetDrawColor(0,0,0,alpha)
 if x > 0 then surface.DrawRect(0,0,x,sh);surface.DrawRect(x+w,0,x,sh) end
 if y > 0 then surface.DrawRect(x,0,w,y);surface.DrawRect(x,y+h,w,y) end
 surface.SetDrawColor(255,255,255,alpha)
 for _, layer in ipairs(overlay.layers) do
  surface.SetMaterial(scopeMaterial(layer))
  surface.DrawTexturedRect(x,y,w,h)
 end
end)
local function fonts()
 local s=ScrH()/1080
 local create=GW4X.CreateFont or surface.CreateFont
 create("GW4XKillcamTitle",{font="BankGothic Md BT",size=math.floor(80*s),weight=500,antialias=true,extended=true})
 create("GW4XKillcamTimer",{font="BankGothic Md BT",size=math.floor(43*s),weight=500,antialias=true,extended=true})
 create("GW4XKillcamText",{font="Conduit ITC",size=math.floor(32*s),weight=400,antialias=true,extended=true})
end
fonts();hook.Add("OnScreenSizeChanged","GW4X.Killcam.Fonts",fonts)
hook.Remove("HUDPaint","GW4X.Killcam.Frame")
local function hostileFrame(clip,killer,viewer)
 if not clip.final then return true end
 if not killer or not IsValid(viewer) or killer.entity==viewer:EntIndex() then return false end
 if clip.mode=="dm" then return true end
 local faction=viewer:GetNW2String("CoDHUD_Faction","")
 return faction~="" and isstring(killer.faction) and killer.faction~="" and killer.faction~=faction
end
function K.DrawFrame()
 if not session or inMenu()then return end
 local w,h=ScrW(),ScrH();local s=h/1080
 local clip=session.clip
 local actor=session.actors[clip.attacker]
 if actor and actor.a and not K.ProjectileActive(session) then
  local flags, flash = actor.a[K.F.EFFECTS] or 0, actor.a[K.F.FLASH] or 0
  local loadouts=GW4X.Loadouts
  if bit.band(flags,1)~=0 and loadouts.DrawBlastShieldOverlay then loadouts.DrawBlastShieldOverlay() end
  if bit.band(flags,2)~=0 and loadouts.DrawPainkillerOverlay then loadouts.DrawPainkillerOverlay() end
  if flash>0 then
   surface.SetDrawColor(255,255,255,flash)
   surface.DrawRect(0,0,w,h)
  end
 end
 local topBar, bottomBar = 121*s, 146*s
 if hostileFrame(clip,actor and actor.record,LocalPlayer()) then surface.SetDrawColor(145,33,25,167)
 else surface.SetDrawColor(0,0,0,125) end
 surface.DrawRect(0,0,w,topBar)
 surface.DrawRect(0,h-bottomBar,w,bottomBar)
 if K.HUD then K.HUD.Draw(session) end
 if session.lastHit and session.clock-session.lastHit<.5 and CoDHUD.mw2 and CoDHUD.mw2.Hitmarker then
  CoDHUD.mw2.Hitmarker(CurTime()+.5-(session.clock-session.lastHit),session.hitFeedback)
 end
 if CoDHUD.DrawChat then CoDHUD.DrawChat() end
 if actor and GW4X.Loadouts.DrawPerks then GW4X.Loadouts.DrawPerks(actor.record.perks or {},0,true,actor.record.deathstreak,actor.record.pro) end
 local titleFont=clip.final and GW4X.Callsign.Font(39*s,"clean") or "GW4XKillcamTitle"
 draw.SimpleTextOutlined(text(clip.final and "GAME WINNING KILL"or"KILLCAM"),titleFont,w/2,36*s,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,Color(25,25,22,180))
 draw.SimpleText(string.format("0:%04.1f",math.max(0,K.Duration(clip.death,clip.final)-(session.played or 0))),"GW4XKillcamTimer",w/2,96*s,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
 if not clip.final then
  if clip.copycat and not session.copied then
   surface.SetMaterial(copycatIcon)
   surface.SetDrawColor(255,255,255,255)
   -- MW2 1080p reference: icon centred at (1050,630), 90 px; prompt left-aligned at x1101, y605.
   surface.DrawTexturedRect(w/2+45*s,h*.583-45*s,90*s,90*s)
   local prompt={{text("Press").." ",color_white},{"1 "..text("or").." 2",Color(255,220,0)},{" "..text("to steal their class"),color_white}}
   surface.SetFont("GW4XKillcamText")
   local width=0
   for _,segment in ipairs(prompt) do width=width+surface.GetTextSize(segment[1]) end
   GW4X.LoadoutActions.DrawPrompt(prompt,w/2+141*s+width/2,h*.56,"GW4XKillcamText")
  end
  local key=string.upper(input.LookupBinding("+use")or"E")
  local template=text("gw4x.respawn")
  local first,last=template:find("{key}",1,true)
  if first then GW4X.LoadoutActions.DrawPrompt({{template:sub(1,first-1),color_white},{key,Color(255,220,0)},{template:sub(last+1),color_white}},w/2,h*.65,"GW4XKillcamText") end
 end
 local victim=session.actors[clip.victim]
 if clip.victimUserID==LocalPlayer():UserID() and victim and victim.position and session.clock<=clip.death+0.2 then
  local point=(victim.position+Vector(0,0,80)):ToScreen()
  if point.visible and point.x>0 and point.x<w and point.y>topBar and point.y<h-bottomBar
   and not victimMarker:IsError() then
   local size=128*s
   surface.SetMaterial(victimMarker)
   surface.SetDrawColor(255,255,255,255)
   surface.DrawTexturedRect(point.x-size/2,point.y-size,size,size)
  end
 end
 local callsign=GW4X.Callsign
 if actor and callsign and callsign.DrawCard then
  local width=468*s
  local height=153*s
  draw.SimpleTextOutlined(text("Killed By"),"GW4XKillcamText",w/2,h-204*s,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,color_black)
  actor.record.killcam=true
  callsign.DrawCard(Entity(actor.record.entity),w/2-width/2,h-180*s,width,height,actor.record)
 end
end
hook.Add("DrawOverlay","GW4X.Killcam.Frame",function()
 local board=CoDHUD_ScoreboardOpened and GetConVar("codhud_enable_scoreboard"):GetBool() and not GetConVar("codhud_quickdisable_hud"):GetBool()
 if not board then K.DrawFrame() end
end)
hook.Add("ShutDown","GW4X.Killcam.Shutdown",K.Stop)
hook.Add("PostCleanupMap","GW4X.Killcam.MapCleanup",K.Stop)
hook.Add("OnReloaded","GW4X.Killcam.Reload",K.Stop)
