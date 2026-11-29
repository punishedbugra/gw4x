local G=GW4X
local keys={}
local function phrase(key,text,...)
    local translated=CLIENT and language.GetPhrase(key) or text
    if translated==key then translated=text end
    if select("#",...)>0 then
        local ok,result=pcall(string.format,translated,...)
        if ok then return result end
    end
    return translated
end
function G.Text(text,...)
    text=tostring(text or "")
    return phrase(G.Labels and G.Labels[text] or text,text,...)
end
function G.Translate(namespace,text,...)
    text=tostring(text or "")
    keys[namespace]=keys[namespace] or {}
    local key=keys[namespace][text]
    if not key then
        local slug=text:lower():gsub("[^%w]+","."):gsub("^%.",""):gsub("%.$","")
        key=G.Labels and G.Labels[text] or namespace.."."..slug
        keys[namespace][text]=key
    end
    return phrase(key,text,...)
end
function G.IsTurkish()
    local cv=GetConVar("gmod_language")
    return cv and string.sub(string.lower(cv:GetString()),1,2)=="tr"
end
local uppercase={['ß']='SS'}
local letters={}
for c in ("àáâãäåæçèéêëìíîïðñòóôõöøùúûüýþÿāăąćĉċčďđēĕėęěĝğġģĥħĩīĭįıĵķĺļľłńņňŋōŏőœŕŗřśŝşšţťŧũūŭůűųŵŷźżžабвгдеёжзийклмнопрстуфхцчшщъыьэюя"):gmatch("[%z\1-\127\194-\244][\128-\191]*")do letters[#letters+1]=c end
local i=0
for c in ("ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖØÙÚÛÜÝÞŸĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮIĴĶĹĻĽŁŃŅŇŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŹŻŽАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"):gmatch("[%z\1-\127\194-\244][\128-\191]*")do i=i+1;uppercase[letters[i]]=c end
function G.UpperText(value)
    value=tostring(value or "")
    if G.IsTurkish()then value=string.gsub(value,"i","İ")end
    value=string.upper(value)
    return(string.gsub(value,"[%z\1-\127\194-\244][\128-\191]*",function(c)return uppercase[c]or c end))
end
if SERVER then return end
-- Build aliases once from the existing English catalogs, not during menu painting.
local function catalog(name,native)
    local raw=file and file.Read and file.Read("resource/localization/en/"..name..".properties","GAME")
    for line in (raw or ""):gmatch("[^\r\n]+") do
        local key,value=line:match("^([^#=%s][^=]*)=(.*)$")
        if value then value=value:gsub("\\n","\n")end
        if key and value~="" and (not G.Labels[value] or native and G.Labels[value]:sub(1,5)=="gw4x.") then G.Labels[value]=key end
    end
end
for _,name in ipairs({"codhud_mw2","codhud_settings","codhud_challenges","codhud_system"}) do catalog(name,true) end
for _,name in ipairs({"gw4x_ui","gw4x_pausemenu","gw4x_loadout","gw4x_swap"}) do catalog(name) end
local fonts=G.FontDefinitions or {}
G.FontDefinitions=fonts
function G.CreateFont(name,definition)
    fonts[name]=table.Copy(definition)
    local options=table.Copy(definition)
    options.extended=true
    local lang=string.lower(GetConVar("gmod_language"):GetString()):sub(1,2)
    local fallback={ru="Tahoma",ja="MS Gothic",zh="Microsoft YaHei",ko="Malgun Gothic"}
    if fallback[lang]then options.font=fallback[lang]
    elseif lang=="pl"then
        options.font=string.find(string.lower(options.font or ""),"conduit",1,true)and "MorrisSansW04-MediumCond"or "Tahoma"
    elseif G.IsTurkish()then
        local family=string.lower(options.font or "")
        if string.find(family,"conduit",1,true)or string.find(family,"helvetica",1,true)then
            options.font="MorrisSansW04-MediumCond"
        elseif string.find(family,"carbon",1,true)or family=="bankgothic"then
            options.font="BankGothic Md BT"
        end
    end
    surface.CreateFont(name,options)
end
cvars.AddChangeCallback("gmod_language",function()
    timer.Simple(0,function()for name,definition in pairs(fonts)do G.CreateFont(name,definition)end end)
end,"GW4X.Locale.Fonts")
