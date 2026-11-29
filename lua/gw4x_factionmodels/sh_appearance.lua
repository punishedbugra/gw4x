-- Faction-specific appearance rules. Values are capped by the actual model.
local FM=GW4X.FactionModels
FM.AppearanceRules={
 arab={skin=3,groups={heads=3,headwear=1,shades=1,scarf=1,upperbody=1,pants=1},gear={assault_rifles={0},light_machine_guns={1},submachine_guns={2},shotguns={2}}},
 militia={skin=1,groups={heads=1,headwear=4,shades=1,bandana=1,upperbody=12,pants=4},gear={assault_rifles={0,2},light_machine_guns={0,1,2},submachine_guns={0,2},shotguns={0,2}}},
 rangers={skin=0,groups={heads=3,headwear=4,eyegear=3},gear={assault_rifles={0},light_machine_guns={1},submachine_guns={3},shotguns={2}}},
 seals={groups={heads=3,headwear=3,neck=1,divinggear=0,fins=0,upperbody=1,pants=1,hands=1},gear={assault_rifles={0},light_machine_guns={3},submachine_guns={2},shotguns={1}}},
 taskforce141={groups={heads=3,headgear=3,shades=1,neck=1,kneepad=1,countrypatch=2,upperbody=4,pants=1},gear={assault_rifles={0,1},light_machine_guns={2},submachine_guns={4},shotguns={3}}},
 taskforce141_brazil={skin=1,groups={heads=3,headgear=3,shades=1,upperbody=4,pants=1,gloves=1},freeGear={0,1}},
 ussr={groups={heads=4,headwear=2,upperbody=1,pants=1},gear={assault_rifles={0},light_machine_guns={1},submachine_guns={3},shotguns={2}}},
 ussr_arctic={groups={heads=3,head1goggles=2,upperbody=1,pants=1},gear={assault_rifles={0},light_machine_guns={1},submachine_guns={3},shotguns={2}}}
}
function FM.GroupKey(name)return string.gsub(string.lower(name or ""),"[^%w]","")end

-- Previous values preserve a life's appearance when only its applied class changes.
function FM.BuildAppearance(variant,family,previous,limits,currentSkin,maxSkin,random)
 random=random or math.random
 local result={groups={},skin=math.Clamp(currentSkin or 0,0,maxSkin or currentSkin or 0)}
 for name in pairs(limits)do result.groups[name]=0 end
 local rule=FM.AppearanceRules[variant]
 if not rule then result.skin=0 return result end -- Specialists retain defaults; no random calls.
 local old=previous and previous.groups or {}
 local function roll(name,maximum)
  local available=limits[name]
  if available==nil then return 0 end
  maximum=math.max(0,math.min(maximum,available))
  local value=old[name]
  if value==nil or value<0 or value>maximum then value=maximum>0 and random(0,maximum)or 0 end
  result.groups[name]=value
  return value
 end
 if rule.skin~=nil then
  local maximum=math.min(rule.skin,maxSkin or rule.skin)
  result.skin=previous and previous.skin or (maximum>0 and random(0,maximum)or 0)
  result.skin=math.Clamp(result.skin,0,maximum)
 end
 for name,maximum in pairs(rule.groups)do roll(name,maximum)end
 if limits.gear~=nil then
  local choices=rule.freeGear or rule.gear[family]or rule.gear.assault_rifles
  local available={}
  for _,choice in ipairs(choices)do if choice<=limits.gear then available[#available+1]=choice end end
  local keep=false
  for _,choice in ipairs(available)do if old.gear==choice then result.groups.gear=choice keep=true break end end
  if not keep and #available>0 then result.groups.gear=available[#available>1 and random(1,#available)or 1]end
 end
 local g=result.groups
 if variant=="arab"then
  if (g.heads or 0)<=2 then g.headwear,g.shades=0,0 end
 elseif variant=="militia"then
  if result.skin==1 then g.heads,g.headwear=1,math.min(3,limits.headwear or 0)end
  if g.bandana==1 and g.headwear==0 then
   local maximum=math.min(rule.groups.headwear,limits.headwear or 0)
   if maximum>=1 then g.headwear=random(1,maximum)else g.bandana=0 end
  end
  if g.headwear==0 then g.shades=0 end
 elseif variant=="rangers"then
  if g.heads~=3 and g.eyegear==3 then g.eyegear=random(0,math.min(2,limits.eyegear or 0))end
 elseif variant=="seals"then
  if g.gear~=3 then g.upperbody=0 end
 elseif variant=="taskforce141"or variant=="taskforce141_brazil"then
  if g.headgear~=1 and g.headgear~=2 then g.shades=0 end
  if variant=="taskforce141"and g.pants~=0 then g.kneepad=0 end
  if variant=="taskforce141_brazil"and g.heads~=1 then result.skin=0 end
 elseif variant=="ussr"then
  g.pants=math.min(g.upperbody or 0,limits.pants or 0)
 elseif variant=="ussr_arctic"then
  if g.heads==1 or g.heads==2 then g.head1goggles=math.min(2,limits.head1goggles or 0)end
 end
 return result
end
