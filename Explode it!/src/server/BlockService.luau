local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MINIMUM_DISTANCE = 10
local MIN_SIZE = 1
local MAX_SIZE = 2048
local MAX_PARTS_PER_BOX = 4096
local REQUEST_COOLDOWN = 0.25
local GROUND_PROBE_HEIGHT = 8
local GROUND_PROBE_DEPTH = 256

local lastRequest = {}

local blocks = Instance.new("Folder")
blocks.Name = "ConstructedBlocks"
blocks.Parent = workspace

local createBlockEvent = Instance.new("RemoteEvent")
createBlockEvent.Name = "CreateBlock"

local function validDimension(value)
	return value >= MIN_SIZE and value <= MAX_SIZE
end

local function createBlock(size: Vector3, transform: CFrame, parent: Model)
	local block = Instance.new("Part")
	block.Name = "Cube"
	block.Size = size
	block.CFrame = transform
	block.Anchored = true
	block.Parent = parent
end

local function createBox(player, size)
	local countX = math.ceil(size.X)
	local countY = math.ceil(size.Y)
	local countZ = math.ceil(size.Z)
	if countX * countY * countZ > MAX_PARTS_PER_BOX then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end

	local look = root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.001 then
		return
	end
	forward = forward.Unit

	-- The distance is measured to the nearest face, so the center is half the box's depth farther away.
	local center = root.Position + forward * (MINIMUM_DISTANCE + size.Z / 2)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { char, blocks }
	raycastParams.RespectCanCollide = true
	raycastParams.IgnoreWater = true

	-- Only places the box if there is ground nearby.
	local probe = center + Vector3.yAxis * GROUND_PROBE_HEIGHT
	local ground = workspace:Raycast(probe, -Vector3.yAxis * GROUND_PROBE_DEPTH, raycastParams)
	if not ground then
		return
	end

	local position = Vector3.new(center.X, ground.Position.Y + size.Y / 2, center.Z)
	local boxCFrame = CFrame.lookAlong(position, forward)
	local cellSize = Vector3.new(size.X / countX, size.Y / countY, size.Z / countZ)
	local firstCellCenter = (cellSize - size) / 2

	local box = Instance.new("Model")
	box.Name = "Block"
	box:AddTag("Explodible")

	-- The offsets are local to the box, so the entire grid rotates with it.
	for x = 0, countX - 1 do
		for y = 0, countY - 1 do
			for z = 0, countZ - 1 do
				local offset = firstCellCenter + Vector3.new(x * cellSize.X, y * cellSize.Y, z * cellSize.Z)
				createBlock(cellSize, boxCFrame * CFrame.new(offset), box)
			end
		end
	end
	box.Parent = blocks
end

-- Validates the request, applies the debounce, and creates the box.
createBlockEvent.OnServerEvent:Connect(function(player, size)
	if
		typeof(size) ~= "Vector3"
		or not validDimension(size.X)
		or not validDimension(size.Y)
		or not validDimension(size.Z)
	then
		return
	end

	local now = time()
	if lastRequest[player] and now - lastRequest[player] < REQUEST_COOLDOWN then
		return
	end

	lastRequest[player] = now
	createBox(player, size)
end)

Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
end)

-- Sets the parent after everything is set up.
createBlockEvent.Parent = ReplicatedStorage

return {}
