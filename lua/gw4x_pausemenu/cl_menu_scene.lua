-- Shared presentation for menus which replace the in-world view.
if SERVER then return end

GW4X = GW4X or {}
if GW4X.MenuScene and GW4X.MenuScene.Shutdown then GW4X.MenuScene.Shutdown() end
local SCENE = GW4X.MenuScene or {}
GW4X.MenuScene = SCENE

local dividerMaterial = Material("gw4x/pausemenu/hud_weaponbar_line.png", "smooth noclamp")
function SCENE.DrawDivider(x, y, width)
    surface.SetMaterial(dividerMaterial)
    surface.SetDrawColor(255, 255, 255, 255)
    -- The visible strip occupies rows 63 through 65 of the 84-pixel source.
    surface.DrawTexturedRectUV(x, y, width, 3, 0, 63 / 84, 1, 66 / 84)
end

local MUSIC_PATH = "sound/codhud/menu/mw2/hz_t_oilrig_themestealth_v1.mp3"
local owners, streams, pendingSounds = {}, {}, {}
local active = false
local musicChannel, originalPlaySound, surfaceBridge
local musicRequest, soundRequest = 0, 0
local musicPending, lastMusicVolume, musicPath = false, nil, nil
local nextWorldMute = 0
local nextMusicRetry = 0
local mutedPlayers = {}

function SCENE.IsPlayerMuted(ply)
	local state = mutedPlayers[ply]
	if state then return state.wasMuted end
	return ply:IsMuted()
end

function SCENE.SetPlayerMuted(ply, muted)
	local state = mutedPlayers[ply]
	if state then state.wasMuted = muted else ply:SetMuted(muted) end
end

local function interfaceSound(path)
	path = string.lower(path or "")
	return string.StartWith(path, "gw4x/pausemenu/")
		or string.StartWith(path, "gw4x_loadout/")
		or string.StartWith(path, "codhud/menu/")
		or string.StartWith(path, "garrysmod/ui_")
		or string.StartWith(path, "ui/")
		or string.StartWith(path, "buttons/")
end

local function muteVoice()
	for _, ply in ipairs(player.GetAll()) do
		if not mutedPlayers[ply] then
			-- Preserve players the user had already muted before entering the menu.
			mutedPlayers[ply] = { wasMuted = ply:IsMuted() }
			ply:SetMuted(true)
		end
	end
end

-- soundfade is a temporary engine mix, not an archived volume-setting change.
-- Renew a short hold so an interrupted addon can never leave the game muted.
-- Engine syntax: soundfade <percent> <hold> [<out> <in>].
local function muteWorld()
	RunConsoleCommand("soundfade", "100", "3", "0", "0")
	nextWorldMute = RealTime() + 1
end

local function musicVolume()
	local enabled = GetConVar("codhud_menu_music")
	if enabled and not enabled:GetBool() then return 0 end
	local disabled = GetConVar("codhud_quickdisable_audio")
	if disabled and disabled:GetBool() then return 0 end
	local volume = GetConVar("snd_musicvolume")
	return volume and math.Clamp(volume:GetFloat(), 0, 1) or 1
end

local function stopMusic()
	musicRequest = musicRequest + 1
	musicPending = false
	if IsValid(musicChannel) then musicChannel:Stop() end
	musicChannel, lastMusicVolume = nil, nil
end

-- Returns the track to play: the setup menu's own music wins over the pause menu's.
local function hasMusicOwner()
	local setup = owners.setupmenu
	if setup and setup.music and IsValid(setup.panel) then return setup.music end
	for _, owner in pairs(owners) do
		if owner.music and IsValid(owner.panel) then return owner.music end
	end
	return false
end

local function startMusic(path)
	if musicPending or IsValid(musicChannel) then return end
	musicRequest = musicRequest + 1
	local request = musicRequest
	musicPending, musicPath = true, path
	sound.PlayFile(path, "noplay noblock", function(channel)
		if request == musicRequest then musicPending = false end
		if request ~= musicRequest or not active or not hasMusicOwner() then
			if IsValid(channel) then channel:Stop() end
			return
		end
		if not IsValid(channel) then nextMusicRetry = RealTime() + 5 return end
		musicChannel = channel
		lastMusicVolume = musicVolume()
		channel:EnableLooping(true)
		channel:SetVolume(lastMusicVolume)
		channel:Play()
	end)
