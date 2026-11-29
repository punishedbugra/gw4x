local IW4 = IW4

local CreateClientConVar = CreateClientConVar
local CreateConVar = CreateConVar
local IsValid = IsValid
local RealTime = RealTime
local game_SinglePlayer = game.SinglePlayer
local ipairs = ipairs
local isbool = isbool
local math_Clamp = math.Clamp
local math_Round = math.Round

local SERVER_FLAGS = bit.bor(FCVAR_ARCHIVE, FCVAR_REPLICATED, FCVAR_NOTIFY)
local PRIVILEGE = "iw4 config"
local NET_SET = "IW4_SetSetting"
local INDEX_BITS = 5
local EDIT_WINDOW = 1
local EDIT_BUDGET = 32

local SERVER_SETTINGS = {
    {name = "iw4_enabled", default = "1", help = "MW2 player movement"},
    {name = "iw4_prone", default = "1", help = "MW2 prone"},
    {name = "iw4_mantle", default = "1", help = "MW2 mantling"},
    {name = "iw4_animations", default = "1", help = "MW2 player animations, picked and blended the way MW2 does"},
    {name = "iw4_sprint_unlimited", default = "0", help = "Unlimited sprint (MW2's player_sprintUnlimited)"},
    {name = "iw4_fall_damage", default = "1", help = "MW2 fall damage and hard-landing stun"},
    {name = "iw4_health_regen", default = "1", help = "MW2 health regeneration and hurt breathing"},
    {name = "iw4_hitsounds", default = "1", help = "MW2 damage feedback: hitmarker, hit alert and headshot-kill sound"},
    {name = "iw4_flesh_impacts", default = "1", help = "MW2 flesh impact sounds when a player is shot"},
    {name = "iw4_no_bullet_pushback", default = "1", help = "MW2 knockback in place of Source's damage push"},
    {name = "iw4_death_drop", default = "1", help = "Drop the last primary weapon on death (MW2 rules)"},
    {name = "iw4_weapon_pickup", default = "1", help = "Use picks up or swaps dropped weapons; touching one you carry takes its ammo"},
    {name = "iw4_hardcore", default = "0", help = "MW2 Hardcore health: 30 max health and no health regeneration"},
    {name = "iw4_max_health", default = "100", min = 1, max = 1000, decimals = 0,
        help = "Max health players spawn with (MW2's scr_player_maxhealth)"},
    {name = "iw4_health_regen_time", default = "5", min = 0, max = 60, decimals = 0,
        help = "Seconds after a hit before health regenerates; 0: no regeneration, max health drops to what is left (MW2's scr_player_healthregentime)"},
    {name = "iw4_sprint_time", default = "4", min = 0, max = 12.8, decimals = 1, dvar = "player_sprintTime",
        help = "Seconds of sprint (MW2's player_sprintTime)"},
    {name = "iw4_move_speed", default = "190", min = 1, max = 1000, decimals = 0, dvar = "g_speed",
        help = "Movement speed (MW2: 190)"},
    {name = "iw4_jump_height", default = "39", min = 0, max = 1000, decimals = 0, dvar = "jump_height",
        help = "Jump height in units (MW2: 39)"},
    {name = "iw4_gravity", default = "800", min = 1, max = 10000, decimals = 0, dvar = "g_gravity",
        help = "Player gravity (MW2: 800)"},
    {name = "iw4_fall_damage_min", default = "128", min = 0, max = 10000, decimals = 0, dvar = "bg_fallDamageMinHeight",
        help = "Fall height where fall damage starts (MW2: 128)"},
    {name = "iw4_fall_damage_max", default = "300", min = 0, max = 10000, decimals = 0, dvar = "bg_fallDamageMaxHeight",
        help = "Fall height that does 100 damage (MW2: 300)"},
    {name = "iw4_almighty_push", default = "0", help = "Walking into vehicles and other physics objects launches you (the old bug, kept for fun)"},
    {name = "iw4_headshots_only", default = "0", min = 0, max = 2, decimals = 0,
        help = "0 off, 1 only headshots and melee hurt players and NPCs, 2 the same and headshots kill (MW2's scr_game_onlyheadshots)"},
    {name = "iw4_thirdperson", default = "1", min = 0, max = 2, decimals = 0,
        help = "MW2's third person camera (camera_thirdPerson): 0 off, 1 each player's choice (iw4_cl_thirdperson), 2 everyone"},
    {name = "iw4_shellshock", default = "1",
        help = "MW2 shellshock when an explosion hurts a player: half a second of slow movement without sprint, and the screen effect"},
    {name = "iw4_death_sounds", default = "1",
        help = "MW2 death screams (Ghosts' female voice for female players) in place of GMod's flatline"},
    {name = "iw4_explosion_deaths", default = "1",
        help = "Explosion deaths throw the body (MW2 singleplayer's explosion deaths); off: MW2 multiplayer's death animations"}
}

