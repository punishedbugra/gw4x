
local hudtype = "mw2"

CoDHUD = CoDHUD or {}
CoDHUD[hudtype] = CoDHUD[hudtype] or {}
CoDHUD.Factions = CoDHUD.Factions or {}
CoDHUD.Gamemodes = CoDHUD.Gamemodes or {}

-- [[ SPECIAL KILLFEED ICONS ]]
if CLIENT then
	killicon.Add("CoDHUD_MW2_Suicide", hudtype .. "/killfeed/death_suicide.png", Color(255, 255, 255, 0))
	killicon.Add("CoDHUD_MW2_Headshot", hudtype .. "/killfeed/death_headshot.png", Color(255, 255, 255, 0))
end

-- [[ SUSPENSE ]]
CoDHUD[hudtype].SuspenseTracks = {
    "music/mw2/ambient/hz_mp_suspense_arcadia_panic_LR.mp3",
    "music/mw2/ambient/hz_mp_suspense_clfhang_sat_bust_LR.mp3",
    "music/mw2/ambient/hz_mp_suspense_contg_stlth_short_LR.mp3",
    "music/mw2/ambient/hz_mp_suspense_gulag_intro_LR.mp3",
    "music/mw2/ambient/hz_mp_suspense_gulag_liftoff_LR.mp3",
    "music/mw2/ambient/hz_mp_suspense_state_basement_LR.mp3"
}

-- [[ FACTIONS ]]
CoDHUD.Factions[hudtype] = {
	["rangers"] = {
		name = "MW2_MP_US_ARMY_NAME",
		short = "MW2_MP_US_ARMY_SHORT_NAME",
		voicepath = "us/mp/us_1mc_",
		spawntheme = "us/hz_mp_usspawn_1.mp3",
		victorytheme = "us/hz_mp_usvictory_1.mp3",
		defeattheme = "us/hz_mp_usdefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_rangers.png",
		scoreIcon = hudtype .. "/factions/faction_128_rangers_fade.png",
		color = Color(100, 105, 80),
		killfeedcol = Color(100, 110, 120),
		glow = Color(240, 230, 190),
		order = 1
	},
	["taskforce141"] = {
		name = "MW2_MP_TASKFORCE_NAME",
		short = "MW2_MP_TASKFORCE_SHORT_NAME",
		voicepath = "uk/mp/uk_1mc_",
		spawntheme = "uk/hz_mp_ukspawn_1.mp3",
		victorytheme = "uk/hz_mp_ukvictory_1.mp3",
		defeattheme = "uk/hz_mp_ukdefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_taskforce141.png",
		scoreIcon = hudtype .. "/factions/faction_128_taskforce141_fade.png",
		color = Color(70, 80, 80),
		killfeedcol = Color(100, 110, 120),
		glow = Color(225, 225, 255),
		order = 2
	},
	["seals"] = {
		name = "MW2_MP_SEALS_UDT_NAME",
		short = "MW2_MP_SEALS_UDT_SHORT_NAME",
		voicepath = "ns/mp/ns_1mc_",
		spawntheme = "ns/hz_mp_nsspawn_1.mp3",
		victorytheme = "ns/hz_mp_nsvictory_1.mp3",
		defeattheme = "ns/hz_mp_nsdefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_seals.png",
		scoreIcon = hudtype .. "/factions/faction_128_seals_fade.png",
		color = Color(65, 90, 130),
		killfeedcol = Color(100, 110, 120),
		glow = Color(170, 170, 185),
		order = 3
	},
	["ussr"] = {
		name = "MW2_MP_SPETSNAZ_NAME",
		short = "MW2_MPUI_SPETSNAZ_SHORT",
		voicepath = "ru/mp/ru_1mc_",
		spawntheme = "ru/hz_mp_ruspawn_1.mp3",
		victorytheme = "ru/hz_mp_ruvictory_1.mp3",
		defeattheme = "ru/hz_mp_rudefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_ussr.png",
		scoreIcon = hudtype .. "/factions/faction_128_ussr_fade.png",
		color = Color(105, 40, 45),
		killfeedcol = Color(120, 110, 100),
		glow = Color(185, 140, 120),
		order = 4
	},
	["arab"] = {
		name = "MW2_MP_OPFOR_NAME",
		short = "MW2_MPUI_OPFOR_SHORT",
		voicepath = "ab/mp/ab_1mc_",
		spawntheme = "ab/hz_mp_abspawn_1.mp3",
		victorytheme = "ab/hz_mp_abvictory_1.mp3",
		defeattheme = "ab/hz_mp_abdefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_arab.png",
		scoreIcon = hudtype .. "/factions/faction_128_arab_fade.png",
		color = Color(105, 60, 45),
		killfeedcol = Color(120, 110, 100),
		glow = Color(220, 180, 150),
		order = 5
	},
	["militia"] = {
		name = "MW2_MP_MILITIA_NAME",
		short = "MW2_MP_MILITIA_SHORT_NAME",
		voicepath = "pg/mp/pg_1mc_",
		spawntheme = "pg/hz_mp_pgspawn_1.mp3",
		victorytheme = "pg/hz_mp_pgvictory_1.mp3",
		defeattheme = "pg/hz_mp_pgdefeat_1.mp3",
		spawnIcon = hudtype .. "/factions/faction_128_militia.png",
		scoreIcon = hudtype .. "/factions/faction_128_militia_fade.png",
		color = Color(100, 10, 15),
		killfeedcol = Color(120, 110, 100),
		glow = Color(150, 85, 85),
		order = 6
	},
}

-- [[ TEXT STRINGS & VOICE CALLOUTS ]]
CoDHUD[hudtype].TextStrings = {
	connected = "MW2_MP_CONNECTED",
	disconnected = "MW2_MP_DISCONNECTED",
	leftgame = "MW2_EXE_LEFTGAME",
	
	re = {
		draw = "MW2_MP_DRAW",
		win = "MW2_MP_VICTORY",
		lose = "MW2_MP_DEFEAT",
		result = {
			score = "MW2_MP_SCORE_LIMIT_REACHED",
			time = "MW2_MP_TIME_LIMIT_REACHED"
		}
	},
	scorebar = {
		tied = "MW2_MPUI_TIED_CAPS",
		winning = "MW2_MPUI_WINNING_CAPS",
		losing = "MW2_MPUI_LOSING_CAPS"
	},
}

CoDHUD[hudtype].VoiceCallouts = {
	winningmusic = "music/mw2/hz_mp_opfor_victory.mp3",
	losingmusic = "music/mw2/hz_mp_time_out_losing.mp3",
	timeoutwinning = "music/mw2/hz_mp_time_out_winning.mp3",
	timeoutlosing = "music/mw2/hz_mp_time_out_losing.mp3",
	drawmusic = "music/mw2/hz_mp_defeat_01.mp3",

	winningfight = "winning",
	losingfight = "losing",
	lowtime = "timesup",
	timeoutwinningvoice = "winning_fight_",
	timeoutlosingvoice = "losing_fight_",
	
	leadtaken = "lead_taken",
	leadlost = "lead_lost",
	leadtied = "tied",
	
	missionwin = "mission_success",
	missionlose = "mission_fail",
	missiondraw = "draw",
}

CoDHUD[hudtype].Timer = {
	sound = "codhud/hud/ui_mp_countdown_v1.mp3",
	timings = {
		[30] = 2,
		[10] = 1
	}
}

-- [[ GAMEMODES ]]
CoDHUD.Gamemodes[hudtype] = {
	{ "#MW2_MPUI_WAR", "war" },
	{ "#MW2_MPUI_DEATHMATCH", "dm" },
	{ "#MW2_MPUI_DOMINATION", "dom" },
	{ "#MW2_MPUI_SEARCH_AND_DESTROY", "sd" },
	{ "#MW2_MPUI_SABOTAGE", "sab" },
	{ "#MW2_MPUI_CAPTURE_THE_FLAG", "ctf" },
	{ "#MW2_MPUI_HEADQUARTERS", "hq" },
	{ "#MW2_MPUI_ONE_FLAG", "oneflag" },
	{ "#MW2_MPUI_ARENA", "arena" },
	{ "#MW2_MPUI_DD", "dd" },
	{ "#MW2_MPUI_GTNW", "gtnw" },
}

CoDHUD.Gamemodes[hudtype].Names = {
    war = "MW2_MPUI_WAR",
    dm  = "MW2_MPUI_DEATHMATCH",
}

CoDHUD.Gamemodes[hudtype].Hints = {
    ["war"] = "MW2_MP_OBJ_WAR_HINT", -- TDM
    ["dm"] = "MW2_MP_OBJ_DM_HINT", -- FFA
    ["dom"] = "MW2_OBJECTIVES_DOM_HINT", -- Domination
    ["sd"] = "MW2_OBJECTIVES_SD_ATTACKER_HINT", -- Search & Destroy
    ["sab"] = "MW2_OBJECTIVES_SAB_HINT", -- Sabotage
    ["ctf"] = "MW2_OBJECTIVES_CTF_HINT", -- Capture the Flag
    ["hq"] = "MW2_OBJECTIVES_KOTH_HINT", -- Headquarters
    ["oneflag"] = "MW2_OBJECTIVES_ONE_FLAG_ATTACKER_HINT", -- One Flag CTF
    ["arena"] = "MW2_OBJECTIVES_ARENA_HINT", -- Arena
    ["dd"] = "MW2_OBJECTIVES_SD_ATTACKER_HINT", -- Demolition
    ["gtnw"] = "MW2_OBJECTIVES_GTNW_HINT", -- Global Thermonuclear War
}

CoDHUD.Gamemodes[hudtype].Callouts = {
    ["war"] = "team_deathmtch",
    ["dm"] = "freeforall",
    ["dom"] = "domination",
    ["sd"] = "searchdestroy",
    ["sab"] = "sabotage",
    ["ctf"] = "captureflag",
    ["hq"] = "headquarters",
    ["oneflag"] = "one_flag",
    ["arena"] = "arena",
    ["dd"] = "demolition",
    ["gtnw"] = "gtw",
}

CoDHUD.Gamemodes[hudtype].Boosts = {
    ["war"] = "boost",
    ["dm"] = "boost",
    ["dom"] = "capture_obj",
    ["sd"] = "objs_destroy",
    ["sab"] = "obj_destroy",
    ["ctf"] = "capture_obj",
    ["hq"] = "capture_obj",
    ["oneflag"] = "capture_obj",
    ["arena"] = "boost",
    ["dd"] = "objs_destroy",
    ["gtnw"] = "capture_obj",
}

-- [[ HELPERS ]]
local function DrawSqueezedScore(val, x, y, alpha)
	local textCol   = Color(255, 255, 50, alpha)
	local shadowCol = Color(0, 0, 0, alpha * 0.8)
	local s_val     = tostring(val)
	local partPlus  = "+"

	surface.SetFont("MW2_Score_Plus")
	local wP  = surface.GetTextSize(partPlus)
	local gapPlus = CoDHUD_SX(-6)

	surface.SetFont("MW2_Score_Main")

	local totalW = wP + gapPlus
	for i = 1, #s_val do
		local char = s_val:sub(i, i)
		local w    = surface.GetTextSize(char)
		totalW = totalW + w
		if i < #s_val then
			local gap = (char == "1") and CoDHUD_SX(-11) or CoDHUD_SX(-5)
			totalW = totalW + gap
		end
	end

	local curX = x - (totalW / 2)

	local function DrawComponent(txt, font, px, py)
		draw.SimpleTextOutlined(txt, font, px, py, textCol, 0, 1, 0, shadowCol)
		surface.SetFont(font)
		local w = surface.GetTextSize(txt)
		return w
	end

	local runX = curX
	runX = runX + DrawComponent(partPlus, "MW2_Score_Plus", runX, y) + gapPlus

	for i = 1, #s_val do
		local char = s_val:sub(i, i)
		local w    = DrawComponent(char, "MW2_Score_Main", runX, y)
		if i < #s_val then
			local gap = (char == "1") and CoDHUD_SX(-11) or CoDHUD_SX(-5)
			runX = runX + w + gap
		end
	end
end

local function DrawSqueezedText(text, font, x, y, color, squeeze, squeezeOne, align, squeezeOneBefore, outlineW, outlineCol)
    local str = tostring(text)
    surface.SetFont(font)
    local widths = {}

    local totalW = 0
    for i = 1, #str do
        local char     = str:sub(i, i)
        local nextChar = str:sub(i + 1, i + 1)
        local w = widths[char] or surface.GetTextSize(char)
        if not w then return end
        widths[char] = w
        totalW = totalW + w
        if i < #str then
            local gap = (char == "1") and squeezeOne or (nextChar == "1" and squeezeOneBefore or squeeze)
            totalW = totalW + gap
        end
    end

    local runX = (align == 1) and (x - totalW/2) or (align == 2 and x or x - totalW)

    for i = 1, #str do
        local char     = str:sub(i, i)
        local nextChar = str:sub(i + 1, i + 1)
        local o        = outlineW or 0
        local outlineCol = outlineCol or Color(0, 0, 0, color.a)

		draw.SimpleTextOutlined( char, font, runX, y, color, 0, 0, o, outlineCol )

        local w = widths[char]
        if i < #str then
            local gap = (char == "1") and squeezeOne or (nextChar == "1" and squeezeOneBefore or squeeze)
            runX = runX + w + gap
        end
    end
end

-- [[ HUD ELEMENTS ]]
CoDHUD[hudtype].MedalsBlockChallenges = true   -- medals pause challenges

CoDHUD[hudtype].LevelData = {
	nameprefix = "MW2_",
	materialpath = "mw2/ranks/cardicon_", -- For icons; followed by the "rank icon" path.
}

