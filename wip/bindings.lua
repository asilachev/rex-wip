-- The two actions that open the dashboard, with their keys. This runs in your
-- init.lua, not in the plugin.
local FLAVOR = "asilachev.wip.dashboard"

-- Opens the dashboard, or says why it can't. Rex itself only says that the plugin failed.
local function open(method, args)
  local answer, err = rex.call(method, args)
  if answer then return answer end
  err = tostring(err)
  if err:find("plugin failed to start", 1, true) or err:find("flavor not found", 1, true) then
    err = "The WIP dashboard didn't start. It needs Rex Server 1.1. The reason is in: rex server logs"
  end
  error(err, 0)
end

-- Shows the dashboard over the current tab, or closes it if it's already there.
local function toggle(ctx)
  if not ctx.session_id then return end
  local view = assert(rex.call("session.view", { session_id = ctx.session_id }))
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.window_id == view.active_window_id and window.layers or {}) do
      for _, block in ipairs(layer.kind ~= "tiled" and layer.blocks or {}) do
        if block.flavor == FLAVOR then
          assert(rex.call("session.close_layer", { session_id = ctx.session_id, layer_id = layer.layer_id }))
          return
        end
      end
    end
  end
  open("session.new_layer", {
    session_id = ctx.session_id,
    window_id = view.active_window_id,
    focus = true,
    bounds = { 0.1, 0.08, 0.8, 0.84 },
    layout = { block = { flavor = FLAVOR, label = "WIP", options = { float = true } } },
  })
end

-- Goes to the dashboard's own tab, or opens one.
local function open_tab(ctx)
  if not ctx.session_id then return end
  local window_id
  local listed = assert(rex.call("session.list_blocks", { session_id = ctx.session_id }))
  for _, block in ipairs(listed.blocks or {}) do
    if block.flavor == FLAVOR and block.window_id then window_id = block.window_id end
  end
  if not window_id then
    window_id = open("session.new_window", {
      session_id = ctx.session_id,
      window_label = "WIP",
      layout = { block = { flavor = FLAVOR, label = "WIP" } },
    }).window_id
  end
  rex.client.queue("session.select", { session_id = ctx.session_id, window_id = window_id })
end

return function(keys)
  rex.action { name = "wip_toggle", title = "WIP: Show or Hide Agents", run = toggle }
  rex.action { name = "wip_tab", title = "WIP: Open in a Tab", run = open_tab }
  if keys.toggle then rex.bind(keys.toggle, "wip_toggle") end
  if keys.tab then rex.bind(keys.tab, "wip_tab") end
end
