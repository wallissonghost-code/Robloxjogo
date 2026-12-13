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

-- Finalized layout exported by the creator: preserve original IDs 51-75 and 92-99.
-- Prune the imported asset itself BEFORE exposing it to the editor. All other
-- BaseParts are actually destroyed, not hidden or left in the catalog.
local KEEP_ORIGINAL_IDS = {}
for i=51,75 do KEEP_ORIGINAL_IDS[i]=true end
for i=92,99 do KEEP_ORIGINAL_IDS[i]=true end
local parts={}
for _,obj in ipairs(preview:GetDescendants()) do
    if obj:IsA("BasePart") then table.insert(parts,obj) end
end
table.sort(parts,function(a,b)
    local pa,pb=a:GetFullName(),b:GetFullName()
    if pa~=pb then return pa<pb end
    local ca,cb=a.Position,b.Position
    if ca.X~=cb.X then return ca.X<cb.X end
    if ca.Y~=cb.Y then return ca.Y<cb.Y end
    if ca.Z~=cb.Z then return ca.Z<cb.Z end
    return tostring(a.Size)<tostring(b.Size)
end)
if #parts~=99 then
    warn("[LobbyAssetPreview] Expected 99 original parts, got "..#parts.."; refusing to prune to avoid damaging a changed asset.")
else
    for i,obj in ipairs(parts) do
        if not KEEP_ORIGINAL_IDS[i] then obj:Destroy() end
    end
    print("[LobbyAssetPreview] Finalized stall: kept 33 parts, deleted 66 original parts.")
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


-- Bake the two creator-positioned boards into the finalized 33-part model.
-- The export uses positions after placement; each copy keeps its source's
-- orientation and size, translated in world-space Z by the measured offset.
-- Source 14 -> copy 34 (+8 Z); source 15 -> copy 35 (+9 Z).
if #parts==99 then
    local remaining={}
    for _,obj in ipairs(preview:GetDescendants()) do
        if obj:IsA("BasePart") then table.insert(remaining,obj) end
    end
    table.sort(remaining,function(a,b)
        local pa,pb=a:GetFullName(),b:GetFullName()
        if pa~=pb then return pa<pb end
        local ca,cb=a.Position,b.Position
        if ca.X~=cb.X then return ca.X<cb.X end
        if ca.Y~=cb.Y then return ca.Y<cb.Y end
        if ca.Z~=cb.Z then return ca.Z<cb.Z end
        return tostring(a.Size)<tostring(b.Size)
    end)
    if #remaining==33 then
        for _,spec in ipairs({{source=14,z=8},{source=15,z=9}}) do
            local source=remaining[spec.source]
            local board=source:Clone()
            board.CFrame=source.CFrame+Vector3.new(0,0,spec.z)
            board.Parent=source.Parent
        end
        print("[LobbyAssetPreview] Baked two copied boards; 35 total parts.")
    else
        warn("[LobbyAssetPreview] Expected 33 parts before adding boards; skipped.")
    end
end

-- Solid invisible interior volume prevents entry from the sides, front,
-- back and above; unlike four thin walls, it has no corner gaps.
-- Outside the editable model, so the 35-piece catalog is unaffected.
local vendorBounds, vendorSize = preview:GetBoundingBox()
local enclosure = Instance.new("Folder")
enclosure.Name = "LobbyVendorCollision"
enclosure.Parent = workspace
local interior = Instance.new("Part")
interior.Name = "VendorInteriorNoEntry"
interior.Anchored = true
interior.Transparency = 1
interior.CanCollide = true
interior.CanTouch = false
interior.CanQuery = false
interior.CastShadow = false
-- Leave the outside/front customer walkway open. The volume occupies
-- the vendor's interior, with sufficient height to block jumping in.
local width = math.clamp(vendorSize.X * 0.78, 7, 11)
local depth = math.clamp(vendorSize.Z * 0.62, 6, 9)
local floorY = vendorBounds.Position.Y - vendorSize.Y / 2
interior.Size = Vector3.new(width, 12, depth)
interior.CFrame = CFrame.new(
    vendorBounds.Position.X,
    floorY + 6,
    vendorBounds.Position.Z + 0.6
)
interior.Parent = enclosure

-- The stall remains unchanged. A separate editor handles copying its existing wooden pieces.
print("[LobbyAssetPreview] Asset " .. ASSET_ID .. " placed near spawn.")
