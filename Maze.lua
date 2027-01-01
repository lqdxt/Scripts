local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("PathfinderApp")
if old then old:Destroy() end

local COLS, ROWS, CELL = 30, 14, 22
local SPEED, RADIUS = 125, 9
local PATIENCE = 60
local THINK_TIME = 0.8
local TURN_SPEED = math.rad(270)
local SQRT2 = math.sqrt(2)
local MODES = { "BALANCED", "SAFE" }
local DIRS = {
 {1, 0}, {-1, 0}, {0, 1}, {0, -1},
 {1, 1}, {1, -1}, {-1, 1}, {-1, -1},
}

local theme = {
 floor = Color3.new(0, 0, 0), ball = Color3.fromRGB(150, 150, 150),
 exit = Color3.fromRGB(139, 90, 43),
 bg = Color3.fromRGB(18, 20, 28), panel = Color3.fromRGB(28, 31, 43),
 button = Color3.fromRGB(38, 42, 58), wall = Color3.new(1, 1, 1),
 text = Color3.fromRGB(230, 235, 245), blue = Color3.fromRGB(90, 160, 255),
 pink = Color3.fromRGB(255, 120, 180), red = Color3.fromRGB(255, 90, 90),
 green = Color3.fromRGB(90, 220, 140), yellow = Color3.fromRGB(240, 200, 90),
}

local walls, cells, connections = {}, {}, {}
local entities = {}
local hp = 100
local start, goal = { x = 1, y = 1 }, { x = COLS, y = ROWS }
local mode = 1
local tool = "wall"
local generation = 0
local topRight = false

local function create(class, props, parent)
 local inst = Instance.new(class)
 for k, v in pairs(props) do inst[k] = v end
 inst.Parent = parent
 return inst
end

local function round(inst, radius)
 create("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local function connect(signal, fn)
 table.insert(connections, signal:Connect(fn))
end

local gui = create("ScreenGui", {
 Name = "PathfinderApp", ResetOnSpawn = false,
 ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, pg)

local W, H = COLS * CELL + 40, ROWS * CELL + 230
local root = create("Frame", {
 Size = UDim2.fromOffset(W, H), Position = UDim2.fromScale(0.5, 0.5),
 AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = theme.bg,
 BorderSizePixel = 0, Active = true,
}, gui)
round(root, 12)

local scale = create("UIScale", {}, root)
local function fit()
 local s = gui.AbsoluteSize
 if s.X > 0 and s.Y > 0 then
  scale.Scale = math.min(1, (s.X - 16) / W, (s.Y - 16) / H)
 end
end
connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)
fit()

local function label(parent, text, x, y, w, h, size)
 return create("TextLabel", {
  Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
  BackgroundTransparency = 1, TextColor3 = theme.text, TextSize = size,
  Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
 }, parent)
end

local function button(parent, text, x, y, w, onClick)
 local b = create("TextButton", {
  Text = text, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 32),
  BackgroundColor3 = theme.button, BorderSizePixel = 0,
  TextColor3 = theme.text, Font = Enum.Font.GothamBold, TextSize = 12,
 }, parent)
 round(b, 6)
 b.Activated:Connect(function() onClick(b) end)
 return b
end

local header = create("Frame", {
 Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Active = true,
}, root)
label(header, "MAZE", 20, 0, 360, 44, 14)

local board = create("Frame", {
 Position = UDim2.fromOffset(20, 56), Size = UDim2.fromOffset(COLS * CELL, ROWS * CELL),
 BackgroundColor3 = theme.floor, BorderSizePixel = 0, Active = true,
}, root)

for y = 1, ROWS do
 walls[y], cells[y] = {}, {}
 for x = 1, COLS do
  cells[y][x] = create("Frame", {
   Position = UDim2.fromOffset((x - 1) * CELL + 1, (y - 1) * CELL + 1),
   Size = UDim2.fromOffset(CELL - 2, CELL - 2),
   BackgroundColor3 = theme.floor, BorderSizePixel = 0,
  }, board)
  round(cells[y][x], 3)
 end
end

local function dot(color, size, z)
 local d = create("Frame", {
  Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
  BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = z,
 }, board)
 round(d, 99)
 return d
end
local startDot = dot(theme.pink, 14, 2)
local goalDot = dot(theme.exit, 18, 2)
local ball = dot(theme.ball, 16, 3)

local CONE_HALF, RAYS = math.rad(50), 31
local MIN_SIGHT, MAX_SIGHT = 2, math.ceil(math.sqrt(COLS * COLS + ROWS * ROWS))
local CONE_RANGE = 5 * CELL
local rays = {}
for i = 1, RAYS do
 rays[i] = create("Frame", {
  AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = theme.yellow,
  BackgroundTransparency = 0.65, BorderSizePixel = 0, Visible = false,
 }, board)
end

local function hideCone()
 for _, r in ipairs(rays) do r.Visible = false end
end

local controls = create("Frame", {
 Position = UDim2.fromOffset(20, 68 + ROWS * CELL), Size = UDim2.fromOffset(COLS * CELL, 152),
 BackgroundColor3 = theme.panel, BorderSizePixel = 0,
}, root)
round(controls, 8)
local status = label(controls, "", 10, 4, 640, 22, 11)

local function say(text, color)
 status.Text = text
 status.TextColor3 = color or theme.text
end