CoDHUD[hudtype].Levels = {
	-- [Rank] = { Data Name, XP Needed, XP Required for Next, Rank Name, Rank Icon, Max XP (for that level) }
	
    [1] = { "pvt1", 0, 500, "RANK_PVT_FULL", "rank_pvt1", 500 },
	[2] = { "pvt2", 500, 1200, "RANK_PVT_FULL2", "rank_pvt1", 1700 },
	[3] = { "pvt3", 1700, 1900, "RANK_PVT_FULL3", "rank_pvt1", 3600 },
	[4] = { "pfc1", 3600, 2600, "RANK_PFC_FULL", "rank_pfc1", 6200 },
	[5] = { "pfc2", 6200, 3300, "RANK_PFC_FULL2", "rank_pfc1", 9500 },
	[6] = { "pfc3", 9500, 4000, "RANK_PFC_FULL3", "rank_pfc1", 13500 },
	[7] = { "spc1", 13500, 4700, "RANK_SPC_FULL", "rank_spc1", 18200 },
	[8] = { "spc2", 18200, 5400, "RANK_SPC_FULL2", "rank_spc1", 23600 },
	[9] = { "spc3", 23600, 6100, "RANK_SPC_FULL3", "rank_spc1", 29700 },
	[10] = { "cpl1", 29700, 6800, "RANK_CPL_FULL", "rank_cpl1", 36500 },
	[11] = { "cpl2", 36500, 7800, "RANK_CPL_FULL2", "rank_cpl1", 44300 },
	[12] = { "cpl3", 44300, 8800, "RANK_CPL_FULL3", "rank_cpl1", 53100 },
	[13] = { "sgt1", 53100, 9800, "RANK_SGT_FULL", "rank_sgt1", 62900 },
	[14] = { "sgt2", 62900, 10800, "RANK_SGT_FULL2", "rank_sgt1", 73700 },
	[15] = { "sgt3", 73700, 11800, "RANK_SGT_FULL3", "rank_sgt1", 85500 },
	[16] = { "ssgt1", 85500, 12800, "RANK_SSGT_FULL", "rank_ssgt1", 98300 },
	[17] = { "ssgt2", 98300, 13800, "RANK_SSGT_FULL2", "rank_ssgt1", 112100 },
	[18] = { "ssgt3", 112100, 14800, "RANK_SSGT_FULL3", "rank_ssgt1", 126900 },
	[19] = { "sfc1", 126900, 15800, "RANK_SFC_FULL", "rank_sgtfc1", 142700 },
	[20] = { "sfc2", 142700, 16800, "RANK_SFC_FULL2", "rank_sgtfc1", 159500 },
	[21] = { "sfc3", 159500, 17800, "RANK_SFC_FULL3", "rank_sgtfc1", 177300 },
	[22] = { "msgt1", 177300, 18800, "RANK_MSGT_FULL", "rank_msgt1", 196100 },
	[23] = { "msgt2", 196100, 19800, "RANK_MSGT_FULL2", "rank_msgt1", 215900 },
	[24] = { "msgt3", 215900, 20800, "RANK_MSGT_FULL3", "rank_msgt1", 236700 },
	[25] = { "1stsgt1", 236700, 21800, "RANK_1STSGT_FULL", "rank_sgtfc1", 258500 },
	[26] = { "1stsgt2", 258500, 22800, "RANK_1STSGT_FULL2", "rank_sgtfc1", 281300 },
	[27] = { "1stsgt3", 281300, 23800, "RANK_1STSGT_FULL3", "rank_sgtfc1", 305100 },
	[28] = { "sgtmaj1", 305100, 24800, "RANK_SGTMAJ_FULL", "rank_sgtmaj1", 329900 },
	[29] = { "sgtmaj2", 329900, 25800, "RANK_SGTMAJ_FULL2", "rank_sgtmaj1", 355700 },
	[30] = { "sgtmaj3", 355700, 27000, "RANK_SGTMAJ_FULL3", "rank_sgtmaj1", 382700 },
	[31] = { "csm1", 382700, 28200, "RANK_CSM_FULL", "rank_cmdsgtmaj1", 410900 },
	[32] = { "csm2", 410900, 29400, "RANK_CSM_FULL2", "rank_cmdsgtmaj1", 440300 },
	[33] = { "csm3", 440300, 30600, "RANK_CSM_FULL3", "rank_cmdsgtmaj1", 470900 },
	[34] = { "2ndlt1", 470900, 31800, "RANK_2NDLT_FULL", "rank_2ndlt1", 502700 },
	[35] = { "2ndlt2", 502700, 33000, "RANK_2NDLT_FULL2", "rank_2ndlt1", 535700 },
	[36] = { "2ndlt3", 535700, 34200, "RANK_2NDLT_FULL3", "rank_2ndlt1", 569900 },
	[37] = { "1stlt1", 569900, 35400, "RANK_1STLT_FULL", "rank_1stlt1", 605300 },
	[38] = { "1stlt2", 605300, 36600, "RANK_1STLT_FULL2", "rank_1stlt1", 641900 },
	[39] = { "1stlt3", 641900, 37800, "RANK_1STLT_FULL3", "rank_1stlt1", 679700 },
	[40] = { "capt1", 679700, 39000, "RANK_CAPT_FULL", "rank_capt1", 718700 },
	[41] = { "capt2", 718700, 40200, "RANK_CAPT_FULL2", "rank_capt1", 758900 },
	[42] = { "capt3", 758900, 41400, "RANK_CAPT_FULL3", "rank_capt1", 800300 },
	[43] = { "maj1", 800300, 42600, "RANK_MAJ_FULL", "rank_maj1", 842900 },
	[44] = { "maj2", 842900, 43800, "RANK_MAJ_FULL2", "rank_maj1", 886700 },
	[45] = { "maj3", 886700, 45000, "RANK_MAJ_FULL3", "rank_maj1", 931700 },
	[46] = { "ltcol1", 931700, 46200, "RANK_LTCOL_FULL", "rank_ltcol1", 977900 },
	[47] = { "ltcol2", 977900, 47400, "RANK_LTCOL_FULL2", "rank_ltcol1", 1025300 },
	[48] = { "ltcol3", 1025300, 48600, "RANK_LTCOL_FULL3", "rank_ltcol1", 1073900 },
	[49] = { "ltcol4", 1073900, 49800, "RANK_LTCOL_FULL4", "rank_ltcol1", 1123700 },
	[50] = { "col1", 1123700, 51300, "RANK_COL_FULL", "rank_col1", 1175000 },
	[51] = { "col2", 1175000, 52800, "RANK_COL_FULL2", "rank_col1", 1227800 },
	[52] = { "col3", 1227800, 54300, "RANK_COL_FULL3", "rank_col1", 1282100 },
	[53] = { "col4", 1282100, 55800, "RANK_COL_FULL4", "rank_col1", 1337900 },
	[54] = { "bgen1", 1337900, 57300, "RANK_BGEN_FULL", "rank_bgen1", 1395200 },
	[55] = { "bgen2", 1395200, 58800, "RANK_BGEN_FULL2", "rank_bgen1", 1454000 },
	[56] = { "bgen3", 1454000, 60300, "RANK_BGEN_FULL3", "rank_bgen1", 1514300 },
	[57] = { "bgen4", 1514300, 61800, "RANK_BGEN_FULL4", "rank_bgen1", 1576100 },
	[58] = { "majgen1", 1576100, 63300, "RANK_MAJGEN_FULL", "rank_majgen1", 1639400 },
	[59] = { "majgen2", 1639400, 64800, "RANK_MAJGEN_FULL2", "rank_majgen1", 1704200 },
	[60] = { "majgen3", 1704200, 66300, "RANK_MAJGEN_FULL3", "rank_majgen1", 1770500 },
	[61] = { "majgen4", 1770500, 67800, "RANK_MAJGEN_FULL4", "rank_majgen1", 1838300 },
	[62] = { "ltgen1", 1838300, 69300, "RANK_LTGEN_FULL", "rank_ltgen1", 1907600 },
	[63] = { "ltgen2", 1907600, 70800, "RANK_LTGEN_FULL2", "rank_ltgen1", 1978400 },
	[64] = { "ltgen3", 1978400, 72300, "RANK_LTGEN_FULL3", "rank_ltgen1", 2050700 },
	[65] = { "ltgen4", 2050700, 73800, "RANK_LTGEN_FULL4", "rank_ltgen1", 2124500 },
	[66] = { "gen1", 2124500, 75300, "RANK_GEN_FULL", "rank_gen1", 2199800 },
	[67] = { "gen2", 2199800, 76800, "RANK_GEN_FULL2", "rank_gen1", 2276600 },
	[68] = { "gen3", 2276600, 78300, "RANK_GEN_FULL3", "rank_gen1", 2354900 },
	[69] = { "gen4", 2354900, 79800, "RANK_GEN_FULL4", "rank_gen1", 2434700 },
	[70] = { "comm1", 2434700, 81300, "RANK_COMM_FULL", "rank_comm", 2516000 }
}

CoDHUD[hudtype].LevelIcons = {}

for k, v in pairs(CoDHUD[hudtype].Levels) do
	CoDHUD[hudtype].LevelIcons[k] = Material(CoDHUD[hudtype].LevelData.materialpath .. v[5] .. ".png", "smooth")
end

-- Prestige 1-10 replace the rank insignia at every level (MW2 rank_prestigeN uses cardicon_prestige_N).
CoDHUD[hudtype].PrestigeIcons = {}
for i = 1, 10 do
	CoDHUD[hudtype].PrestigeIcons[i] = Material(CoDHUD[hudtype].LevelData.materialpath .. "prestige_" .. i .. ".png", "smooth")
end
function CoDHUD.RankIcon(level, prestige)
	local hud = CoDHUD.mw2
	if not hud then return end
	prestige = math.Clamp(math.floor(tonumber(prestige) or 0), 0, 10)
	return prestige > 0 and hud.PrestigeIcons[prestige] or hud.LevelIcons[level]
end

local function levelup( ... )
    local rank = select(1, ...)
    local level = select(2, ...)
    local logo = select(3, ...)

    CoDHUD_HeaderQueue.Push({
        text = language.GetPhrase("MW2_RANK_PROMOTED") .. "\n" .. rank,
        x = ScrW() * 0.5,
        y = CoDHUD_SY(125),
        color = Color(0,220,80),
		sfx = "codhud/hud/mp_levelup_final_2.mp3",
        fonts = {
            pri = "MW2_ChalHeader_Pri",
            sec = "MW2_ChalHeader_Sec",
            shd = "MW2_ChalHeader_Shd",
            sub = "MW2_ChalSub"
        },

		iconY = CoDHUD_SY(180),
		iconSize = CoDHUD_S(134),
		icon = logo
    })
end
CoDHUD[hudtype].Levelup = levelup

local function challengecomplete( ... )
    local header = select(1, ...)
    local level = select(2, ...)
    local sub = select(3, ...)
	local subval = select(4, ...)
    local align = select(5, ...)
	
	local function ResolvePrefix(prefix, text)
		if not prefix or prefix == "" then return text end
		
		if string.find(text, " ") then
			return language.GetPhrase(text)
		end
		
		if subval then
			return string.format( language.GetPhrase(prefix .. text), subval )
		else
			return language.GetPhrase(prefix .. text)
		end
	end
	
    CoDHUD_HeaderQueue.Push({
        text = CoDHUD_ChallengeTitle(header, level),
        subtext = (sub and sub ~= "") and ResolvePrefix("MW2_CHALLENGE_", sub) or nil,
        x = ScrW() * 0.5,
        y = CoDHUD_SY(205),
        color = Color(0,220,80),
		sfx = "codhud/hud/mp_challengecomplete_metal_2.mp3",
        fonts = {
            pri = "MW2_ChalHeader_Pri",
            sec = "MW2_ChalHeader_Sec",
            shd = "MW2_ChalHeader_Shd",
            sub = "MW2_ChalSub"
        },
		align = align or nil
    })
end
CoDHUD[hudtype].ChallengeComplete = challengecomplete

local function rs_obj( ... )
	local text = select(1, ...)

	CoDHUD_HeaderQueue.Push({
		text = language.GetPhrase(text),
		x = ScrW() * 0.5,
		y = CoDHUD_SY(205),
		color = Color(0, 220, 80),
		fonts = {
			pri = "MW2_RS_O_Pri",
			sec = "MW2_RS_O_Sec",
			shd = "MW2_RS_O_Shd"
		}
	})
end
CoDHUD[hudtype].RoundStartObjective = rs_obj

local function rs_title( ... )
	local text = select(1, ...)
	local glow = select(2, ...)
	local logo = select(3, ...)

	CoDHUD_HeaderQueue.Push({
		text = language.GetPhrase(text),
		x = ScrW() * 0.5,
		y = CoDHUD_SY(150),
		color = glow,

		iconY = CoDHUD_SY(180),
		iconSize = CoDHUD_S(134),

		fonts = {
			pri = "MW2_RS_H_Pri",
			sec = "MW2_RS_H_Sec",
			shd = "MW2_RS_H_Shd"
		},

		icon = logo
	})
end
CoDHUD[hudtype].RoundStart = rs_title

local function rs_timer( ... )
	local disp = select(1, ...)
	
	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

    local tx  = ScrW() * 0.5
    local ty  = ScrH() * 0.5
    local syo = CoDHUD_SY(-85)

	if disp ~= rs_last_dig then
		rs_last_dig  = disp
		rs_dig_scale = 1.8
	end
	rs_dig_scale = math.Approach(rs_dig_scale, 1, FrameTime() * 6)

	if disp<0 then
		draw.SimpleTextOutlined("#GW4X_WAITING_TEAMS","MW2_RS_S_Pri",tx,ty+syo,color_white,1,1,outlined and 1 or 0,Color(0,0,0))
	elseif disp > 0 then
		local tMat = Matrix()
		tMat:Translate(Vector(tx, ty, 0))
		tMat:Scale(Vector(rs_dig_scale, rs_dig_scale, 1))
		tMat:Translate(Vector(-tx, -ty, 0))

		cam.PushModelMatrix(tMat)
			draw.SimpleTextOutlined( disp, "MW2_RS_Timer", tx, ty, Color(255,255,100), 1, 1, outlined and 1 or 0, Color(0,0,0) )
		cam.PopModelMatrix()

		draw.SimpleTextOutlined( "#MW2_MP_MATCH_STARTING_IN", "MW2_RS_S_Pri", tx, ty + syo, Color(255,255,255), 1, 1, outlined and 1 or 0, Color(0,0,0) )
	end
end
CoDHUD[hudtype].RoundStartTimer = rs_timer

local function re_teams( ... )
    local teams = select(1, ...)
    local ws_result = select(2, ...)
    local ws_limit = select(3, ...)
    local re_result_glow = select(4, ...)
    local CFG = select(5, ...)
    local dmScore = select(6, ...)

    local multiplier = 100

    -- Apply visual scaling only
    local scaledTeams = {}
    for k, v in ipairs(teams) do
        scaledTeams[k] = {
            fac = v.fac,
            score = (v.score or 0) * multiplier
        }
    end

    -- Teams
    CoDHUD_HeaderQueue.Push({
        teams = scaledTeams,
		dmscore = dmScore,
        x = ScrW() * 0.5,
        y = CoDHUD_SY(400),
        multiple = true,
        persist = true,
        endTime = CFG.SCOREBOARD_DELAY,

        iconSize = CoDHUD_S(184),
        iconGap  = CoDHUD_S(80),
        scoreY = CoDHUD_SY(620),

        fonts = {
            pri = "MW2_RE_Sc_Pri",
            sec = "MW2_RE_Sc_Sec",
            shd = "MW2_RE_Sc_Shd",
        }
    })

	-- Text
	CoDHUD_HeaderQueue.Push({
		text = ws_result,
		x = ScrW() * 0.5,
		y = CoDHUD_SY(240),
		color = re_result_glow,
		multiple = true,
		skipErase = true,
		persist = true,
		endTime = CFG.SCOREBOARD_DELAY,
		fonts = {
			pri = "MW2_RE_Re_Pri",
			sec = "MW2_RE_Re_Sec",
			shd = "MW2_RE_Re_Shd",
			sub = "MW2_ChalSub"
		}
	})

	CoDHUD_HeaderQueue.Push({
		text = ws_limit,
		x = ScrW() * 0.5,
		y = CoDHUD_SY(330),
		color = Color(135, 135, 180),
		multiple = true,
		skipErase = true,
		persist = true,
		endTime = CFG.SCOREBOARD_DELAY,
		fonts = {
			pri = "MW2_RE_Li_Pri",
			sec = "MW2_RE_Li_Sec",
			shd = "MW2_RE_Li_Shd",
		}
	})

end
CoDHUD[hudtype].RoundEnd = re_teams

