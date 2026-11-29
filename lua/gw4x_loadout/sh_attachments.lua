if SERVER then AddCSLuaFile() end

local loadouts = GW4X.Loadouts

local function baseFor(class)
    local def = weapons.GetStored(class)
    if not def then return end
    if ARC9 and (def.ARC9 or weapons.IsBasedOn(class, "arc9_base")) then return "arc9", def end
    if ArcCW and (def.ArcCW or weapons.IsBasedOn(class, "arccw_base")) then return "arccw", def end
    if TFA and TFA.Attachments and (def.IsTFAWeapon or weapons.IsBasedOn(class, "tfa_gun_base")) then return "tfa", def end
    if (MW_ATTS or MWC_ATTS) and (def.Customization or weapons.IsBasedOn(class, "mg_base")) then return "mw", def end
end

-- MWC (mwc_base) keeps its own table when stock MWB is installed beside it.
local function attachmentData(base, id, class)
    if base == "arc9" then return ARC9.GetAttTable(id) end
    if base == "arccw" then return ArcCW.AttachmentTable[id] end
    if base == "tfa" then return TFA.Attachments.Atts[id] end
    if base == "mw" then
        local list = MWC_ATTS and weapons.IsBasedOn(class, "mwc_base") and MWC_ATTS or MW_ATTS
        return list and list[id]
    end
end

function loadouts.GetAttachmentDefinition(class, id)
    return attachmentData(baseFor(class), id, class)
end

local function slotMatches(available, required)
    if available == nil or required == nil then return false end
    if not istable(available) then available = {available} end
    if not istable(required) then required = {required} end
    for _, kind in ipairs(required) do
        if table.HasValue(available, kind) then return true end
    end
    return false
end

function loadouts.AttachmentOptions(class)
    local options, seen = {}, {}
    if not loadouts.IsWeaponID(class) then return options end
    local base, def = baseFor(class)
    if not base then return options end
    local field = base == "mw" and "Customization" or "Attachments"
    if not istable(def[field]) then def = weapons.Get(class) or def end
    if not istable(def[field]) then return options end

    local function add(slot, id, index)
        if not isstring(id) or id == "" or #id > 96 or seen[id] then return end
        local data = attachmentData(base, id, class)
        if not data or data.Hidden or data.Ignore then return end
        if base == "arc9" and ARC9.Blacklist[id] then return end
        seen[id] = true
        local name = data.PrintName or data.Name or data.CompactName or id
        options[#options+1] = {id = id, slot = slot, index = index,
            name = tostring(name):gsub(" %(MW2%)$", ""), art = loadouts.GetAttachmentArt(id, data),
            description = data.Description or data.Desc}
    end

    for slot, choices in SortedPairs(def[field]) do
        if not isnumber(slot) or not istable(choices) then continue end
        if base == "arc9" and not choices.Integral and choices.Category then
            for _, id in ipairs(ARC9.GetAttsForCats(choices.Category)) do
                if not (choices.RejectAttachments or {})[id] then add(slot, id) end
            end
        elseif base == "arccw" and not choices.Internal then
            for id, data in pairs(ArcCW.AttachmentTable) do
                if slotMatches(choices.Slot, data.Slot) and not (choices.RejectAttachments or {})[id] then add(slot, id) end
            end
        elseif base == "tfa" then
            for index, id in ipairs(choices.atts or {}) do add(slot, id, index) end
        elseif base == "mw" and choices[1] ~= "att_camo" then -- camos belong to the camo menu
            for index = 2, #choices do add(slot, choices[index], index) end
        end
    end
    return options
end

if not SERVER then return end

-- Class picks grant ARC9 permission for this install, while its compatibility and server rules still apply.
local arc9GrantWeapon, arc9GrantID
hook.Add("ARC9_PlayerGetAtts", "GW4X.ClassAttachment", function(_, id, weapon)
    if weapon == arc9GrantWeapon and id == arc9GrantID then return 1 end
end)

function loadouts.ApplyWeaponAttachments(weapon, ids)
    if #ids == 0 then return end
    local class = weapon:GetClass()
    local base = baseFor(class)
    local options = {}
    for _, option in ipairs(loadouts.AttachmentOptions(class)) do options[option.id] = option end
    local owner = weapon:GetOwner()
    for _, id in ipairs(ids) do
        local option = options[id]
        if not option then continue end
        local data = attachmentData(base, id, class)
        if data.AdminOnly and not owner:IsAdmin() then continue end
        if base == "arc9" and weapon.Attach and weapon.LocateSlotFromAddress then
            local slot = weapon.Attachments and weapon.Attachments[option.slot]
            local address = slot and slot.Address or option.slot
            if not weapon:LocateSlotFromAddress(address) then continue end
            arc9GrantWeapon, arc9GrantID = weapon, data.InvAtt or id
            local ok, applied = pcall(weapon.Attach, weapon, address, id, true)
            arc9GrantWeapon, arc9GrantID = nil, nil
            if not ok then ErrorNoHaltWithStack(tostring(applied)) end
            if ok and applied and weapon.SendWeapon then weapon:SendWeapon() end
        elseif base == "arccw" and weapon.Attach and weapon.PlayerOwnsAtt then
            local granted = not weapon:PlayerOwnsAtt(id)
            if granted and ArcCW.PlayerGiveAtt then ArcCW:PlayerGiveAtt(owner, id) end
            weapon:Attach(option.slot, id, true)
            if granted and weapon.Attachments and weapon.Attachments[option.slot]
                and weapon.Attachments[option.slot].Installed ~= id and ArcCW.PlayerTakeAtt then
                ArcCW:PlayerTakeAtt(owner, id)
            end
        elseif base == "tfa" and weapon.SetTFAAttachment then
            weapon:SetTFAAttachment(option.slot, option.index, true)
        elseif base == "mw" and weapon.CreateAttachmentEntity then
            if not weapon.IsAttachmentAllowed or weapon:IsAttachmentAllowed(data) then weapon:CreateAttachmentEntity(id) end
        elseif base == "mw" and weapon.Attach then
            weapon:Attach(option.slot, option.index)
        end
    end
end

-- The class's MW2 camo, through MWC's own camo attachments, which use each gun's MW2 camo masks.
local mwcCamos = {desert = "desert", arctic = "arctic", woodland = "woodland", digital = "digital",
    red_urban = "urban", blue_tiger = "bluetiger", red_tiger = "redtiger", orange_fall = "fall"}
function loadouts.ApplyWeaponCamo(weapon, id)
    local key = mwcCamos[id or ""]
    if not key or not weapon.CreateAttachmentEntity or baseFor(weapon:GetClass()) ~= "mw" then return end
    local camo = "att_iw4_camo_" .. key
    for _, choices in pairs(weapon.Customization or {}) do
        if istable(choices) and choices[1] == "att_camo" and table.HasValue(choices, camo) then
            weapon:CreateAttachmentEntity(camo)
            return
        end
    end
end
