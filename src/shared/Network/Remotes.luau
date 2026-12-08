--!strict
-- Remotes: every way the client and server talk, in one file (plan section 3.6, ADR 0011). No other file declares a
-- remote. `ServerNet` creates one RemoteEvent per entry; `ClientNet` finds them.
--
-- Rules for a new entry: client requests start with `Request` and carry IDs only, never prices, amounts or
-- positions. Give each request a rate limit that fits how often a real player could press the button, and an example
-- that passes its rule. The abuse suite then tests it automatically. Add one handler file in `server/Net/Handlers/`.
--
-- Assume every exploiter can read this file. Nothing here is a secret.
--
-- State owned: none.
--
-- Usage:
--     ClientNet.send(Remotes.RequestTestPing, { label = "hello" })
--     ServerNet.send(player, Remotes.TestPong, { label = "hello", serverTime = os.time() })

local Net = require("./Net")
local Perks = require("../Logic/Perks")
local Purchase = require("../Logic/Purchase")
local Settings = require("../Logic/Settings")
local Validate = require("../Logic/Validate")

local buildableId = Validate.string({ pattern = "^%u%w*$", hint = "like CoalDropper (PascalCase)", maxLength = 40 })
local goalId = Validate.string({ pattern = "^%u%w*$", hint = "like FirstLevel (PascalCase)", maxLength = 40 })
local perkId = Validate.string({ pattern = "^%u%w*$", hint = "like IncomeBoost (PascalCase)", maxLength = 40 })
local idMap = function(valueRule: Validate.Rule): Validate.Rule
	return Validate.map(buildableId, valueRule)
end

local plotIndex = Validate.number({ integer = true, min = 1, max = 100 })

-- The fields of a factory's state (ADR 0021): what is owned and at which level, and the numbers the client needs to run
-- the same simulation and draw its items. `extra` adds fields for one remote.
local function factoryFields(extra: { [string]: Validate.Rule }): { [string]: Validate.Rule }
	local fields: { [string]: Validate.Rule } = {
		owned = idMap(Validate.boolean()),
		levels = idMap(Validate.number({ integer = true, min = 1 })),
		starts = idMap(Validate.number({ integer = true, min = 0 })),
		tick = Validate.number({ integer = true, min = 0 }),
		serverTime = Validate.number({ min = 0 }),
		incomeRate = Validate.number({ min = 0 }),
		-- The perk effects the server sim runs with (ADR 0028), so the client's copy runs the same.
		income = Validate.number({ min = 0 }),
		dropperSpeed = Validate.number({ min = 0 }),
	}
	for name, rule in extra do
		fields[name] = rule
	end
	return fields
end