local function re_bonus( ... )
	local re_lock_time = select(1, ...)
	local re_match_bonus = select(2, ...)

	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

    local el = CurTime() - re_lock_time
    if el < 0 then return end
    if el >= 6.0 then return end

    local iconAlpha = math.floor(math.Clamp(el / 1.0, 0, 1) * 255)

	draw.SimpleTextOutlined( string.format( language.GetPhrase("MW2_MP_MATCH_BONUS_IS"), tostring(re_match_bonus) ), "MW2_RE_Bonus", ScrW() * 0.5, CoDHUD_SY(720), Color(240, 250, 110, iconAlpha), 1, 1, outlined and 1 or 0, Color(0,0,0, iconAlpha) )
end
CoDHUD[hudtype].RoundEndBonus = re_bonus

local hitFeedback = {
 [0] = Material("iw4/hud/damage_feedback.png", "smooth"),
 [1] = Material("iw4/hud/damage_feedback_blastshield.png", "smooth"),
 [2] = Material("iw4/hud/damage_feedback_endgame.png", "smooth")
}
local function hitmarker(hitTime, feedback)
	local ct = CurTime()
	local cx, cy = ScrW() / 2, ScrH() / 2

	local fade = math.Clamp(hitTime - ct, 0, 1) * 255
	surface.SetMaterial(hitFeedback[feedback] or hitFeedback[0])
	surface.SetDrawColor(255, 255, 255, fade)
	local sx, sy = math.min(ScrW(), ScrH() * 4 / 3) / 640, ScrH() / 480
	surface.DrawTexturedRect(cx - 12*sx, cy - 12*sy, 24*sx, 48*sy)
end
CoDHUD[hudtype].Hitmarker = hitmarker

local function xp( ... )
	local animtime = select(1, ...)
	local scoreTime = select(2, ...)
	local finalAlpha = select(3, ...)
	local scoreScale = select(4, ...)
	local currentPulseAlpha = select(5, ...)
	local scoreVal = select(6, ...)
	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()
	local cx, cy = ScrW() / 2, ScrH() / 2
	local drawAlpha = (currentPulseAlpha / 255) * finalAlpha
	local drawY     = cy - CoDHUD_SY(140)
	local mat = Matrix()
	mat:Translate(Vector(cx, drawY, 0))
	mat:Scale(Vector(scoreScale, scoreScale, 1))
	mat:Translate(Vector(-cx, -drawY, 0))
	cam.PushModelMatrix(mat)
	DrawSqueezedScore(scoreVal, cx, drawY, drawAlpha)
	cam.PopModelMatrix()
end
CoDHUD[hudtype].XP = xp

local xpmats = {
	fill = Material(hudtype .. "/hud/720_xpbar_white.png", "mips smooth"),
	empty = Material(hudtype .. "/hud/720_xpbar_empty.png", "mips smooth"),
	outline = Material(hudtype .. "/hud/720_xpbar_outline.png", "mips smooth"),
	shadow = Material(hudtype .. "/hud/720_xpbar_shadow.png", "mips smooth")
}

local function xpbar( ... )
	local xp = select(1, ...)
	local nextXP = select(2, ...)
	local progress = select(3, ...)
	local levelProgressXP = select(4, ...)
	local levelRequiredXP = select(5, ...)
	surface.SetDrawColor(255, 255, 255)

	local y, h = 15, 16

	surface.SetMaterial(xpmats.empty)
	surface.DrawTexturedRect(0, ScrH() - CoDHUD_SY(y), ScrW(), CoDHUD_SY(h))

	surface.SetMaterial(xpmats.outline)
	surface.DrawTexturedRect(0, ScrH() - CoDHUD_SY(y), ScrW(), CoDHUD_SY(h))

	surface.SetMaterial(xpmats.shadow)
	surface.DrawTexturedRect(0, ScrH() - CoDHUD_SY(y), ScrW(), CoDHUD_SY(h))

	local clampedProgress = math.Clamp(progress, 0, 1)
	local fillWidth = ScrW() * clampedProgress

	if fillWidth > 0 then
		local barTop = ScrH() - CoDHUD_SY(y)
		local barBottom = barTop + CoDHUD_SY(h)
		local slantOffset = 10
		local steps = 50
		
		local lR, lG, lB = 110, 100, 40
		local rR, rG, rB = 255, 210, 40
		local a = 200

		surface.SetMaterial(xpmats.fill)

		for i = 1, steps do
			local f1 = (i - 1) / steps
			local f2 = i / steps

			local x1 = fillWidth * f1
			local x2 = fillWidth * f2

			local cR = lR + (rR - lR) * f1
			local cG = lG + (rG - lG) * f1
			local cB = lB + (rB - lB) * f1

			surface.SetDrawColor(cR, cG, cB, a)

			local tOff2 = (i == steps) and slantOffset or 0
			local bOff2 = (i == steps) and -slantOffset or 0

			local px1_top = x1
			local px2_top = x2 + tOff2
			local px2_bot = x2 + bOff2
			local px1_bot = x1

			local poly = {
				{ x = px1_top, y = barTop,    u = px1_top / ScrW(), v = 0 },
				{ x = px2_top, y = barTop,    u = px2_top / ScrW(), v = 0 },
				{ x = px2_bot, y = barBottom, u = px2_bot / ScrW(), v = 1 },
				{ x = px1_bot, y = barBottom, u = px1_bot / ScrW(), v = 1 },
			}
			
			surface.DrawPoly(poly)
		end
	end
end
CoDHUD[hudtype].XPBar = xpbar

local matDamage = CLIENT and Material(hudtype .. "/icons/hit_direction.png", "mips smooth")
local function dmg_dir( ... )
	local attackers = select(1, ...)
	local ply = select(2, ...)

    local cx, cy = ScrW() / 2, ScrH() / 2

	for i = #attackers, 1, -1 do
		local v = attackers[i]

		-- Fade Logic
		if CurTime() > v.time - 1 then 
			v.alpha = math.Approach(v.alpha, 0, FrameTime() * 400)
			if v.alpha <= 0 then table.remove(attackers, i) continue end
		end

		-- Live Tracking: If they are still alive, grab their new position
		local targetWorldPos = v.trackPos
		-- if IsValid(v.ent) then -- Re-apply stability offset
			-- targetWorldPos = v.ent:GetPos() + (ply:GetPos() - v.ent:GetPos()) * -33000
		-- end

		-- === DIRECTION MATH (Grenade Pointer Logic) ===
		-- 1. Get relative position
		local localPos = ply:WorldToLocal(targetWorldPos)
		
		-- 2. Calculate Angle (Inverting Y for screen space)
		local dirVecX = localPos.x
		local dirVecY = -localPos.y 
		local screenAngleRad = math.atan2(dirVecX, dirVecY)

		-- 3. Position on Orbit
		local orbitRadius = 280
		local px = cx + math.cos(screenAngleRad) * orbitRadius
		local py = cy - math.sin(screenAngleRad) * orbitRadius

		-- 4. Rotate Texture (Angle + 270 degrees)
		local rotation = math.deg(screenAngleRad) + 270

		surface.SetMaterial(matDamage)
		surface.SetDrawColor(255, 255, 255, v.alpha)
		surface.DrawTexturedRectRotated(px, py, 180, 90, rotation)
	end
end
CoDHUD[hudtype].DamageDirection = dmg_dir

local matIcon = CLIENT and Material(hudtype .. "/icons/grenadeicon_white.png", "mips smooth")
local matPointer = CLIENT and Material(hudtype .. "/icons/grenadepointer_white.png", "mips smooth")
local function grenade_dir( ... )
	local showIcon = select(1, ...)
	local nearEnts = select(2, ...)
	local ply = select(3, ...)

    local cx, cy = ScrW() / 2, ScrH() / 2

		
    for _, ent in ipairs(nearEnts) do
        if not CoDHUD_IsGrenade(ent) then continue end
        if GW4X.Grenades and GW4X.Grenades.IsFrag(ent)then continue end

        -- 1. LOCALIZED COORDINATES
        local localPos = ply:WorldToLocal(ent:GetPos())
        local dirVecX = localPos.x
        local dirVecY = -localPos.y 
        
        -- 2. CALC ANGLE
        local screenAngleRad = math.atan2(dirVecX, dirVecY)
        local screenAngleDeg = math.deg(screenAngleRad)

        -- 3. POSITIONING
        local ringRadius = 150
        local px = cx + math.cos(screenAngleRad) * ringRadius
        local py = cy - math.sin(screenAngleRad) * ringRadius

        -- 4. POINTER POSITION
        local pointerRadius = ringRadius + 40
        local ptrX = cx + math.cos(screenAngleRad) * pointerRadius
        local ptrY = cy - math.sin(screenAngleRad) * pointerRadius

        surface.SetDrawColor(255, 255, 255, 255)

        -- 5. DRAW THE POINTER
        if matPointer and not matPointer:IsError() then
            surface.SetMaterial(matPointer)
            surface.DrawTexturedRectRotated(ptrX, ptrY, 70, 35, screenAngleDeg + 270)
        end

        -- 6. DRAW THE ICON
        if showIcon then
            if matIcon and not matIcon:IsError() then
                surface.SetMaterial(matIcon)
                surface.DrawTexturedRectRotated(px, py, 50, 50, 0)
            end
        end
    end
end
CoDHUD[hudtype].GrenadeIndicator = grenade_dir

