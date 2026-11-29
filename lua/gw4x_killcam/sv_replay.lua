local K=GW4X.Killcam
local enabled=CreateConVar("gw4x_killcam_enable","1",{FCVAR_ARCHIVE,FCVAR_REPLICATED},"GW4X recorded killcams.")
local finalEnabled=CreateConVar("gw4x_final_killcam_enable","1",{FCVAR_ARCHIVE,FCVAR_REPLICATED},"GW4X final killcam.")
local histories=setmetatable({},{__mode="k"})
local tracked=setmetatable({},{__mode="k"})
local active=setmetatable({},{__mode="k"})
local damageRecords=setmetatable({},{__mode="k"})
local lastKill,serial=nil,0
local finish
local projectileClasses={gw4x_streak_missile=true,gw4x_equipment_projectile=true,npc_grenade_frag=true,mg_iw4_missile=true,
 mg_40mm=true,mg_ghosts_gl_grenade=true,grenade_ar2=true,rpg_missile=true,
 mwc_40mm=true,mg_m203_grenade=true,mg_iw4_heat_missile=true,mg_iw4_hs_missile=true} -- MWC's launcher projectiles
util.AddNetworkString("GW4X_KillcamClip")
util.AddNetworkString("GW4X_KillcamEnd")
util.AddNetworkString("GW4X_KillcamSkip")
util.AddNetworkString("GW4X_KillcamReady")
util.AddNetworkString("GW4X_KillcamCopycat")
util.AddNetworkString("GW4X_KillcamCopycatApplied")
local function num(v)return math.Round(tonumber(v)or 0,3)end
local function body(entity)
 local out={}
 for i=0,math.min(entity:GetNumBodyGroups(),32)-1 do
  local value=math.Clamp(entity:GetBodygroup(i),0,35)
  out[#out+1]=string.sub("0123456789abcdefghijklmnopqrstuvwxyz",value+1,value+1)
 end
 return table.concat(out)
end
local function id(entity)return tostring(entity:GetCreationID())end
local function history(entity)
 local h=histories[entity]
 if not h then
  h={id=id(entity),frames={},head=0,count=0,weapons={},partKeys={},shots={},audio={},hits={}}
  histories[entity]=h
 end
 return h
end
function K.EyeAt(entity,stamp)
 local h=histories[entity]
 if h and h.count>0 then
  local nextFrame=h.frames[h.head]
  for n=1,h.count-1 do
   local frame=h.frames[(h.head-n-1)%K.History+1]
   if stamp>=frame[1] then return K.Position(frame,nextFrame,math.Clamp((stamp-frame[1])/math.max(.001,nextFrame[1]-frame[1]),0,1),true) end
   nextFrame=frame
  end
 end
 return entity:EyePos()
end
local function attachmentModels(weapon)
    local parts = {}
    if not K.IsModernWarfareWeapon(weapon) then return parts end
    for _, attachment in SortedPairs(weapon:GetAllAttachmentsInUse() or {}) do
        if #parts == 12 then break end
        if isstring(attachment.Model) and attachment.Model~="" and not attachment.GhostsHiddenModel then
            local part = {model = attachment.Model}
            local mount = attachment.VElement
            if mount and mount.Bone and mount.Position and mount.Angles then
                local offset, rotation = weapon:GetTotalAttachmentOffset(attachment)
                local angles = Angle()
                angles:RotateAroundAxis(angles:Forward(), mount.Angles.r + rotation.r)
                angles:RotateAroundAxis(angles:Right(), mount.Angles.y + rotation.y)
                angles:RotateAroundAxis(angles:Up(), mount.Angles.p + rotation.p)
                local position = angles:Forward() * (mount.Position.y + offset.y)
                    + angles:Right() * (mount.Position.x + offset.x)
                    + angles:Up() * (mount.Position.z + offset.z)
                part.mount = {mount.Bone, position.x, position.y, position.z, angles.p, angles.y, angles.r}
            end
            parts[#parts+1] = part
        end
    end
    return parts
end
local function weaponData(h,weapon,refresh)
 if not IsValid(weapon)then return ""end
 local class=weapon:GetClass()
 if not h.weapons[class] or refresh and K.IsModernWarfareWeapon(weapon) then
  local vm=isstring(weapon.VModel) and weapon.VModel or weapon.ViewModel
  local world=weapon.WorldModel
  local sound=weapon.Primary and weapon.Primary.Sound
  if istable(sound)then sound=sound[1]end
  local prior=h.weapons[class]
  local parts=attachmentModels(weapon)
  local key=#parts>0 and util.TableToJSON(parts) or ""
  h.partKeys=h.partKeys or {}
  h.weapons[class]={parts=parts,view=isstring(vm)and vm or "",world=isstring(world)and world or "",
   sound=isstring(sound)and string.sub(sound,1,160)or"",
   adsSound=weapon.Primary and isstring(weapon.Primary.AdsSound) and weapon.Primary.AdsSound or nil,name=tostring(weapon.PrintName or class),
   flash=weapon.IW4FlashEffect and weapon.IW4FlashEffect.View,
   fov=math.Clamp(tonumber(weapon.ViewModelFOV)or 65,40,100),revision=prior and prior.revision or 0}
  if not prior or h.partKeys[class]~=key then
   h.weapons[class].revision=h.weapons[class].revision+1
   h.partKeys[class]=key
  end
  if prior and prior.view==h.weapons[class].view then
   h.weapons[class].poseNames=prior.poseNames
   if prior.revision==h.weapons[class].revision then h.weapons[class].overlay=prior.overlay end
  end
 end
 return class
end
local function recordShot(h, stamp, class, ads, left)
 if class == "" then return end
 local last = h.shots[#h.shots]
 for i=#h.shots,math.max(1,#h.shots-3),-1 do
  local shot=h.shots[i]
  if shot[2]==class and (shot[4]==true)==(left==true) and math.abs(shot[1]-stamp)<.002 then return end
 end
 h.shots[#h.shots+1] = {num(stamp), class, ads == true, left == true}
end

local function sample(entity,now,metadata)
 if not IsValid(entity)then return end
 local player=entity:IsPlayer()
 local actor=player or entity:IsNPC()
 -- A cooked frag belongs to the hand animation until it actually leaves the hand.
 if not actor and (IsValid(entity.GW4XHeldBy) or IsValid(entity:GetParent()) and entity:GetParent():IsPlayer()) then return end
 if actor and (player and not entity:Alive()or not player and entity:Health()<=0)then return end
 local h=history(entity)
 local refresh = metadata or not h.meta or now >= h.nextMetadata
 local pos,angles=entity:GetPos(),entity:GetAngles()
 local eye=actor and entity:EyePos()or pos
 local aim=actor and entity:EyeAngles()or angles
 local weapon=actor and entity:GetActiveWeapon()
 local class=weaponData(h,weapon,refresh or weapon~=h.lastGun)
 if IsValid(weapon) then
  local ammo = weapon:Clip1()
  local stamp = weapon.LastShootTime and weapon:LastShootTime() or 0
  local sameGun = h.lastGun == weapon
  local aimed = weapon.GetAimDelta and weapon:GetAimDelta() > 0.5
  local akimbo=weapon.IsAkimbo and weapon:IsAkimbo() and weapon.GetAkimboClip and weapon.GetAkimboShotTime
  local leftStamp=akimbo and weapon:GetAkimboShotTime() or 0
  local leftAmmo=akimbo and weapon:GetAkimboClip() or -1
  local leftFired=leftStamp>0 and leftStamp<=now and leftStamp>=now-.2 and (not sameGun or leftStamp~=h.lastLeftShot)
  if leftFired then recordShot(h,leftStamp,class,aimed,true)
  elseif akimbo and sameGun and h.lastLeftClip and leftAmmo<h.lastLeftClip then recordShot(h,now,class,aimed,true) end
  -- MWC updates LastShootTime for either hand; a left-only shot is not a right shot.
  if stamp > 0 and stamp <= now and stamp >= now - 0.2 and (not sameGun or stamp ~= h.lastShotTime)
      and (not leftFired or stamp~=leftStamp or sameGun and ammo<h.lastClip) then
   recordShot(h, stamp, class, aimed)
  elseif sameGun and class:sub(1,3) == "mg_" and ammo >= 0 and ammo < h.lastClip then
   -- Some MG variants run their own hit registration without EntityFireBullets.
   -- Use observed cartridge consumption only when this sample lacks a timed shot.
   local last = h.shots[#h.shots]
   if not last or last[2] ~= class or last[1] < h.lastGunSample then recordShot(h,now,class,aimed) end
  end
  h.lastGun, h.lastShotTime, h.lastClip, h.lastGunSample = weapon, stamp, ammo, now
  h.lastLeftShot,h.lastLeftClip=leftStamp,leftAmmo
 else
  h.lastGun = nil
 end
 local vm=IsValid(weapon) and K.IsModernWarfareWeapon(weapon) and weapon.GetViewModel and weapon:GetViewModel() or nil
 if not IsValid(vm)and player then vm=entity:GetViewModel()end
 if IsValid(vm)and h.weapons[class] and (refresh or h.lastView~=vm or h.lastViewClass~=class) then
  h.lastView,h.lastViewClass=vm,class
  if h.weapons[class].view~=vm:GetModel() then h.weapons[class].poseNames=nil end
  h.weapons[class].view=vm:GetModel()
  h.weapons[class].viewSkin=vm:GetSkin()
  h.weapons[class].viewBody=body(vm)
  if not h.weapons[class].poseNames and vm.GetNumPoseParameters then
   local parameters = {}
   for i = 0, math.min(vm:GetNumPoseParameters(), 16) - 1 do
    local low, high = vm:GetPoseParameterRange(i)
    parameters[i+1] = {vm:GetPoseParameterName(i), low, high}
   end
   h.weapons[class].poseNames = parameters
  end
 end
 if IsValid(weapon) and K.IsModernWarfareWeapon(weapon) and weapon.GetSight and not h.weapons[class].overlay then
  local sight = weapon:GetSight()
  local data = h.weapons[class]
  if sight and sight.Overlay2D and data and not data.overlay then
   local overlay = sight.Overlay2D
   local layers = {}
   for _,layer in ipairs(overlay.Layers or {}) do
    if isstring(layer.Material) then layers[#layers+1] = {layer.Material, layer.Additive == true} end
   end
   if #layers > 0 then data.overlay = {w=overlay.Width, h=overlay.Height, layers=layers} end
  end
 end
 local frame={num(now),num(pos.x),num(pos.y),num(pos.z),num(angles.y),entity:GetSequence(),num(entity:GetCycle()),
  num(eye.x),num(eye.y),num(eye.z),num(aim.p),num(aim.y),IsValid(weapon)and weapon:Clip1()or -1,class,
  IsValid(vm)and vm:GetSequence()or 0,IsValid(vm)and num(vm:GetCycle())or 0,player and num(entity:GetFOV())or 75,1}
 if h.poseModel~=entity:GetModel()then
  h.poseModel=entity:GetModel();h.poses={}
  for i=0,math.min(entity:GetNumPoseParameters(),12)-1 do
   local name=entity:GetPoseParameterName(i)
   local minimum,maximum=entity:GetPoseParameterRange(i)
   h.poses[#h.poses+1]={name,minimum,maximum}
  end
 end
 for i,pose in ipairs(h.poses)do frame[18+i]=num(entity:GetPoseParameter(pose[1]))end
 if player then
  local effects=0
  if entity:GetNW2Bool("GW4X_BlastShield",false) then effects=effects+1 end
  if entity:GetNW2String("GW4X_Deathstreak","")=="painkiller"
   and entity:GetNW2Float("GW4X_DeathstreakUntil",0)>now then effects=effects+2 end
  local flashEnd=entity:GetNW2Float("GW4X_FlashUntil",0)
  local flashDuration=entity:GetNW2Float("GW4X_FlashDuration",1)
  local flash=math.Clamp((flashEnd-now)/math.max(.01,flashDuration),0,1)
  local stun=entity:GetNW2Float("GW4X_StunFlashUntil",0)
  flash=math.max(flash,math.Clamp((stun-now)/.7,0,1)*100/255)
  if effects>0 or flash>0 then
   for i=19,30 do frame[i]=frame[i] or 0 end
   frame[K.F.EFFECTS],frame[K.F.FLASH]=effects,math.Round(flash*255)
  end
 end
 if h.count>0 and h.frames[h.head][1]==frame[1] then h.frames[h.head]=frame
 else h.head=h.head%K.History+1;h.frames[h.head]=frame;h.count=math.min(h.count+1,K.History) end
 if refresh then
 h.nextMetadata=now+.5
 h.meta={id=h.id,model=entity:GetModel(),skin=entity:GetSkin(),body=body(entity),
  name=player and entity:Nick()or entity:GetClass(),class=entity:GetClass(),entity=entity:EntIndex(),projectile=not actor,
  banner=entity:GetNW2String("GW4X_CallsignBanner","cardtitle_default"),
  emblem=entity:GetNW2String("GW4X_CallsignEmblem","cardicon_default"),
  title=entity:GetNW2String("GW4X_CallsignTitle",""),faction=entity:GetNW2String("CoDHUD_Faction",""),poses=h.poses,
  xp=entity:GetNW2Float("CoDHUD_XP",0),
  cold=player and mwc_perks and mwc_perks.Has and mwc_perks.Has(entity,"specialty_coldblooded") or false}
 h.meta.perks={perk1=entity:GetNW2String("GW4X_Perk_1",""),perk2=entity:GetNW2String("GW4X_Perk_2",""),perk3=entity:GetNW2String("GW4X_Perk_3","")}
 h.meta.pro={}
  local loadouts=GW4X.Loadouts
  if player and loadouts and loadouts.HasUnlockedPro then
   for _,perk in pairs(h.meta.perks) do
    if loadouts.HasUnlockedPro(entity,perk) then h.meta.pro[perk]=true end
   end
  end
 local untilTime=entity:GetNW2Float("GW4X_DeathstreakUntil",0)
 h.meta.deathstreak=(untilTime==0 or untilTime>now) and entity:GetNW2String("GW4X_Deathstreak","") or ""
 while #h.shots>384 or #h.shots>0 and now-h.shots[1][1]>10 do table.remove(h.shots,1)end
 if player and entity.GetHands then
  local hands = entity:GetHands()
  if IsValid(hands) then h.meta.hands = {model=hands:GetModel(),skin=hands:GetSkin(),body=body(hands)} end
 end
 end
 return h
end
local function track(entity)
 if IsValid(entity)and(entity:IsNPC()or projectileClasses[entity:GetClass()])then
  tracked[entity]=true
  if projectileClasses[entity:GetClass()] and K.Recording() then sample(entity,CurTime()) end
 end
end
hook.Add("OnEntityCreated","GW4X.Killcam.Track",function(entity)
 if entity:IsNPC() or projectileClasses[entity:GetClass()] then timer.Simple(0,function()track(entity)end) end
end)
hook.Add("InitPostEntity","GW4X.Killcam.Init",function()for _,entity in ipairs(ents.GetAll())do track(entity)end end)
timer.Create("GW4X.Killcam.Record",1/K.Rate,0,function()
 if not enabled:GetBool()and not finalEnabled:GetBool()then return end
 local now=CurTime()
 for _,entity in player.Iterator()do sample(entity,now)end
 local count=0
 for entity in pairs(tracked)do
  if not IsValid(entity)then tracked[entity]=nil
  elseif count<64 then sample(entity,now);count=count+1 end
 end
end)
hook.Add("EntityFireBullets","GW4X.Killcam.Shot",function(entity)
 if not enabled:GetBool() and not finalEnabled:GetBool() then return end
 if not IsValid(entity)then return end
 if entity:IsWeapon()then entity=entity:GetOwner()end
 if not IsValid(entity)or not(entity:IsPlayer()or entity:IsNPC())then return end
 local h=histories[entity]or sample(entity,CurTime())
 if h then
  local weapon = entity:GetActiveWeapon()
  recordShot(h, CurTime(), weaponData(h,weapon), IsValid(weapon) and weapon.GetAimDelta and weapon:GetAimDelta() > 0.5,
   IsValid(weapon) and weapon.m_AkimboLeftShot==true)
 end
end)
-- Client EntityEmitSound does not receive every server-originated sound.
function K.Detail.RecordNative(data)
 if data.GW4XReplayRecorded then return end
 if not enabled:GetBool() and not finalEnabled:GetBool() then return end
 local audio=GW4X.Audio
 if audio and audio.IsStockPickup and (audio.IsStockPickup(data.SoundName) or audio.IsStockPickup(data.OriginalSoundName)) then return end
 local path=GW4X.Audio and GW4X.Audio.EffectiveSound(data.SoundName) or data.SoundName
 if not K.Detail.SafeSound(path) then return end
 local entity=data.Entity
 for _=1,5 do
  if not IsValid(entity) then return end
  if entity:IsPlayer() or entity:IsNPC() then break end
  local owner=entity.GetStreakOwner and entity:GetStreakOwner() or entity:GetOwner()
  entity=IsValid(owner) and owner or entity:GetParent()
 end
 if not IsValid(entity) or not (entity:IsPlayer() or entity:IsNPC()) then return end
 data.GW4XReplayRecorded=true
 local h=history(entity)
 local pos=data.Pos or entity:GetPos()
 local events=h.audio
 events[#events+1]={num(CurTime()),path,math.Clamp(data.Volume or 1,0,1),
  math.Clamp(data.Pitch or 100,0,255),math.Clamp(data.Channel or 0,0,255),
  math.Clamp(data.Flags or 0,0,65535),num(pos.x),num(pos.y),num(pos.z)}
 while #events>512 or #events>0 and CurTime()-events[1][1]>10 do table.remove(events,1) end
end
hook.Add("EntityEmitSound","GW4X.Killcam.ServerAudio",K.Detail.RecordNative)
hook.Add("GW4XHitFeedbackSent","GW4X.Killcam.Hit",function(target,attacker)
 if not enabled:GetBool() and not finalEnabled:GetBool() or not IsValid(attacker) then return end
 local hits=history(attacker).hits
 hits[#hits+1]={num(CurTime()),CoDHUD.GetDamageFeedback and CoDHUD.GetDamageFeedback(target,attacker) or 0}
 while #hits>128 or #hits>0 and CurTime()-hits[1][1]>10 do table.remove(hits,1) end
end)
-- Capture the impacting entity before damage/death hooks remove it. This also
-- records short-lived underbarrel rounds that hit between the 20 Hz samples.
hook.Add("EntityTakeDamage","GW4X.Killcam.Impact",function(victim,damage)
 if not enabled:GetBool() and not finalEnabled:GetBool() then return end
 if not victim:IsPlayer() and not victim:IsNPC() then return end
 local inflictor=damage:GetInflictor()
 local now=CurTime()
 local record=damageRecords[victim]
 if not record then
  record={}
  damageRecords[victim]=record
 end
 record.time=now
 record.attacker=damage:GetAttacker()
 record.projectile=IsValid(inflictor) and projectileClasses[inflictor:GetClass()] and sample(inflictor,now)
 record.force=damage:GetDamageForce()
end)
local function framesBetween(h,first,last)
 local frames={}
 for n=1,h.count do
  local frame=h.frames[(h.head-h.count+n-1)%K.History+1]
  if frame and frame[1]>=first-0.1 and frame[1]<=last+0.05 then
   local copy={unpack(frame)};copy[1]=num(copy[1]-first);frames[#frames+1]=copy
  end
 end
 return frames
end
local function makeClip(kill,final)
 if final and kill.finalClip then return kill.finalClip end
 local lead=final and K.FinalLead or K.NormalLead
 local first,last=kill.time-lead,math.min(CurTime(),kill.time+K.PostTime)
 local clip={id=kill.id,final=final,death=lead,length=lead+K.PostTime,attacker=kill.attacker.id,
  copycat=not final and kill.copycat~=nil,
  startAt=not final and kill.time+K.PostTime+.2 or nil,
  victimUserID=kill.victimUserID,
  detailExpected=kill.detailExpected==true,
  mode=kill.mode,
  victim=kill.victim.id,projectile=kill.projectile and kill.projectile.id,actors={},shots={},audio={},hits={}}
 clip.pov = K.POV.Slice(kill.recorder, first, last)
 for _,entry in ipairs(kill.actors)do
  local h=entry.history
  local actor={}
  for key,value in pairs(entry.meta) do actor[key]=value end
  actor.frames=framesBetween(h,first,entry==kill.projectile and kill.time or last)
  actor.weapons={}
  for _,frame in ipairs(actor.frames) do
   local class=frame[14]
   if class~="" and not actor.weapons[class] and h.weapons[class] then
    local weapon={}
    for key,value in pairs(h.weapons[class]) do weapon[key]=value end
    actor.weapons[class]=weapon
   end
  end
  if h==kill.victim.history then
   -- The victim's frozen terminal pose remains available after recording stops.
   local terminal=table.Copy(kill.victim.frame)
   terminal[1]=lead;terminal[18]=0;actor.frames[#actor.frames+1]=terminal
   actor.deathForce=kill.deathForce
  elseif kill.projectile and h==kill.projectile.history then
   -- A knife can remain stuck in a moving player. End the flight at impact.
   local terminal=table.Copy(kill.projectile.frame)
   terminal[1]=lead
   while #actor.frames>0 and actor.frames[#actor.frames][1]>=lead do table.remove(actor.frames) end
   actor.frames[#actor.frames+1]=terminal
  end
  if #actor.frames>0 then clip.actors[#clip.actors+1]=actor end
  if h==kill.attacker.history then
   for _,hit in ipairs(h.hits) do
    if hit[1]>=first and hit[1]<=last then clip.hits[#clip.hits+1]={num(hit[1]-first),hit[2]} end
   end
   for _,shot in ipairs(h.shots)do
    if shot[1]>=first and shot[1]<=last then clip.shots[#clip.shots+1]={num(shot[1]-first),shot[2],shot[3],shot[4]}end
   end
   for _,event in ipairs(h.audio) do
    if event[1]>=first and event[1]<=last then
     local copy={unpack(event)};copy[1]=num(event[1]-first);clip.audio[#clip.audio+1]=copy
    end
   end
  end
 end
 table.sort(clip.shots,function(a,b)return a[1]<b[1]end)
 return clip
end
local function encode(clip)
 local function pack()
  local json = util.TableToJSON(clip)
  if not json or #json > K.MaxDecoded then return end
  local data = util.Compress(json)
  if data and #data <= K.MaxPacket then return data end
 end
 local packed = pack()
 while not packed and #clip.actors > (clip.projectile and 3 or 2) do
  table.remove(clip.actors)
  packed = pack()
 end
 while not packed and clip.pov do
  if #clip.pov <= 12 then clip.pov = nil
  else
   local reduced = {}
   for i = 1, #clip.pov, 2 do reduced[#reduced+1] = clip.pov[i] end
   clip.pov = reduced
  end
  packed = pack()
 end
 return packed
end
function K.Stop(ply)
 local session=active[ply]
 if not session then return end
 active[ply]=nil
 if IsValid(ply)then
  ply:SetNW2Bool("GW4X_InKillcam",false)
  net.Start("GW4X_KillcamEnd");net.WriteUInt(session.id,16);net.Send(ply)
 end
end
local function send(kill,recipient,final,prepared)
 if not IsValid(recipient)or recipient:IsBot()then return false end
 local clip=prepared and prepared.clip or makeClip(kill,final)
 if #clip.actors<2 then return false end
 local packed=prepared and prepared.packed
 if not prepared then packed=encode(clip) end
 if not packed then return false end
 if final then
  K.Stop(recipient)
  active[recipient]={id=kill.id,final=true,expires=CurTime()+K.DetailWait+K.Duration(clip.death,true)+2}
  recipient:SetNW2Bool("GW4X_InKillcam",true)
 end
 net.Start("GW4X_KillcamClip");net.WriteBool(false);net.WriteUInt(#packed,16);net.WriteData(packed,#packed);net.Send(recipient)
 if K.Detail then K.Detail.Deliver(kill,recipient) end
 return true
end
local function entry(entity,h)
 return {entity=entity,history=h,meta=h.meta,id=h.id,frame=h.frames[h.head]}
end
local function recordDeath(victim,inflictor,attacker)
 if CoDHUD_RoundEnding or not enabled:GetBool() and not finalEnabled:GetBool() then return end
 if IsValid(inflictor) and inflictor.GW4XKillstreak and inflictor:GetNW2String("GW4X_Reward","")=="tactical_nuke" then return end
 if not IsValid(attacker)or attacker==victim or not(attacker:IsPlayer()or attacker:IsNPC())then return end
 local ordinary=victim:IsPlayer() and enabled:GetBool() and not victim:IsBot() and victim:GetInfoNum("gw4x_killcam_client",1)~=0
  and not (GW4X.Killstreaks and GW4X.Killstreaks.Remote[victim]) -- still flying a killstreak: no killcam
 local factions=CoDHUD and CoDHUD.Factions
 local final=finalEnabled:GetBool() and (not (factions and factions.Relation) or factions.Relation(attacker,victim)~="friendly")
 if not ordinary and not final then return end
 local ah=sample(attacker,CurTime(),true) or histories[attacker]
 local vh=histories[victim]
 if not ah or not vh or ah.count<2 or vh.count<2 then return end
 serial=serial%65535+1
 local kill={id=serial,time=CurTime(),mode=CoDHUD_ActiveGamemode or "dm",
  attacker=entry(attacker,ah),victim=entry(victim,vh),actors={},
  victimUserID=victim:IsPlayer() and victim:UserID() or nil}
 local loadouts=GW4X.Loadouts
 if ordinary and not CoDHUD_RoundStarting and attacker:IsPlayer() and istable(attacker.GW4XAppliedLoadout)
  and istable(victim.GW4XAppliedLoadout) and loadouts and loadouts.EligibleDeathstreak
  and factions and factions.Relation(attacker,victim)=="enemy" then
  local deaths=(victim.GW4XDeathsWithoutKill or 0)+(victim.GW4XDeathCountedTick==engine.TickCount() and 0 or 1)
  local own=victim:GetNW2String("GW4X_AppliedLoadoutClass","")
  if loadouts.EligibleDeathstreak(victim,own,victim.GW4XAppliedLoadout,deaths)=="copycat" then
   kill.copycat={classID=attacker:GetNW2String("GW4X_AppliedLoadoutClass",""),
    record=table.Copy(attacker.GW4XAppliedLoadout),pro=attacker:GetNW2Bool("GW4X_PerkPro",false)}
  end
 end
 local impact=damageRecords[victim]
 if impact and (impact.attacker~=attacker or kill.time-impact.time>.1) then impact=nil end
 if impact then kill.deathForce={num(impact.force.x),num(impact.force.y),num(impact.force.z)} end
 kill.recorder = K.POV.Recorder(attacker)
 local held=attacker:GetActiveWeapon()
 kill.wantsFinalDetail=K.DetailedRecording() or IsValid(held) and K.UsesExternalAttachmentModels(held)
 if K.Detail and ordinary then K.Detail.Request(kill) end
 kill.actors={kill.attacker,kill.victim}
 if impact and impact.projectile or IsValid(inflictor)and projectileClasses[inflictor:GetClass()]then
  local h=impact and impact.projectile or sample(inflictor,CurTime()) or histories[inflictor]
  if h then kill.projectile=entry(inflictor,h);kill.actors[#kill.actors+1]=kill.projectile end
 end
 if K.DetailedRecording() then
  local nearby, origin={},attacker:GetPos()
  for entity,h in pairs(histories)do
   if IsValid(entity)and entity~=attacker and entity~=victim and h.meta and not h.meta.projectile then
    local distance=origin:DistToSqr(entity:GetPos())
    if distance<2500*2500 then nearby[#nearby+1]={entity=entity,h=h,distance=distance}end
   end
  end
  table.sort(nearby,function(a,b)return a.distance<b.distance end)
  for _,other in ipairs(nearby)do
   if #kill.actors>=K.MaxActors then break end
   kill.actors[#kill.actors+1]=entry(other.entity,other.h)
  end
 end
 if final then lastKill=kill end
 -- Freeze the final reel while its complete history is still in the ring.
 -- Round-end presentation may begin several seconds after the winning kill.
 if ordinary then
  active[victim]={id=kill.id,final=false,expires=CurTime()+8,skipAt=CurTime()+1,copycat=kill.copycat}
  victim:SetNW2Bool("GW4X_InKillcam",true)
 end
 timer.Simple(K.PostTime+.05,function()
  if lastKill==kill then kill.finalClip=makeClip(kill,true) end
  if ordinary and not CoDHUD_RoundEnding and IsValid(victim) and not victim:Alive()
   and active[victim] and active[victim].id==kill.id and not send(kill,victim,false) then finish(victim) end
 end)
end
hook.Add("PlayerDeath","GW4X.Killcam.Death",recordDeath)
hook.Add("OnNPCKilled","GW4X.Killcam.NPCDeath",function(victim,attacker,inflictor)recordDeath(victim,inflictor,attacker)end)
function K.HasFinal()
 return finalEnabled:GetBool()and lastKill~=nil and CurTime()-lastKill.time<120
end
function K.FinalDuration()
 return K.HasFinal() and K.Duration(K.FinalLead,true) or 0
end
function K.PlayFinal()
 if not K.HasFinal()then return 0 end
 if K.Detail and lastKill.wantsFinalDetail and not lastKill.detailExpected and CurTime()-lastKill.time<=4 then
  K.Detail.Request(lastKill)
 end
 local clip=makeClip(lastKill,true)
 clip.detailExpected=lastKill.detailExpected==true
 local prepared={clip=clip,packed=encode(clip)}
 if not prepared.packed then return 0 end
 for _,ply in ipairs(player.GetAll())do send(lastKill,ply,true,prepared)end
 return K.FinalDuration()
end
function K.IsFinalPlaying()
 for ply,state in pairs(active) do if IsValid(ply) and state.final then return true end end
 return false
end
function K.IsActive(ply)return active[ply]~=nil end
net.Receive("GW4X_KillcamCopycat",function(bits,ply)
 if bits~=16 or ply:Alive() or CoDHUD_RoundEnding then return end
 local id=net.ReadUInt(16)
 local state=active[ply]
 if not state or state.id~=id or state.final or not state.copycat then return end
 ply.GW4XCopycatPending,state.copycat=state.copycat,nil
 net.Start("GW4X_KillcamCopycatApplied");net.WriteUInt(id,16);net.Send(ply)
end)
finish=function(ply)
 local session=active[ply]
 K.Stop(ply)
 if not session or session.final or not IsValid(ply) or ply:Alive() or CoDHUD_RoundEnding then return end
 timer.Simple(0,function()
  if IsValid(ply) and GW4X.Rules and GW4X.Rules.Value("respawn")==0 and GW4X.Rules.Value("wave")==0 then ply.GW4XRespawnAt=0 end
  if IsValid(ply) and not ply:Alive() and not CoDHUD_RoundEnding
   and not ply.GW4XPostMatch and (not GW4X.Rules or GW4X.Rules.CanRespawn(ply)) then ply:Spawn() end
 end)
end
net.Receive("GW4X_KillcamReady",function(bits,ply)
 if bits~=18 then return end
 local token,final,done=net.ReadUInt(16),net.ReadBool(),net.ReadBool()
 local state=active[ply]
 if not state or state.id~=token or state.final~=final then return end
 if done then
  if state.started and CurTime()>=(final and state.started+K.Duration(0,true)-.1 or state.skipAt) then finish(ply) end
 elseif not state.started then
  state.started=CurTime();state.expires=CurTime()+K.Duration(0,final)+2;state.skipAt=CurTime()+.5
 end
end)
-- Use skips an ordinary killcam. Once no killcam is running (it ended while a respawn delay was still
-- counting, or the client's clip id no longer matches), the same key respawns as soon as the rules allow.
local function useWhileDead(ply)
 if not IsValid(ply) or ply:Alive() or GW4X.Killstreaks and GW4X.Killstreaks.Remote[ply] then return end
 local session=active[ply]
 if session then
  if not session.final then finish(ply) end
 elseif not CoDHUD_RoundEnding and not ply.GW4XPostMatch and (not GW4X.Rules or GW4X.Rules.CanRespawn(ply)) then
  ply:Spawn()
 end
end
hook.Add("KeyPress","GW4X.Killcam.SkipOnUse",function(ply,key)
 if key==IN_USE then useWhileDead(ply) end
end)
hook.Add("PlayerDeathThink","GW4X.Killcam.Hold",function(ply)if active[ply]then return false end end)
net.Receive("GW4X_KillcamSkip",function(length,ply)
 if length>32 then return end
 net.ReadUInt(16)
 useWhileDead(ply)
end)
timer.Create("GW4X.Killcam.Timeout",0.25,0,function()
 for ply,session in pairs(active)do if not IsValid(ply)or CurTime()>session.expires then finish(ply)end end
end)
hook.Add("PlayerSpawn","GW4X.Killcam.Spawn",function(ply)K.Stop(ply);histories[ply]=nil end)
hook.Add("PlayerDisconnected","GW4X.Killcam.Disconnect",function(ply)active[ply]=nil;histories[ply]=nil end)
hook.Add("GW4XRoundStarted","GW4X.Killcam.NewRound",function()lastKill=nil;for ply in pairs(active)do K.Stop(ply)end end)
hook.Add("GW4XRoundEnded","GW4X.Killcam.EndOrdinary",function()for ply in pairs(active)do K.Stop(ply)end end)
hook.Add("PostCleanupMap","GW4X.Killcam.Cleanup",function()
 lastKill=nil
 for ply in pairs(active)do K.Stop(ply)end
 histories=setmetatable({},{__mode="k"});tracked=setmetatable({},{__mode="k"})
 for _,entity in ipairs(ents.GetAll())do track(entity)end
end)