local CLIENT_SETTINGS = {
    {name = "iw4_cl_stance_hud", default = "1", help = "MW2 stance indicator and stance blocked messages"},
    {name = "iw4_cl_stance_hud_pos", default = "0", help = "Stance indicator position: 0 MW2 (bottom right), 1 above the health display"},
    {name = "iw4_cl_stance_hints", default = "0", help = "Print how to change stance after a stance change (cg_hudStanceHintPrints)"},
    {name = "iw4_cl_hitmarker", default = "1", help = "MW2 damage feedback marker on hits"},
    {name = "iw4_mantle_hint", default = "1", help = "Show the 'Press [jump] to Mantle' prompt when a ledge is climbable."},
    {name = "iw4_cl_footsteps", default = "1", help = "MW2 footstep sounds"},
    {name = "iw4_cl_prone_thud", default = "1", help = "Body-fall thud when a player goes prone (not in MW2)"},
    {name = "iw4_cl_blood_overlay", default = "1", help = "MW2 low health blood overlay"},
    {name = "iw4_cl_thirdperson", default = "0", userinfo = true,
        help = "MW2's third person camera, when the server leaves it to each player (iw4_thirdperson 1)"},
    {name = "iw4_cl_thirdperson_dof", default = "1",
        help = "MW2's depth of field in third person (setThirdPersonDOF: near blur up to 110 units, far blur from 512)"},
    {name = "iw4_cl_damage_direction", default = "1", help = "MW2's red marker pointing at whoever hurt you (cg_drawDamageDirection)"},
    {name = "iw4_cl_grenade_indicator", default = "1", help = "MW2's grenade icon and arrow for live grenades near you"},
    {name = "iw4_cl_explosion_effects", default = "1",
        help = "MW2's explosion screen shake, dirt on the screen and shellshock afterimage (cg_drawShellshock)"},
    {name = "iw4_cl_voice", default = "0", min = 0, max = 4, userinfo = true,
        help = "Your voice for death screams and hurt breathing: 0 from your playermodel (its body; Spetsnaz / OpFor / KorTac style factions sound Russian), 1 male, 2 female, 3 male (Russian), 4 female (Russian)"},
    {name = "iw4_cl_pain_audio", default = "1",
        help = "MW2's muffled hearing at low health (pain reverb and EQ, approximated with a DSP preset and volume)"}
}

local Settings = {
    SERVER = SERVER_SETTINGS,
    CLIENT = CLIENT_SETTINGS,
    PRIVILEGE = PRIVILEGE
}
IW4.Settings = Settings

local byName = {}

for index, setting in ipairs(SERVER_SETTINGS) do
    setting.index = index
    setting.numeric = setting.min ~= nil
    setting.cvar = CreateConVar(setting.name, setting.default, SERVER_FLAGS, setting.help, setting.min or 0,
        setting.max or 1)
    byName[setting.name] = setting
end

if CLIENT then
    for _, setting in ipairs(CLIENT_SETTINGS) do
        setting.cvar = CreateClientConVar(setting.name, setting.default, true, setting.userinfo == true, setting.help,
            setting.min or 0, setting.max or 1)
        byName[setting.name] = setting
    end
end

local enabled = byName.iw4_enabled.cvar

function IW4.Enabled()
    return enabled:GetBool()
end

function IW4.Setting(name)
    local setting = byName[name]
    return setting ~= nil and setting.cvar:GetBool()
end

function IW4.SettingNumber(name)
    local setting = byName[name]
    if setting == nil then return 0 end
    return setting.cvar:GetFloat()
end

function IW4.ClientSetting(name)
    return byName[name].cvar
end

function Settings.Get(name)
    return byName[name]
end

function Settings.HasAccess(ply, callback)
    if not IsValid(ply) then
        callback(false)
        return
    end
    if game_SinglePlayer() or ply:IsAdmin() then
        callback(true)
        return
    end
    local cami = _G.CAMI
    if cami == nil or cami.PlayerHasAccess == nil then
        callback(false)
        return
    end
    cami.PlayerHasAccess(ply, PRIVILEGE, function(allowed)
        callback(allowed == true)
    end)
end

hook.Add("Initialize", "IW4_Settings", function()
    local cami = _G.CAMI
    if cami == nil or cami.RegisterPrivilege == nil then return end
    cami.RegisterPrivilege({
        Name = PRIVILEGE,
        MinAccess = "admin",
        Description = "Change the IW4 Player Mechanics server settings"
    })
end)

if SERVER then
    util.AddNetworkString(NET_SET)

    local edits = setmetatable({}, {__mode = "k"})

    local function WithinBudget(ply)
        local now = RealTime()
        local entry = edits[ply]
        if entry == nil or entry.resetAt <= now then
            entry = {resetAt = now + EDIT_WINDOW, left = EDIT_BUDGET}
            edits[ply] = entry
        end
        entry.left = entry.left - 1
        return entry.left >= 0
    end

    local function Store(setting, value)
        if not setting.numeric then
            setting.cvar:SetBool(value ~= 0)
            return
        end
        setting.cvar:SetFloat(math_Clamp(math_Round(value, setting.decimals), setting.min, setting.max))
    end

    net.Receive(NET_SET, function(_, ply)
        local setting = SERVER_SETTINGS[net.ReadUInt(INDEX_BITS)]
        local value = net.ReadFloat()
        if setting == nil or value ~= value or not IsValid(ply) or not WithinBudget(ply) then return end
        Settings.HasAccess(ply, function(allowed)
            if allowed then Store(setting, value) end
        end)
    end)

    return
end

function Settings.Request(name, value)
    local setting = byName[name]
    if setting == nil or setting.index == nil then return end
    if isbool(value) then value = value and 1 or 0 end
    net.Start(NET_SET)
    net.WriteUInt(setting.index, INDEX_BITS)
    net.WriteFloat(value)
    net.SendToServer()
end
