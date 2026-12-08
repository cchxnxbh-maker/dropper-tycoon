--!strict
-- PropArt: the look of the small things round the factory (art pass 2, ADR 0034): each purchase pad and its steel
-- frame, the stand that holds each plot's sign, the stand that holds the leaderboard, and the gold coin of a cash drop.
-- None of it is gameplay. The pad keeps the size and place `FactoryLayout.pad` gives it, the sign and the board keep
-- theirs from `Config.Plots` and `Config.Engagement`, and every frame, post and lamp is see-through to touches and
-- walks.
--
-- Pure Luau: no Roblox types, so Lune tests it. Every look comes from `Config.Art`.
--
-- State owned: none.
--
-- Usage:
--     local pad = Pieces.make(PropArt.pad(def, Config.Factory, Config.Art), plot.pivot, plot.pads)
--     for _, piece in PropArt.padFrame(Config.Factory, Config.Art) do
--         Pieces.make(piece, pad.CFrame, pad)
--     end

local FactoryLayout = require("./FactoryLayout")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box
type Leaderboard = typeof(({} :: Types.Engagement).leaderboard)
type CashDrops = typeof(({} :: Types.Bonus).drops)

-- A stand's frame is this much deeper than what it holds on each side, so its edges show round the face.
local FRAME_LIP = 0.1 -- const: an art fact; just proud of the face
local SIDES = { -1, 1 } -- const: left and right
-- The leaderboard marks this many ranks with their own colours.
local MEDALS = 3 -- const: gold, silver and bronze

local PropArt = {}

local function box(
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
	material: string?
): Box
	return {
		name = name,
		x = x,
		y = y,
		z = z,
		sx = sx,
		sy = sy,
		sz = sz,
		color = color,
		material = material,
		solid = false,
	}
end

--[[
	A machine's purchase pad: where `FactoryLayout.pad` puts it, glowing in the theme's pad colour. The player's client
	greys it out while they cannot pay for it.
	@param def the machine's definition
	@param factory the factory config
	@param art the theme
	@return the pad's box, in plot studs; it is solid and touchable, since standing on it buys
]]
function PropArt.pad(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): Box
	local pad = FactoryLayout.pad(def, factory)
	pad.color = art.signals.pad
	pad.material = art.pads.material
	return pad
end

--[[
	The dark steel frame round a pad, with a yellow cap on each corner.
	@param factory the factory config, for the pad's size
	@param art the theme
	@return the pieces, in studs from the pad's centre
]]
function PropArt.padFrame(factory: Types.Factory, art: Types.Art): { Box }
	local look = art.pads
	local size = factory.padSize
	local bottom = -factory.padThickness / 2
	local height = factory.padThickness + look.frameRise
	local out = size / 2 + look.frameWidth / 2
	local y = bottom + height / 2
	local frame = art.colors.frame
	local pieces: { Box } = {}
	for _, side in SIDES do
		table.insert(pieces, box(`FrameZ{side}`, 0, y, side * out, size, height, look.frameWidth, frame, "Metal"))
		table.insert(pieces, box(`FrameX{side}`, side * out, y, 0, look.frameWidth, height, size, frame, "Metal"))
	end
	local capHeight = height + look.frameRise
	for _, sx in SIDES do
		for _, sz in SIDES do
			local cap = look.cornerSize
			table.insert(
				pieces,
				box(
					`Corner{sx}{sz}`,
					sx * out,
					bottom + capHeight / 2,
					sz * out,
					cap,
					capHeight,
					cap,
					art.colors.trim,
					"Metal"
				)
			)
		end
	end
	return pieces
end

type StandLook = {
	postWidth: number,
	footSize: number,
	footHeight: number,
	frameWidth: number,
	capHeight: number,
	lampSize: number,
	lightRange: number,
	lightBrightness: number,
}

