local K=GW4X.Killcam
local function vector(a,b,i,t)
 return Vector(Lerp(t,a[i],b[i]),Lerp(t,a[i+1],b[i+1]),Lerp(t,a[i+2],b[i+2]))
end
local function angle(a,b,i,t)
 return LerpAngle(t,Angle(a[i],a[i+1],a[i+2]),Angle(b[i],b[i+1],b[i+2]))
end
local function bones(entity)
 local pair=entity.GW4XWorldPose
 if not pair then return end
 local a,b,t=pair[1],pair[2],pair[3]
 entity.GW4XWorldMatrices=entity.GW4XWorldMatrices or {}
 for index,first in ipairs(a[10]) do
  if #first==6 and K.Detail.CanWriteBone(entity,index-1) then
   local last=b[10][index]
   if not last or #last~=6 then last=first end
   local pos,ang=LocalToWorld(vector(first,last,1,t),angle(first,last,4,t),entity:GetPos(),entity:GetAngles())
   local matrix=entity.GW4XWorldMatrices[index] or Matrix()
   entity.GW4XWorldMatrices[index]=matrix
   matrix:SetTranslation(pos);matrix:SetAngles(ang)
   entity:SetBoneMatrix(index-1,matrix)
  end
 end
end
function K.ApplyActorDetail(s,actor)
 local world=s.detailData and s.detailData.world
 local entity=actor.entity
 if not IsValid(entity) or not world or world.entity~=actor.record.entity or world.model~=actor.record.model then return false end
 local clock=s.clock+K.DetailLead-s.clip.death
 local frames=world.frames
 if #frames<2 or clock<frames[1][1] or clock>frames[#frames][1]+.15 and not frames[#frames][11] then return false end
 local a,b,t=K.Sample(frames,clock)
 if b[1]-a[1]>.45 then return false end
 -- Never interpolate a corpse backwards into the still-living victim.
 if s.clock<s.clip.death and b[11] then
  if a[11] then return false end
  b,t=a,0
 end
 if s.clock>=s.clip.death and not a[11] and not b[11] then return false end
 if s.clock>=s.clip.death and not actor.recordedCorpse then
  -- Wait for a complete post-death recording before choosing this path.
  if not frames[#frames][11] then return false end
  if IsValid(actor.ragdoll) then return false end
  actor.recordedCorpse=true
 end
 if not actor.worldCallback then
  actor.worldCallback=entity:AddCallback("BuildBonePositions",bones)
 end
 entity.GW4XWorldPose={a,b,t}
 entity:SetPos(vector(a,b,2,t));entity:SetAngles(angle(a,b,5,t))
 if actor.recordedCorpse then actor.corpsePosition=entity:GetPos() end
 if entity:GetSequence()~=a[8] then entity:ResetSequence(a[8]) end
 local cycle=a[9]
 if a[8]==b[8] then
  local last=b[9];if last<cycle-.5 then last=last+1 end
  cycle=Lerp(t,cycle,last)%1
 end
 entity:SetCycle(cycle)
 entity:InvalidateBoneCache();entity:SetupBones()
 return true
end
