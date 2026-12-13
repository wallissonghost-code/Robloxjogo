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

local head = npc:FindFirstChild("Head")
if head then
    local label = Instance.new("BillboardGui")
    label.Name = "VendorLabel"
    label.Adornee = head
    label.Size = UDim2.fromOffset(100, 18)
    label.StudsOffsetWorldSpace = Vector3.new(0, 1.15, 0)
    label.AlwaysOnTop = true
    label.MaxDistance = 16
    label.Parent = npc
    local text = Instance.new("TextLabel")
    text.Size = UDim2.fromScale(1,1)
    text.BackgroundTransparency = 1
    text.Text = "NPC  •  VENDEDOR"
    text.TextColor3 = Color3.fromRGB(255,235,180)
    text.TextStrokeTransparency = 0.4
    text.Font = Enum.Font.GothamBold
    text.TextSize = 10
    text.Parent = label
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
    local got,description = pcall(function()
        return Players:GetHumanoidDescriptionFromUserId(id)
    end)
    if not got or not description then return end
    -- Applied locally so each player can see a different friend.
    pcall(function() humanoid:ApplyDescription(description) end)
end)
