local function upper(value)return GW4X and GW4X.UpperText and GW4X.UpperText(value)or string.upper(value)end
GW4X = GW4X or {}
if CLIENT then GW4X.CreateFont = GW4X.CreateFont or surface.CreateFont end
-- GW4X custom pause menu (client UI; x86-64 / GLua Lua 5.1 compatible).

if SERVER then return end

GW4X = GW4X or {}
GW4X.CODPauseMenu = GW4X.CODPauseMenu or {}

local MENU = GW4X.CODPauseMenu
if not GW4X.MenuScene then include("gw4x_pausemenu/cl_menu_scene.lua") end
local SCENE = GW4X.MenuScene
if not GW4X.PauseMap then include("gw4x_pausemenu/cl_pause_map.lua") end
if not GW4X.Callsign then include("gw4x_pausemenu/cl_callsign.lua") end
if not GW4X.Options then include("gw4x_pausemenu/cl_options.lua") end
if not GW4X.MapArt then include("gw4x_pausemenu/cl_map_art.lua") end
if not GW4X.Barracks then include("gw4x_pausemenu/cl_barracks.lua") end
if not GW4X.SetupMenu then include("gw4x_pausemenu/cl_setup_menu.lua") end
local function setupOpen() return GW4X.SetupMenu and GW4X.SetupMenu.IsOpen() end
local frame
local classPreviewIconMaterials = {}
local factionDisplayMaterials = {}

local function T(english)
	return GW4X.Translate("gw4x.pause",english)
end

local function getClassPreviewIcon(path)
	if not isstring(path) or path == "" then return nil end
	if not classPreviewIconMaterials[path] then
		classPreviewIconMaterials[path] = Material(path, "smooth")
	end
	return not classPreviewIconMaterials[path]:IsError() and classPreviewIconMaterials[path] or nil
end

local function getLocalFactionPresentation()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end

	if ply:Team() == TEAM_SPECTATOR then return T("Spectator") end
	local factionID = ply:GetNW2String("CoDHUD_Faction", "")
	if factionID == "" then factionID = cookie.GetString("CoDHUD_SelectedFaction", "rangers") end
	local hudType = isfunction(CoDHUD_GetHUDType) and CoDHUD_GetHUDType() or "mw2"
	local data = CoDHUD and CoDHUD.Factions and CoDHUD.Factions[hudType]
	data = data and data[factionID]
	if not data then return end

	local name = data.name and language.GetPhrase(data.name) or ""
	if name == "" or name == data.name then
		name = data.short and language.GetPhrase(data.short) or string.NiceName(factionID)
		if name == data.short then name = string.NiceName(factionID) end
	end
	local iconPath = data.scoreIcon or data.spawnIcon
	if not isstring(iconPath) or iconPath == "" then return name end
	if not factionDisplayMaterials[iconPath] then
		factionDisplayMaterials[iconPath] = Material(iconPath, "smooth")
	end
	return name, factionDisplayMaterials[iconPath]
end