end

local function soundPath(path)
	if not isstring(path) or path == "" then return end
	path = string.gsub(path, "^[%*%#%@%>%<%^%?%!%)]*", "")
	path = string.gsub(path, "^sound/", "")
	return path
end

-- BASS UI streams are independent of the temporary Source soundfade mix below.
-- Only explicitly requested interface audio is passed here; world sounds stay on
-- the engine mixer, including already-playing ambient loops.
function SCENE.PlayHUDSound(path, channel, volume, pitch, explicitInterface)
	if not active then return false end
	path = soundPath(path)
	if not path then return false end
	-- Gameplay breathing, hitmarkers and voices must stay in the muted world mix.
	if not explicitInterface and not interfaceSound(path) then return true end
	local enabled = GetConVar("codhud_menu_sounds")
	local disabled = GetConVar("codhud_quickdisable_audio")
	if (enabled and not enabled:GetBool()) or (disabled and disabled:GetBool()) then return true end
	soundRequest = soundRequest + 1
	local request = soundRequest
	local slot = channel and channel ~= CHAN_AUTO and ("channel:" .. tostring(channel)) or ("sound:" .. request)
	if streams[slot] and IsValid(streams[slot].channel) then streams[slot].channel:Stop() end
	streams[slot] = nil
	pendingSounds[slot] = { request = request, path = path }
	local gain = math.Clamp(tonumber(volume) or 1, 0, 1)
	local sfxVolume = GetConVar("volume_sfx")
	if sfxVolume then gain = gain * math.Clamp(sfxVolume:GetFloat(), 0, 1) end
	local sample = GW4X.Audio and GW4X.Audio.InterfaceSound(path) or path
	sound.PlayFile("sound/" .. sample, "noplay", function(audio)
		local pending = pendingSounds[slot]
		if not active or not pending or pending.request ~= request then
			if IsValid(audio) then audio:Stop() end
			return
		end
		pendingSounds[slot] = nil
		if not IsValid(audio) then return end
		local soundsEnabled = GetConVar("codhud_menu_sounds")
		local audioDisabled = GetConVar("codhud_quickdisable_audio")
		if (soundsEnabled and not soundsEnabled:GetBool()) or (audioDisabled and audioDisabled:GetBool()) then
			audio:Stop()
			return
		end
		streams[slot] = { channel = audio, path = path }
		audio:SetVolume(gain)
		if pitch and pitch ~= 100 then audio:SetPlaybackRate(math.Clamp(pitch / 100, 0.01, 4)) end
		audio:Play()
	end)
	return true
end

function SCENE.StopHUDSound(path)
	path = soundPath(path)
	if not path then return end
	for slot, pending in pairs(pendingSounds) do
		if pending.path == path then pendingSounds[slot] = nil end
	end
	for slot, stream in pairs(streams) do
		if stream.path == path then
			if IsValid(stream.channel) then stream.channel:Stop() end
			streams[slot] = nil
		end
	end
end

local function deactivate()
	if not active then return end
	active = false
	stopMusic()
	for _, stream in pairs(streams) do if IsValid(stream.channel) then stream.channel:Stop() end end
	streams, pendingSounds = {}, {}
	for ply, state in pairs(mutedPlayers) do
		if IsValid(ply) then ply:SetMuted(state.wasMuted) end
	end
	mutedPlayers = {}
	if surface.PlaySound == surfaceBridge then surface.PlaySound = originalPlaySound end
	RunConsoleCommand("soundfade", "0", "0", "0", "0")
	nextWorldMute = 0
	hook.Run("GW4XMenuSceneChanged", false)
end

local function activate()
	if active then return end
	active = true
	muteWorld()
	muteVoice()
	hook.Run("GW4XMenuSceneChanged", true)
	originalPlaySound = surface.PlaySound
	-- Capture a fixed fallback for this bridge: another addon may wrap it before
	-- the next menu opens, and reusing a mutable fallback would create recursion.
	local fallback = originalPlaySound
	surfaceBridge = function(path)
		if active and SCENE.PlayHUDSound(path) then return end
		return fallback(path)
	end
	surface.PlaySound = surfaceBridge
end

function SCENE.SetOwner(key, panel, enabled, music)
	if not enabled then SCENE.Release(key) return end
	if not IsValid(panel) then return end
	owners[key] = { panel = panel, music = music ~= false and (isstring(music) and music or MUSIC_PATH) }
	activate()
