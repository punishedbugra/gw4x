GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- Reference options layout; Source settings are written only by user input.
GW4X.Options = GW4X.Options or {}
local O=GW4X.Options
local WHITE=Color(244,244,239)
local MUTED=Color(155,156,152)
local function T(text)return GW4X.Text and GW4X.Text(text)or text end
local function cv(name)return GetConVar(name)end
local function value(name,fallback)local c=cv(name)return c and c:GetString()or fallback or ""end
local protectedSettings={mat_setvideomode=true,mat_antialias=true,mat_vsync=true,mat_picmip=true,
 mat_forceaniso=true,mat_monitorgamma=true,mat_reduceparticles=true,snd_surround_speakers=true,m_pitch=true,sensitivity=true}
local function protected(name)
 return (IsConCommandBlocked and IsConCommandBlocked(name))or protectedSettings[name]==true
end
local function nativeOptions()
 gui.ActivateGameUI()
 RunConsoleCommand("gamemenucommand","OpenOptionsDialog")
end
local function set(name,v)
 if protected(name)then nativeOptions()return end
 if cv(name)then RunConsoleCommand(name,tostring(v))end
end
local function keyName(code)
 local names={[MOUSE_LEFT]="Left Mouse",[MOUSE_RIGHT]="Right Mouse",[MOUSE_MIDDLE]="Middle Mouse"}
 return names[code]and T(names[code])or(code and code>0 and string.upper(input.GetKeyName(code)or"")or T("Unbound"))
