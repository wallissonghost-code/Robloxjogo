-- Client-local stall vendor: each visitor sees a randomly chosen friend's avatar.
-- This is visual only; it does not modify the saved 35-part stall.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local stall = workspace:WaitForChild("LobbyAssetPreview_100153971169388", 60)
if not stall then return end

local rng = Random.new()
local function randomFriendId()
    local ok, pages = pcall(function()
        return Players:GetFriendsAsync(player.UserId)
    end)
    if not ok or not pages then return nil end
    -- Reservoir sampling across up to 200 friends avoids fetching huge lists.
    local chosen, seen = nil, 0
    repeat
        for _,friend in ipairs(pages:GetCurrentPage()) do
            if friend.Id and friend.Id > 0 then
                seen += 1
                if rng:NextInteger(1, seen) == 1 then chosen = friend.Id end
            end
        end
        if pages.IsFinished or seen >= 200 then break end
        local nextOk = pcall(function() pages:AdvanceToNextPageAsync() end)
        if not nextOk then break end
    until false
    return chosen
end

local function loadAvatar(userId)
    local ok, description = pcall(function()
        return Players:GetHumanoidDescriptionFromUserId(userId)
    end)
    if not ok or not description then return nil end
    local made, model = pcall(function()
        return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
    end)
    if made and model then return model end
    return nil
end

-- Wait for server-side finalized geometry and any persisted edits.
task.wait(2)
local friendId = randomFriendId()
local npc = friendId and loadAvatar(friendId) or nil
if not npc then npc = loadAvatar(player.UserId) end
if not npc then
    npc = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
end
npc.Name = "VendedorDaBarraca_Local"
local humanoid = npc:FindFirstChildOfClass("Humanoid")
if humanoid then
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.AutoRotate = false
end
for _,part in ipairs(npc:GetDescendants()) do
    if part:IsA("BasePart") then
        part.Anchored = (part.Name == "HumanoidRootPart")
        part.CanCollide = false
        part.CanTouch = false
        part.CanQuery = false
    end
end

local bounds, size = stall:GetBoundingBox()
-- Find the actual surface under the vendor, not the center of the roof.
-- Start the ray close to the lower stall area to avoid hitting the canopy.
local baseY = bounds.Position.Y - size.Y * 0.5
local centerX, centerZ = bounds.Position.X, bounds.Position.Z
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {stall, workspace.Terrain}
params.IgnoreWater = true
local hit = workspace:Raycast(
    Vector3.new(centerX, baseY + 4, centerZ),
    Vector3.new(0, -12, 0),
    params
)
local floorY = hit and hit.Position.Y or baseY
-- PivotTo places the model pivot, not its feet. Measure the real lowest
-- point of the generated avatar after positioning, then align feet to floor.
npc:PivotTo(CFrame.lookAt(
    Vector3.new(centerX, floorY + 3, centerZ),
    Vector3.new(centerX, floorY + 3, centerZ - 1)
))
local avatarBounds, avatarSize = npc:GetBoundingBox()
local feetY = avatarBounds.Position.Y - avatarSize.Y * 0.5
npc:PivotTo(npc:GetPivot() + Vector3.new(0, floorY - feetY + 0.03, 0))
npc.Parent = workspace

-- Small non-blocking label. Never expose a friend's username in the world.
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
    text.TextScaled = false
    text.TextSize = 10
    text.Parent = label
end

-- Subtle idle motion: the vendor stays planted and always faces forward.
-- Only the head and shoulders move within a narrow forward-facing cone.
local TweenService = game:GetService("TweenService")
local upperTorso = npc:FindFirstChild("UpperTorso")
local neck = upperTorso and upperTorso:FindFirstChild("Neck")
local leftShoulder = upperTorso and upperTorso:FindFirstChild("LeftShoulder")
local rightShoulder = upperTorso and upperTorso:FindFirstChild("RightShoulder")
local joints = {}
for _,joint in ipairs({neck,leftShoulder,rightShoulder}) do
    if joint and joint:IsA("Motor6D") then
        joints[joint] = joint.C0
    end
end

local function gentlePose(yawDegrees, nodDegrees, armDegrees, duration)
    local info = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
    if neck and joints[neck] then
        TweenService:Create(neck, info, {
            C0 = joints[neck] * CFrame.Angles(math.rad(nodDegrees), math.rad(yawDegrees), 0)
        }):Play()
    end
    if leftShoulder and joints[leftShoulder] then
        TweenService:Create(leftShoulder, info, {
            C0 = joints[leftShoulder] * CFrame.Angles(math.rad(armDegrees), 0, 0)
        }):Play()
    end
    if rightShoulder and joints[rightShoulder] then
        TweenService:Create(rightShoulder, info, {
            C0 = joints[rightShoulder] * CFrame.Angles(math.rad(-armDegrees), 0, 0)
        }):Play()
    end
end

task.spawn(function()
    while npc.Parent do
        -- Max 8 degrees sideways, 4 degrees up/down: never looks behind.
        gentlePose(rng:NextNumber(-8,8), rng:NextNumber(-4,4), rng:NextNumber(-3,3), rng:NextNumber(1.8,3.2))
        task.wait(rng:NextNumber(3.5,5))
        gentlePose(0,0,0,2)
        task.wait(rng:NextNumber(1.5,3.5))
    end
end)
