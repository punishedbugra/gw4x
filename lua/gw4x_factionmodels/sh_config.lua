local FM = GW4X.FactionModels

FM.Defaults = {
    rangers = "rangers", taskforce141 = "taskforce141", seals = "seals",
    ussr = "ussr", arab = "arab", militia = "militia"
}
FM.VariantFactions = {
    rangers = "rangers", taskforce141 = "taskforce141", seals = "seals",
    ussr = "ussr", arab = "arab", militia = "militia",
    ussr_arctic = "ussr", taskforce141_brazil = "taskforce141"
}

-- Exact map names may be assigned explicitly later. No climate/name heuristics.
-- Each map value is a table of faction ID -> allowed variant ID.
FM.MapVariants = FM.MapVariants or {}
FM.StockModel = "models/player/kleiner.mdl"
FM.StockArms = "models/weapons/c_arms_citizen.mdl"
FM.RoleVariants = {}
for _, base in ipairs({"rangers", "taskforce141", "seals", "ussr", "arab", "militia", "ussr_arctic"}) do
    FM.RoleVariants[base] = {sniper=base .. "_sniper", riot=base .. "_riot"}
    FM.VariantFactions[base .. "_sniper"] = FM.VariantFactions[base]
    FM.VariantFactions[base .. "_riot"] = FM.VariantFactions[base]
end
-- The supplied Brazil TF141 pack has no separate specialist models.
FM.RoleVariants.taskforce141_brazil = FM.RoleVariants.taskforce141

function FM.Resolve(faction, map, role)
    local overrides = FM.MapVariants[map or game.GetMap()]
    local variant = overrides and overrides[faction]
    if FM.VariantFactions[variant] ~= faction then variant = FM.Defaults[faction] end
    if role and FM.RoleVariants[variant] then variant = FM.RoleVariants[variant][role] or variant end
    return variant, FM.Variants[variant]
end

function FM.ClassAppearance(record)
    local loadouts = GW4X.Loadouts
    if not loadouts or not record then return nil, 0, "assault_rifles" end
    local primary = loadouts.GetWeaponFamily(record.primary or "")
    if primary == "sniper_rifles" then return "sniper", 0, primary end
    if primary == "riot_shield" then return "riot", 0, primary end
    local secondary = loadouts.GetWeaponFamily(record.secondary or "")
    if primary == "shotguns" or secondary == "shotguns" then return nil, 2, "shotguns" end
    return nil, ({assault_rifles=0, light_machine_guns=1, submachine_guns=3})[primary] or 0, primary or "assault_rifles"
end
