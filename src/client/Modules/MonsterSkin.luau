local MonsterSkin = {}

export type Skin = {
	mesh: MeshPart,
	settings: any,
	surface: SurfaceAppearance?,
	emissiveBase: number,
	layers: { [string]: { Decal } },
	bases: { [Decal]: number },
	phase: number,
	agitation: number,
	oozeOffset: number,
	nextStaticAt: number,
	staticTransparency: number,
	staticOffset: Vector2,
	nextSlipAt: number,
	slipUntil: number,
	hidden: boolean,
	rng: Random,
}

local function lerp(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function between(rng: Random, range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function beat(phase: number, second: number, width: number): number
	local p = phase % 1
	local first = math.exp(-((p - width) / width) ^ 2)
	local echo = math.exp(-((p - second) / width) ^ 2)
	return math.clamp(first + echo * 0.6, 0, 1)
end

local function setLayer(skin: Skin, name: string, transparency: number, offset: Vector2?)
	local decals = skin.layers[name]
	if not decals then
		return
	end
	for _, decal in decals do
		decal.Transparency = transparency
		if offset then
			decal.UVOffset = offset
		end
	end
end

local function slipInterval(skin: Skin, state: string): { number }
	local slip = skin.settings.Slip
	if state == "Caught" or state == "Attacking" then
		return slip.CaughtInterval
	end
	if skin.agitation >= slip.AgitatedAt then
		return slip.AgitatedInterval
	end
	return slip.CalmInterval
end

function MonsterSkin.attach(mesh: MeshPart, settings: any): Skin?
	if type(settings) ~= "table" then
		return nil
	end
	local surface = mesh:FindFirstChild(settings.SurfaceName)
	local layers: { [string]: { Decal } } = {}
	local bases: { [Decal]: number } = {}
	for _, child in mesh:GetChildren() do
		if child:IsA("Decal") then
			local layer = child:GetAttribute(settings.LayerAttribute)
			if type(layer) == "string" then
				local list = layers[layer]
				if not list then
					list = {}
					layers[layer] = list
				end
				table.insert(list, child)
				local base = child:GetAttribute(settings.BaseTransparencyAttribute)
				bases[child] = if type(base) == "number" then base else child.Transparency
			end
		end
	end
	local appearance = if surface and surface:IsA("SurfaceAppearance") then surface else nil
	if not appearance and next(layers) == nil then
		return nil
	end
	local rng = Random.new()
	local now = os.clock()
	return {
		mesh = mesh,
		settings = settings,
		surface = appearance,
		emissiveBase = if appearance then appearance.EmissiveStrength else 0,
		layers = layers,
		bases = bases,
		phase = rng:NextNumber(),
		agitation = 0,
		oozeOffset = rng:NextNumber(),
		nextStaticAt = 0,
		staticTransparency = 1,
		staticOffset = Vector2.zero,
		nextSlipAt = now + between(rng, settings.Slip.FirstDelay),
		slipUntil = 0,
		hidden = false,
		rng = rng,
	}
end

function MonsterSkin.strip(instance: Instance)
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("SurfaceAppearance") or descendant:IsA("Decal") then
			descendant:Destroy()
		end
	end
end

function MonsterSkin.setHidden(skin: Skin, hidden: boolean)
	if skin.hidden == hidden then
		return
	end
	skin.hidden = hidden
	if hidden then
		for _, decals in skin.layers do
			for _, decal in decals do
				decal.Transparency = 1
			end
		end
		skin.slipUntil = 0
	end
end

function MonsterSkin.update(skin: Skin, dt: number, now: number, state: string, visibility: number, distance: number)
	if skin.hidden then
		return
	end
	local settings = skin.settings
	local rng = skin.rng
	local goal = settings.Agitation[state] or 0
	skin.agitation += (goal - skin.agitation) * (1 - math.exp(-settings.AgitationSmoothing * dt))
	local agitation = skin.agitation
	local fade = math.clamp(visibility, 0, 1)

	local pulse = settings.Pulse
	skin.phase += dt * lerp(pulse.Bpm, pulse.AgitatedBpm, agitation) / 60
	local surface = skin.surface
	if surface then
		local strength = lerp(pulse.Low, pulse.High, beat(skin.phase, pulse.Second, pulse.Width))
		local flicker = if rng:NextNumber() < pulse.FlickerChance * agitation then rng:NextNumber(0.2, 0.6) else 1
		surface.EmissiveStrength = skin.emissiveBase * strength * (1 + pulse.AgitatedBoost * agitation) * flicker
	end

	local ooze = settings.Ooze
	skin.oozeOffset = (skin.oozeOffset - dt * lerp(ooze.Speed, ooze.AgitatedSpeed, agitation)) % 1
	local oozeBase = 1
	local oozeDecals = skin.layers[ooze.Layer]
	if oozeDecals and oozeDecals[1] then
		oozeBase = skin.bases[oozeDecals[1]]
	end
	setLayer(skin, ooze.Layer, 1 - (1 - oozeBase) * fade, Vector2.new(math.sin(now * ooze.WobbleSpeed) * ooze.Wobble, skin.oozeOffset))

	local static = settings.Static
	local warping = state == "Emerging" or state == "Entering"
	local slipping = now < skin.slipUntil
	if now >= skin.nextStaticAt then
		skin.nextStaticAt = now + 1 / static.Fps
		skin.staticOffset = Vector2.new(rng:NextNumber(), rng:NextNumber())
		local base = if warping then static.Warp else lerp(static.Calm, static.Agitated, agitation)
		if rng:NextNumber() < static.SpikeChance * (0.3 + agitation) then
			base = math.min(base, static.Spike)
		end
		skin.staticTransparency = base
	end
	local staticTransparency = if slipping then math.min(skin.staticTransparency, static.Spike) else skin.staticTransparency
	setLayer(skin, static.Layer, 1 - (1 - staticTransparency) * fade, skin.staticOffset)

	local slip = settings.Slip
	if not slipping and now >= skin.nextSlipAt then
		if distance <= slip.Range and fade > 0.5 then
			skin.slipUntil = now + between(rng, slip.Seconds)
			slipping = true
		end
		skin.nextSlipAt = now + between(rng, slipInterval(skin, state))
	end
	if slipping then
		local jitter = Vector2.new(rng:NextNumber(-1, 1) * slip.Jitter, rng:NextNumber(-1, 1) * slip.Jitter * 0.3)
		setLayer(skin, slip.Layer, rng:NextNumber(0, slip.Flicker), jitter)
	else
		setLayer(skin, slip.Layer, 1, Vector2.zero)
	end
end

function MonsterSkin.detach(skin: Skin)
	for _, decals in skin.layers do
		for _, decal in decals do
			if decal.Parent then
				decal.Transparency = skin.bases[decal]
				decal.UVOffset = Vector2.zero
			end
		end
	end
	local surface = skin.surface
	if surface and surface.Parent then
		surface.EmissiveStrength = skin.emissiveBase
	end
end

return MonsterSkin
