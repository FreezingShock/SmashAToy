-- A whole BOOK page from a description: the scroll (BookPage) and the enlarged view a pressed card opens
-- beside it (BookView), with stepping, going back and NEW taken care of. The pages for tools, machines, charms and
-- traits are each one of these; they only say what is in them.
local BookPage = require(script.Parent.BookPage)
local BookView = require(script.Parent.BookView)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)

local BookDeck = {}

export type Spec = {
	kind: string, -- the start of its keys in `fresh`: "charms"
	noun: string,
	sections: { BookPage.Section },
	columns: { number }?,
	lines: number?,
	art: (parent: Instance, item: BookPage.Item, size: number) -> GuiObject,
	tip: (state: any, item: BookPage.Item, section: BookPage.Section) -> TooltipCard.Tip,
	status: (state: any, item: BookPage.Item, section: BookPage.Section) -> BookPage.Status,
	note: ((state: any, section: BookPage.Section, found: number) -> string?)?,
	-- the enlarged view of one thing; `again` draws it once more after the page changed what it shows
	view: (state: any, item: BookPage.Item, section: BookPage.Section, again: () -> ()) -> BookView.Show,
	opened: ((item: BookPage.Item) -> ())?, -- a card was pressed or stepped to: forget what was picked in the last one
	waiting: ((state: any, section: BookPage.Section) -> number?)?, -- coins that can be claimed there
	claim: ((section: BookPage.Section) -> ())?,
}

-- a set's rewards: the coins waiting now, and taking them
export type Claims = { waiting: (state: any) -> number?, claim: () -> () }

export type Page = {
	root: Frame,
	draw: (state: any, fresh: { [string]: boolean }) -> (),
	open: (id: string) -> (),
	shut: () -> boolean, -- back to the scroll; false when it was there already
	arrive: () -> (),
}

function BookDeck.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, name: string, spec: Spec): Page
	local root = Ui.clear({ Name = name, Position = position, Size = UDim2.fromOffset(size.X, size.Y), Visible = false, Parent = parent })
	local order: { BookPage.Item } = {}
	local at: { [string]: number } = {}
	local sectionOf: { [string]: BookPage.Section } = {}
	for _, section in spec.sections do
		for _, item in section.items do
			table.insert(order, item)
			at[item.id], sectionOf[item.id] = #order, section
		end
	end
	local last: any = nil
	local news: { [string]: boolean } = {}
	local open: string? = nil
	local view: BookView.View? = nil
	local show: () -> ()
	local page: BookPage.Page

	local function look(id: string)
		open = id
		news[`{spec.kind}:{id}`] = nil
		if spec.opened then
			spec.opened(order[at[id]])
		end
		show()
		page.choose(id)
	end

	page = BookPage.new(root, compact, UDim2.new(), size, {
		noun = spec.noun,
		sections = spec.sections,
		columns = spec.columns,
		lines = spec.lines,
		art = spec.art,
		tip = function(item)
			return if last then spec.tip(last, item, sectionOf[item.id]) else nil
		end,
		press = function(item)
			look(item.id)
		end,
		claim = spec.claim,
	})

	local function paint()
		page.draw(function(item, section)
			local status = spec.status(last, item, section)
			status.fresh = news[`{spec.kind}:{item.id}`]
			return status
		end, function(section, found)
			return if spec.note then spec.note(last, section, found) else nil
		end)
		if spec.waiting then
			for _, section in spec.sections do
				page.ready(section.id, spec.waiting(last, section))
			end
		end
	end

	local function shut(): boolean
		if not open then
			return false
		end
		paint() -- it has been looked at, so NEW goes
		open = nil
		if view then
			view.hide()
		end
		return true
	end

	show = function()
		if not open or not last then
			return
		end
		local v: BookView.View = view or BookView.beside(root, compact, page, size, {
			step = function(way: number)
				look(order[(at[open :: string] - 1 + way) % #order + 1].id)
			end,
			back = shut,
		})
		view = v
		v.show(spec.view(last, order[at[open]], sectionOf[open], show))
	end

	return {
		root = root,
		draw = function(state, fresh)
			last, news = state, fresh
			paint()
			show()
		end,
		open = look,
		shut = shut,
		arrive = page.arrive,
	}
end

return BookDeck
