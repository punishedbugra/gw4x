-- Capture the victim as the killer actually rendered it: gestures, movement
-- blending and the original ragdoll pose do not live in the server sequence alone.
local K=GW4X.Killcam
local D=K.Detail
local histories={}
local corpses=setmetatable({},{__mode="k"})
local capacity=125
local candidates,npcs,nextScan={},{},0
local function scan()
 if CurTime()<nextScan then return end
 nextScan=CurTime()+.25
 local nearby={}
 local origin=EyePos()
 for _,ply in player.Iterator() do
  if ply~=LocalPlayer() and ply:Alive() and not ply:IsDormant() then
   local distance=ply:GetPos():DistToSqr(origin)
   if distance<4096^2 then nearby[#nearby+1]={ply,distance} end
  end
 end
 table.sort(nearby,function(a,b)return a[2]<b[2]end)
 candidates={}
 for i=1,math.min(#nearby,K.MaxActors) do candidates[nearby[i][1]]=true end
 npcs=ents.FindByClass("npc_*")
end
local function available()
 return not K.IsActive() and not D.RenderingWorld and IsValid(LocalPlayer())
  and K.DetailedRecording()
end
local function history(entity)
 local index=entity:EntIndex()
 local h=histories[index]
 if not h or h.model~=entity:GetModel() or h.dead then
  h={entity=index,model=entity:GetModel(),frames={},head=0,count=0,next=0}
  histories[index]=h
 end
 return h
end
local function capture(entity,h,dead)
 local now=CurTime()
 if now<h.next or not IsValid(entity) then return end
 h.next=now+1/15
 local origin,rotation=entity:GetPos(),entity:GetRenderAngles() or entity:GetAngles()
 if dead then
  local root=entity:GetBoneMatrix(0)
  if root then origin=root:GetTranslation() end
 end
 local bones={}
 for index=0,math.min(entity:GetBoneCount(),128)-1 do
  local matrix=entity:GetBoneMatrix(index)
  if matrix then
   local pos,ang=WorldToLocal(matrix:GetTranslation(),matrix:GetAngles(),origin,rotation)
   bones[index+1]={math.Round(pos.x,2),math.Round(pos.y,2),math.Round(pos.z,2),
    math.Round(ang.p,2),math.Round(ang.y,2),math.Round(ang.r,2)}
  else bones[index+1]={} end
 end
 if #bones==0 then return end
 local frame={math.Round(now,3),math.Round(origin.x,2),math.Round(origin.y,2),math.Round(origin.z,2),
  math.Round(rotation.p,2),math.Round(rotation.y,2),math.Round(rotation.r,2),
  entity:GetSequence(),math.Round(entity:GetCycle(),3),bones,dead==true}
 h.head=h.head%capacity+1;h.frames[h.head]=frame;h.count=math.min(h.count+1,capacity)
 h.last=now
end
hook.Add("PostPlayerDraw","GW4X.Killcam.RecordPlayerPose",function(ply)
 if not available() or not ply:Alive() or ply==LocalPlayer() then return end
 scan()
 if not candidates[ply] then return end
 capture(ply,history(ply),false)
end)
hook.Add("CreateClientsideRagdoll","GW4X.Killcam.RecordCorpse",function(entity,ragdoll)
 if not K.DetailedRecording() then return end
 if not IsValid(entity) or not IsValid(ragdoll) or ragdoll.GW4XReplayActor then return end
 local h=histories[entity:EntIndex()]
 if not h or h.model~=ragdoll:GetModel() then return end
 h.dead=true;h.untilTime=CurTime()+K.PostTime+.2;h.next=0
 corpses[ragdoll]=h
end)
hook.Add("PostDrawOpaqueRenderables","GW4X.Killcam.RecordWorldPoses",function(depth,sky)
 if depth or sky or not available() then return end
 scan()
 for ragdoll,h in pairs(corpses) do
  if not IsValid(ragdoll) or CurTime()>h.untilTime then corpses[ragdoll]=nil
  else capture(ragdoll,h,true) end
 end
 -- NPCs have no PostPlayerDraw; their existing bone cache carries their gestures.
 local count=0
 for _,npc in ipairs(npcs) do
  if IsValid(npc) and npc:IsNPC() and npc:Health()>0 and not npc:IsDormant() and not npc:GetNoDraw()
   and npc:GetPos():DistToSqr(EyePos())<4096^2 then
   capture(npc,history(npc),false)
   count=count+1;if count>=8 then break end
  end
 end
end)
function D.WorldHistory(index,model)
 local h=histories[index]
 return h and h.model==model and h or nil
end
function D.WorldSlice(h,first,last)
 if not h then return end
 local out={entity=h.entity,model=h.model,frames={}}
 for i=1,h.count do
  local frame=h.frames[(h.head-h.count+i-1)%capacity+1]
  if frame[1]>=first-.1 and frame[1]<=last+.05 then
   -- Only the timestamp changes. Captured bone poses are immutable.
   local copy={unpack(frame)}
   copy[1]=math.Round(frame[1]-first,3)
   out.frames[#out.frames+1]=copy
  end
 end
 if #out.frames>=2 then return out end
end
timer.Create("GW4X.Killcam.WorldHistoryExpiry",5,0,function()
 for index,h in pairs(histories) do if CurTime()-(h.last or 0)>10 then histories[index]=nil end end
end)
hook.Add("PostCleanupMap","GW4X.Killcam.ClearWorldHistory",function()
 histories={};corpses=setmetatable({},{__mode="k"})
 candidates,npcs,nextScan={},{},0
end)