end

function SCENE.Release(key)
	owners[key] = nil
	-- Think settles synchronous pause/editor transfers without restarting music or
	-- briefly restoring world sound between removing one frame and creating another.
end

function SCENE.IsActive()
	return active
end

function SCENE.DrawBackdrop(width, height)
	surface.SetDrawColor(74, 76, 73, 255)
	surface.DrawRect(0, 0, width, height)
end

-- One atmosphere for Private Match, its popup panels, and Create a Class.
-- PNG alpha is kept intact; panels reveal these moving layers beneath them.
local atmosphere={
 background=Material("gw4x/pausemenu/mw2/menu_background.png","smooth"),
 clouds=Material("gw4x/pausemenu/mw2/menu_cloud_overlay.png","smooth noclamp"),
 fog=Material("gw4x/pausemenu/mw2/bg_blur_fogscroll.png","smooth noclamp"),
 light=Material("gw4x/pausemenu/mw2/big_menu_lightfx.png","smooth"),
 glow=Material("gw4x/pausemenu/mw2/mockup_bgglow.png","smooth"),
 soldiers=Material("gw4x/pausemenu/mw2/menu_mp_image.png","smooth")
}
local shadow=Material("gw4x/pausemenu/mw2/gradient_top.png","smooth")
local lightCenter=Material("gw4x/pausemenu/mw2/gradient_center.png","smooth")
local railFade=Material("gw4x/pausemenu/mw2/gradient_fadein.png","smooth")
local searchingStar=Material("gw4x/pausemenu/reference/searching_for_player.png","smooth")
local searchingColor=Color(196,157,74,190)

hook.Remove("PreRender", "GW4X.Menu.BlueGlow")
function SCENE.DrawMenuGlow(w,h)
 if atmosphere.glow:IsError() then return end
 local size=math.min(w*.58,h)
 local alpha=110+25*math.sin(RealTime()*math.pi*2/5)
 surface.SetMaterial(atmosphere.glow)
 surface.SetDrawColor(255,255,255,alpha)
 surface.DrawTexturedRect(0,h-size,size,size)
