-- Independent, bounded queues; the Callsign catalog is the sole asset source.
local C=GW4X.Callsign
local function retireStandalone()
 if not hook.Remove then return end
 for _,entry in ipairs({{"HUDPaint","mw2-callcards-HudPaint"},{"AddToolMenuCategories","mw2cc_spawnmenu_options"},
  {"PopulateToolMenu","mw2cc_spawnmenu_options"},{"InitPostEntity","mw2cc_sendcosmetics"}})do hook.Remove(entry[1],entry[2])end
end
retireStandalone()
hook.Add("InitPostEntity","GW4X.Callsign.RetireStandalone",retireStandalone)
hook.Add("OnReloaded","GW4X.Callsign.RetireStandalone",retireStandalone)
local queues={kills={},announcements={}}
local allowKills=CreateClientConVar("gw4x_callcards_kills","1",true,false)
local allowAnnouncements=CreateClientConVar("gw4x_callcards_announcements","1",true,false)
local flip=CreateClientConVar("gw4x_callcards_flip","1",true,false)
local scale=CreateClientConVar("gw4x_callcards_scale","1",true,false,"Callingcard scale",0.5,3)
local function T(value,...)return GW4X.Text and GW4X.Text(value,...)or value end
local function upper(value)return GW4X.UpperText and GW4X.UpperText(value)or string.upper(value)end
function C.ClearCards()
 for _,queue in pairs(queues)do table.Empty(queue)end
