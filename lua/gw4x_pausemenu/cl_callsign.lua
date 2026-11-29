GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- GW4X callsigns: cached rendering and the client side of our validated catalog protocol.
if SERVER then return end
include("gw4x_pausemenu/sh_callsign_catalog.lua")
local C = GW4X.Callsign
local materials, fonts, killstreakIcons = {}, {}, {}
local function T(value, ...) return GW4X.Text and GW4X.Text(value, ...) or value end
local function upper(value) return GW4X.UpperText and GW4X.UpperText(value) or string.upper(value) end
local backgrounds = {}
for _, size in ipairs({"140x32", "208x48", "248x20", "248x48"}) do
 backgrounds[size] = Material("gw4x/pausemenu/mw2/cardtitle_" .. size .. ".png", "smooth")
end
function C.DrawBackground(size, x, y, w, h, alpha)
 surface.SetMaterial(backgrounds[size])
 surface.SetDrawColor(255, 255, 255, alpha)
 surface.DrawTexturedRect(x, y, w, h)
end

function C.DrawRank(ply, x, y, size, alpha, xp, prestige)
 alpha = alpha or 255
 if alpha < 1 then return end
 local level = CalculateLevelFromXP and CalculateLevelFromXP(xp or (IsValid(ply) and ply:GetNW2Float("CoDHUD_XP", 0) or 0)) or 1
 local rank = CoDHUD.RankIcon and CoDHUD.RankIcon(level, prestige or IsValid(ply) and ply:GetNW2Int("CoDHUD_Prestige", 0))
 local label = tostring(level)
 local font = C.Font(size * .84)
 surface.SetFont(font)
 local width = surface.GetTextSize(label)
 if rank then GW4X.MenuScene.DrawImage(rank, x - width - size * 1.08, y, size, size, alpha) end
 draw.SimpleTextOutlined(label, font, x, y + size / 2, Color(235, 237, 230, alpha),
  TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, alpha))
end
local arrowMaterial=Material("gw4x/pausemenu/selectors/summary_arrow.png","smooth")
local hoverGlow=Material("sprites/light_glow02_add","smooth")
local networkNames={banner="GW4X_CallsignBanner",emblem="GW4X_CallsignEmblem",title="GW4X_CallsignTitle"}
local fontStyles = {[true]="Heading_",clean="Clean_",streakglow="StreakGlow_",glow="Glow_",comment="Comment_"}

function C.Font(size, heading)
    size = math.max(10, math.floor(size))
    local comment = heading == "comment" or heading == "glow"
    local name = "GW4XCallsign_" .. (fontStyles[heading] or "Body_") .. size
    if not fonts[name] then
        GW4X.CreateFont(name, { font = comment and "Carbon Plus Bold" or heading and "BankGothic Md BT" or "Conduit ITC",
            size = size, weight = 500, antialias = true, extended = true,
            blursize = heading == "glow" and 5 or heading == "streakglow" and 6 or 0 })
        fonts[name] = true
    end
    return name
end

-- Bank Gothic digits are tabular; MW2 sets names like M4A1 with tight digits (side bearings in font units).
local digitBearing={["0"]={193,192},["1"]={500,635},["2"]={233,219},["3"]={225,246},["4"]={166,137},
    ["5"]={266,172},["6"]={227,199},["7"]={217,192},["8"]={197,197},["9"]={219,209}}