local function killfeed( ... )
	local KillFeed = select(1, ...)
	
    -- Animation Settings
    ANIM_TIME = 0.25
    ANIM_RISE = 15

    local cx, cy = ScrW() / 2, ScrH() / 2
	local ct = CurTime()

	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

    local xPos = CoDHUD_S(10)
    local yPos = CoDHUD_S(210)
    local spacing = CoDHUD_S(36)
    local iconW = CoDHUD_S(32)
    local iconH = CoDHUD_S(32)
    local iconOffY = CoDHUD_S(0)
    local gap_name = CoDHUD_S(10)
    local gap_icon = CoDHUD_S(5)
    local gap_extra = CoDHUD_S(25)

    local baseY = ScrH() - yPos

    for i = #KillFeed, 1, -1 do
        local data = KillFeed[i]
        local age = ct - data.spawnTime
        local timeLeft = data.dieTime - ct

		local ICON_BOX_W = iconW
		local ICON_BOX_H = iconH

        if timeLeft <= 0 then
            table.remove(KillFeed, i)
            continue
        end

        -- Calculate Animation and Fading
        local animProgress = math.Clamp(age / ANIM_TIME, 0, 1)
        local fadeFactor = 1

        if age < ANIM_TIME then
            -- Fade in from below
            fadeFactor = animProgress
        elseif timeLeft < 1 then
            -- Fade out (standard)
            fadeFactor = math.Clamp(timeLeft, 0, 1)
        end

        -- Vertical Offset Logic: Start lower and rise up
        local yOffset = (1 - animProgress) * CoDHUD_S(ANIM_RISE)
		local currentY = baseY - ((#KillFeed - i) * spacing) + yOffset
		
        local x = xPos
        local finalTxtAlpha = 155 * fadeFactor

        surface.SetFont("MW2_KillfeedFont")

		local attackerEnt = data.attackerEnt
		local victimEnt = data.victimEnt

		local aColBase = CoDHUD_GetFactionColor(attackerEnt)
		local vColBase = CoDHUD_GetFactionColor(victimEnt)

		local aCol = Color(aColBase.r, aColBase.g, aColBase.b, finalTxtAlpha)
		local vCol = Color(vColBase.r, vColBase.g, vColBase.b, finalTxtAlpha)

        if data.type == "kill" then
			local ICON_BOX_W = iconW
			local ICON_BOX_H = iconH

			local cls = data.isHeadshot and "CoDHUD_MW2_Headshot" or data.weaponClass or "default"
			local w, h = killicon.GetSize(cls)

			if not w or w <= 0 then w = ICON_BOX_W end
			if not h or h <= 0 then h = ICON_BOX_H end

			local gap = CoDHUD_S(10)

			-- 1. Attacker
			if data.attackerName != "" then
				draw.SimpleText(data.attackerName, "MW2_KillfeedFont", x, currentY, aCol)

				local tw, _ = surface.GetTextSize(data.attackerName)
				x = x + tw
			end

			-- 2. Icon
			local iconY = currentY + (ICON_BOX_H - h) * 0.5

			local alpha = math.min(165 * fadeFactor, 255)

			local offsetX = CoDHUD_S(0)
			local offsetY = CoDHUD_S(-15)

			if cls == "CoDHUD_MW2_Headshot" then
				offsetY = CoDHUD_S(-2)
			end

			-- surface.SetDrawColor(255,255,255,alpha)
			-- surface.DrawRect(x + gap + offsetX, iconY + (h * 0.33) + offsetY, w, h)
			
			CoDHUD.DrawKillfeedIcon(x + gap + offsetX, iconY + (h * 0.33) + offsetY, cls, alpha, w)

			x = x + w + (gap * 2)

			-- 3. Victim
			draw.SimpleText(data.victimName, "MW2_KillfeedFont", x, currentY, vCol)
        else
            draw.SimpleText(data.msg, "MW2_KillfeedFont", x, currentY, Color(255, 255, 255, finalTxtAlpha))
        end
    end
end
CoDHUD[hudtype].Killfeed = killfeed

local function medals( ... )
	local speedMul = select(1, ...)
	local activeMedal = select(2, ...)
	local age = (CurTime() - activeMedal.start) / speedMul

	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()
    local cx, cy = ScrW() / 2, ScrH() / 2
    local MEDAL_DURATION = 1.25
    local FADE_IN_TIME   = 0.125
    local EXIT_DURATION  = 0.125
    local FADE_OUT_START = MEDAL_DURATION - EXIT_DURATION

    local COL_POINTS = Color(255, 255, 50)

    local MEDAL_CFG = {
        X_OFFSET = 0,    -- Horizontal offset from center
        Y_OFFSET = -250, -- Vertical offset (Match this with cl_mw2_challenge.lua)
    }

	if age > MEDAL_DURATION then
		return true
	end

	-- VISUALS
	local alpha = 255
	local scale = 1

	if age < FADE_IN_TIME then
		local progress = age / FADE_IN_TIME
		alpha = progress * 255
		scale = Lerp(progress, 3.5, 1.0)

	elseif age > FADE_OUT_START then
		local progress = (age - FADE_OUT_START) / EXIT_DURATION
		alpha = math.Clamp((1 - progress) * 255, 0, 255)
		scale = Lerp(progress, 1.0, 3.0)
	end

	local cx = (ScrW() / 2) + CoDHUD_S(MEDAL_CFG.X_OFFSET)
	local cy = (ScrH() / 2) + CoDHUD_S(MEDAL_CFG.Y_OFFSET)

	local colWhite      = Color(255, 255, 255, alpha)
	local colBlack      = Color(0, 0, 0, alpha * 0.8)
	local colYellow     = Color(COL_POINTS.r, COL_POINTS.g, COL_POINTS.b, alpha)
	local colRedGlow    = Color(195, 110, 115, alpha * 0.5)
	local colRedOutline = Color(180, 0, 0, alpha * 0.8)

	local mat = Matrix()
	mat:Translate(Vector(cx, cy, 0))
	mat:Scale(Vector(scale, scale, 1))
	mat:Translate(Vector(-cx, -cy, 0))

	cam.PushModelMatrix(mat)
		-- ICON
		if activeMedal.hasIcon then
			surface.SetDrawColor(255, 255, 255, alpha)
			surface.SetMaterial(activeMedal.icon or Material(hudtype .. "/icons/crosshair_red.png", "smooth"))
			surface.DrawTexturedRect(cx - CoDHUD_S(60), cy - CoDHUD_S(120), CoDHUD_S(120), CoDHUD_S(120))
		end

		-- TEXT
		local localizedText = language.GetPhrase(activeMedal.text)

		draw.SimpleTextOutlined( localizedText, "MW2_MedalGlow", cx, cy, Color(0,0,0,0), 1, 1, 0.75, colRedGlow )
		draw.SimpleTextOutlined( localizedText, "MW2_MedalPrimary", cx, cy, colWhite, 1, 1, 0, colRedOutline )

		-- DESC / POINTS
		if activeMedal.desc then
			local localizedDesc = language.GetPhrase(activeMedal.desc)

			if activeMedal.isSpecial then
				draw.SimpleTextOutlined( localizedDesc, "MW2_MedalDesc", cx, cy + CoDHUD_S(35), colWhite, 1, 1, outlined and 1 or 0, colBlack )
			else
				local descText     = localizedDesc .. " ("
				local pointsText   = "+" .. activeMedal.points
				local bracketClose = ")"

				surface.SetFont("MW2_MedalDesc")
				local w1 = surface.GetTextSize(descText)
				local w2 = surface.GetTextSize(pointsText)
				local totalW = w1 + w2 + surface.GetTextSize(bracketClose)

				local startX = cx - (totalW / 2)

				draw.SimpleTextOutlined( descText, "MW2_MedalDesc", startX, cy + CoDHUD_S(35), colWhite, 0, 1, outlined and 1 or 0, colBlack )
				draw.SimpleTextOutlined( pointsText, "MW2_MedalDesc", startX + w1, cy + CoDHUD_S(35), colYellow, 0, 1, outlined and 1 or 0, colBlack )
				draw.SimpleTextOutlined( bracketClose, "MW2_MedalDesc", startX + w1 + w2, cy + CoDHUD_S(35), colWhite, 0, 1, outlined and 1 or 0, colBlack )
			end
		elseif activeMedal.points then
			draw.SimpleTextOutlined( "+" .. activeMedal.points, "MW2_MedalDesc", cx, cy + CoDHUD_S(35), colYellow, 1, 1, outlined and 1 or 0, colBlack )
		end
	cam.PopModelMatrix()

end
CoDHUD[hudtype].Medals = medals
CoDHUD[hudtype].MedalsSound = "codhud/hud/hud_medal.mp3"
CoDHUD[hudtype].MedalsTable = {
	["headshot"] = { "MW2_SPLASHES_HEADSHOT" },
	["doublekill"] = { "MW2_SPLASHES_DOUBLEKILL" },
	["triplekill"] = { "MW2_SPLASHES_TRIPLEKILL" },
	["multikill"] = { "MW2_SPLASHES_MULTIKILL" },
	["longshot"] = { "MW2_SPLASHES_LONGSHOT", "MW2_SPLASHES_LONGSHOT_DESC" },
	["oneshot"] = { "MW2_SPLASHES_ONE_SHOT_KILL", "MW2_SPLASHES_ONE_SHOT_KILL_DESC" },
	["firstblood"] = { "MW2_SPLASHES_FIRSTBLOOD", "MW2_SPLASHES_FIRSTBLOOD_DESC" },
	["comeback"] = { "MW2_SPLASHES_COMEBACK", "MW2_SPLASHES_COMEBACK_DESC" },
	["payback"] = { "MW2_SPLASHES_REVENGE", "MW2_SPLASHES_REVENGE_DESC" },
}

local mapX, mapY, mapSize = 12, 16, 224

local MAP_CFG = {
	X = mapX,
	Y = mapY,
	W = mapSize,
	H = mapSize,

	ALPHA_BORDER    = 255,
	ALPHA_MAP_BG    = 200,
	ALPHA_PLAYER    = 255,

	SIZE_PLAYER     = 42,
	SIZE_FRIENDLY   = 42,
	SIZE_ENEMY      = 42,

	FADE_TIME       = 0.7,
	FADE_TIME_VIS   = 1.3,

	-- [ TINKERING ] 
	-- Adjust this to control how close icons get to the edge. 
	-- 0 means the center of the icon sits exactly on the border line. 
	EDGE_PADDING    = 0, 
}

local MAT_BORDER        = CLIENT and Material(hudtype .. "/minimap/minimap_background.png", "smooth")
local MAT_MAP_BG        = CLIENT and Material(hudtype .. "/minimap/compass_map_default.png", "smooth")
local MAT_PLAYER        = CLIENT and Material(hudtype .. "/minimap/compassping_player.png", "smooth")

local MAT_FRIEND_HOLLOW  = CLIENT and Material(hudtype .. "/minimap/compassping_green_hollow_mp.png", "smooth")
local MAT_ENEMY_FIRING   = CLIENT and Material(hudtype .. "/minimap/compassping_enemyfiring.png", "smooth")

local minimapNPCs
local function invalidateMinimapNPCs(ent)
 if minimapNPCs and ent:GetClass():StartWith("npc_") then minimapNPCs=nil end
end
if CLIENT then
 hook.Add("OnEntityCreated","GW4X.Minimap.NPCs",invalidateMinimapNPCs)
 hook.Add("EntityRemoved","GW4X.Minimap.NPCs",invalidateMinimapNPCs)
 hook.Add("PostCleanupMap","GW4X.Minimap.NPCs",function() minimapNPCs=nil end)
end

local function minimap(ply, radarOverride, replay)
    local x, y = CoDHUD_SX(MAP_CFG.X), CoDHUD_SY(MAP_CFG.Y)
    local w, h = CoDHUD_S(MAP_CFG.W), CoDHUD_S(MAP_CFG.H)
    local centerX, centerY = x + (w / 2), y + (h / 2)
	local radar = radarOverride or CoDHUD_GetRadar()
    local map = GW4X.TacticalMap
    local streaks = GW4X.Killstreaks
    if not replay and map and map.DrawJammed(x, y, w, h, ply) then return end

    -- Only draw the border; an opaque backing would hide the terrain alpha.
    surface.SetDrawColor(224,229,218,200)
    surface.DrawOutlinedRect(x,y,w,h,math.max(1,CoDHUD_S(1)))

    -- [[ STENCIL MASKING ]]
    render.ClearStencil()
    render.SetStencilEnable(true)
    render.SetStencilWriteMask(1)
    render.SetStencilTestMask(1)
    render.SetStencilReferenceValue(1)
    render.SetStencilCompareFunction(STENCIL_ALWAYS)
    render.SetStencilPassOperation(STENCIL_REPLACE)
    render.OverrideColorWriteEnable(true,false)
    render.OverrideAlphaWriteEnable(true,false)
    surface.SetMaterial(MAT_BORDER)
    surface.SetDrawColor(255,255,255,255)
    surface.DrawTexturedRect(x,y,w,h)
    render.OverrideColorWriteEnable(false)
    render.OverrideAlphaWriteEnable(false)

    render.SetStencilCompareFunction(STENCIL_EQUAL)
    render.SetStencilPassOperation(STENCIL_KEEP)

	-- 2. LAYER: RADAR BACKGROUND
	if radar then -- Native GW4X terrain shared with the pause overview
		local rx = x + CoDHUD_S(2)
		local ry = y + CoDHUD_S(2)
		local rw = w - CoDHUD_S(4)
		local rh = h - CoDHUD_S(4)
		
		radar.origin = replay and Vector(replay[1],replay[2],replay[3]) or ply:GetPos()
		radar.rotation = Angle(0,replay and replay[4] or ply:EyeAngles().y,0)
		radar.marker=replay and {position=radar.origin,yaw=replay[4]} or nil
		radar.ratio = 10
		
		if radar._rx ~= rx or radar._ry ~= ry or radar._rw ~= rw or radar._rh ~= rh then
			radar:SetDimensions(rx, ry, rw, rh)
			radar:UpdateLayout()

			radar._rx = rx
			radar._ry = ry
			radar._rw = rw
			radar._rh = rh
		end

		radar:Draw()
	else -- terrain not ready yet
		surface.SetMaterial(MAT_MAP_BG)
		surface.SetDrawColor(255, 255, 255, MAP_CFG.ALPHA_MAP_BG)
		surface.DrawTexturedRect(x, y, w, h)
	end
	
    if map then map.DrawScanlines(x, y, w, h) end

    render.SetStencilEnable(false)
    -- [[ STENCIL END ]]

    -- 5. LAYER: THE ICONS
    local pSize = CoDHUD_S(MAP_CFG.SIZE_PLAYER)
    local fSize = CoDHUD_S(MAP_CFG.SIZE_FRIENDLY)
    local eSize = CoDHUD_S(MAP_CFG.SIZE_ENEMY)
    
    local localFaction = ply:GetNW2String("CoDHUD_Faction", "")
    local visualContacts = {}
    local _, players = player.Iterator()
    if not replay and not minimapNPCs then minimapNPCs = ents.FindByClass("npc_*") end
    local npcCount = not replay and #minimapNPCs or 0
    local observers
    if replay and radar then
     for _,point in ipairs(replay[5]) do
      local px,py=radar:WorldToLocal(Vector(point[1],point[2],point[3]))
      if px then
       surface.SetMaterial(point[5] and MAT_FRIEND_HOLLOW or MAT_ENEMY_FIRING)
       surface.SetDrawColor(255,255,255,point[6])
       if point[5] then surface.DrawTexturedRectRotated(px,py,fSize,fSize,point[4]-replay[4])
       else surface.DrawTexturedRect(px-eSize/2,py-eSize/2,eSize,eSize) end
      end
     end
    end

    for i = 1, replay and 0 or npcCount + #players do
        local ent = i <= npcCount and minimapNPCs[i] or players[i - npcCount]
        if not IsValid(ent) or ent == ply then continue end
        
        local isAlive = (ent:IsPlayer() and ent:Alive()) or (ent:IsNPC() and ent:Health() > 0)
        local targetFaction = ent:GetNW2String("CoDHUD_Faction", "")
        local isFriendly = CoDHUD.Factions.Relation and CoDHUD.Factions.Relation(ply, ent) == "friendly"
            or (not CoDHUD.Factions.Relation and CoDHUD_ActiveGamemodeCL ~= "dm" and localFaction ~= "" and targetFaction == localFaction)
        local entIdx = ent:EntIndex()

        -- Visibility / Shared Vision Check (Enemies only)
        if not isFriendly and isAlive then
            observers = observers or {}
            local center = ent:WorldSpaceCenter()
            for index, playerEntity in ipairs(players) do
                local observer = observers[index]
                if observer == nil then
                    local friendlyObserver = playerEntity == ply or (CoDHUD_ActiveGamemodeCL ~= "dm" and localFaction ~= ""
                        and playerEntity:GetNW2String("CoDHUD_Faction", "") == localFaction and playerEntity:Alive())
                    observer = friendlyObserver and {eye = playerEntity:EyePos(), aim = playerEntity:GetAimVector(),
                        cone = math.cos(math.rad(playerEntity:GetFOV() / 2))}
                    observers[index] = observer
                end
                if observer and observer.aim:Dot((center - observer.eye):GetNormalized()) > observer.cone then
                    local tr = util.TraceLine({start = observer.eye, endpos = center,
                        filter = {playerEntity, ent}, mask = MASK_SHOT})
                    if not tr.Hit then
                        CoDHUD_VisCache[entIdx] = CurTime() + MAP_CFG.FADE_TIME_VIS
                        break
                    end
                end
            end
        end

        local visAlpha = 0
        if CoDHUD_VisCache[entIdx] then
            local timeLeft = CoDHUD_VisCache[entIdx] - CurTime()
            if timeLeft > 0 then
                visAlpha = math.Clamp(timeLeft / MAP_CFG.FADE_TIME_VIS, 0, 1) * 255
            else
                CoDHUD_VisCache[entIdx] = nil
            end
        end

        -- Base alpha logic: Friendlies are always 255, enemies use visAlpha
        local alpha = 255
        if not isFriendly then
            alpha = visAlpha
        end

        if not isAlive then
            if isFriendly then 
                continue 
            else
                if not CoDHUD_DeathCache[entIdx] then
                    CoDHUD_DeathCache[entIdx] = CurTime()
                end
                
                local timeSinceDeath = CurTime() - CoDHUD_DeathCache[entIdx]
                if timeSinceDeath > MAP_CFG.FADE_TIME then continue end
                alpha = math.min(alpha, 255 * (1 - (timeSinceDeath / MAP_CFG.FADE_TIME)))
            end
        else
            CoDHUD_DeathCache[entIdx] = nil
        end

        if alpha <= 0 then continue end

        -- Relative Position Math
		local targetX, targetY

		if radar then
			targetX, targetY = radar:WorldToLocal(ent:GetPos(), ent:EyeAngles())
			if not targetX then continue end

		else
			local relPos = ent:GetPos() - ply:GetPos()
			local dist = relPos:Length() / 8 

			local posAngle = relPos:Angle()
			posAngle.y = posAngle.y - ply:EyeAngles().y + 90

			local rad = math.rad(posAngle.y)
			local offsetX = math.cos(rad) * dist
			local offsetY = -math.sin(rad) * dist

			local boundsX = (w / 2) - MAP_CFG.EDGE_PADDING
			local boundsY = (h / 2) - MAP_CFG.EDGE_PADDING

			if math.abs(offsetX) > boundsX or math.abs(offsetY) > boundsY then
				local scaleX = boundsX / math.max(0.0001, math.abs(offsetX))
				local scaleY = boundsY / math.max(0.0001, math.abs(offsetY))
				local scale = math.min(scaleX, scaleY)

				offsetX = offsetX * scale
				offsetY = offsetY * scale
			end

			targetX = centerX + offsetX
			targetY = centerY + offsetY
		end

        if isFriendly then
            local rotation = ent:EyeAngles().y - ply:EyeAngles().y
            surface.SetMaterial(MAT_FRIEND_HOLLOW)
            surface.SetDrawColor(255, 255, 255, alpha)
            surface.DrawTexturedRectRotated(targetX, targetY, fSize, fSize, rotation)
        else
            visualContacts[entIdx] = true
            surface.SetMaterial(MAT_ENEMY_FIRING)
            surface.SetDrawColor(255, 255, 255, alpha)
            surface.DrawTexturedRect(targetX - (eSize / 2), targetY - (eSize / 2), eSize, eSize)
        end
    end

    if not replay and radar and radar.view and streaks then
        if streaks.DrawUAVSweep then
            streaks.DrawUAVSweep(radar.x,radar.y,radar.w,radar.h,radar.view,ply,eSize,visualContacts)
        end
        if streaks.DrawMapMarkers then
            streaks.DrawMapMarkers(radar.x,radar.y,radar.w,radar.h,radar.view,ply,1.18,true)
        end
    end

    -- Draw Local Player Icon (Static center)
    surface.SetMaterial(MAT_PLAYER)
    surface.SetDrawColor(255, 255, 255, MAP_CFG.ALPHA_PLAYER)
    surface.DrawTexturedRect(centerX - (pSize / 2), centerY - (pSize / 2), pSize, pSize)
end
CoDHUD[hudtype].Minimap = minimap

local MAT_GRADIENT = CLIENT and Material("vgui/gradient-r")

local SCOREBAR_CFG = {
	-- Base Bar
	BAR_W     = 776,
	BAR_H     = 96,
	BAR_X_OFF = 0,
	BAR_Y_OFF = 44,

	-- Faction Icon
	ICON_SCALE = 1.28,
	ICON_X     = 12,
	ICON_Y     = 8,

	-- Timer
	TIMER_X          = 86,
	TIMER_Y          = -32,
	TIMER_SHIFT_2DIG = -10,
	TIMER_SHIFT_3DIG = -12,
	TIMER_OUTLINE_W  = 1.5,

	-- Winning / Losing / Tie Text Position
	STATUS_X = 150,
	STATUS_Y = 5,

	-- Squeeze Values
	SQUEEZE            = -2,
	SQUEEZE_ONE        = -6,
	SQUEEZE_ONE_BEFORE = -4,
}

local SCORES_CFG = {
	-- Text Config
	X = 162,
	Y = 974,
	GAP_OFFSET = 32,
	SQUEEZE = -4,
	SQUEEZE_ONE = -10,
	SQUEEZE_ONE_BEFORE = -10,
	OUTLINE_W = 1.5,

	-- Score Limit for Bar Scaling
	SCORE_LIMIT = 75,

	-- Active Bar Config (Green/Red)
	HUD_X = 200,
	HUD_Y = 1015,
	HUD_W_BASE = 14,
	HUD_W_MAX = 282,
	HUD_H = 10,
	SLANT_SIZE = 11,
	VERTICAL_GAP = 10,
	SHADOW_OFFSET = 2,

	-- Base Bar Config (Black Backgrounds)
	BASE_X = 190,
	BASE_Y = 1012,
	BASE_W = 298,
	BASE_H = 11,
	BASE_SLANT = 10,
	BASE_GAP = 4,

	-- End Cap Config
	CAP_W = 3,
	CAP_H_OFFSET = 2,
	CAP_SLANT = 10,
	CAP_COLOR = Color(255, 255, 255, 155),

	-- Active Slant Config
	SLANT_W = 7,
	SLANT_H_OFFSET = 0.4,
	SLANT_SEP_W = 1,
	SLANT_Y_OFFSET_TOP = 0,
	SLANT_COLOR = Color(255, 255, 255, 220),
}

local ARROW_CFG = {
	x = 140,
	y = 978,
	w = 27,
	h = 31,
	outline = 4,
	color = Color(140, 220, 140, 255),
	outlineColor = Color(0, 0, 0, 255),
	material = CLIENT and Material(hudtype .. "/hud/ui_arrow_right.png", "smooth noclamp"),
}

local scorebarMaterial = CLIENT and Material(hudtype .. "/hud/hud_scorebar.png", "smooth")
local factionMaterials = {}
local function factionMaterial(path)
 local material=factionMaterials[path]
 if not material then
  material=Material(path,"smooth")
  factionMaterials[path]=material
 end
 return material
end
local function scorebar(data,replayFaction)
    local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

    local ply = LocalPlayer()
    if not IsValid(ply) then return end

    -- FACTION (unchanged)
    local currentFaction = replayFaction or ply:GetNW2String("CoDHUD_Faction", "")
    if currentFaction == "" then
        currentFaction = cookie.GetString("CoDHUD_SelectedFaction", "rangers")
        if not CoDHUD.Factions[hudtype][currentFaction] then currentFaction = "rangers" end
        ply:SetNW2String("CoDHUD_Faction", currentFaction)
        hook.Run("GW4XFactionChanged", ply, currentFaction)
    end

    local scrW, scrH = ScrW(), ScrH()

    -- =========================
    -- TOP BAR
    -- =========================

    local barW, barH = CoDHUD_SX(SCOREBAR_CFG.BAR_W), CoDHUD_SY(SCOREBAR_CFG.BAR_H)
    local barX = CoDHUD_SX(SCOREBAR_CFG.BAR_X_OFF)
    local barY = scrH - CoDHUD_SY(SCOREBAR_CFG.BAR_Y_OFF) - barH

    surface.SetMaterial(scorebarMaterial)
    surface.SetDrawColor(255, 255, 255, 155)
    surface.DrawTexturedRect(barX, barY, barW, barH)

	local factionData = CoDHUD.Factions[hudtype] and CoDHUD.Factions[hudtype][currentFaction]
	if not factionData then
		currentFaction = "rangers"
		factionData = CoDHUD.Factions[hudtype][currentFaction]
	end
	
	local factionMat = factionData and factionData.scoreIcon
	if factionMat then
		local iSize = math.Round(barH * SCOREBAR_CFG.ICON_SCALE)
		surface.SetMaterial(factionMaterial(factionMat))
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(
			barX + CoDHUD_SX(SCOREBAR_CFG.ICON_X),
			barY + CoDHUD_SY(SCOREBAR_CFG.ICON_Y),
			iSize,
			iSize
		)
	end

    -- TIMER (NOW FROM DATA)
    local timeStr = data.timeStr
    local mins = data.mins

    local xShift =
        (#tostring(mins) >= 3 and CoDHUD_SX(SCOREBAR_CFG.TIMER_SHIFT_3DIG)) or
        (#tostring(mins) >= 2 and CoDHUD_SX(SCOREBAR_CFG.TIMER_SHIFT_2DIG)) or 0
	
	local timecol = Color(255,255,255)
	
	if data.timeRaw > 30 and data.timeRaw < 60 then
		timecol = Color(218,136,43)
	elseif data.timeRaw < 30 then
		timecol = Color(255,100,100)
	end

	local shouldDrawTimer =
    data.timeRaw > 0.1 and
    (CoDHUD_MatchMaxTime <= 0 or data.timeRaw <= CoDHUD_MatchMaxTime)

	if shouldDrawTimer then
		DrawSqueezedText( timeStr, "MW2_Timer", barX + CoDHUD_SX(SCOREBAR_CFG.TIMER_X) + xShift, barY + CoDHUD_SY(SCOREBAR_CFG.TIMER_Y), timecol, SCOREBAR_CFG.SQUEEZE, SCOREBAR_CFG.SQUEEZE_ONE, 1, SCOREBAR_CFG.SQUEEZE_ONE_BEFORE, CoDHUD_SX(SCOREBAR_CFG.TIMER_OUTLINE_W) )
	end
	
	-- Status
	local text = language.GetPhrase(data.statusText)
	local textcol = data.statusCol

	local alt = math.floor(CurTime() / 10) % 2 == 1

	local gm = CoDHUD_ActiveGamemodeCL
	local gmname = language.GetPhrase(CoDHUD.Gamemodes[hudtype].Names[gm] or gm)

	if alt then
		text = gmname
		textcol = Color(230, 230, 110)
	end

    draw.SimpleTextOutlined( text, "MW2_Status", barX + CoDHUD_SX(SCOREBAR_CFG.STATUS_X), barY + CoDHUD_SY(SCOREBAR_CFG.STATUS_Y), textcol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, outlined and 1 or 0, Color(0,0,0) )

    -- SCORE BARS (UNCHANGED)
    local clientKills   = data.clientScore
    local topEnemyKills = data.enemyScore

    local S_CFG = SCORES_CFG

    local baseX     = CoDHUD_S(S_CFG.BASE_X)
    local baseY_raw = scrH - CoDHUD_S(1080 - S_CFG.BASE_Y)
    local baseW     = CoDHUD_S(S_CFG.BASE_W)
    local baseH     = CoDHUD_S(S_CFG.BASE_H)
    local baseSlant = CoDHUD_S(S_CFG.BASE_SLANT)
    local baseGap   = CoDHUD_S(S_CFG.BASE_GAP)

    local capW      = CoDHUD_S(S_CFG.CAP_W)
    local capSlant  = CoDHUD_S(S_CFG.CAP_SLANT)
    local capHOff   = CoDHUD_S(S_CFG.CAP_H_OFFSET)

    local hudX      = CoDHUD_S(S_CFG.HUD_X)
    local hudY_raw  = scrH - CoDHUD_S(1080 - S_CFG.HUD_Y)
    local hudWBase  = CoDHUD_S(S_CFG.HUD_W_BASE)
    local hudWMax   = CoDHUD_S(S_CFG.HUD_W_MAX)
    local hudH      = CoDHUD_S(S_CFG.HUD_H)
    local slantSize = CoDHUD_S(S_CFG.SLANT_SIZE)
    local vertGap   = CoDHUD_S(S_CFG.VERTICAL_GAP)
    local shadowOff = CoDHUD_S(S_CFG.SHADOW_OFFSET)

    local slantW    = CoDHUD_S(S_CFG.SLANT_W)
    local slantHOff = CoDHUD_S(S_CFG.SLANT_H_OFFSET)
    local slantSepW = CoDHUD_S(S_CFG.SLANT_SEP_W)

    local BASE_X = baseX
    local BASE_Y = baseY_raw
    local BASE_W = baseW
    local BASE_H = baseH
    local BASE_SLANT = baseSlant
    local top_y_base = BASE_Y - baseGap - BASE_H

    surface.SetMaterial(MAT_GRADIENT)
    surface.SetDrawColor(0, 0, 0, 175)
    surface.DrawTexturedRect(BASE_X, BASE_Y, BASE_W, BASE_H)

    draw.NoTexture()
    surface.SetDrawColor(0, 0, 0, 175)
    surface.DrawPoly({
        { x = BASE_X + BASE_W,              y = BASE_Y },
        { x = BASE_X + BASE_W + BASE_SLANT, y = BASE_Y },
        { x = BASE_X + BASE_W,              y = BASE_Y + BASE_H },
    })

    surface.SetMaterial(MAT_GRADIENT)
    surface.SetDrawColor(0, 0, 0, 175)
    surface.DrawTexturedRect(BASE_X, top_y_base, BASE_W, BASE_H)

    draw.NoTexture()
    surface.SetDrawColor(0, 0, 0, 175)
    surface.DrawPoly({
        { x = BASE_X + BASE_W,              y = top_y_base },
        { x = BASE_X + BASE_W + BASE_SLANT, y = top_y_base + BASE_H },
        { x = BASE_X + BASE_W,              y = top_y_base + BASE_H },
    })

    surface.SetDrawColor(S_CFG.CAP_COLOR)
    surface.DrawPoly({
        { x = BASE_X + BASE_W,                  y = top_y_base - (capHOff / 2) },
        { x = BASE_X + BASE_W + capW,            y = top_y_base - (capHOff / 2) },
        { x = BASE_X + BASE_W + capSlant + capW, y = top_y_base + BASE_H + (capHOff / 2) },
        { x = BASE_X + BASE_W + capSlant,        y = top_y_base + BASE_H + (capHOff / 2) },
    })
    surface.DrawPoly({
        { x = BASE_X + BASE_W + capSlant,        y = BASE_Y - (capHOff / 2) },
        { x = BASE_X + BASE_W + capSlant + capW, y = BASE_Y - (capHOff / 2) },
        { x = BASE_X + BASE_W + capW,            y = BASE_Y + BASE_H + (capHOff / 2) },
        { x = BASE_X + BASE_W,                  y = BASE_Y + BASE_H + (capHOff / 2) },
    })

    local liveScoreLimit = S_CFG.SCORE_LIMIT
    local cv_limit = GetConVar("codhud_score_limit")
    if cv_limit then
        local val = cv_limit:GetInt()
        if val > 0 then liveScoreLimit = val end
    end
	
	liveScoreLimit = liveScoreLimit * 100

    local maxAddedWidth = hudWMax - hudWBase
    local client_w = math.Round(hudWBase + math.Clamp(((clientKills * 100) / liveScoreLimit) * maxAddedWidth, 0, maxAddedWidth))
    local enemy_w  = math.Round(hudWBase + math.Clamp(((topEnemyKills * 100) / liveScoreLimit) * maxAddedWidth, 0, maxAddedWidth))

    local HUD_X = hudX
    local HUD_Y = hudY_raw
    local top_y = HUD_Y - vertGap - hudH
    local white = Color(255,255,255,255)

	-- Shadows
	surface.SetMaterial(MAT_GRADIENT)
	surface.SetDrawColor(Color(0, 0, 0, 100))
	surface.DrawTexturedRect(HUD_X + shadowOff, top_y + shadowOff, client_w, hudH)
	surface.DrawTexturedRect(HUD_X + shadowOff, HUD_Y + shadowOff, enemy_w, hudH)

	draw.NoTexture()
	surface.SetDrawColor(Color(0, 0, 0, 100))
	surface.DrawPoly({
		{ x = HUD_X + client_w + shadowOff,             y = top_y + shadowOff },
		{ x = HUD_X + client_w + slantSize + shadowOff, y = top_y + hudH + shadowOff },
		{ x = HUD_X + client_w + shadowOff,             y = top_y + hudH + shadowOff },
	})
	surface.DrawPoly({
		{ x = HUD_X + enemy_w + shadowOff,             y = HUD_Y + shadowOff },
		{ x = HUD_X + enemy_w + slantSize + shadowOff, y = HUD_Y + shadowOff },
		{ x = HUD_X + enemy_w + shadowOff,             y = HUD_Y + hudH + shadowOff },
	})

	-- Client bar (green)
	surface.SetMaterial(MAT_GRADIENT)
	surface.SetDrawColor(Color(110, 180, 90))
	surface.DrawTexturedRect(HUD_X, top_y, client_w, hudH)

	draw.NoTexture()
	surface.SetDrawColor(Color(110, 180, 90))
	surface.DrawPoly({
		{ x = HUD_X + client_w,             y = top_y },
		{ x = HUD_X + client_w + slantSize, y = top_y + hudH },
		{ x = HUD_X + client_w,             y = top_y + hudH },
	})

	-- Enemy bar (red)
	surface.SetMaterial(MAT_GRADIENT)
	surface.SetDrawColor(Color(180, 55, 55))
	surface.DrawTexturedRect(HUD_X, HUD_Y, enemy_w, hudH)

	draw.NoTexture()
	surface.SetDrawColor(Color(180, 55, 55))
	surface.DrawPoly({
		{ x = HUD_X + enemy_w,             y = HUD_Y },
		{ x = HUD_X + enemy_w + slantSize, y = HUD_Y },
		{ x = HUD_X + enemy_w,             y = HUD_Y + hudH },
	})

	-- Client slant accent
	local tx1, ty1 = HUD_X + client_w, top_y
	local tx2, ty2 = HUD_X + client_w + slantSize, top_y + hudH

	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawPoly({
		{ x = tx1 - slantSepW, y = ty1 },
		{ x = tx1,             y = ty1 },
		{ x = tx2,             y = ty2 },
		{ x = tx2 - slantSepW, y = ty2 },
	})
	surface.SetDrawColor(S_CFG.SLANT_COLOR)
	surface.DrawPoly({
		{ x = tx1,           y = ty1 - (slantHOff / 2) },
		{ x = tx1 + slantW,  y = ty1 - (slantHOff / 2) },
		{ x = tx2 + slantW,  y = ty2 + (slantHOff / 2) },
		{ x = tx2,           y = ty2 + (slantHOff / 2) },
	})

	-- Enemy slant accent
	local bx1, by1 = HUD_X + enemy_w + slantSize, HUD_Y
	local bx2, by2 = HUD_X + enemy_w, HUD_Y + hudH

	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawPoly({
		{ x = bx1,             y = by1 },
		{ x = bx1 + slantSepW, y = by1 },
		{ x = bx2 + slantSepW, y = by2 },
		{ x = bx2,             y = by2 },
	})
	surface.SetDrawColor(S_CFG.SLANT_COLOR)
	surface.DrawPoly({
		{ x = bx1 + slantSepW,          y = by1 - (slantHOff / 2) },
		{ x = bx1 + slantSepW + slantW, y = by1 - (slantHOff / 2) },
		{ x = bx2 + slantSepW + slantW, y = by2 + (slantHOff / 2) },
		{ x = bx2 + slantSepW,          y = by2 + (slantHOff / 2) },
	})

    DrawSqueezedText(clientKills * 100,   "MW2_Font", CoDHUD_S(S_CFG.X), HUD_Y - CoDHUD_S(41),          white, S_CFG.SQUEEZE, S_CFG.SQUEEZE_ONE, 2, S_CFG.SQUEEZE_ONE_BEFORE, S_CFG.OUTLINE_W)
    DrawSqueezedText(topEnemyKills * 100, "MW2_Font", CoDHUD_S(S_CFG.X), HUD_Y - CoDHUD_S(41) + CoDHUD_S(S_CFG.GAP_OFFSET), white, S_CFG.SQUEEZE, S_CFG.SQUEEZE_ONE, 2, S_CFG.SQUEEZE_ONE_BEFORE, S_CFG.OUTLINE_W)

    local ax = CoDHUD_S(ARROW_CFG.x)
    local ay = scrH - CoDHUD_S(1080 - ARROW_CFG.y)
    local aw = CoDHUD_S(ARROW_CFG.w)
    local ah = CoDHUD_S(ARROW_CFG.h)
    local ao = CoDHUD_S(ARROW_CFG.outline)

    surface.SetMaterial(ARROW_CFG.material)

    surface.SetDrawColor(ARROW_CFG.outlineColor)
    surface.DrawTexturedRectUV(ax - ao, ay - ao, aw + (ao * 2), ah + (ao * 2), 0, 0, 1, 1)

    surface.SetDrawColor(ARROW_CFG.color)
    surface.DrawTexturedRectUV(ax, ay, aw, ah, 0, 0, 1, 1)
end
CoDHUD[hudtype].Scorebar = scorebar

local function scoreboard( ... )
	-- local KillFeed = select(1, ...)
	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()

	local CFG = {
		-- Player Row Background
		BAR_W = 1086,
		BAR_H = 38,
		BAR_X_OFF = 0,
		BAR_Y_OFF = 290,
		BAR_ALPHA = 200,

		-- Spacing & Layout
		ROW_GAP = 2,
		TEAM_GAP = 120,

		-- Rank Icon
		RANK_ICON_SIZE = 30,
		RANK_ICON_X_OFF = -10,
		RANK_ICON_Y_OFF = 4,

		-- Faction Icon
		ICON_SIZE = 77,
		ICON_X_OFF = 0,
		ICON_Y_OFF = -86,

		-- Faction Name Position
		FAC_NAME_X = 96,
		FAC_NAME_Y = -44,

		-- Stats Header Y Position
		STATS_HEADER_Y = -45,

		-- Full-Width Header Bar
		HEADER_Y_POS = 90,
		HEADER_H = 50,
		HEADER_ALPHA = 255,
		HEADER_ICON_SIZE = 86,
		HEADER_ICON_X = 140,
		HEADER_ENEMY_ICON_X = 340,

		-- Map Display
		MAP_Y_OFF = 98,

		-- Ping Indicator
		PING_BOX_SIZE = 38,
		PING_BOX_ALPHA = 155,
		PING_X_OFF = 5,
		PING_BAR_W = 6,
		PING_BAR_SPACING = 3,

		-- Timer / Header Score
		TIMER_X_POS = 245,
		TIMER_Y_OFF = 98,
		SQUEEZE = -2,
		SQUEEZE_ONE = -6,
		SQUEEZE_ONE_BEFORE = -4,
		TIMER_OUTLINE_W = 2,

		-- Stat Offsets (from barRight, going left)
		OFF_DEATHS = 10,
		OFF_ASSISTS = 120,
		OFF_KILLS = 225,
		OFF_SCORE = 335,
		OFF_XP = 1070,
	}

	local MAT_GRADIENT_L = Material("vgui/gradient-l")
	local MAT_ICON_DEAD  = Material(hudtype .. "/icons/hud_status_dead.png", "mips smooth")

	local viewportTop = CoDHUD_S(175)
	local viewportHeight = CoDHUD_S(800) -- cap scoreboard height (~65% screen)

	local viewportBottom = viewportTop + viewportHeight

	local function SortLogic(a, b)
		local scoreA = CoDHUD.MatchStats.Score(a)
		local scoreB = CoDHUD.MatchStats.Score(b)

		if scoreA == scoreB then
			if a == LocalPlayer() then return true end
			if b == LocalPlayer() then return false end
			return a:Nick() < b:Nick()
		end

		return scoreA > scoreB
	end

	local function TruncateText(text, font, maxWidth)
		surface.SetFont(font)

		-- Fits already
		if surface.GetTextSize(text) <= maxWidth then return text end

		local ellipsis = "..."
		local ellipsisWidth = surface.GetTextSize(ellipsis)

		local truncated = text

		while #truncated > 0 do
			truncated = string.sub(truncated, 1, #truncated - 1)

			local w = surface.GetTextSize(truncated)

			if w + ellipsisWidth <= maxWidth then return truncated .. ellipsis end
		end

		return ellipsis
	end

	local function DrawPlayerRow(ply, lp, x, y, w, h, barRight, bgCol)
		-- Background
		surface.SetDrawColor(bgCol.r, bgCol.g, bgCol.b, CFG.BAR_ALPHA)
		surface.DrawRect(x, y, w, h)

		-- Status Icon (dead indicator) - Moved next to name
		if ply:IsValid() and not ply:Alive() then
			surface.SetMaterial(MAT_ICON_DEAD)
			surface.SetDrawColor(255, 255, 255, 255)
			local iconSz = h * 0.8
			surface.DrawTexturedRect(x + CoDHUD_S(75), y + (h / 2) - (iconSz / 2), iconSz, iconSz)
		end

		-- Colors & Stats
		local isMe = (ply == lp)
		local tCol = isMe and Color(255, 200, 50, 255) or Color(255, 255, 255, 255)
		local pScore = CoDHUD.MatchStats.Score(ply)

		local level, levelData = CalculateLevelFromXP( ply:GetNW2Float( "CoDHUD_XP", 0 ) )

		-- Text
		local maxNameWidth = CoDHUD_SX(550)
		local playerName = TruncateText( ply:Nick(), "MW2_Scoreboard_Text", maxNameWidth )
		draw.SimpleTextOutlined( playerName, "MW2_Scoreboard_Text", x + CoDHUD_S(110), y + (h / 2), tCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0) )		

		draw.SimpleTextOutlined(CoDHUD.MatchStats.Deaths(ply), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_DEATHS),  y + (h / 2), tCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))
		draw.SimpleTextOutlined(ply:GetNWInt("Assists", 0), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_ASSISTS), y + (h / 2), tCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))
		draw.SimpleTextOutlined(CoDHUD.MatchStats.KillColumn(ply), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_KILLS),   y + (h / 2), tCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))
		draw.SimpleTextOutlined(pScore, "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_SCORE),   y + (h / 2), tCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))
		draw.SimpleTextOutlined(level, "MW2_Scoreboard_Text2", barRight - CoDHUD_S(CFG.OFF_XP) + CoDHUD_S(24),   y + (h / 1.75), Color(255,255,255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))

		surface.SetMaterial(CoDHUD.RankIcon(level, ply:GetNW2Int("CoDHUD_Prestige", 0)))
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRect(barRight - CoDHUD_S(CFG.OFF_XP) + CoDHUD_S(CFG.RANK_ICON_X_OFF), y + CoDHUD_S(CFG.RANK_ICON_Y_OFF), CoDHUD_S(CFG.RANK_ICON_SIZE), CoDHUD_S(CFG.RANK_ICON_SIZE))

		-- Ping Indicator
		local ping = ply:Ping()

		local barCount = 4
		local col = Color(0, 255, 0, 255) -- default green

		if ping >= 150 then
			barCount = 1
			col = Color(255, 60, 60, 255) -- red
		elseif ping >= 100 then
			barCount = 2
			col = Color(255, 140, 0, 255) -- orange
		elseif ping >= 50 then
			barCount = 3
			col = Color(180, 255, 80, 255) -- lighter green
		else
			barCount = 4
			col = Color(0, 255, 0, 255) -- green
		end

		local boxSize = CoDHUD_S(CFG.PING_BOX_SIZE)
		local pingX = barRight + CoDHUD_S(CFG.PING_X_OFF)
		local pingY = y + (h / 2) - (boxSize / 2)

		-- background box
		surface.SetDrawColor(0, 0, 0, CFG.PING_BOX_ALPHA)
		surface.DrawRect(pingX, pingY, boxSize, boxSize)

		local rodW = CoDHUD_S(CFG.PING_BAR_W)
		local rodSpacing = CoDHUD_S(CFG.PING_BAR_SPACING)
		local totalRodsWidth = (rodW * 4) + (rodSpacing * 3)
		local startX = pingX + (boxSize / 2) - (totalRodsWidth / 2)

		-- draw 4 bars, filling only barCount
		for i = 1, 4 do
			local bh = (boxSize - CoDHUD_S(6)) * (i / 4)

			if i <= barCount then
				surface.SetDrawColor(col.r, col.g, col.b, col.a)
				surface.DrawRect( startX + ((i - 1) * (rodW + rodSpacing)), pingY + (boxSize - bh - CoDHUD_S(3)), rodW, bh )
			end

		end
		
		-- draw.SimpleTextOutlined(" - " .. ping, "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_DEATHS) + boxSize + CoDHUD_S(CFG.PING_BAR_W) + CoDHUD_S(10), y + (h / 2), Color(255,255,255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0, 0, 0))
	end

    local scrW, scrH = ScrW(), ScrH()
    local lp = LocalPlayer()

    -- 1. IDENTIFY FACTIONS & PLAYERS
	local groups = {}

	if CoDHUD_ActiveGamemodeCL == "dm" then
        local allPlayers = {}
        for _, p in player.Iterator() do
            if p:Team() ~= TEAM_SPECTATOR or CoDHUD.Factions.MatchFaction(p) ~= "" then allPlayers[#allPlayers + 1] = p end
        end
		table.sort(allPlayers, SortLogic)
		groups = { { key = "dm", players = allPlayers, score = 0 } }
	else
		local factions = {}

		for _, p in ipairs(player.GetAll()) do
			local fac = CoDHUD.Factions.MatchFaction(p, "rangers")
            if fac == "" and p:Team() == TEAM_SPECTATOR then continue end
			if fac == "" then fac = "rangers" end

			factions[fac] = factions[fac] or {}
			table.insert(factions[fac], p)
		end

		for fac, players in pairs(factions) do
			table.sort(players, SortLogic)
			table.insert(groups, { key = fac, players = players, score = 0 })
		end
	end

	for _, g in ipairs(groups) do
		local score = 0
		for _, p in ipairs(g.players) do
			score = score + CoDHUD.MatchStats.Kills(p)
		end
		g.score = score
	end

	table.sort(groups, function(a, b)
		return a.score > b.score
	end)

    -- 3. LAYOUT POSITIONS
    local barW = CoDHUD_S(CFG.BAR_W)
    local barH = CoDHUD_S(CFG.BAR_H)
    local barX = (scrW / 2) - (barW / 2) + CoDHUD_S(CFG.BAR_X_OFF)
    local barRight = barX + barW
	
	CoDHUD.Scoreboard.ContentHeight = 0

	for _, facData in ipairs(groups) do
		local factionHeight = CoDHUD_S(CFG.ICON_SIZE) + (#facData.players * (barH + CoDHUD_S(CFG.ROW_GAP))) + CoDHUD_S(CFG.TEAM_GAP)

		CoDHUD.Scoreboard.ContentHeight = CoDHUD.Scoreboard.ContentHeight + factionHeight
	end

	-- include top header space so scroll math is correct
	CoDHUD.Scoreboard.ContentHeight = CoDHUD.Scoreboard.ContentHeight + CoDHUD_S(200)
	
	local sb = CoDHUD.Scoreboard

	local startY = CoDHUD_S(CFG.BAR_Y_OFF) - math.floor(sb.Scroll)
	local headerY = CoDHUD_S(CFG.BAR_Y_OFF) - CoDHUD_S(35) - CoDHUD.Scoreboard.Scroll
	
	render.SetScissorRect(0, viewportTop, ScrW(), viewportBottom, true)
		-- Stats column headers
		draw.SimpleTextOutlined( language.GetPhrase("MW2_CGAME_SB_DEATHS"), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_DEATHS), headerY, Color(255,255,255), TEXT_ALIGN_RIGHT, 0, outlined and 1 or 0, Color(0,0,0) )
		draw.SimpleTextOutlined( language.GetPhrase("MW2_CGAME_SB_ASSISTS"), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_ASSISTS), headerY, Color(255,255,255), TEXT_ALIGN_RIGHT, 0, outlined and 1 or 0, Color(0,0,0) )
		draw.SimpleTextOutlined( language.GetPhrase("MW2_CGAME_SB_KILLS"), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_KILLS), headerY, Color(255,255,255), TEXT_ALIGN_RIGHT, 0, outlined and 1 or 0, Color(0,0,0) )
		draw.SimpleTextOutlined( language.GetPhrase("MW2_CGAME_SB_SCORE"), "MW2_Scoreboard_Text", barRight - CoDHUD_S(CFG.OFF_SCORE), headerY, Color(255,255,255), TEXT_ALIGN_RIGHT, 0, outlined and 1 or 0, Color(0,0,0) )
		
		for fi, facData in ipairs(groups) do
			local players = facData.players
			local facKey = facData.key
			local fData

			if CoDHUD_ActiveGamemodeCL == "dm" then
				fData = { name = "DM", short = "DM", color = Color(200, 200, 0), glow = Color(255, 255, 255) }
			else
				fData = CoDHUD.Factions[hudtype] and CoDHUD.Factions[hudtype][facKey] or { name = facKey, short = facKey, color = Color(120,120,120), glow = Color(255,255,255) }
			end

			local sectionY = startY

			if CoDHUD_ActiveGamemodeCL ~= "dm" then
				-- ICON
				local iconPath = fData.spawnIcon
				local mat = iconPath and factionMaterial(iconPath) or Material(hudtype .. "/vgui/hud/icon_error")

				surface.SetMaterial(mat)
				surface.SetDrawColor(255,255,255,255)
				surface.DrawTexturedRect(barX + CoDHUD_S(CFG.ICON_X_OFF), sectionY + CoDHUD_S(CFG.ICON_Y_OFF), CoDHUD_S(CFG.ICON_SIZE), CoDHUD_S(CFG.ICON_SIZE))

				draw.SimpleTextOutlined( language.GetPhrase(fData.short) .. " (" .. #players .. ")", "MW2_Scoreboard_Text", barX + CoDHUD_S(CFG.FAC_NAME_X), sectionY + CoDHUD_S(CFG.FAC_NAME_Y), Color(255,255,255), 0,0, outlined and 1 or 0, Color(0,0,0) )
			end

			-- rows
			for i, ply in ipairs(players) do
				local rowY = sectionY + (i - 1) * (barH + CoDHUD_S(CFG.ROW_GAP))
				DrawPlayerRow(ply, lp, barX, rowY, barW, barH, barRight, fData.color)
			end

			-- push next faction down
			local sectionHeight = CoDHUD_S(0) + (#players * (barH + CoDHUD_S(CFG.ROW_GAP)))
			startY = startY + sectionHeight + CoDHUD_S(CFG.TEAM_GAP)
		end
	render.SetScissorRect(0, 0, 0, 0, false)

    surface.SetDrawColor(110, 110, 110, CFG.HEADER_ALPHA)
    surface.SetMaterial(MAT_GRADIENT_L)
    surface.DrawTexturedRect(0, CoDHUD_S(CFG.HEADER_Y_POS), scrW, CoDHUD_S(CFG.HEADER_H))

    -- Map name
    local mapName = CoDHUD_UpperText(CoDHUD_MapName(game.GetMap()))
	draw.SimpleTextOutlined( mapName, "MW2_Scoreboard_Timer", scrW/2, CoDHUD_S(CFG.MAP_Y_OFF), Color(255, 255, 255), 1, 0, outlined and 1.5 or 0, Color(0,0,0) )

    -- Timer
    local totalSecs = math.floor(CurTime())
    local mins, secs = math.floor(totalSecs / 60), totalSecs % 60
    local timeStr = string.format("%d:%02d", mins, secs)
    DrawSqueezedText(timeStr, "MW2_Scoreboard_Timer", scrW - CoDHUD_S(CFG.TIMER_X_POS), CoDHUD_S(CFG.TIMER_Y_OFF), Color(255, 255, 255, 255), CFG.SQUEEZE, CFG.SQUEEZE_ONE, 0, CFG.SQUEEZE_ONE_BEFORE, outlined and 1.5 or 0)

	local lp = LocalPlayer()
	local myFaction = lp:GetNW2String("CoDHUD_Faction", "rangers")
	if myFaction == "" then myFaction = "rangers" end
	
	table.sort(groups, function(a, b)
		if a.key == myFaction then return true end
		if b.key == myFaction then return false end
		return a.score > b.score
	end)

	local stripX = CoDHUD_S(20)
	local stripY = CoDHUD_S(CFG.HEADER_Y_POS) + (CoDHUD_S(CFG.HEADER_H) / 2) - (CoDHUD_S(CFG.HEADER_ICON_SIZE) / 2)
	local stripGap = CoDHUD_S(18)
	local iconSize = CoDHUD_S(CFG.HEADER_ICON_SIZE)
	local textOffset = CoDHUD_S(8)
	
	local x = stripX

	surface.SetFont("MW2_Scoreboard_Text")

	if CoDHUD_ActiveGamemodeCL == "dm" then return end

	for _, fac in ipairs(groups) do
		local key = fac.key
		local players = fac.players
		local score = fac.score or 0

		local fData = CoDHUD.Factions[hudtype] and CoDHUD.Factions[hudtype][key] or {
			short = key,
			color = Color(150,150,150)
		}

		local iconPath = hudtype .. "/factions/faction_128_" .. key .. ".png"
		local mat = factionMaterial(iconPath)

		if mat:IsError() then
			mat = Material(hudtype .. "/vgui/hud/icon_error")
		end

		-- format label (NOW uses SCORE instead of player count)
		local label = score

		local textW, textH = surface.GetTextSize(label)

		-- icon (aligned left)
		surface.SetMaterial(mat)
		surface.SetDrawColor(255,255,255,255)
		surface.DrawTexturedRect(x, stripY, iconSize, iconSize)

		-- text (VERTICALLY CENTERED like old system)
		draw.SimpleTextOutlined( label, "MW2_Scoreboard_Text", x + iconSize + textOffset, stripY + iconSize / 2, Color(255,255,255), 0, 1, outlined and 1 or 0, Color(0,0,0) )

		-- spacing correction (tightened + consistent)
		x = x + iconSize + textW + CoDHUD_S(25)
	end

end
CoDHUD[hudtype].Scoreboard = scoreboard

local function deathicon( ... )
	local m = select(1, ...)
	local elapsed = select(2, ...)

    local MAT_DEAD_ICON  = Material(hudtype .. "/icons/headicon_dead.png", "smooth")
	
	local screenData = m.pos:ToScreen()
	if screenData.visible then
		
		local currentAlpha = 185
		
		if elapsed > (3.7 - 1.0) then
			currentAlpha = Lerp((elapsed - (3.7 - 1.0)) / 1.0, 185, 0)
		end

		local dist = LocalPlayer():GetPos():Distance(m.pos)
		local scale = math.Clamp(1 - (dist / 2500), 0.5, 1)
		local scaledSize = 76 * scale

		surface.SetMaterial(MAT_DEAD_ICON)
		surface.SetDrawColor(255, 255, 255, currentAlpha)
		surface.DrawTexturedRect(screenData.x - (scaledSize/2), screenData.y - (scaledSize/2), scaledSize, scaledSize)
	end
end
CoDHUD[hudtype].DeathIcon = deathicon

local function friendorfoe(displayName, finalScale, screenData, isFriendly, alpha, level, prestige)
	
	local ENEMY_COLOR    = Color(210, 30, 50)  
    local FRIENDLY_COLOR = Color(60, 200, 60)
	
	local factionColor = isFriendly and FRIENDLY_COLOR or ENEMY_COLOR

	surface.SetFont("MW2_TargetName_Primary")
	local tw, th = surface.GetTextSize(displayName)
	local rank = level and CoDHUD.RankIcon(level, prestige)
	local rankSize = th * 1.2
	local nameX = rank and rankSize + th * .35 or 0
	local drawX = screenData.x - (tw + nameX) * finalScale / 2
	local drawY = screenData.y - th * finalScale / 2

	local matrix = Matrix()
	matrix:Translate(Vector(drawX, drawY, 0))
	matrix:Scale(Vector(finalScale, finalScale, 1))

	cam.PushModelMatrix(matrix)
		if rank then
			surface.SetMaterial(rank)
			surface.SetDrawColor(255,255,255,alpha)
			surface.DrawTexturedRect(0,-th*.25,rankSize,rankSize)
			draw.SimpleTextOutlined(tostring(level),GW4X.Callsign.Font(th*.74),rankSize+th*.13,th*.65,
				Color(240,236,222,alpha),TEXT_ALIGN_RIGHT,TEXT_ALIGN_TOP,1,Color(0,0,0,alpha))
		end
		draw.SimpleText(displayName, "MW2_TargetName_Primary", nameX, 0, Color(factionColor.r, factionColor.g, factionColor.b, alpha), 0, 0)
	cam.PopModelMatrix()
end
CoDHUD[hudtype].IFF = friendorfoe

local ICON_ON = Material(hudtype .. "/icons/voice_on.png", "noclamp smooth")
local ICON_DIM = Material(hudtype .. "/icons/voice_on_dim.png", "noclamp smooth")

local function voice(yOffset, ply, localVoice)
	local x, y = CoDHUD_SX(22), ScrH() * .30 + yOffset
	local size = CoDHUD_S(36)
	if localVoice then
		x = CoDHUD_SX(mapX) + CoDHUD_S(mapSize + 6)
		y = CoDHUD_SY(mapY)
	end
	surface.SetMaterial(ply:VoiceVolume() > .05 and ICON_ON or ICON_DIM)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.DrawTexturedRect(x, y, size, size)
	if not localVoice then
		draw.SimpleText(ply:Nick(), "MW2_VoiceFont", x + size + CoDHUD_S(2), y, color_white, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
	return yOffset + CoDHUD_S(36)
end
CoDHUD[hudtype].VoiceChat = voice

local equipmentHUDMaterials = {}
local function weaponinfo(...)
	local MASK = select(1, ...)
	local CFG = select(2, ...)
	local ply = select(3, ...)
	local replay=select(4,...)

	local AMMO = {
		["default"] = { mat = "mw2/hud/ammo_counter_bullet_mp.png",      w = 3,  h = 20, gap = 1, y_off = 1, x_start = -1, dim = 75 },
		["357"]     = { mat = "mw2/hud/ammo_counter_riflebullet_mp.png", w = 4,  h = 14, gap = 1, y_off = 1, x_start = 0, dim = 75 },
		["rifle"]   = { mat = "mw2/hud/ammo_counter_riflebullet_mp.png", w = 4,  h = 14, gap = 1, y_off = 1, x_start = 0, dim = 75 },
		["rocket"]  = { mat = "mw2/hud/ammo_counter_rocket_mp.png",      w = 12, h = 24, gap = 1, y_off = -1, x_start = 5, dim = 75 },
		["sniper"]  = { mat = "mw2/hud/ammo_counter_rocket_mp.png",      w = 8,  h = 20, gap = 1, y_off = 0, x_start = 2, dim = 75 },
		["shotgun"] = { mat = "mw2/hud/ammo_counter_rocket_mp.png",      w = 12, h = 20, gap = -1, y_off = 0, x_start = 3, dim = 75 },
		["pistol"]  = { mat = "mw2/hud/ammo_counter_bullet_mp.png",      w = 4,  h = 14, gap = 1, y_off = 2, x_start = 0, dim = 75 },
		["belt"]    = { row_size = 20, row_gap = 0, mat = "mw2/hud/ammo_counter_beltbullet_mp.png", w = 7, h = 5, gap = 0, y_off = -5, x_start = 0, dim = 75 },
	}

	local AMMO_MAP = {
		["357"]      = "default",
		["ar2"]      = "default",
		["xbowbolt"] = "sniper",
		["xbowbolthl1"] = "sniper",
		["sniperround"] = "sniper",
		["sniperpenetratedround"] = "sniper",
		["pistol"]   = "default",
		["smg1"]     = "default",
		["buckshot"]      = "shotgun",
		["buckshothl1"]      = "shotgun",
		["rpg_round"]     = "rocket",
		["smg1_grenade"]     = "rocket",
		["mp5_grenade"]     = "rocket",
		["rpg_rocket"]     = "rocket",
		["smg1_grenade"]     = "rocket",
		["ar2altfire"]     = "rocket",
		["slam"]     = "rocket",
		["gaussenergy"]     = "belt",
		["ti_sniper"]		= "sniper",
	}

	local MAT_BAR  = Material(hudtype .. "/hud/hud_weaponbar.png", "smooth")

	local MAT_ALT  = {
		["grenade"] = Material(hudtype .. "/hud/dpad_40mm_grenade.png", "smooth mips"),
		["buckshot"] = Material("mw2/hud/dpad_underbarrel_shotgun.png", "smooth mips")
	}
	
	local MAT_GRENADE = Material(hudtype .. "/hud/hud_us_grenade.png", "smooth")
	local MAT_AMMO = {}
	for key, data in pairs(AMMO) do
		MAT_AMMO[key] = Material(data.mat, "smooth")
	end
	local MAT_COMPASS_SHADOW  = Material(hudtype .. "/hud/compass_letters_shadow.png", "smooth")
	local MAT_COMPASS_LETTERS = Material(hudtype .. "/hud/compass_letters.png", "smooth")

	local function GetAmmoConfig(wep, alt) -- returning true in alt asks for secondary ammo instead of primary
		if not wep or not IsValid(wep) and not wep.GW4XReplay then return AMMO["default"] end
		local ammoName = string.lower(game.GetAmmoName(alt and wep:GetSecondaryAmmoType() or wep:GetPrimaryAmmoType()) or "")
		if (alt and wep:GetMaxClip2() or wep:GetMaxClip1()) > 50 then return AMMO["belt"] end
		return AMMO[AMMO_MAP[ammoName]] or AMMO["default"]
	end

	local function GetAmmoKey(ammoCfg)
		for key, data in pairs(AMMO) do
			if data == ammoCfg then return key end
		end
		return "default"
	end
	
    local barW = CoDHUD_SX(CFG.BAR_W)
    local barH = CoDHUD_SY(CFG.BAR_H)
    local barX = ScrW() - CoDHUD_SX(CFG.BAR_X_OFF) - barW
    local barY = ScrH() - CoDHUD_SY(CFG.BAR_Y_OFF) - barH

    surface.SetMaterial(MAT_BAR)
    surface.SetDrawColor(255, 255, 255, 125)
    surface.DrawTexturedRect(barX, barY, barW, barH)

    -- ==========================================
    -- 1. COMPASS DRAWING
    -- ==========================================
    local cX   = ScrW() - CoDHUD_S(104)
    local cY   = ScrH() - CoDHUD_S(82)
    local size = CoDHUD_S(274)
    local yaw  = ply:EyeAngles().y
    local angle = -(yaw - 0)

    local halfFOV = MASK.FOV / 2.2
    local fadeDeg = MASK.FADE_DEG
    local radius  = size * math.sqrt(2) / 2 + 2
    local steps   = 5

    render.SetStencilEnable(true)
    render.ClearStencil()
    render.SetStencilWriteMask(255)
    render.SetStencilTestMask(255)
    render.SetStencilReferenceValue(1)
    render.SetStencilCompareFunction(STENCIL_ALWAYS)
    render.SetStencilPassOperation(STENCIL_REPLACE)
    render.SetStencilFailOperation(STENCIL_KEEP)
    render.SetStencilZFailOperation(STENCIL_KEEP)

    render.OverrideColorWriteEnable(true, false)
    draw.NoTexture()
    surface.SetDrawColor(255, 255, 255, 255)
    
    for i = 0, steps - 1 do
        local a0 = math.rad(-halfFOV + (i / steps)       * MASK.FOV)
        local a1 = math.rad(-halfFOV + ((i + 1) / steps) * MASK.FOV)
        surface.DrawPoly({
            { x = cX,                         y = cY },
            { x = cX + math.sin(a0) * radius, y = cY - math.cos(a0) * radius },
            { x = cX + math.sin(a1) * radius, y = cY - math.cos(a1) * radius },
        })
    end
    render.OverrideColorWriteEnable(false, false) -- Re-enable color drawing

    render.SetStencilCompareFunction(STENCIL_EQUAL)
    render.SetStencilPassOperation(STENCIL_KEEP)

    surface.SetMaterial(MAT_COMPASS_SHADOW)
    surface.SetDrawColor(0, 0, 0, 255)
    surface.DrawTexturedRectRotated(cX, cY, size, size, angle)

    surface.SetMaterial(MAT_COMPASS_LETTERS)
    surface.SetDrawColor(255, 255, 255, 165)
    surface.DrawTexturedRectRotated(cX, cY, size, size, angle)

    render.SetStencilEnable(false)

    -- ==========================================
    -- 2. GRENADE DRAWING
    -- ==========================================
    local loadouts = GW4X and GW4X.Loadouts
    local applied = ply:GetNW2String("GW4X_AppliedLoadoutClass", "") ~= ""
    local iW, iH = CoDHUD_S(CFG.GRENADE_ICON_W), CoDHUD_S(CFG.GRENADE_ICON_H)
    local anchorX = (barX + barW) + CoDHUD_SX(CFG.GRENADE_X_OFF)
    local anchorY = (barY + barH) + CoDHUD_SY(CFG.GRENADE_Y_OFF)
    local function drawSlot(slot, x)
        local entry = loadouts.GetEquipmentEntry(slot, ply:GetNW2String("GW4X_Loadout_" .. slot, ""))
        if not entry then return end
        local count = math.Clamp(loadouts.GetEquipmentCount(ply, slot), 0, entry.count)
        if count == 0 then return end
        local path = entry.hudIcon or entry.icon
        local icon = equipmentHUDMaterials[path]
        if not icon then icon = Material(path, "smooth") equipmentHUDMaterials[path] = icon end
        if icon:IsError() then return end
        local width, height = iW, iH
        local ratio = icon:Width() / math.max(icon:Height(), 1)
        if ratio > 1 then height = width / ratio else width = height * ratio end
        surface.SetMaterial(icon)
        for i = count - 1, 0, -1 do
            local shade = CFG.GRENADE_SHADES[i + 1] or 175
            surface.SetDrawColor(shade, shade, shade, 255)
            surface.DrawTexturedRect(x - CoDHUD_S(CFG.GRENADE_STACK_GAP) * i + (iW - width) / 2,
                anchorY + (iH - height) / 2, width, height)
        end
    end
    if applied and loadouts and loadouts.GetEquipmentCount and loadouts.GetEquipmentEntry then
        drawSlot("equipment", anchorX)
        drawSlot("tactical", anchorX - iW - CoDHUD_S(10))
    else
        -- Retain the stock HUD when this player's spawn path does not use GW4X.
        local count = math.Clamp(ply:GetAmmoCount("Grenade") or 0, 0, CFG.GRENADE_MAX)
        surface.SetMaterial(MAT_GRENADE)
        for i = count - 1, 0, -1 do
            local shade = CFG.GRENADE_SHADES[i + 1] or 175
            surface.SetDrawColor(shade, shade, shade, 255)
            surface.DrawTexturedRect(anchorX - CoDHUD_S(CFG.GRENADE_STACK_GAP) * i, anchorY, iW, iH)
        end
    end

    -- ==========================================
    -- 3. WEAPON HUD DRAWING
    -- ==========================================
    if not replay and GW4X.Killstreaks and GW4X.Killstreaks.DrawAvailable then
        GW4X.Killstreaks.DrawAvailable(barX+barW+CoDHUD_SX(CFG.ALT_ICON_X),
            barY+CoDHUD_SY(CFG.ALT_ICON_Y)-CoDHUD_S(72),CoDHUD_S(78))
    end
    local wep = ply:GetActiveWeapon()
    if not wep or not IsValid(wep) and not wep.GW4XReplay then return end
    if wep.EquipmentID or wep:GetClass()=="weapon_gw4x_quickknife"or wep:GetClass():StartWith("gw4x_equipment_")then return end

    if wep ~= lastWep then
        lastWep       = wep
        wepSwitchTime = CurTime()
    end
    if replay then wepSwitchTime=CurTime() end

    local clip    = wep:Clip1()
    local clip2    = wep:Clip2()
    local maxClip = wep:GetMaxClip1()
    local maxClip2 = wep:GetMaxClip2()
    local primType = wep:GetPrimaryAmmoType()
    local altType = wep:GetSecondaryAmmoType()
    local primCount = ply:GetAmmoCount(primType)
	local altAmmoName = game.GetAmmoName(altType)
	local altCount = ply:GetAmmoCount(altType)
	-- MWC's second magazine is not Clip2 (which belongs to underbarrels).
	local akimbo = wep.IsAkimbo and wep.GetAkimboClip and wep:IsAkimbo()
	if akimbo then
		clip2 = math.max(0, wep:GetAkimboClip())
		maxClip2, altType, altCount = maxClip, primType, 0
	end

	local reloading = 
	wep.IsReloading or reloadingM203 -- CW2
	or (wep.ARC9 and wep:GetReloading()) -- ARC9
	or (wep.ArcCW and wep:GetReloading()) -- ArcCW
	or (wep.IsTFAWeapon and TFA.Enum.ReloadStatus[wep:GetStatus()]) -- TFA
	or (wep.HasFlag and wep:HasFlag("Reloading"))
	or (akimbo and wep.GetAkimboReloading and wep:GetAkimboReloading())

	local glactive = 
	wep.dt and (wep.dt.AltActive or wep.dt.M203Active) -- CW2
	or (wep.ARC9 and wep:GetUBGL()) -- ARC9
	or (wep.GLDeployed and wep:GLDeployed()) -- ak47toh TFA CoD
	or (not akimbo and wep.HasFlag and wep:HasFlag("UsingUnderbarrel"))

	if wep.ActiveAttachments and wep.ActiveAttachments.md_m203 then
		altType = "40MM"
		altCount = ply:GetAmmoCount("40MM")
		clip2 = wep.M203Chamber and 1 or 0
		maxClip2 = 1
	end -- CW2 base M203

	if glactive then
		clip = clip2
		maxClip = maxClip2
		primCount = altCount
	end

    if primType ~= -1 then
        local resCol = (primCount == 0 or primCount < maxClip)
            and Color(255, 120, 120, 255)
            or  Color(255, 255, 255, 255)

        if primCount >= 1000 then
            DrawSqueezedText(primCount, "MW2_Res_4D", barX + barW + CoDHUD_SX(CFG.RES4_X), barY + CoDHUD_SY(CFG.RES4_Y), resCol, CoDHUD_S(-6), CoDHUD_S(-12), 1)
        elseif primCount >= 100 then
            DrawSqueezedText(primCount, "MW2_Res_3D", barX + barW + CoDHUD_SX(CFG.RES3_X), barY + CoDHUD_SY(CFG.RES3_Y), resCol, CoDHUD_S(-4), CoDHUD_S(-12), 1)
        else
            DrawSqueezedText(primCount, "MW2_Res", barX + barW + CoDHUD_SX(CFG.RES_X), barY + CoDHUD_SY(CFG.RES_Y), resCol, CoDHUD_S(-6), CoDHUD_S(-16), 1)
        end
    end

    local timeSinceSwitch = CurTime() - wepSwitchTime
    if timeSinceSwitch < CFG.WEP_NAME_FADE then
        local alpha = math.Clamp(1 - (timeSinceSwitch / CFG.WEP_NAME_FADE), 0, 1)
        local name  = CoDHUD_UpperText(language.GetPhrase(wep:GetPrintName() or wep:GetClass()))
        draw.SimpleTextOutlined(name, "MW2_Wep_Name", barX + barW + CoDHUD_SX(CFG.WEP_NAME_X_OFF), barY + CoDHUD_SY(CFG.WEP_NAME_Y_OFF), Color(255, 255, 255, 255 * alpha), 2, 0, outlined and 1.5 or 0, Color(0, 0, 0, 255 * alpha))
    end

	local altCache = (altType == primType or altType == game.GetAmmoID("Grenade") and maxClip2 > 0)

    if altType ~= -1 then
		if altType ~= primType and altType ~= game.GetAmmoID("Grenade") then
			local altAdd = altCount + math.max(clip2, 0)

			local alticon = "grenade"

			if altAmmoName == "Buckshot" then alticon = "buckshot" end

			surface.SetMaterial(MAT_ALT[alticon])
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(barX + barW + CoDHUD_SX(CFG.ALT_ICON_X), barY + CoDHUD_SY(CFG.ALT_ICON_Y), CoDHUD_S(CFG.ALT_ICON_SIZE), CoDHUD_S(CFG.ALT_ICON_SIZE))

			local altCol = (altCount > 0) and Color(255, 255, 255, 255) or Color(255, 120, 120, 255)
			DrawSqueezedText(altAdd, "MW2_Ammo_Alt", barX + barW + CoDHUD_SX(CFG.ALT_TEXT_X), barY + CoDHUD_SY(CFG.ALT_TEXT_Y), altCol, CFG.ALT_TEXT_SQ, CFG.ALT_TEXT_SQ1, 1)
		elseif maxClip2 > 0 and clip2 >= 0 then
			local perc      = clip2 / maxClip2
			local isLowClip = (perc <= CFG.STAT_LOW_PERC)
			local reloadSine = isLowClip and ((math.sin(CurTime() * CFG.BULLET_RELOAD_SPD) + 1) / 2) or 0

			local ammoCfg = GetAmmoConfig(wep, not akimbo and altType ~= game.GetAmmoID("Grenade"))
			local ammoKey = GetAmmoKey(ammoCfg)
			local iW      = CoDHUD_S(ammoCfg.w)
			local iH      = CoDHUD_S(ammoCfg.h)
			local iGap    = CoDHUD_S(ammoCfg.gap)
			local iYOff   = CoDHUD_SY(92-ammoCfg.y_off)
			local iXStart = CoDHUD_SX(-291+ammoCfg.x_start)

			surface.SetMaterial(MAT_AMMO[ammoKey])

			local isBelt  = (ammoCfg.row_size ~= nil)
			local rowSize = isBelt and ammoCfg.row_size or math.max(maxClip2, clip2)
			local rowGap  = isBelt and CoDHUD_S(ammoCfg.row_gap) or 0

			for i = 0, math.max(maxClip2, clip2) - 1 do
				local isSpent = (i >= clip2)
				local shade   = isSpent and ammoCfg.dim or 255

				local r, g, b
				if not isSpent and isLowClip then
					r = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_R))
					g = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_G))
					b = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_B))
				else
					r = shade
					g = shade
					b = shade
				end

				surface.SetDrawColor(r, g, b, CFG.BULLET_ALPHA)

				local col = i % rowSize
				local row = math.floor(i / rowSize)

				local xPos = barX + barW + iXStart - iW - (col * (iW + iGap))
				local yPos = barY + iYOff + iH * 0.5 + (row * (iH + rowGap))

				surface.DrawTexturedRect(xPos, yPos, iW, iH)
			end
		end
    end

    if maxClip > 0 and clip >= 0 then
        local perc      = clip / maxClip
        local isLowClip = (perc <= CFG.STAT_LOW_PERC)
        local reloadSine = isLowClip and ((math.sin(CurTime() * CFG.BULLET_RELOAD_SPD) + 1) / 2) or 0

        local ammoCfg = GetAmmoConfig(wep, glactive)
        local ammoKey = GetAmmoKey(ammoCfg)
        local iW      = CoDHUD_S(ammoCfg.w)
        local iH      = CoDHUD_S(ammoCfg.h)
        local iGap    = CoDHUD_S(ammoCfg.gap)
        local iYOff   = CoDHUD_SY(74-ammoCfg.y_off)
        local iXStart = CoDHUD_SX(-291+ammoCfg.x_start)

        surface.SetMaterial(MAT_AMMO[ammoKey])

        local isBelt  = (ammoCfg.row_size ~= nil)
        local rowSize = isBelt and ammoCfg.row_size or math.max(maxClip, clip)
        local rowGap  = isBelt and CoDHUD_S(ammoCfg.row_gap) or 0

        for i = 0, math.max(maxClip, clip) - 1 do
            local isSpent = (i >= clip)
            local shade   = isSpent and ammoCfg.dim or 255

            local r, g, b
            if not isSpent and isLowClip then
                r = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_R))
                g = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_G))
                b = math.floor(Lerp(reloadSine, shade, CFG.BULLET_RELOAD_B))
            else
                r = shade
                g = shade
                b = shade
            end

            surface.SetDrawColor(r, g, b, CFG.BULLET_ALPHA)

            local col = i % rowSize
            local row = math.floor(i / rowSize)

            local xPos = barX + barW + iXStart - iW - (col * (iW + iGap))
            local yPos = barY + iYOff - iH * 0.5 - (row * (iH + rowGap))

            surface.DrawTexturedRect(xPos, yPos, iW, iH)
        end
    end

    if maxClip > 0 and clip >= 0 and not reloading then
        local available = akimbo and (clip + clip2) or clip
        local capacity = akimbo and (maxClip * 2) or maxClip
        local perc      = available / capacity
        local statText  = ""
        local statCol   = Color(255, 255, 255)
        local isNoAmmo  = false
        local isLowAmmo = false
        local isReloadText  = false

        if available == 0 and primCount == 0 then
            statText = "#MW2_WEAPON_NO_AMMO"
            isNoAmmo = true
        elseif perc <= CFG.STAT_LOW_PERC and primCount == 0 then
            statText = "#MW2_PLATFORM_LOW_AMMO_NO_RELOAD"
            statCol  = Color(255, 230, 0)
            isLowAmmo = true
        elseif perc <= CFG.STAT_LOW_PERC and primCount > 0 then
            statText = "#MW2_PLATFORM_RELOAD"
            isReloadText = true
        end

        if statText ~= "" then
            local cx   = ScrW() / 2
            local cy   = (ScrH() / 2) + CoDHUD_SY(CFG.STAT_Y_OFF)
            local sine = (math.sin(CurTime() * CFG.STAT_FLASH_SPD) + 1) / 2

            local finalCol = table.Copy(statCol)

            if isNoAmmo then
                local glow = 225 + (sine * 30)
                finalCol = Color(glow, 40, 40, glow)
            elseif isLowAmmo or isReloadText then
                finalCol.a = 100 + (sine * 155)
            end

            draw.SimpleTextOutlined(statText, "MW2_Stat_Font", cx + CoDHUD_SX(2), cy + CoDHUD_SY(2), finalCol, 1, 1, 1.5, Color(0, 0, 0, finalCol.a * 0.8))
        end
    end
