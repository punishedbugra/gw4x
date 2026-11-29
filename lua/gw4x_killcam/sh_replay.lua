local K=GW4X.Killcam
K.Rate=20
K.History=180
K.NormalLead=4
K.FinalLead=3
K.DetailLead=4
K.PostTime=1
K.DetailWait=.7
K.MaxActors=4
K.MaxPacket=60000
K.MaxDecoded=524288
local detailed
if SERVER then
 detailed=CreateConVar("gw4x_killcam_pov_detail","1",{FCVAR_ARCHIVE,FCVAR_REPLICATED},"Record detailed replay rigs, skeletons and client audio.")
end
function K.Recording()
 local ordinary,final=GetConVar("gw4x_killcam_enable"),GetConVar("gw4x_final_killcam_enable")
 return ordinary and ordinary:GetBool() or final and final:GetBool()
end
function K.DetailedRecording()
 local setting=detailed or GetConVar("gw4x_killcam_pov_detail")
 return setting and setting:GetBool() and K.Recording()
end
-- Numbered frame fields keep clips small. All positions come from the server.
K.F={TIME=1,X=2,Y=3,Z=4,YAW=5,SEQUENCE=6,CYCLE=7,EX=8,EY=9,EZ=10,
 PITCH=11,AIMYAW=12,CLIP=13,WEAPON=14,VMSEQUENCE=15,VMCYCLE=16,FOV=17,ALIVE=18,EFFECTS=31,FLASH=32}
function K.Sample(frames,time)
 if not frames or #frames==0 then return end
 if time<=frames[1][1]then return frames[1],frames[1],0 end
 if time>=frames[#frames][1]then return frames[#frames],frames[#frames],0 end
 local low,high=2,#frames
 while low<high do
  local mid=math.floor((low+high)/2)
  if frames[mid][1]<time then low=mid+1 else high=mid end
 end
 local a,b=frames[low-1],frames[low]
 return a,b,math.Clamp((time-a[1])/math.max(b[1]-a[1],.0001),0,1)
end
function K.Position(a,b,t,eye)
 local i=eye and 8 or 2
 return Vector(Lerp(t,a[i],b[i]),Lerp(t,a[i+1],b[i+1]),Lerp(t,a[i+2],b[i+2]))
end
local function speed(time,death,final)
 if not final then return 1 end
 if time<death-1 then return 1 end
 if time<death then return Lerp(math.Clamp(time-(death-1),0,1),1,0.25)end
 if time<death+0.5 then return 0.25 end
 return Lerp(math.Clamp(time-death-0.5,0,1),0.25,1)
end
function K.Duration(_,final)return final and 7 or 5 end
local timelines={}
local function timeline(death)
 if timelines[death] then return timelines[death] end
 local frames,clock,total={{0,0}},0,0
 while clock<death+K.PostTime do
  local step=math.min(.005,death+K.PostTime-clock)
  total=total+step/speed(clock,death,true);clock=clock+step
  frames[#frames+1]={total,clock}
 end
 for _,frame in ipairs(frames) do frame[1]=frame[1]*7/total end
 local result={frames=frames,rate=total/7};timelines[death]=result;return result
end
function K.Speed(time,death,final)return speed(time,death,final)*(final and timeline(death).rate or 1) end
function K.Clock(elapsed,death,final)
 if not final then return math.min(elapsed,5) end
 local a,b,t=K.Sample(timeline(death).frames,elapsed)
 return Lerp(t,a[2],b[2])
end
function K.IsModernWarfareWeapon(weapon)
 return weapon.GetAllAttachmentsInUse ~= nil and weapon.GetTotalAttachmentOffset ~= nil
end
function K.UsesExternalAttachmentModels(weapon)
 return weapon.ARC9 or weapon.ArcCW or weapon.IsTFAWeapon
  or weapons.IsBasedOn(weapon:GetClass(), "tfa_gun_base")
end
