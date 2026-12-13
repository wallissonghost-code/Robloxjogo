-- Server-authoritative altar balance. Percentages are for a complete set of five parts.
local Config = {}
Config.Altar = {
 SlotCount = 5,
 BaseAuraPerSecond = 10,
 MaxBonusPercent = 50,
 RarityOrder = {"Comum","Incomum","Raro","Épico","Lendário","Mítico","Secreto"},
 FullSetBonusPercent = {
  ["Comum"]=3,
  ["Incomum"]=6,
  ["Raro"]=9,
  ["Épico"]=12,
  ["Lendário"]=20,
  ["Mítico"]=30,
  ["Secreto"]=50,
 },
}
function Config.Altar.GetBonusPercent(slots)
 local sum=0
 for i=1,Config.Altar.SlotCount do
  local rarity=slots and slots[i]
  local full=Config.Altar.FullSetBonusPercent[rarity]
  if full then sum+=full/Config.Altar.SlotCount end
 end
 return math.min(Config.Altar.MaxBonusPercent,sum)
end
return Config
