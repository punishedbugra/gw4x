local IW4 = IW4

local file_Read = file.Read
local ipairs = ipairs
local math_floor = math.floor
local math_ldexp = math.ldexp
local math_sqrt = math.sqrt
local string_byte = string.byte
local string_find = string.find
local string_lower = string.lower
local string_sub = string.sub

local ALIASES = IW4.SOUND_ALIASES

local Voice = {}
IW4.Voice = Voice

local CHOICE = {AUTO = 0, MALE = 1, FEMALE = 2, MALE_RUSSIAN = 3, FEMALE_RUSSIAN = 4}
Voice.CHOICE = CHOICE

local SETS = {
    {prefix = "generic_death_american_", female = false, russian = false},
    {prefix = "generic_death_russian_", female = false, russian = true},
    {prefix = "female_death_american_", female = true, russian = false},
    {prefix = "female_death_russian_", female = true, russian = true}
}
local DEATH_TAKES = 7
local SET_STRIDE = 8
local FEMALE_ALIASES = {breathing_hurt = "Fem_breathing_hurt", breathing_better = "Fem_breathing_better"}
local FEMALE_MODELS = {"female", "/fem", "_fem", "fem_", "alyx", "mossman", "chell", "woman", "girl"}
local FEMALE_INCLUDES = {"f_anm.mdl", "female_shared"}
local FEMALE_BONES = {"breast", "boob"}
local SHOULDER_LEFT = "valvebiped.bip01_l_upperarm"
local SHOULDER_RIGHT = "valvebiped.bip01_r_upperarm"
local FEMALE_SHOULDER_WIDTH = 14
local RUSSIAN_WORDS = {
    "spetsnaz", "spetznaz", "opfor", "op_force", "militia", "russian", "body_airborne", "inner_circle", "innercircle",
    "makarov", "zakhaev", "ultranationalist", "federation", "fed_army", "fed_basic", "allegiance", "qatala", "kortac",
    "konni", "fireteam_east"
}
local RUSSIAN_TOKENS = {"%f[%w]ksk%f[%W]"}
local RUSSIAN_MODELS = {
    ["models/player/phoenix.mdl"] = true,
    ["models/player/leet.mdl"] = true,
    ["models/player/guerilla.mdl"] = true,
    ["models/player/arctic.mdl"] = true,
    ["models/player/dod_german.mdl"] = true
}

local MDL_HEADER_SIZE = 164
local MDL_BONE_COUNT = 156
local MDL_BONE_INDEX = 160
local MDL_BONE_SIZE = 216
local MDL_POSE_TO_BONE = 96
local INT_SIGN = 2147483648
local UINT_RANGE = 4294967296
local FLOAT_HIDDEN_BIT = 8388608
local FLOAT_EXPONENT_BIAS = 150
local FLOAT_DENORMAL_EXPONENT = -149

