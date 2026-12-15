local ROWS_PER_CHUNK = 600

local function number(value: number): string
	return string.format("%.5f", value)
end

local function triple(v: Vector3): string
	return number(v.X) .. "," .. number(v.Y) .. "," .. number(v.Z)
end

local function rotation(cframe: CFrame): string
	local c = { cframe:GetComponents() }
	local list = {}
	for i = 4, 12 do
		table.insert(list, number(c[i]))
	end
	return table.concat(list, ",")
end

local function row(root: Instance, part: BasePart): string
	local top: Instance = part
	while top.Parent and top.Parent ~= root do
		top = top.Parent
	end
	local color = part.Color
	local shape = if part:IsA("Part") then part.Shape.Name else ""
	local path = string.sub(part:GetFullName(), #root:GetFullName() + 2)
	return table.concat({
		top.Name,
		(part.Parent :: Instance).Name,
		part.Name,
		part.ClassName,
		shape,
		part.Material.Name,
		part.MaterialVariant,
		string.format("%d,%d,%d", math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255)),
		number(part.Transparency),
		triple(part.Position),
		rotation(part.CFrame),
		triple(part.Size),
		path,
		"",
		tostring(part.CanCollide),
	}, "|")
end

return function(root: Instance, out: Instance): number
	for _, child in out:GetChildren() do
		child:Destroy()
	end
	local rows = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("MeshPart") and not d:IsA("UnionOperation") then
			table.insert(rows, row(root, d))
		end
	end
	local chunk = 0
	for first = 1, #rows, ROWS_PER_CHUNK do
		chunk += 1
		local module = Instance.new("ModuleScript")
		module.Name = string.format("Plan%03d", chunk)
		module.Source = "return [==[\n" .. table.concat(rows, "\n", first, math.min(first + ROWS_PER_CHUNK - 1, #rows)) .. "\n]==]\n"
		module.Parent = out
	end
	return #rows
end
