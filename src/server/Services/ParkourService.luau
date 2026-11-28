--!strict
-- ParkourService: the parkour course in the middle of the map and its reward (ADR 0024).
--
-- At init it builds the course from `Config.Bonus.parkour` (shapes from `Logic/ParkourLayout`) in
-- `Workspace.Parkour`: platforms spiralling up to a finish platform. A player whose character reaches the finish
-- asks for the reward; the server checks the character stands at the finish and the wait since their last claim is
-- over, then pays `Logic/Bonus.worth` of their factory's income and saves the claim time, so rejoining does not skip
-- the wait. Everyone on the server is told who finished.
--
-- State owned: the course model, and the `bonus` section of every save (through DataService.mutate).
--
-- Usage, in Main:
--     ParkourService.init()
--     ParkourService.start()
-- From the handler:
--     ParkourService.claim(player)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bonus = require(ReplicatedStorage.Shared.Logic.Bonus)
local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FactoryService = require(script.Parent.FactoryService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local ParkourLayout = require(ReplicatedStorage.Shared.Logic.ParkourLayout)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local WorldKeys = require(ReplicatedStorage.Shared.Util.WorldKeys)

local TAG = "Parkour"
local MODEL_NAME = "Parkour"

local ParkourService = {}

local trove = Trove.new()

-- Server time at which the player may claim again; 0 when they may now.
local function readyAt(player: Player): number
	local data = DataService.get(player)
	if data == nil then
		return 0
	end
	local unix = Bonus.parkourReadyAt(data.bonus.parkourClaimedAt, Config.Bonus.parkour.cooldownSeconds)
	local wait = unix - os.time()
	return if wait > 0 then Workspace:GetServerTimeNow() + wait else 0
end

local function sendState(player: Player)
	ServerNet.send(player, Remotes.ParkourState, { readyAt = readyAt(player) })
end

--[[
	Builds the course in `Workspace.Parkour`. Call once, before `start`.
	@error when `Workspace.Parkour` already exists (it is built by code; nothing in the place file may use the name)
]]
function ParkourService.init()
	assert(Workspace:FindFirstChild(MODEL_NAME) == nil, "ParkourService: Workspace already has a Parkour model")
	local model = trove:Add(Instance.new("Model"))
	model.Name = MODEL_NAME
	for _, box in ParkourLayout.platforms(Config.Bonus.parkour) do
		local part = Instance.new("Part")
		part.Name = box.name
		part.Anchored = true
		part.Size = Vector3.new(box.sx, box.sy, box.sz)
		part.Position = Vector3.new(box.x, box.y, box.z)
		part.Color = Color3.fromHex(box.color)
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if box.name == "Finish" then
			part.Material = Enum.Material.Neon
			CollectionService:AddTag(part, WorldKeys.Tags.ParkourFinish)
		end
		part.Parent = model
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = Workspace
end

--[[
	Tells each player when their reward is ready, once their save has loaded.
]]
function ParkourService.start()
	trove:Add(DataService.profileLoaded:Connect(sendState))
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			sendState(player)
		end
	end
end

--[[
	Pays the parkour reward, if the player's character is at the finish and their wait is over.
	@param player who asked
	@return the amount paid; nil when they were not at the finish, the wait is not over, or the save could not take
	the claim
]]
function ParkourService.claim(player: Player): number?
	local data = DataService.get(player)
	if data == nil or readyAt(player) > 0 then
		return nil
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local parkour = Config.Bonus.parkour
	local x, y, z = ParkourLayout.finish(parkour)
	local distance = (root.Position - Vector3.new(x, y, z)).Magnitude
	if distance > parkour.reach + parkour.finishSize / 2 then
		-- An honest touch is always close; far means the client asked for something it did not do.
		Log.warn(TAG, "parkour reward asked from away from the finish", {
			userId = player.UserId,
			distance = math.round(distance),
		})
		return nil
	end
	local claimedAt = os.time()
	local saved = DataService.mutate(player, "parkour", function(save)
		save.bonus.parkourClaimedAt = claimedAt
	end)
	if not saved then
		return nil
	end
	local amount = Bonus.worth(FactoryService.getIncomeRate(player), parkour)
	EconomyService.add(player, amount, "parkour")
	ServerNet.send(player, Remotes.BonusPaid, { kind = "parkour", amount = amount })
	sendState(player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			ServerNet.send(other, Remotes.ParkourFinished, { name = player.DisplayName })
		end
	end
	Log.info(TAG, "parkour reward paid", { userId = player.UserId, amount = amount })
	return amount
end

return ParkourService
