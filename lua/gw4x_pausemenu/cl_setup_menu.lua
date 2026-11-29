-- First-load setup (gw4x_setupmenu), laid out like MW2's main menu: Movement (Special Ops), HUD (Campaign) and
-- Gameplay (Multiplayer), each opening a settings list. Shown once; the console command reopens it.
if SERVER then return end
GW4X = GW4X or {}
GW4X.SetupMenu = GW4X.SetupMenu or {}
local S = GW4X.SetupMenu
local SCENE = GW4X.MenuScene
local MUSIC = "sound/gw4x/pausemenu/hz_t_openingmusic.mp3"
local done = CreateClientConVar("gw4x_setup_done", "0", true, false, "The first-load setup menu has been completed.")
-- Server-only convars, mirrored here so the host's values replicate to this client.
for _, name in ipairs({"gw4x_killcam_enable", "gw4x_final_killcam_enable", "gw4x_factionmodels_enable", "gw4x_battlechatter_server"}) do
	if not GetConVar(name) then CreateConVar(name, "1", FCVAR_REPLICATED) end
end
local function T(text) return GW4X.Text and GW4X.Text(text) or text end
local function sound(name) surface.PlaySound("gw4x/pausemenu/" .. name .. ".mp3") end

local function iw(label, cvar, desc, choices) return {label, cvar, desc, server = true, iw4 = true, choices = choices} end
local function sv(label, cvar, desc, choices) return {label, cvar, desc, server = true, choices = choices} end
local function cl(label, cvar, desc, inverted) return {label, cvar, desc, inverted = inverted} end
local function num(values, unit)
	local list = {}
	for i, v in ipairs(values) do list[i] = {v .. (unit or ""), v} end
	return list
end

