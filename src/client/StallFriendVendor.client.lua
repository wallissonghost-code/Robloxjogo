-- Vendor already exists on the server at join; only personalize its appearance.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local npc = workspace:WaitForChild("LobbyStallVendor", 60)
if not npc then return end
local humanoid = npc:FindFirstChildOfClass("Humanoid")
local rng = Random.new()
if not humanoid then return end
humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
humanoid.AutoRotate = false

local vendorName = "Vendedor"
local nameText
local head = npc:FindFirstChild("Head")
if head then
    local label = Instance.new("BillboardGui")
    label.Name = "VendorLabel"
    label.Adornee = head
    label.Size = UDim2.fromOffset(160, 69)
    label.StudsOffsetWorldSpace = Vector3.new(0, 2.0, 0)
    label.AlwaysOnTop = false
    label.MaxDistance = 22
    label.Parent = npc

    local function line(name, text, y, height, fontSize, color)
        local t = Instance.new("TextLabel")
        t.Name = name
        t.BackgroundTransparency = 1
        t.Position = UDim2.fromOffset(0,y)
        t.Size = UDim2.new(1,0,0,height)
        t.Text = text
        t.TextColor3 = color
        t.TextStrokeColor3 = Color3.new(0,0,0)
        t.TextStrokeTransparency = 0.25
        t.Font = Enum.Font.GothamBold
        t.TextSize = fontSize
        t.TextScaled = false
        t.TextTruncate = Enum.TextTruncate.AtEnd
        t.Parent = label
        return t
    end
    local level = Instance.new("Frame")
    level.Name = "LevelBadge"
    level.AnchorPoint = Vector2.new(0.5,0)
    level.Position = UDim2.fromScale(0.5,0)
    level.Size = UDim2.fromOffset(72,21)
    level.BackgroundColor3 = Color3.fromRGB(35,48,72)
    level.BackgroundTransparency = 0.08
    level.BorderSizePixel = 0
    level.Parent = label
    Instance.new("UICorner",level).CornerRadius = UDim.new(0,7)
    local levelText = Instance.new("TextLabel")
    levelText.Size = UDim2.fromScale(1,1)
    levelText.BackgroundTransparency = 1
    levelText.Text = "LV. 1"
    levelText.TextColor3 = Color3.new(1,1,1)
    levelText.Font = Enum.Font.GothamBold
    levelText.TextSize = 12
    levelText.Parent = level
    nameText = line("NPCName","NPC • "..vendorName,23,22,14,Color3.new(1,1,1))
    line("Role","VENDEDOR",46,17,11,Color3.fromRGB(218,225,237))
end

-- Preserve joint-driven idle animation without anchoring individual limbs.
local torso = npc:FindFirstChild("UpperTorso")
local neck = torso and torso:FindFirstChild("Neck")
local left = torso and torso:FindFirstChild("LeftShoulder")
local right = torso and torso:FindFirstChild("RightShoulder")
local originals = {}
for _,joint in ipairs({neck,left,right}) do
    if joint and joint:IsA("Motor6D") then originals[joint] = joint.C0 end
end
local function pose(yaw, nod, arm, duration)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
    for joint, base in pairs(originals) do
        local angle
        if joint == neck then angle = CFrame.Angles(math.rad(nod),math.rad(yaw),0)
        elseif joint == left then angle = CFrame.Angles(math.rad(arm),0,0)
        else angle = CFrame.Angles(math.rad(-arm),0,0) end
        TweenService:Create(joint,info,{C0=base*angle}):Play()
    end
end
task.spawn(function()
    while npc.Parent do
        pose(rng:NextNumber(-7,7),rng:NextNumber(-3,3),rng:NextNumber(-2,2),2.5)
        task.wait(4)
        pose(0,0,0,2)
        task.wait(2)
    end
end)

-- Friend lookup happens after the vendor is already visible.
task.spawn(function()
    local ok,pages = pcall(function() return Players:GetFriendsAsync(player.UserId) end)
    if not ok or not pages then return end
    local friends = {}
    repeat
        for _,friend in ipairs(pages:GetCurrentPage()) do
            if type(friend.Id)=="number" and friend.Id>0 then
                table.insert(friends,friend.Id)
            end
        end
        if pages.IsFinished or #friends>=100 then break end
        if not pcall(function() pages:AdvanceToNextPageAsync() end) then break end
    until false
    if #friends==0 then return end
    local id = friends[rng:NextInteger(1,#friends)]
    local friendNameOk, friendName = pcall(function() return Players:GetNameFromUserIdAsync(id) end)
    if friendNameOk and friendName and nameText then
        nameText.Text = "NPC • " .. friendName
    end
    local got,description = pcall(function()
        return Players:GetHumanoidDescriptionFromUserId(id)
    end)
    if not got or not description then return end
    -- Applied locally so each player can see a different friend.
    pcall(function() humanoid:ApplyDescription(description) end)
end)