end
function SCENE.PlayerRosterCapacity() return math.Clamp(game.MaxPlayers(),1,128) end
function SCENE.DrawSearchingRow(label,font,x,y,starX,scale,slot)
 local now=RealTime()
 local dots=1+(math.floor(now*2)+slot-1)%3
 draw.SimpleText(label..string.rep(".",dots),font,x,y,searchingColor,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
 if searchingStar:IsError() then return end
 local cell=(math.floor(now*24)+(slot-1)*6)%30
 local u,v=cell%8/8,math.floor(cell/8)/4
 local size=30*scale
 surface.SetMaterial(searchingStar)
 surface.SetDrawColor(255,255,255,240)
 surface.DrawTexturedRectUV(starX-size/2,y-size/2,size,size,
  u+.5/512,v+.5/256,u+1/8-.5/512,v+1/4-.5/256)
end
function SCENE.DrawImage(mat,x,y,w,h,alpha,brightness)
 if not mat or mat:IsError() then return end
 local ratio=mat:Width()/math.max(1,mat:Height())
 local iw,ih=math.min(w,h*ratio),math.min(h,w/ratio)
 brightness=brightness or 255
 surface.SetMaterial(mat);surface.SetDrawColor(brightness,brightness,brightness,alpha or 255)
 surface.DrawTexturedRect(x+(w-iw)/2,y+(h-ih)/2,iw,ih)
end
function SCENE.DrawSubmenuHeader(x,y,w,h)
 surface.SetMaterial(railFade)
 surface.SetDrawColor(0,0,0,255)
 surface.DrawTexturedRect(x,y,w,h)
end
function SCENE.DrawRightFade(x,y,w,h,r,g,b,alpha)
 surface.SetMaterial(railFade)
 surface.SetDrawColor(r,g,b,alpha)
 surface.DrawTexturedRectUV(x,y,w,h,1,0,0,1)
end
local showCloudOverlay=CreateClientConVar("gw4x_menu_cloud_overlay","1",true,false)
function SCENE.DrawSubmenuBackground(x,y,w,h,alpha,classPicker)
 if classPicker then surface.SetDrawColor(118,118,118,255)
 else surface.SetDrawColor(180,179,174,alpha or 112) end
 surface.DrawRect(x,y,w,h)
 if not classPicker then
  surface.SetMaterial(lightCenter)
  surface.SetDrawColor(255,255,255,35)
  surface.DrawTexturedRect(x,y,w,h)
 end
 local u=(RealTime()*.016)%1+x/ScrW()*.58
 if showCloudOverlay:GetBool() then
  surface.SetMaterial(atmosphere.clouds)
  surface.SetDrawColor(255,255,255,classPicker and 119 or 58)
  surface.DrawTexturedRectUV(x,y,w,h,u,0,u+w/ScrW()*.58,1)
 end
 if classPicker then
  surface.SetMaterial(atmosphere.fog)
  surface.SetDrawColor(255,255,255,92)
  surface.DrawTexturedRectUV(x,y,w,h,1-u,0,1-u+w/ScrW()*.65,1)
  surface.SetMaterial(atmosphere.light)
  surface.SetDrawColor(255,255,255,225)
  surface.DrawTexturedRectUV(x,y,w,h,.325,0,.97,.70)
 end
 local clipping=DisableClipping(true)
 surface.SetMaterial(shadow)
 surface.SetDrawColor(0,0,0,classPicker and 255 or 150)
 surface.DrawTexturedRect(x,y+h,w,(classPicker and 60 or 52)*ScrH()/1080)
 DisableClipping(clipping)
end
function SCENE.DrawSummaryBackground(x,y,w,h,header,footer)
 surface.SetDrawColor(72,72,72,255)
 surface.DrawRect(x,y,w,h)
 surface.SetDrawColor(108,108,108,255)
 surface.DrawRect(x,y,w,header)
 surface.DrawRect(x,y+h-footer,w,footer)
 if showCloudOverlay:GetBool() and not atmosphere.clouds:IsError() then
  local u=(RealTime()*.016)%1
  surface.SetMaterial(atmosphere.clouds)
  surface.SetDrawColor(255,255,255,95)
  surface.DrawTexturedRectUV(x,y,w,h,u,0,u+.75,1)
 end
 surface.SetMaterial(shadow)
 surface.SetDrawColor(0,0,0,128)
 surface.DrawTexturedRect(x,y+h,w,footer)
end
function SCENE.DrawRailSubmenu(w,y,h,railWidth,headerHeight,fadeWidth)
 fadeWidth=math.min(fadeWidth or w*.25,w-railWidth)
 surface.SetDrawColor(126,126,123,142)
 surface.DrawRect(0,y,railWidth,h)
 SCENE.DrawRightFade(railWidth,y,fadeWidth,h,126,126,123,142)
 if showCloudOverlay:GetBool() then
  surface.SetMaterial(atmosphere.clouds)
  surface.SetDrawColor(255,255,255,38)
  local u=(RealTime()*.042)%1
  surface.DrawTexturedRectUV(0,y,railWidth,h,u,0,u+.42,1)
 end
 -- MW2 lights the open parent row above the submenu body, slightly darker at the left.
 surface.SetDrawColor(255,255,255,22)
 surface.DrawRect(0,y,railWidth,headerHeight)
 surface.SetMaterial(railFade)
 surface.SetDrawColor(255,255,255,20)
 surface.DrawTexturedRect(0,y,railWidth,headerHeight)
end
function SCENE.PaintMenuBackground(w,h,options)
 SCENE.DrawBackdrop(w,h)
 local function layer(mat,alpha,x,y,width,height,u)
  if mat:IsError() then return end
  surface.SetMaterial(mat);surface.SetDrawColor(255,255,255,alpha)
  if u then surface.DrawTexturedRectUV(x,y,width,height,u,0,u+.55,1)
  else surface.DrawTexturedRect(x,y,width,height) end
 end
 local now=RealTime()
 if options then
  layer(atmosphere.soldiers,255,0,0,w,h)
  if options=="options"then
   if showCloudOverlay:GetBool() then layer(atmosphere.clouds,100,0,0,w,h,(now*.018)%1) end
   surface.SetDrawColor(65,65,65,145);surface.DrawRect(0,0,w,h)
  end
  if options~="ingame"then SCENE.DrawMenuGlow(w,h)end
  return
 end
 layer(atmosphere.background,255,0,0,w,h)
 if showCloudOverlay:GetBool() then layer(atmosphere.clouds,134,0,0,w,h,(now*.018)%1) end
 layer(atmosphere.fog,76,0,0,w,h,-(now*.012)%1)
 layer(atmosphere.light,118,0,0,w,h)
 SCENE.DrawMenuGlow(w,h)
end
local selectors={}
function SCENE.DrawSelection(kind,x,y,w,h,selected,railWidth)
 local name
 if kind=="killstreak" then
  name=selected and "mw2_ks_selected_bar" or "mw2_ks_selection_bar"
 elseif kind=="settings" or kind=="rules" then
  name="mw2pc_setting_selection_bar"
 else
  name="mw2_popup_selection_bar_short"
 end
 local reverse=kind=="reverse"
 selectors[name]=selectors[name] or Material("gw4x/pausemenu/selectors/"..name..".png","smooth")
 surface.SetMaterial(selectors[name])
 surface.SetDrawColor(kind=="killstreak" and not selected and color_black
  or selected and kind~="killstreak" and Color(185,154,62,230) or color_white)
 if kind=="killstreak" or name=="mw2pc_setting_selection_bar" then surface.DrawTexturedRect(x,y,w,h);return end
 if reverse then
  -- Submenus and dialogs: the slashed tail (texels 380-420, mirrored) on the left at the texture's own aspect,
  -- then solid body (texels 100-380) to the right edge, so no cut shows.
  local tail=h*40/24
  surface.DrawTexturedRectUV(x,y,tail,h,420/504,3/30,380/504,27/30)
  surface.DrawTexturedRectUV(x+tail,y,w-tail,h,100/504,3/30,380/504,27/30)
  return
 end
 -- Main menu, as in MW2: head block up to 22% of the rail, the texture's cut, then body and slashed tail.
 local start=math.floor((railWidth or w)*.22)
 surface.DrawTexturedRectUV(x,y,start,h,0,3/30,92/504,27/30)
 surface.DrawTexturedRectUV(x+start,y,w-start,h,92/504,3/30,420/504,27/30)
end

function SCENE.Dialog(parent,title,body,choices,options)
 options=options or {}
 local w,h=parent:GetWide(),parent:GetTall();local s=h/1080
 local overlay=vgui.Create("DPanel",parent)
 overlay:SetSize(w,h);overlay:SetZPos(30000);overlay:SetCursor("blank")
 overlay.Paint=function()surface.SetDrawColor(0,0,0,95);surface.DrawRect(0,0,w,h)end
 local box=vgui.Create("DPanel",overlay)
 local function T(t)return GW4X.Text(t)end
 local bw0=(options.width or 676)*s
 local bh=(body~="" and (options.height or 234) or 190)*s
 local text=T(body)
 if options.wrap then
  -- Word-wrap the body to the box, left-aligned as in MW2's notices, and size the box to fit it.
  surface.SetFont(GW4X.Callsign.Font(37*s))
  local lines={}
  for paragraph in (text.."\n"):gmatch("(.-)\n") do
   local line=""
   for word in paragraph:gmatch("%S+") do
    local try=line=="" and word or line.." "..word
    if line~="" and surface.GetTextSize(try)>bw0-30*s then lines[#lines+1]=line;line=word else line=try end
   end
   lines[#lines+1]=line
  end
  text=table.concat(lines,"\n")
  bh=62*s+#lines*select(2,surface.GetTextSize("Ag"))+(#choices+.5)*45*s
 end
 box:SetPos((w-bw0)/2,options.wrap and (h-bh)/2 or 306*s);box:SetSize(bw0,bh)
 box.Paint=function(_,bw,height)
  SCENE.DrawSubmenuBackground(0,0,bw,height,160)
  draw.SimpleText(T(title),GW4X.Callsign.Font(32*s,true),bw/2,23*s,options.titleColor or color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
  if body~="" then draw.DrawText(text,GW4X.Callsign.Font(37*s),options.wrap and 15*s or bw/2,54*s,options.bodyColor or color_white,options.wrap and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER)end
  if options.note then draw.SimpleText(options.note,GW4X.Callsign.Font(37*s),bw/2,height-#choices*45*s-24*s,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)end
 end
 local entry
 if options.value~=nil then
  entry=vgui.Create("DTextEntry",box);entry:SetPos(8*s,54*s);entry:SetSize(660*s,45*s)
  entry:SetFont(GW4X.Callsign.Font(32*s));entry:SetText(options.value);entry:RequestFocus()
  entry.Paint=function(self,ew,eh)
   surface.SetDrawColor(35,35,35,155);surface.DrawRect(0,0,ew,eh)
   self:DrawTextEntryText(color_white,Color(170,160,80),color_white)
  end
  entry.OnKeyCodeTyped=function(_,code)if code==KEY_ESCAPE then overlay:Remove();gui.HideGameUI();return true end end
 end
 for i,choice in ipairs(choices)do
  local b=vgui.Create("DButton",box);b:SetPos(8*s,bh-(#choices-i+1)*45*s);b:SetSize(bw0-16*s,45*s);b:SetText("");b:SetCursor("blank")
  b.Paint=function(self,bw,height)
   if self:IsHovered()then SCENE.DrawSelection("reverse",0,4.5*s,bw,height-9*s)end
   draw.SimpleText(T(choice[1]),GW4X.Callsign.Font(37*s),bw-54*s,height/2,color_white,TEXT_ALIGN_RIGHT,TEXT_ALIGN_CENTER)
  end
  b.DoClick=function()surface.PlaySound("gw4x/pausemenu/ui_select_hz_1.mp3");if choice[2]then choice[2](entry and entry:GetValue())end;if IsValid(overlay)then overlay:Remove()end end
  b.OnCursorEntered=function()surface.PlaySound("gw4x/pausemenu/ui_over_v2.mp3")end
  if entry and i==1 then entry.OnEnter=function()b:DoClick()end end
 end
 if options.onclose then overlay.OnRemove=options.onclose end
 return overlay,entry
end

function SCENE.Shutdown()
	owners = {}
	deactivate()
	for _, stream in pairs(streams) do if IsValid(stream.channel) then stream.channel:Stop() end end
	streams, pendingSounds = {}, {}
end

hook.Add("HUDPaintBackground", "GW4X.MenuScene.Backdrop", function()
	if active then SCENE.DrawBackdrop(ScrW(), ScrH()) end
end)

-- Opaque VGUI/backdrop painting hides the world without bypassing the engine's
-- VGUI render pass (RenderScene overrides also skip HUD and overlay hooks).
hook.Remove("RenderScene", "GW4X.MenuScene.HideWorld")

hook.Add("EntityEmitSound", "GW4X.MenuScene.InterfaceAudio", function(data)
	if not active then return end
	local path = soundPath(data.SoundName)
	local lowerPath = string.lower(path or "")
	-- Generic buttons/ui paths can also belong to map entities. Only the
	-- surface bridge treats them as UI; entity sounds need an addon menu path.
	if string.StartWith(lowerPath, "gw4x/pausemenu/")
		or string.StartWith(lowerPath, "gw4x_loadout/")
		or string.StartWith(lowerPath, "codhud/menu/") then
		if bit.band(data.Flags or 0, SND_STOP or 4) ~= 0 then
			SCENE.StopHUDSound(path)
			return -- Also stop any original engine sound begun before opening the menu.
		else
			SCENE.PlayHUDSound(path, data.Channel, data.Volume, data.Pitch)
		end
		return false
	end
	-- Let the engine maintain (and stop) silent sounds normally so ambient loops
	-- resume naturally when the temporary mix clears.
end)

hook.Add("Think", "GW4X.MenuScene.Lifecycle", function()
	for slot, stream in pairs(streams) do
		if not IsValid(stream.channel) or stream.channel:GetState() == GMOD_CHANNEL_STOPPED then streams[slot] = nil end
	end
	if not active then return end
	local hasOwner = false
	for key, owner in pairs(owners) do
		if IsValid(owner.panel) then hasOwner = true else owners[key] = nil end
	end
	if not hasOwner then deactivate() return end
	if RealTime() >= nextWorldMute then muteWorld() muteVoice() end
	local path = hasMusicOwner()
	if not path or path ~= musicPath then
		if musicPending or IsValid(musicChannel) then stopMusic() end
		if not path then return end
	end
	if not IsValid(musicChannel) and not musicPending and RealTime() >= nextMusicRetry then startMusic(path) end
	if IsValid(musicChannel) then
		local volume = musicVolume()
		if volume ~= lastMusicVolume then musicChannel:SetVolume(volume) lastMusicVolume = volume end
	end
end)

hook.Add("ShutDown", "GW4X.MenuScene.RestoreAudio", SCENE.Shutdown)
return SCENE
