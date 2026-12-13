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
local tool = Instance.new("Tool")
tool.Name = "Sakura"
tool.RequiresHandle = true
tool.CanBeDropped = false
tool.TextureId = "rbxthumb://type=Asset&id=9742857002&w=150&h=150"
tool:SetAttribute("AuraSlot",1)
local box, bounds = item:GetBoundingBox()
local root = Instance.new("Part")
root.Name = "Handle"
root.Size = Vector3.new(0.3,0.3,0.3)
root.Transparency = 1
root.CanCollide = false
root.CanTouch = false
root.CanQuery = false
root.Massless = true
root.Anchored = true
root.CFrame = CFrame.new(box.Position - Vector3.new(0,bounds.Y/2,0))
root.Parent = tool
item.Parent = tool
for _, part in ipairs(parts) do
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = root
    part.Anchored = false
end
local prompt = Instance.new("ProximityPrompt")
prompt.ObjectText = "Sakura"
prompt.ActionText = "Pegar"
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = root
local owner, deathConnection
local function place(position)
    if deathConnection then deathConnection:Disconnect(); deathConnection = nil end
    local previous = owner
    owner = nil
    root.Anchored = true
    tool.Parent = workspace
    local x,z = math.clamp(position.X,-245,245),math.clamp(position.Z,-245,245)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    local base = workspace:FindFirstChild("Baseplate")
    params.FilterDescendantsInstances = base and {base} or {}
    local hit = workspace:Raycast(Vector3.new(x,100,z),Vector3.new(0,-200,0),params)
    root.CFrame = CFrame.new(x,(hit and hit.Position.Y or 0)+0.02,z)
    prompt.Enabled = true
    if previous then previous:SetAttribute("SakuraOwned",false); previous:SetAttribute("SakuraEquipped",false) end
end
place(Vector3.new(rng:NextNumber(-60,60),0,rng:NextNumber(-60,60)))
prompt.Triggered:Connect(function(player)
    if owner then return end
    local character = player.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local backpack = player:FindFirstChildOfClass("Backpack")
    if not hrp or not humanoid or humanoid.Health <= 0 or not backpack or (hrp.Position-root.Position).Magnitude > 12 then return end
    owner = player
    prompt.Enabled = false
    tool.Parent = backpack
    root.Anchored = false
    player:SetAttribute("SakuraOwned",true)
    player:SetAttribute("SakuraEquipped",false)
    deathConnection = humanoid.Died:Connect(function()
        if owner == player then place(hrp.Position) end
    end)
end)
remote.OnServerEvent:Connect(function(player, action, slot)
    if owner ~= player or slot ~= 1 then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not hrp then return end
    if action == "toggle" then
        if tool.Parent == character then humanoid:UnequipTools()
        elseif tool.Parent == player:FindFirstChildOfClass("Backpack") then humanoid:EquipTool(tool) end
        player:SetAttribute("SakuraEquipped",tool.Parent == character)
    elseif action == "drop" and tool.Parent == character then
        humanoid:UnequipTools()
        place(hrp.Position + hrp.CFrame.LookVector * 4)
    end
end)
local function watch(player)
    player.CharacterRemoving:Connect(function(character)
        if owner == player then
            local hrp = character:FindFirstChild("HumanoidRootPart")
            place(hrp and hrp.Position or root.Position)
        end
    end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do watch(player) end
Players.PlayerRemoving:Connect(function(player)
    if owner == player then
        local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        place(hrp and hrp.Position or root.Position)
    end
end)
