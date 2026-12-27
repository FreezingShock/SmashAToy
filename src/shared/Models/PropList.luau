-- Every prop: decoration that stands in, hangs in or is stuck to the arcade. Catalogued as
-- kind "prop"; where each goes is Shared.DecorLayout.
local Props = script.Parent.Props
local Center = require(Props.Center)
local WinterProps = require(script.Parent.WinterProps)

export type Prop = { id: string, name: string, parts: { any } }

local list: { Prop } = {}

local function add(id: string, name: string, parts: { any })
	table.insert(list, { id = id, name = name, parts = parts })
end

require(Props.Plants)(add)
require(Props.Seats)(add)
require(Props.Floor)(add)
require(Props.Wall)(add)
require(Props.Hanging)(add)
Center.props(add)
require(Props.Gates).props(add)
for _, prop in WinterProps.list(false) do
	add(prop.id, prop.name, prop.parts)
end

return list