function C.DrawTightText(text,font,x,y,color,xalign,yalign)
    text=tostring(text or "")
    if not text:find("%d") then return draw.SimpleText(text,font,x,y,color,xalign,yalign) end
    surface.SetFont(font)
    local unit=surface.GetTextSize("0")/1583
    local parts,total={},0
    for chunk,digit in text:gmatch("(%D*)(%d?)") do
        if chunk~="" then local w=surface.GetTextSize(chunk);parts[#parts+1]={chunk,0,w};total=total+w end
        if digit~="" then
            local b=digitBearing[digit];local left,right=math.max(0,b[1]-120)*unit,math.max(0,b[2]-120)*unit
            local w=surface.GetTextSize(digit)-left-right;parts[#parts+1]={digit,-left,w};total=total+w
        end
    end
    x=xalign==TEXT_ALIGN_RIGHT and x-total or xalign==TEXT_ALIGN_CENTER and x-total/2 or x
    for _,p in ipairs(parts) do draw.SimpleText(p[1],font,x+p[2],y,color,TEXT_ALIGN_LEFT,yalign);x=x+p[3] end
end

function C.FitFont(text,size,width,heading)
    local font=C.Font(size,heading)
    surface.SetFont(font)
    local measured=surface.GetTextSize(text)
    return measured>width and C.Font(size*width/measured,heading) or font
end

function C.DrawGlowingText(text,size,x,y,alpha,align,vertical,heading)
    draw.SimpleText(text,C.Font(size,heading and "streakglow" or "glow"),x,y,Color(0,197,0,166*alpha/255),align,vertical)
    draw.SimpleTextOutlined(text,C.Font(size,heading and "clean" or "comment"),x,y,Color(255,255,255,alpha),
        align,vertical,1,Color(0,90,0,alpha))
end

function C.Material(asset)
    if not asset then return end
    if not materials[asset.path] then materials[asset.path] = Material(asset.path, "smooth noclamp") end
    local material = materials[asset.path]
    return not material:IsError() and material or nil
end

function C.KillstreakIcon(id)
    local key = id or "null"
    if not killstreakIcons[key] then
        local path = key ~= "null" and "gw4x/pausemenu/killstreaks/" .. key .. ".png"
            or "gw4x/pausemenu/callingcards/original/specialty_null.png"
        killstreakIcons[key] = Material(path, "smooth")
    end
    return killstreakIcons[key]
end

function C.DrawArrow(x,y,h,direction,hovered,cropped)
 local u=cropped and 60/64 or 1
 local vTop,vBottom=cropped and .25 or 0,cropped and .75 or 1
 local w=cropped and h*60/128 or h*arrowMaterial:Width()/math.max(1,arrowMaterial:Height())
 surface.SetMaterial(arrowMaterial);surface.SetDrawColor(hovered and Color(255,254,75) or color_white)
 surface.DrawTexturedRectUV(x,y,w,h,direction<0 and u or 0,vTop,direction<0 and 0 or u,vBottom)
end
function C.DrawHover(x,y,w,h)
 local clipping=DisableClipping(true)
 surface.SetMaterial(hoverGlow);surface.SetDrawColor(255,255,255,200)
 surface.DrawTexturedRect(x-w*.12,y-h*.35,w*1.24,h*1.7)
 DisableClipping(clipping)
end

function C.DrawAsset(asset, x, y, width, height, alpha)
    local material = C.Material(asset)
    if not material then return end
    do
        local ratio=C.ByID.banners[asset.id] and 5 or material:Width()/math.max(1,material:Height())*(asset.rows or 1)/(asset.columns or 1)
        local w,h=math.min(width,height*ratio),math.min(height,width/ratio)
        x,y,width,height=x+(width-w)/2,y+(height-h)/2,w,h
    end
    surface.SetMaterial(material)
    surface.SetDrawColor(255, 255, 255, alpha or 255)
    if asset.columns then
        local columns, rows = asset.columns, asset.rows
        local frame = math.floor(RealTime() * 15) % (columns * rows)
        local u, v = frame % columns, math.floor(frame / columns)
        surface.DrawTexturedRectUV(x, y, width, height, u / columns, v / rows, (u + 1) / columns, (v + 1) / rows)
    else
        surface.DrawTexturedRect(x, y, width, height)
    end
    if C.ByID.banners[asset.id] and asset.name ~= "" then
        local rgb = asset.rgb or { 1, 1, 1 }
        local name=T(asset.name)
        local font=C.FitFont(name,height*.68,width*.91)
        draw.SimpleTextOutlined(name, font, x + width * 0.5, y + height * 0.54,
            Color(rgb[1] * 255, rgb[2] * 255, rgb[3] * 255, alpha or 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
            math.max(1, math.floor(height / 30)), Color(0, 0, 0, alpha or 255))
    end
end

function C.DrawCard(ply,x,y,width,height,overrides)
 overrides=overrides or {}
 local roster,compact=overrides.roster,overrides.compact
 local bw,bh=roster and 584 or 468,roster and 90 or compact and 108 or overrides.killcam and 153 or 158
 local s=math.min(width/bw,height/bh)
 x,y=x+(width-bw*s)/2,y+(height-bh*s)/2
 local alpha=overrides.alpha or 255
 local localCard=IsValid(ply) and ply==LocalPlayer()
 local function value(key,default)
  if overrides[key]~=nil then return overrides[key] end
  if localCard then local cv=GetConVar("gw4x_callsign_"..(key=="emblem" and "card_emblem" or key));if cv then return cv:GetString() end end
  return IsValid(ply) and ply:GetNW2String(networkNames[key],default) or default
 end
 local banner=C.Find("banners",value("banner","cardtitle_default")) or C.Assets.banners[1]
 local emblem=C.Find("emblems",value("emblem","cardicon_default")) or C.Assets.emblems[1]
 local main=roster and 90 or 108
 if roster then -- MW2's lobby hover card is flat dark grey with a black edge, not the striped profile card.
  surface.SetDrawColor(45,45,45,alpha);surface.DrawRect(x,y,bw*s,main*s)
  surface.SetDrawColor(0,0,0,alpha);surface.DrawOutlinedRect(x,y,bw*s,main*s,math.max(1,math.floor(2*s)))
 else C.DrawBackground(compact and "140x32" or "248x48", x, y, bw*s, main*s, alpha) end
 if bh > main then C.DrawBackground("248x20", x, y+main*s, bw*s, (bh-main)*s, alpha) end
 local bx,by,bannerW,bannerH=roster and 40 or 24,roster and 3 or 3,roster and 330 or 314,roster and 57 or 61
 C.DrawAsset(banner,x+bx*s,y+by*s,bannerW*s,bannerH*s,alpha)
 local ex=roster and 380 or 356
 C.DrawAsset(emblem,x+ex*s,y+2*s,100*s,(roster and 86 or 102)*s,alpha)
 local title=value("title","")
 if title~="" then draw.SimpleTextOutlined(title,C.FitFont(title,32*s,bannerW*s*.92),x+(bx+bannerW/2)*s,y+(by+bannerH*.54)*s,Color(255,255,255,alpha),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER,1,color_black) end
 local name=upper(utf8.sub(overrides.name or (IsValid(ply) and ply:Nick() or "Player"),1,32))
 draw.SimpleTextOutlined(name,C.FitFont(name,28*s,(roster and 350 or 328)*s,true),x+(roster and 40 or 16)*s,y+(roster and 73 or 81)*s,Color(240,242,235,alpha),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,1,color_black)
 if compact then return end
 local ry=roster and 5 or 113
 C.DrawRank(ply, x+(bw-13)*s, y+ry*s, 36*s, alpha, overrides.xp, overrides.prestige)
end

function C.Sync()
    if not util.NetworkStringToID or util.NetworkStringToID("GW4X_CallsignSave") == 0 then return end
    local function setting(name) local cv = GetConVar(name) return cv and cv:GetString() or "" end
    net.Start("GW4X_CallsignSave")
    net.WriteString(setting("gw4x_callsign_banner"))
    net.WriteString(setting("gw4x_callsign_card_emblem"))
    net.WriteString(setting("gw4x_callsign_title"))
    net.WriteString(setting("gw4x_callsign_killstreaks"))
    net.WriteString(setting("gw4x_killstreak_unlocks"))
    net.SendToServer()
end

-- Reference grids read down each column: 27 titles and 48 emblems per page.
local selectedHighlight = Material("gw4x/pausemenu/highlight_selected.png", "smooth")
-- MW2's own locked title and emblem tiles.
local lockedTitle = Material("gw4x/pausemenu/reference/cardtitle_locked.png", "smooth")
local lockedEmblem = Material("gw4x/pausemenu/reference/cardicon_locked.png", "smooth")
function C.CreatePicker(parent, kind, selected, onChoose, playSound)
    local width, height = parent:GetWide(), parent:GetTall()
    local assets = C.Assets[kind]
    local titles = kind == "banners"
    local columns, rows = titles and 3 or 8, titles and 9 or 6
    local perPage = columns * rows
    local pages = math.ceil(#assets / perPage)
    local page = 1
    local chosen = C.Find(kind, selected)
    if chosen then
        for index, asset in ipairs(assets) do if asset == chosen then page = math.ceil(index / perPage) break end end
    end
    local panel = vgui.Create("DPanel", parent)
    panel:SetPos(0, 0)
    panel:SetSize(width, height)
    panel:SetZPos(50)
    panel:SetCursor("blank")
    local grid = vgui.Create("DPanel", panel)
    grid:SetPos(0, 0)
    grid:SetSize(width, height)
    grid.Paint = nil
    local hovered
    panel.Paint = function()
        GW4X.MenuScene.DrawSubmenuBackground(0,height*.1333,width,height*.7417,80)
        draw.SimpleText(T(titles and "TITLE" or "EMBLEM"), C.Font(height * 0.041, true), width * 0.5, height * 0.104,
            Color(248, 249, 243), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(T("gw4x.page") .. " " .. page .. "/" .. pages, C.Font(height * 0.026, true), width * 0.812, height * 0.151,
            Color(248, 249, 243), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        local preview = hovered or chosen
        C.DrawCard(LocalPlayer(), width * 0.379, height * 0.142, width * 0.243, height * 0.1,
            {compact=true,[titles and "banner" or "emblem"]=preview and preview.id or nil,title=titles and "" or nil})
    end
    local rebuild
    local arrows={}
    local function navigate(delta)
        local newPage = math.Clamp(page + delta, 1, pages)
        if newPage == page then return end
        page, hovered = newPage, nil
        if playSound then playSound("select") end
        rebuild()
    end
    rebuild = function()
        grid:Clear()
        for direction,arrow in pairs(arrows) do arrow:SetVisible(direction<0 and page>1 or direction>0 and page<pages) end
        local tileW, tileH = titles and width * 0.1875 or height * .092, titles and height / 15 or height * .092
        local strideX, strideY = titles and width * 0.222 or width * 0.0625, titles and height / 15 or height * 0.1037
        local left, top = titles and width * 0.184 or width * 0.254, titles and height * 0.267 or height * 0.25
        for offset = 0, perPage - 1 do
            local asset = assets[(page - 1) * perPage + offset + 1]
            if not asset then break end
            local column, row = math.floor(offset / rows), offset % rows
            local button = vgui.Create("DButton", grid)
            local locked = GW4X.Challenges and GW4X.Challenges.AssetLocked and GW4X.Challenges.AssetLocked(asset.id)
            button:SetPos(left + column * strideX, top + row * strideY)
            button:SetSize(tileW, tileH)
            button:SetText("")
            button:SetCursor("blank")
            button.OnCursorEntered = function()
                hovered = asset
                if not locked and GW4X.Barracks then GW4X.Barracks.SeeNew("callsign", asset.id) end
                if playSound then playSound("hover") end
            end
            button.OnCursorExited = function() if hovered == asset then hovered = nil end end
            button.Paint = function(self, w, h)
                if asset == chosen or self:IsHovered() then
                    surface.SetMaterial(selectedHighlight)
                    surface.SetDrawColor(255,255,255,asset == chosen and 255 or 215)
                    local pad=h*.085
                    local clipping=DisableClipping(true)
                    surface.DrawTexturedRect(-pad,-pad,w+pad*2,h+pad*2)
                    DisableClipping(clipping)
                end
                if locked then
                    -- Tied to an unfinished challenge (sh_challenge_data.lua).
                    surface.SetMaterial(titles and lockedTitle or lockedEmblem)
                    surface.SetDrawColor(255, 255, 255)
                    surface.DrawTexturedRect(0, 0, w, h)
                    return
                end
                C.DrawAsset(asset, 0, 0, w, h)
                if GW4X.Barracks and GW4X.Barracks.HasNew("callsign", asset.id) then
                    -- As MW2: on a title's top-left corner, across the bottom of an emblem.
                    local s = ScrH() / 1080
                    local clipping = DisableClipping(true)
                    if titles then GW4X.Barracks.DrawNew(-6.5 * s, -6 * s, s)
                    else GW4X.Barracks.DrawNew(w / 2 - 48 * s, h - 32 * s, s) end
                    DisableClipping(clipping)
                end
            end
            button.DoClick = function()
                if locked then return end
                if playSound then playSound("select") end
                chosen = asset
                onChoose(asset)
            end
        end
    end
    for _, direction in ipairs({ -1, 1 }) do
        local arrow = vgui.Create("DButton", panel)
        arrows[direction]=arrow
        local center=direction<0 and (titles and .132 or .181) or (titles and .865 or .822)
        arrow:SetPos(width*center-height*.058,height*.337)
        arrow:SetSize(height*.116,height*.245)
        arrow:SetText("")
        arrow:SetCursor("blank")
        arrow.Paint = function(self, w, h)
            if direction < 0 and page == 1 or direction > 0 and page == pages then return end
            local c = self:IsHovered() and Color(255, 254, 75) or Color(255, 255, 250)
            surface.SetDrawColor(c)
            surface.SetMaterial(arrowMaterial)
            local aw=math.min(w,h*arrowMaterial:Width()/math.max(1,arrowMaterial:Height()))
            surface.DrawTexturedRectUV((w-aw)/2,0,aw,h,direction<0 and 1 or 0,0,direction<0 and 0 or 1,1)
        end
        arrow.DoClick = function() navigate(direction) end
    end
    panel.OnMouseWheeled = function(_, delta) navigate(delta > 0 and -1 or 1) return true end
    panel.OnKeyCodePressed = function(_, key)
        if key == KEY_LEFT then navigate(-1) elseif key == KEY_RIGHT then navigate(1) end
    end
    rebuild()
    return panel
end

-- One pending update coalesces a selection's several console-setting changes.
for _, name in ipairs({ "gw4x_callsign_banner", "gw4x_callsign_card_emblem", "gw4x_callsign_title", "gw4x_callsign_killstreaks", "gw4x_killstreak_unlocks" }) do
    cvars.AddChangeCallback(name, function() timer.Create("GW4X.Callsign.Save", 0.3, 1, C.Sync) end, "GW4X.Callsign")
end

include("gw4x_pausemenu/cl_callcards.lua")
return C
