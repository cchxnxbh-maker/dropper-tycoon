--!strict
-- Tutorial: the rules of the new-player tutorial (ADR 0030). Each step is finished by something the server already
-- knows, owning a machine or raising it to a level, so the tutorial adds no state of its own beyond a saved "done"
-- flag. The current step is the first one not finished, in config order, so a player who jumps ahead is never asked to
-- do a step again. TutorialService checks these; the client shows the step the server sends.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local index = Tutorial.current(Config.Engagement.tutorial.steps, owned, levels)
--     if index > #steps then -- every step finished
--     local text = Config.Strings.Tutorial[Tutorial.textKey(steps[index].id)]

local Types = require("../Types/Config")

local Tutorial = {}

-- Every step kind, for the config rule.
Tutorial.KINDS = table.freeze({ "owns", "level" }) :: { string }

--[[
	Whether the player has finished one step.
	@param step the step
	@param owned the IDs the player owns
	@param levels saved levels by machine ID; an owned machine not listed is at level 1
	@return true when finished
]]
function Tutorial.met(step: Types.TutorialStep, owned: { [string]: boolean }, levels: { [string]: number }): boolean
	if owned[step.buildable] ~= true then
		return false
	end
	if step.kind == "level" then
		return (levels[step.buildable] or 1) >= (step.level or 1)
	end
	return true
end

--[[
	The step the player is on.
	@param steps `Engagement.tutorial.steps`
	@param owned the IDs the player owns
	@param levels saved levels by machine ID
	@return the index of the first step not finished; `#steps + 1` when every step is finished
]]
function Tutorial.current(
	steps: { Types.TutorialStep },
	owned: { [string]: boolean },
	levels: { [string]: number }
): number
	for index, step in steps do
		if not Tutorial.met(step, owned, levels) then
			return index
		end
	end
	return #steps + 1
end

--[[
	The `Strings.Tutorial` key of a step's text: its ID with a small first letter.
	@param id the step's ID, like NextDropper
	@return the key, like nextDropper
]]
function Tutorial.textKey(id: string): string
	return string.lower(string.sub(id, 1, 1)) .. string.sub(id, 2)
end

--[[
	Checks what spans config files: each step's machine exists, a level step has a level and an owns step does not, IDs
	are unique, and every step has its text.
	@param tutorial `Engagement.tutorial`
	@param buildables `Config.Buildables`
	@param strings `Strings.Tutorial`, or nil when it is missing
	@return one line per problem
]]
function Tutorial.problems(
	tutorial: { steps: { Types.TutorialStep } },
	buildables: { [string]: Types.BuildableDef },
	strings: { [string]: string }?
): { string }
	local problems: { string } = {}
	local seen: { [string]: boolean } = {}
	for index, step in tutorial.steps do
		local where = `Engagement.tutorial.steps[{index}]`
		if seen[step.id] then
			table.insert(problems, `{where}.id: "{step.id}" is used twice`)
		end
		seen[step.id] = true
		if buildables[step.buildable] == nil then
			table.insert(problems, `{where}.buildable: "{step.buildable}" is not a buildable`)
		end
		if step.kind == "level" and step.level == nil then
			table.insert(problems, `{where}.level: a level step needs the level to reach`)
		elseif step.kind == "owns" and step.level ~= nil then
			table.insert(problems, `{where}.level: an owns step has no level; remove it`)
		end
		local key = Tutorial.textKey(step.id)
		if strings == nil or strings[key] == nil then
			table.insert(problems, `Strings.Tutorial.{key}: missing; every tutorial step needs its text`)
		end
	end
	return problems
end

return Tutorial