end
CoDHUD[hudtype].WeaponInfo = weaponinfo

local function subtitles(...)
    local SubtitleQueue = select(1, ...)

    local ct = CurTime()
	
	local outlined = GetConVar("codhud_enable_outlinedtext"):GetBool()
	local lang = language.GetPhrase

    for i = #SubtitleQueue, 1, -1 do
        local data = SubtitleQueue[i]

        local timeLeft = data.dieTime - ct
		local age = ct - data.spawnTime

		local ANIM_TIME = 0.25
		local ANIM_RISE = CoDHUD_S(15)

		local animProgress = math.Clamp(age / ANIM_TIME, 0, 1)
		local yOffset = (1 - animProgress) * ANIM_RISE

		local y = (ScrH() * 0.82) + yOffset
		local centerX = ScrW() * 0.5
		
        if timeLeft <= 0 then
            table.remove(SubtitleQueue, i)
            continue
        end

        -- Calculate Animation and Fading
        local fadeFactor = 1

        if age < ANIM_TIME then
            fadeFactor = animProgress
        elseif timeLeft < 0.5 then
            fadeFactor = math.Clamp(timeLeft, 0, 1)
        end

        local alpha = 255 * fadeFactor
        local msg = string.format( "%s: %s", lang(data.speaker), lang(data.text) )

		local speaker = data.speaker
		local text = data.text
		
		surface.SetFont("MW2_KillfeedFont")
		local textW, textH = surface.GetTextSize(text)

        if GetConVar("codhud_enable_subtitles_callsign"):GetBool() then
			if GetConVar("codhud_enable_subtitles_callsign_alignment"):GetBool() then
				draw.SimpleTextOutlined( speaker, "MW2_KillfeedFont", centerX, y - textH, Color(180,220,180,alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1.5, Color(0,220,80,alpha * 0.1) )
			else
				draw.SimpleTextOutlined( speaker .. ": ", "MW2_KillfeedFont", centerX - (textW * 0.5), y, Color(180,220,180,alpha), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, 1.5, Color(0,220,80,alpha * 0.1) )
			end
		end
		
        draw.SimpleTextOutlined( text, "MW2_KillfeedFont", centerX, y, Color(255,255,255,alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, outlined and 1 or 0, Color(0,0,0,alpha) )
    end
end
CoDHUD[hudtype].Subtitles = subtitles

