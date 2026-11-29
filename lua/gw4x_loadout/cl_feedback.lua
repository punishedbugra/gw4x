local F=GW4X.Feedback or {}
GW4X.Feedback=F
local root="gw4x/equipment/"
local painDuration=SoundDuration(root.."mp_painkiller_lp01.wav")
if painDuration<=0 then painDuration=2.8356 end
local function lobby(name)
 local menu=GW4X.CODPauseMenu
 if menu and menu.IsSetupOpen and menu.IsSetupOpen()then
  local scene=GW4X.MenuScene
  if scene and scene.PlayHUDSound then scene.PlayHUDSound(root..name..".wav")else surface.PlaySound(root..name..".wav")end
 end
end
gameevent.Listen("player_connect_client");gameevent.Listen("player_disconnect")
hook.Add("player_connect_client","GW4X.Lobby.Join",function()lobby("mp_player_join_gate")end)
hook.Add("player_disconnect","GW4X.Lobby.Leave",function()lobby("mp_player_leave_elec")end)
hook.Add("Think","GW4X.Feedback",function()
 local ply=LocalPlayer()
 local pain=IsValid(ply)and ply:Alive()and ply:GetNW2String("GW4X_Deathstreak","")=="painkiller"
  and ply:GetNW2Float("GW4X_DeathstreakUntil",0)>CurTime()
 if pain then
  F.pain=F.pain or CreateSound(ply,root.."mp_painkiller_lp01.wav")
  if F.pain and CurTime()>=(F.painAt or 0)then
   F.pain:Stop();F.pain:PlayEx(.65,100);F.painAt=CurTime()+painDuration
  end
 elseif F.pain then F.pain:Stop();F.pain=nil;F.painAt=nil end
 local untilAt=IsValid(ply) and ply:GetNW2Float("GW4X_FlashUntil",0) or 0
 local remaining=untilAt-CurTime()
 if remaining>0 and ply:Alive() then
  if F.flashAt~=untilAt then
   if F.flash then F.flash:Stop() end
   F.flash=CreateSound(ply,root.."weap_flashbang_tone.wav")
   if F.flash then F.flash:PlayEx(.72,100) end
   F.flashAt=untilAt
  end
  if F.flash then
   local duration=math.max(.2,ply:GetNW2Float("GW4X_FlashDuration",1))
   F.flash:ChangeVolume(.72*math.Clamp(remaining/duration,0,1),.09)
  end
 elseif F.flash then F.flash:Stop();F.flash,F.flashAt=nil,nil end

end)
hook.Add("GW4XCopycatUsed","GW4X.Feedback.Copycat",function()surface.PlaySound(root.."mp_steal_class.wav")end)
hook.Add("ShutDown","GW4X.Feedback.Stop",function()if F.pain then F.pain:Stop();F.pain=nil end;if F.flash then F.flash:Stop();F.flash=nil end end)
