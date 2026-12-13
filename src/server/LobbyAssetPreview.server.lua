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


-- The stall remains unchanged. A separate editor handles copying its existing wooden pieces.
print("[LobbyAssetPreview] Asset " .. ASSET_ID .. " placed near spawn.")
