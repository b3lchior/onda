-- main.lua — lane-based boat, perpetual forward motion
-- LÖVE + PICO-8 palette, 384x216 virtual canvas

--------------------------------------------------------------------
-- palette
--------------------------------------------------------------------
local PAL_HEX = {
  "000000","1D2B53","7E2553","008751","AB5236","5F574F","C2C3C7","FFF1E8",
  "FF004D","FFA300","FFEC27","00E436","29ADFF","83769C","FF77A8","FFCCAA",
}
local PAL = {}
for i, h in ipairs(PAL_HEX) do
  PAL[i - 1] = {
    tonumber(h:sub(1, 2), 16) / 255,
    tonumber(h:sub(3, 4), 16) / 255,
    tonumber(h:sub(5, 6), 16) / 255,
  }
end

local function col(i, a)
  local c = PAL[i]
  love.graphics.setColor(c[1], c[2], c[3], a or 1)
end

--------------------------------------------------------------------
-- layout
--------------------------------------------------------------------
local VW, VH   = 384, 216
local LANES    = 10
local LANE_W   = 32              -- also the boat size
local FIELD_X  = (VW - LANES * LANE_W) / 2   -- 32px margin each side
local FIELD_W  = LANES * LANE_W

local canvas, scale, offx, offy

--------------------------------------------------------------------
-- tuning
--------------------------------------------------------------------
local SCROLL      = 70    -- px/s the world slides past you
local SHIFT_SPEED = 11    -- lane-change easing; higher = snappier
local REPEAT_TIME = 0.10  -- hold left/right to keep changing lanes
local TILT_AMOUNT = 0.004 -- radians per px/s of lateral speed

--------------------------------------------------------------------
-- state
--------------------------------------------------------------------
local boat = { lane = 5, x = 0, y = VH - 56, tilt = 0 }
local scrollY   = 0
local repeatT   = 0
local wake      = {}
local t         = 0

local function laneX(l) return FIELD_X + l * LANE_W + LANE_W / 2 end

--------------------------------------------------------------------
function love.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.graphics.setLineStyle("rough")
  canvas = love.graphics.newCanvas(VW, VH)
  boat.x = laneX(boat.lane)
  love.resize(love.graphics.getDimensions())
end

function love.resize(w, h)
  scale = math.max(1, math.floor(math.min(w / VW, h / VH)))
  offx  = math.floor((w - VW * scale) / 2)
  offy  = math.floor((h - VH * scale) / 2)
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
end

local function shift(dir)
  local n = boat.lane + dir
  if n >= 0 and n < LANES then boat.lane = n end
end

--------------------------------------------------------------------
function love.update(dt)
  t = t + dt
  scrollY = scrollY + SCROLL * dt

  -- lane input: instant on press, then repeats while held
  local dir = 0
  if love.keyboard.isDown("left",  "a") then dir = dir - 1 end
  if love.keyboard.isDown("right", "d") then dir = dir + 1 end
  if dir ~= 0 then
    if repeatT <= 0 then
      shift(dir)
      repeatT = REPEAT_TIME
    end
    repeatT = repeatT - dt
  else
    repeatT = 0
  end

  -- ease toward the target lane
  local prevx = boat.x
  local tx = laneX(boat.lane)
  boat.x = boat.x + (tx - boat.x) * math.min(1, dt * SHIFT_SPEED)

  -- bank into the turn
  local lateral = (boat.x - prevx) / math.max(dt, 1e-6)
  local target  = lateral * TILT_AMOUNT
  boat.tilt = boat.tilt + (target - boat.tilt) * math.min(1, dt * 8)

  -- wake, spawned at the stern and carried backwards by the world
  wake[#wake + 1] = {
    x = boat.x + (love.math.random() - 0.5) * 10,
    y = boat.y + 14,
    life = 1.1,
  }
  for i = #wake, 1, -1 do
    local p = wake[i]
    p.y = p.y + SCROLL * dt
    p.life = p.life - dt
    if p.life <= 0 or p.y > VH then table.remove(wake, i) end
  end
end

--------------------------------------------------------------------
local function drawWater()
  -- out of bounds
  col(1)
  love.graphics.rectangle("fill", 0, 0, VW, VH)
  -- the channel, a touch lighter than the edges
  col(0)
  love.graphics.rectangle("fill", 0, 0, FIELD_X, VH)
  love.graphics.rectangle("fill", FIELD_X + FIELD_W, 0, FIELD_X, VH)

  -- scrolling swell inside the channel
  for sy = -8, VH + 8, 8 do
    local wy = sy + (scrollY % 8) - (scrollY - scrollY % 8) * 0
    local worldY = sy - (scrollY % 8) + scrollY
    for sx = FIELD_X, FIELD_X + FIELD_W - 8, 8 do
      local n = math.sin(sx * 0.06 + worldY * 0.11 + t * 1.2)
              + math.sin(sx * 0.13 - worldY * 0.05)
      local py = math.floor(sy + (scrollY % 8))
      if n > 1.2 then
        col(12)
        love.graphics.rectangle("fill", sx, py, 3, 1)
      elseif n > 0.55 then
        col(13)
        love.graphics.rectangle("fill", sx, py, 2, 1)
      end
    end
  end

  -- foam along both banks, scrolling with the world
  col(6)
  for sy = -8, VH + 8, 8 do
    local py = math.floor(sy + (scrollY % 8))
    love.graphics.rectangle("fill", FIELD_X - 1, py, 1, 4)
    love.graphics.rectangle("fill", FIELD_X + FIELD_W, py, 1, 4)
  end
end

local function drawWake()
  for _, p in ipairs(wake) do
    col(p.life > 0.6 and 7 or 6, math.min(1, p.life))
    love.graphics.rectangle("fill", math.floor(p.x), math.floor(p.y), 1, 1)
  end
end

local function drawBoat()
  love.graphics.push()
  love.graphics.translate(math.floor(boat.x), math.floor(boat.y))
  love.graphics.rotate(boat.tilt)
  col(4)  -- hull, bow pointing up
  love.graphics.polygon("fill", 0, -16, -8, 2, -6, 14, 6, 14, 8, 2)
  col(15) -- deck
  love.graphics.polygon("fill", 0, -10, -4, 2, -4, 9, 4, 9, 4, 2)
  col(7)  -- mast
  love.graphics.rectangle("fill", -1, -4, 2, 8)
  love.graphics.pop()
end

--------------------------------------------------------------------
function love.draw()
  love.graphics.setCanvas(canvas)
  love.graphics.clear()

  drawWater()
  drawWake()
  drawBoat()

  col(6)
  love.graphics.print(("lane %d/%d"):format(boat.lane + 1, LANES), 4, 4)

  love.graphics.setCanvas()
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(canvas, offx, offy, 0, scale, scale)
end