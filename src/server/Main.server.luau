--!strict
-- Server entry point. Stays thin: services are initialised, then started, in a fixed order (plan section 3.1).
-- Here it also applies the log settings from config, seeds randomness for the session and drives the Scheduler.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbuseSuite = require(script.Parent.Dev.AbuseSuite)
local BonusService = require(script.Parent.Services.BonusService)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyService = require(script.Parent.Services.DailyService)
local DataService = require(script.Parent.Services.DataService)
local DevService = require(script.Parent.Services.DevService)
local EconomyService = require(script.Parent.Services.EconomyService)
local FactoryService = require(script.Parent.Services.FactoryService)
local GoalService = require(script.Parent.Services.GoalService)
local Handlers = require(script.Parent.Net.Handlers)
local LeaderboardService = require(script.Parent.Services.LeaderboardService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local OfflineService = require(script.Parent.Services.OfflineService)
local ParkourService = require(script.Parent.Services.ParkourService)
local PlotService = require(script.Parent.Services.PlotService)
local PrestigeService = require(script.Parent.Services.PrestigeService)
local PurchaseService = require(script.Parent.Services.PurchaseService)
local Rng = require(ReplicatedStorage.Shared.Logic.Rng)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local TutorialService = require(script.Parent.Services.TutorialService)

Log.configure(Config.Flags.Log)
Log.setBuild(Config.Build.version)

-- The seed is logged so a repro bundle can replay this session (plan section 8.4).
local seed = DateTime.now().UnixTimestampMillis % 4294967296
Rng.seed(seed)

-- Init everything, then start everything, in order (CLAUDE.md, service start order). Requests are handled only for
-- players whose save is loaded. DevService comes last, because dev commands may call any other service.
DataService.init()
EconomyService.init()
PrestigeService.init()
PlotService.init()
FactoryService.init()
PurchaseService.init()
BonusService.init()
ParkourService.init()
GoalService.init()
DailyService.init()
OfflineService.init()
TutorialService.init()
LeaderboardService.init()
DevService.init()
ServerNet.init(Handlers)
ServerNet.setSessionGate(DataService.isPlaying)

DataService.start()
EconomyService.start()
PrestigeService.start()
PlotService.start()
FactoryService.start()
PurchaseService.start()
BonusService.start()
ParkourService.start()
GoalService.start()
DailyService.start()
OfflineService.start()
TutorialService.start()
LeaderboardService.start()
DevService.start()
ServerNet.start()
AbuseSuite.start()

local trove = Trove.new()
trove:Add(RunService.Heartbeat:Connect(Scheduler.update))

Log.info("Server", "started", { seed = seed })