local tiles = {
	{"Movement", "menu_co_image", "Movement speed, sprint, mantling, prone, fall damage and the rest of MW2's movement.",
		light = Color(205, 215, 240),
		master = iw("MW2 Movement", "iw4_enabled", "MW2 player movement. Disabled: Garry's Mod movement."),
		rows = {
			iw("Prone", "iw4_prone", "Go prone with the prone key."),
			iw("Mantling", "iw4_mantle", "Climb over ledges and low walls."),
			iw("MW2 Animations", "iw4_animations", "Player animations picked and blended the way MW2 does."),
			iw("Movement Speed", "iw4_move_speed", "Base movement speed. MW2: 190.", num({150, 190, 230, 280})),
			iw("Jump Height", "iw4_jump_height", "Jump height in units. MW2: 39.", num({39, 48, 56})),
			iw("Gravity", "iw4_gravity", "Player gravity. MW2: 800.", num({400, 600, 800, 1000})),
			iw("Unlimited Sprint", "iw4_sprint_unlimited", "Sprint without running out."),
			iw("Sprint Time", "iw4_sprint_time", "Seconds of sprint. MW2: 4.", num({2, 4, 6, 8, 12.8}, " s")),
			iw("Fall Damage", "iw4_fall_damage", "MW2 fall damage and hard-landing stun."),
			iw("Fall Damage Height", "iw4_fall_damage_min", "Fall height where damage starts. MW2: 128.", num({96, 128, 192, 256})),
			iw("Lethal Fall Height", "iw4_fall_damage_max", "Fall height that does 100 damage. MW2: 300.", num({300, 400, 500, 700})),
			iw("MW2 Knockback", "iw4_no_bullet_pushback", "MW2 knockback in place of Source's damage push."),
			iw("Shellshock", "iw4_shellshock", "Explosions briefly slow you down and blur the screen."),
			iw("Almighty Push", "iw4_almighty_push", "Walking into physics objects launches you. The old bug, kept for fun."),
			iw("Third Person", "iw4_thirdperson", "MW2's third person camera.", {{"Disabled", 0}, {"Player's Choice", 1}, {"Everyone", 2}}),
			cl("My Third Person", "iw4_cl_thirdperson", "Your own third person camera, when the host leaves it to each player."),
			cl("Footsteps", "iw4_cl_footsteps", "MW2 footstep sounds."),
			cl("Prone Thud", "iw4_cl_prone_thud", "Body-fall thud when you go prone."),
			cl("Mantle Prompt", "iw4_mantle_hint", "Show 'Press [jump] to Mantle' at climbable ledges.")
		}},
	{"HUD", "menu_sp_image", "Choose every part of the MW2 HUD you see, from the minimap to kill medals.",
		light = Color(215, 240, 195),
		master = cl("HUD", "codhud_quickdisable_hud", "Every HUD element at once.", true),
		rows = {
			cl("Minimap", "codhud_enable_minimap", "The minimap and compass in the top left."),
			cl("Scorebar", "codhud_enable_scorebar", "Team scores and match time."),
			cl("Scoreboard", "codhud_enable_scoreboard", "The scoreboard on the scores key."),
			cl("Weapon Bar", "codhud_enable_weaponinfo", "Weapon, ammo and equipment in the bottom right."),
			cl("Weapon Prompts", "codhud_enable_prompts", "Pick-up and swap prompts."),
			cl("Kill Feed", "codhud_enable_killfeed", "Kills in the bottom left."),
			cl("Killstreak Notifications", "gw4x_killstreak_feed", "Killstreak call-ins and expirations in the kill feed."),
			cl("Kill Medals", "codhud_enable_medals", "Medals for special kills."),
			cl("Hitmarker", "codhud_enable_hitmarker", "The marker when you hit someone."),
			cl("XP Text", "codhud_enable_xp", "Points earned for kills and assists."),
			cl("Header Notifications", "codhud_enable_headers", "Rank-ups, challenges and match messages."),
			cl("Target Identification", "codhud_enable_iff", "Names over players you aim at."),
			cl("Friendly Death Icon", "codhud_enable_deathicon", "Markers where teammates died."),
			cl("Grenade Indicator", "codhud_enable_grenadeindicator", "Icon and arrow for live grenades near you."),
			cl("Damage Direction", "iw4_cl_damage_direction", "Red marker pointing at whoever hurt you."),
			cl("Stance Indicator", "iw4_cl_stance_hud", "Stance icon and blocked-stance messages."),
			cl("Blood Defocus", "iw4_cl_blood_overlay", "Blood on the screen at low health."),
			cl("Explosion Effects", "iw4_cl_explosion_effects", "Screen shake, dirt and afterimage from explosions."),
			cl("Kill Cards", "gw4x_callcards_kills", "Calling cards of who killed you and who you killed."),
			cl("Announcement Cards", "gw4x_callcards_announcements", "Calling cards for killstreaks and big plays."),
			cl("Killcam", "gw4x_killcam_client", "Watch your killcam after you die."),
			cl("Chat", "codhud_enable_chat", "The MW2 chat."),
			cl("Subtitles", "codhud_enable_subtitles", "Subtitles for the announcer and radio."),
			cl("Outlined HUD Text", "codhud_enable_outlinedtext", "Dark outline around HUD text."),
			{"HUD Scale", "codhud_scale", "Size of the whole HUD.", choices = num({.75, 1, 1.25})}
		}},
	{"Gameplay", "menu_mp_image", "Killstreaks, deathstreaks, perks, class selection and the rules of every match.",
		light = Color(240, 225, 170),
		rows = {
			sv("Killstreaks", "gw4x_rule_killstreaks", "Earn and call in killstreak rewards."),
			sv("Deathstreaks", "gw4x_rule_deathstreaks", "Copycat, Painkiller, Martyrdom and Final Stand."),
			sv("Perks", "gw4x_rule_perks", "Perk slots and their Pro upgrades."),
			sv("Class Selection", "gw4x_rule_classes", "Pick a class before spawning. Disabled: spawn with your last class."),
			sv("Killcam", "gw4x_killcam_enable", "Record killcams for everyone."),
			sv("Final Killcam", "gw4x_final_killcam_enable", "Replay the match-winning kill to the lobby."),
			sv("Health Regeneration", "gw4x_rule_regen", "Health comes back after a few seconds without damage.", {{"None", 0}, {"Normal", 1}}),
			sv("Hardcore", "gw4x_rule_hardcore", "Less health and no regeneration."),
			sv("Headshots Only", "gw4x_rule_headshots", "Only headshots and melee hurt players."),
			sv("Friendly Fire", "codhud_friendly_fire", "Teammates can hurt each other."),
			iw("Weapon Drop", "iw4_death_drop", "Drop your primary weapon when you die."),
			iw("Weapon Pickup", "iw4_weapon_pickup", "Use picks up or swaps dropped weapons."),
			iw("Hit Sounds", "iw4_hitsounds", "Hitmarker, hit alert and headshot-kill sounds."),
			iw("Death Screams", "iw4_death_sounds", "MW2 death screams in place of the flatline."),
			sv("Faction Models", "gw4x_factionmodels_enable", "Faction player models and hands."),
			sv("Battlechatter", "gw4x_battlechatter_server", "Soldiers call out contacts, reloads and grenades."),
			sv("MW2 Audio", "gw4x_mw2_audio", "Replace matching stock sounds with MW2 audio.")
		}}
}

