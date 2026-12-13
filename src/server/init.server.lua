local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local rng = Random.new()
local allowed={Model=true,Folder=true,Accessory=true,Part=true,MeshPart=true,UnionOperation=true,WedgePart=true,CornerWedgePart=true,SpecialMesh=true,BlockMesh=true,CylinderMesh=true,Decal=true,Texture=true,SurfaceAppearance=true,Attachment=true}
local function loadVisual(id,name)
 local ok,asset=pcall(function() return InsertService:LoadAsset(id) end)
 if not ok then warn("[AssetAudit]",id,name,"load failed",asset); return nil end
 local scripts,removed,parts=0,0,0
 for _,obj in ipairs(asset:GetDescendants()) do
  if obj:IsA("LuaSourceContainer") then scripts+=1; warn("[AssetAudit]",id,obj.ClassName,obj:GetFullName()) end
 end
 local model=Instance.new("Model"); model.Name=name
 -- Rebuild only permitted visual nodes, flattening unsupported containers.
 local function copyChildren(source,target)
  for _,obj in ipairs(source:GetChildren()) do
   if allowed[obj.ClassName] then
    local clone=obj:Clone()
    if clone then
     clone:ClearAllChildren()
     for key in pairs(clone:GetAttributes()) do clone:SetAttribute(key,nil) end
     for _,tag in ipairs(game:GetService("CollectionService"):GetTags(clone)) do game:GetService("CollectionService"):RemoveTag(clone,tag) end
     if clone:IsA("BasePart") then
      parts+=1; clone.Anchored=true; clone.CanCollide=false; clone.CanTouch=false; clone.CanQuery=false; clone.Massless=true
     end
     clone.Parent=target; copyChildren(obj,clone)
    end
   else
    removed+=1
    if obj:IsA("Tool") then copyChildren(obj,target) end
   end
  end
 end
 copyChildren(asset,model); asset:Destroy()
 print("[AssetAudit]",id,name,"scripts",scripts,"excluded",removed,"parts",parts)
 if parts==0 or parts>500 then model:Destroy(); warn("[AssetAudit] rejected geometry",id); return nil end
 return model
end
local item=loadVisual(9742857002,"Sakura")
if item then
 local _,size=item:GetBoundingBox()
 item:ScaleTo(item:GetScale()*3/math.max(size.X,size.Y,size.Z))
end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AltarBalance = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).Altar
local Progression = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).Progression
local altarSlots = {}
local lastCombat = {}
local function updateLevelStats(p,level)
 local maxEnergy=Progression.EnergyForLevel(level)
 local previousMax=p:GetAttribute("MaxEnergy") or 100
 p:SetAttribute("MaxEnergy",maxEnergy)
 p:SetAttribute("Energy",math.clamp((p:GetAttribute("Energy") or previousMax)+(maxEnergy-previousMax),0,maxEnergy))
 local hum=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
 if hum then
  local previousHealth=hum.MaxHealth
  hum.MaxHealth=Progression.HealthForLevel(level)
  hum.Health=math.min(hum.MaxHealth,hum.Health+math.max(0,hum.MaxHealth-previousHealth))
 end
end
local function awardAura(p,amount)
 if not p.Parent or amount<=0 then return end
 local level=p:GetAttribute("Level") or 1
 local xp=(p:GetAttribute("XP") or 0)+amount
 local threshold=Progression.RequiredAura(level)
 while xp>=threshold and level<10000 do
  xp-=threshold
  level+=1
  threshold=Progression.RequiredAura(level)
 end
 p:SetAttribute("Level",level)
 p:SetAttribute("XP",math.round(xp*100)/100)
 p:SetAttribute("MaxXP",threshold)
 p:SetAttribute("Aura",(p:GetAttribute("Aura") or 0)+amount)
 updateLevelStats(p,level)
end
local function initializeProgression(p)
 p:SetAttribute("Level",1)
 p:SetAttribute("XP",0)
 p:SetAttribute("MaxXP",Progression.RequiredAura(1))
 p:SetAttribute("Energy",100)
 p:SetAttribute("MaxEnergy",100)
 p.CharacterAdded:Connect(function(char)
  local hum=char:WaitForChild("Humanoid",10)
  if hum then
   hum.MaxHealth=Progression.HealthForLevel(p:GetAttribute("Level") or 1)
   hum.Health=hum.MaxHealth
  end
 end)
