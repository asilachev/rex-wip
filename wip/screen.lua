-- Draws a dashboard: header, list, details and footer, and what a click on each does.
local config = require("wip.config")
local text = require("wip.text")
local style = require("wip.style")
local agents = require("wip.agents")
local cpu = require("wip.cpu")
local page = require("wip.page")
local list = require("wip.list")
local details = require("wip.details")
local control = require("wip.control")
local closing = require("wip.closing")
local picker = require("wip.picker")

local shared, MACHINES = config.shared, config.MACHINES
local CHAR, fit, flow = text.CHAR, text.fit, text.flow
local look, dress = style.look, style.dress
local can_type, can_choose = agents.can_type, agents.can_choose
local graph = cpu.graph
local print_page = page.print_page
local list_page = list.list_page
local detail_page = details.detail_page
local KEYS, press, current, select, move, page_by, further, jump, reply, stop_typing, next_needing, show =
  control.KEYS,
  control.press,
  control.current,
  control.select,
  control.move,
  control.page_by,
  control.further,
  control.jump,
  control.reply,
  control.stop_typing,
  control.next_needing,
  control.show

local function draw_header(self, screen)
  local width, now, count = screen.width, rex.time.now(), { needs = 0, working = 0, quiet = 0 }
  for _, row in ipairs(self.all) do
    count[row.group] = count[row.group] + 1
  end
  local row = current(self)
  if self.reading and not self.wide then
    screen:print(2, 1, look("work")("‹ Back"))
    self.zones[#self.zones + 1] = {
      1,
      1,
      12,
      2,
      function()
        stop_typing(self)
        self.reading = false
      end,
    }
    local at, needs = 0, 0
    for _, other in ipairs(self.rows) do
      if other.group == "needs" then
        needs = needs + 1
        if other == row then at = needs end
      end
    end
    if at > 0 then
      local text = at .. " of " .. needs
      screen:print(width - #text, 1, look("you")(text))
    end
    return
  end
  local right = width - 1
  local picking = self.picking
  if self.filter or self.typing == "filter" or picking then
    local text = #self.rows .. " of " .. #self.all
    if picking then text = #picking.found .. (#picking.found == 1 and " theme" or " themes") end
    screen:print(right - #text, 1, look("faint")(text))
    local field = (picking or self.typing == "filter") and self.field
    screen:print(3, 1, look("you", "bold")("› "), look("bright")(field and "" or self.filter))
    if field then
      local before = field.text:sub(1, field.at)
      local cell = field.text:sub(field.at + 1):match("^" .. CHAR) or " "
      screen:print(
        5,
        1,
        look("bright")(before),
        style.cursor(cell),
        look("bright")(field.text:sub(field.at + #cell + 1))
      )
    end
    return
  end
  local x = 3
  local function say(text, style)
    if x + rex.text.width(text) > right then return end
    screen:print(x, 1, style(text))
    x = x + rex.text.width(text) + 3
  end
  if width >= 60 then
    say("WIP", look("bright", "bold"))
    x = x - 1
  end
  if count.needs > 0 then
    say(count.needs .. (count.needs == 1 and " needs you" or " need you"), look("you", "bold"))
  else
    say("Nothing needs you", look("done"))
  end
  if count.working > 0 then say(count.working .. " working", look("soft")) end
  if count.quiet > 0 then say(count.quiet .. " quiet", look("faint")) end
  local away = shared.away
  if away and away.till > now then say("while you were away: " .. away.text, look("done")) end
  -- The machines, from the right, as far as they fit.
  local to = right - 1
  for n = #MACHINES, 1, -1 do
    local machine, pieces, size = MACHINES[n], {}, 0
    local function add(text, style)
      pieces[#pieces + 1], size = style(text), size + rex.text.width(text)
    end
    add(machine.name .. " ", look(machine.problem and "bad" or "faint"))
    if machine.problem then
      add("can't be read", look("bad"))
    elseif machine.remote and not machine.seen_at then
      add("connecting…", look("faint"))
    else
      local use, lately = graph(machine.load, 6)
      if use then
        add(use, look("cpu"))
        add((" %2d%%"):format(math.floor(lately * 100 + 0.5)), look("soft"))
      elseif #MACHINES == 1 then
        size = 0
      end
    end
    if size == 0 or to - size < x + 2 then break end
    screen:print(to - size + 1, 1, unpack(pieces))
    to = to - size - 4
  end
end

local function draw_footer(self, screen)
  local width, y = screen.width, screen.height
  local note = shared.note and shared.note_until > rex.time.now() and shared.note
  -- A problem can stay for long, so it lets short notices and what helps while typing through.
  local problem = not self.typing and shared.problem
  if note or problem then
    local bad = not note or shared.note_bad
    return screen:print(3, y, look(bad and "bad" or "done")(fit(note or problem, width - 4)))
  end
  local x, row = 3, current(self)
  -- A click on a shortcut does the same as its key.
  local function hint(key, label, room)
    local size = rex.text.width(key) + 1 + rex.text.width(label)
    if width < (room or 0) or x + size > width then return end
    screen:print(x, y, look("text", "bold")(key), look("faint")(" " .. label))
    self.zones[#self.zones + 1] = {
      x,
      y,
      x + size - 1,
      y,
      function()
        if KEYS[key] then press(self, { key = key }) end
      end,
    }
    x = x + size + 3
  end
  if self.typing == "reply" then
    hint("enter", self.next_up and "send, then next" or "send")
    if self.next_up then hint("tab", "skip") end
    return hint("esc", "stop replying")
  end
  if self.typing == "choice" then
    hint("1-" .. #self.choosing.choice.options, "choose")
    if self.choosing.shape and not self.choosing.seen then hint("↓", "read the rest") end
    if self.next_up then hint("tab", "skip") end
    hint("enter", "go to tab")
    return hint("esc", "stop choosing")
  end
  if self.typing == "theme" then
    hint("enter", "keep")
    hint("↑↓", "preview")
    if self.field.text == "" then
      screen:print(x, y, look("faint")(fit("type to find one", math.max(0, width - x - 18))))
      x = x + 19
    end
    return hint("esc", "back")
  end
  if self.typing == "close" then return end -- draw_question has its own keys
  if self.typing == "filter" then
    hint("enter", "go to tab")
    hint("↑↓", "choose")
    return hint("esc", self.filter and "clear filter" or "stop filtering")
  end
  if not self.wide and not self.reading then hint("→", "read") end
  if row and can_type(row) then hint("r", "reply") end
  if row and can_choose(row) then hint("r", "choose") end
  hint("enter", "go to tab")
  if self.full then
    hint("→←", "scroll")
  elseif self.more == (row and row.key) and (self.wide or self.reading) then
    hint("→", "whole message")
  end
  if self.wide or not self.reading then
    hint("/", "filter")
    hint("c", shared.compact and "full list" or "compact list")
  end
  if row and row.group == "quiet" and not closing.refusal(self.all, row) then hint("x", "close tab") end
  local before = x
  hint("- +", "CPU every " .. shared.every .. "s")
  if x > before then -- each sign has its own click
    table.remove(self.zones)
    self.zones[#self.zones + 1] = { before - 1, y, before, y, function() KEYS["-"](self) end }
    self.zones[#self.zones + 1] = { before + 1, y, before + 3, y, function() KEYS["+"](self) end }
  end
  if self.options.float then
    if not self.filter then hint("t", "keep in a tab", 120) end
    hint("esc", self.filter and "clear filter" or "close")
  elseif self.filter then
    hint("esc", "clear filter")
  end
  -- For bug reports, where it's in nobody's way. The screenshots don't need a new one each time.
  local version = "v" .. config.VERSION
  if not config.demo and x + #version <= width then screen:print(width - #version - 1, y, look("faint")(version)) end
end

local function draw_list(self, screen, width, height)
  local page = list_page(self, width, shared.compact)
  local card, top = page.card, self.top
  self.places, self.visible = page.places, height
  for i, p in ipairs(page.places) do
    if p.row.key == self.selected and not self.scrolled then
      local bottom = p.y + p.h - 1 + (i < #page.places and 1 or 0)
      if bottom > top + height then top = bottom - height end
      if p.from - 1 < top then top = p.from - 1 end
    end
  end
  self.top = math.max(0, math.min(top, page.height - height))
  local function row_of(y) return y - self.top + 2 end
  if card then
    -- Rex stretches the background of the outermost cells into the window's margin,
    -- but not half blocks, so the card stays a column away from the window's edges.
    local wide = width - (self.wide and 1 or 2)
    for y = card.from, card.to do
      if y > self.top and y <= self.top + height then
        screen:print(2, row_of(y), look("text", nil, true)((" "):rep(wide)))
      end
    end
    if card.above and card.from - 1 > self.top then
      screen:print(2, row_of(card.from - 1), look("card")(("▄"):rep(wide)))
    end
    if card.below and card.to < self.top + height then
      screen:print(2, row_of(card.to + 1), look("card")(("▀"):rep(wide)))
    end
  end
  print_page(screen, page, 1, 3, self.top, height)
  for i, p in ipairs(page.places) do
    local from, to = math.max(p.y, self.top + 1), math.min(p.y + p.h - 1, self.top + height)
    if from <= to then
      -- A click selects; on the selected one it goes to its tab.
      self.zones[#self.zones + 1] = {
        1,
        row_of(from),
        width,
        row_of(to),
        function()
          if self.typing then stop_typing(self) end
          if not self.wide then
            select(self, i)
            self.reading = true
          elseif p.row.key == self.selected then
            jump(self)
          else
            select(self, i)
          end
          self.scrolled = true -- what was clicked is in view already
        end,
      }
    end
  end
  local below = 0
  for _, p in ipairs(page.places) do
    if p.y + p.h - 1 > self.top + height then below = below + 1 end
  end
  if below > 0 and screen.height >= 8 then
    screen:print(3, height + 3, look("faint")("↓ " .. below .. " more"))
    self.zones[#self.zones + 1] = { 1, height + 3, width, height + 3, function() page_by(1)(self) end }
  end
end

-- The themes to pick from, in the list's place.
local function draw_themes(self, screen, width, height)
  local page, picking = picker.list_page(self, width), self.picking
  local place = page.places[picking.at]
  self.visible = height
  if place then
    if place.y > picking.top + height then picking.top = place.y - height end
    if place.y - 1 < picking.top then picking.top = math.max(0, place.y - (picking.at == 1 and 1 or 2)) end
  end
  picking.top = math.max(0, math.min(picking.top, page.height - height))
  print_page(screen, page, 1, 3, picking.top, height)
  for i, p in ipairs(page.places) do
    local y = p.y - picking.top
    if y >= 1 and y <= height then
      -- A click previews, and a second one keeps.
      self.zones[#self.zones + 1] = {
        1,
        y + 2,
        width,
        y + 2,
        function()
          if picking.at == i then return picker.keep(self) end
          picking.at = i
        end,
      }
    end
  end
end

local function draw_detail(self, screen, x, width, height)
  local row = current(self)
  if not row then return end
  self.more = nil
  local page = detail_page(self, row, width, height)
  self.down_max = math.max(0, page.height - height)
  if self.full ~= row.key and self.typing ~= "choice" then self.down = 0 end
  self.down = math.min(self.down, self.down_max)
  -- While a reply is typed its box stays in view, however little room there is.
  if self.typing == "reply" and page.box then self.down = math.max(0, page.box.y + page.box.h - height) end
  self.room = height
  -- A choice counts only once all of its prompt has been on screen.
  local choosing = self.typing == "choice" and self.replying == row.key and page.box and self.choosing
  local shape = table.concat({ width, height, page.height }, "x")
  if choosing and choosing.shape ~= shape then
    choosing.shape, choosing.read, choosing.seen, self.down = shape, 0, false, 0
  end
  if choosing and self.down <= choosing.read then
    choosing.read = math.max(choosing.read, self.down + height)
    choosing.seen = choosing.read >= page.box.y + page.box.h - 1
  end
  print_page(screen, page, x, 3, self.down, height)
  local function zone(y, h, run)
    local from, to = math.max(1, y - self.down), math.min(height, y + h - 1 - self.down)
    if from <= to then self.zones[#self.zones + 1] = { x, from + 2, x + width - 1, to + 2, run } end
  end
  if page.box then
    zone(page.box.y, page.box.h, function()
      if self.typing ~= "reply" and self.typing ~= "choice" then
        if can_type(row) or can_choose(row) then
          reply(self)
        else
          jump(self)
        end
      end
    end)
  end
  if page.more_y then zone(page.more_y, 1, function() further(self) end) end
end

-- Nothing to list: because nothing is open, or because it couldn't be read.
local function draw_empty(screen)
  local problems, y = { shared.problem }, 3
  for _, machine in ipairs(MACHINES) do
    if machine.problem then problems[#problems + 1] = machine.name .. " can't be read: " .. machine.problem end
  end
  for _, problem in ipairs(problems) do
    for _, words in ipairs((flow(problem, screen.width - 4))) do
      screen:print(3, y, unpack(dress(words, "bad")))
      y = y + 1
    end
  end
  if y == 3 then
    screen:print(3, 3, look("faint")(shared.loaded and "No tabs are open." or "Looking for agents…"))
  end
end

-- Whether to close a tab, over the last lines of the dashboard. All of it has to fit,
-- or y does nothing: what would close mustn't be cut off.
local function draw_question(self, screen)
  local width, height = screen.width, screen.height
  local lines = flow(self.closing.question, width - 4)
  local function line(y, ...)
    screen:print(1, y, look("text")((" "):rep(width)))
    screen:print(3, y, ...)
  end
  local fits = #lines < height
  self.closing.shown = fits
  if not fits then return line(height, look("bad")(fit("This window is too small to ask.", width - 4))) end
  for i, words in ipairs(lines) do
    line(height - #lines + i - 1, unpack(dress(words, "you")))
  end
  line(height, look("text", "bold")("y"), look("faint")(" close   any other key keeps it"))
end

local function draw(self, screen)
  local width, height = screen.width, screen.height
  self.wide, self.narrow, self.zones = width >= 100, width < 60, {}
  style.use(picker.shown(self)) -- before anything is drawn, because dashboards can differ
  if style.colors().ground then -- otherwise the background is Rex's
    for y = 1, height do
      screen:print(1, y, look("text")((" "):rep(width)))
    end
  end
  if #self.all == 0 then
    screen:print(3, 1, look("bright", "bold")("WIP"))
    return draw_empty(screen)
  end
  if self.typing == "choice" then self.reading = not self.wide end -- never choose what isn't shown
  draw_header(self, screen)
  local reading = self.reading and not self.wide
  -- Narrow screens are for thumbs, so an open agent has buttons there.
  if
    reading
    and self.narrow
    and not self.typing
    and height >= 16
    and not (shared.note and shared.note_until > rex.time.now())
  then
    local x, row = 2, current(self)
    for _, button in ipairs {
      { "Go to tab", jump },
      {
        "Next",
        function(me)
          local after = row and next_needing(me, row)
          if after then
            show(me, after)
          else
            move(1)(me)
          end
        end,
      },
    } do
      local text = "  " .. button[1] .. "  "
      if x + #text <= width then
        screen:print(x, height - 1, look("text", nil, true)(text))
        self.zones[#self.zones + 1] = { x, height - 2, x + #text - 1, height, function() button[2](self) end }
        x = x + #text + 1
      end
    end
  else
    draw_footer(self, screen)
  end
  local body = math.max(1, height - 4)
  if #self.rows == 0 and not self.picking then return screen:print(3, 3, look("faint")("No agent or tab matches.")) end
  if self.wide then
    local list = math.min(100, math.floor(width * 0.48))
    self.width_of_list = list + 2
    if self.picking then
      draw_themes(self, screen, list, body)
    else
      draw_list(self, screen, list, body)
    end
    for y = 3, height - 2 do
      screen:print(list + 2, y, look("rule")("│"))
    end
    draw_detail(self, screen, list + 5, width - list - 6, body)
  elseif self.picking then
    draw_themes(self, screen, width, body)
  elseif reading then
    draw_detail(self, screen, self.narrow and 2 or 3, width - (self.narrow and 2 or 4), body)
  else
    draw_list(self, screen, width, body)
  end
  if self.typing == "close" then draw_question(self, screen) end
end

return {
  draw = draw,
}