local Remotes = Net.define({
	-- The test remote from task 8: the client says hello, the server answers with TestPong. It proves the pipeline
	-- end to end until real requests arrive, and it changes no state.
	RequestTestPing = Net.toServer({
		payload = Validate.record({
			label = Validate.string({ pattern = "^%w+$", hint = "like hello (letters and digits)", maxLength = 32 }),
		}),
		rate = { burst = 5, perSecond = 2 },
		example = { label = "hello" },
	}),
	TestPong = Net.toClient({
		payload = Validate.record({
			label = Validate.string({ maxLength = 32 }),
			serverTime = Validate.number({ min = 0 }),
		}),
	}),
	-- The dev panel asks the server to run one dev command by name (task 10). The server decides who may: Studio, the
	-- experience owner and the allow-list in `server/Config/DevAccess.luau`. Anyone else is ignored.
	RequestDevCommand = Net.toServer({
		payload = Validate.record({
			command = Validate.string({
				pattern = "^%u%w*$",
				hint = "like AddTestCounter (PascalCase)",
				maxLength = 40,
			}),
		}),
		rate = { burst = 5, perSecond = 3 },
		example = { command = "AddTestCounter" },
	}),
	-- What the dev panel shows. Sent only to players allowed to use it: on join, and after each command.
	DevPanelState = Net.toClient({
		payload = Validate.record({
			testCounter = Validate.number({ integer = true, min = 0 }),
		}),
	}),
	-- The player stepped on a purchase pad (task 12). The pad sells its machine, or once owned its next level (ADR
	-- 0023). The server checks what the pad sells, that the character is at it and the cash is there; the client never
	-- says a price. A pad touch can fire a few times in a row, and standing on a level pad keeps asking.
	RequestPurchase = Net.toServer({
		payload = Validate.record({ buildableId = buildableId }),
		rate = { burst = 6, perSecond = 3 },
		example = { buildableId = "CoalDropper" },
	}),
	-- A purchase did not happen, and why (`Logic/Purchase.luau`). Only "notEnoughCash" is shown to the player.
	PurchaseRefused = Net.toClient({
		payload = Validate.record({
			buildableId = buildableId,
			reason = Validate.string({ oneOf = Purchase.REASONS :: { string } }),
		}),
	}),
	-- The player clicked the Boost button (ADR 0024). Each click fills the meter by one; a full meter starts the boost.
	-- A fast clicker hits the rate limit, and the client drops clicks over it.
	RequestBoostClick = Net.toServer({
		payload = Validate.record({}),
		rate = { burst = 12, perSecond = 8 },
		example = {},
	}),
	-- The player's character touched a cash drop on their plot. The server checks the drop is theirs, still there and
	-- within reach, and pays it.
	RequestCollectDrop = Net.toServer({
		payload = Validate.record({ dropId = Validate.number({ integer = true, min = 1, max = 1e9 }) }),
		rate = { burst = 4, perSecond = 2 },
		example = { dropId = 1 },
	}),
	-- The player's character reached the top of the parkour course. The server checks the character stands at the
	-- finish, stops their climb timer (ADR 0025), and pays the reward if the wait since the last claim is over. Sent on
	-- every finish, so a climb during the wait still counts its time.
	RequestParkourReward = Net.toServer({
		payload = Validate.record({}),
		rate = { burst = 3, perSecond = 1 },
		example = {},
	}),
	-- The boost for the HUD: clicks on the meter, the multiplier, when it ends and when the meter takes clicks again
	-- after its cooldown (ADR 0031), as server times (`workspace:GetServerTimeNow()`); 0 when not set. Sent on join and
	-- whenever it changes.
	BonusState = Net.toClient({
		payload = Validate.record({
			clicks = Validate.number({ integer = true, min = 0 }),
			boost = Validate.number({ min = 1 }),
			boostUntil = Validate.number({ min = 0 }),
			readyAt = Validate.number({ min = 0 }),
		}),
	}),
	-- When the parkour reward can next be claimed, as a server time; 0 when it is ready. Sent on join and after a
	-- claim.
	-- `best` is the player's fastest climb in seconds, 0 when none (ADR 0025).
	ParkourState = Net.toClient({
		payload = Validate.record({
			readyAt = Validate.number({ min = 0 }),
			best = Validate.number({ min = 0 }),
		}),
	}),
	-- The player's climb timer started (their character left the first platform) or stopped, as the server time it
	-- started; 0 when stopped (ADR 0025).
	ParkourTimer = Net.toClient({
		payload = Validate.record({
			startedAt = Validate.number({ min = 0 }),
		}),
	}),
	-- The player finished a climb in `time` seconds; `best` when it is their new best.
	ParkourClimbed = Net.toClient({
		payload = Validate.record({
			time = Validate.number({ min = 0 }),
			best = Validate.boolean(),
		}),
	}),
	-- Someone reached the top of the parkour course, for the HUD's message: in `time` seconds, 0 when untimed;
	-- `record` when it is the server's fastest climb. Sent to everyone else, and to the climber too for a record.
	ParkourFinished = Net.toClient({
		payload = Validate.record({
			name = Validate.string({ maxLength = 40 }),
			time = Validate.number({ min = 0 }),
			record = Validate.boolean(),
		}),
	}),
	-- The goals the player has done, by goal ID (ADR 0025). Sent on join and whenever one is done.
	GoalState = Net.toClient({
		payload = Validate.record({
			done = Validate.map(goalId, Validate.boolean()),
		}),
	}),
	-- A goal was just done and paid.
	GoalDone = Net.toClient({
		payload = Validate.record({
			id = goalId,
			amount = Validate.number({ min = 0 }),
		}),
	}),
	-- Today's login reward was paid: day `day` of the streak (ADR 0025).
	DailyPaid = Net.toClient({
		payload = Validate.record({
			day = Validate.number({ integer = true, min = 1 }),
			amount = Validate.number({ min = 0 }),
		}),
	}),
	-- The board in the middle of the map (ADR 0025), sent to everyone every `Engagement.leaderboard.updateSeconds`:
	-- rows best first, and the server's fastest climb (an empty name and 0 when none yet).
	LeaderboardState = Net.toClient({
		payload = Validate.record({
			rows = Validate.list(Validate.record({
				name = Validate.string({ maxLength = 40 }),
				income = Validate.number({ min = 0 }),
				best = Validate.number({ min = 0 }),
			})),
			recordName = Validate.string({ maxLength = 40 }),
			recordTime = Validate.number({ min = 0 }),
		}),
	}),
	-- A bonus paid out, for the HUD's message.
	BonusPaid = Net.toClient({
		payload = Validate.record({
			kind = Validate.string({ oneOf = { "drop", "parkour", "boost" } }),
			amount = Validate.number({ min = 0 }),
		}),
	}),
	-- The player's cash, at most `Tuning.Sync.cashPerSecond` times a second and only when it changed.
	CashSync = Net.toClient({
		payload = Validate.record({
			cash = Validate.number({ min = 0 }),
			-- Cash earned this rebirth cycle and since the first join (ADR 0028), for the rebirth button.
			earned = Validate.number({ min = 0 }),
			lifetime = Validate.number({ min = 0 }),
			-- `workspace:GetServerTimeNow()` when it was sent, so the client predicts from the right moment.
			serverTime = Validate.number({ min = 0 }),
			-- The factory step the cash counts up to; -1 before the first step. The client predicts from this step, not
			-- from one worked out from the time, which drifts and made the counter jump back (ADR 0031).
			tick = Validate.number({ integer = true, min = -1 }),
		}),
	}),
	-- The player's factory, sent on join and after each purchase: what they own and at which level, and the numbers the client needs to
	-- run the same simulation to draw items (ADR 0021). `tick` was the simulation step at `serverTime`
	-- (`workspace:GetServerTimeNow()`); `starts` is `FactorySim.starts`.
	FactoryState = Net.toClient({
		payload = Validate.record(factoryFields({})),
	}),
	-- Another player's factory, so items ride their belt too (ADR 0035). The same numbers as `FactoryState`, plus the
	-- plot it stands on. Sent to everyone else after each rebuild of that factory, and to a player who joins for every
	-- factory already running.
	PlotFactoryState = Net.toClient({
		payload = Validate.record(factoryFields({ plotIndex = plotIndex })),
	}),
	-- The player on a plot left, so their items stop being drawn (ADR 0035).
	PlotFactoryCleared = Net.toClient({
		payload = Validate.record({ plotIndex = plotIndex }),
	}),
	-- The player pressed Rebirth on the rebirth screen (ADR 0028). The server checks the cycle has earned enough.
	RequestRebirth = Net.toServer({
		payload = Validate.record({}),
		rate = { burst = 2, perSecond = 0.5 },
		example = {},
	}),
	-- The player pressed a perk's buy button in the perk shop. The server checks the perk, its requirement and the
	-- points; the client never says a cost.
	RequestBuyPerk = Net.toServer({
		payload = Validate.record({ perkId = perkId }),
		rate = { burst = 4, perSecond = 2 },
		example = { perkId = "IncomeBoost" },
	}),
	-- A perk purchase did not happen, and why (`Logic/Perks.luau`).
	PerkRefused = Net.toClient({
		payload = Validate.record({
			perkId = perkId,
			reason = Validate.string({ oneOf = Perks.REASONS :: { string } }),
		}),
	}),
	-- The player's prestige (ADR 0028): unspent points, points awarded so far, rebirths and perk levels. Sent on join
	-- and after every rebirth and perk purchase.
	PrestigeState = Net.toClient({
		payload = Validate.record({
			points = Validate.number({ integer = true, min = 0 }),
			awarded = Validate.number({ integer = true, min = 0 }),
			rebirths = Validate.number({ integer = true, min = 0 }),
			perks = Validate.map(perkId, Validate.number({ integer = true, min = 1 })),
		}),
	}),
	-- The player just rebirthed and was paid `points`.
	Reborn = Net.toClient({
		payload = Validate.record({
			points = Validate.number({ integer = true, min = 0 }),
		}),
	}),
	-- The factory earned while the player was away (ADR 0029), already added to their cash: for the welcome-back
	-- screen. Seconds away, seconds paid for (up to the cap), the cap after perks, and the share of income paid.
	OfflinePaid = Net.toClient({
		payload = Validate.record({
			amount = Validate.number({ min = 0 }),
			away = Validate.number({ min = 0 }),
			paidSeconds = Validate.number({ min = 0 }),
			capSeconds = Validate.number({ min = 0 }),
			share = Validate.number({ min = 0, max = 1 }),
		}),
	}),
	-- The new-player tutorial (ADR 0030): the step the player is on, counted from 1 in `Engagement.tutorial.steps`,
	-- and whether it is over (finished or skipped). Sent on join and whenever either changes.
	TutorialState = Net.toClient({
		payload = Validate.record({
			step = Validate.number({ integer = true, min = 1, max = 100 }),
			done = Validate.boolean(),
		}),
	}),
	-- The player pressed Skip on the tutorial card. Once is enough; the limit only stops a stuck key.
	RequestSkipTutorial = Net.toServer({
		payload = Validate.record({}),
		rate = { burst = 2, perSecond = 0.5 },
		example = {},
	}),
	-- The player's saved settings (ADR 0033), sent once when their save loads. After that the client holds them.
	SettingsState = Net.toClient({
		payload = Settings.rule,
	}),
	-- The player changed their settings: all of them, as whole percentages and a flag (`Logic/Settings`). These are
	-- the one request that carries numbers, because they are the player's own preferences: they change no cash, score
	-- or world state, and the rule bounds every one (ADR 0033). The client sends at most one every
	-- `Config.Settings.saveSeconds`, so the limit leaves room.
	RequestSaveSettings = Net.toServer({
		payload = Settings.rule,
		rate = { burst = 3, perSecond = 1 },
		example = { master = 100, music = 60, sfx = 80, ui = 100, uiScale = 110, reducedEffects = false },
	}),
	-- The player just bought a perk level.
	PerkBought = Net.toClient({
		payload = Validate.record({
			perkId = perkId,
			level = Validate.number({ integer = true, min = 1 }),
		}),
	}),
})

return Remotes