end
Players.PlayerAdded:Connect(initializeProgression)
for _,p in ipairs(Players:GetPlayers()) do initializeProgression(p) end
Players.PlayerRemoving:Connect(function(p) lastCombat[p]=nil end)
-- Ability energy is validated and deducted only on the server.
local abilityRemote=Instance.new("RemoteFunction")
abilityRemote.Name="AuraUseEnergy"
abilityRemote.Parent=ReplicatedStorage
abilityRemote.OnServerInvoke=function(p,ability)
 if typeof(ability)~="string" then return false end
 local cost=Progression.AbilityCosts[ability]
 if not cost then return false end
 local hum=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
 if not hum or hum.Health<=0 or p:GetAttribute("Meditating") then return false end
 local current=p:GetAttribute("Energy") or 0
 if current<cost then return false end
 -- Reserve energy only: combat actions must be implemented and validated separately.
 if ability~="Basic" then
  p:SetAttribute("Energy",current-cost)
  lastCombat[p]=workspace:GetServerTimeNow()
 end
 return true
end
task.spawn(function()
 while true do
  task.wait(1)
  for _,p in ipairs(Players:GetPlayers()) do
   local hum=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
   if hum and hum.Health>0 then
    local maxEnergy=p:GetAttribute("MaxEnergy") or 100
    local combat=workspace:GetServerTimeNow()-(lastCombat[p] or -math.huge)<Progression.CombatDuration
    local regen=p:GetAttribute("Meditating") and Progression.MeditationEnergyRegen or (combat and Progression.EnergyRegenInCombat or Progression.EnergyRegenOutOfCombat)
    p:SetAttribute("Energy",math.min(maxEnergy,(p:GetAttribute("Energy") or maxEnergy)+regen))
   end
  end
 end
end)
local function updateAltarBonus(p)
 local slots=altarSlots[p] or {}
 p:SetAttribute("AltarBonusPercent",AltarBalance.GetBonusPercent(slots))
 p:SetAttribute("AltarSlotsUsed",0)
 for i=1,AltarBalance.SlotCount do
  if slots[i] then p:SetAttribute("AltarSlotsUsed",(p:GetAttribute("AltarSlotsUsed") or 0)+1) end
 end
end
local function initializeAltar(p)
 altarSlots[p]={}
 p:SetAttribute("Aura",0)
 p:SetAttribute("AltarBaseAuraPerSecond",AltarBalance.BaseAuraPerSecond)
 updateAltarBonus(p)
end
Players.PlayerAdded:Connect(initializeAltar)
for _,p in ipairs(Players:GetPlayers()) do initializeAltar(p) end
Players.PlayerRemoving:Connect(function(p) altarSlots[p]=nil end)
local remote = Instance.new("RemoteEvent")
remote.Name = "AuraInventory"
remote.Parent = ReplicatedStorage
local notice = Instance.new("RemoteEvent")
notice.Name = "AuraSpawnNotice"
notice.Parent = ReplicatedStorage
local tiers = {
 {name="Comum",lo=30,hi=60,ttl=180,cap=2,color=Color3.fromRGB(170,170,170)},
 {name="Incomum",lo=60,hi=120,ttl=240,cap=2,color=Color3.fromRGB(50,210,100)},
 {name="Raro",lo=120,hi=240,ttl=300,cap=2,color=Color3.fromRGB(65,150,255)},
 {name="Épico",lo=240,hi=420,ttl=300,cap=1,color=Color3.fromRGB(180,90,255)},
 {name="Lendário",lo=480,hi=720,ttl=300,cap=1,color=Color3.fromRGB(255,190,55)},
 {name="Mítico",lo=900,hi=1200,ttl=300,cap=1,color=Color3.fromRGB(255,75,75)},
 {name="Secreto",lo=1500,hi=2100,ttl=300,cap=1,color=Color3.fromRGB(255,85,200)}
}
-- Only the approved Sakura model is available; variants are temporary test drops.
local records, held = {}, {}
local reserved, lastSpawn = nil, -math.huge
local function now() return workspace:GetServerTimeNow() end
for _,t in ipairs(tiers) do t.due=now()+rng:NextNumber(t.lo,t.hi) end
local function ground(position)
 local x,z=math.clamp(position.X,-245,245),math.clamp(position.Z,-245,245)
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 local base=workspace:FindFirstChild("Baseplate")
 params.FilterDescendantsInstances=base and {base} or {}
 local hit=workspace:Raycast(Vector3.new(x,100,z),Vector3.new(0,-200,0),params)
 return Vector3.new(x,(hit and hit.Position.Y or 0)+0.02,z)
