-- lune run catalog.luau <folder> <id ...>
-- Reads Roblox catalog items that people.py downloaded into <folder> as <id>.item, and writes what is in
-- them as catalog.json: clothing template and face ids, and each accessory's mesh, texture and place.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local folder = process.args[1]
local function three(v: any): { number }
	return { v.X, v.Y, v.Z }
end
local out = {}
for i = 2, #process.args do
	local id = process.args[i]
	local item: any = { handles = {} }
	for _, root in roblox.deserializeModel(fs.readFile(`{folder}/{id}.item`)) do
		local all = root:GetDescendants()
		table.insert(all, root)
		for _, d in all do
			if d.ClassName == "Shirt" then
				item.picture = tostring(d.ShirtTemplate)
			elseif d.ClassName == "Pants" then
				item.picture = tostring(d.PantsTemplate)
			elseif d.ClassName == "Decal" then
				item.picture = tostring(d.Texture)
			elseif d.Name == "Handle" then
				local handle: any = { size = three(d.Size) }
				if d.ClassName == "MeshPart" then
					handle.mesh, handle.texture, handle.fit = tostring(d.MeshId), tostring(d.TextureID), true
				end
				for _, child in d:GetChildren() do
					if child.ClassName == "SpecialMesh" then
						handle.mesh, handle.texture = tostring(child.MeshId), tostring(child.TextureId)
						handle.scale, handle.offset = three(child.Scale), three(child.Offset)
					elseif child.ClassName == "Attachment" then
						handle.attachment, handle.at = child.Name, { child.CFrame:GetComponents() }
					end
				end
				table.insert(item.handles, handle)
			end
		end
	end
	out[id] = item
end
fs.writeFile(`{folder}/catalog.json`, serde.encode("json", out))