local function cvarOf(row) return GetConVar(row[2]) end
local function isOn(row) local c = cvarOf(row) return c and c:GetBool() ~= (row.inverted == true) end
local function admin() local ply = LocalPlayer() return game.SinglePlayer() or IsValid(ply) and ply:IsAdmin() end
local function locked(tile, row)
	return row.server and not admin() or tile.master and row ~= tile.master and not isOn(tile.master)
end
local function choiceIndex(row)
	local value = cvarOf(row):GetFloat()
	for i, choice in ipairs(row.choices) do if math.abs(value - choice[2]) < .001 then return i end end
end
local function valueText(row)
	if row.choices then
		local index = choiceIndex(row)
		return index and row.choices[index][1] or cvarOf(row):GetString()
	end
	return isOn(row) and "Enabled" or "Disabled"
end
local function change(row, direction)
	local value
	if row.choices then
		value = row.choices[((choiceIndex(row) or 1) - 1 + direction) % #row.choices + 1][2]
	else
		value = (not isOn(row)) ~= (row.inverted == true) and 1 or 0
	end
	if row.iw4 then IW4.Settings.Request(row[2], value)
	elseif row.server then
		net.Start("CoDHUD_SetConVar") net.WriteString(row[2]) net.WriteString(tostring(value)) net.SendToServer()
	else RunConsoleCommand(row[2], tostring(value)) end
end
local function count(tile)
	local on, total = 0, 0
	local rows = {unpack(tile.rows)}
	if tile.master then rows[#rows + 1] = tile.master end
	for _, row in ipairs(rows) do
		if not row.choices and cvarOf(row) then total = total + 1 on = on + (isOn(row) and 1 or 0) end
	end
	return on, total
end

local mats = {}
local function mat(name)
	mats[name] = mats[name] or Material("gw4x/pausemenu/mw2/" .. name .. ".png", "smooth")
	return mats[name]
end
local scanlines = Material("mw2/minimap/minimap_scanlines.png", "smooth")
local blurMaterial = Material("pp/blurscreen")
-- A tile's picture: bg_blur_back fitted to the tile (cropped from 2:1 to the tile's 16:9), the mode image on top.
local function drawArt(tile, width, top, height, alpha)
	surface.SetDrawColor(tile.light.r, tile.light.g, tile.light.b, alpha)
	surface.SetMaterial(mat("bg_blur_back"))
	surface.DrawTexturedRectUV(0, top, width, height, .059, 0, .941, 1)
	surface.SetMaterial(mat(tile[2]))
	surface.DrawTexturedRect(0, top, width, height)
end
-- Blurs what is already drawn inside a panel rectangle (the screen-blur pass, clipped to the rectangle).
local function blurRect(panel, x, y, width, height)
	local sx, sy = panel:LocalToScreen(0, 0)
	render.SetScissorRect(sx + x, sy + y, sx + x + width, sy + y + height, true)
	surface.SetMaterial(blurMaterial)
	surface.SetDrawColor(255, 255, 255, 255)
	for pass = 1, 3 do
		blurMaterial:SetFloat("$blur", pass * 2)
		blurMaterial:Recompute()
		render.UpdateScreenEffectTexture()
		surface.DrawTexturedRect(-sx, -sy, ScrW(), ScrH())
	end
	render.SetScissorRect(0, 0, 0, 0, false)
end
local function fonts(s)
	local function font(name, face, size, weight)
		GW4X.CreateFont(name, {font = face, size = math.Round(size * s), weight = weight or 500, antialias = true, extended = true})
	end
	font("GW4XSetupBrand", "BankGothic Md BT", 58, 400)
	-- The kill medals' glow: the same text, heavier and blurred, drawn behind (MW2_MedalGlow).
	GW4X.CreateFont("GW4XSetupBrandGlow", {font = "BankGothic Md BT", size = math.Round(60 * s), weight = 1000, antialias = true, extended = true, blursize = math.Round(12 * s)})
	font("GW4XSetupTile", "BankGothic Md BT", 30, 800)
	font("GW4XSetupFooter", "BankGothic Md BT", 28)
	font("GW4XSetupHeading", "BankGothic Md BT", 48)
	font("GW4XSetupDone", "BankGothic Md BT", 38, 800)
	font("GW4XSetupDesc", "Conduit ITC", 33)
	font("GW4XSetupRow", "Conduit ITC", 37)
end
-- MW2's logo (logo_cod2, 1024x256) where MW2 draws it, and "gw4x" under it, starting where MODERN starts (texel 19).
local function drawLogo(cx, s)
	local x, y, scale = cx - 555 * s, 99 * s, 1110 / 1024 * s
	surface.SetMaterial(mat("logo_cod2"))
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(x, y, 1024 * scale, 256 * scale)
	draw.SimpleText("gw4x", "GW4XSetupBrand", x + 19 * scale + 2 * s, y + 164 * scale + 3 * s, Color(0, 0, 0, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	-- White letters with the kill medals' glow behind them, yellow for the 4 and green for the rest, and MW2's
	-- scanlines across them like the MODERN WARFARE 2 lettering. The frame fills the screen, so these panel
	-- coordinates are also the screen coordinates the scissor strips need.
	surface.SetFont("GW4XSetupBrand")
	local left, top = x + 19 * scale, y + 164 * scale
	local _, height = surface.GetTextSize("gw4x")
	local parts, at = {{"gw", Color(70, 225, 80, 100)}, {"4", Color(255, 225, 60, 90)}, {"x", Color(70, 225, 80, 100)}}, left
	for _, part in ipairs(parts) do part.x, at = at, at + surface.GetTextSize(part[1]) end
	for _, part in ipairs(parts) do
		draw.SimpleTextOutlined(part[1], "GW4XSetupBrandGlow", part.x + surface.GetTextSize(part[1]) / 2, top + height / 2,
			Color(0, 0, 0, 0), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, .75, part[2])
	end
	for _, part in ipairs(parts) do draw.SimpleText(part[1], "GW4XSetupBrand", part.x, top, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP) end
	-- Scanlines: a thin row every 3 px (at 1080p) redrawn darker, clipped to that row.
	local step, line = math.max(3, math.Round(3 * s)), math.max(1, math.Round(s))
	for row = math.floor(top), top + height, step do
		render.SetScissorRect(math.floor(left), row, math.ceil(at), row + line, true)
		for _, part in ipairs(parts) do draw.SimpleText(part[1], "GW4XSetupBrand", part.x, top, Color(150, 152, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP) end
	end
	render.SetScissorRect(0, 0, 0, 0, false)
end
local function blank(panel)
	panel:SetCursor("blank")
	for _, child in ipairs(panel:GetChildren()) do blank(child) end
end

local frame
function S.IsOpen() return IsValid(frame) end

function S.Back()
	if not IsValid(S.page) then return end
	S.page:Remove()
	for _, button in ipairs(S.tileButtons) do button:SetVisible(true) end
	S.hint = nil
end

function S.Close()
	RunConsoleCommand("gw4x_setup_done", "1")
	if IsValid(frame) then frame:Remove() end
end

local function openPage(index)
	local tile = tiles[index]
	local w, h = frame:GetWide(), frame:GetTall()
	local s = h / 1080
	for _, button in ipairs(S.tileButtons) do button:SetVisible(false) end
	S.hint = nil
	local page = vgui.Create("DPanel", frame)
	S.page = page
	page:SetSize(w, h)
	page.Paint = function(_, pw)
		draw.SimpleText(string.upper(T(tile[1])), "GW4XSetupHeading", pw / 2, 118 * s, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	local list = vgui.Create("DScrollPanel", page)
	list:SetPos(w / 2 - 406 * s, 170 * s)
	list:SetSize(818 * s, 670 * s)
	local bar = list:GetVBar()
	bar:SetWide(4 * s)
	bar.Paint, bar.btnUp.Paint, bar.btnDown.Paint = function() end, function() end, function() end
	bar.btnGrip.Paint = function(_, bw, bh) surface.SetDrawColor(210, 210, 200, 90) surface.DrawRect(0, 0, bw, bh) end
	local y = 0
	local function add(row)
		if not cvarOf(row) then return end
		local b = vgui.Create("DButton", list:GetCanvas())
		b:SetPos(0, y)
		b:SetSize(810 * s, 45 * s)
		b:SetText("")
		y = y + 45 * s
		b.Paint = function(self, bw, bh)
			local off = locked(tile, row)
			if self:IsHovered() and not off then SCENE.DrawSelection("settings", 0, 0, bw, bh) end
			local color = off and Color(155, 156, 152) or Color(244, 244, 239)
			draw.SimpleText(T(row[1]), "GW4XSetupRow", 406 * s, bh / 2, color, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			draw.SimpleText(T(valueText(row)), "GW4XSetupRow", 442 * s, bh / 2, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		b.OnCursorEntered = function()
			S.hint = T(row[3]) .. (row.server and not admin() and " " .. T("Only the host can change this.") or "")
			if not locked(tile, row) then sound("ui_over_v2") end
		end
		b.DoClick = function() if not locked(tile, row) then sound("ui_select_hz_1") change(row, 1) end end
		b.DoRightClick = function() if not locked(tile, row) then change(row, -1) end end
	end
	if tile.master then
		add(tile.master)
		local line = vgui.Create("DPanel", list:GetCanvas())
		line:SetPos(154 * s, y + 4 * s)
		line:SetSize(540 * s, 3 * s)
		line.Paint = function() SCENE.DrawDivider(0, 0, 540 * s) end
		y = y + 12 * s
	end
	for _, row in ipairs(tile.rows) do add(row) end
end

function S.Open(first)
	if IsValid(frame) then return end
	local w, h = ScrW(), ScrH()
	local s = h / 1080
	fonts(s)
	S.selected, S.hint = 2, nil
	frame = vgui.Create("DPanel")
	frame:SetSize(w, h)
	frame:MakePopup()
	frame:SetKeyboardInputEnabled(false)
	SCENE.SetOwner("setupmenu", frame, true, MUSIC)
	frame.OnRemove = function() SCENE.Release("setupmenu") end
	frame.Paint = function(_, pw, ph)
		SCENE.PaintMenuBackground(pw, ph)
		local tile = tiles[S.selected]
		local scale = math.max(pw / 1280, ph / 720)
		surface.SetMaterial(mat(tile[2]))
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect((pw - 1280 * scale) / 2, (ph - 720 * scale) / 2, 1280 * scale, 720 * scale)
		SCENE.DrawMenuGlow(pw, ph) -- MW2's yellow haze lies over the soldiers' legs too
		if not IsValid(S.page) then
			drawLogo(pw / 2, s)
			local edge = pw / 2 - 679.5 * s
			surface.SetDrawColor(255, 255, 255, 55)
			surface.DrawRect(0, 463 * s, edge, 350 * s)
			surface.DrawRect(pw - edge, 463 * s, edge, 350 * s)
			-- The dark lines between the side panels and the three tiles.
			surface.SetDrawColor(0, 0, 0, 60)
			for _, gap in ipairs({-679.5, -229.5, 220.5, 670.5}) do surface.DrawRect(pw / 2 + gap * s, 463 * s, 9 * s, 350 * s) end
			-- gradient_top as the shadow under the whole row, edge to edge.
			surface.SetMaterial(mat("gradient_top"))
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(0, 813 * s, pw, 50 * s)
		end
		local hint = IsValid(S.page) and S.hint or not IsValid(S.page) and T(tile[3])
		if hint then
			-- A dark strip whose ends fade out over 120 px.
			local left, width, fade = pw * .13, pw * .74, 120 * s
			surface.SetDrawColor(0, 0, 0, 90)
			surface.DrawRect(left + fade, 862 * s, width - 2 * fade, 50 * s)
			for i = 0, 11 do
				surface.SetDrawColor(0, 0, 0, 90 * (i + .5) / 12)
				surface.DrawRect(left + fade * i / 12, 862 * s, fade / 12 + 1, 50 * s)
				surface.DrawRect(left + width - fade * (i + 1) / 12, 862 * s, fade / 12 + 1, 50 * s)
			end
			draw.SimpleText(hint, "GW4XSetupDesc", pw / 2, 887 * s, Color(214, 214, 208), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
	frame.PaintOver = function()
		local x, y = gui.MousePos()
		local menu = GW4X.CODPauseMenu
		if x >= 0 and menu and menu.DrawCursor then menu.DrawCursor(x, y, 32) end
	end
	frame.Think = function(self)
		self:MoveToFront() -- stay above the deployment menu that can open underneath
		if RealTime() >= (self.nextBlank or 0) then blank(self) self.nextBlank = RealTime() + .25 end
	end
	S.tileButtons = {}
	for i, tile in ipairs(tiles) do
		local b = vgui.Create("DButton", frame)
		S.tileButtons[i] = b
		b:SetPos(w / 2 + (i - 2) * 450 * s - 220.5 * s, 463 * s)
		b:SetSize(441 * s, 350 * s)
		b:SetText("")
		b.OnCursorEntered = function() if S.selected ~= i then S.selected = i sound("ui_over_v2") end end
		b.DoClick = function() sound("ui_select_hz_1") openPage(i) end
		b.Paint = function(self, bw, bh)
			local active, top, art = S.selected == i, 36 * s, 250 * s
			if active then
				surface.SetDrawColor(40, 41, 40, 225)
				surface.DrawRect(0, 0, bw, top)
				surface.DrawRect(0, top + art, bw, bh - top - art)
			else
				surface.SetDrawColor(255, 255, 255, 55)
				surface.DrawRect(0, 0, bw, bh)
			end
			-- Selected: the picture with MW2's scanlines on top. Unselected: the same picture, faded and blurred.
			drawArt(tile, bw, top, art, active and 255 or 120)
			if not active then blurRect(self, 0, top, bw, art) end
			if active then
				surface.SetMaterial(scanlines)
				surface.SetDrawColor(255, 255, 255, 100)
				surface.DrawTexturedRect(0, top, bw, art)
				local on, total = count(tile)
				draw.SimpleText(on .. "/" .. total .. " " .. T("Enabled"), "GW4XSetupFooter", bw / 2,
					(top + art + bh) / 2, Color(222, 222, 216), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			end
			draw.SimpleText(string.upper(T(tile[1])), "GW4XSetupTile", bw / 2, top / 2, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
	local finish = vgui.Create("DButton", frame)
	finish:SetPos(w / 2 - 150 * s, 1000 * s)
	finish:SetSize(300 * s, 46 * s)
	finish:SetText("")
	finish.OnCursorEntered = function() sound("ui_over_v2") end
	finish.DoClick = function() sound("ui_select_hz_1") if IsValid(S.page) then S.Back() else S.Close() end end
	finish.Paint = function(self, bw, bh)
		local dim = self:IsHovered() and (1 - math.cos(RealTime() * math.pi * 2)) * .25 or 0
		draw.SimpleText(T(IsValid(S.page) and "Back" or "Done"), "GW4XSetupDone", bw / 2, bh / 2,
			Color(255 - 90 * dim, 255 - 90 * dim, 255 - 90 * dim), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
	if first then
		-- Paragraphs are translated one by one (a catalog value can't hold a line break) and joined here.
		local function paragraphs(...)
			local out = {}
			for i, text in ipairs({...}) do out[i] = T(text) end
			return table.concat(out, "\n\n")
		end
		-- Either answer reveals Unlock All in the Barracks (as the welcome says) and leads on to a note about this screen.
		local function setupNote()
			RunConsoleCommand("gw4x_unlock_all_revealed", "1")
			timer.Simple(0, function()
				if not IsValid(frame) then return end
				SCENE.Dialog(frame, "Setup Screen", paragraphs(
					"Here you can customize the addon to your liking, movement, gameplay, mechanics, UI, HUD and many more. You can toggle them on or off to your liking, it's your addon after all.",
					"You can always open this menu via typing gw4x_setupmenu on your console!"),
					{{"Piss off"}, {"Thanks"}}, {width = 1000, wrap = true, titleColor = Color(90, 215, 70)})
			end)
		end
		SCENE.Dialog(frame, "This is for the record", paragraphs(
			"Welcome to gw4x! I told you to be patient.",
			"gw4x is a community made project that aims to replicate OG MW2s multiplayer feeling by recreating nearly every single element inside Garry's Mod.",
			"You can either grind through everything and play the addon as intended or you can just skip all these bullshit and unlock everything altogether. You can unlock all at any time by going into the Barracks menu and choosing the option to do so.",
			"Would you like to get the full experience or have it unlocked all?"),
			{{"Unlock All", function()
				local menu = GW4X.CODPauseMenu
				if menu and menu.UnlockEverything then menu.UnlockEverything() end
				setupNote()
			end}, {"I want the full experience!", setupNote}},
			{width = 1000, wrap = true, titleColor = Color(90, 215, 70)})
	end
end

concommand.Add("gw4x_setupmenu", function() S.Open(false) end)
-- gw4x_setup_done 0 replays the first opening straight away (welcome and all), even with the menu already open.
cvars.AddChangeCallback("gw4x_setup_done", function(_, _, value)
	if value ~= "0" or not IsValid(LocalPlayer()) then return end
	timer.Simple(0, function()
		if IsValid(frame) then frame:Remove() end
		S.Open(true)
	end)
end, "GW4X.SetupMenu.Replay")
hook.Add("InitPostEntity", "GW4X.SetupMenu.FirstLoad", function()
	timer.Simple(1, function() if not done:GetBool() then S.Open(true) end end)
end)