end
local function clearOwner(rec)
 local p=rec.owner
 if rec.death then rec.death:Disconnect(); rec.death=nil end
 rec.owner=nil
 if p then
  held[p]=nil
  p:SetAttribute("SakuraOwned",false)
  p:SetAttribute("SakuraEquipped",false)
  p:SetAttribute("SakuraRarity",nil); p:SetAttribute("ItemTexture",nil)
 end
end
local function place(rec,pos,natural)
 clearOwner(rec)
 rec.natural=natural
 rec.root.Anchored=true
 for _,part in ipairs(rec.tool:GetDescendants()) do if part:IsA("BasePart") and part~=rec.root then part.CanCollide=true end end
 rec.tool.Parent=workspace
 rec.root.CFrame=CFrame.new(ground(pos))
 rec.prompt.Enabled=true
 rec.tag.Enabled=true
 rec.expires=now()+(natural and rec.tier.ttl or 180)
end
local function spawnItem(tier,index,template,assetId,displayName,testPos)
 template=template or item
 if not template then tier.due=now()+60; return end
 assetId=assetId or 9742857002; displayName=displayName or "Sakura"
 local model=template:Clone()
 local _,size=model:GetBoundingBox()
 model:ScaleTo(model:GetScale()*3/math.max(size.X,size.Y,size.Z))
 local targetSize=displayName=="Capa" and 3.5 or 4
 local _,scaled=model:GetBoundingBox()
 model:ScaleTo(model:GetScale()*targetSize/math.max(scaled.X,scaled.Y,scaled.Z))
 local tool=Instance.new("Tool")
 tool.Name=displayName
 tool.RequiresHandle=true
 tool.CanBeDropped=false
 tool.TextureId="rbxthumb://type=Asset&id="..assetId.."&w=150&h=150"
 tool:SetAttribute("AuraSlot",1)
 tool:SetAttribute("Rarity",tier.name)
 local box,bounds=model:GetBoundingBox()
 local root=Instance.new("Part")
 root.Name="Handle"; root.Size=Vector3.new(.3,.3,.3); root.Transparency=1
 root.CanCollide=false; root.CanTouch=false; root.CanQuery=false; root.Massless=true; root.Anchored=true
 root.CFrame=CFrame.new(box.Position-Vector3.new(0,bounds.Y/2,0))
 root.Parent=tool; model.Parent=tool
 for _,part in ipairs(model:GetDescendants()) do
  if part:IsA("BasePart") then
   local weld=Instance.new("WeldConstraint"); weld.Part0=root; weld.Part1=part; weld.Parent=root
   part.Anchored=false
  end
 end
 local prompt=Instance.new("ProximityPrompt")
 prompt.ObjectText=displayName; prompt.ActionText="Pegar"; prompt.MaxActivationDistance=10
 prompt.RequiresLineOfSight=false; prompt.Parent=root
 local tag=Instance.new("BillboardGui")
 tag.Size=UDim2.fromOffset(140,40); tag.StudsOffsetWorldSpace=Vector3.new(0,bounds.Y+1.4,0)
 tag.MaxDistance=40; tag.AlwaysOnTop=true; tag.Parent=root
 local label=Instance.new("TextLabel")
 label.Size=UDim2.fromScale(1,1); label.BackgroundTransparency=1; label.Text=displayName.."\n"..tier.name
 label.TextColor3=tier.color; label.TextStrokeTransparency=.25; label.Font=Enum.Font.GothamBold
 label.TextSize=16; label.Parent=tag
 local rec={tool=tool,root=root,prompt=prompt,tag=tag,tier=tier}
 records[rec]=true
 local pos=Vector3.new(rng:NextNumber(-235,235),0,rng:NextNumber(-235,235))
 if pos.Magnitude<20 then pos=pos+Vector3.new(30,0,0) end
 place(rec,testPos or pos,not testPos)
 if testPos then rec.expires=math.huge end
 prompt.Triggered:Connect(function(p)
  if rec.owner or held[p] or not records[rec] or not rec.expires or now()>=rec.expires then return end
  local c=p.Character; local hrp=c and c:FindFirstChild("HumanoidRootPart")
  local hum=c and c:FindFirstChildOfClass("Humanoid"); local bag=p:FindFirstChildOfClass("Backpack")
  if not hrp or not hum or hum.Health<=0 or not bag or (hrp.Position-root.Position).Magnitude>12 then return end
  rec.owner=p; held[p]=rec; rec.natural=false; rec.expires=nil
  prompt.Enabled=false; tag.Enabled=false
  for _,part in ipairs(tool:GetDescendants()) do if part:IsA("BasePart") then part.CanCollide=false end end
  tool.Parent=bag; root.Anchored=false
  p:SetAttribute("SakuraOwned",true); p:SetAttribute("SakuraEquipped",false); p:SetAttribute("SakuraRarity",tier.name); p:SetAttribute("ItemTexture",tool.TextureId)
  rec.death=hum.Died:Connect(function() if rec.owner==p then place(rec,hrp.Position,false) end end)
 end)
 if testPos then return end
 notice:FireAllClients(displayName.." ["..tier.name.."] apareceu em X: "..math.round(root.Position.X).." | Z: "..math.round(root.Position.Z),index,tier.color)
 lastSpawn=now(); tier.due=lastSpawn+rng:NextNumber(tier.lo,tier.hi)