-- A stand round a face `width` by `height` whose bottom edge is `lift` above the ground and whose centre is at x, z:
-- a frame round the face, a yellow cap along its top, a steel post on a foot at each side, and a lamp on each post.
-- `postZ` is where the posts stand across the face, so a stand at a plot's edge can keep its feet on the plot.
local function stand(
	art: Types.Art,
	look: StandLook,
	x: number,
	z: number,
	postZ: number,
	width: number,
	height: number,
	lift: number,
	depth: number
): { Box }
	local frame = art.colors.frame
	local w = look.frameWidth
	local frameDepth = depth + 2 * FRAME_LIP
	local top = lift + height + w
	local capTop = top + look.capHeight
	local postX = width / 2 + w + look.postWidth / 2
	local pieces: { Box } = {
		box("FrameTop", x, lift + height + w / 2, z, width + 2 * w, w, frameDepth, frame, "Metal"),
		box("FrameBottom", x, lift - w / 2, z, width + 2 * w, w, frameDepth, frame, "Metal"),
		box("Cap", x, top + look.capHeight / 2, z, width + 2 * w, look.capHeight, frameDepth, art.colors.trim, "Metal"),
	}
	for _, side in SIDES do
		table.insert(
			pieces,
			box(
				`FrameSide{side}`,
				x + side * (width / 2 + w / 2),
				lift + height / 2,
				z,
				w,
				height,
				frameDepth,
				frame,
				"Metal"
			)
		)
		local px = x + side * postX
		table.insert(
			pieces,
			box(`Post{side}`, px, capTop / 2, postZ, look.postWidth, capTop, look.postWidth, art.colors.steel, "Metal")
		)
		table.insert(
			pieces,
			box(
				`Foot{side}`,
				px,
				look.footHeight / 2,
				postZ,
				look.footSize,
				look.footHeight,
				look.footSize,
				frame,
				"Metal"
			)
		)
		local lamp = box(
			`Lamp{side}`,
			px,
			capTop + look.lampSize / 2,
			postZ,
			look.lampSize,
			look.lampSize,
			look.lampSize,
			art.colors.lamp,
			"Neon"
		)
		lamp.shape = "Ball"
		lamp.lightRange = look.lightRange
		lamp.lightBrightness = look.lightBrightness
		table.insert(pieces, lamp)
	end
	return pieces
end

--[[
	The stand that holds a plot's sign at its front edge: frame, cap, posts, feet and lamps. The posts' feet stay on
	the plot.
	@param art the theme
	@param plots the plot config, for the sign's size and place
	@return the pieces, in plot studs from the plot's pivot
]]
function PropArt.signStand(art: Types.Art, plots: Types.Plots): { Box }
	local front = -plots.baseSize / 2
	local look = art.sign
	local postZ = front + math.max(look.postWidth, look.footSize) / 2
	return stand(
		art,
		look,
		0,
		front + plots.signThickness / 2,
		postZ,
		plots.signWidth,
		plots.signHeight,
		plots.signLift,
		plots.signThickness
	)
end

--[[
	The stand that holds the leaderboard in the middle of the map.
	@param art the theme
	@param board the leaderboard config, for the board's size and place
	@param thickness the board's thickness in studs
	@return the pieces, in world studs
]]
function PropArt.boardStand(art: Types.Art, board: Leaderboard, thickness: number): { Box }
	return stand(
		art,
		art.board,
		board.centre.x,
		board.centre.z,
		board.centre.z,
		board.width,
		board.height,
		board.lift,
		thickness
	)
end

--[[
	A cash drop: a gold coin on its edge, with a light. Its axis is its own x, so turning it about y spins it.
	@param art the theme
	@param drops the cash drop config, for the coin's width
	@return the coin's box, centred on the origin; it is not solid, so characters pass through it, but it can be touched
]]
function PropArt.coin(art: Types.Art, drops: CashDrops): Box
	local look = art.coin
	local coin = box("CashDrop", 0, 0, 0, look.thickness, drops.size, drops.size, look.color, look.material)
	coin.shape = "Cylinder"
	coin.lightRange = look.lightRange
	coin.lightBrightness = look.lightBrightness
	return coin
end

--[[
	Art values that cannot work together.
	@param art the theme
	@param factory the factory config
	@return one readable line per problem, empty when they fit
]]
function PropArt.problems(art: Types.Art, factory: Types.Factory): { string }
	local problems: { string } = {}
	if art.pads.frameWidth >= factory.padGap then
		table.insert(problems, "Art.pads.frameWidth: must be less than Factory.padGap, or the frame reaches the belt")
	end
	if #art.board.rankColors < MEDALS then
		table.insert(problems, "Art.board.rankColors: needs a colour for each of the top three")
	end
	return problems
end

return PropArt