for _, set in ipairs(SETS) do
    set.takes = {}
    for take = 1, DEATH_TAKES do
        if ALIASES[set.prefix .. take] ~= nil then set.takes[#set.takes + 1] = take end
    end
end

local function ReadInt(data, at)
    local b1, b2, b3, b4 = string_byte(data, at + 1, at + 4)
    local value = b1 + b2 * 256 + b3 * 65536 + b4 * 16777216
    if value >= INT_SIGN then value = value - UINT_RANGE end
    return value
end

local function ReadFloat(data, at)
    local b1, b2, b3, b4 = string_byte(data, at + 1, at + 4)
    local sign = b4 >= 128 and -1 or 1
    local exponent = b4 % 128 * 2 + math_floor(b3 / 128)
    local mantissa = b3 % 128 * 65536 + b2 * 256 + b1
    if exponent == 0 then return sign * math_ldexp(mantissa, FLOAT_DENORMAL_EXPONENT) end
    return sign * math_ldexp(mantissa + FLOAT_HIDDEN_BIT, exponent - FLOAT_EXPONENT_BIAS)
end

local function ReadName(data, at)
    local finish = string_find(data, "\0", at + 1, true)
    return string_sub(data, at + 1, (finish or #data + 1) - 1)
end

local function BindOrigin(data, at)
    local m = {}
    for i = 0, 11 do m[i] = ReadFloat(data, at + i * 4) end
    local tx, ty, tz = m[3], m[7], m[11]
    return -(m[0] * tx + m[4] * ty + m[8] * tz), -(m[1] * tx + m[5] * ty + m[9] * tz), -(m[2] * tx + m[6] * ty + m[10] * tz)
end

local function HasWord(text, words)
    for _, word in ipairs(words) do
        if string_find(text, word, 1, true) ~= nil then return true end
    end
    return false
end

local function HasRussianWord(text)
    if HasWord(text, RUSSIAN_WORDS) then return true end
    for _, token in ipairs(RUSSIAN_TOKENS) do
        if string_find(text, token) ~= nil then return true end
    end
    return false
end

local function IsFemaleMdl(data, lowered)
    if HasWord(lowered, FEMALE_INCLUDES) then return true end
    local count, index = ReadInt(data, MDL_BONE_COUNT), ReadInt(data, MDL_BONE_INDEX)
    if count <= 0 or index < MDL_HEADER_SIZE or index + count * MDL_BONE_SIZE > #data then return false end

    local left, right
    for i = 0, count - 1 do
        local at = index + i * MDL_BONE_SIZE
        local name = string_lower(ReadName(data, at + ReadInt(data, at)))
        if HasWord(name, FEMALE_BONES) then return true end
        if name == SHOULDER_LEFT then
            left = {BindOrigin(data, at + MDL_POSE_TO_BONE)}
        elseif name == SHOULDER_RIGHT then
            right = {BindOrigin(data, at + MDL_POSE_TO_BONE)}
        end
    end
    if left == nil or right == nil then return false end
    local dx, dy, dz = left[1] - right[1], left[2] - right[2], left[3] - right[3]
    return math_sqrt(dx * dx + dy * dy + dz * dz) < FEMALE_SHOULDER_WIDTH
end

local modelFacts = {}

local function ModelFacts(model)
    model = model or ""
    local key = string_lower(model)
    local facts = modelFacts[key]
    if facts ~= nil then return facts end

    local names = key .. " " .. string_lower(player_manager.TranslateToPlayerModelName(model) or "")
    facts = {female = HasWord(names, FEMALE_MODELS), russian = RUSSIAN_MODELS[key] == true or HasRussianWord(names)}
    local data = key ~= "" and (not facts.female or not facts.russian) and file_Read(model, "GAME") or nil
    if data ~= nil and #data >= MDL_HEADER_SIZE then
        local lowered = string_lower(data)
        facts.female = facts.female or IsFemaleMdl(data, lowered)
        facts.russian = facts.russian or HasRussianWord(lowered)
    end
    modelFacts[key] = facts
    return facts
end

function Voice.IsFemaleModel(model)
    return ModelFacts(model).female
end

function Voice.IsRussianModel(model)
    return ModelFacts(model).russian
end

local function Choice(ply)
    return math_floor(ply:GetInfoNum("iw4_cl_voice", CHOICE.AUTO))
end

function Voice.IsFemale(ply)
    local choice = Choice(ply)
    if choice == CHOICE.AUTO then return Voice.IsFemaleModel(ply:GetModel()) end
    return choice == CHOICE.FEMALE or choice == CHOICE.FEMALE_RUSSIAN
end

function Voice.IsRussian(ply)
    local choice = Choice(ply)
    if choice == CHOICE.AUTO then return Voice.IsRussianModel(ply:GetModel()) end
    return choice == CHOICE.MALE_RUSSIAN or choice == CHOICE.FEMALE_RUSSIAN
end

function Voice.Alias(ply, name)
    if not Voice.IsFemale(ply) then return name end
    return FEMALE_ALIASES[name] or name
end

function Voice.DeathAlias(param)
    local set = SETS[math_floor(param / SET_STRIDE) + 1]
    if set == nil then return nil end
    return set.prefix .. param % SET_STRIDE
end

function Voice.DeathSounds()
    return IW4.Enabled() and IW4.Setting("iw4_death_sounds")
end

if CLIENT then return end

local bit_band = bit.band
local math_random = math.random

local MELEE = bit.bor(DMG_CLUB, DMG_SLASH)
local BULLET = bit.bor(DMG_BULLET, DMG_BUCKSHOT)

local function DeathSet(ply)
    local female, russian = Voice.IsFemale(ply), Voice.IsRussian(ply)
    for index, set in ipairs(SETS) do
        if set.female == female and set.russian == russian then return index, set end
    end
end

local function Silent(ply, dmg)
    local kind = dmg:GetDamageType()
    if bit_band(kind, MELEE) ~= 0 then return true end
    return bit_band(kind, BULLET) ~= 0 and ply:LastHitGroup() == HITGROUP_HEAD
end

hook.Add("DoPlayerDeath", "IW4_DeathSound", function(ply, _, dmg)
    if not Voice.DeathSounds() or Silent(ply, dmg) then return end
    local index, set = DeathSet(ply)
    local count = #set.takes
    if count == 0 then return end
    local Footsteps = IW4.Footsteps
    Footsteps.Event(ply, Footsteps.EVENT.DEATH, (index - 1) * SET_STRIDE + set.takes[math_random(count)], true)
end)

hook.Add("PlayerDeathSound", "IW4_DeathSound", function()
    if Voice.DeathSounds() then return true end
end)