end
local function push(card,announcement)
 local queue=announcement and queues.announcements or queues.kills
 if #queue>=8 then table.remove(queue,2)end
 card.duration=announcement and 5 or 3
 card.announcement=announcement
 queue[#queue+1]=card
end
function C.QueueCard(card,announcement)push(card,announcement==true)end
local function readCard()
 local card={player=net.ReadEntity(),banner=net.ReadString(),emblem=net.ReadString(),title=net.ReadString(),
  name=net.ReadString(),xp=net.ReadFloat()}
 if string.sub(card.name,1,1)=="#"then card.name=language.GetPhrase(string.sub(card.name,2))end
 return card
end
net.Receive("GW4X_CallsignDeath",function()
 local card=readCard();card.victim=net.ReadBool()
 if allowKills:GetBool()then card.comment=card.victim and "Killed By"or"You Killed";push(card,false)end
end)
net.Receive("GW4X_CallsignAnnouncement",function()
 local card=readCard();card.comment=net.ReadString()
 if allowAnnouncements:GetBool()then push(card,true)end
end)
local function render(card,x,y,s)
 local alpha=255
 local bottom = card.bottomAlpha or 255
 C.DrawBackground("248x48", x, y, 370*s, 100*s, alpha)
 local banner=C.Find("banners",card.banner)or C.Assets.banners[1]
 local emblem=C.Find("emblems",card.emblem)or C.Assets.emblems[1]
 C.DrawAsset(banner,x+15*s,y+10*s,250*s,45*s,alpha)
 if card.title~=""then draw.SimpleTextOutlined(card.title,C.FitFont(card.title,27*s,240*s),x+140*s,y+32*s,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,color_black)end
 local name=upper(utf8.sub(card.name or "Player",1,32))
 draw.SimpleTextOutlined(name,C.FitFont(name,22*s,250*s,true),x+15*s,y+68*s,color_white,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,1,color_black)
 C.DrawBackground("248x20", x, y+100*s, 370*s, 30*s, bottom)
 if flip:GetBool() then
  C.DrawAsset(emblem,x+280*s,y+10*s,80*s,80*s)
  C.DrawRank(card.player,x+360*s,y+102*s,25*s,bottom,card.xp)
 else
  C.DrawRank(card.player,x+360*s,y+25*s,45*s,alpha,card.xp)
  C.DrawAsset(emblem,x+335*s,y+102*s,25*s,25*s,bottom)
 end
 local comment=card.comment or ""
 local kills=tonumber(string.match(comment,"^killstreak:(%d+)$"))
 if kills then
  local ordinal=GW4X.IsTurkish and GW4X.IsTurkish()and(tostring(kills)..".")or string.upper(string.CardinalToOrdinal(kills))
  comment=T("%s KILLSTREAK!",ordinal)
 else comment=T(comment)end
 local commentX = card.announcement and x+10*s+(card.commentOffset or 0) or x+180*s
 local commentY = card.announcement and y+100*s or y-32*s
 local align = card.announcement and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER
 local visible = card.announcement and (card.commentAlpha or 0) or 255
 C.DrawGlowingText(comment,36*s,commentX,commentY,visible,align,TEXT_ALIGN_TOP)
end
hook.Add("HUDPaint","GW4X.Callsign.Cards",function()
 if GW4X and GW4X.CombatHUDHidden and GW4X.CombatHUDHidden(true) then return end
 local scene,menu=GW4X.MenuScene,GW4X.CODPauseMenu
 local blocked=scene and scene.IsActive and scene.IsActive()or menu and menu.IsOpen and menu.IsOpen()
 blocked=blocked or GW4X.Killcam and GW4X.Killcam.IsActive()or hook.Run("HUDShouldDraw","GW4XCallsignCard")==false
 for _,queue in pairs(queues)do
  local card=queue[1]
  if card then
   -- Start the lifetime when displayed, so waiting cards retain their full animation.
   if not blocked then
    if not card.started then
     card.started=RealTime()
     surface.PlaySound("gw4x/callsigns/mp_cardslide_v6.wav")
    end
    local elapsed=RealTime()-card.started
    if elapsed>card.duration then table.remove(queue,1)
    else
     local s=ScrH()/480*0.45*scale:GetFloat()
     local width,height=370*s,130*s
     local enter=1-math.exp(-30*elapsed)
     local leave=math.max(0,elapsed-card.duration*0.8)
     local move=enter*math.exp(-5*leave)
     local x,y
     if card.announcement and card.comment=="Tactical Nuke"then
      local unit=ScrH()/1080
      local cardScale=unit*scale:GetFloat()
      x=ScrW()-478*cardScale+(1-move)*(ScrW()*2);y=64*unit
      C.DrawCard(card.player,x,y,468*cardScale,108*cardScale,{compact=true,banner=card.banner,emblem=card.emblem,title=card.title,name=card.name})
      draw.SimpleTextOutlined(T(card.comment),C.Font(36*cardScale,true),x+20*cardScale,y+108*cardScale,
       color_white,TEXT_ALIGN_LEFT,TEXT_ALIGN_TOP,2,color_black)
     elseif card.announcement then
      x=(ScrW()-width)*0.975+(1-move)*(ScrW()*2);y=(ScrH()-height)*0.125
      local reveal=math.max(0,elapsed-card.duration*0.3)
      card.commentOffset=ScrW()*2*math.exp(-30*reveal)
      card.commentAlpha=reveal>0 and 255 or 0
      card.bottomAlpha=255*math.exp(-30*reveal)
      render(card,x,y,s)
     else
      local incoming = math.Clamp(elapsed / .42, 0, 1)
      local outgoing = math.Clamp((elapsed - card.duration + .55) / .55, 0, 1)
      local restingY = ScrH() - height - 18*s
      local hiddenY = ScrH() + 100*s
      local offset = math.max((1 - incoming)^3, outgoing^3)
      x=(ScrW()-width)*0.5
      y=Lerp(offset,restingY,hiddenY)
      render(card,x,y,s)
     end
    end
   elseif card.started then card.started=card.started+RealFrameTime()end
  end
 end
end)
hook.Add("GW4XKillcamChanged","GW4X.Callsign.Replay",function(active)if active then C.ClearCards()end end)
hook.Add("PostCleanupMap","GW4X.Callsign.Cleanup",C.ClearCards)
hook.Add("ShutDown","GW4X.Callsign.Shutdown",C.ClearCards)
