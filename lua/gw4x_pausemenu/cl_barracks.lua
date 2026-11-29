local B={Awards=include("gw4x_pausemenu/cl_reference_catalog.lua")}
GW4X.Barracks=B
local C,S=GW4X.Callsign,GW4X.MenuScene
local function T(v)
 if v=="ACCOLADES" or v=="CHALLENGES"then return GW4X.UpperText(GW4X.Text(v=="ACCOLADES" and "Accolades" or "Challenges"))end
 if v:sub(-1)==":"then return (GW4X.Text(v:sub(1,-2)):gsub(":%s*$",""))..":"end
 return GW4X.Text(v)
end
local function stats()return CoDHUD_GetStats and CoDHUD_GetStats("mw2") or {}end
local wrapped={}
local function wrap(value,width,size)
 value=T(value):gsub("\\n","\n")
 local key=value..width..size;local cached=wrapped[key]
 if cached then return cached end
 surface.SetFont(C.Font(size*ScrH()/1080))
 local lines={}
 for _,paragraph in ipairs(string.Explode("\n",value))do
  local line=""
  for word in paragraph:gmatch("%S+")do
   if line~="" and surface.GetTextSize(line.." "..word)>width then lines[#lines+1]=line;line=word else line=line=="" and word or line.." "..word end
  end
  lines[#lines+1]=line
 end
 wrapped[key]=table.concat(lines,"\n");return wrapped[key]
end
local function text(v,x,y,size,heading,align,color)
 draw.SimpleText(T(tostring(v)),C.Font(size*ScrH()/1080,heading),x,y,color or color_white,align or TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
end
local function image(name,x,y,w,h)S.DrawImage(C.Material({path="gw4x/pausemenu/reference/"..name..".png"}),x,y,w,h)end
local function arrow(parent,x,y,h,direction,click,cropped)
 local b=vgui.Create("DButton",parent);b:SetPos(x,y);b:SetSize(h/2,h);b:SetText("");b:SetCursor("blank")
 b.Paint=function(self)C.DrawArrow(0,0,h,direction,self:IsHovered(),cropped)end;b.DoClick=click
 return b
end
local xpGradient=Material("vgui/gradient-r")
local awardFile="gw4x_accolades.json"
local awardsUnlocked=util.JSONToTable(file.Read(awardFile,"DATA") or "{}") or {}
local noticeFile="gw4x_new_unlocks.json"
local notices=util.JSONToTable(file.Read(noticeFile,"DATA") or "{}") or {}
notices.pro=notices.pro or {}
notices.callsign=notices.callsign or {}
notices.award=notices.award or {}
local badge=Material("gw4x/pausemenu/reference/specialty_new.png","smooth")
-- Soft green halo behind the badge, as MW2 (built from specialty_new.png, padded to twice its size).
local badgeGlow=Material("gw4x/pausemenu/reference/specialty_new_glow.png","smooth")

function B.HasNew(group,id)
 return id and notices[group][id]==true or id==nil and next(notices[group])~=nil
end
-- Any unseen id in the group starting with prefix (cardtitle_ / cardicon_); kept until a notice changes.
local prefixCache={}
function B.HasNewPrefix(group,prefix)
 local key=group..prefix
 if prefixCache[key]==nil then
  prefixCache[key]=false
  for id,unseen in pairs(notices[group]) do if unseen and id:sub(1,#prefix)==prefix then prefixCache[key]=true break end end
 end
 return prefixCache[key]
end

local function flagNew(group,id,unseen)
 if B.HasNew(group,id)==(unseen==true) then return end
 prefixCache={}
 notices[group][id]=unseen
 file.Write(noticeFile,util.TableToJSON(notices))
end

function B.SeeNew(group,id) flagNew(group,id,nil) end
-- A title or emblem whose challenge tier was just completed (cl_challenge.lua).
hook.Add("GW4XCallsignUnlocked","GW4X.Barracks.New",function(id) flagNew("callsign",id,true) end)

-- Prestige: one rank up, back to level 1. XP (and with it killstreak unlock tokens), challenges and Pro
-- progress reset; titles, emblems, accolades and stats stay.
function B.EnterPrestige()
 local stats=CoDHUD_GetStats("mw2")
 stats.prestige=math.min((stats.prestige or 0)+1,10)
 stats.xp=0
 CoDHUD_Stats.challengescompleted={}
 CoDHUD_UpdateLevel("mw2")
 CoDHUD_SendStatsToServer()
 for name,value in pairs({gw4x_callsign_killstreaks=GW4X.Killstreaks.DefaultRewards,gw4x_killstreak_unlocks=""}) do RunConsoleCommand(name,value) end
 net.Start("GW4X_ResetAll");net.SendToServer() -- clears Pro challenge progress on the server
end

-- Reset All: rank/XP, stats, challenges, Pro progress, accolades, "new" badges, callsign and killstreak unlocks.
-- Custom class setups are kept. Unlock All turns off; the Barracks easter egg stays revealed.
function B.ResetAll()
 notices,awardsUnlocked,prefixCache={pro={},award={},callsign={}},{},{}
 file.Delete(noticeFile);file.Delete(awardFile)
 if CoDHUD_Stats and CoDHUD_SaveStats then
  CoDHUD_Stats.huds,CoDHUD_Stats.challengescompleted={},{}
  CoDHUD_SaveStats()
  CoDHUD_SendStatsToServer()
 end
 for name,value in pairs({gw4x_unlock_all="0",gw4x_callsign_title="",gw4x_callsign_banner="",gw4x_callsign_card_emblem="",
  gw4x_callsign_killstreaks=GW4X.Killstreaks.DefaultRewards,gw4x_killstreak_unlocks=""}) do RunConsoleCommand(name,value) end
 net.Start("GW4X_ResetAll");net.SendToServer()
end

-- plain: just the badge, as on MW2's menu rows; titles, emblems and the rest keep the halo.
function B.DrawNew(x,y,scale,plain)
 local w,h=82*scale,40*scale
 if not plain then
  surface.SetMaterial(badgeGlow)
  surface.SetDrawColor(255,255,255,150) -- a soft halo, as MW2
  surface.DrawTexturedRect(x-w/2,y-h/2,w*2,h*2)
 end
 surface.SetMaterial(badge)
 surface.SetDrawColor(255,255,255,255)
 surface.DrawTexturedRect(x,y,w,h)
end

net.Receive("GW4X_ProUnlocked",function()
 local id=net.ReadString()
 local loadouts=GW4X.Loadouts
 if not loadouts or not loadouts.ProChallenges[id] then return end
 flagNew("pro",id,true)
 local xp=CoDHUD_GetStats("mw2").xp or 0
 CoDHUD_AddScore(loadouts.ProRewardXP)
 CoDHUD.MatchChallengeXP=(CoDHUD.MatchChallengeXP or 0)+(CoDHUD_GetStats("mw2").xp or xp)-xp
end)
local function clippedImage(name,x,y,w,h,fraction,color)
 if fraction<=0 then return end
 local mat=C.Material({path="gw4x/pausemenu/reference/"..name..".png"})
 surface.SetMaterial(mat)
 surface.SetDrawColor(color or color_white)
 surface.DrawTexturedRectUV(x,y,w*fraction,h,0,0,fraction,1)
end
function B.Record(parent,onSecret)
 local w,h=parent:GetWide(),parent:GetTall();local s=h/1080
 local p=vgui.Create("DPanel",parent);p:SetPos(w*.68125,122*s);p:SetSize(w*.24375,836*s)
 -- Easter egg: ten clicks on the XP Required bar reveal Unlock All.
 local clicks=0
 p.OnMousePressed=function(self,code)
  local bar=self.XPBar
  local mx,my=self:CursorPos()
  if code~=MOUSE_LEFT or not bar or not onSecret or mx<bar[1] or mx>bar[1]+bar[3] or my<bar[2] or my>bar[2]+bar[4] then return end
  clicks=clicks+1
  if clicks==10 then onSecret() end
 end
 p.Paint=function(self,pw)
  local d=stats()
  local xp=d.xp or 0
  local level,rank=CalculateLevelFromXP(xp,"mw2")
  local hud=CoDHUD.mw2
  local nextRank=hud.Levels[level+1]
  local target=nextRank and nextRank[2] or xp
  local time=math.max(0,tonumber(d.timeplayed) or 0)
  local fraction=nextRank and math.Clamp((xp-rank[2])/math.max(1,target-rank[2]),0,1) or 1
  local function name(entry)
   return entry and language.GetPhrase(hud.LevelData.nameprefix..entry[4]) or T("None")
  end
  C.DrawCard(LocalPlayer(),0,0,pw,158*s,{xp=xp})
  local rows={{"Rank",name(rank),level},{"XP",xp},{"Next",nextRank and name(nextRank) or T("Prestige"),nextRank and level+1},
   {"XP Required",math.max(0,target-xp)},{"Score",d.score},
   {"Wins",d.wins},{"Losses",d.losses},{"Ties",d.ties},{"Win Streak",d.winstreak},
   {"Kills",d.kills},{"Headshots",d.headshots},{"Assists",d.assists},{"Streak",d.killstreak},{"Deaths",d.deaths},{"Time Played",string.NiceTime(time)}}
  for i,row in ipairs(rows)do
   local y=(162+(i-1)*45)*s
   local emphasized=i==1 or i==3 or i==5 or i==10 or i>=14
   if emphasized then surface.SetDrawColor(0,0,0,100) else surface.SetDrawColor(170,170,166,36) end
   surface.DrawRect(0,y,pw,45*s)
   local color=emphasized and color_white or Color(192,192,187)
   if i==4 then
    local wide=math.min(pw*.385,180*s)
    local x,barH=pw-wide,math.min(wide/4,36*s)
    local top=y+(45*s-barH)/2
    clippedImage("progress_bar_background",x,top,wide,barH,1,Color(44,43,38,190))
    clippedImage("progress_bar_background",x,top,wide,barH,fraction,Color(128,100,52))
    if fraction>0 then
     surface.SetMaterial(xpGradient)
     surface.SetDrawColor(238,207,108,210)
     surface.DrawTexturedRect(x,top+barH*.125,wide*fraction,barH*.75)
    end
    local mx,my=self:CursorPos()
    local hovered=mx>=x and mx<=x+wide and my>=top and my<=top+barH
    self.XPBar={x,top,wide,barH}
    clippedImage(hovered and "progress_bar_frame_sel" or "progress_bar_frame",x,top,wide,barH,1)
   end
   local icon=row[3] and CoDHUD.RankIcon(row[3],d.prestige)
   if icon then S.DrawImage(icon,pw-38*s,y+4*s,37*s,37*s) end
   text(row[1]..":",10*s,y+22.5*s,32,false,TEXT_ALIGN_LEFT,color)
   text(row[2] or 0,pw-(icon and 43 or 3)*s,y+22.5*s,32,false,TEXT_ALIGN_RIGHT,color)
  end
 end
 return p
end
function B.Accolades(parent)
 local w,h=parent:GetWide(),parent:GetTall();local s=h/1080
 local p=vgui.Create("DPanel",parent);p:SetSize(w,h);p:SetZPos(50)
 local page,hovered,grid=1,1,vgui.Create("DPanel",p);grid:SetSize(w,h);grid.Paint=nil
 p.Paint=function()
  S.DrawSubmenuBackground(0,144*s,w,606*s,80)
  surface.SetDrawColor(0,0,0,110);surface.DrawRect(0,750*s,w,144*s)
  text("ACCOLADES",w/2,110*s,42,true,TEXT_ALIGN_CENTER)
  text(T("gw4x.page").." "..page.."/6",w*.8125,162*s,28,true,TEXT_ALIGN_RIGHT)
  local a=B.Awards[hovered]
  text(GW4X.UpperText(T(a[1])),w/2,802*s,40,true,TEXT_ALIGN_CENTER)
  text(a[2],w/2,850*s,32,false,TEXT_ALIGN_CENTER)
 end
 local rebuild
 rebuild=function()
  grid:Clear()
  for i=1,18 do
   local index=(page-1)*18+i;local a=B.Awards[index]
   local b=vgui.Create("DButton",grid);b:SetPos(w*.234375+((i-1)%6)*174*s,(216+math.floor((i-1)/6)*168)*s)
   b:SetSize(144*s,144*s);b:SetText("");b:SetCursor("blank")
   b.Paint=function(self,bw,bh)
    if self:IsHovered() then C.DrawHover(0,0,bw,bh) end
    image("award_"..(awardsUnlocked[a[1]] and a[3] or "locked"),0,0,bw,bh)
    if awardsUnlocked[a[1]] then
     -- Times earned, as MW2 (older saves stored true for once).
     local clipping=DisableClipping(true)
     draw.SimpleTextOutlined("x"..(tonumber(awardsUnlocked[a[1]]) or 1),C.Font(32*s),bw+2*s,bh-16*s,color_white,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER,1.5*s,Color(0,0,0,200))
     DisableClipping(clipping)
    end
    if B.HasNew("award",a[1]) then B.DrawNew(bw-68*s,0,s*.8) end
   end
   b.OnCursorEntered=function()
    hovered=index
    B.SeeNew("award",a[1])
    surface.PlaySound("gw4x/pausemenu/ui_over_v2.mp3")
   end
  end
  for _,direction in ipairs({-1,1})do
   if direction<0 and page>1 or direction>0 and page<6 then
    arrow(grid,w*(direction<0 and .1833 or .7833),388*s,144*s,direction,function()page=page+direction;hovered=(page-1)*18+1;rebuild()end)
   end
  end
 end
 p.OnMouseWheeled=function(_,delta)local n=math.Clamp(page+(delta>0 and -1 or 1),1,6);if n~=page then page=n;hovered=(page-1)*18+1;rebuild()end end
 rebuild();return p
end
local categories={
 {"PRIMARY WEAPONS","MW2_CHALLENGE_PRIMARY_WEAPONS_HINT","primary"},{"SECONDARY WEAPONS","MW2_CHALLENGE_SECONDARY_WEAPONS_HINT","secondary"},
 {"PERKS","Upgrade your perks by completing these challenges."}
}
for _,category in ipairs(GW4X.Challenges.Categories) do if not category.hidden then categories[#categories+1]={category.title,category.hint,data=category} end end
local families={primary={{"ASSAULT RIFLES","assault_rifles"},{"SUB MACHINE GUNS","submachine_guns"},{"LIGHT MACHINE GUNS","light_machine_guns"},{"SNIPER RIFLES","sniper_rifles"},{"RIOT SHIELD","riot_shield"}},
 secondary={{"MACHINE PISTOLS","machine_pistols"},{"SHOTGUNS","shotguns"},{"HANDGUNS","handguns"},{"LAUNCHERS","launchers"}}}
-- MW2's weapon tiers (sv_logic.lua): Marksman counts kills, Expert headshots.
local weaponTiers={marksman={10,250,25,1000,75,2000,150,5000,300,10000,500,10000,750,10000,1000,10000},
 expert={5,500,15,1000,30,2500,75,5000,150,10000,250,10000,350,10000,500,10000}}
local function phrase(key,...)
 local value=language.GetPhrase(key)
 for index,arg in ipairs({...}) do value=value:gsub("&&"..index,tostring(arg)) end
 return value
end
-- Locked categories: their rank, or the first prestige for Prestige (Unlock All opens everything).
local function categoryLock(category)
 if not category or GW4X.Loadouts.UnlockAll(LocalPlayer()) then return end
 local d=stats()
 if category.level<0 then return (d.prestige or 0)<1 and T(category.hint) or nil end
 if (CalculateLevelFromXP and CalculateLevelFromXP(d.xp or 0,"mw2") or 1)>=category.level then return end
 local rank=CoDHUD.mw2.Levels[category.level]
 return phrase("gw4x.perk.unlockrank",language.GetPhrase(CoDHUD.mw2.LevelData.nameprefix..rank[4]),category.level)
end
-- One challenge: its name with the tier being worked on, that tier's target and XP, or done.
local function entry(name,description,tiers,value,tiered,needs)
 local done=0
 for index=1,#tiers,2 do if value>=tiers[index] then done=done+1 end end
 local count=#tiers/2
 local tier=math.min(done+1,count)
 local text=language.GetPhrase(description):gsub("\\n"," ")
 return {name..(tiered and language.GetPhrase("MW2_CHALLENGE_LEVEL_"..tier) or ""),
  description=text:find("%%s") and text:format(tiers[tier*2-1]) or text,
  value=math.min(value,tiers[tier*2-1]),target=tiers[tier*2-1],xp=tiers[tier*2],done=done>=count,needs=needs}
end
local grey,dim,line=Color(200,200,195),Color(150,151,147),Color(220,220,214,70)
function B.Challenges(parent,ctx)
 local w,h=parent:GetWide(),parent:GetTall();local s=h/1080
 local panel,show
 if GW4X.Challenges.Request then GW4X.Challenges.Request() end
 show=function(entries,previous,crumbs,heading)
  if IsValid(panel)then panel:Remove()end
  panel=vgui.Create("DPanel",parent);panel:SetSize(w,h);panel:SetZPos(50);ctx.content(panel)
  local selected=entries[1];local depth=#(crumbs or {});local band=(144+depth*45)*s
  panel.Paint=function()
   text("CHALLENGES",624*s,110*s,42,true,TEXT_ALIGN_RIGHT)
   if heading then
    -- A challenge list, as MW2: name and tier on the left, progress or DONE beside it, details on the right.
    S.DrawSubmenuBackground(0,144*s,w,855*s,80)
    text(heading,960*s,110*s,42,true,TEXT_ALIGN_LEFT)
    if not selected then return end
    S.DrawSelection("reverse",927*s,149*s,w-927*s,36*s)
    text(selected[1],960*s,167*s,32)
    draw.DrawText(wrap(selected.description or selected[2] or "",613*s,32),C.Font(32*s),960*s,194*s,grey)
    surface.SetDrawColor(line)
    surface.DrawRect(960*s,324*s,613*s,2*s)
    local status=selected.needs and T("Requires").." "..T(selected.needs) or selected.done and language.GetPhrase("MW2_CHALLENGE_COMPLETE")
     or selected.target and language.GetPhrase("MW2_CHALLENGE_PROGRESS_X_OF_Y"):gsub("%%s",selected.value):gsub("&&2",selected.target)
    if status then text(status,960*s,347*s,32,false,TEXT_ALIGN_LEFT,grey) end
    if selected.xp and not selected.done and not selected.needs then
     surface.DrawRect(960*s,460*s,613*s,2*s)
     text(phrase("gw4x.perk.reward",selected.xp),960*s,481*s,32,false,TEXT_ALIGN_LEFT,grey)
    end
    return
   end
   if depth>0 then
    S.DrawSubmenuBackground(0,band,w,(#entries*45+9)*s,112)
    S.DrawSubmenuHeader(0,144*s,630*s,depth*45*s)
    for i,label in ipairs(crumbs)do text(label,153*s,(121.5+i*45)*s,32,true)end
   end
   text(selected[1],w*(depth>0 and .4375 or .81),band+21*s,32,true,depth>0 and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
   if selected.icon then S.DrawImage(selected.icon,w*.4375,band+45*s,440*s,180*s)end
   local info=selected.lock or selected.live and selected.live() or T(selected[2] or "To be added")
   draw.DrawText(wrap(info,w*.375,32),C.Font(32*s),depth>0 and w*.4375 or w*.81,band+(selected.icon and 240 or 65)*s,color_white,depth>0 and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
  end
  ctx.back(previous or ctx.exit)
  for i,item in ipairs(entries)do
   local b=vgui.Create("DButton",panel)
   local yy=depth>0 and band+(i-1)*45*s or (144+(i-1)*45+(i>4 and 9 or 0)+(i==#entries and i>4 and 18 or 0))*s
   b:SetPos(0,heading and (144+(i-1)*40.5)*s or yy);b:SetSize((depth>0 or heading)and 630*s or 700*s,heading and 40.5*s or 45*s);b:SetText("");b:SetCursor("blank")
   b.Paint=function(self,bw,bh)
    local off=item.lock or item.needs
    if self:IsHovered() and not item.lock then S.DrawSelection("popup",0,4.5*s,bw,bh-9*s,nil,630*s)end
    text(item[1],(depth>0 and 153 or 624)*s,bh/2,32,false,depth>0 and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT,off and dim or color_white)
    local showNew=item.pro and B.HasNew("pro",item.pro) or item.perks and B.HasNew("pro")
    if heading or showNew then
     local clipping=DisableClipping(true)
     if heading and item.done then text(GW4X.UpperText(GW4X.Text("Done")),733*s,bh/2,26,true,TEXT_ALIGN_LEFT,grey)
     elseif heading and item.target and not item.needs then
      -- MW2's progress bar for the tier being worked on.
      surface.SetDrawColor(0,0,0,230);surface.DrawRect(733*s,bh/2-8*s,90*s,16*s)
      surface.SetDrawColor(205,205,198);surface.DrawRect(733*s,bh/2-8*s,90*s*item.value/item.target,16*s)
     end
     if showNew then B.DrawNew(675*s,(bh-45*s)/2,s*1.12,true) end
     DisableClipping(clipping)
    end
   end
   b.OnCursorEntered=function()
    selected=item
    if item.pro then B.SeeNew("pro",item.pro) end
    surface.PlaySound("gw4x/pausemenu/ui_over_v2.mp3")
   end
   b.DoClick=function()if item.open and not item.lock then item.open()end end
  end
 end
 local root,group,weaponList
 -- Every weapon enabled in Game Rules gets its Marksman and Expert challenges, whatever its base.
 weaponList=function(category,family)
  local rows={};local d=stats()
  for _,definition in ipairs(weapons.GetList())do
   local class=definition.ClassName or ""
   if GW4X.Loadouts.IsLoadoutWeaponClass(class) and GW4X.Loadouts.GetWeaponFamily(class,definition)==family[2]then
    local stored=weapons.GetStored(class) or definition
    local name=language.GetPhrase(stored.PrintName or class)
    local row={name,"MW2_CHALLENGE_PRIMARY_WEAPONS_HINT",icon=C.Material({path=stored.IconOverride or "entities/"..class..".png"})}
    row.live=function()return T("Kills")..": "..((d.weaponkills or {})[class] or 0).."\n"..T("Headshots")..": "..((d.weaponheadshots or {})[class] or 0)end
    row.open=function()
     local detail={}
     for _,kind in ipairs({{"marksman","MW2_CHALLENGE_GET_N_KILLS",(d.weaponkills or {})[class]},{"expert","MW2_CHALLENGE_GET_N_HEADSHOTS",(d.weaponheadshots or {})[class]}})do
      local item=entry(name,kind[2],weaponTiers[kind[1]],kind[3] or 0,false)
      local tier=1
      for index=1,#weaponTiers[kind[1]],2 do if (kind[3] or 0)>=weaponTiers[kind[1]][index] then tier=math.min(tier+1,8) end end
      if not item.done then item[1]=name..language.GetPhrase("MW2_CHALLENGE_"..string.upper(kind[1]).."_"..tier) end
      detail[#detail+1]=item
     end
     show(detail,function()weaponList(category,family)end,nil,name)
    end
    rows[#rows+1]=row
   end
  end
  table.sort(rows,function(a,b)return a[1]<b[1]end)
  if #rows==0 then rows={{"To be added"}}end
  show(rows,function()group(category)end,{category[1],family[1]})
 end
 group=function(category)
  local rows={}
  if category[1]=="PERKS"then
   for _,slot in ipairs(GW4X.Loadouts.PerkRoster or {})do for _,perk in ipairs(slot.perks or {})do
    local challenge=GW4X.Loadouts.ProChallenges[perk.id]
    local current=GW4X.Loadouts.ProProgress(LocalPlayer(),perk.id)
    local item={T(perk.namePhrase or perk.name).." "..T("Pro"),pro=perk.id,description=GW4X.Text("MW2_CHALLENGE_"..challenge[2],challenge[1]),
     value=challenge[3] and tonumber(string.format("%.2f",current)) or math.floor(current),target=challenge[1],xp=5000,done=current>=challenge[1]}
    rows[#rows+1]=item
   end end
   show(rows,root,nil,category[1]);return
  end
  if category.data then
   local progress=GW4X.Challenges.Progress
   for _,row in ipairs(category.data)do
    rows[#rows+1]=entry(GW4X.Text("MW2_CHALLENGE_"..row[2]),"MW2_CHALLENGE_"..row[3],row[5],progress[row[1]] or 0,row[4],row[6])
   end
   show(rows,root,nil,category[1]);return
  end
  for _,family in ipairs(families[category[3]] or {})do rows[#rows+1]={family[1],"To be added",open=function()weaponList(category,family)end}end
  show(rows,root,{category[1]})
 end
 root=function()
  local rows={}
  for _,category in ipairs(categories)do
   rows[#rows+1]={category[1],category[2],perks=category[1]=="PERKS",lock=categoryLock(category.data),open=function()group(category)end}
  end
  show(rows,ctx.exit)
 end
 root();return panel
end
function B.Prestige(parent, exit, setBack)
 local w, h = parent:GetWide(), parent:GetTall()
 local s = h / 1080
 local modal = vgui.Create("DPanel", parent)
 modal:SetSize(w, h)
 modal:SetZPos(100)
 modal:SetCursor("blank")
 local stage = 1
 local pages = {
  {"Do it all again?", T("Trade all your accomplishments for a bit of prestige. In addition to your new prestige rank icon, you'll gain access to some new titles, emblems and challenges.")
   .. "\n\n" .. T("Other players will see your new prestige rank icon in the lobby and in game."), "More Info"},
  {"More Info", "Prestige has a price. Everything you've unlocked including weapons, experience and challenges will be reset; you'll have to rank up again to reacquire them.\n\nOnly your titles, emblems and playlists will be unaffected.", "Continue"},
  {"Are you sure?", "There's no going back...", "Enter Prestige"}
 }
 local function close()
  modal:Remove()
  exit()
 end
 local function back()
  if stage == 3 then surface.PlaySound("gw4x/pausemenu/animal_chicken_disturbed1.wav") end
  close()
 end
 modal.Paint = function()
  surface.SetDrawColor(0,0,0,110)
  surface.DrawRect(0,0,w,h)
  S.DrawSubmenuBackground(0,310*s,w,460*s)
  text(pages[stage][1], w*.5, 333*s, 30, true, TEXT_ALIGN_CENTER)
  draw.DrawText(wrap(pages[stage][2], 650*s, 38), C.Font(38*s), w*.329, 366*s, Color(198,198,193))
 end
 local function option(y, label, perform)
  local button = vgui.Create("DButton", modal)
  button:SetPos(w*.329, y*s)
  button:SetSize(654*s, 45*s)
  button:SetText("")
  button:SetCursor("blank")
  button.Paint = function(self, bw, bh)
   if self:IsHovered() and self:IsEnabled() then S.DrawSelection("popup",0,4.5*s,bw,bh-9*s) end
   text(label(), 9*s, bh/2, 38, false, TEXT_ALIGN_LEFT, self:IsEnabled() and color_white or Color(168,168,163))
  end
  button.OnCursorEntered = function(self)
   if self:IsEnabled() then surface.PlaySound("gw4x/pausemenu/ui_over_v2.mp3") end
  end
  button.DoClick = perform
  return button
 end
 -- Entering prestige needs level 70 and a prestige below 10.
 local stats=CoDHUD_GetStats("mw2")
 local eligible=(CalculateLevelFromXP(stats.xp or 0,"mw2"))>=70 and (stats.prestige or 0)<10
 local enter=option(679, function() return pages[stage][3] end, function()
  if stage == 2 then
   local click="gw4x/audio/weap_detpack_trigger.wav"
   if not S.PlayHUDSound(click,nil,nil,nil,true) then surface.PlaySound(click) end
  end
  if stage < #pages then stage = stage + 1 else B.EnterPrestige();close() end
 end)
 enter.Think=function(self) self:SetEnabled(stage<#pages or eligible) end
 option(724, function() return "Cancel" end, back)
 setBack(back)
 return modal
end

local awardsByName={}
for _,entry in ipairs(B.Awards) do awardsByName[entry[1]]=entry end

local function matchAwards(rows)
 local highest,mostAssists,longest,fewest,bestRatio,mostRescues=0,0,0,math.huge,0,0
 local longestLife,farthest=0,0
 for _,row in ipairs(rows) do
  local kills=row.rawKills or math.max(0,row.kills)
  highest=math.max(highest,kills)
  mostAssists=math.max(mostAssists,row.assists)
  mostRescues=math.max(mostRescues,row.rescues or 0)
  longest=math.max(longest,row.streak or 0)
  if row.played or kills+row.assists+row.deaths>0 then fewest=math.min(fewest,row.deaths) end
  bestRatio=math.max(bestRatio,kills/math.max(1,row.deaths))
  longestLife=math.max(longestLife,row.longestLife or 0)
  farthest=math.max(farthest,row.distance or 0)
 end
 local result={}
 for _,row in ipairs(rows) do
  local kills=row.rawKills or math.max(0,row.kills)
  local earned={}
  local function add(name) earned[#earned+1]=awardsByName[name] end
  if kills>=10 and row.deaths==0 then add("The Show") end
  if kills>0 and kills==highest and row.deaths==fewest then add("MVP") end
  if (row.streak or 0)>1 and row.streak==longest then add("Unstoppable") end
  if row.assists>0 and row.assists==mostAssists then add("Wingman") end
  if mostRescues>0 and row.rescues==mostRescues then add("Rescuer") end
  if kills>0 and kills==highest then add("The Feared") end
  if kills>0 and kills==highest and row.streak==longest and longest>1 then add("Steamroller") end
  if kills/math.max(1,row.deaths)>10 then add("Supernatural") end
  if kills>0 and kills/math.max(1,row.deaths)==bestRatio then add("Immortal") end
  if (row.played or kills+row.assists+row.deaths>0) and row.deaths==fewest then add("Juggernaut") end
  if longestLife>0 and row.longestLife==longestLife then add("Lifer") end
  if farthest>0 and row.distance==farthest then add("Nomad") end
  if kills==0 and row.deaths>0 then add("Participant") end
  if row.played and kills==0 and row.deaths==0 then add("AFK") end
  result[row]=earned
 end
 return result
end

function B.RecordAccolades(rows)
 for _,row in ipairs(rows) do
  if not row.isLocal then continue end
  local earned=matchAwards(rows)[row]
  local changed=false
  for _,award in ipairs(earned) do
   if not awardsUnlocked[award[1]] then flagNew("award",award[1],true) end
   awardsUnlocked[award[1]]=(tonumber(awardsUnlocked[award[1]]) or (awardsUnlocked[award[1]] and 1 or 0))+1
   changed=true
  end
  if changed then file.Write(awardFile,util.TableToJSON(awardsUnlocked)) end
  return
 end
end

local summaryGold=Color(246,204,120)
local summaryMuted=Color(201,201,198)
local summaryTrack=Color(156,156,156,165)
local summaryTextShadow=Color(12,12,12,220)
-- The HUD XP bar (games/mw2.lua xpbar) one to one: track, shadow, then a gradient fill of
-- continuous-UV polys whose last strip carries the slant. Only the materials and colours differ.
local function drawXPBar(x,y,w,h,progress)
 clippedImage("summary_xpbar",x,y,w,h,1,summaryTrack)
 clippedImage("summary_xpbar_shadow",x,y,w,h,1)
 local fillWidth=w*math.Clamp(progress,0,1)
 if fillWidth<=0 then return end
 local slantOffset,steps=10*h/16,50
 local lR,lG,lB=140,80,29
 local rR,rG,rB=220,172,82
 surface.SetMaterial(C.Material({path="gw4x/pausemenu/reference/summary_xpbar_white.png"}))
 for i=1,steps do
  local f1,f2=(i-1)/steps,i/steps
  local x1,x2=fillWidth*f1,fillWidth*f2
  surface.SetDrawColor(lR+(rR-lR)*f1,lG+(rG-lG)*f1,lB+(rB-lB)*f1,255)
  local tOff2=i==steps and slantOffset or 0
  local bOff2=i==steps and -slantOffset or 0
  surface.DrawPoly({
   {x=x+x1,y=y,u=x1/w,v=0},
   {x=x+x2+tOff2,y=y,u=(x2+tOff2)/w,v=0},
   {x=x+x2+bOff2,y=y+h,u=(x2+bOff2)/w,v=1},
   {x=x+x1,y=y+h,u=x1/w,v=1}
  })
 end
end

function B.Summary(parent,exit,setBack,matchRows,matchBonus,xpFrom,xpTo,challengeXP)
 local w,h=parent:GetSize()
 local s=h/1080
 local panel=vgui.Create("DPanel",parent)
 panel:SetSize(w,h)
 panel:SetZPos(30000)
 panel:SetCursor("blank")
 local left,wide=w/2-612*s,1224*s
 local page=1
 local titles={"Summary","Progress","Accolades","Scoreboard"}
 local playerColor,quiet=summaryGold,summaryMuted
 local localPlayer=LocalPlayer()
 local hud=CoDHUD and CoDHUD.mw2
 local levels=hud and hud.Levels
 xpTo=xpTo or localPlayer:GetNW2Float("CoDHUD_XP",0)
 xpFrom=math.Clamp(xpFrom or xpTo,0,xpTo)
 local gained=xpTo-xpFrom
 matchBonus=math.Clamp(matchBonus or 0,0,gained)
 challengeXP=math.Clamp(challengeXP or 0,0,gained-matchBonus)
 local animationStart=RealTime()+.15
 local fillSoundPlayed=false
 local rows={}
 for _,row in ipairs(matchRows or {}) do rows[#rows+1]=row end
 if not matchRows then
  for _,ply in ipairs(player.GetAll()) do
   rows[#rows+1]={name=ply:Nick(),isLocal=ply==localPlayer,xp=ply:GetNW2Float("CoDHUD_XP",0),
    kills=CoDHUD.MatchStats.KillColumn(ply),deaths=CoDHUD.MatchStats.Deaths(ply),
    score=CoDHUD.MatchStats.Score(ply),assists=ply:GetNWInt("Assists",0)}
  end
 end
 table.sort(rows,function(a,b)
  if a.score~=b.score then return (a.score or 0)>(b.score or 0) end
  if a.deaths~=b.deaths then return a.deaths<b.deaths end
  return a.name<b.name
 end)
 local earned=matchAwards(rows)
 local own
 for _,row in ipairs(rows) do if row.isLocal then own=row break end end
 local rankedScore=vgui.Create("DScrollPanel",panel)
 rankedScore:SetPos(left+106*s,290*s)
 rankedScore:SetSize(1012*s,607*s)
 local accoladeList=vgui.Create("DScrollPanel",panel)
 accoladeList:SetPos(left+106*s,289*s)
 accoladeList:SetSize(1012*s,607*s)
 local summaryRowHeight=607*s/18
 local statColumns={.603,.735,.868,.994}
 for _,list in ipairs({rankedScore,accoladeList}) do list:GetVBar():SetWide(5*s) end
 local function drawName(value,x,y,maxWidth,color,size)
  draw.SimpleText(value,C.FitFont(value,(size or 28)*s,maxWidth),x,y,color,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
 end
 for _,row in ipairs(rows) do
  local line=rankedScore:Add("DPanel")
  line:Dock(TOP)
  line:SetTall(summaryRowHeight)
  line.Paint=function(_,lw,lh)
   if row.isLocal then
    surface.SetDrawColor(34,34,34,100)
    surface.DrawRect(0,0,lw,lh-1)
   end
   drawName(row.name,6*s,lh/2,lw*.49,color_white,30)
   for i,value in ipairs({row.score or 0,row.kills,row.assists,row.deaths}) do
    text(value,lw*statColumns[i],lh/2,30,false,TEXT_ALIGN_RIGHT)
   end
  end
  local member=accoladeList:Add("DPanel")
  member:Dock(TOP)
  member:SetTall(summaryRowHeight)
  member.Paint=function(self,mw,mh)
   drawName(row.name,6*s,mh/2,418*s,color_white,30)
   local entry=(earned[row] or {})[1]
   if entry then
    image("award_"..entry[3],438*s,3*s,28*s,28*s)
    drawName(T(entry[2]),470*s,mh/2,mw-480*s,color_white,30)
   end
  end
 end

 local buttons={}
 local function navigate(delta)
  page=math.Clamp(page+delta,1,#titles)
  buttons[1]:SetVisible(page>1)
  buttons[2]:SetVisible(page<#titles)
  rankedScore:SetVisible(page==4)
  accoladeList:SetVisible(page==3)
 end
 local function close()
  panel:Remove()
  setBack(exit)
 end
 panel.Paint=function()
  surface.SetDrawColor(0,0,0,165)
  surface.DrawRect(0,0,w,h)
  S.DrawSummaryBackground(left,193*s,wide,759*s,64*s,54*s)
  text(titles[page],w/2,226*s,54,"clean",TEXT_ALIGN_CENTER)

  if page<=2 then
   local fraction=math.Clamp((RealTime()-animationStart)/.9,0,1)
   if fraction>0 and gained>0 and not fillSoundPlayed then
    fillSoundPlayed=true
    surface.PlaySound("gw4x/pausemenu/mp_experiencefill_onesecond.wav")
   end
   local shownXP=Lerp(fraction,xpFrom,xpTo)
   local level=CalculateLevelFromXP and CalculateLevelFromXP(shownXP,"mw2") or 1
   local current,nextLevel=levels and levels[level],levels and levels[level+1]
   local progress=0
   if current then
    progress=nextLevel and math.Clamp((shownXP-current[2])/math.max(1,nextLevel[2]-current[2]),0,1) or 1
   end
   C.DrawCard(localPlayer,w/2-234*s,279*s,468*s,108*s,{compact=true,xp=shownXP})
   local barX=w/2-495*s
   local rank=CoDHUD.RankIcon(level,CoDHUD_GetStats("mw2").prestige)
   if rank then
    S.DrawImage(rank,barX,397*s,42*s,42*s)
    draw.SimpleTextOutlined(tostring(level),C.Font(32*s),barX+45*s,420*s,summaryMuted,
     TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,math.max(1,math.Round(s)),summaryTextShadow)
   end
   drawXPBar(barX,440*s,990*s,25*s,progress)
  end

  if page==1 then
   local awards=earned[own] or {}
    local count=math.min(3,#awards)
    if count>0 then text("Your Top 3 Accolades",w/2,551*s,34,"clean",TEXT_ALIGN_CENTER) end
    for i=1,count do
    local entry=awards[i]
     local x=w/2+(i-(count+1)/2)*342*s
    image("award_"..entry[3],x-72*s,600*s,144*s,144*s)
     local name=T(entry[1])
     draw.SimpleTextOutlined(name,C.FitFont(name,32*s,330*s,"clean"),x,779*s,playerColor,
      TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,color_black)
     local lines=wrap(entry[2],330*s,30)
     draw.DrawText(lines,C.Font(30*s),x+1,801*s+1,Color(0,0,0,210),TEXT_ALIGN_CENTER)
     draw.DrawText(lines,C.Font(30*s),x,801*s,quiet,TEXT_ALIGN_CENTER)
   end
  elseif page==2 then
    local breakdown={{"XP",gained-matchBonus-challengeXP},{"Challenges",challengeXP},
    {"Match Bonus",matchBonus},{"Total Earned",gained}}
   for i,row in ipairs(breakdown) do
     local y=(527+(i-1)*40)*s
     local color=i==4 and playerColor or quiet
     local outline=math.max(1,math.Round(s))
     draw.SimpleTextOutlined(T(row[1]..":"),C.Font(32*s),w/2-20*s,y,color,
      TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER,outline,summaryTextShadow)
     draw.SimpleTextOutlined(math.floor(row[2]).." "..T("XP"),C.Font(32*s,"clean"),w/2+22*s,y,color,
      TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,outline,summaryTextShadow)
   end
   elseif page==4 then
   local scroll=rankedScore:GetVBar()
   local inner=rankedScore:GetWide()-(scroll.Enabled and scroll:GetWide() or 0)
   for i,label in ipairs({"Score","Kills","Assists","Deaths"}) do
     text(label,left+106*s+inner*statColumns[i],274*s,30,false,TEXT_ALIGN_RIGHT,playerColor)
   end
  end
 end
  buttons[1]=arrow(panel,left+5*s,501*s,144*s,-1,function() navigate(-1) end,true)
  buttons[2]=arrow(panel,left+1152*s,501*s,144*s,1,function() navigate(1) end,true)
 local back=vgui.Create("DButton",panel)
 back:SetPos(left,897*s)
 back:SetSize(300*s,54*s)
 back:SetText("")
 back:SetCursor("blank")
 back.Paint=function()
  local label=GW4X.UpperText(T("BACK"))
  local font=C.Font(30*s)
  surface.SetFont(font)
  local labelWidth=surface.GetTextSize(label)
  local dashWidth=surface.GetTextSize("-")
  text(label,8*s,27*s,30)
  text("-",labelWidth+20*s,27*s,30,false,TEXT_ALIGN_LEFT,color_black)
  text("ESC",labelWidth+dashWidth+32*s,27*s,30,false,TEXT_ALIGN_LEFT,Color(255,240,50))
 end
 back.DoClick=close
 setBack(close)
 navigate(0)
 return panel
end
