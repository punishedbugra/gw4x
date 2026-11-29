-- Send the custom UI fonts to clients when the server hosts this addon.

if not SERVER then return end

AddCSLuaFile("gw4x_pausemenu/cl_menu_scene.lua")
AddCSLuaFile("gw4x_pausemenu/cl_pause_map.lua")
AddCSLuaFile("gw4x_pausemenu/cl_options.lua")
AddCSLuaFile("gw4x_pausemenu/cl_map_art.lua")
AddCSLuaFile("gw4x_pausemenu/cl_barracks.lua")
AddCSLuaFile("gw4x_pausemenu/cl_reference_catalog.lua")
AddCSLuaFile("gw4x_pausemenu/cl_setup_menu.lua")

resource.AddSingleFile("resource/fonts/carbon-bold.ttf")
resource.AddSingleFile("resource/fonts/conduit-itc-regular.ttf")
resource.AddSingleFile("resource/fonts/bankgthd.ttf")
resource.AddSingleFile("resource/localization/en/gw4x_pausemenu.properties")
resource.AddSingleFile("resource/localization/tr/gw4x_pausemenu.properties")
resource.AddSingleFile("sound/gw4x/pausemenu/ui_over_v2.mp3")
resource.AddSingleFile("sound/gw4x/pausemenu/ui_select_hz_1.mp3")
resource.AddSingleFile("sound/codhud/menu/mw2/hz_t_oilrig_themestealth_v1.mp3")
resource.AddSingleFile("sound/gw4x/pausemenu/hz_t_openingmusic.mp3")

-- Include the bundled UI images, including callsign titles and emblems.
local function addMaterials(folder)
	local files, folders = file.Find(folder .. "/*", "GAME")
	for _, filename in ipairs(files) do resource.AddFile(folder .. "/" .. filename) end
	for _, name in ipairs(folders) do addMaterials(folder .. "/" .. name) end
end
addMaterials("materials/gw4x/pausemenu")

util.AddNetworkString("GW4X_PauseMenu_ChangeMap")
util.AddNetworkString("GW4X_PauseMenu_ChangePassword")

net.Receive("GW4X_PauseMenu_ChangeMap", function(_, ply)
	if not IsValid(ply) or not ply:IsAdmin() then return end

	local mapName = string.sub(net.ReadString() or "", 1, 64)
	if not string.match(mapName, "^[%w_%-]+$") then return end
	if not file.Exists("maps/" .. mapName .. ".bsp", "GAME") then return end

	RunConsoleCommand("changelevel", mapName)
end)

net.Receive("GW4X_PauseMenu_ChangePassword", function(_, ply)
	if not IsValid(ply) or not ply:IsAdmin() then return end

	local password = string.sub(net.ReadString() or "", 1, 64)
	password = string.gsub(password, "[%c]", "")
	RunConsoleCommand("sv_password", password)
end)

resource.AddFile("sound/gw4x/pausemenu/animal_chicken_disturbed1.wav")
resource.AddFile("sound/gw4x/pausemenu/mp_player_join_gate.wav")
resource.AddFile("sound/gw4x/pausemenu/mp_player_leave_elec.wav")
resource.AddFile("sound/gw4x/pausemenu/mp_experiencefill_onesecond.wav")
resource.AddFile("sound/gw4x/pausemenu/mp_ingame_summary.wav")