end
function O.Open(ctx)
 local frame,menu=ctx.frame,ctx.menu
 local w,h=frame:GetWide(),frame:GetTall()
 local s=h/1080
 GW4X.CreateFont("GW4XOptionHeading",{font="BankGothic Md BT",size=math.Round(42*s),weight=500,antialias=true})
 GW4X.CreateFont("GW4XOptionText",{font="Conduit ITC",size=math.Round(37*s),weight=200,antialias=true})
 for _,size in ipairs({30,24})do GW4X.CreateFont("GW4XOptionText"..size,{font="Conduit ITC",size=math.Round(size*s),weight=200,antialias=true})end
 local fitted={}
 local function fit(text,width)
  local key=text.."|"..width
  if not fitted[key]then
   for _,font in ipairs({"GW4XOptionText","GW4XOptionText30","GW4XOptionText24"})do
    fitted[key]=font;surface.SetFont(font);if surface.GetTextSize(text)<=width then break end
   end
  end
  return fitted[key]
 end
 local page,body,y,buttons,subpage
 local showVideo,showAudio,showAudioAdvanced,showControls,showVoice,showChat,showAdvanced,showHUD
 local function start(title,tab,back,full)
  ctx.clear()
  ctx.opaque(ctx.immersive or full==true, nil, ctx.immersive)
  frame.GW4XOptions=true
  frame.GW4XArtwork=ctx.immersive or full==true
  frame.GW4XOptionsFull=full==true
  frame.GW4XOptionsImmersive=ctx.immersive
  ctx.detail("",{})
  subpage=back or ctx.exit
  ctx.back(subpage)
  menu:SetVisible(not full)
  frame.GW4XHideHeading=full==true
  for name,button in pairs(buttons or {})do button.GW4XForcedSelected=false end
  page=vgui.Create("DPanel",frame)
  local x=math.floor(w*.55-426*s)
  page:SetPos(x,81*s)
  page:SetSize(math.max(810*s,w-x),h-81*s)
  page.Paint=function(_,width)
   draw.SimpleText(T(title),"GW4XOptionHeading",426*s,29*s,WHITE,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
  end
  ctx.content(page)
  body=vgui.Create("DScrollPanel",page)
  body:SetPos(0,63*s)body:SetSize(page:GetWide(),page:GetTall()-145*s)
  local bar=body:GetVBar()bar:SetWide(4*s)
  bar.Paint=function()end bar.btnUp.Paint=function()end bar.btnDown.Paint=function()end
  bar.btnGrip.Paint=function(_,bw,bh)surface.SetDrawColor(210,210,200,90)surface.DrawRect(0,0,bw,bh)end
  y=0
 end
 local function row(label,getter,change,enabled,field)
  local b=vgui.Create("DButton",body:GetCanvas())
  b:SetPos(0,y)b:SetSize((getter or field)and 810*s or 540*s,45*s)b:SetText("")b:SetCursor("blank")
  b.GW4XOptionLabel=label
  y=y+45*s
  b:SetEnabled(enabled~=false)
  b.Paint=function(self,bw,bh)
   local color=enabled==false and MUTED or WHITE
   local control=self.GW4XControl
   if (change or control)and(self:IsHovered()or control and(control:IsHovered()or control.Trapping))then
    local reverse=label:find("Restore",1,true) or label:find("Reset",1,true)
    GW4X.MenuScene.DrawSelection(reverse and "reverse" or "settings",0,reverse and 4.5*s or 0,bw,reverse and bh-9*s or bh)
   end
   local text=T(label)
   draw.SimpleText(text,fit(text,394*s),406*s,bh*0.5,color,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
   if getter then local text=T(getter());draw.SimpleText(text,fit(text,366*s),442*s,bh*0.5,color,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)end
  end
  b.DoClick=function()if change then ctx.sound("select")change(1)end end
  b.DoRightClick=function()if change then change(-1)end end
  b.OnCursorEntered=function()if change then ctx.sound("hover")end end
  return b
 end
 local function action(label,fn)row(label,nil,fn)end
 local function gap()y=y+45*s end
 local function divider()
  local p=vgui.Create("DPanel",body:GetCanvas());p:SetPos(0,y-1*s);p:SetSize(540*s,3*s)
  p.Paint=function()GW4X.MenuScene.DrawDivider(0,0,540*s)end
 end
 local function pending(label)row(label,function()return "To be added"end,nil,false)end
 local function choice(label,name,choices)
  local c=cv(name)
  local function matches(a,b)
   if tonumber(a)and tonumber(b)then return math.abs(tonumber(a)-tonumber(b))<0.00001 end
   return tostring(a)==tostring(b)
  end
  row(label,function()
   if c and name=="mat_antialias"and c:GetInt()<=1 then return "Off"end
   if c and name=="mat_forceaniso"and c:GetInt()<=1 then return "Bilinear"end
   for _,item in ipairs(choices)do if matches(item[2],value(name))then return item[1]end end
   return c and value(name)or"To be added"
  end,function(direction)
   local current=1
   for i,item in ipairs(choices)do if matches(item[2],value(name))then current=i end end
   set(name,choices[(current-1+direction)%#choices+1][2])
  end,c~=nil)
 end
 local function toggle(label,name)choice(label,name,{{"No",0},{"Yes",1}})end
 local function slider(label,name,minimum,maximum)
  local c=cv(name)
  local blocked=protected(name)
  local b=row(label,nil,blocked and nativeOptions or nil,c~=nil,true)
  local control=vgui.Create("DSlider",b)
  b.GW4XControl=control
  control:SetPos(442*s,8*s)control:SetSize(216*s,29*s)
  control:SetLockY(0.5)
  control:SetSlideX(c and math.Clamp((c:GetFloat()-minimum)/(maximum-minimum),0,1)or 0)
  control.Paint=function(_,sw,sh)surface.SetDrawColor(180,180,178,115)surface.DrawRect(0,sh/2-6*s,sw,12*s)end
  control.Knob:SetSize(5*s,18*s)
  control.Knob.Paint=function(_,kw,kh)surface.SetDrawColor(230,230,225)surface.DrawRect(0,0,kw,kh)end
  control.TranslateValues=function(_,x,slideY)if not blocked then set(name,minimum+x*(maximum-minimum))end return x,slideY end
  if blocked then control:SetMouseInputEnabled(false)control.Knob:SetMouseInputEnabled(false)end
  control:SetEnabled(c~=nil)
 end
 local function binder(label,code,update)
  local b=row(label,nil,nil,true,true)
  local bind=vgui.Create("DBinder",b)
  b.GW4XControl=bind
  bind:SetPos(442*s,0)bind:SetSize(368*s,45*s)bind:SetCursor("blank")
  bind:SetValue(code or 0)bind:SetText("")
  bind.Paint=function(self,bw,bh)
   draw.SimpleText(self.Trapping and T("Press a key")or keyName(self:GetValue()),"GW4XOptionText",0,bh/2,WHITE,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
  end
  bind.OnChange=function(self,new)self:SetText("")update(new)end
  local think=bind.Think
  bind.Think=function(self)
   if think then think(self)end
   if self:IsHovered()and not input.IsKeyTrapping()and input.WasKeyPressed(KEY_ENTER)then self:DoClick()end
  end
  if not page.GW4XBindHint then
   local hint=vgui.Create("DPanel",page);hint:SetPos(354*s,927*s);hint:SetSize(700*s,45*s)
   hint.Paint=function()draw.SimpleText(T("Press ENTER or CLICK to change"),"GW4XOptionText",0,22.5*s,MUTED,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)end
   page.GW4XBindHint=hint
  end
 end
 local function confirm(title,body,fn)
  local prior=ctx.exit
  local dialog=GW4X.MenuScene.Dialog(frame,title,body,{{"Yes",fn},{"No"}},
   {onclose=function()ctx.back(subpage or prior)end})
  ctx.back(function()dialog:Remove()end)
 end

 local function showBindings(group,title)
  start(title,"Controls",showControls,true)
  local controls=GW4X.Controls
  local function bindEntry(entry)binder(entry[1],controls.Code(entry),function(code)controls.Set(entry,code)end)end
  if group=="look"then
   slider("Mouse Sensitivity","sensitivity",0.1,10)
   choice("Invert Mouse","m_pitch",{{"No",0.022},{"Yes",-0.022}})
   gap();divider();toggle("Smooth Mouse","m_filter");pending("Free Look")
  end
  local actions={}
  if group=="actions"and controls then
   for _,entry in ipairs(controls.Rows.actions)do actions[entry[2]]=entry end
   for _,id in ipairs({"attack","Aim Down the Sight","aim","reload","nextweapon","melee","use"})do
    if actions[id]then bindEntry(actions[id])else pending(id)end
   end
  else
   for _,entry in ipairs(controls and controls.Rows[group]or{})do
    if group=="look"and entry[2]=="centerview"then pending("Hold Mouse Look")end
    bindEntry(entry)
   end
  end
  if group=="actions"and GW4X.LoadoutActions then
   for _,id in ipairs({"equipment","equipment_alt","tactical"})do
    for _,entry in ipairs(GW4X.LoadoutActions.Bindings)do if entry.id==id then
     binder(entry.id=="tactical"and"Throw Special Grenade"or entry.label,entry.cvar:GetInt(),function(code)GW4X.LoadoutActions.SetBinding(entry.id,code)end)
    end end
   end
  end
  if group=="actions"and controls then
   for _,label in ipairs({"Weapon Attachment","Inventory/Killstreak Reward","Secondary Inventory","Night Vision/Stopwatch"})do
    local streak=GW4X.Killstreaks
    if label=="Inventory/Killstreak Reward"and streak and streak.Binding then binder(label,streak.Binding:GetInt(),streak.SetBinding)else pending(label)end
   end
   gap();divider();bindEntry(actions.prevweapon);bindEntry(actions.scores)
  end
  if group=="look"then
   divider();toggle("Raw Mouse Input","m_rawinput")
  end
 end
 showAdvanced=function()
  start("Advanced Video","Video",showVideo,true)
  row("Aspect Ratio",function()return "Auto"end,nativeOptions)
  choice("Anti-Aliasing","mat_antialias",{{"Off",0},{"2x",2},{"4x",4},{"8x",8}})
  row("Screen Refresh Rate",function()return cv("mat_refreshrate")and value("mat_refreshrate").." Hz"or"System Default"end,nativeOptions)
  toggle("Sync Every Frame","mat_vsync");divider()
  toggle("Shadows","r_shadows")toggle("Specular Map","mat_specular")
  toggle("Depth of Field","pp_dof");divider();pending("Soften Smoke Edges")
  toggle("Ragdoll","cl_ragdoll_physics_enable")
  choice("Bullet Impacts","r_decals",{{"No",0},{"Yes",2048}});divider()
  row("Texture Quality",function()return "Manual"end,nativeOptions)
  choice("Texture Resolution","mat_picmip",{{"Low",2},{"Normal",1},{"High",0},{"Extra",-1}})
  pending("Normal Map Resolution");pending("Specular Map Resolution");divider()
  choice("Texture Filtering","mat_forceaniso",{{"Bilinear",0},{"2x",2},{"4x",4},{"8x",8},{"16x",16}})
  choice("Particle Detail","mat_reduceparticles",{{"High",0},{"Low",1}})
  toggle("Ragdoll Collisions","cl_ragdoll_collide");toggle("Cloud Overlay","gw4x_menu_cloud_overlay");action("HUD",showHUD)
 end
 showHUD=function()
  start("HUD","Video",showAdvanced,true)
  local settings={
   {"Disable HUD","codhud_quickdisable_hud"},{"Minimap","codhud_enable_minimap"},
   {"Score Counter","codhud_enable_scorebar"},{"Kill Feed","codhud_enable_killfeed"},
   {"Killstreak Notifications","gw4x_killstreak_feed"},
   {"Hitmarker","codhud_enable_hitmarker"},{"Weapon Info","codhud_enable_weaponinfo"},
  {"Weapon Prompts","codhud_enable_prompts"},{"Blood Defocus","iw4_cl_blood_overlay"},
   {"Kill Medals","codhud_enable_medals"},{"Outlined HUD Text","codhud_enable_outlinedtext"},
   {"Subtitles","codhud_enable_subtitles"},{"Show Callsign","codhud_enable_subtitles_callsign"},
   {"Scoreboard","codhud_enable_scoreboard"},{"XP Text","codhud_enable_xp"},
   {"Target Identification","codhud_enable_iff"},{"Friendly Death Icon","codhud_enable_deathicon"},
   {"Chat","codhud_enable_chat"},{"Header Notifications","codhud_enable_headers"}
  }
  slider("HUD Scale","codhud_scale",0.5,1.5)
  for _,entry in ipairs(settings)do toggle(entry[1],entry[2])end
  gap()toggle("Killcam","gw4x_killcam_client")
  toggle("Kill Cards","gw4x_callcards_kills")toggle("Announcement Cards","gw4x_callcards_announcements")
  toggle("Swap Emblem and Avatar","gw4x_callcards_flip")slider("Card Scale","gw4x_callcards_scale",0.5,3)
  slider("Low Health Threshold","lowhealtheffect_health",1,100)
 end
 showVideo=function()
  start("Video","Video")
  row("Resolution",function()return ScrW().."x"..ScrH()end,nativeOptions)
  row("Display Mode",function()return system.IsWindowed()and"Windowed"or"Fullscreen"end,nativeOptions)
  slider("Brightness","mat_monitorgamma",1.6,2.6);gap()
  action("Advanced Video",showAdvanced)
  ctx.detail(" ",{"We recommend using \"Optimal Video and Audio.\" Manually changing settings could result in poor performance."})
 end
 showAudioAdvanced=function()
  start("Sound","Audio",showAudio,true)
  slider("Music Volume","snd_musicvolume",0,1)
  slider("Voice Volume","voice_scale",0,1);toggle("Voice Receive","voice_enable")
  toggle("Menu Music","codhud_menu_music")toggle("Menu Sounds","codhud_menu_sounds")
  toggle("Announcer Voice","codhud_enable_announcer")toggle("Force English Announcer","codhud_enable_announcer_english")
  toggle("Battlechatter","gw4x_battlechatter_enable")slider("Battlechatter Volume","gw4x_battlechatter_volume",0,1)
  toggle("Low Health Heartbeat","lowhealtheffect_heartbeat")
  toggle("End-of-Match Music","codhud_enable_music")toggle("Ambient Music","codhud_enable_suspense")
 end
 showAudio=function()
  start("Sound","Audio")
  slider("Volume","volume",0,1)
  choice("Speaker Config","snd_surround_speakers",{{"Windows Default",-1},{"Headphones",0},{"Stereo",2},{"Quad",4},{"5.1",5},{"7.1",7}})
  gap();action("Advanced Audio",showAudioAdvanced)
 end
 showControls=function()
  start("Controls","Controls")
  for _,group in ipairs({{"Movement","movement"},{"Actions","actions"},{"Look","look"},{"Chat","chat"}})do
   action(group[1],function()showBindings(group[2],group[1])end)
  end
  divider();action("Reset Controls",function()confirm("Restore Defaults","Reset controls back to default settings?",function()if GW4X.Controls then GW4X.Controls.Reset()end showControls()end)end)
 end
 showVoice=function()
  start("Voice","Voice")
  local C=GW4X.Controls
  if C then local entry=C.Rows.chat[3]binder("Voice Chat",C.Code(entry),function(code)C.Set(entry,code)end)end
  slider("Record Level","voice_mixer_volume",0,1)
  local meter=row("Level Indicator",nil,nil,true,true)
  meter.PaintOver=function()
   surface.SetDrawColor(235,235,230);surface.DrawOutlinedRect(442*s,12*s,216*s,21*s)
   local ply=LocalPlayer();local level=IsValid(ply) and ply:IsSpeaking() and ply:VoiceVolume() or 0
   surface.SetDrawColor(170,200,140);surface.DrawRect(444*s,14*s,212*s*math.Clamp(level,0,1),17*s)
  end
  gap()
  choice("Mute All","voice_enable",{{"No",1},{"Yes",0}})
 end
 showChat=function()
  start("Chat","Chat")
  choice("Mute All","hud_saytext_time",{{"No",12},{"Yes",0}})
 end
 ctx.clearMenu()
 buttons={}
 for i,entry in ipairs({{"Video",showVideo},{"Audio",showAudio},{"Controls",showControls},{"Voice",showVoice},{"Chat",showChat}})do
  buttons[entry[1]]=ctx.button(menu,entry[1],(i-1)*45*s,entry[2],ctx.rail)
  buttons[entry[1]]:SetTall(45*s)
  buttons[entry[1]].GW4XSelectionKind="popup"
  buttons[entry[1]].GW4XPreserveCase=true
 end
 local optimal=ctx.button(menu,"Optimal Video and Audio",225*s,function()
  confirm("Optimal Video and Audio","Restore Optimal Video and Audio settings?",function()ctx.optimal()showVideo()end)
 end,ctx.rail)
 optimal:SetTall(45*s)
 optimal.GW4XSelectionKind="popup"
 optimal.GW4XPreserveCase=true
 local line=vgui.Create("DPanel",menu);line:SetPos(ctx.rail*.22,225*s);line:SetSize(ctx.rail*.78,3*s)
 line.Paint=function()GW4X.MenuScene.DrawDivider(0,0,ctx.rail*.78)end
 showVideo()
 -- Accessible to the reference capture harness and keyboard navigation.
 page.GW4XOptions=true
 O.Navigate=function(name)
  local routes={Video=showVideo,Audio=showAudio,Controls=showControls,Voice=showVoice,Chat=showChat,
   ["Advanced Video"]=showAdvanced,HUD=showHUD,Actions=function()showBindings("actions","Actions")end,
   Movement=function()showBindings("movement","Movement")end,Look=function()showBindings("look","Look")end}
  if routes[name]then routes[name]()end
 end
end
return O