end
remote.OnServerEvent:Connect(function(p,action,slot)
 local rec=held[p]
 if not rec or slot~=1 then return end
 local c=p.Character; local hum=c and c:FindFirstChildOfClass("Humanoid"); local hrp=c and c:FindFirstChild("HumanoidRootPart")
 if not hum or hum.Health<=0 or not hrp then return end
 if action=="toggle" then
  if rec.tool.Parent==c then hum:UnequipTools()
  elseif rec.tool.Parent==p:FindFirstChildOfClass("Backpack") then hum:EquipTool(rec.tool) end
  p:SetAttribute("SakuraEquipped",rec.tool.Parent==c)
 elseif action=="drop" and rec.tool.Parent==c then
  hum:UnequipTools(); place(rec,hrp.Position+hrp.CFrame.LookVector*4,false)
 end
end)
local function release(p,c)
 local rec=held[p]
 if rec then local hrp=c and c:FindFirstChild("HumanoidRootPart"); place(rec,hrp and hrp.Position or rec.root.Position,false) end
end
local function watch(p) p.CharacterRemoving:Connect(function(c) release(p,c) end) end
Players.PlayerAdded:Connect(watch)
for _,p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerRemoving:Connect(function(p) release(p,p.Character) end)
local meditating={}
local meditationRemote=Instance.new("RemoteEvent"); meditationRemote.Name="AuraMeditation"; meditationRemote.Parent=ReplicatedStorage
meditationRemote.OnServerEvent:Connect(function(p,action)
 local state=meditating[p]; if action=="exit" and state and state.stop then state.stop(p) end
end)
local function altarInteraction(model,center,top,width,depth)
 local platform=Instance.new("Part")
 platform.Name="MeditationSurface"; platform.Anchored=true; platform.Transparency=1
 platform.Size=Vector3.new(width,.25,depth); platform.Position=Vector3.new(center.X,top-.125,center.Z)
 platform.CanCollide=true; platform.Parent=model
 local prompt=Instance.new("ProximityPrompt"); prompt.ActionText="Meditar"; prompt.ObjectText=model.Name
 prompt.MaxActivationDistance=12; prompt.RequiresLineOfSight=false; prompt.Parent=platform
 local occupant
 local function stop(p)
  local state=meditating[p]; if not state or state.platform~=platform then return end
  meditating[p]=nil; occupant=nil; prompt.Enabled=true; p:SetAttribute("Meditating",false)
  if state.root.Parent then state.root.Anchored=state.anchored end
  if state.hum.Parent then state.hum.AutoRotate=state.rotate; state.hum.Sit=false end
  if state.aura then state.aura:Destroy() end
  if state.death then state.death:Disconnect() end
 end
 prompt.Triggered:Connect(function(p)
  if occupant==p then stop(p); return end
  if occupant or meditating[p] or held[p] then return end
  local char=p.Character; local root=char and char:FindFirstChild("HumanoidRootPart")
  local hum=char and char:FindFirstChildOfClass("Humanoid")
  if not root or not hum or hum.Health<=0 or (root.Position-platform.Position).Magnitude>14 then return end
  occupant=p
  local state={platform=platform,root=root,hum=hum,anchored=root.Anchored,rotate=hum.AutoRotate}
  meditating[p]=state; state.stop=stop; prompt.Enabled=false; p:SetAttribute("Meditating",true)
  root.Anchored=true; hum.AutoRotate=false; hum.Sit=true
  local base=CFrame.new(center.X,top+hum.HipHeight+root.Size.Y/2+1.5,center.Z)
  root.CFrame=base
  local aura=Instance.new("Highlight"); aura.FillColor=Color3.fromRGB(60,150,255); aura.FillTransparency=.8; aura.OutlineTransparency=.35; aura.DepthMode=Enum.HighlightDepthMode.Occluded; aura.Parent=char; state.aura=aura
  state.death=hum.Died:Connect(function() stop(p) end)
  task.spawn(function()
   local start=now()
   local nextReward=start+1
   while meditating[p]==state and p.Character==char and root.Parent and hum.Health>0 do
    root.CFrame=base+Vector3.new(0,math.sin((now()-start)*2)*.2,0)
    local current=now()
    if current>=nextReward then
     local ticks=math.min(3,math.floor(current-nextReward)+1)
     nextReward+=ticks
     local bonus=AltarBalance.GetBonusPercent(altarSlots[p])
     local gain=AltarBalance.BaseAuraPerSecond*(1+bonus/100)*ticks
     awardAura(p,gain)
    end
    task.wait(.1)
   end
   stop(p)
  end)
 end)
 Players.PlayerRemoving:Connect(stop)
