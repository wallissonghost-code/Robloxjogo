local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local rng = Random.new()
local ok, asset = pcall(function()
    return InsertService:LoadAsset(9742857002)
end)
if not ok then
    warn("Sakura asset unavailable:", asset)
    return
end
local item = Instance.new("Model")
item.Name = "SakuraCollectible"
for _, obj in ipairs(asset:GetDescendants()) do
    if obj:IsA("LuaSourceContainer") or obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector") or obj:IsA("Sound") or obj:IsA("Constraint") or obj:IsA("JointInstance") then
        obj:Destroy()
    end
end
for _, obj in ipairs(asset:GetChildren()) do
    obj.Parent = item
end
asset:Destroy()
local parts = {}
for _, obj in ipairs(item:GetDescendants()) do
    if obj:IsA("BasePart") then
        obj.Anchored = true
        obj.CanCollide = false
        obj.CanTouch = false
        obj.CanQuery = false
        obj.Massless = true
        table.insert(parts, obj)
    end
end
if #parts == 0 then
    item:Destroy()
    warn("Sakura asset contains no geometry")
    return
end
local _, size = item:GetBoundingBox()
item:ScaleTo(item:GetScale() * 3 / math.max(size.X, size.Y, size.Z))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
  p:SetAttribute("SakuraRarity",nil)
 end
end
local function place(rec,pos,natural)
 clearOwner(rec)
 rec.natural=natural
 rec.root.Anchored=true
 rec.tool.Parent=workspace
 rec.root.CFrame=CFrame.new(ground(pos))
 rec.prompt.Enabled=true
 rec.tag.Enabled=true
 rec.expires=now()+(natural and rec.tier.ttl or 180)
end
local function spawnItem(tier,index)
 local model=item:Clone()
 local tool=Instance.new("Tool")
 tool.Name="Sakura"
 tool.RequiresHandle=true
 tool.CanBeDropped=false
 tool.TextureId="rbxthumb://type=Asset&id=9742857002&w=150&h=150"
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
 prompt.ObjectText="Sakura"; prompt.ActionText="Pegar"; prompt.MaxActivationDistance=10
 prompt.RequiresLineOfSight=false; prompt.Parent=root
 local tag=Instance.new("BillboardGui")
 tag.Size=UDim2.fromOffset(140,40); tag.StudsOffsetWorldSpace=Vector3.new(0,bounds.Y+0.7,0)
 tag.MaxDistance=40; tag.AlwaysOnTop=false; tag.Parent=root
 local label=Instance.new("TextLabel")
 label.Size=UDim2.fromScale(1,1); label.BackgroundTransparency=1; label.Text="Sakura\n"..tier.name
 label.TextColor3=tier.color; label.TextStrokeTransparency=.25; label.Font=Enum.Font.GothamBold
 label.TextSize=14; label.Parent=tag
 local rec={tool=tool,root=root,prompt=prompt,tag=tag,tier=tier}
 records[rec]=true
 local pos=Vector3.new(rng:NextNumber(-235,235),0,rng:NextNumber(-235,235))
 if pos.Magnitude<20 then pos=pos+Vector3.new(30,0,0) end
 place(rec,pos,true)
 prompt.Triggered:Connect(function(p)
  if rec.owner or held[p] or not records[rec] or not rec.expires or now()>=rec.expires then return end
  local c=p.Character; local hrp=c and c:FindFirstChild("HumanoidRootPart")
  local hum=c and c:FindFirstChildOfClass("Humanoid"); local bag=p:FindFirstChildOfClass("Backpack")
  if not hrp or not hum or hum.Health<=0 or not bag or (hrp.Position-root.Position).Magnitude>12 then return end
  rec.owner=p; held[p]=rec; rec.natural=false; rec.expires=nil
  prompt.Enabled=false; tag.Enabled=false; tool.Parent=bag; root.Anchored=false
  p:SetAttribute("SakuraOwned",true); p:SetAttribute("SakuraEquipped",false); p:SetAttribute("SakuraRarity",tier.name)
  rec.death=hum.Died:Connect(function() if rec.owner==p then place(rec,hrp.Position,false) end end)
 end)
 notice:FireAllClients("Sakura ["..tier.name.."] apareceu em X: "..math.round(root.Position.X).." | Z: "..math.round(root.Position.Z),index,tier.color)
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
