-- Temporary lobby asset preview. Remove this script to remove the test asset.
local InsertService = game:GetService("InsertService")

local ASSET_ID = 100153971169388
local PREVIEW_NAME = "LobbyAssetPreview_" .. tostring(ASSET_ID)

if workspace:FindFirstChild(PREVIEW_NAME) then return end

local ok, container = pcall(function()
    return InsertService:LoadAsset(ASSET_ID)
end)
if not ok or not container then
    warn("[LobbyAssetPreview] Could not load asset " .. ASSET_ID .. ": " .. tostring(container))
    return
end

-- Imported Toolbox assets should not execute bundled scripts during a visual test.
for _, descendant in ipairs(container:GetDescendants()) do
    if descendant:IsA("LuaSourceContainer") then
        descendant:Destroy()
    end
end

local preview = Instance.new("Model")
preview.Name = PREVIEW_NAME

for _, child in ipairs(container:GetChildren()) do
    child.Parent = preview
end
container:Destroy()

if #preview:GetChildren() == 0 then
    warn("[LobbyAssetPreview] Asset is empty: " .. ASSET_ID)
    preview:Destroy()
    return
end

preview.Parent = workspace

local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation")
local origin = spawn and spawn.Position or Vector3.new(0, 0, 0)
local target = origin + Vector3.new(22, 0, -14)

local boundsOk, boundsCf, boundsSize = pcall(function()
    local cf, size = preview:GetBoundingBox()
    return cf, size
end)
if not boundsOk then
    warn("[LobbyAssetPreview] Loaded asset has no placeable geometry.")
    preview:Destroy()
    return
end

-- Place the lowest part on the baseplate without blocking the spawn.
local groundY = origin.Y - (spawn and spawn.Size.Y / 2 or 0)
local targetCenter = Vector3.new(target.X, groundY + boundsSize.Y / 2, target.Z)
preview:PivotTo(CFrame.new(targetCenter) * (boundsCf - boundsCf.Position))

-- A simple wooden fence closes the rear of the stall while keeping its front open.
-- The back is the side facing away from the lobby spawn.
local outward = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
if outward.Magnitude < 0.1 then outward = Vector3.new(0, 0, -1) end
outward = outward.Unit
local right = Vector3.new(-outward.Z, 0, outward.X)
local fenceWidth = math.clamp(math.max(boundsSize.X, boundsSize.Z) * 0.85, 9, 24)
local rearDistance = math.max(5, math.min(boundsSize.X, boundsSize.Z) * 0.5 + 1.1)
local fenceCenter = Vector3.new(target.X, groundY, target.Z) + outward * rearDistance
local wood = Color3.fromRGB(119, 78, 48)
local trim = Color3.fromRGB(83, 53, 34)

local function fencePiece(name, position, size, color)
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    part.CanCollide = true
    part.Material = Enum.Material.WoodPlanks
    part.Color = color
    part.Size = size
    part.CFrame = CFrame.fromMatrix(position, right, Vector3.yAxis, -outward)
    part.Parent = preview
    return part
end

-- Slatted fence: readable as a rear boundary without becoming a solid wall.
for i = 0, 2 do
    fencePiece("RearFenceRail_" .. i,
        fenceCenter + Vector3.new(0, 1.5 + i * 1.55, 0),
        Vector3.new(fenceWidth, 1.05, 0.45), wood)
end
for _, side in ipairs({-1, 1}) do
    fencePiece("RearFencePost",
        fenceCenter + right * (side * fenceWidth / 2) + Vector3.new(0, 3.2, 0),
        Vector3.new(0.8, 6.4, 0.8), trim)
end

print("[LobbyAssetPreview] Asset " .. ASSET_ID .. " placed near spawn with a rear wooden fence.")
