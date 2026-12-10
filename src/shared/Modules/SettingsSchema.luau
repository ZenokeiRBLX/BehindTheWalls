local Config = require(script.Parent:WaitForChild("Config"))

local SettingsSchema = {}

export type Definition = {
	Label: string,
	Hint: string?,
	Kind: "Slider" | "Toggle",
	Min: number,
	Max: number,
	Step: number,
	Default: number,
	Format: string?,
	DisplayScale: number?,
}

export type Section = {
	Title: string,
	Keys: { string },
}

local DEFINITIONS: { [string]: Definition } = Config.Settings.Definitions :: any

function SettingsSchema.definition(key: string): Definition?
	return DEFINITIONS[key]
end

function SettingsSchema.sections(): { Section }
	return Config.Settings.Sections
end

function SettingsSchema.keys(): { string }
	local keys = {}
	for _, section in Config.Settings.Sections do
		for _, key in section.Keys do
			if DEFINITIONS[key] then
				table.insert(keys, key)
			end
		end
	end
	return keys
end

function SettingsSchema.default(key: string): number
	local definition = DEFINITIONS[key]
	return if definition then definition.Default else 0
end

function SettingsSchema.sanitize(key: any, value: any): number?
	if type(key) ~= "string" then
		return nil
	end
	local definition = DEFINITIONS[key]
	if not definition then
		return nil
	end
	if type(value) == "boolean" then
		value = if value then 1 else 0
	end
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return nil
	end
	local step = math.max(definition.Step, 0.0001)
	local snapped = definition.Min + math.floor((value - definition.Min) / step + 0.5) * step
	local decimals = math.max(0, math.ceil(-math.log10(step)))
	local scale = 10 ^ math.min(decimals + 2, 6)
	snapped = math.floor(snapped * scale + 0.5) / scale
	return math.clamp(snapped, definition.Min, definition.Max)
end

function SettingsSchema.sanitizeAll(map: any): { [string]: number }
	local result: { [string]: number } = {}
	if type(map) ~= "table" then
		return result
	end
	for key, value in map do
		local sanitized = SettingsSchema.sanitize(key, value)
		if sanitized ~= nil then
			result[key] = sanitized
		end
	end
	return result
end

function SettingsSchema.fraction(key: string, value: number): number
	local definition = DEFINITIONS[key]
	if not definition or definition.Max <= definition.Min then
		return 0
	end
	return math.clamp((value - definition.Min) / (definition.Max - definition.Min), 0, 1)
end

function SettingsSchema.fromFraction(key: string, fraction: number): number
	local definition = DEFINITIONS[key]
	if not definition then
		return 0
	end
	local value = definition.Min + math.clamp(fraction, 0, 1) * (definition.Max - definition.Min)
	return SettingsSchema.sanitize(key, value) or definition.Default
end

function SettingsSchema.format(key: string, value: number): string
	local definition = DEFINITIONS[key]
	if not definition then
		return tostring(value)
	end
	if definition.Kind == "Toggle" then
		return if value >= 0.5 then "ON" else "OFF"
	end
	local shown = value * (definition.DisplayScale or 1)
	local pattern = definition.Format or "%d"
	if string.find(pattern, "%%d") then
		shown = math.floor(shown + 0.5)
	end
	return string.format(pattern, shown)
end

return SettingsSchema