local LINES = {
 explore = { "Let's see what's down here...", "Poking around...", "This way looks promising", "Just having a look", "Haven't tried this bit yet", "Rolling along...", "Where does this go?", "Mapping it out in my head", "Left? Right? This one.", "So many corridors...", "Keep rolling", "I've got a good feeling about this one", "Just one more corner", "What's round here?", "These walls all look the same", "Let's try over there", "Somewhere new!", "Taking the scenic route", "Nothing ventured..." },
 think = { "Hmm, which way...", "Let me think", "Have I been here?", "Give me a second", "Looking around...", "Decisions, decisions", "One of these must be right", "Wait, let me check", "Think, ball, think", "My gut says... not sure", "Which one would I pick?", "Hang on a moment", "Weighing my options", "I could swear I know this" },
 back = { "Back to that junction", "There was another way back there", "Retracing my steps", "Let's try the other turn", "I skipped a path earlier", "Rewind a bit", "There was a turn I liked back there", "Going back for that other path", "Okay, plan B", "I'll try the one I ignored", "Backtracking, don't judge", "Last junction, here I come" },
 deadend = { "Dead end. Typical.", "Nothing here, leaving", "Nope, not this way", "That goes nowhere", "Turning around", "Well, that was pointless", "Just a wall. Great.", "Who built this?", "I'll pretend I didn't go here", "Crossing that one off", "Not even a crumb down here", "Back out we go" },
 missed = { "I must have missed something...", "It has to be here somewhere", "Starting over in my head", "Let me check everything again", "Did I skip a corner?", "The exit can't just vanish", "Right, once more, carefully", "I'll check behind every bush" },
 exit = { "There's the exit!", "I can see it!", "Finally!", "That's the way out!", "Straight ahead!", "Yes! Right there!", "Is that what I think it is?", "Exit!", "Nearly there!", "Don't blink, that's the door" },
 hurt = { "Ow! Get away from me!", "Run!", "It's after me!", "Not again!", "Find another way, fast", "That really hurt!", "Leave me alone!", "Too close!", "I'm not a snack!" },
 wary = { "What could that be?", "What is that red thing?", "I don't like the look of that", "Backing off...", "Is that thing moving?", "I'll go around", "Keeping my distance", "Maybe it hasn't seen me", "Something's lurking", "Quietly now...", "Not going near that", "Red means stop", "I'll wait for it to move" },
 changed = { "Wait... that changed", "That wasn't there before", "Huh? Did that just move?", "Am I seeing things?", "Hold on, this is different", "Who did that?", "I swear that was different", "The maze is playing tricks", "Okay, who moved that?", "That's new...", "My memory says otherwise", "Did I blink?", "Who's doing that?", "Huh?" },
 lost = { "Nothing is where I left it...", "I don't know this place anymore", "Is this even the same maze?", "I'm completely turned around", "Forget it, starting fresh", "Everything's moved!", "My mental map is useless now", "Where even am I?", "This maze has a mind of its own" },
 caught = { "The ball was caught", "It got me...", "Should have run faster", "Game over for the ball", "So close, yet so squashed", "Tell the exit I tried", "Never saw it coming", "That's the end of my roll" },
 nopath = { "No path found", "There's no way out", "I give up, it's sealed", "Every way is blocked", "I've looked everywhere", "Someone forgot the door", "Walls all the way round", "This one can't be done" },
 won = { "Made it out!", "Freedom!", "Found the exit", "Easy. Mostly.", "Out at last", "I knew the way all along", "Too easy!", "Sunlight at last!", "I deserve a rest", "Did you see that?", "Another maze beaten", "Never doubted it" },
}

-- lines that only make sense if the map has something in it
-- "walls": a wall or glass, "bush": a bush, "maze": any of the three
local NEEDS = {
 ["So many corridors..."] = "walls",
 ["Just one more corner"] = "walls",
 ["What's round here?"] = "walls",
 ["These walls all look the same"] = "walls",
 ["Where does this go?"] = "walls",
 ["One of these must be right"] = "walls",
 ["Back to that junction"] = "walls",
 ["There was another way back there"] = "walls",
 ["Let's try the other turn"] = "walls",
 ["I skipped a path earlier"] = "walls",
 ["There was a turn I liked back there"] = "walls",
 ["Going back for that other path"] = "walls",
 ["Last junction, here I come"] = "walls",
 ["Dead end. Typical."] = "walls",
 ["Just a wall. Great."] = "walls",
 ["Did I skip a corner?"] = "walls",
 ["I'll go around"] = "walls",
 ["Every way is blocked"] = "walls",
 ["Someone forgot the door"] = "walls",
 ["Walls all the way round"] = "walls",
 ["Who built this?"] = "maze",
 ["The maze is playing tricks"] = "maze",
 ["Is this even the same maze?"] = "maze",
 ["This maze has a mind of its own"] = "maze",
 ["Another maze beaten"] = "maze",
 ["I'll check behind every bush"] = "bush",
}

local function onMap()
 local has = {}
 for y = 1, ROWS do
  for x = 1, COLS do
   local t = walls[y][x]
   if t then
    has.maze = true
    has[t == "bush" and "bush" or "walls"] = true
   end
  end
 end
 return has
end

