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
local center = item:GetBoundingBox()
local root = Instance.new("Part")
root.Name = "CollectibleRoot"
root.Size = Vector3.new(1,1,1)
root.Transparency = 1
root.Anchored = true
root.CanCollide = false
root.CanTouch = false
root.CanQuery = false
root.Massless = true
root.CFrame = CFrame.new(center.Position)
root.Parent = item
item.PrimaryPart = root
for _, part in ipairs(parts) do
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = root
    weld.Part1 = part
    weld.Parent = root
end
local prompt = Instance.new("ProximityPrompt")
prompt.ObjectText = "Sakura"
prompt.ActionText = "Pegar"
prompt.MaxActivationDistance = 10
prompt.RequiresLineOfSight = false
prompt.Parent = root
local drop = Instance.new("ProximityPrompt")
drop.ObjectText = "Sakura"
drop.ActionText = "Soltar"
drop.KeyboardKeyCode = Enum.KeyCode.G
drop.GamepadKeyCode = Enum.KeyCode.ButtonX
drop.MaxActivationDistance = 8
drop.RequiresLineOfSight = false
drop.Enabled = false
drop.Parent = root
local owner, carryWeld, deathConnection
local function place(position)
    root.Anchored = true
    if carryWeld then carryWeld:Destroy(); carryWeld = nil end
    if deathConnection then deathConnection:Disconnect(); deathConnection = nil end
    owner = nil
    local x, z = math.clamp(position.X,-245,245), math.clamp(position.Z,-245,245)
    item:PivotTo(CFrame.new(x,2.5,z))
    prompt.Enabled = true
    drop.Enabled = false
end
item.Parent = workspace
place(Vector3.new(rng:NextNumber(-60,60),0,rng:NextNumber(-60,60)))
prompt.Triggered:Connect(function(player)
    if owner then return end
    local character = player.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not hrp or not humanoid or humanoid.Health <= 0 or (hrp.Position-root.Position).Magnitude > 12 then return end
    owner = player
    prompt.Enabled = false
    item:PivotTo(hrp.CFrame * CFrame.new(0,1,2))
    for _, part in ipairs(parts) do part.Anchored = false end
    carryWeld = Instance.new("WeldConstraint")
    carryWeld.Part0 = hrp
    carryWeld.Part1 = root
    carryWeld.Parent = root
    root.Anchored = false
    drop.Enabled = true
    deathConnection = humanoid.Died:Connect(function()
        if owner == player then place(hrp.Position) end
    end)
end)
drop.Triggered:Connect(function(player)
    if owner ~= player then return end
    local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    place(hrp and hrp.Position + hrp.CFrame.LookVector * 4 or root.Position)
end)
Players.PlayerRemoving:Connect(function(player)
    if owner == player then place(root.Position) end
end)
Players.PlayerAdded:Connect(function(player)
    player.CharacterRemoving:Connect(function()
        if owner == player then place(root.Position) end
    end)
end)