end

local inspector=Instance.new("RemoteEvent")
inspector.Name="AuraAssetInspector"
inspector.Parent=ReplicatedStorage
local inspectionModels={}
local function isAdmin(player)
 return game.CreatorType==Enum.CreatorType.User and player.UserId==game.CreatorId
end
local function indexModel(model)
 local entries={}
 for _,obj in ipairs(model:GetDescendants()) do
  if obj:IsA("BasePart") and obj.Name~="MeditationSurface" then table.insert(entries,obj) end
 end
 table.sort(entries,function(a,b)
  local function path(obj)
   local names={}
   while obj and obj~=model do table.insert(names,1,obj.Name); obj=obj.Parent end
   return table.concat(names,"/")
  end
  local ap,bp=path(a),path(b)
  if ap==bp then
   local aa,bb=a.Position,b.Position
   if aa.X~=bb.X then return aa.X<bb.X end
   if aa.Y~=bb.Y then return aa.Y<bb.Y end
   return aa.Z<bb.Z
  end
  return ap<bp
 end)
 return entries
end
local function registerInspection(model)
 inspectionModels[model.Name]=model
 local entries=indexModel(model)
 local maxIndex=0
 for _,part in ipairs(entries) do
  local index=part:GetAttribute("InspectIndex")
  if typeof(index)=="number" then maxIndex=math.max(maxIndex,index) end
 end
 if maxIndex==0 then
  for i,part in ipairs(entries) do part:SetAttribute("InspectIndex",i) end
  maxIndex=#entries
 end
 local root=Instance.new("Part")
 root.Name="InspectorTrigger"; root.Anchored=true; root.Transparency=1; root.CanCollide=false; root.CanQuery=false
 root.Size=Vector3.new(4,4,4)
 local box,size=model:GetBoundingBox()
 root.Position=Vector3.new(box.Position.X,math.max(2,box.Position.Y-size.Y/2+2),box.Position.Z+math.min(5,size.Z/2+2))
 root.Parent=model
 local prompt=Instance.new("ProximityPrompt")
 prompt.Name="InspectPrompt"; prompt.ActionText="Inspecionar"; prompt.ObjectText=model.Name
 prompt.MaxActivationDistance=12; prompt.RequiresLineOfSight=false; prompt.Parent=root
 prompt.Triggered:Connect(function(p)
  if not isAdmin(p) then return end
  inspector:FireClient(p,model.Name,maxIndex)
 end)
end
inspector.OnServerEvent:Connect(function(p,action,name)
 if action~="open" or not isAdmin(p) then return end
 local model=inspectionModels[name]
 if not model or not model.Parent then return end
 local char=p.Character; local hrp=char and char:FindFirstChild("HumanoidRootPart")
 if not hrp or (hrp.Position-model:GetPivot().Position).Magnitude>70 then return end
 local maxIndex=0
 for _,part in ipairs(indexModel(model)) do maxIndex=math.max(maxIndex,part:GetAttribute("InspectIndex") or 0) end
 inspector:FireClient(p,name,maxIndex)
end)