local function wrapText(value, font, maxWidth)
	surface.SetFont(font)
	local lines = {}
	local current = ""
	for word in string.gmatch(tostring(value or ""), "%S+") do
		local candidate = current == "" and word or (current .. " " .. word)
		local width = surface.GetTextSize(candidate)
		if width > maxWidth and current ~= "" then
			lines[#lines + 1] = current
			current = word
		else
			current = candidate
		end
	end
	if current ~= "" then lines[#lines + 1] = current end
	return table.concat(lines, "\n")
end

local MENU_OPEN_FADE_SECONDS = 0.18 -- Blur and menu fade-in duration; seconds.
local MENU_HOVER_PULSE_SECONDS = 1.7 -- Full dim-and-return cycle while a menu row is hovered.
-- MANUAL BACKGROUND DARKNESS: increase alpha to make that side darker (0 = clear, 255 = black).
local LEFT_BLUR_PLANE_DARKNESS = 120 -- Left/menu side darkness alpha; edit this value.
local RIGHT_BLUR_PLANE_DARKNESS = 110 -- Right side darkness alpha; edit this value.
local BLUR_MATERIAL = Material("pp/blurscreen")
local MW2_CURSOR = Material("gw4x/pausemenu/mw2/3_cursor3.png", "smooth")

local MENU_SOUNDS = {
	hover = "gw4x/pausemenu/ui_over_v2.mp3",
	select = "gw4x/pausemenu/ui_select_hz_1.mp3",
	unlocks = "gw4x/audio/ui_so_star_1.wav" -- the "N unlocks available!" notice on Killstreak Rewards
}

CreateClientConVar("gw4x_callsign_title", "", true, false, "Custom GW4X callsign title")
CreateClientConVar("gw4x_callsign_banner", "", true, false, "Selected GW4X calling card title banner")
CreateClientConVar("gw4x_callsign_card_emblem", "", true, false, "Selected GW4X calling card emblem")
CreateClientConVar("gw4x_callsign_killstreaks", GW4X.Killstreaks.DefaultRewards, true, false,
	"Selected GW4X killstreak rewards")
CreateClientConVar("gw4x_killstreak_unlocks", "", true, false, "Killstreak rewards unlocked with unlock tokens, in order")

local function syncCallsignAssetsWithCallingCards()
	if GW4X.Callsign and GW4X.Callsign.Sync then GW4X.Callsign.Sync() end
end

hook.Add("InitPostEntity", "GW4XPauseMenu_SyncCallsignAssets", function()
	timer.Simple(1, syncCallsignAssetsWithCallingCards)
end)

-- Project-picked client defaults for the Optimal Video and Audio action.
-- Tune this table when GW4X's final default preset is chosen.
local OPTIMAL_CLIENT_DEFAULTS = {
	codhud_quickdisable_hud = "0",
	codhud_quickdisable_audio = "0",
	codhud_enable_outlinedtext = "0",
	codhud_scale = "1",
	codhud_enable_announcer = "1",
	codhud_enable_announcer_english = "0",
	codhud_enable_music = "1",
	codhud_enable_suspense = "1",
	codhud_enable_medals = "1",
	codhud_enable_minimap = "1",
	codhud_enable_medal_faster = "0",
	codhud_enable_scorebar = "1",
	codhud_enable_hitmarker = "1",
	codhud_enable_xp = "1",
	codhud_enable_killfeed = "1",
	gw4x_killstreak_feed = "0",
	codhud_enable_weaponinfo = "1",
	codhud_enable_prompts = "1",
	codhud_enable_chat = "1",
	codhud_enable_headers = "1",
	codhud_enable_scoreboard = "1",
	codhud_enable_subtitles = "0",
	codhud_enable_subtitles_callsign = "1",
	codhud_enable_subtitles_callsign_alignment = "0",
	codhud_enable_iff = "1",
	codhud_enable_deathicon = "1",
	codhud_menu_sounds = "1",
	codhud_menu_music = "1",
	iw4_cl_blood_overlay = "1",
	gw4x_battlechatter_enable = "1",
	gw4x_battlechatter_volume = "1"
}

local function PlayMenuSound(name)
	local enabled = GetConVar("codhud_menu_sounds")
	local disabled = GetConVar("codhud_quickdisable_audio")
	if (enabled and not enabled:GetBool()) or (disabled and disabled:GetBool()) then return end
	local path = MENU_SOUNDS[name] or string.find(name, "/", 1, true) and name -- a name or a sound path
	if path then surface.PlaySound(path) end
end

-- Derma_DrawBackgroundBlur ramps over one second and adds a full-screen black wash.
-- This keeps its blur passes while using a short fade without the built-in full-screen wash.
local function DrawPauseMenuBlur(panel, openedAt)
	local fraction = math.Clamp((SysTime() - openedAt) / MENU_OPEN_FADE_SECONDS, 0, 1)
	if fraction <= 0 or not render or not render.UpdateScreenEffectTexture then return end

	local x, y = panel:LocalToScreen(0, 0)
	local clippingWasEnabled = DisableClipping(true)
	surface.SetMaterial(BLUR_MATERIAL)
	surface.SetDrawColor(255, 255, 255, 255)

	for pass = 1, 3 do
		BLUR_MATERIAL:SetFloat("$blur", fraction * 5 * (pass / 3))
		BLUR_MATERIAL:Recompute()
		render.UpdateScreenEffectTexture()
		surface.DrawTexturedRect(-x, -y, ScrW(), ScrH())
	end

	DisableClipping(clippingWasEnabled)
end

local function createFonts()
 local s=ScrH()/1080
 for _,entry in ipairs({{"Title","BankGothic Md BT",42},{"SubTitle","Conduit ITC",32},{"Item","Conduit ITC",38},{"Small","Conduit ITC",37},{"Group","BankGothic Md BT",32}})do
  GW4X.CreateFont("GW4XPause"..entry[1],{font=entry[2],size=math.Round(entry[3]*s),weight=500,antialias=true})
 end
end
createFonts()
hook.Add("OnScreenSizeChanged","GW4X.PauseMenu.Fonts",createFonts)

local function IsOpen()
	return IsValid(frame)
end

local function IsOverlayOpen()
	if IsOpen() or setupOpen() then return true end
	local loadoutMenu = GW4X.LoadoutMenu
	return loadoutMenu and isfunction(loadoutMenu.IsOpen) and loadoutMenu.IsOpen() or false
end

local function isRoundAdmin()
	local ply = LocalPlayer()
	return IsValid(ply) and ply:IsAdmin()
end

local function deploymentPending()
	return GW4X.Deployment and GW4X.Deployment.IsPending() or false
end

local function canEndRound()
	local activeMode = _G.CoDHUD_ActiveGamemodeCL
	return isRoundAdmin()
		and _G.CoDHUD_RoundStateKnownCL == true
		and _G.CoDHUD_RoundActiveCL == true
		and (activeMode == "war" or activeMode == "dm")
		and (_G.CoDHUD_RoundStartingCL ~= true or deploymentPending())
		and (CurTime() >= (_G.CoDHUD_RoundStartReadyTimeCL or 0) or deploymentPending())
		and _G.CoDHUD_IsRoundEnding ~= true
end

local function canStartRound()
	return isRoundAdmin()
		and _G.CoDHUD_RoundStateKnownCL == true
		and _G.CoDHUD_RoundActiveCL ~= true
		and _G.CoDHUD_RoundStartingCL ~= true
		and _G.CoDHUD_IsRoundEnding ~= true
end

local function CloseMenu(keepPostMatch)
	SCENE.Release("pausemenu")
	if not IsValid(frame) then return end
	frame:Remove()
	frame = nil
	gui.EnableScreenClicker(false)
	MENU.Back = nil
	if keepPostMatch ~= true and MENU.PostMatchID then
		CoDHUD_StopAnnouncerScope("round_end")
		net.Start("GW4X_PostMatchResume")
		net.WriteUInt(MENU.PostMatchID, 16)
		net.SendToServer()
		MENU.PostMatchID = nil
	end
end

local function DrawMW2SelectionBar(width, height, railWidth,selected)
	SCENE.DrawSelection(width<400 and "short" or "popup",0,4,width,height-8,selected,railWidth)
end
MENU.DrawSelectionBar = DrawMW2SelectionBar

-- Unlock All: every lock bypassed, straight to the top (10th prestige, level 70 Commander).
local function unlockEverything()
	RunConsoleCommand("gw4x_unlock_all","1")
	local stats,top=CoDHUD_GetStats and CoDHUD_GetStats("mw2"),CoDHUD.mw2 and CoDHUD.mw2.Levels[70]
	if stats and top then
		stats.prestige=10
		stats.xp=math.max(stats.xp or 0,top[2])
		CoDHUD_UpdateLevel("mw2")
		CoDHUD_SendStatsToServer()
	end
end
MENU.UnlockEverything=unlockEverything

-- This texture has a transparent border; (29,29) in its 64px canvas is the arrow tip.
local function DrawMenuCursor(x, y, size)
	size = (size or 32) * 1.25
	if MW2_CURSOR:IsError() then return end
	surface.SetMaterial(MW2_CURSOR)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(x - size * 29 / 64, y - size * 29 / 64, size, size)
end
MENU.DrawCursor = DrawMenuCursor

local function SetBlankCursorTree(panel)
	if not IsValid(panel) then return end
	panel:SetCursor("blank")
	for _, child in ipairs(panel:GetChildren()) do
		SetBlankCursorTree(child)
	end
end

local function DrawMW2MenuBackdrop(width,height)SCENE.PaintMenuBackground(width,height)end

local function AddMenuButton(parent, text, y, callback, railWidth, enabled, onHover, onLeave)
	local function canUseButton()
		if isfunction(enabled) then return enabled() == true end
		return enabled ~= false
	end

	local button = vgui.Create("DButton", parent)
	button:SetPos(0, y)
	button:SetSize(parent:GetWide(), 45*ScrH()/1080)
	button:SetText("")
	button.GW4XRailLabel = text
	button.GW4XRailWidth = railWidth or parent:GetWide()
	button:SetEnabled(canUseButton())
	button:SetCursor("blank")
	button.OnCursorEntered = function()
		if not canUseButton() then return end
		button.GW4XHoverStartedAt = SysTime()
		PlayMenuSound("hover")
		if onHover then onHover(button) end
	end
	button.OnCursorExited = function()
		button.GW4XHoverStartedAt = nil
		if onLeave then onLeave(button) end
	end
	button.Paint = function(self, width, height)
		local available = canUseButton()
		if self:IsEnabled() ~= available then self:SetEnabled(available) end
		self:SetCursor("blank")
		if available and (self:IsHovered() or self.GW4XForcedSelected) then
			if self.GW4XSelectionKind then SCENE.DrawSelection(self.GW4XSelectionKind,0,4,width,height-8,self.GW4XForcedSelected)
			else DrawMW2SelectionBar(width, height, self.GW4XRailWidth,self.GW4XForcedSelected) end
		end

		local textColor
		if not available then
			textColor = Color(156, 158, 155, 170)
		elseif self:IsHovered() then
			local elapsed = math.max(0, SysTime() - (self.GW4XHoverStartedAt or SysTime()))
			local dim = (1 - math.cos(elapsed * math.pi * 2 / MENU_HOVER_PULSE_SECONDS)) * 0.5
			textColor = Color(
				math.floor(242 - 96 * dim),
				math.floor(244 - 96 * dim),
				math.floor(241 - 96 * dim)
			)
		else
			textColor = Color(242, 244, 241)
		end
		textColor = available and self.GW4XLabelColor or textColor
		draw.SimpleText(self.GW4XPreserveCase and T(text) or upper(T(text)), "GW4XPauseItem", (railWidth or width) - 6*ScrH()/1080, height / 2,
			textColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		if self.GW4XNew and self.GW4XNew() then
			local scale=ScrH()/1080
			local clipping=DisableClipping(true)
			-- Just right of the menu rail, centred on the row, as MW2 (about 74x30 visible at 1080p).
			GW4X.Barracks.DrawNew((railWidth or width)+45*scale,(height-45*scale)/2,scale*1.12,true)
			DisableClipping(clipping)
		end
	end
	button.DoClick = function(self)
		if not canUseButton() then return end
		PlayMenuSound("select")
		if callback then callback(self) end
	end
	return button
end

local function writeSettingValue(convar, value, isServer)
	value = tostring(value)
	if isServer then
		if not isRoundAdmin() then return false end
		if not isfunction(CoDHUD_SetServerConVar) then
			chat.AddText(Color(235, 218, 44), "GW4X: ", Color(240, 240, 235), T("HUD round settings are unavailable."))
			return false
		end
		CoDHUD_SetServerConVar(convar, value)
		return true
	end

	local cv = GetConVar(convar)
	if not cv then return false end
	cv:SetString(value)
	return true
end

local explanationColor=Color(225,225,220,180)

local function fitExplanationText(text, font, maxWidth)
	surface.SetFont(font)
	if surface.GetTextSize(text) <= maxWidth then return text end
	for cut = #text - 1, 1, -1 do
		local nextByte = string.byte(text, cut + 1) or 0
		if nextByte < 0x80 or nextByte >= 0xC0 then
			local candidate = string.sub(text, 1, cut) .. "..."
			if surface.GetTextSize(candidate) <= maxWidth then return candidate end
		end
	end
	return "..."
end

local function wrapExplanation(text, font, maxWidth)
	surface.SetFont(font)
	local lines, current = {}, ""
	for word in string.gmatch(tostring(text or ""), "%S+") do
		if surface.GetTextSize(word)>maxWidth then
			if current~=""then lines[#lines+1]=current;current=""end
			for char in word:gmatch("[%z\1-\127\194-\244][\128-\191]*")do
				if current~=""and surface.GetTextSize(current..char)>maxWidth then lines[#lines+1]=current;current=""end
				current=current..char
			end
		else
		local candidate = current == "" and word or (current .. " " .. word)
		if current ~= "" and surface.GetTextSize(candidate) > maxWidth then
			lines[#lines + 1] = current
			current = word
		else
			current = candidate
		end
		end
	end
	if current ~= "" then lines[#lines + 1] = current end
	return lines
end

-- Wraps the text to the width of the map art, narrowed where rail labels would otherwise run into it.
local function layoutExplanation(panel, lines)
	local screenW, screenH = ScrW(), ScrH()
	local scale=screenH/1080
	local baseX = math.floor(screenW * 0.075)
	local bottom = math.floor(screenH * 0.46)
	local maxWidth = math.floor(screenW * 0.328125)-baseX-6*scale
	local lineHeight=40*scale

	local obstacles = {}
	local menu = panel.GW4XMenu
	if IsValid(menu) then
		surface.SetFont("GW4XPauseItem")
		local _, menuY = menu:GetPos()
		for _, child in ipairs(menu:GetChildren()) do
			if child.GW4XRailLabel and child:IsVisible() then
				local _, childY = child:GetPos()
				obstacles[#obstacles + 1] = {
					top = menuY + childY,
					bottom = menuY + childY + child:GetTall(),
					left = (child.GW4XRailWidth or 0) - 18 - surface.GetTextSize(T(child.GW4XRailLabel))
				}
			end
		end
	end

	-- Start at the left edge of the map art; if a label gets in the way, narrow the block, and on narrow screens
	-- slide it left (down to 16px) rather than let it run into the label.
	local x, width = baseX, maxWidth
	local wrapped
	for _ = 1, 6 do
		wrapped = {}
		for _, line in ipairs(lines) do
			for _, part in ipairs(wrapExplanation(T(line), "GW4XPauseSmall", width)) do wrapped[#wrapped + 1] = part end
		end
		local top = bottom - #wrapped * lineHeight
		local rightLimit = baseX + maxWidth
		for _, obstacle in ipairs(obstacles) do
			if obstacle.bottom > top and obstacle.top < bottom then
				rightLimit = math.min(rightLimit, obstacle.left - 24)
			end
		end
		local newX = baseX
		if rightLimit - newX < 130 then newX = math.max(16, rightLimit - 130) end
		local available = math.max(130, rightLimit - newX)
		if newX == x and available >= width then break end
		x, width = newX, math.min(width, available)
	end
	return {right=x+width,bottom=bottom,lines=wrapped,lineHeight=lineHeight}
end

local function drawExplanation(panel, lines)
	local key = table.concat(lines, "\n") .. "|" .. ScrW() .. "x" .. ScrH()
		.. "|" .. tostring(IsValid(panel.GW4XMenu) and #panel.GW4XMenu:GetChildren() or 0)
		.. "|" .. tostring(panel.GW4XOptions) .. "|" .. GetConVar("gmod_language"):GetString()
	local block = panel.GW4XExplanation
	if panel.GW4XOptions then
		if not block or block.key~=key then
			local wrapped={}
			for _,line in ipairs(lines)do for _,part in ipairs(wrapExplanation(T(line),"GW4XOptionText",420*ScrH()/1080))do wrapped[#wrapped+1]=part end end
			block={key=key,lines=wrapped};panel.GW4XExplanation=block
		end
		for i,line in ipairs(block.lines)do draw.SimpleText(line,"GW4XOptionText",166*ScrH()/1080,(606+(i-1)*40)*ScrH()/1080,color_white)end
		return
	end
	if not block or block.key ~= key then
		block = layoutExplanation(panel, lines)
		block.key = key
		panel.GW4XExplanation = block
	end

	local top=block.bottom-#block.lines*block.lineHeight
	for index, line in ipairs(block.lines) do
		draw.SimpleText(line,"GW4XPauseSmall",block.right,top+(index-1)*block.lineHeight,
			explanationColor,TEXT_ALIGN_RIGHT,TEXT_ALIGN_TOP)
	end
end

local function OpenMenu()
	if IsOpen() then return end

	local screenW, screenH = ScrW(), ScrH()
	local leftRailWidth = math.floor(screenW * 0.328125)
	local scale = screenH / 1080
	local summaryOpen,summaryPanel,confirmationPanel,submenuOverlay
	local f1Down=false
	local openedAt = SysTime()
	local screenTitle = "OPTIONS"
	local forceOpaqueMenuBackground = false
	local isolatedMenuScene = false
	MENU.IsSetupOpen=function()return IsOpen()and isolatedMenuScene and not(frame.GW4XOptions and not frame.GW4XOptionsImmersive)end
	local function setOpaqueMenuBackground(opaque, isolateWorld, music)
		forceOpaqueMenuBackground = opaque
		isolatedMenuScene = opaque and isolateWorld ~= false
		SCENE.SetOwner("pausemenu", frame, isolatedMenuScene, music)
	end
	local showFaction = false
	local detailTitle = ""
	local detailLines = {}

	frame = vgui.Create("DFrame")
	frame:SetSize(screenW, screenH)
	frame:SetPos(0, 0)
	frame:SetTitle("")
	frame:ShowCloseButton(false)
	frame:SetDraggable(false)
	frame:SetSizable(false)
	frame:SetDeleteOnClose(true)
	frame:SetAlpha(0)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)
	frame:SetMouseInputEnabled(true)
	frame:SetCursor("blank")
	gui.EnableScreenClicker(true)
	frame:AlphaTo(255, MENU_OPEN_FADE_SECONDS, 0)

 frame.GW4XCursorDirty=true
 frame.OnChildAdded=function(self)self.GW4XCursorDirty=true end
 frame.Think=function(self)
  if self.GW4XCursorDirty then SetBlankCursorTree(self);self.GW4XCursorDirty=false end
  local down=input.IsKeyDown(KEY_F1)
  if down and not f1Down and summaryOpen then summaryOpen() end
  f1Down=down
 end
	frame.OnRemove = function()
		SCENE.Release("pausemenu")
	end
	local playerRosterPanel
	frame.Paint = function(self, width, height)
		if self.GW4XArtwork then
			SCENE.PaintMenuBackground(width,height,self.GW4XOptionsFull and(self.GW4XOptionsImmersive and "advanced"or"ingame")or"options")
		elseif isolatedMenuScene then
			SCENE.DrawBackdrop(width, height)
		else
			DrawPauseMenuBlur(self, openedAt)
		end
		local immersiveBackground = forceOpaqueMenuBackground
			or screenTitle == "PRIVATE MATCH" or screenTitle == "CUSTOM CLASSES"
		if self.GW4XArtwork then
		elseif not immersiveBackground then
			SCENE.DrawMenuGlow(width,height)
		else
			DrawMW2MenuBackdrop(width, height, immersiveBackground)
		end
		if IsValid(playerRosterPanel) and playerRosterPanel:IsVisible() then
			local count=MENU.PostMatchID and MENU.LastMatchRows and #MENU.LastMatchRows or player.GetCount()
			draw.SimpleText(count.."/"..SCENE.PlayerRosterCapacity().." "..upper(T("Players")),
				"GW4XPauseTitle",width*.925,height*.865,Color(220,222,219,65),TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
		end
		-- Use a restrained tint on both sides so the menu remains legible over bright maps.
		draw.RoundedBox(0, 0, 0, leftRailWidth, height,
			Color(0, 0, 0, self.GW4XArtwork and 0 or immersiveBackground and 26 or LEFT_BLUR_PLANE_DARKNESS))
		draw.RoundedBox(0, leftRailWidth, 0, width - leftRailWidth, height,
			Color(0, 0, 0, self.GW4XArtwork and 0 or immersiveBackground and 12 or RIGHT_BLUR_PLANE_DARKNESS))
		if self.GW4XModePicker then
			SCENE.DrawSubmenuBackground(0,144*scale,width,801*scale,115)
		end
		if not self.GW4XHideHeading then
			local heading=T("title." .. string.lower(screenTitle))
			local headingX=self.GW4XHeadingX or leftRailWidth - 6*scale
			if not self.GW4XHeadingX then heading=upper(heading) end
			surface.SetFont("GW4XPauseTitle")
			-- MW2 squeezes long titles into the rail instead of overflowing it.
			local squeeze=not self.GW4XHeadingX and math.min(1,464*scale/surface.GetTextSize(heading)) or 1
			if squeeze<1 then
				local m=Matrix();m:Translate(Vector(headingX,0,0));m:Scale(Vector(squeeze,1,1));m:Translate(Vector(-headingX,0,0))
				cam.PushModelMatrix(m,true)
			end
			draw.SimpleText(heading, "GW4XPauseTitle", headingX, 110*scale,
				Color(250, 250, 247), self.GW4XHeadingX and TEXT_ALIGN_CENTER or TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			if squeeze<1 then cam.PopModelMatrix() end
		end
		local factionName, factionIcon
		if showFaction then factionName, factionIcon = getLocalFactionPresentation() end
		if showFaction and factionIcon and not factionIcon:IsError() then
			local iconSize = math.min(math.floor(height * 0.27), math.floor(leftRailWidth * 0.58))
			local iconX = math.floor(screenW * 0.0875)
			local iconY = math.floor(height * 0.199)
			surface.SetMaterial(factionIcon)
			surface.SetDrawColor(255, 255, 255, 110)
			surface.DrawTexturedRect(iconX, iconY, iconSize, iconSize)
			if factionName and factionName ~= "" then
				draw.SimpleText(upper(factionName), "GW4XPauseSubTitle", iconX + iconSize * 0.5,
					iconY + iconSize + 4, Color(220, 222, 219, 90), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
			end
		elseif factionName then
			draw.SimpleText(upper(factionName), "GW4XPauseSubTitle", leftRailWidth - 6*scale, height*.64,
				Color(220, 222, 219, 145), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		end


		if #detailLines>0 and self.GW4XBarracks then
			draw.DrawText(table.concat(detailLines,"\n"),"GW4XPauseSmall",
				leftRailWidth-7*scale,height*.542,explanationColor,TEXT_ALIGN_RIGHT)
		elseif #detailLines>0 then
			drawExplanation(self,detailLines)
		elseif detailTitle~="" then
			local detailX=math.floor(width*.61)
			draw.SimpleText(upper(T(detailTitle)),"GW4XPauseItem",detailX,106,
				Color(248,248,245),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
		end
	end
	frame.PaintOver = function(self)
		local x, y = gui.MousePos()
		if x < 0 or y < 0 then return end
		DrawMenuCursor(x, y, 32)
	end

	local backButton = vgui.Create("DButton", frame)
	backButton:SetPos(0, 954*scale)
	backButton:SetSize(leftRailWidth + 72*scale, 45*scale)
	backButton:SetZPos(3000)
	backButton:SetText("")
	backButton:SetCursor("blank")
	backButton.Paint = function(self, width, height)
		if self:IsHovered() then DrawMW2SelectionBar(width, height, leftRailWidth) end
		-- BACK and Escape share MENU.Back, including when a text entry owns keyboard focus.
		local backKey = "ESC"
		backKey = upper(backKey)
		local footerY = height * 0.5
		surface.SetFont("GW4XPauseItem")
		local keyWidth = surface.GetTextSize(backKey)
		local dashWidth = surface.GetTextSize("-")
		local backText = upper(T("Back"))
		local backWidth = surface.GetTextSize(backText)
		local keyRight = leftRailWidth - 9*scale
		local keyX = keyRight - keyWidth
		local dashX = keyX - 4*scale - dashWidth
		local backX = dashX - 4*scale - backWidth
		draw.SimpleText(backKey, "GW4XPauseItem", keyRight, footerY,
			Color(235, 218, 44, 235), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		draw.SimpleText("-", "GW4XPauseItem", dashX, footerY,
			Color(0, 0, 0, 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(backText, "GW4XPauseItem", backX, footerY,
			Color(245, 245, 241, 235), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	end
	backButton.DoClick = function()
		PlayMenuSound("select")
		if isfunction(MENU.Back) then MENU.Back() else CloseMenu() end
	end

 local function canOpenSummary()
  -- Private Match always offers it, as in MW2; with no finished match the summary lists the current players.
  return (frame.GW4XGameSetup or frame.GW4XPrivateMatch and not IsValid(submenuOverlay))
   and not IsValid(summaryPanel) and not IsValid(confirmationPanel)
 end
 summaryOpen=function()
  if not canOpenSummary() then return end
  local prior=MENU.Back
  surface.PlaySound("gw4x/pausemenu/mp_ingame_summary.wav")
  summaryPanel=GW4X.Barracks.Summary(frame,prior,function(fn)MENU.Back=fn end,
   MENU.LastMatchRows,MENU.LastMatchBonus,MENU.LastMatchXPFrom,MENU.LastMatchXPTo,MENU.LastMatchChallengeXP)
 end
 local summaryButton=vgui.Create("DButton",frame)
 summaryButton:SetPos(0,909*scale);summaryButton:SetSize(leftRailWidth+72*scale,45*scale)
 summaryButton:SetText("");summaryButton:SetCursor("blank");summaryButton:SetZPos(3000)
 -- The button stays visible (a hidden panel never Thinks, so it could never come back); it only
 -- draws and takes the mouse while the summary is available.
 summaryButton.Paint=function(self,width,height)
  local available=canOpenSummary()==true
  self:SetMouseInputEnabled(available)
  if not available then return end
  if self:IsHovered()then DrawMW2SelectionBar(width,height,leftRailWidth)end
  local font="GW4XPauseSubTitle"
  surface.SetFont(font)
  local keyWidth=surface.GetTextSize("F1")
  local dashWidth=surface.GetTextSize("-")
  local x=leftRailWidth-9*scale
  local gap=12*scale
  draw.SimpleText("F1",font,x,height/2,Color(235,218,44,235),TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
  draw.SimpleText("-",font,x-keyWidth-gap,height/2,color_black,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
  draw.SimpleText(upper(T("Game Summary")),font,x-keyWidth-dashWidth-2*gap,height/2,
   color_white,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
 end
 summaryButton.DoClick=summaryOpen
 local menu = vgui.Create("DPanel", frame)
	menu:SetPos(0, 144*scale)
	menu:SetSize(leftRailWidth + 72, screenH - 180)
	menu.Paint = nil
	frame.GW4XMenu = menu
	local contentPanel
	local modeDescriptionPanel
	local confirmationReturnBack
	local classPreviewPanel
	local privateMatchPanel
	local pauseMapPanel
	local classPageOpen = false
	local customClassesPageOpen = false
	local customClassesReturnPage
	local customClassesReturnRoute = "private_match"
	local hiddenRailItems={}
	local privateMatchButtons={}

	local function closeSubmenuOverlay()
		frame.GW4XGameSetup = false
		if IsValid(submenuOverlay) then submenuOverlay:Remove() end
		submenuOverlay = nil
		if IsValid(menu) then menu:SetMouseInputEnabled(true) end
		for _,item in ipairs(hiddenRailItems) do
			if IsValid(item) then item:SetVisible(true) end
		end
		table.Empty(hiddenRailItems)
		backButton:SetAlpha(255)
	end

	local function createSubmenuOverlay(header, anchor, rowCount, bodyHeight)
		closeSubmenuOverlay()
		local headerHeight,rowHeight=53*scale,45*scale
		local bandY=menu:GetY()+anchor:GetY()
		local bandHeight=math.max(headerHeight+rowCount*rowHeight+scale,bodyHeight or 0)
		menu:SetMouseInputEnabled(false)
		for _,item in ipairs(menu:GetChildren()) do
			local top=menu:GetY()+item:GetY()
			if item:IsVisible() and top<bandY+bandHeight and top+item:GetTall()>bandY then
				hiddenRailItems[#hiddenRailItems+1]=item
				item:SetVisible(false)
			end
		end
		backButton:SetAlpha(170)
		submenuOverlay = vgui.Create("DPanel", frame)
		submenuOverlay:SetPos(0, 0)
		submenuOverlay:SetSize(screenW, screenH)
		submenuOverlay:SetZPos(900)
		submenuOverlay:SetMouseInputEnabled(true)
		submenuOverlay:SetKeyboardInputEnabled(false)
		submenuOverlay.Paint = function(self, width)
			surface.SetDrawColor(0,0,0,82);surface.DrawRect(0,0,width,screenH)
			SCENE.DrawRailSubmenu(width,bandY,bandHeight,leftRailWidth,headerHeight,bodyHeight and width*.51)
			if header and header ~= "" then
				draw.SimpleText(upper(T(header)), "GW4XPauseGroup", leftRailWidth - 6*scale, bandY + headerHeight*.47,
					Color(250, 250, 247), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end
		end
		local list = vgui.Create("DPanel", submenuOverlay)
		list:SetPos(0,bandY+headerHeight)
		list:SetSize(leftRailWidth+72,bandHeight-headerHeight)
		list.Paint = nil
		return list
	end

	local function setDetail(title, lines)
		detailTitle = title
		detailLines = lines
	end

	local function clearShowcase()
		if IsValid(classPreviewPanel) then classPreviewPanel:Remove() end
		if IsValid(privateMatchPanel) then privateMatchPanel:Remove() end
		if IsValid(playerRosterPanel) then playerRosterPanel:Remove() end
		classPreviewPanel = nil
		privateMatchPanel = nil
		playerRosterPanel = nil
	end

	local function showClassPreview(classID)
  if IsValid(classPreviewPanel) then classPreviewPanel:Remove() end
  classPreviewPanel=nil
  local loadout=GW4X.LoadoutMenu
  if not loadout or not GW4X.ClassPreview then return end
  local data=loadout.GetClassDisplayData(classID)
  if not data then return end
  setDetail("",{})
  local privateMatch=customClassesPageOpen and customClassesReturnRoute=="private_match"
  local x=math.floor(screenW*.606)
  classPreviewPanel=GW4X.ClassPreview.Create(frame,data,privateMatch)
  if privateMatch and IsValid(playerRosterPanel) then playerRosterPanel:SetVisible(false) end -- MW2 hides the lobby list behind the class panel
  classPreviewPanel:SetPos(x,math.floor(screenH*.134))
  classPreviewPanel:SetSize(privateMatch and screenW-x or math.floor(screenW*.303),math.floor(screenH*.8))
  classPreviewPanel:SetZPos(customClassesPageOpen and 1000 or 10)
 end

	local function clearMenuItems()
		for _, child in ipairs(menu:GetChildren()) do
			child:Remove()
		end
	end

	local function clearContent()
  menu:SetVisible(true)
		if IsValid(confirmationPanel) then confirmationPanel:Remove() end
		confirmationPanel, confirmationReturnBack = nil, nil
		MENU.DeploymentVisible = false
		if IsValid(pauseMapPanel) then pauseMapPanel:Remove() end
		pauseMapPanel = nil
		frame.GW4XHeadingX = nil
		frame.GW4XPrivateMatch = false
		frame.GW4XBarracks = false
		frame.GW4XModePicker = false
	frame.GW4XHideHeading = false
		menu:SetAlpha(255)
		frame.GW4XOptions = false
		frame.GW4XArtwork = false
		showFaction = false
		setOpaqueMenuBackground(false)
		if IsValid(contentPanel) then contentPanel:Remove() end
		contentPanel = nil
		if IsValid(modeDescriptionPanel) then modeDescriptionPanel:Remove() end
		modeDescriptionPanel = nil
		if IsValid(frame) then frame:SetKeyboardInputEnabled(false) end
	end

	local function addDivider(y)
		local divider = vgui.Create("DPanel", menu)
		divider:SetPos(math.floor(leftRailWidth * 0.22), y)
		divider:SetSize(math.floor(leftRailWidth * 0.78), 3)
		divider.Paint = function(self, width, height)
			SCENE.DrawDivider(0, 0, width)
		end
	end

	local showMainPage, showClassPage, showCustomClassesPage, showPrivateMatch, showGameSetup
	local showMapPicker, showModePicker, showGameRules, showLoadoutOptions, showPasswordPage
	local showCallsignPage, showTitlePage, showEmblemPage, showKillstreakPage
	local showBarracks, showChallenges
	local showAddonOptions

 showAddonOptions = function(returnTo)
  clearShowcase()
  classPageOpen, customClassesPageOpen = false, false
  screenTitle="OPTIONS"
  GW4X.Options.Open({frame=frame,menu=menu,rail=leftRailWidth,immersive=returnTo~=nil and returnTo~=showMainPage,
   clear=clearContent,clearMenu=clearMenuItems,opaque=setOpaqueMenuBackground,
   detail=setDetail,back=function(fn)MENU.Back=fn end,exit=returnTo or showMainPage,
   content=function(panel)contentPanel=panel end,button=AddMenuButton,
   selector=DrawMW2SelectionBar,sound=PlayMenuSound,
   optimal=function()
    for convar,value in pairs(OPTIMAL_CLIENT_DEFAULTS) do writeSettingValue(convar,value,false)end
   end})
 end

	local function currentModeName()
		local cv = GetConVar("codhud_selected_gamemode")
		return cv and cv:GetString() == "dm" and "Free-for-All" or "Team Deathmatch"
	end

	local function getHUDLevelData(ply)
		local level = 1
		local xp = IsValid(ply) and ply:GetNW2Float("CoDHUD_XP", 0) or 0
		if isfunction(CalculateLevelFromXP) then
			local ok, calculated = pcall(CalculateLevelFromXP, xp)
			if ok and isnumber(calculated) then level = calculated end
		end

		local hudType = isfunction(CoDHUD_GetHUDType) and CoDHUD_GetHUDType() or "mw2"
		local hud = istable(CoDHUD) and CoDHUD[hudType] or nil
		local icon = CoDHUD.RankIcon and CoDHUD.RankIcon(level, IsValid(ply) and ply:GetNW2Int("CoDHUD_Prestige", 0)) or nil
		return level, icon, hud
	end

	local function addCallsignAssetGrid(canvas, kind, selectedPath, onChoose)
		return GW4X.Callsign.CreatePicker(canvas, kind, selectedPath, onChoose, PlayMenuSound)
	end

	local visibleRoster,nextRoster={},{}
	local rosterSeen=false
	local function syncRosterAudio(players,visible)
		table.Empty(nextRoster)
		local localPlayer=LocalPlayer()
		for index=1,visible do
			local member=players[index]
			if member~=localPlayer then nextRoster[member:UserID()]=true end
		end
		if rosterSeen then
			for id in pairs(visibleRoster) do
				if not nextRoster[id] then
					surface.PlaySound("gw4x/pausemenu/mp_player_leave_elec.wav")
					break
				end
			end
			for id in pairs(nextRoster) do
				if not visibleRoster[id] then
					surface.PlaySound("gw4x/pausemenu/mp_player_join_gate.wav")
					break
				end
			end
		end
		visibleRoster,nextRoster=nextRoster,visibleRoster
		rosterSeen=true
	end

	local function createPrivateMatchShowcase()
		clearShowcase()
		setDetail("", {})
		local mapName = game.GetMap()
		local modeName = currentModeName()
		local mapMaterial = GW4X.MapArt.Get(mapName)

		local mapW = math.floor(screenW * 0.253125)
		local mapH = math.floor(screenH * 0.255)
		local strip = 45*scale
		local mapX = math.floor(screenW * 0.075)
		local mapY = math.floor(screenH * 0.51)
		privateMatchPanel = vgui.Create("DPanel", frame)
		privateMatchPanel:SetPos(mapX, mapY)
		privateMatchPanel:SetSize(mapW, mapH)
		privateMatchPanel:SetZPos(8)
		privateMatchPanel.Paint = function(self, width, height)
			draw.RoundedBox(0, 0, 0, width, height, Color(35, 37, 36, 175))
			if mapMaterial and not mapMaterial:IsError() then
				GW4X.MapArt.Draw(mapMaterial, 0, 0, width, height, 255)
			else
				draw.RoundedBox(0, 0, 28, width, height - 56, Color(160, 162, 159, 48))
				draw.SimpleText(T("Map art unavailable"), "GW4XPauseSmall", width * 0.5, height * 0.5,
					Color(220, 222, 219, 155), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
			draw.RoundedBox(0, 0, 0, width, strip, Color(0, 0, 0, 120))
			draw.SimpleText(GW4X.MapArt.Name(mapName), "GW4XPauseSmall", width - 9*scale, strip/2,
				Color(245, 246, 242), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			draw.RoundedBox(0, 0, height - strip, width, strip, Color(0, 0, 0, 120))
			draw.SimpleText(T(modeName), "GW4XPauseSmall", width - 9*scale, height - strip/2,
				Color(245, 246, 242), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		end

		local listX = math.floor(screenW * 0.63)
		local listY = math.floor(screenH * 0.0833)
		local listW = math.floor(screenW * 0.295)
		local listH = math.floor(screenH * 0.79)
		playerRosterPanel = vgui.Create("DPanel", frame)
		playerRosterPanel:SetPos(listX, listY)
		playerRosterPanel:SetSize(listW, listH)
		playerRosterPanel:SetZPos(8)
		local rosterCard={roster=true}
		local scoreColor=Color(215,218,215)
		local memberColor=Color(235,237,234)
		local localColor=Color(235,196,84)
		local rowColor=Color(28,30,29,105)
		local font="GW4XPauseSmall"
		playerRosterPanel.Paint = function(self, width, height)
			local finalRows=MENU.PostMatchID and MENU.LastMatchRows
			local players=finalRows or player.GetAll()
			local maxRows=SCENE.PlayerRosterCapacity()
			local visible=math.min(#players,maxRows)
			if not finalRows and not IsValid(summaryPanel) and not IsValid(classPreviewPanel) then syncRosterAudio(players,visible) end
			draw.SimpleText(T("Max Players")..": "..maxRows, font, 0, 0,
				Color(230, 232, 229), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

			surface.SetFont(font)
			local scores={}
			local scoreWidth=surface.GetTextSize("0000")
			for index=1,visible do
				scores[index]=tostring(finalRows and (players[index].score or 0) or CoDHUD.MatchStats.Score(players[index]))
				local pointsWidth=surface.GetTextSize(scores[index])
				scoreWidth=math.max(scoreWidth,pointsWidth)
			end
			local scoreRight=width-8*scale
			local levelRight=scoreRight-scoreWidth-20*scale
			local iconSize=36*scale
			local iconX=levelRight-surface.GetTextSize("70")-8*scale-iconSize
			local rowY,hovered=58*scale,nil
			local mx,my=self:LocalCursorPos()
			for index=1,visible do
				local ply = players[index]
				local expanded=not finalRows and self.GW4XHoveredPlayer==ply
				local rowHeight=expanded and 90*scale or 39*scale
				if mx>=0 and mx<=width and my>=rowY and my<rowY+rowHeight then hovered=ply end
				if expanded then
					GW4X.Callsign.DrawCard(ply,0,rowY,width,rowHeight,rosterCard)
				else
					draw.RoundedBox(0,0,rowY,width,37*scale,rowColor)
					local name,level,rankIcon,isLocal
					if finalRows then
						name,isLocal=ply.name,ply.isLocal
						level=CalculateLevelFromXP and CalculateLevelFromXP(ply.xp or 0,"mw2") or 1
						rankIcon=CoDHUD.RankIcon and CoDHUD.RankIcon(level,ply.prestige)
					else
						name,isLocal=ply:Nick(),ply==LocalPlayer()
						level,rankIcon=getHUDLevelData(ply)
					end
					surface.SetFont(font)
					local nameWidth=math.max(1,iconX-48*scale)
					local nameFont=surface.GetTextSize(name)>nameWidth and GW4X.Callsign.FitFont(name,28*scale,nameWidth) or font
					draw.SimpleText(name,nameFont,35*scale,rowY+18.5*scale,isLocal and localColor or memberColor,
						TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
					if rankIcon and not rankIcon:IsError() then
						surface.SetMaterial(rankIcon)
						surface.SetDrawColor(255,255,255,235)
						surface.DrawTexturedRect(iconX,rowY+.5*scale,iconSize,iconSize)
					end
					draw.SimpleText(tostring(level),font,levelRight,rowY+17*scale,memberColor,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
					draw.SimpleText(scores[index],font,scoreRight,rowY+17*scale,scoreColor,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
				end
				rowY=rowY+rowHeight+3*scale
			end
			if not finalRows then
				for slot=visible+1,maxRows do
					if rowY+37*scale>height then break end
					SCENE.DrawSearchingRow(T("Searching"),font,35*scale,rowY+18.5*scale,iconX+iconSize/2,scale,slot)
					rowY=rowY+42*scale
				end
			end
			self.GW4XHoveredPlayer=hovered
			if #players > maxRows then
				draw.SimpleText("+" .. tostring(#players - maxRows) .. " " .. T("more players"),
					font, 8*scale, math.min(rowY+12*scale,height-40*scale),
					Color(205, 208, 205), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
		end
	end

	showPrivateMatch = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		classPageOpen = false
		customClassesPageOpen = false
		setOpaqueMenuBackground(true)
		screenTitle = "PRIVATE MATCH"
		frame.GW4XPrivateMatch=true
		MENU.Back = MENU.PostMatchID and CloseMenu or showMainPage
		createPrivateMatchShowcase()

		local y = 0
		AddMenuButton(menu, "Start Game", y, function()
			if not canStartRound() then return end
			net.Start("CoDHUD_StartRound")
			net.SendToServer()
			CloseMenu(true)
		end, leftRailWidth, canStartRound, function()
			setDetail("Start Game", { "Start the match." })
		end)
		y = y + 45*scale
		privateMatchButtons.setup=AddMenuButton(menu, "Game Setup", y, function()
			showGameSetup()
		end, leftRailWidth, nil, function()
			setDetail("Game Setup", { "Change map, game type and rules." })
		end)
		y = y + 45*scale
		addDivider(y)
		y = y
		privateMatchButtons.classes=AddMenuButton(menu, "Create a Class", y, function()
			showCustomClassesPage(nil,showPrivateMatch,"private_match")
		end, leftRailWidth, nil, function()
			setDetail("Create a Class", { "Create your own custom classes." })
		end)
		privateMatchButtons.classes.GW4XNew=function()return GW4X.Barracks.HasNew("pro")end
		y = y + 45*scale
		privateMatchButtons.callsign=AddMenuButton(menu, "Callsign & Killstreaks", y, function()
			showCallsignPage()
		end, leftRailWidth, nil, function()
			setDetail("Callsign & Killstreaks", { "Set your Title, Emblem, and Killstreak Rewards." })
		end)
		privateMatchButtons.callsign.GW4XNew=function()return GW4X.Barracks.HasNew("callsign")end
		y = y + 45*scale
		local barracks=AddMenuButton(menu, "Barracks", y, function() showBarracks() end, leftRailWidth, nil, function()
			setDetail("Barracks", { "Challenges, Accolades, and Options." })
		end)
		barracks.GW4XNew=function()return GW4X.Barracks.HasNew("pro") or GW4X.Barracks.HasNew("award")end
		y = y + 45*scale
		addDivider(y)
		if MENU.PostMatchID then
			AddMenuButton(menu, "Resume Game", y, CloseMenu, leftRailWidth)
			y = y + 45*scale
		end
		-- GMod's Lua has no Steam invite dialog, so the row is visual unless something provides one.
		do
			AddMenuButton(menu, "Invite", y, function()
				if isfunction(GW4X.OpenSteamInviteOverlay) then pcall(GW4X.OpenSteamInviteOverlay) end
			end, leftRailWidth, nil, function()
				setDetail("Invite", { "Invite friends to your game." })
			end)
		end
	end

	local function readMapNames()
		local names, seen = {}, {}
		local function add(name)
			if not isstring(name) or not string.match(name, "^[%w_%-]+$") or seen[name] or string.match(string.lower(name), "^background") then return end
			if not file.Exists("maps/" .. name .. ".bsp", "GAME") then return end
			seen[name] = true
			names[#names + 1] = name
		end
		local function collect(value)
			if not istable(value) then return end
			for key, child in pairs(value) do
				if isstring(child) then
					add(child)
				elseif istable(child) then
					collect(child)
				elseif isstring(key) and child == true then
					add(key)
				end
			end
		end
		if isfunction(GetMapList) then collect(GetMapList()) end
		local installed = file.Find("maps/*.bsp", "GAME") or {}
		for _, filename in ipairs(installed) do add(string.StripExtension(filename)) end
		table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
		return names
	end

	showMapPicker=function()
  clearMenuItems();clearContent();clearShowcase();setOpaqueMenuBackground(true)
  classPageOpen,customClassesPageOpen=false,false;screenTitle="CHOOSE MAP";setDetail("",{})
  MENU.Back=showGameSetup
  local art=GW4X.MapArt;local installed=readMapNames();local rows={};local known={}
  rows[1]={name="Bonus Maps",bonus=true}
  for _,entry in ipairs(art.Catalog)do
    local row={name=entry[2],id=entry[1]}
    for _,name in ipairs(installed)do if art.Entry(name)==entry then row.map=name;known[name]=true;break end end
    if entry[3]~=true or row.map then rows[#rows+1]=row end
  end
  for _,name in ipairs(installed)do if not art.Entry(name) and not known[name]then rows[#rows+1]={name=art.Name(name),map=name}end end
  local selected=rows[1]
  contentPanel=vgui.Create("DPanel",frame);contentPanel:SetPos(0,144*scale);contentPanel:SetSize(screenW,801*scale);contentPanel:SetMouseInputEnabled(false);contentPanel:SetZPos(-1)
  contentPanel.Paint=function(_,width,height)
   SCENE.DrawSubmenuBackground(0,0,width,height,80)
   local x=screenW*.5833;local pw=screenW*.3422
   surface.SetDrawColor(30,30,30,240);surface.DrawRect(x,0,pw,height)
   draw.SimpleText(upper(T(selected.name)),"GW4XPauseGroup",x+22*scale,22.5*scale,selected.bonus and Color(245,218,61) or color_white,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
   local material=selected.bonus and GW4X.Callsign.Material({path="gw4x/pausemenu/maps/bonus.png"}) or art.Get(selected.id or selected.map)
   if material then art.Draw(material,x+22*scale,49*scale,pw-44*scale,345*scale)end
   if selected.bonus then draw.SimpleText(T("Download bonus multiplayer maps."),"GW4XPauseSmall",x+22*scale,417*scale,color_white,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
   elseif not selected.map then draw.SimpleText(T("To be added"),"GW4XPauseSmall",x+22*scale,417*scale,Color(185,185,180),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)end
  end
  local list=vgui.Create("DScrollPanel",menu);list:SetSize(menu:GetWide(),801*scale);list:GetVBar():SetWide(4*scale)
  for _,entry in ipairs(rows)do
   local row=AddMenuButton(list:GetCanvas(),entry.name,0,function()
    if entry.bonus then gui.OpenURL("https://steamcommunity.com/workshop/browse/?appid=4000&requiredtags%5B%5D=Map")
    elseif entry.map and isRoundAdmin()then net.Start("GW4X_PauseMenu_ChangeMap");net.WriteString(entry.map);net.SendToServer();CloseMenu()end
   end,leftRailWidth,true,function()selected=entry end)
   row.GW4XPreserveCase=true
   if entry.bonus then row.GW4XLabelColor=Color(245,218,61) end
   row:Dock(TOP);row:SetTall(45*scale)
  end
 end

	showModePicker = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen = false
		customClassesPageOpen = false
		setOpaqueMenuBackground(true)
		screenTitle = "CHOOSE GAME MODE"
		frame.GW4XModePicker = true
		setDetail("", {})
		MENU.Back = showGameSetup

		local active = GetConVar("codhud_selected_gamemode")
		local activeValue = active and active:GetString() or "war"
		local modes = {
			{ "Free-for-All", "dm", "Kill everyone. First player to reach the score limit ends the game, the top 3 players win." },
			{ "Team Deathmatch", "war", "Kill players on the opposing team. The first team to reach the score limit wins!" },
			{ "Search and Destroy", nil, "Teams take turns defending and destroying an objective." },
			{ "Sabotage", nil, "1 bomb in the center of the map. Grab it and destroy the enemy objective!" },
			{ "Domination", nil, "Capture and hold the designated positions to gain points." },
			{ "Headquarters", nil, "Capture the headquarters and defend it from the enemy." },
			{ "Capture The Flag", nil, "Get the enemy team's flag, bring it to your base, and capture it by touching your flag while it's at your base." },
			{ "Demolition", nil, "Teams alternate in attacking and defending two bomb sites, both of which must be destroyed by the attacking team equipped with bombs." }
		}
		local selected = 1
		for index, mode in ipairs(modes) do
			if mode[2] == activeValue then selected = index break end
		end

		modeDescriptionPanel = vgui.Create("DPanel", frame)
		modeDescriptionPanel:SetPos(math.floor(screenW * 0.60625), 144*scale)
		modeDescriptionPanel:SetSize(math.floor(screenW * 0.31875), 801*scale)
		modeDescriptionPanel:SetZPos(9)
		modeDescriptionPanel.Paint = function(self, width, height)
			local mode = modes[selected]
			if not mode then return end
			surface.SetDrawColor(0, 0, 0, 255)
			surface.DrawRect(0, 0, width, height)
			draw.SimpleText(T(mode[1]), GW4X.Callsign.Font(34*scale,"clean"), 18*scale, 25*scale,
				color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.DrawText(wrapText(T(mode[3]), "GW4XPauseItem", width - 36*scale), "GW4XPauseItem", 18*scale, 50*scale,
				Color(200,202,199), TEXT_ALIGN_LEFT)
			if not mode[2] then
				draw.DrawText(wrapText(T("To be added"), "GW4XPauseSmall", width - 32),
					"GW4XPauseSmall", 16, height - 68, Color(165, 167, 165), TEXT_ALIGN_LEFT)
			end
		end

		for index, mode in ipairs(modes) do
			local selectedMode = mode[2]
			local modeIndex = index
			AddMenuButton(menu, mode[1], (index - 1) * 45*scale, function()
				selected = modeIndex
				if not selectedMode then return end
				if writeSettingValue("codhud_selected_gamemode", selectedMode, true) then
					showGameSetup()
				end
			end, leftRailWidth, true, function()
				selected = modeIndex
			end)
		end
	end

	showGameRules = function()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen = false
		customClassesPageOpen = false
		setOpaqueMenuBackground(true)
		screenTitle = upper(currentModeName())
		frame.GW4XHeadingX = screenW * 0.5
		setDetail("", {})
		MENU.Back = showGameSetup

		local panel = vgui.Create("DPanel", frame)
		panel:SetPos(0, math.floor(screenH * 0.1333))
		panel:SetSize(screenW, math.floor(screenH * 0.7167))
		contentPanel = panel
		panel.Paint = function(_, width, height)
			SCENE.DrawSubmenuBackground(0,0,width,height*.4729,120)
			SCENE.DrawSubmenuBackground(0,height*.5762,width,height*.4238,120)
		end

		local timeCV = GetConVar("codhud_time_limit")
		local scoreCV = GetConVar("codhud_score_limit")
		local function translateRuleValue(value)
			local seconds=value:match("^(%d+) Seconds$")
			if seconds then return seconds.." "..T("Seconds") end
			local minutes = string.match(value, "^(%d+) Minutes$")
			if minutes then return minutes .. " " .. T("Minutes") end
			local points = string.match(value, "^(%d+) Points$")
			if points then return points .. " " .. T("Points") end
			return T(value)
		end
		local groups = {
			{ title = "GAME RULES", rows = {
				{ "Time Limit:", "time" }, { "Score Limit:", "score" }
			} },
			{ title = "PLAYER OPTIONS", rows = {
				{ "Number of Lives:", "lives" }, { "Respawn Delay:", "respawn" },
				{ "Max Health:", "health" }, { "Health Regeneration:", "regen" }, { "KillCam:", "killcam" }
			} },
			{ title = "TEAM OPTIONS", rows = {
				{ "Spectating:", "spectating" }, { "Wave Spawn Delay:", "wave" },
				{ "Force Respawn:", "force" }, { "Friendly Fire:", "friendly" }
			} },
			{ title = "GAMEPLAY OPTIONS", rows = {
				{ "Headshots Only:", "headshots" }, { "Perks:", "perks" },
				{ "Killstreak Rewards:", "killstreaks" }, { "Hardcore Mode:", "hardcore" }, { "3rd Person:", "thirdperson" },
				{ "Loadout Options", "loadout" }
			} }
		}
		local groupW = math.min(600*scale, screenW*.38)
		local groupH = 364*scale
		local gapX,gapY=12*scale,81*scale
		local groupLeft = (screenW - groupW * 2 - gapX) * .48
		local ruleChoices = {
			time = {
				{ "Unlimited", 0 }, { "5 Minutes", 5 }, { "10 Minutes", 10 },
				{ "20 Minutes", 20 }, { "30 Minutes", 30 }
			},
			score = {
				{ "Unlimited", 0 }, { "2500 Points", 25 }, { "5000 Points", 50 },
				{ "7500 Points", 75 }, { "10000 Points", 100 }, { "15000 Points", 150 }
			},
			friendly = { { "Disabled", 0 }, { "Enabled", 1 } }
		}
		local ruleConVars = {
			time = "codhud_time_limit",
			score = "codhud_score_limit",
			friendly = "codhud_friendly_fire"
		}
		for key,setting in pairs(GW4X.Rules.Settings) do ruleChoices[key]=setting[2];ruleConVars[key]="gw4x_rule_"..key end
		ruleChoices.killcam=ruleChoices.friendly;ruleConVars.killcam="gw4x_killcam_enable"
		local function ruleValue(rule)
			if rule == "time" then
				local value = timeCV and timeCV:GetInt() or 0
				return value <= 0 and "Unlimited" or (tostring(value) .. " Minutes")
			elseif rule == "score" then
				local kills = scoreCV and scoreCV:GetInt() or 0
				return kills <= 0 and "Unlimited" or (tostring(kills * 100) .. " Points")
			end
			local cv=GetConVar(ruleConVars[rule])
			for _,choice in ipairs(ruleChoices[rule]) do if cv and cv:GetFloat()==choice[2] then return choice[1] end end
			return "Disabled"
		end
        local activeRulePopup
        local function rulePopup()
            local popup = DermaMenu()
            activeRulePopup = popup
            popup:SetMinimumWidth(272*scale)
            popup.Paint = function(_, w, h)
                surface.SetDrawColor(104, 104, 104, 255)
                surface.DrawRect(0, 0, w, h)
                surface.SetDrawColor(132, 132, 132, 255)
                surface.DrawOutlinedRect(0, 0, w, h)
            end
            return popup
        end
        local function ruleOption(popup, text, select, checked)
            local option = popup:AddOption(text, select)
            option:SetTextColor(Color(238, 240, 237))
            option:SetFont("GW4XPauseSmall")
            option:SetTall(34*scale)
            -- Selected and hovered rows pulse like pause menu items; no tick or hover material.
            option.Paint = function(self)
                local hovered = self:IsHovered()
                if hovered and not self.GW4XHoverStartedAt then self.GW4XHoverStartedAt = SysTime() end
                if not hovered then self.GW4XHoverStartedAt = nil end
                if not (hovered or checked) then self:SetTextColor(Color(238, 240, 237)) return end
                local elapsed = SysTime() - (self.GW4XHoverStartedAt or 0)
                local dim = (1 - math.cos(elapsed * math.pi * 2 / MENU_HOVER_PULSE_SECONDS)) * 0.5
                self:SetTextColor(Color(math.floor(242 - 96 * dim), math.floor(244 - 96 * dim), math.floor(241 - 96 * dim)))
            end
        end
        local function openRuleMenu(anchor, rule)
            if not isRoundAdmin() then return end
            local popup = rulePopup()
			for _, choice in ipairs(ruleChoices[rule]) do
				local selectedLabel, selectedValue = choice[1], choice[2]
                ruleOption(popup, translateRuleValue(selectedLabel), function()
                    if writeSettingValue(ruleConVars[rule], selectedValue, true) then PlayMenuSound("select") end
                end, selectedLabel == ruleValue(rule))
            end
			local x, y = anchor:LocalToScreen(groupW*.615, anchor:GetTall())
			popup:Open(x,y)
		end
		local function addEditableRuleRow(card, y, label, rule)
			local button = vgui.Create("DButton", card)
			button:SetPos(0, y)
			button:SetSize(groupW, 40*scale)
			button:SetText("")
			button:SetEnabled(rule == "loadout" or isRoundAdmin())
			button:SetCursor("blank")
			button.Paint = function(self, width, height)
				local enabled = self:IsEnabled()
				if self:IsHovered() and enabled and not IsValid(activeRulePopup) then
					SCENE.DrawSelection("rules",0,0,width,height)
				end
				local color = enabled and Color(238, 240, 237) or Color(156, 158, 155, 170)
				draw.SimpleText(T(label), "GW4XPauseSmall", 10*scale, height * 0.5,
					color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				if rule ~= "loadout" then
					draw.SimpleText(translateRuleValue(ruleValue(rule)), "GW4XPauseSmall", groupW*.615, height * 0.5,
						enabled and Color(200, 202, 199) or color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				end
			end
			button.DoClick = function(self)
				if not self:IsEnabled() then return end
				PlayMenuSound("hover")
				if rule == "loadout" then showLoadoutOptions() return end
                openRuleMenu(self, rule)
			end
		end
        local function addFactionSelection(card)
            local factions = CoDHUD.Factions
            local draft, draftUntil
            local function currentMask()
                local mask = factions.SelectionMask()
                if draft == mask or draftUntil and RealTime() >= draftUntil then draft = nil end
                return draft or mask
            end

            local row = vgui.Create("DButton", card)
            row:SetPos(0, 202*scale)
            row:SetSize(groupW, 40*scale)
            row:SetText("")
            row:SetEnabled(isRoundAdmin())
            row:SetCursor("blank")
            row.Paint = function(self, w, h)
                if self:IsEnabled() and self:IsHovered() and not IsValid(activeRulePopup) then SCENE.DrawSelection("rules", 0, 0, w, h) end
                local mask = currentMask()
                local labels = {}
                for _, choice in ipairs(factions.SelectionChoices) do
                    if bit.band(mask, choice.flag) ~= 0 then labels[#labels + 1] = T(choice.label) end
                end
                local name = #labels > 0 and table.concat(labels, ", ") or T("Automatic")
                local display = fitExplanationText(name, "GW4XPauseSmall", w*.36)
                local color = self:IsEnabled() and color_white or Color(156, 158, 155, 170)
                draw.SimpleText(T("Faction Selection"), "GW4XPauseSmall", 10*scale, h*.5, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                draw.SimpleText(display, "GW4XPauseSmall", w*.615, h*.5, self:IsEnabled() and Color(200, 202, 199) or color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
            row.DoClick = function(self)
                if not isRoundAdmin() then return end
                local popup = rulePopup()
                local function addChoice(label, flag)
                    local option=vgui.Create("DButton",popup)
                    option:SetText("")
                    option:SetTall(34*scale)
                    popup:AddPanel(option)
                    option.Paint=function(button,w,h)
                        local mask=currentMask()
                        local active=flag==0 and mask==0 or flag~=0 and bit.band(mask,flag)~=0
                        local hovered=button:IsHovered()
                        if hovered and not button.GW4XHoverStartedAt then button.GW4XHoverStartedAt=SysTime() end
                        if not hovered then button.GW4XHoverStartedAt=nil end
                        local color=Color(174,178,170)
                        if hovered or active then
                            local dim=(1-math.cos((SysTime()-(button.GW4XHoverStartedAt or 0))*math.pi*2/MENU_HOVER_PULSE_SECONDS))*.5
                            color=Color(math.floor(242-96*dim),math.floor(244-96*dim),math.floor(241-96*dim))
                        end
                        draw.SimpleText(T(label),"GW4XPauseSmall",25*scale,h*.5,color,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
                    end
                    option.DoClick=function()
                        local nextMask=flag==0 and 0 or bit.bxor(currentMask(),flag)
                        if writeSettingValue(factions.SelectionConVar,nextMask,true) then
                            draft,draftUntil=nextMask,RealTime()+1
                            PlayMenuSound("select")
                        end
                    end
                end
                addChoice("Automatic", 0)
                for _, choice in ipairs(factions.SelectionChoices) do
                    addChoice(choice.label, choice.flag)
                end
                local x, y = self:LocalToScreen(groupW*.615, self:GetTall())
                popup:Open(x, y)
            end
        end

		for index, group in ipairs(groups) do
			local column = (index - 1) % 2
			local row = math.floor((index - 1) / 2)
			local card = vgui.Create("DPanel", panel)
			card:SetPos(groupLeft + column * (groupW + gapX), row * (groupH + gapY))
			card:SetSize(groupW, groupH)
			card.Paint = function(self, width, height)
				
				draw.SimpleText(T(group.title), "GW4XPauseGroup", groupW*.335, 18*scale,
					Color(248, 248, 245), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
			for rowIndex, values in ipairs(group.rows) do
				addEditableRuleRow(card, 40*scale + (rowIndex - 1) * 40.5*scale, values[1], values[2])
			end
            if group.title == "TEAM OPTIONS" then addFactionSelection(card) end
		end
	end

	showLoadoutOptions = function()
		clearMenuItems()
		clearContent()
		clearShowcase()
		setOpaqueMenuBackground(true)
		screenTitle = "LOADOUT OPTIONS"
		frame.GW4XHeadingX = screenW * .5
		setDetail("", {})
		MENU.Back = showGameRules

		local panel = vgui.Create("DPanel", frame)
		contentPanel = panel
		panel:SetPos(0, 144 * scale)
		panel:SetSize(screenW, 740 * scale)
		local columnWidth = math.min(570 * scale, screenW * .42)
		local gap = 42 * scale
		local left = (screenW - columnWidth * 2 - gap) / 2
		panel.Paint = function(_, w, h)
			SCENE.DrawSubmenuBackground(0, 0, w, h, 120)
			for i, title in ipairs({"Disabled", "Allowed"}) do
				draw.SimpleText(upper(T(title)), "GW4XPauseGroup",
					left + (i - 1) * (columnWidth + gap) + columnWidth / 2, 23 * scale,
					color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		end

		local lists = {}
		for _, allowed in ipairs({false, true}) do
			local scroll = vgui.Create("DScrollPanel", panel)
			scroll:SetPos(left + (allowed and columnWidth + gap or 0), 48 * scale)
			scroll:SetSize(columnWidth, 674 * scale)
			local bar = scroll:GetVBar()
			bar:SetWide(5 * scale)
			local canvas = scroll:GetCanvas()
			canvas.OnSizeChanged = function(self, width)
				for _, row in ipairs(self:GetChildren()) do row:SetWide(width - row:GetX()) end
			end
			bar.Paint, bar.btnUp.Paint, bar.btnDown.Paint = function() end, function() end, function() end
			bar.btnGrip.Paint = function(_, w, h)
				surface.SetDrawColor(228, 228, 224, 135)
				surface.DrawRect(0, 0, w, h)
			end
			lists[allowed] = scroll
		end

		local function addRow(scroll, x, y, height, onClick)
			local button = scroll:Add("DButton")
			button:SetPos(x, y)
			button:SetSize(math.max(1, scroll:GetCanvas():GetWide() - x), height * scale)
			button:SetText("")
			button:SetCursor("blank")
			button.OnCursorEntered = function()
				if onClick and isRoundAdmin() then PlayMenuSound("hover") end
			end
			button.DoClick = function()
				if not onClick or not isRoundAdmin() then return end
				PlayMenuSound("select")
				onClick()
			end
			return button
		end

		local function rebuild()
			local editor = GW4X.LoadoutMenu
			local groupsBySide = editor and editor.GetWeaponRuleGroups() or {}
			for side, scroll in pairs(lists) do
				local bar = scroll:GetVBar()
				local position = bar:GetScroll()
				scroll:Clear()
				local y = 0
				for index, group in ipairs(groupsBySide[side] or {}) do
					local moveGroup
					if group.id then
						moveGroup = function() GW4X.Loadouts.SetWeaponAddonAllowed(group.id, not side) end
					end
					if index > 1 then y = y + math.Round(10 * scale) end
					local heading = addRow(scroll, 0, y, 39, moveGroup)
					y = y + heading:GetTall()
					local title = fitExplanationText(group.name, "GW4XPauseGroup", columnWidth - 52 * scale)
					if title ~= group.name then heading:SetTooltip(group.name) end
					heading.Paint = function(self, w, h)
						surface.SetDrawColor(0, 0, 0, 116)
						surface.DrawRect(0, 0, w, h)
						if moveGroup and isRoundAdmin() then
							if self:IsHovered() then SCENE.DrawSelection("rules", 0, 0, w, h) end
							draw.SimpleText(side and "<" or ">", "GW4XPauseGroup", w - 12 * scale, h / 2,
								color_white, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
						end
						draw.SimpleText(title, "GW4XPauseGroup", 12 * scale, h / 2,
							color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
					end

					for _, entry in ipairs(group.weapons) do
						local row = addRow(scroll, math.Round(12 * scale), y, 52, function()
							GW4X.Loadouts.SetWeaponAllowed(entry.class, not side)
						end)
						y = y + row:GetTall()
						local name = fitExplanationText(entry.name, "GW4XPauseSmall", columnWidth - 130 * scale)
						if name ~= entry.name then row:SetTooltip(entry.name) end
						local icon = getClassPreviewIcon(entry.icon)
						local preview = icon and GW4X.ClassPreview
						if not icon and isstring(entry.model) and file.Exists(entry.model, "GAME") then
							local image = vgui.Create("SpawnIcon", row)
							image:SetSize(44 * scale, 44 * scale)
							image:SetPos(26 * scale, 4 * scale)
							image:SetMouseInputEnabled(false)
							image:SetKeyboardInputEnabled(false)
							image:SetModel(entry.model)
						elseif not icon then
							icon = getClassPreviewIcon("icon16/gun.png")
						end
						row.Paint = function(self, w, h)
							if self:IsHovered() and isRoundAdmin() then SCENE.DrawSelection("rules", 0, 2, w, h - 4) end
							if preview then
								preview.DrawImage(entry.icon, 8 * scale, 3 * scale, 80 * scale, h - 6 * scale)
							elseif icon then
								SCENE.DrawImage(icon, 8 * scale, 3 * scale, 80 * scale, h - 6 * scale)
							end
							draw.SimpleText(name, "GW4XPauseSmall", 100 * scale, h / 2,
								color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
						end
					end
				end
				scroll:InvalidateLayout(true)
				bar:SetScroll(position)
			end
		end
		hook.Add("GW4XLoadoutWeaponRulesChanged", panel, function() rebuild() end)
		rebuild()
		GW4X.Loadouts.RequestWeaponRules()
	end

	showPasswordPage=function()
  showGameSetup()
  frame:SetKeyboardInputEnabled(true)
  local close=function()if IsValid(frame)then frame:SetKeyboardInputEnabled(false)end;MENU.Back=showGameSetup end
  local dialog=SCENE.Dialog(frame,"Password","",{{"OK",function(value)
   if isRoundAdmin()then net.Start("GW4X_PauseMenu_ChangePassword");net.WriteString(string.sub(value or "",1,64));net.SendToServer()end
  end}},{value="",onclose=close})
  contentPanel=dialog
  MENU.Back=function()dialog:Remove();showGameSetup()end
 end

	local killstreakRewards = {
		{ id = "uav", name = "UAV", kills = 3, description = "Shows enemies on the minimap." },
		{ id = "care_package", name = "Care Package", kills = 4, description = "Airdrop a random killstreak or ammo." },
		{ id = "counter_uav", name = "Counter-UAV", kills = 4, description = "Temporarily disables enemy radar." },
		{ id = "sentry_gun", name = "Sentry Gun", kills = 5, description = "Airdrop a placeable Sentry Gun." },
		{ id = "predator_missile", name = "Predator Missile", kills = 5, description = "Remote control missile." },
		{ id = "precision_airstrike", name = "Precision Airstrike", kills = 6, description = "Call in a directional airstrike." },
		{ id = "harrier_strike", name = "Harrier Strike", kills = 7, description = "Airstrike with a hovering Harrier." },
		{ id = "attack_helicopter", name = "Attack Helicopter", kills = 7, description = "Call in a support helicopter." },
		{ id = "emergency_airdrop", name = "Emergency Airdrop", kills = 8, description = "Airdrop 4 random killstreaks or ammo." },
		{ id = "pave_low", name = "Pave Low", kills = 9, description = "Heavily armored assault helicopter." },
		{ id = "stealth_bomber", name = "Stealth Bomber", kills = 9, description = "Airstrike undetectable on enemy maps." },
		{ id = "chopper_gunner", name = "Chopper Gunner", kills = 11, description = "Be the gunner of an attack helicopter." },
		{ id = "ac130", name = "AC130", kills = 11, description = "Be the gunner of an AC130." },
		{ id = "emp", name = "EMP", kills = 15, description = "Temporarily disables enemy electronics." },
		{ id = "tactical_nuke", name = "Tactical Nuke", kills = 25, description = "End the game with a bang." }
	}

	local function getSelectedKillstreakIDs()
		local cv = GetConVar("gw4x_callsign_killstreaks")
		local requested, selected, costs = {}, {}, {}
		for id in string.gmatch(cv and cv:GetString() or "", "([^,]+)") do requested[id] = true end
		local count = 0
		for _, reward in ipairs(killstreakRewards) do
			if requested[reward.id] and not costs[reward.kills] and count < 3 then
				selected[reward.id], costs[reward.kills] = true, true
				count = count + 1
			end
		end
		return selected
	end

	local function selectedKillstreakList()
		local selected = getSelectedKillstreakIDs()
		local result = {}
		for _, reward in ipairs(killstreakRewards) do
			if selected[reward.id] then result[#result + 1] = reward end
		end
		return result
	end

	local function drawRewardTile(reward,x,y,w,h)
		surface.SetDrawColor(18,18,18,215)
		surface.DrawRect(x,y,w,h)
		surface.SetDrawColor(72,72,70,180)
		surface.DrawRect(x+5*scale,y+5*scale,w-10*scale,h-10*scale)
        SCENE.DrawImage(GW4X.Callsign.KillstreakIcon(reward and reward.id),x+w*.14,y+h*.065,w*.72,h*.67)
        if not reward then return end
		draw.SimpleText(reward.kills.." "..T("Kills"),GW4X.Callsign.Font(32*scale),x+w/2,y+h*.83,
			Color(219,219,215),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
	end

	local function saveKillstreakSelection(selected)
		local values, costs = {}, {}
		for _, reward in ipairs(killstreakRewards) do
			if selected[reward.id] and not costs[reward.kills] and #values < 3 then
				values[#values + 1], costs[reward.kills] = reward.id, true
			end
		end
		writeSettingValue("gw4x_callsign_killstreaks", table.concat(values, ","), false)
	end

	local function createCallsignCard(parent, x, y, width, height)
		local card = vgui.Create("DPanel", parent)
		card:SetPos(x, y)
		card:SetSize(width, height)
		card:SetMouseInputEnabled(false)
		local rewards=selectedKillstreakList()
		card.Paint = function(self, panelW, panelH)
			GW4X.Callsign.DrawCard(LocalPlayer(), 0, 0, panelW, panelH * 0.455)
			draw.SimpleText(T("KILLSTREAKS"), GW4X.Callsign.Font(32*scale, "clean"), panelW * 0.5, panelH * 0.52,
				Color(245, 247, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			local tileW = panelW * 0.317
			for index = 1, 3 do
				drawRewardTile(rewards[index],(index-1)*panelW*.342,panelH*.584,tileW,panelH*.416)
			end
		end
		return card
	end


 local function referencePage(title,build,exit)
  closeSubmenuOverlay();clearMenuItems();clearContent();clearShowcase()
  classPageOpen,customClassesPageOpen=false,false
  setOpaqueMenuBackground(true);screenTitle=title;setDetail("",{})
  MENU.Back=exit or showPrivateMatch
  contentPanel=build()
 end
 local addUnlockAll
 showBarracks=function()
  referencePage("BARRACKS",function()return GW4X.Barracks.Record(frame,function()
   if GetConVar("gw4x_unlock_all_revealed"):GetBool() then return end
   RunConsoleCommand("gw4x_unlock_all_revealed","1")
   surface.PlaySound("gw4x/audio/night_vision_on.wav")
   addUnlockAll()
  end)end)
  frame.GW4XBarracks=true
  local challenges=AddMenuButton(menu,"Challenges",0,showChallenges,leftRailWidth,nil,
   function()setDetail("",{T("Complete challenges to gain XP and unlock items.")})end)
  challenges.GW4XNew=function()return GW4X.Barracks.HasNew("pro")end
  local accolades=AddMenuButton(menu,"Accolades",45*scale,function()
   referencePage("ACCOLADES",function()return GW4X.Barracks.Accolades(frame)end,showBarracks)
   frame.GW4XHideHeading=true;menu:SetVisible(false)
  end,leftRailWidth,nil,function()setDetail("",{T("Your match bests.")})end)
  accolades.GW4XNew=function()return GW4X.Barracks.HasNew("award")end
  AddMenuButton(menu,"Options",90*scale,function()showAddonOptions(showBarracks)end,leftRailWidth)
  addDivider(135*scale)
  AddMenuButton(menu,"Prestige Mode",135*scale,function()
   GW4X.Barracks.Prestige(frame,showBarracks,function(fn)MENU.Back=fn end)
  end,leftRailWidth,nil,function()setDetail("",{T("Continue your advancement.")})end)
  -- Easter egg: ten clicks on the XP Required bar reveal Unlock All below Prestige Mode (a toggle, remembered).
  -- Unlock All is lit while everything is still locked; Reset All lights up once Unlock All is on.
  addUnlockAll=function()
   local unlocked=function()return GetConVar("gw4x_unlock_all"):GetBool()end
   AddMenuButton(menu,"Unlock All",180*scale,function()
    SCENE.Dialog(frame,"Are you sure?","Would you like to skip all the grinding\nand unlock all instantly?",{
     {"Don't judge me",unlockEverything},{"Nah, Take me back"}})
   end,leftRailWidth,function()return not unlocked()end,function()
    setDetail("",{T("Bypass every killstreak lock and perk requirement.")})
   end)
   AddMenuButton(menu,"Reset All",225*scale,function()
    SCENE.Dialog(frame,"Are you sure?","Different from prestige, every element you have\never unlocked including Titles, Emblems\nand basically everything else.",{
     {"Yes",function()
      timer.Simple(0,function()
       SCENE.Dialog(frame,"Are you absolutely sure?","There is no going back from this decision.",{
        {"YES",function()
         surface.PlaySound("gw4x/audio/exp_suitcase_bomb_stereo_sweet1.wav")
         GW4X.Barracks.ResetAll()
        end},{"No, Take me back"}})
      end)
     end},{"No"}},{height=278})
   end,leftRailWidth,unlocked,function()
    setDetail("",{T("Erase every unlock and all progress.")})
   end)
  end
  if GetConVar("gw4x_unlock_all_revealed"):GetBool() then addUnlockAll() end
 end
 showChallenges=function()
  referencePage("CHALLENGES",function()
   return GW4X.Barracks.Challenges(frame,{exit=showBarracks,back=function(fn)MENU.Back=fn end,content=function(p)contentPanel=p end})
  end,showBarracks)
  frame.GW4XHideHeading=true;menu:SetVisible(false)
 end

	showCallsignPage = function()
		showPrivateMatch()
		setOpaqueMenuBackground(true)
		MENU.Back = showPrivateMatch
		local list=createSubmenuOverlay("SELECT YOUR...",privateMatchButtons.callsign,3,369*scale)
		local description=""
		for index,item in ipairs({
			{"TITLE",showTitlePage,"Choose your title.","cardtitle_"},
			{"EMBLEM",showEmblemPage,"Choose your emblem.","cardicon_"},
			{"KILLSTREAK REWARDS",showKillstreakPage,"Choose your rewards for getting killstreaks."}
		}) do
			local row=AddMenuButton(list,item[1],(index-1)*45*scale,item[2],leftRailWidth,nil,function()
				description=wrapText(T(item[3]),"GW4XPauseSmall",415*scale)
			end)
			if item[4] then row.GW4XNew=function()return GW4X.Barracks.HasNewPrefix("callsign",item[4])end end
		end
		local paintOverlay=submenuOverlay.Paint
		submenuOverlay.Paint=function(self,width)
			paintOverlay(self,width)
			draw.DrawText(description,"GW4XPauseSmall",leftRailWidth-7*scale,562*scale,
				Color(212,212,209),TEXT_ALIGN_RIGHT)
		end
		contentPanel = vgui.Create("DPanel", submenuOverlay)
		contentPanel:SetPos(math.floor(screenW*.403125),293*scale)
		contentPanel:SetSize(math.min(468*scale,screenW*.35),346*scale)
		contentPanel:SetMouseInputEnabled(false)
		contentPanel.Paint = nil
		createCallsignCard(contentPanel, 0, 0, contentPanel:GetWide(), contentPanel:GetTall())
	end

	showTitlePage = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen, customClassesPageOpen = false, false
		setOpaqueMenuBackground(true)
		screenTitle = "TITLE"
		frame.GW4XHideHeading = true
		setDetail("", {})
		MENU.Back = showCallsignPage
		local cv = GetConVar("gw4x_callsign_banner")
		contentPanel = addCallsignAssetGrid(frame, "banners", cv and cv:GetString() or "", function(asset)
			writeSettingValue("gw4x_callsign_banner", asset.id, false)
			writeSettingValue("gw4x_callsign_title", "", false)
			showCallsignPage()
		end)
		frame:SetKeyboardInputEnabled(true)
		contentPanel:SetKeyboardInputEnabled(true)
		contentPanel:RequestFocus()
	end

	showEmblemPage = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen, customClassesPageOpen = false, false
		setOpaqueMenuBackground(true)
		screenTitle = "EMBLEM"
		frame.GW4XHideHeading = true
		setDetail("", {})
		MENU.Back = showCallsignPage
		local cv = GetConVar("gw4x_callsign_card_emblem")
		contentPanel = addCallsignAssetGrid(frame, "emblems", cv and cv:GetString() or "", function(asset)
			writeSettingValue("gw4x_callsign_card_emblem", asset.id, false)
			showCallsignPage()
		end)
		frame:SetKeyboardInputEnabled(true)
		contentPanel:SetKeyboardInputEnabled(true)
		contentPanel:RequestFocus()
	end

	showKillstreakPage = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen, customClassesPageOpen = false, false
		setOpaqueMenuBackground(true)
		screenTitle = "KILLSTREAK REWARDS"
		frame.GW4XHideHeading = true
		setDetail("", {})
		local selected = getSelectedKillstreakIDs()
		local original = table.Copy(selected)
		local hoveredReward = killstreakRewards[1]
		local rewards=selectedKillstreakList()
		local leave
		local function dialog(title, body, choices, options)
			if IsValid(confirmationPanel) then return end
			options = options or {}
			options.onclose = function() confirmationPanel = nil MENU.Back = leave end
			confirmationPanel = SCENE.Dialog(frame, title, body, choices, options)
			MENU.Back = function() if IsValid(confirmationPanel) then confirmationPanel:Remove() end end
		end
		-- MW2 stops you leaving with fewer than three rewards selected.
		leave = function()
			if #rewards >= 3 then showCallsignPage() return end
			dialog("You're not done yet!", "You haven't selected all 3 killstreaks.", {
				{"Save and Exit", showCallsignPage},
				{"Exit Without Saving", function() saveKillstreakSelection(original) showCallsignPage() end},
				{"Finish Selecting"}
			})
		end
		MENU.Back = leave
		-- Unlock tokens: see GW4X.Killstreaks.UnlockedRewards.
		local streaks, unlockGreen = GW4X.Killstreaks, Color(120, 224, 110)
		local function unlockState()
			local cv = GetConVar("gw4x_killstreak_unlocks")
			return streaks.UnlockedRewards(LocalPlayer(), cv and cv:GetString() or "")
		end
		local unlocked, remaining = unlockState()
		local function unlockReward(reward)
			dialog("Unlock Killstreak?", reward.name, {
				{"Yes", function()
					local cv = GetConVar("gw4x_killstreak_unlocks")
					local list = cv and cv:GetString() or ""
					writeSettingValue("gw4x_killstreak_unlocks", list == "" and reward.id or list .. "," .. reward.id, false)
					-- The reward's own achieve sound, without the announcer.
					local definition = streaks.ByID[reward.id]
					PlayMenuSound(definition and "gw4x/killstreaks/mp_killstrk_" .. definition.sound .. ".wav" or "select")
				end},
				{"No"}
			}, {bodyColor = Color(239, 195, 77), note = string.format(T("%s unlocks remaining."), remaining)})
		end
		if remaining > 0 then
			timer.Simple(0, function()
				PlayMenuSound("unlocks")
				dialog("Killstreak Rewards", string.format(T("%s unlocks available!"), remaining), {{"OK"}}, {bodyColor = unlockGreen})
			end)
		end
		local function saveRewards()
			saveKillstreakSelection(selected)
			table.Empty(rewards)
			for _,reward in ipairs(killstreakRewards) do
				if selected[reward.id] then rewards[#rewards+1]=reward end
			end
		end
		local function excluded(reward)
			if selected[reward.id] then return false end
			for _, other in ipairs(killstreakRewards) do
				if selected[other.id] and other.kills == reward.kills then return true end
			end
			return false
		end
		local function clearRewards()
			selected = {}
			saveRewards()
			PlayMenuSound("select")
		end
		-- Drop rewards selected before they were locked.
		for id in pairs(selected) do if not unlocked[id] then selected[id] = nil end end
		saveRewards()
		contentPanel = vgui.Create("DPanel", frame)
		contentPanel:SetPos(0, 0)
		contentPanel:SetSize(screenW, screenH)
		contentPanel:SetZPos(50)
		local f1Down = input.IsKeyDown(KEY_F1)
		contentPanel.Think = function()
			local down = input.IsKeyDown(KEY_F1)
			if down and not f1Down then clearRewards() end
			f1Down = down
		end
		contentPanel.Paint = function(self, width, height)
			local c = GW4X.Callsign
			draw.SimpleText(upper(T("title.killstreak rewards")), c.Font(42*scale,"clean"), width * .073, height * .136,
				Color(247, 248, 242), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			SCENE.DrawSubmenuBackground(0, height * .17, width, height * .705, 86)
			surface.SetDrawColor(51, 51, 51, 255)
			surface.DrawRect(width * 0.55, height * 0.17, width * 0.375, height * 0.705)
			local reward = hoveredReward
			local icon = GW4X.Callsign.KillstreakIcon(reward.id)
			draw.SimpleText(T(reward.name), c.FitFont(T(reward.name),46*scale,width*.265,"clean"), width * 0.565, height * 0.2,
				Color(239, 195, 77), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(tostring(reward.kills) .. " " .. T("Killstreak"), c.Font(screenH * 0.0345), width * 0.565, height * 0.235,
				Color(220, 222, 216), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			if icon and not icon:IsError() then
				SCENE.DrawImage(icon, width * .837, height * .184, width * .075, height * .141)
			end
			draw.DrawText(wrapText(T(reward.description), c.Font(screenH * 0.0345), width * 0.264), c.Font(screenH * 0.0345),
				width * 0.565, height * 0.285, Color(240, 241, 236), TEXT_ALIGN_LEFT)
			for index = 1, 3 do
				local x, y, tileW, tileH = width * (0.597 + (index - 1) * 0.099), height * 0.52, width * 0.087, height * 0.155
				drawRewardTile(rewards[index],x,y,tileW,tileH)
			end
			draw.SimpleText(#rewards .. "/3 " .. upper(T("Selected")), c.Font(52*scale,"clean"), width * 0.738, height * 0.707,
				#rewards >= 3 and Color(228,229,225) or Color(222,72,64), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			unlocked, remaining = unlockState()
			local headerText = remaining > 0 and string.format(T("%s Unlocks Available!"), remaining)
				or string.format(T("%s/%s Unlocked"), table.Count(unlocked), #killstreakRewards)
			draw.SimpleText(headerText, c.Font(30*scale,"clean"), width * .897, height * .151,
				remaining > 0 and unlockGreen or Color(200, 202, 199), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			SCENE.DrawImage(getClassPreviewIcon("gw4x/pausemenu/callingcards/original/mw2_ks_check_unlocked.png"),
				width * .9, height * .151 - 20*scale, 40*scale, 40*scale)
		end
		local clear = vgui.Create("DButton", contentPanel)
		clear:SetPos(screenW * 0.13, screenH * 0.17)
		clear:SetSize(screenW * 0.2, screenH * 0.045)
		clear:SetText("")
		clear:SetCursor("blank")
		clear.Paint = function(self, w, h)
			draw.SimpleText("F1", GW4X.Callsign.Font(screenH * 0.03), 0, h * 0.5, Color(235, 228, 46), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText("- " .. T("Clear Killstreaks"), GW4X.Callsign.Font(screenH * 0.03), w * 0.1, h * 0.5,
				Color(236, 238, 230), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		clear.DoClick = clearRewards
		for index, reward in ipairs(killstreakRewards) do
			local row = vgui.Create("DButton", contentPanel)
			row:SetPos(screenW * 0.076, screenH * (.226 + (index - 1) * .04165))
			row:SetSize(screenW * 0.258, screenH * 0.039)
			row:SetText("")
			row:SetCursor("blank")
			local function blocked()
				return not unlocked[reward.id] or not selected[reward.id] and (#rewards >= 3 or excluded(reward))
			end
			row.OnCursorEntered = function()
				hoveredReward = reward
				if not blocked() then PlayMenuSound("hover") end
			end
			row.Paint = function(self, width, height)
				local checked=selected[reward.id]
				local dim=blocked()
				local locked=not unlocked[reward.id]
				if self:IsHovered() and (not dim or locked and remaining > 0) then SCENE.DrawSelection("killstreak",0,0,width,height,false) end
				local function checkbox(name)
					local material = getClassPreviewIcon("gw4x/pausemenu/callingcards/original/" .. name .. ".png")
					if material then surface.SetMaterial(material) surface.SetDrawColor(255, 255, 255) surface.DrawTexturedRect(0, 0, height, height) end
				end
				checkbox(locked and "mw2_ks_check_locked" or "mw2_ks_check_bg")
				if locked then
				elseif checked then checkbox("mw2_ks_check_fg")
				elseif #rewards<3 and dim then checkbox("mw2_ks_check_x") end
				local color = dim and Color(172, 174, 168, 160) or Color(240, 242, 234)
				draw.SimpleText(tostring(reward.kills) .. " " .. T("Kills"), GW4X.Callsign.Font(screenH * 0.0345), height * 1.23, height * 0.5,
					color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				draw.SimpleText(T(reward.name), GW4X.Callsign.Font(screenH * 0.0345), width * 0.85, height * 0.5,
					color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			end
			row.DoClick = function()
				if not unlocked[reward.id] then
					if remaining > 0 then unlockReward(reward) end
					return
				end
				if blocked() then return end
				selected[reward.id] = not selected[reward.id] or nil
				saveRewards()
				PlayMenuSound("select")
			end
		end
	end

	showGameSetup = function()
		showPrivateMatch()
		classPageOpen = false
		customClassesPageOpen = false
		setOpaqueMenuBackground(true)
		screenTitle = "PRIVATE MATCH"
		setDetail("", {})
		MENU.Back = function()
			closeSubmenuOverlay()
			showPrivateMatch()
		end
		local setupRows=createSubmenuOverlay("GAME SETUP",privateMatchButtons.setup,4)
		frame.GW4XGameSetup = true
		AddMenuButton(setupRows, "CHANGE MAP", 0, function()
			closeSubmenuOverlay()
			showMapPicker()
		end, leftRailWidth, isRoundAdmin)
		AddMenuButton(setupRows, "CHANGE GAME MODE", 45*scale, function()
			closeSubmenuOverlay()
			showModePicker()
		end, leftRailWidth, isRoundAdmin)
		AddMenuButton(setupRows, "GAME RULES", 90*scale, function()
			closeSubmenuOverlay()
			showGameRules()
		end, leftRailWidth)
		local password=AddMenuButton(setupRows, "Change Password", 135*scale, function()
			closeSubmenuOverlay()
			showPasswordPage()
		end, leftRailWidth, isRoundAdmin)
		password.GW4XPreserveCase=true
	end

	local function closeEndGameConfirm()
		local prior=confirmationReturnBack
		if IsValid(confirmationPanel) then confirmationPanel:Remove() end
		confirmationPanel = nil
		if IsOpen() then MENU.Back = prior or showMainPage end
		confirmationReturnBack = nil
	end

	local function confirmEndGame()
		if not canEndRound() then
			closeEndGameConfirm()
			return
		end
		net.Start("CoDHUD_EndRound")
		net.SendToServer()
		CloseMenu()
	end

	local function showEndGameConfirm()
  if not canEndRound() or IsValid(confirmationPanel)then return end
  confirmationReturnBack=MENU.Back
  confirmationPanel=SCENE.Dialog(frame,"End Game?","",{{"Yes",confirmEndGame},{"No",closeEndGameConfirm}},
   {onclose=function()confirmationPanel=nil;MENU.Back=confirmationReturnBack or showMainPage;confirmationReturnBack=nil end})
  MENU.Back=closeEndGameConfirm
 end

	local function showMutePlayers()
		local previousBack = MENU.Back
		local panel = vgui.Create("DPanel", frame)
		contentPanel = panel
		panel:SetSize(screenW, screenH)
		panel:SetZPos(30000)
		panel:SetCursor("blank")
		local width, height = math.min(700 * scale, screenW * .9), 570 * scale
		local x, y = (screenW - width) / 2, (screenH - height) / 2
		local players, nextRefresh = {}, 0
		local list = vgui.Create("DScrollPanel", panel)
		list:SetPos(x + 15 * scale, y + 73 * scale)
		list:SetSize(width - 30 * scale, height - 138 * scale)

		local function close()
			panel:Remove()
			contentPanel = nil
			MENU.Back = previousBack
		end
		MENU.Back = close
		panel.Paint = function()
			surface.SetDrawColor(0, 0, 0, 145)
			surface.DrawRect(0, 0, screenW, screenH)
			SCENE.DrawSummaryBackground(x, y, width, height, 60 * scale, 50 * scale)
			draw.SimpleText(upper(T("Mute Players")), GW4X.Callsign.Font(42 * scale, "clean"),
				screenW / 2, y + 30 * scale, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			if #players == 0 then
				draw.SimpleText(T("No other players in the match."), "GW4XPauseSmall",
					screenW / 2, y + 100 * scale, explanationColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
		end
		local back = vgui.Create("DButton", panel)
		back:SetPos(x + 12 * scale, y + height - 50 * scale)
		back:SetSize(240 * scale, 50 * scale)
		back:SetText("")
		back:SetCursor("blank")
		back.Paint = function(_, _, h)
			local label = upper(T("Back"))
			surface.SetFont("GW4XPauseSubTitle")
			local labelWidth = surface.GetTextSize(label)
			draw.SimpleText(label, "GW4XPauseSubTitle", 0, h / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText("-", "GW4XPauseSubTitle", labelWidth + 8 * scale, h / 2, color_black, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText("ESC", "GW4XPauseSubTitle", labelWidth + 24 * scale, h / 2, Color(255, 240, 50), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		back.DoClick = close

		panel.Think = function()
			local now = RealTime()
			if now < nextRefresh then return end
			nextRefresh = now + .25
			local current, localPlayer = {}, LocalPlayer()
			for _, ply in ipairs(player.GetHumans()) do
				if ply ~= localPlayer then current[#current + 1] = ply end
			end
			if #current == #players then
				local unchanged = true
				for index, ply in ipairs(current) do
					if ply ~= players[index] then unchanged = false break end
				end
				if unchanged then return end
			end
			players = current
			local scroll = list:GetVBar():GetScroll()
			list:Clear()
			for _, ply in ipairs(players) do
				local row = list:Add("DButton")
				row:Dock(TOP)
				row:SetTall(43 * scale)
				row:SetCursor("blank")
				row:SetText("")
				row.OnCursorEntered = function() PlayMenuSound("hover") end
				row.Paint = function(self, w, h)
					if not IsValid(ply) then return end
					if self:IsHovered() then SCENE.DrawSelection("rules", 0, 3 * scale, w, h - 6 * scale) end
					local muted = SCENE.IsPlayerMuted(ply)
					local name, action = ply:Nick(), T(muted and "Unmute" or "Mute")
					local font = "GW4XPauseSmall"
					surface.SetFont(font)
					local nameWidth = w - surface.GetTextSize(action) - 30 * scale
					draw.SimpleText(name, GW4X.Callsign.FitFont(name, 28 * scale, nameWidth),
						8 * scale, h / 2, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
					draw.SimpleText(action, font, w - 12 * scale, h / 2,
						muted and Color(244, 201, 82) or explanationColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
				end
				row.DoClick = function()
					if not IsValid(ply) then return end
					SCENE.SetPlayerMuted(ply, not SCENE.IsPlayerMuted(ply))
					PlayMenuSound("select")
				end
			end
			list:InvalidateLayout(true)
			list:GetVBar():SetScroll(scroll)
		end
	end

	showMainPage = function()
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen = false
		customClassesPageOpen = false
		setOpaqueMenuBackground(false)
		screenTitle = "OPTIONS"
			showFaction = true
		setDetail("", {})
		MENU.Back = CloseMenu
		pauseMapPanel = GW4X.PauseMap.Create(frame, true)

        local spectator = IsValid(LocalPlayer()) and LocalPlayer():Team() == TEAM_SPECTATOR
		local y = 0
		AddMenuButton(menu, "Choose Class", y, function()
			showClassPage(true)
		end, leftRailWidth, not spectator)
		y = y + 45*scale
		AddMenuButton(menu, "Change Team", y, function()
            local codhud = CoDHUD
            local factions = codhud.Factions
            local factionChoices = factions.SelectionChoices
            local current = IsValid(LocalPlayer()) and LocalPlayer():GetNW2String("CoDHUD_Faction", "rangers") or "rangers"
            if current == "" then current = "rangers" end
			local mode = codhud and codhud.RestrictFactions
			if mode == nil then
				local restriction = GetConVar("codhud_restrictfactions")
				mode = restriction and restriction:GetInt() or 1
			end

			local function isFactionAllowed(id)
                if id == current then return false end
                if id == "spectator" then return CoDHUD_RoundActiveCL and GW4X.Rules.Value("spectating") ~= 2 end
                if CoDHUD_RoundActiveCL then
                    if not factions.IsSelectedFaction(id, GetGlobalInt("GW4X_ActiveFactionSelection", 0)) then return false end
                    if not table.HasValue(factions.ActivePool or {}, id) then return false end
                    if spectator then return true end
                    if GW4X.Rules.CountdownLocked() then return false end
                elseif spectator then return true end
                if mode == 0 then return false end
                if mode == 2 then return table.HasValue(factions.ActivePool or {}, id) end
                return true
			end

			local function requestFaction(id)
				if not isFactionAllowed(id) then return end
                if id ~= "spectator" and not (factions.mw2 and factions.mw2[id]) then
					chat.AddText(Color(235, 218, 44), "GW4X: ", Color(240, 240, 235), T("Faction system is unavailable."))
					return
				end

				net.Start("CoDHUD_RequestFactionChange")
				net.WriteString(id)
				net.SendToServer()
				CloseMenu()
			end

			clearMenuItems()
			clearContent()
			screenTitle = "CHOOSE TEAM"
			setDetail("", {})
			MENU.Back = showMainPage
			pauseMapPanel = GW4X.PauseMap.Create(frame, false, true)

			local y = 0
			local labels={arab="OpFor",taskforce141="TF 141",rangers="Army Rangers",
			 ussr="Spetsnaz",seals="Navy SEALs",militia="Militia"}
			local function teamButton(label,pos,callback,allowed)
				local button=AddMenuButton(menu,label,pos,callback,leftRailWidth,allowed)
				button.GW4XPreserveCase=true
			end
			teamButton("Spectator",y,function() requestFaction("spectator") end,
			 not spectator and isFactionAllowed("spectator"))
			y=y+45*scale
			for _, choice in ipairs(factionChoices) do
				local allowed = isFactionAllowed(choice.id)
				if CoDHUD_RoundActiveCL and not table.HasValue(factions.ActivePool or {},choice.id) then continue end
				teamButton(labels[choice.id] or choice.label,y,function() requestFaction(choice.id) end,allowed)
				y=y+45*scale
			end
			addDivider(y + 3)
			y = y + 12

			local randomAllowed = false
			for _, choice in ipairs(factionChoices) do
				if isFactionAllowed(choice.id) then
					randomAllowed = true
					break
				end
			end
			teamButton("Auto-Assign", y, function()
				local available = {}
				for _, choice in ipairs(factionChoices) do
					if isFactionAllowed(choice.id) then
						available[#available + 1] = choice.id
					end
				end
				if #available > 0 then
					requestFaction(available[math.random(#available)])
				end
			end, randomAllowed)
			addDivider(y+45*scale)
			teamButton("End Game",y+45*scale,showEndGameConfirm,canEndRound)
		end, leftRailWidth)
		y = y + 45*scale
		addDivider(y)

		AddMenuButton(menu, "Options", y, function()
			showAddonOptions()
		end, leftRailWidth)
		y = y + 45*scale
  AddMenuButton(menu,"Mute Players",y,showMutePlayers,leftRailWidth)
  y=y+45*scale
  AddMenuButton(menu,"End Game",y,showEndGameConfirm,leftRailWidth,canEndRound)
  y=y+45*scale;addDivider(y)
  AddMenuButton(menu,"Game Setup",y,showPrivateMatch,leftRailWidth)
	end

	local function showDeploymentTeam(factions)
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen, customClassesPageOpen = false, false
		setOpaqueMenuBackground(false)
		screenTitle = "CHOOSE TEAM"
		showFaction = false
		MENU.DeploymentVisible = true
		setDetail("", {})
		MENU.Back = CloseMenu
		pauseMapPanel = GW4X.PauseMap.Create(frame, false, true)
		local labels = {arab="OpFor",taskforce141="TF 141",rangers="Army Rangers",ussr="Spetsnaz",seals="Navy SEALs",militia="Militia"}
        if GW4X.Rules.Value("spectating") ~= 2 then
            AddMenuButton(menu, "Spectator", 0, function() GW4X.Deployment.ChooseTeam("spectator") end, leftRailWidth)
        end
		local y = 45*scale
		for _, id in ipairs(factions or {}) do
			AddMenuButton(menu, labels[id] or id, y, function() GW4X.Deployment.ChooseTeam(id) end, leftRailWidth)
			y = y + 45*scale
		end
		addDivider(y+2)
		AddMenuButton(menu, "Auto-Assign", y, function() GW4X.Deployment.ChooseTeam("auto") end, leftRailWidth)
		y = y+45*scale

		if isRoundAdmin() then
			addDivider(y)
			AddMenuButton(menu,"End Game",y,showEndGameConfirm,leftRailWidth,canEndRound)
		end
	end
	MENU.ShowDeployment = function(phase, factions)
		if phase == 1 then showDeploymentTeam(factions) elseif phase == 2 then showClassPage(true) end
	end

	showClassPage = function(requestState)
		closeSubmenuOverlay()
		clearMenuItems()
		clearContent()
		clearShowcase()
		classPageOpen = true
		customClassesPageOpen = false
		setOpaqueMenuBackground(false)
		MENU.DeploymentVisible = deploymentPending()
		screenTitle = "CHOOSE CLASS"
		showFaction = true
		MENU.Back = deploymentPending() and function() GW4X.Deployment.BackToTeam() end or showMainPage

		local loadoutMenu = GW4X.LoadoutMenu
		local loadouts = GW4X.Loadouts
		local classOrder = istable(loadouts) and loadouts.ClassOrder or {}
		local activeClass = loadoutMenu and isfunction(loadoutMenu.GetActiveClass)
			and loadoutMenu.GetActiveClass() or "grenadier"
		local function previewClass(classID)
			showClassPreview(classID)
		end
		previewClass(activeClass)

		local y = 0
		for index, classID in ipairs(classOrder) do
			-- Without Modern Wokefare Classic only the custom classes are listed.
			if loadouts.UsableClass and not loadouts.UsableClass(classID) then continue end
			local selectedClassID = classID
			local className = loadoutMenu and isfunction(loadoutMenu.GetClassName)
				and loadoutMenu.GetClassName(selectedClassID)
				or (loadouts.Classes[selectedClassID] and loadouts.Classes[selectedClassID].name or selectedClassID)
            local disabled = loadoutMenu and loadoutMenu.IsClassDisabled and loadoutMenu.IsClassDisabled(selectedClassID)
            if disabled then className = className .. "  [" .. T("Disabled") .. "]" end
			local row = AddMenuButton(menu, className, y, function()
				if loadoutMenu and isfunction(loadoutMenu.SelectClass) then
					local selected = loadoutMenu.SelectClass(selectedClassID)
					if selected then
						if deploymentPending() then return end
						CloseMenu()
						return
					end
				end
				showClassPage(false)
			end, leftRailWidth, not disabled, function()
				previewClass(selectedClassID)
			end, function()
				previewClass(activeClass)
			end)
			row.GW4XPreserveCase = true
			y = y + 45*scale
			if classID == "riot_control" then
				addDivider(y + 2)
				y = y
			end
		end


		if requestState and loadoutMenu and isfunction(loadoutMenu.RequestState) then
			loadoutMenu.RequestState()
		end
	end

	showCustomClassesPage = function(requestState, returnPage, returnRoute)
		if isfunction(returnPage) then
			customClassesReturnPage = returnPage
		elseif not customClassesPageOpen then
			customClassesReturnPage = showPrivateMatch
		end
		if returnRoute then customClassesReturnRoute = returnRoute end
		closeSubmenuOverlay()
		if customClassesReturnRoute=="choose_class" then clearContent()
		elseif not frame.GW4XPrivateMatch then showPrivateMatch() end
		classPageOpen = false
		customClassesPageOpen = true
		setOpaqueMenuBackground(true, customClassesReturnRoute ~= "choose_class")
		setDetail("", {})
		MENU.Back = function()
			closeSubmenuOverlay()
			if isfunction(customClassesReturnPage) then customClassesReturnPage() else showPrivateMatch() end
		end

		local loadoutMenu = GW4X.LoadoutMenu
		local customClasses = { "custom_1", "custom_2", "custom_3", "custom_4", "custom_5" }
		local activeClass = loadoutMenu and isfunction(loadoutMenu.GetActiveClass)
			and loadoutMenu.GetActiveClass() or "custom_1"
		local previewClassID = isstring(activeClass) and string.match(activeClass, "^custom_%d+$")
			and activeClass or "custom_1"
		local function classNameFor(classID)
			if loadoutMenu and isfunction(loadoutMenu.GetClassName) then
				return loadoutMenu.GetClassName(classID)
			end
			return "Custom Class " .. string.sub(classID, -1)
		end

		local classRows
		if customClassesReturnRoute == "choose_class" then
			clearMenuItems()
			clearShowcase()
			screenTitle = "CUSTOM CLASSES"
			menu:SetMouseInputEnabled(true)
			classRows = menu
		else
			classRows=createSubmenuOverlay("CUSTOM CLASSES",privateMatchButtons.classes,#customClasses)
		end
		showClassPreview(previewClassID)
		if IsValid(classPreviewPanel) and customClassesReturnRoute ~= "choose_class" then
			classPreviewPanel:SetZPos(1000)
			-- MW2 slides the class panel in from the right when Custom Classes opens.
			local targetX,opened=classPreviewPanel:GetX(),SysTime()
			classPreviewPanel:SetX(screenW)
			classPreviewPanel.Think=function(self)
				local t=math.min(1,(SysTime()-opened)/.2)
				self:SetX(targetX+math.floor((1-t)^3*(screenW-targetX)))
				if t>=1 then self.Think=nil end
			end
		end
		local y = 0
		for _, classID in ipairs(customClasses) do
			local selectedClassID = classID
			local row=AddMenuButton(classRows, classNameFor(selectedClassID), y, function()
				if not loadoutMenu or not isfunction(loadoutMenu.Open) then
					setDetail("Create a Class", { "Create your own custom classes." })
					return
				end
				loadoutMenu.Open(selectedClassID, customClassesReturnRoute)
			end, leftRailWidth, nil, function()
				showClassPreview(selectedClassID)
			end, function()
				showClassPreview(previewClassID)
			end)
			row.GW4XPreserveCase=true
			y=y+45*scale
		end
		if requestState ~= false and loadoutMenu and isfunction(loadoutMenu.RequestState) then
			loadoutMenu.RequestState()
		end
	end

	showMainPage()

	MENU.ShowMatchSummary = function()
		if not IsValid(frame) then return end
		if IsValid(summaryPanel) then summaryPanel:Remove() end
		if MENU.PostMatchID then showPrivateMatch() else showGameSetup() end
		summaryOpen()
	end

	MENU.DetachForLoadout = function()
		if not IsValid(frame) then return false end
		CloseMenu(true)
		return true
	end

	MENU.OpenCustomClasses = function(route)
		if not IsValid(frame) then return end
		if route == "choose_class" then
			showClassPage(false)
			showCustomClassesPage(false, function() showClassPage(false) end, "choose_class")
		else
			showPrivateMatch()
			showCustomClassesPage(false, showPrivateMatch, "private_match")
		end
	end

	MENU.ResumeFromLoadout = function(route)
		if IsValid(frame) then CloseMenu(true) end
		OpenMenu()
		if isfunction(MENU.OpenCustomClasses) then MENU.OpenCustomClasses(route) end
	end

	MENU.RefreshClassPage = function()
		if not IsValid(frame) then return end
		if classPageOpen then
			showClassPage(false)
		elseif customClassesPageOpen then
			showCustomClassesPage(false)
		end
	end
end

local function ToggleMenu()
	if setupOpen() then return end
	if deploymentPending() and not IsOpen() then GW4X.Deployment.Open() return end
	local loadoutMenu = GW4X.LoadoutMenu
	if loadoutMenu and isfunction(loadoutMenu.IsOpen) and loadoutMenu.IsOpen() then
		if isfunction(loadoutMenu.Back) then
			loadoutMenu.Back()
		elseif isfunction(loadoutMenu.Close) then
			loadoutMenu.Close()
		end
		return
	end

	if IsOpen() then
		if MENU.Back then MENU.Back() else CloseMenu() end
	else
		OpenMenu()
	end
end

concommand.Add("gw4x_pausemenu", ToggleMenu)

local defaultKeyDown = false
hook.Add("Think", "GW4X.CODPauseMenu.DefaultKey", function()
    local down = input.IsKeyDown(KEY_P)
    local pressed = down and not defaultKeyDown
    defaultKeyDown = down
    if not pressed or gui.IsGameUIVisible() or input.IsKeyTrapping() or input.LookupBinding("gw4x_pausemenu", true) then return end
    local focused = vgui.GetKeyboardFocus()
    if chat.IsOpen and chat.IsOpen() then return end
    if IsValid(focused) and ((focused.IsEditable and focused:IsEditable())
        or (focused.GetClassName and focused:GetClassName() == "TextEntry")) then return end
    ToggleMenu()
end)

hook.Add("OnPauseMenuShow", "GW4X.CODPauseMenu.BackOnEscape", function()
	if GW4X.Killstreaks and GW4X.Killstreaks.CloseAirSupportTarget and GW4X.Killstreaks.CloseAirSupportTarget() then return false end
	if setupOpen() then GW4X.SetupMenu.Back() return false end
	if not IsOverlayOpen() then return end
	if input.IsKeyTrapping() then return false end
	ToggleMenu()
	return false
end)

MENU.ShowClassChangeToast = function()
 if GW4X.Notices then GW4X.Notices.Show("Your class will change the next time you spawn.") end
end

hook.Add("HUDShouldDraw", "GW4X.CODPauseMenu.HideEngineHUD", function()
 if IsOverlayOpen() then return false end
end)

hook.Add("CreateMove", "GW4X.CODPauseMenu.BlockMovement", function(cmd)
	if not IsOverlayOpen() then return end

	-- Clear analog movement and movement buttons while the menu is visible.
	cmd:ClearMovement()
	for _, movementKey in pairs({
		IN_ATTACK,
		IN_ATTACK2,
		IN_USE,
		IN_RELOAD,
		IN_FORWARD,
		IN_BACK,
		IN_MOVELEFT,
		IN_MOVERIGHT,
		IN_MOVEUP,
		IN_MOVEDOWN,
		IN_JUMP,
		IN_DUCK,
		IN_SPEED,
		IN_WALK
	}) do
		if isnumber(movementKey) then
			cmd:RemoveKey(movementKey)
		end
	end
end)

MENU.OpenDeployment = function(phase, factions)
	local editor = GW4X.LoadoutMenu
	if editor and editor.IsOpen and editor.IsOpen() and editor.CloseForDeployment then editor.CloseForDeployment() end
	if not IsOpen() then OpenMenu() end
	if MENU.ShowDeployment then MENU.ShowDeployment(phase, factions) end
end
MENU.IsDeploymentOpen = function() return IsOpen() and MENU.DeploymentVisible == true end
MENU.OpenMatchSummary = function(rows, bonus, postMatchID, xpFrom, xpTo, challengeXP)
	MENU.LastMatchRows = rows
	MENU.LastMatchBonus = bonus
	MENU.LastMatchXPFrom, MENU.LastMatchXPTo = xpFrom, xpTo
	MENU.LastMatchChallengeXP = challengeXP
	MENU.PostMatchID = postMatchID
	local editor = GW4X.LoadoutMenu
	if editor and editor.IsOpen and editor.IsOpen() and editor.CloseForDeployment then editor.CloseForDeployment() end
	if not IsOpen() then OpenMenu() end
	if MENU.ShowMatchSummary then MENU.ShowMatchSummary() end
end
MENU.Open = OpenMenu
MENU.Close = CloseMenu
MENU.IsOpen = IsOverlayOpen

for _,event in ipairs({"player_connect_client","player_disconnect"}) do
	hook.Remove(event,"GW4X.PauseMenu.RosterSound")
end