local spoken = { at = 0 }
-- picks a line that fits the map, never the same one twice running
local function line(kind)
 local has = onMap()
 local function fits(text)
  return not NEEDS[text] or has[NEEDS[text]]
 end
 -- routine chatter stays up for a few seconds so it can be read
 local routine = kind == "explore" or kind == "back" or kind == "deadend"
 if routine and spoken.kind == kind and os.clock() - spoken.at < 4 and fits(spoken.text) then
  return spoken.text
 end
 local list = {}
 for _, text in ipairs(LINES[kind]) do
  if fits(text) and text ~= spoken.text then table.insert(list, text) end
 end
 local text = list[math.random(#list)]
 spoken.kind, spoken.text, spoken.at = kind, text, os.clock()
 return text
end

local hpText = label(header, "HP 100", W - 130, 0, 80, 44, 14)

local function center(c)
 return Vector2.new((c.x - 0.5) * CELL, (c.y - 0.5) * CELL)
end

local function place(d, p)
 d.Position = UDim2.fromOffset(p.X, p.Y)
end

local function paintCell(x, y)
 cells[y][x].BackgroundColor3 = walls[y][x] == "wall" and theme.wall
  or walls[y][x] == "glass" and Color3.fromRGB(120, 200, 230)
  or walls[y][x] == "bush" and Color3.fromRGB(60, 130, 70)
  or theme.floor
end

local function reset()
 generation += 1
 hp = 100
 hpText.Text = "HP 100"
 for _, e in ipairs(entities) do
  e.pos = center(e.home)
  place(e.frame, e.pos)
 end
 hideCone()
 for y = 1, ROWS do
  for x = 1, COLS do
   paintCell(x, y)
  end
 end
 place(startDot, center(start))
 place(goalDot, center(goal))
 place(ball, center(start))
end

local function isOpen(x, y)
 return x >= 1 and y >= 1 and x <= COLS and y <= ROWS and (not walls[y][x] or walls[y][x] == "bush")
end

local function wallCount(x, y)
 local n = 0
 for i = 1, 4 do
  local wx, wy = x + DIRS[i][1], y + DIRS[i][2]
  local t = walls[wy] and walls[wy][wx]
  if t and t ~= "bush" then n += 1 end
 end
 return n
end

local function index(c)
 return (c.y - 1) * COLS + c.x
end

local function neighbors(c, useDiagonals)
 local list = {}
 for i = 1, useDiagonals and 8 or 4 do
  local dx, dy = DIRS[i][1], DIRS[i][2]
  if isOpen(c.x + dx, c.y + dy) and isOpen(c.x + dx, c.y) and isOpen(c.x, c.y + dy) then
   table.insert(list, { x = c.x + dx, y = c.y + dy, cost = i > 4 and SQRT2 or 1 })
  end
 end
 return list
end

local function knownRoutes(from, visited, useDiagonals, extra)
 local dist, parent, queue = { [index(from)] = 0 }, {}, { from }
 local head = 1
 while queue[head] do
  local c = queue[head]
  head += 1
  for _, n in ipairs(neighbors(c, useDiagonals)) do
   local k, d = index(n), dist[index(c)] + n.cost + (extra and extra(n) or 0)
   if not dist[k] or d < dist[k] - 1e-6 then
    dist[k], parent[k] = d, c
    if visited[k] then table.insert(queue, n) end
   end
  end
 end
 return dist, parent
end

local function routeTo(target, from, parent)
 local route = {}
 local c = target
 while index(c) ~= index(from) do
  table.insert(route, 1, c)
  c = parent[index(c)]
 end
 return route
end

local function solvable()
 local seen, queue = { [index(start)] = true }, { start }
 local head = 1
 while queue[head] do
  for _, n in ipairs(neighbors(queue[head], false)) do
   if not seen[index(n)] then
    seen[index(n)] = true
    table.insert(queue, n)
   end
  end
  head += 1
 end
 return seen[index(goal)] == true
end

local function clearLine(a, b)
 local p, d = center(a), center(b) - center(a)
 local q = p + d
 local t0, t1
 local function clip(origin, delta, lo, hi)
  if delta == 0 then return origin > lo and origin < hi end
  local u, v = (lo - origin) / delta, (hi - origin) / delta
  t0 = math.max(t0, math.min(u, v))
  t1 = math.min(t1, math.max(u, v))
  return t0 < t1
 end
 -- only test cells near the line, not the whole map
 local x0 = math.max(1, math.floor((math.min(p.X, q.X) - RADIUS) / CELL) + 1)
 local x1 = math.min(COLS, math.floor((math.max(p.X, q.X) + RADIUS) / CELL) + 1)
 local y0 = math.max(1, math.floor((math.min(p.Y, q.Y) - RADIUS) / CELL) + 1)
 local y1 = math.min(ROWS, math.floor((math.max(p.Y, q.Y) + RADIUS) / CELL) + 1)
 for y = y0, y1 do
  for x = x0, x1 do
   if isOpen(x, y) then continue end
   t0, t1 = 0, 1
   if clip(p.X, d.X, (x - 1) * CELL - RADIUS, x * CELL + RADIUS)
    and clip(p.Y, d.Y, (y - 1) * CELL - RADIUS, y * CELL + RADIUS) then
    return false
   end
  end
 end
 return true
end

-- steps from one grid line to the next instead of sampling every 2 pixels
local function sightLength(from, dir, limit)
 local px, py, dx, dy = from.X, from.Y, dir.X, dir.Y
 local x, y = math.floor(px / CELL) + 1, math.floor(py / CELL) + 1
 local sx, sy = dx > 0 and 1 or -1, dy > 0 and 1 or -1
 local nextX, nextY, gapX, gapY = math.huge, math.huge, math.huge, math.huge
 if dx ~= 0 then
  nextX = ((dx > 0 and x or x - 1) * CELL - px) / dx
  gapX = CELL / math.abs(dx)
 end
 if dy ~= 0 then
  nextY = ((dy > 0 and y or y - 1) * CELL - py) / dy
  gapY = CELL / math.abs(dy)
 end
 while true do
  local d
  if nextX < nextY then
   d, x, nextX = nextX, x + sx, nextX + gapX
  else
   d, y, nextY = nextY, y + sy, nextY + gapY
  end
  if d >= limit then return limit end
  if x < 1 or y < 1 or x > COLS or y > ROWS then return d end
  local t = walls[y][x]
  if t == "wall" or t == "bush" then return d end
 end
end

local function drawCone(from, facing)
 local base = math.atan2(facing.Y, facing.X)
 for i, r in ipairs(rays) do
  local a = base - CONE_HALF + (i - 1) / (RAYS - 1) * CONE_HALF * 2
  local dir = Vector2.new(math.cos(a), math.sin(a))
  local length = sightLength(from, dir, CONE_RANGE)
  place(r, from + dir * (length / 2))
  r.Size = UDim2.fromOffset(length, 2)
  r.Rotation = math.deg(a)
  r.Visible = true
 end
end

local learned = { map = nil, wins = 0, trail = {}, practice = 0 }

local function forgetLessons()
 learned.map, learned.wins, learned.trail, learned.practice = nil, 0, {}, 0
 learned.harmful = false
 learned.scars = {}
end

local function recallMap()
 local parts = { goal.x, goal.y }
 for y = 1, ROWS do
  for x = 1, COLS do table.insert(parts, tostring(walls[y][x])) end
 end
 local key = table.concat(parts, ",")
 if key ~= learned.map then
  learned.map, learned.wins, learned.trail = key, 0, {}
  learned.scars = {}
 end
end

local function run()
 reset()
 local gen = generation
 local name = MODES[mode]
 recallMap()
 local slip = math.max(0.06, 0.35 * 0.8 ^ (learned.wins * 2 + learned.practice))
 -- personality, rolled once per run
 local curiosity = 1 + math.random()
 local stubbornness = 0.5 + math.random()
 local habit = math.random() < 0.5 and 1 or -1

 task.spawn(function()
  local current, pos = start, center(start)
  local heading = Vector2.new(1, 0)
  local course = heading
  local clock, moment, stamp = 0, 0, {}
  local visited, frontier, checked = {}, {}, 1
  local seen = {}
  local ever = { [index(start)] = true }

  local threats, done = {}, false

  local function cellOf(p)
   return { x = math.floor(p.X / CELL) + 1, y = math.floor(p.Y / CELL) + 1 }
  end

  local function inSight(from, to)
   local offset = to - from
   local d = offset.Magnitude
   return d < 1 or sightLength(from, offset.Unit, d) >= d - 2
  end

  local function spot()
   for _, e in ipairs(entities) do
    local offset = e.pos - pos
    local d = offset.Magnitude
    local inCone = d <= CONE_RANGE and d > 0 and heading:Dot(offset.Unit) >= math.cos(CONE_HALF)
    if (d < 1.5 * CELL or inCone) and inSight(pos, e.pos) then
     local last, way = threats[e], nil
     if last and os.clock() - last.time < 0.5 then
      way = last.way
      if (e.pos - last.at).Magnitude > 0.1 then way = (e.pos - last.at).Unit end
     end
     threats[e] = { at = e.pos, time = os.clock(), way = way }
    end
   end
  end

  local function threatened()
   for _, t in pairs(threats) do
    if os.clock() - t.time < 3 and (learned.harmful or (t.at - pos).Magnitude <= 4 * CELL) then
     return true
    end
   end
   return false
  end

  local function danger(c)
   local nearest = math.huge
   for _, t in pairs(threats) do
    if os.clock() - t.time < 8 then
     nearest = math.min(nearest, (center(c) - t.at).Magnitude / CELL)
     if t.way and os.clock() - t.time < 3 then
      nearest = math.min(nearest, (center(c) - (t.at + t.way * CELL * 2)).Magnitude / CELL)
     end
    end
   end
   return nearest
  end

  -- extra route cost near where an entity was lately, so paths go around it
  local function risk(c)
   local cost = 0
   for _, t in pairs(threats) do
    if os.clock() - t.time < 20 then
     local d = (center(c) - t.at).Magnitude / CELL
     cost += math.max(0, 5 - d) * 8
    end
   end
   return cost
  end

  -- one search from the ball's cell, shared by every entity
  local chaseKey, chaseParent
  local function chase(to)
   local key = index(to)
   if key ~= chaseKey then
    local all = table.create(COLS * ROWS, true)
    local _, parent = knownRoutes(to, all, true)
    chaseKey, chaseParent = key, parent
   end
   return chaseParent
  end

  local function runEntities()
   while gen == generation and not done do
    local dt = RunService.Heartbeat:Wait()
    if gen ~= generation or done then return end
    for _, e in ipairs(entities) do
     local sees = inSight(e.pos, pos)
     local function asCell(p)
      return { x = p.X / CELL + 0.5, y = p.Y / CELL + 0.5 }
     end
     if sees and clearLine(asCell(e.pos), asCell(pos)) then
      e.step, e.way = pos, nil
     elseif not e.step then
      local from, to = cellOf(e.pos), cellOf(pos)
      if (e.pos - center(from)).Magnitude > 0.5 then
       e.step = center(from)
      elseif sees then
       local nextCell = index(from) ~= index(to) and chase(to)[index(from)]
       if nextCell then
        e.way = Vector2.new(nextCell.x - from.x, nextCell.y - from.y)
        e.step = center(nextCell)
       end
      else
       local options, ahead, back = {}, nil, nil
       for _, n in ipairs(neighbors(from, false)) do
        local way = Vector2.new(n.x - from.x, n.y - from.y)
        if e.way and way == -e.way then
         back = n
        else
         table.insert(options, n)
         if way == e.way then ahead = n end
        end
       end
       local pick = ahead
       if not pick or math.random() < 0.25 then
        pick = options[math.random(math.max(#options, 1))] or back
       end
       if pick then
        e.way = Vector2.new(pick.x - from.x, pick.y - from.y)
        e.step = center(pick)
       end
      end
     end
     if e.step then
      local c = cellOf(e.step)
      if not isOpen(c.x, c.y) then e.step = nil end
     end
     if e.step then
      local offset = e.step - e.pos
      local move = SPEED * 0.5 * dt
      if offset.Magnitude <= move then
       e.pos, e.step = e.step, nil
      else
       e.pos += offset.Unit * move
      end
      place(e.frame, e.pos)
     end
     if (e.pos - pos).Magnitude < 16 and os.clock() >= (e.nextHit or 0) then
      e.nextHit = os.clock() + 0.5
      hp = math.max(0, hp - 10)
      hpText.Text = "HP " .. hp
      learned.harmful = true
      table.insert(learned.scars, pos)
      threats[e] = { at = e.pos, time = os.clock() }
      if hp == 0 then
       generation += 1
       hideCone()
       say(line("caught"), theme.red)
       return
      end
     end
    end
   end
  end

  for _, e in ipairs(entities) do e.step, e.way, e.nextHit = nil, nil, nil end
  task.spawn(runEntities)

  -- what each tile looked like when last seen, to notice when the maze changes
  local remembered, changes = {}, {}
  local exitAt
  local confusion, nextReact = 0, 0

  local function sense()
   spot()
   drawCone(pos, heading)
   for y = 1, ROWS do
    for x = 1, COLS do
     local k = (y - 1) * COLS + x
     local now = walls[y][x] or false
     -- already seen this step, and nothing different about it
     if seen[k] and stamp[k] == moment and remembered[k] == now then continue end
     local slack = walls[y][x] and CELL * 0.75 or 0
     local c = { x = x, y = y }
     local offset = center(c) - pos
     local d = offset.Magnitude
     if d > 0 and d <= CONE_RANGE
      and heading:Dot(offset.Unit) >= math.cos(CONE_HALF)
      and sightLength(pos, offset.Unit, d) >= d - slack then
      seen[index(c)] = true
      stamp[index(c)] = moment
      if remembered[k] ~= nil and remembered[k] ~= now then table.insert(changes, c) end
      remembered[k] = now
     end
    end
   end
   -- it saw the exit somewhere, and now that spot is empty
   local exit = index(goal)
   if exitAt and exitAt ~= exit and stamp[exitAt] == moment then
    table.insert(changes, { x = (exitAt - 1) % COLS + 1, y = (exitAt - 1) // COLS + 1 })
    exitAt = nil
   end
   if stamp[exit] == moment then exitAt = exit end
  end

  local interest
  local glanced = {}
  local glanceDir, glanceUntil, nextGlance, nextPause = nil, 0, 0, 0

  local function glanceAt(forward)
   if clock < glanceUntil then return glanceDir end
   local side = Vector2.new(-forward.Y, forward.X)
   for _, sign in ipairs({ 1, -1 }) do
    if clock < nextGlance then break end
    local near, far = pos + side * (sign * CELL), pos + side * (sign * CELL * 2)
    local nx, ny = math.floor(near.X / CELL) + 1, math.floor(near.Y / CELL) + 1
    local fx, fy = math.floor(far.X / CELL) + 1, math.floor(far.Y / CELL) + 1
    if isOpen(nx, ny) and fx >= 1 and fy >= 1 and fx <= COLS and fy <= ROWS then
     local k = index({ x = fx, y = fy })
     if not seen[k] and not visited[k] and not glanced[k] then
      glanced[k] = true
      if math.random() < 0.6 then
       glanceDir, glanceUntil, nextGlance = side * sign, clock + 0.3, clock + 2
       return glanceDir
      end
     end
    end
   end
   if interest then
    local offset = interest - pos
    local d = offset.Magnitude
    if d > CELL and sightLength(pos, offset.Unit, d) >= d - CELL * 0.75 then
     return offset.Unit
    end
   end
   return forward
  end

  local function walk(cell)
   local target = center(cell)
   local cut = false
   while pos ~= target do
    local dt = RunService.Heartbeat:Wait()
    if gen ~= generation then return false end
    if not cut and not clearLine(cellOf(pos), cell) then
     cut, cell = true, cellOf(pos)
     target = center(cell)
     if pos == target then break end
    end
    local offset = target - pos
    local want = offset.Unit
    course = want
    clock += dt
    local gaze = glanceAt(want)
    local angle = math.atan2(heading.X * gaze.Y - heading.Y * gaze.X, heading:Dot(gaze))
    local turn = math.clamp(angle, -TURN_SPEED * dt, TURN_SPEED * dt)
    local a = math.atan2(heading.Y, heading.X) + turn
    heading = Vector2.new(math.cos(a), math.sin(a))
    local step = SPEED * dt
    pos = offset.Magnitude <= step and target or pos + want * step
    place(ball, pos)
    sense()
   end
   current = cell
   return true, cut
  end

  local function travel(route, outdated)
   local i = 1
   while i <= #route do
    local j = math.min(#route, i + 2)
    while j > i and not clearLine(current, route[j]) do j -= 1 end
    local alive, cut = walk(route[j])
    if not alive then return false end
    if cut then break end
    i = j + 1
    if (#changes > 0 and os.clock() >= nextReact) or (outdated and outdated()) then break end
   end
   return true
  end

  local function near(c)
   return (center(c) - center(current)).Magnitude < 1.5 * CELL
  end

  -- every unseen tile beside a known one is worth a look, wall or not
  local function expand(c)
   for i = 1, 8 do
    local x, y = c.x + DIRS[i][1], c.y + DIRS[i][2]
    if x >= 1 and y >= 1 and x <= COLS and y <= ROWS then
     local k = index({ x = x, y = y })
     if not visited[k] and not seen[k] and not frontier[k] then
      frontier[k] = { x = x, y = y, via = c }
     end
    end
   end
  end

  -- distance to a guess is the distance to the tile it is checked from
  local function reach(dist)
   for k, n in pairs(frontier) do
    local d = dist[index(n.via)]
    dist[k] = d and d + 1
   end
   return dist
  end

  local function look()
   local queue, queued = { current }, { [index(current)] = true }
   local head = 1
   while queue[head] do
    local c = queue[head]
    head += 1
    local k = index(c)
    if not visited[k] then
     visited[k] = true
     stamp[k] = stamp[k] or moment
     if not ever[index(c)] then checked += 1 end
     ever[k] = true
    end
    frontier[k] = nil
    if (center(c) - center(current)).Magnitude < 1.5 * CELL then stamp[k] = moment end
    for _, n in ipairs(neighbors(c, true)) do
     local nk = index(n)
     if not queued[nk] and (visited[nk] or seen[nk] or near(n)) then
      queued[nk] = true
      table.insert(queue, n)
     end
    end
    expand(c)
   end
   for k, n in pairs(frontier) do
    if near(n) then seen[k], stamp[k] = true, moment end
    if visited[k] or seen[k] then frontier[k] = nil end
   end
  end

  local function forget()
   moment += 1
   local blocked = 0
   for y = current.y - 2, current.y + 2 do
    for x = current.x - 2, current.x + 2 do
     if not isOpen(x, y) then blocked += 1 end
    end
   end
   if blocked < 9 then return end

   local span = 15 + moment * 0.5 + learned.practice * 3
   for _, memory in ipairs({ visited, seen }) do
    for k in pairs(memory) do
     local x, y = (k - 1) % COLS + 1, (k - 1) // COLS + 1
     local exits = 0
     for i = 1, 4 do
      if isOpen(x + DIRS[i][1], y + DIRS[i][2]) then exits += 1 end
     end
     local landmark = isOpen(x, y) and (exits == 1 or exits == 3)
     if moment - (stamp[k] or 0) > span * (landmark and 2.5 or 1) then memory[k] = nil end
    end
   end
   local dist = knownRoutes(current, visited, true)
   table.clear(frontier)
   for k in pairs(visited) do
    if not dist[k] then visited[k] = nil end
   end
   for k in pairs(visited) do
    local c = { x = (k - 1) % COLS + 1, y = (k - 1) // COLS + 1 }
    expand(c)
   end
  end

  local function gain(c)
   local queue, queued = { c }, { [index(c)] = true }
   local head = 1
   while queue[head] and #queue < 60 do
    local from = queue[head]
    head += 1
    for i = 1, 4 do
     local x, y = from.x + DIRS[i][1], from.y + DIRS[i][2]
     if x >= 1 and y >= 1 and x <= COLS and y <= ROWS then
      local k = index({ x = x, y = y })
      if not queued[k] and not seen[k] and not visited[k] then
       queued[k] = true
       table.insert(queue, { x = x, y = y })
      end
     end
    end
   end
   return #queue
  end

  local function knownWalls(c)
   local n = 0
   for i = 1, 4 do
    local x, y = c.x + DIRS[i][1], c.y + DIRS[i][2]
    local t = walls[y] and walls[y][x]
    if t and t ~= "bush" and seen[index({ x = x, y = y })] then n += 1 end
   end
   return n
  end

  local function consider(message)
   say(line(message or "think"), theme.yellow)
   local glances = math.random(1, 2)
   for _ = 1, glances do
    local from = math.atan2(heading.Y, heading.X)
    local swing = (math.random() * 2 - 1) * math.pi
    local duration, elapsed = THINK_TIME / glances, 0
    while elapsed < duration do
     elapsed += RunService.Heartbeat:Wait()
     if gen ~= generation then return false end
     local t = math.min(elapsed / duration, 1)
     local a = from + swing * t * t * (3 - 2 * t)
     heading = Vector2.new(math.cos(a), math.sin(a))
     sense()
     if threatened() then break end
    end
   end
   say(line("explore"))
   return true
  end
  local thoughtAt

  local began, frustrated, nextRecheck = os.clock(), false, 0
  local junctions = {}
  local plan -- the area it is currently working on
  local doubted = false
  local BRANCH = 4

  local function within(dist, limit)
   local set = {}
   for fk in pairs(frontier) do
    if dist[fk] and dist[fk] <= limit then set[fk] = true end
   end
   return next(set) and set
  end

  local function commit(dist)
   if seen[index(goal)] then return nil, false end
   local here = within(dist, BRANCH)
   if here then
    local first, last = nil, junctions[#junctions]
    for fk in pairs(here) do
     local way = (center(frontier[fk]) - center(current)).Unit
     if not first then
      first = way
     elseif first:Dot(way) < 0.3 then
      if not last or (center(last) - center(current)).Magnitude > 3 * CELL then
       table.insert(junctions, current)
      end
      break
     end
    end
    return here, false
   end
   while #junctions > 0 do
    local junction = junctions[#junctions]
    if visited[index(junction)] then
     local around = within(reach(knownRoutes(junction, visited, true)), BRANCH)
     if around then return around, true end
    end
    table.remove(junctions)
   end
   return nil, false
  end

  local function hidden(c)
   for _, t in pairs(threats) do
    if os.clock() - t.time < 8 and inSight(t.at, center(c)) then return false end
   end
   return true
  end

  local function flee()
   say(line(learned.harmful and "hurt" or "wary"), theme.red)
   local safe = {}
   for k in pairs(visited) do
    local c = { x = (k - 1) % COLS + 1, y = (k - 1) // COLS + 1 }
    if danger(c) > 2.5 then safe[k] = true end
   end
   safe[index(current)] = true
   local dist, parent = knownRoutes(current, safe, true)
   local best, bestValue = nil, -math.huge
   for k, d in pairs(dist) do
    local c = { x = (k - 1) % COLS + 1, y = (k - 1) // COLS + 1 }
    local value = math.min(danger(c), 15) - d * 0.4
    if d <= 8 and hidden(c) then value += 8 end
    if value > bestValue then best, bestValue = c, value end
   end
   if best and index(best) ~= index(current) then
    interest = nil
    return walk(routeTo(best, current, parent)[1])
   end
   local dt = RunService.Heartbeat:Wait()
   if gen ~= generation then return false end
   -- stay put and watch where the threat was last seen
   local watch, newest = nil, 0
   for _, t in pairs(threats) do
    if t.time > newest then watch, newest = t.at, t.time end
   end
   if watch and watch ~= pos then
    local gaze = (watch - pos).Unit
    local angle = math.atan2(heading.X * gaze.Y - heading.Y * gaze.X, heading:Dot(gaze))
    local a = math.atan2(heading.Y, heading.X) + math.clamp(angle, -TURN_SPEED * dt, TURN_SPEED * dt)
    heading = Vector2.new(math.cos(a), math.sin(a))
   end
   if gen ~= generation then return false end
   sense()
   return true
  end

  local function finish(message)
   done = true
   ever[index(goal)] = true
   local dist, parent = knownRoutes(start, ever, true)
   if dist[index(goal)] then
    local route = routeTo(goal, start, parent)
    for i, c in ipairs(route) do
     local k = index(c)
     learned.trail[k] = math.max(learned.trail[k] or 0, i / #route)
    end
   end
   learned.wins += 1
   learned.practice += 1
   say(("%s (%d explored, win %d on this map)"):format(message, checked, learned.wins), theme.green)
  end

  say(line("explore"))

  while true do
   sense()
   look()
   forget()

   if threatened() then
    if not flee() then return end
    continue
   end

   if #changes > 0 and os.clock() >= nextReact then
    confusion = math.min(confusion + #changes, 8)
    local lost = confusion >= 6
    if not consider(lost and "lost" or "changed") then return end
    -- doubt what it knew around each change, or everything if badly lost
    for _, memory in ipairs({ visited, seen }) do
     for k in pairs(memory) do
      local at = center({ x = (k - 1) % COLS + 1, y = (k - 1) // COLS + 1 })
      for _, c in ipairs(changes) do
       if lost or (at - center(c)).Magnitude <= 3 * CELL then
        memory[k] = nil
        break
       end
      end
     end
    end
    table.clear(frontier)
    table.clear(junctions)
    table.clear(changes)
    plan, doubted = nil, false
    if lost then
     learned.trail = {}
     confusion = 3
    end
    nextReact = os.clock() + 4
    continue
   end

   if seen[index(goal)] and clearLine(current, goal) then
    say(line("exit"), theme.green)
    for i = 0, 40 do
     local p = center(current):Lerp(center(goal), i / 40)
     ever[index({ x = math.floor(p.X / CELL) + 1, y = math.floor(p.Y / CELL) + 1 })] = true
    end
    interest = center(goal)
    if not walk(goal) then return end
    if index(current) == index(goal) then return finish(line("won")) end
    continue
   end

   if visited[index(goal)] then
    local _, parent = knownRoutes(current, visited, true, risk)
    if index(current) == index(goal) then return finish(line("won")) end
    if parent[index(goal)] then
     interest = center(goal)
     if not travel(routeTo(goal, current, parent), threatened) then return end
     if index(current) == index(goal) then return finish(line("won")) end
     continue
    end
   end

   local dist, parent = knownRoutes(current, visited, true, risk)
   reach(dist)
   local bestCell, bestScore = nil, math.huge
   local second, secondScore = nil, math.huge
   confusion = math.max(0, confusion - 0.25)
   local recall = math.min(learned.wins, 5)
   local allowed, goingBack = commit(dist)
   for fk, c in pairs(frontier) do
    if not dist[fk] or (allowed and not allowed[fk]) then continue end
    local offset = center(c) - center(current)
    local align = course:Dot(offset.Unit)
    local cross = course.X * offset.Y - course.Y * offset.X
    local score = dist[fk] * 10 - align * 8 - gain(c) * curiosity
     - (cross * habit > 0 and 2 or 0)
     - (center(c) - center(start)).Magnitude / CELL * 0.5 -- hunch
     + math.random() * (slip + confusion * 0.08) * 25 -- fuzzy judgement
     + (name == "SAFE" and knownWalls(c) * 3 or 0)
     + (seen[index(goal)] and (center(goal) - center(c)).Magnitude / CELL * 20 or 0)
     + fk * 1e-6
     + (danger(c) < 3 and 150 or 0)
     - (learned.trail[fk] or 0) * recall * 20
     + (center(goal) - center(c)).Magnitude / CELL * recall * 3
    if plan and (center(c) - center(plan)).Magnitude <= 3 * CELL then score -= 18 * stubbornness end
    for _, scar in ipairs(learned.scars) do
     if (center(c) - scar).Magnitude <= 3 * CELL then
      score += 40
      break
     end
    end
    if score < bestScore then
     second, secondScore = bestCell, bestScore
     bestCell, bestScore = c, score
    elseif score < secondScore then
     second, secondScore = c, score
    end
   end

   if not bestCell then
    if not doubted then
     doubted = true
     table.clear(visited)
     table.clear(seen)
     table.clear(frontier)
     table.clear(junctions)
     plan = nil
     say(line("missed"), theme.yellow)
     continue
    end
    done = true
    say(("%s (%d explored)"):format(line("nopath"), checked), theme.red)
    return
   end

   local ahead = course:Dot((center(bestCell) - center(current)).Unit)
   local deadEnd = goingBack or dist[index(bestCell)] > BRANCH
   if deadEnd then say(line(goingBack and "back" or "deadend"), theme.yellow) else say(line("explore")) end
   local torn = second and secondScore - bestScore < 4
    and (center(second) - center(bestCell)).Magnitude > 3 * CELL
   if not deadEnd and (ahead < 0.3 or torn) and thoughtAt ~= index(current) and clock >= nextPause then
    thoughtAt = index(current)
    nextPause = clock + 5
    if not consider() then return end
    continue
   end

   if not frustrated and os.clock() - began >= PATIENCE then
    frustrated = true
    slip = math.min(0.5, slip + 0.2)
   end

   if frustrated and not seen[index(goal)] and clock >= nextRecheck and math.random() < 0.6 then
    local old = {}
    for k in pairs(visited) do
     if dist[k] and dist[k] >= 4 and dist[k] <= 14 then
      table.insert(old, { x = (k - 1) % COLS + 1, y = (k - 1) // COLS + 1 })
     end
    end
    if #old > 0 then
     nextRecheck = clock + 8
     local spot = old[math.random(#old)]
     interest = center(spot)
     local function spottedExit()
      look()
      return seen[index(goal)]
     end
     if not travel(routeTo(spot, current, parent), spottedExit) then return end
     continue
    end
   end

   plan = bestCell

   local k = index(bestCell)
   interest = center(bestCell)
   local wasSeen, knewExit = seen[k], seen[index(goal)]
   local function outdated()
    look()
    return threatened() or (not wasSeen and seen[k]) or (not knewExit and seen[index(goal)])
   end
   if not travel(routeTo(bestCell.via, current, parent), outdated) then return end
  end
 end)
end

local function removeEntity(c)
 for i = #entities, 1, -1 do
  local e = entities[i]
  if not c or (e.home.x == c.x and e.home.y == c.y)
   or (math.floor(e.pos.X / CELL) + 1 == c.x and math.floor(e.pos.Y / CELL) + 1 == c.y) then
   e.frame:Destroy()
   table.remove(entities, i)
  end
 end
end

local function clearWalls()
 removeEntity()
 for y = 1, ROWS do
  for x = 1, COLS do walls[y][x] = false end
 end
end

-- glass and bush are each style's mix; the DECOR slider sets how much is used
local STYLES = {
 { name = "Glass house", loops = 0.15, glass = 0.9, bush = 0.05 },
 { name = "Hedge garden", loops = 0.18, glass = 0.08, bush = 0.5 },
 { name = "Mixed", loops = 0.2, glass = 0.5, bush = 0.25 },
}
local decor = 0.35
-- path junctions; the last ones reach the far edges, where the markers sit
local XS = { 1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 30 }
local YS = { 1, 3, 5, 7, 9, 11, 14 }

local function randomize()
 removeEntity()
 local style = STYLES[math.random(#STYLES)]
 for y = 1, ROWS do
  for x = 1, COLS do walls[y][x] = "wall" end
 end

 local function carve(i, j, k, l)
  for y = math.min(YS[j], YS[l]), math.max(YS[j], YS[l]) do
   for x = math.min(XS[i], XS[k]), math.max(XS[i], XS[k]) do walls[y][x] = false end
  end
 end

 -- depth-first carving, so every junction is connected
 local done, stack = { ["1,1"] = true }, { { 1, 1 } }
 walls[1][1] = false
 while #stack > 0 do
  local i, j = table.unpack(stack[#stack])
  local options = {}
  for d = 1, 4 do
   local k, l = i + DIRS[d][1], j + DIRS[d][2]
   if XS[k] and YS[l] and not done[k .. "," .. l] then table.insert(options, { k, l }) end
  end
  if #options == 0 then
   table.remove(stack)
  else
   local nextOne = options[math.random(#options)]
   carve(i, j, nextOne[1], nextOne[2])
   done[nextOne[1] .. "," .. nextOne[2]] = true
   table.insert(stack, nextOne)
  end
 end

 -- extra openings give more than one way round an entity
 for i = 1, #XS do
  for j = 1, #YS do
   if XS[i + 1] and math.random() < style.loops then carve(i, j, i + 1, j) end
   if YS[j + 1] and math.random() < style.loops then carve(i, j, i, j + 1) end
  end
 end

 for y = 1, ROWS do
  for x = 1, COLS do
   local marker = (x == start.x and y == start.y) or (x == goal.x and y == goal.y)
   if walls[y][x] then
    if math.random() < style.glass * decor then walls[y][x] = "glass" end
   elseif not marker and math.random() < style.bush * decor then
    walls[y][x] = "bush"
   end
  end
 end
 reset()
 return decor == 0 and "Stone maze" or style.name
end

button(controls, "RUN", 10, 32, 66, run)
button(controls, "MODE: BALANCED", 82, 32, 118, function(b)
 mode = mode % #MODES + 1
 b.Text = "MODE: " .. MODES[mode]
 reset()
 say("Mode: " .. MODES[mode])
end)
button(controls, "RESET", 386, 32, 68, function()
 reset()
 say("Reset")
end)
button(controls, "CLEAR MAP", 460, 32, 84, function()
 clearWalls()
 reset()
 say("Map cleared")
end)
button(controls, "RANDOM", 550, 32, 82, function()
 topRight = not topRight
 start.x, start.y = 1, topRight and ROWS or 1
 goal.x, goal.y = COLS, topRight and 1 or ROWS
 say("New map: " .. randomize())
end)

local reopen = button(gui, "OPEN BALL", 12, 60, 120, function(b)
 b.Visible = false
 root.Visible = true
end)
reopen.Visible = false
button(header, "X", W - 42, 6, 32, function()
 reset()
 root.Visible = false
 reopen.Visible = true
end)

local active, action, last, paint, dragFrom, rootFrom

local TOOLS = {
 { "wall", "WALL", "Wall: blocks movement and sight" },
 { "glass", "GLASS", "Glass: blocks movement, can be seen through" },
 { "bush", "BUSH", "Bush: can be walked through, blocks sight" },
 { "erase", "ERASE", "Erase tiles" },
 { "start", "BALL", "Tap to place the ball" },
 { "entity", "ENTITY", "Tap to place an entity; ERASE removes it" },
 { "goal", "EXIT", "Tap to place the exit" },
}
local toolButtons = {}
local function selectTool(id)
 tool = id
 for _, t in ipairs(TOOLS) do
  local on = t[1] == id
  toolButtons[t[1]].BackgroundColor3 = on and theme.blue or theme.button
  if on then say(t[3]) end
 end
end
label(controls, "BUILD:", 10, 72, 60, 32, 12)
for i, t in ipairs(TOOLS) do
 toolButtons[t[1]] = button(controls, t[2], 60 + (i - 1) * 76, 72, 72, function()
  selectTool(t[1])
 end)
end
selectTool("wall")
button(controls, "FORGET", 598, 72, 56, function()
 reset()
 forgetLessons()
 say("Experience wiped")
end)

local slider = create("Frame", {
 Position = UDim2.fromOffset(206, 32), Size = UDim2.fromOffset(174, 32),
 BackgroundColor3 = theme.button, BorderSizePixel = 0, Active = true,
}, controls)
round(slider, 6)
local sliderText = label(slider, "", 8, 1, 158, 16, 11)
local track = create("Frame", {
 Position = UDim2.fromOffset(10, 22), Size = UDim2.fromOffset(154, 4),
 BackgroundColor3 = theme.panel, BorderSizePixel = 0,
}, slider)
local knob = dot(theme.yellow, 12, 2)
knob.Parent = track

local function setSight(squares)
 CONE_RANGE = squares * CELL
 local t = (squares - MIN_SIGHT) / (MAX_SIGHT - MIN_SIGHT)
 knob.Position = UDim2.fromScale(t, 0.5)
 sliderText.Text = squares == MAX_SIGHT and "VISION: WHOLE MAP"
  or ("VISION: %d SQUARES"):format(squares)
end
setSight(5)

local function slideTo(pos)
 local t = math.clamp((pos.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
 setSight(math.floor(MIN_SIGHT + t * (MAX_SIGHT - MIN_SIGHT) + 0.5))
end

local mixSlider = create("Frame", {
 Position = UDim2.fromOffset(10, 112), Size = UDim2.fromOffset(242, 32),
 BackgroundColor3 = theme.button, BorderSizePixel = 0, Active = true,
}, controls)
round(mixSlider, 6)
local mixText = label(mixSlider, "", 8, 1, 226, 16, 11)
local mixTrack = create("Frame", {
 Position = UDim2.fromOffset(10, 22), Size = UDim2.fromOffset(222, 4),
 BackgroundColor3 = theme.panel, BorderSizePixel = 0,
}, mixSlider)
local mixKnob = dot(theme.green, 12, 2)
mixKnob.Parent = mixTrack

local function setDecor(amount)
 decor = amount
 mixKnob.Position = UDim2.fromScale(amount, 0.5)
 mixText.Text = ("GLASS + BUSH: %d%%"):format(math.floor(amount * 100 + 0.5))
end
setDecor(decor)

local function slideDecor(pos)
 local t = math.clamp((pos.X - mixTrack.AbsolutePosition.X) / mixTrack.AbsoluteSize.X, 0, 1)
 setDecor(math.floor(t * 20 + 0.5) / 20)
end

local function cellAt(pos)
 local p, s = board.AbsolutePosition, board.AbsoluteSize
 local x = math.floor((pos.X - p.X) / s.X * COLS) + 1
 local y = math.floor((pos.Y - p.Y) / s.Y * ROWS) + 1
 if x >= 1 and y >= 1 and x <= COLS and y <= ROWS then
  return { x = x, y = y }
 end
 return nil
end

local function same(a, b)
 return a.x == b.x and a.y == b.y
end

local function apply(c)
 if action == "entity" then
  if not isOpen(c.x, c.y) or same(c, start) or same(c, goal) then return end
  removeEntity(c)
  local e = { home = { x = c.x, y = c.y }, pos = center(c), frame = dot(Color3.fromRGB(230, 40, 40), 16, 3) }
  place(e.frame, e.pos)
  table.insert(entities, e)
  return
 end
 if action == "paint" then
  if not same(c, start) and not same(c, goal) then
   -- never wall in the ball where it stands
   local onBall = math.floor(ball.Position.X.Offset / CELL) + 1 == c.x
    and math.floor(ball.Position.Y.Offset / CELL) + 1 == c.y
   if onBall and (paint == "wall" or paint == "glass") then return end
   walls[c.y][c.x] = paint
   paintCell(c.x, c.y)
   removeEntity(c)
  end
 else
  local marker, other = start, goal
  if action == "goal" then marker, other = goal, start end
  if same(c, other) then return end
  if walls[c.y][c.x] then
   if tool ~= action then return end
   walls[c.y][c.x] = false
  end
  removeEntity(c)
  marker.x, marker.y = c.x, c.y
  paintCell(c.x, c.y)
  -- moving the ball restarts; moving the exit does not
  if action == "start" then reset() else place(goalDot, center(goal)) end
 end
end

local function isPress(input)
 return input.UserInputType == Enum.UserInputType.MouseButton1
  or input.UserInputType == Enum.UserInputType.Touch
end

connect(board.InputBegan, function(input)
 if active or not isPress(input) then return end
 local c = cellAt(input.Position)
 if not c then return end
 active, last = input, c
 if tool == "start" or tool == "goal" or tool == "entity" then
  action = tool
 else
  action = same(c, start) and "start" or same(c, goal) and "goal" or "paint"
 end
 if tool == "erase" then
  paint = false
 else
  paint = tool
 end
 apply(c)
end)

connect(slider.InputBegan, function(input)
 if active or not isPress(input) then return end
 active, action = input, "slider"
 slideTo(input.Position)
end)

connect(mixSlider.InputBegan, function(input)
 if active or not isPress(input) then return end
 active, action = input, "decor"
 slideDecor(input.Position)
 say("Press RANDOM to build a map with this amount")
end)

connect(header.InputBegan, function(input)
 if active or not isPress(input) then return end
 active, action = input, "window"
 dragFrom, rootFrom = input.Position, root.Position
end)

connect(UserInputService.InputChanged, function(input)
 if not active then return end
 if active.UserInputType == Enum.UserInputType.Touch then
  if input ~= active then return end
 elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
  return
 end

 if action == "slider" then
  slideTo(input.Position)
  return
 end
 if action == "decor" then
  slideDecor(input.Position)
  return
 end
 if action == "window" then
  local d = input.Position - dragFrom
  root.Position = rootFrom + UDim2.fromOffset(d.X, d.Y)
  return
 end
 if action == "entity" then return end
 local c = cellAt(input.Position)
 if not c then
  last = nil
  return
 end
 local from = last or c
 local n = math.max(math.abs(c.x - from.x), math.abs(c.y - from.y))
 if action == "paint" then
  for i = 1, n do
   apply({
    x = math.floor(from.x + (c.x - from.x) * i / n + 0.5),
    y = math.floor(from.y + (c.y - from.y) * i / n + 0.5),
   })
  end
 elseif n > 0 then
  apply(c)
 end
 last = c
end)

connect(UserInputService.InputEnded, function(input)
 if active and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
  active = nil
 end
end)

gui.Destroying:Connect(function()
 generation += 1
 for _, c in ipairs(connections) do c:Disconnect() end
end)

randomize()
