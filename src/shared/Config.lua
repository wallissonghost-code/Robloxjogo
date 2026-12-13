-- Server-authoritative altar balance. Percentages are for a complete set of eight parts.
local Config = {}
Config.Altar = {
 SlotCount = 8,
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
Config.Progression = {
 MaxHealth = 300,
 MaxEnergy = 200,
 HealthPerLevel = 2,
 EnergyPerLevel = 1,
 EnergyRegenOutOfCombat = 3,
 EnergyRegenInCombat = 1,
 CombatDuration = 8,
 MeditationEnergyRegen = 5,
 AbilityCosts = {Basic=0, Heavy=8, Dodge=5, Simple=15, Special=30, Ultimate=60},
}
function Config.Progression.RequiredAura(level)
 if level<=1 then return 100 end
 if level==2 then return 250 end
 if level==3 then return 500 end
 return math.floor(1000 * 2^(math.min(level-4,20)))
end
function Config.Progression.HealthForLevel(level)
 return math.min(Config.Progression.MaxHealth,100+math.max(0,level-1)*Config.Progression.HealthPerLevel)
end
function Config.Progression.EnergyForLevel(level)
 return math.min(Config.Progression.MaxEnergy,100+math.max(0,level-1)*Config.Progression.EnergyPerLevel)
end
return Config