local exhibits={{14934252653,"Capa"},{76722373571113,"Altar 1"},{98026298493274,"Altar 2"},{14672893210,"Dragão esqueleto"}}
local gallery=Instance.new("Folder"); gallery.Name="AssetGallery"; gallery.Parent=workspace
for i,entry in ipairs(exhibits) do
 local model=loadVisual(entry[1],entry[2])
 if model then
  if entry[1]==98026298493274 then
   local removed=0
   for _,obj in ipairs(model:GetDescendants()) do
    if obj:IsA("BasePart") or obj:IsA("Model") then
     local n=string.lower(obj.Name)
     if string.find(n,"sword",1,true) or string.find(n,"blade",1,true) or string.find(n,"espada",1,true) then
      if obj.Parent then obj:Destroy(); removed+=1 end
     end
    end
   end
   print("[AltarAudit] sword named objects removed",removed)
  end
  local x=(i-2.5)*30
  local _,size=model:GetBoundingBox()
  model:ScaleTo(model:GetScale()*(i==1 and 6 or i==4 and 16 or 18)/math.max(size.X,size.Y,size.Z))
  local box,bounds=model:GetBoundingBox()
  local target=Vector3.new(x,bounds.Y/2+.02,-38)
  model:PivotTo(model:GetPivot()+target-box.Position)
  -- Keep only the nine structural pieces of Altar 1; later indices are lettering.
  if entry[1]==76722373571113 then
   local indexed=indexModel(model)
   for index,part in ipairs(indexed) do part:SetAttribute("InspectIndex",index) end
   for index=10,#indexed do
    local part=indexed[index]
    if part then part:Destroy() end
   end
   print("[Altar 1] retained parts 1-9; removed",math.max(0,#indexed-9),"lettering parts")
  end
  -- Preserve the original inspector numbering and remove the confirmed Altar 2 pieces.
  -- Index after positioning/scaling, matching the earlier inspector's ordering.
  if entry[1]==98026298493274 then
   local indexed=indexModel(model)
   for index,part in ipairs(indexed) do part:SetAttribute("InspectIndex",index) end
   for _,index in ipairs({10,11}) do
    local part=indexed[index]
    if part then
     print("[Altar 2] permanently removing inspected part",index,part.Name,part.ClassName)
     part:Destroy()
    else warn("[Altar 2] missing inspected part",index) end
   end
  end
  model.Parent=gallery
  registerInspection(model)
  spawnItem(tiers[1],1,model,entry[1],entry[2],Vector3.new(x,0,-20))
  for _,part in ipairs(model:GetDescendants()) do
   if part:IsA("BasePart") then part.CanCollide=true; part.CanQuery=true end
  end
  if i==2 or i==3 then
   local b,s=model:GetBoundingBox()
   local top=b.Position.Y-s.Y/2+(i==2 and 1.6 or 1.2)
   altarInteraction(model,b.Position,top,math.min(s.X*.45,7),math.min(s.Z*.45,7))
   for _,part in ipairs(model:GetDescendants()) do
    if part:IsA("BasePart") and part.Name~="MeditationSurface" then part.CanCollide=true end
   end
  end
 end
end
while true do
 local time=now()
 local count,counts=0,{}
 for rec in pairs(records) do
  if rec.expires and time>=rec.expires then records[rec]=nil; rec.tool:Destroy()
  elseif rec.natural then count+=1; counts[rec.tier]=(counts[rec.tier] or 0)+1 end
 end
 if reserved then
  if time>=reserved.at and count<5 and time-lastSpawn>=30 then
   spawnItem(tiers[reserved.index],reserved.index); reserved=nil
  end
 elseif count<5 and time-lastSpawn>=30 then
  for i=#tiers,1,-1 do
   local t=tiers[i]
   if time>=t.due and (counts[t] or 0)<t.cap then
    if i>=6 then
     reserved={index=i,at=time+60}
     notice:FireAllClients("Uma energia "..t.name.." surgirá em 60 segundos.",i,t.color)
    else spawnItem(t,i) end
    break
   end
  end
 end
 task.wait(1)
end
