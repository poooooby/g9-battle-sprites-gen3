-- Reads the packed sprite atlases (assets/atlas/, indexed by data/atlas_index.lua,
-- both written by tools/build_atlas.py) and hands out what the engine draws.
--
--   * battle pics: the engine's Pokemon.frontPic / backPic return one Image
--     per call, so the current animation frame is rendered into a 64x64
--     canvas (the vanilla pic box) and cached. The cache is bounded, least
--     recently used first, so a long session cannot grow it without limit.
--   * party icons: the engine's own icon entry shape (an image plus one quad
--     per frame), so no canvas is needed.
--
-- Nothing here reads a file that is not in the atlas set, and nothing touches
-- the network.

local Atlas = {}

-- LOVE's pop() puts the scissor back BEFORE the canvas, so the caller's scissor is converted at
-- the DPI scale of the canvas still bound (ours: 4 for a pic) and the rest of the caller's draw
-- is clipped to the wrong rectangle. A pic rendered in the middle of Crystal's battle panel cut
-- the panel down to its right edge (with a battle scenery behind it, only the scenery showed: a
-- flash). So a render that switches canvas reads the caller's scissor before its push and sets
-- it again after its pop, with the caller's canvas bound. Pass what getScissor returned.
function Atlas.rescissor(x, y, w, h)
  local G = love.graphics
  if x and G.setScissor then G.setScissor(x, y, w, h) end
end

local PIC_BOX = 64         -- the engine's battle / summary pic box, in its own units
local PIC_SCALE = 4         -- detail: canvases are PIC_BOX * PIC_SCALE pixels, dpiscale = PIC_SCALE
local PIC_SCALE_BIG = 2     -- ... for a canvas bigger than the box (a whole frame): bounds its memory
local PIC_FPS = 8           -- animation rate of the sheets, frames per second
local DEX_FRAME_TIME = 0.5  -- seconds each of the cart front pic's two frames shows on an RSE entry
local CANVAS_CAP = 128      -- most rendered pic frames kept at once

-- Back (player-side) pics are a close-up: the creature at full size, not shrunk to
-- fit, with whatever overflows the box cut off at the bottom (the battle GUI
-- covers it).
--
-- WIDE: the engine draws a battle pic with its centre (32, 32) at the battler's spot
-- and nothing limits how far the image extends to the right or down, but it cannot
-- extend left of x = 0 or above y = 0, so a wide or tall creature (wings, a head that
-- swings up) would be cropped at the box edges. So the pic is rendered into a canvas
-- big enough for the creature's whole animation, and the engine's draw call is told
-- where that canvas's centre is (see installDrawWrap): nothing is cut off by the
-- canvas, and what falls below the box is covered by the battle GUI as it is for the
-- built-in pics. Without the wrap (it could not be installed) a giant is reduced just
-- enough to keep BACK_MIN_W of its width in view and cropped to the box instead.
local BACK_WIDE = true
local BACK_WIDE_MAX = 96     -- most px the canvas grows past the box in any direction
local BACK_MIN_W = 0.7       -- (no WIDE) at least this share of the creature's width stays visible
local BACK_MIN_H = 0.5       -- ... and this share of its height
local BACK_FEET = 67         -- the player's feet line, a box row (screen y 119), for a cell with no `bfl`

-- Realism scaling (gen3-hd-sprites only): a Pokemon's size from its real height, pulled toward
-- the neutral height like a rubber band. L = ln(h / center); above the neutral height
-- s = 1 + grow * (L / ln(tallest / center))^curve, below it s = 1 - shrink * (|L| /
-- ln(center / shortest))^curve, so only the true extremes reach the limits. Heights in metres;
-- `htDm` is the index's `ht` (decimetres). Returns 1 when off, or with no height. Pure.
Atlas.REALISM = { on = true, center = 1.65, grow = 0.25, shrink = 0.15, curve = 1.5,
                  shortest = 0.1, tallest = 20, front = 0.9, match_backs = true }
function Atlas.realism(htDm, cfg)
  cfg = cfg or Atlas.REALISM
  local h = tonumber(htDm)
  if cfg.on == false or not h or h <= 0 then return 1 end
  h = h / 10
  local function n(key) return tonumber(cfg[key]) or Atlas.REALISM[key] end
  local center, p = n("center"), n("curve")
  local L = math.log(h / center)
  if L > 0 then
    local span = math.log(n("tallest") / center)
    if span <= 0 then return 1 end
    return 1 + n("grow") * math.min(1, L / span) ^ p
  elseif L < 0 then
    local span = math.log(center / n("shortest"))
    if span <= 0 then return 1 end
    return 1 - n("shrink") * math.min(1, -L / span) ^ p
  end
  return 1
end

-- Gen 1 / 2 with gen3-hd-sprites: the species' battle size (hand-set, realism, perspective, as
-- on Gen 3) in the Game Boy's pixels. The atlas is in the GBA's; the Game Boy's screen is 144 px
-- tall to the GBA's 160, so this keeps each Pokemon the same share of the screen as on Gen 3.
Atlas.GB_UNIT = 144 / 160

-- px the player's back pic is lowered on top of its cell's feet line: 4 on Ruby / Sapphire,
-- which draw the player's pic 4 px higher than FireRed / LeafGreen / Emerald (set by main.lua)
Atlas.backShift = 0

-- px each slot's battle pic is lowered by on this game: tools/build_atlas.py places the feet
-- against FireRed / LeafGreen's per-species offsets (pret gMonFront/BackPicCoords and
-- gEnemyMonElevation), but Ruby / Sapphire / Emerald carry their own, Emerald's Pidgey hovering
-- 16 px for its flying-pose art. Empty on FireRed / LeafGreen (set by main.lua)
Atlas.coordShift = { front = {}, back = {} }
-- the game's own front offsets (its PicCoords' `front`: species -> px): where its faint sinks a foe
Atlas.frontY = {}

--- The per-slot shifts that cancel the difference between this game's pic offsets and
--- FireRed's: `frlg` and `active` are { front, back, elev } tables keyed by slot (the engine's
--- PicCoords). A slot missing from a table counts as 0. Pure.
function Atlas.gameCoordShift(frlg, active)
  local out = { front = {}, back = {} }
  if type(frlg) ~= "table" or type(active) ~= "table" or frlg == active then return out end
  local function get(t, k, sp) return tonumber(type(t[k]) == "table" and t[k][sp]) or 0 end
  local slots = {}
  for _, t in ipairs({ frlg, active }) do
    for _, k in ipairs({ "front", "back", "elev" }) do
      for sp in pairs(type(t[k]) == "table" and t[k] or {}) do slots[sp] = true end
    end
  end
  for sp in pairs(slots) do
    -- the engine centres a front on base + offset - elevation, a back on base + offset
    local df = (get(frlg, "front", sp) - get(frlg, "elev", sp)) - (get(active, "front", sp) - get(active, "elev", sp))
    local db = get(frlg, "back", sp) - get(active, "back", sp)
    if df ~= 0 then out.front[sp] = df end
    if db ~= 0 then out.back[sp] = db end
  end
  return out
end

--- Where a back pic's frame goes in the PIC_BOX x PIC_BOX box: scale `s` and the
--- frame's top-left (`ox`, `oy`), in box px, plus the canvas's extent `xmin`, `xmax`,
--- `ymin`, `ymax` in box px (0 .. PIC_BOX unless `wide`). It is stood on its feet, like the
--- fronts: the resting pose's bottom row (`bfr`, source px) on the player's feet line (`bfl`, a
--- box row), at the art's own size, and whatever runs below the box is what the battle GUI
--- covers. `cell` carries the creature's typical box in its frame (cx0, cy0, cx1, cy1, source px;
--- what it is centred on) and its box over the whole animation (ux0, uy0, ux1, uy1; how much room
--- it needs), both written by tools/build_atlas.py. `force`: the size gen3-hd-sprites draws it at
--- (hand-set, realism), scaled about the feet. `dy`: this game's offset (Atlas.coordShift). Pure.
function Atlas.backLayout(cell, wide, force, dy)
  local fs = cell.fs or PIC_BOX
  local x0, y0 = cell.cx0 or 0, cell.cy0 or 0
  local x1, y1 = cell.cx1 or fs, cell.cy1 or fs
  local s = force or 1
  if not (wide or force) then
    local cw, ch = math.max(1, x1 - x0), math.max(1, y1 - y0)
    s = math.min(1, PIC_BOX / (BACK_MIN_W * cw), PIC_BOX / (BACK_MIN_H * ch))
  end
  local oy = (cell.bfl or BACK_FEET) + Atlas.backShift - s * (cell.bfr or y1)
  oy = oy + (dy or 0)            -- this game's offset against FireRed's (Atlas.coordShift)
  -- centred on the creature
  local ox = PIC_BOX / 2 - s * (x0 + x1) / 2
  local xmin, xmax, ymin, ymax = 0, PIC_BOX, 0, PIC_BOX
  if wide then
    local u0, v0 = cell.ux0 or x0, cell.uy0 or y0
    local u1, v1 = cell.ux1 or x1, cell.uy1 or y1
    local m = BACK_WIDE_MAX
    xmin = math.max(-m, math.min(0, math.floor(ox + s * u0)))
    xmax = math.min(PIC_BOX + m, math.max(PIC_BOX, math.ceil(ox + s * u1)))
    ymin = math.max(-m, math.min(0, math.floor(oy + s * v0)))
    ymax = math.min(PIC_BOX + m, math.max(PIC_BOX, math.ceil(oy + s * v1)))
  end
  return s, ox, oy, xmin, xmax, ymin, ymax
end

-- canvases that are wider than the box -> where the engine's pivot (32, 32) is in them
local pivots = setmetatable({}, { __mode = "k" })
-- a back pic's canvas -> the box row its feet stand on (Atlas.feetOf)
local feetRows = setmetatable({}, { __mode = "k" })
-- every pic's canvas -> where the Pokemon at rest is in it (Atlas.restBox)
local restBoxes = setmetatable({}, { __mode = "k" })
-- a foe's battle canvas -> how it sinks when it faints: { its art's top row, the row it sinks into,
-- the rows the engine sinks it by } (Atlas.faintCut)
local faints = setmetatable({}, { __mode = "k" })
local faintQuad = nil
-- a canvas that stands in for a smaller picture (standFrame): { its size, where its corner is in the
-- canvas, how it sinks when it faints }
local boxes = setmetatable({}, { __mode = "k" })
local boxQuad = nil
local wrapState = nil        -- nil = not tried, true = installed, false = unavailable

--- The engine's faint (its battle/ui.lua faint_quad, 0.4.21 on): the pic moves down 8 px a step
--- while only the box's top `h` rows are drawn, so it sinks into the ground. Its quad is of a 64x64
--- image: through it a bigger canvas came out squashed into the box. `sink` = { top, bottom, full }
--- (rows of our canvas, and the `h` the faint starts from). Returns how many rows of the canvas to
--- show and how much further down to draw it: art taller than the box sinks faster, so it is gone
--- when the faint ends. Pure.
function Atlas.faintCut(sink, h)
  local top, bottom, full = sink[1], sink[2], sink[3]
  local moved = math.max(0, full - h)
  local gone = math.max(moved, (bottom - top) * moved / full)
  return math.max(0, bottom - gone), gone - moved
end

--- Which part of a `size` px canvas shows for v .. v + n of the box drawn from it, one axis. `at`:
--- the box's corner in the canvas. An edge of the box is the canvas's own edge, so what reaches
--- past the box shows. Returns the start, the length, and how far the box part's start is into
--- it. Pure.
function Atlas.boxPart(v, n, box, at, size)
  local a = v <= 0 and 0 or math.min(size, v + at)
  local b = v + n >= box and size or math.max(0, v + n + at)
  return a, math.max(0, b - a), v + at - a
end

-- A draw of a canvas in `boxes`, as the caller would draw the picture it stands in for: whole, or
-- through a quad of that picture's size.
local function drawBoxed(g, real, img, b, a, x, y, r, sx, sy, ox, oy, ...)
  if a == nil or type(a) == "number" then
    -- (img, x, y, r, sx, sy, ox, oy, kx, ky): one argument earlier than the quad form
    return real(img, a or 0, x or 0, y or 0, r or 1, sx or r or 1, (sy or 0) + b.x, (ox or 0) + b.y, oy or 0, ...)
  end
  if not a.getViewport then return real(img, a, x, y, r, sx, sy, ox, oy, ...) end
  local vx, vy, vw, vh = a:getViewport()
  local cw, ch = img:getDimensions()
  sx = sx or 1
  sy = sy or sx
  ox, oy = ox or 0, oy or 0
  local l, w, dx = Atlas.boxPart(vx, vw, b.size, b.x, cw)
  local t, h, dy = Atlas.boxPart(vy, vh, b.size, b.y, ch)
  if b.sink and vx == 0 and vy == 0 and vw == b.size and vh < b.size then
    local rows, down = Atlas.faintCut(b.sink, vh)
    t, h, dy, y = 0, rows, b.y, y + down * sy
  end
  if w <= 0 or h <= 0 then return end
  if boxQuad then
    boxQuad:setViewport(l, t, w, h, cw, ch)
  else
    boxQuad = g.newQuad(l, t, w, h, cw, ch)
  end
  return real(img, boxQuad, x, y, r or 0, sx, sy, ox + dx, oy + dy, ...)
end

--- The engine draws a battle pic with `love.graphics.draw(image, x, y, r, sx, sy,
--- 32, 32)`. For one of our wide canvases the pivot is somewhere else, so that
--- call's origin is swapped for the canvas's own; every other draw passes through.
--- Installed once, only when a wide canvas is first needed. Returns whether it is
--- in place.
local function installDrawWrap()
  if wrapState ~= nil then return wrapState end
  local g = love and love.graphics
  local real = g and g.draw
  if type(real) ~= "function" then
    wrapState = false
    return false
  end
  local half = PIC_BOX / 2
  local ok = pcall(function()
    g.draw = function(img, a, b, c, d, e, f, h, i, ...)
      local box = boxes[img]
      if box then return drawBoxed(g, real, img, box, a, b, c, d, e, f, h, i, ...) end
      local pivot = pivots[img]
      if pivot and type(a) == "number" and f == half and h == half then
        return real(img, a, b, c, d, e, pivot[1], pivot[2], i, ...)
      end
      -- (img, quad, x, y, r, sx, sy, 32, 32): a foe sinking as it faints
      local sink = faints[img]
      if sink and h == half and i == half and type(a) ~= "number" and a and a.getViewport then
        local qx, qy, qw, qh = a:getViewport()
        if qx == 0 and qy == 0 and qw == PIC_BOX then
          local rows, down = Atlas.faintCut(sink, qh)
          if rows <= 0 then return end
          local cw, ch = img:getDimensions()
          if faintQuad then
            faintQuad:setViewport(0, 0, cw, rows, cw, ch)
          else
            faintQuad = g.newQuad(0, 0, cw, rows, cw, ch)
          end
          local px, py = half, half
          if pivot then px, py = pivot[1], pivot[2] end
          return real(img, faintQuad, b, c + down * (f or e or 1), d, e, f, px, py, ...)
        end
      end
      return real(img, a, b, c, d, e, f, h, i, ...)
    end
  end)
  wrapState = ok
  return ok
end

Atlas._pivots, Atlas._faints, Atlas._boxes, Atlas._installDrawWrap = pivots, faints, boxes, installDrawWrap -- for the tests

--- The box row (the engine draws a pic's pixel 32,32 on the battler's spot) a back pic's feet
--- stand on, or nil for any other pic. Papermon's Battle Scenes reads it from the back pic's entry
--- (`feet`): a back that shows the whole body stands on its ground like the sprites it has its own
--- of, instead of being taken for the cart's close-up, cut at the waist.
function Atlas.feetOf(canvas)
  return feetRows[canvas]
end

-- `cell`'s resting box and feet row, in the canvas of width `cw` its frame was drawn on with its
-- top-left at (ox, oy), `s` canvas px a frame px, mirrored or not
local function noteRest(canvas, cell, isBack, ox, oy, s, cw, mirror)
  local x0, y0, x1, y1 = tonumber(cell.cx0), tonumber(cell.cy0), tonumber(cell.cx1), tonumber(cell.cy1)
  if not (x0 and y0 and x1 and y1) then
    restBoxes[canvas] = nil
    return
  end
  local l, r = ox + x0 * s, ox + x1 * s
  if mirror then l, r = cw - r, cw - l end
  local feet = tonumber(cell.bfr) or not isBack and tonumber(cell.ffr) or y1
  restBoxes[canvas] = { l, oy + y0 * s, r, oy + y1 * s, oy + feet * s }
end

--- Where the Pokemon stands in a pic this atlas made, at rest (not the frame playing: the same for
--- every frame of an animation): left, top, right, bottom and the row its feet are on, in the
--- image's own units (getDimensions). A part may lie outside the image, where the pic is cropped.
--- nil for any other image.
function Atlas.restBox(canvas)
  local b = canvas ~= nil and restBoxes[canvas] or nil
  if not b then return nil end
  return b[1], b[2], b[3], b[4], b[5]
end

--- Where a FRONT pic goes when it is drawn in battle at full size: the whole frame at
--- 1:1, bottom-centred on the pic box exactly as the fit-to-box layout anchors it, in
--- a canvas that extends past the box (no shrinking, nothing cut off). Returns the same
--- as backLayout: `s, ox, oy, xmin, xmax, ymin, ymax`. Pure.
function Atlas.frontLayout(cell, dy)
  local fs = cell.fs or PIC_BOX
  -- a species drawn lower than its frame's bottom edge puts it, plus this game's offset
  -- against FireRed's (Atlas.coordShift)
  local drop = (cell.fy or 0) + (dy or 0)
  local ox, oy = (PIC_BOX - fs) / 2, PIC_BOX - fs + drop
  local m = BACK_WIDE_MAX
  local xmin = math.max(-m, math.min(0, math.floor(ox)))
  local xmax = math.min(PIC_BOX + m, math.max(PIC_BOX, math.ceil(ox + fs)))
  local ymin = math.max(-m, math.min(0, math.floor(oy)))
  local ymax = math.min(PIC_BOX + m, math.max(PIC_BOX, math.ceil(oy + fs)))
  return 1, ox, oy, xmin, xmax, ymin, ymax
end

--- Where a front pic's frame goes in the PIC_BOX box off the battle screen (Pokedex, summary,
--- PC ...): scale `s` and the frame's top-left `ox`, `oy`, in box px. 1:1 with the game's pixels,
--- shrunk only when the ART would overflow the box: the art's union over the whole animation
--- (ux0..uy1), not the frame. The pack's 96 px frames (Gen 7 on, WoobleDex's Generation X) are
--- mostly empty margin, so fitting the frame drew those at two thirds, floating above the box's
--- bottom (a Rowlet 21 px tall beside a 38 px Charmander). Centred on the frame's centre (where
--- the pack centres its art), the art's bottom on the box's bottom. A cell with no art box is
--- fitted by its frame, as before. Red to Crystal's `boxFrame` already places the art box. Pure.
function Atlas.boxLayout(cell)
  local fs = cell.fs or PIC_BOX
  local x0, x1 = tonumber(cell.ux0) or 0, tonumber(cell.ux1) or fs
  local y0, y1 = tonumber(cell.uy0) or 0, tonumber(cell.uy1) or fs
  local half = fs / 2
  local w = 2 * math.max(half - x0, x1 - half, 1)
  local h = math.max(y1 - y0, 1)
  local s = math.min(1, PIC_BOX / w, PIC_BOX / h)
  return s, PIC_BOX / 2 - s * half, PIC_BOX - s * y1
end

-- ------- colour numbers (tools/build_numbers.py) ------------------------------------------
-- The battle art ships as colour numbers: each species' animation (normal + shiny) once, as a
-- greyscale strip of numbers in a shard (assets/numbers/num_<n>.png, the number in red), its real
-- colours one row of assets/numbers/palette.png. A species' block is rebuilt when it is first
-- drawn, laid out as a grid of frames (a strip of 100+ frames would pass the texture limit), so
-- only what is on screen is in memory -- not whole 4032x4032 pages.
local BLOCK_CAP = 24        -- species blocks kept at once (least recently used dropped first)
local SHARD_CAP = 3         -- decoded number shards kept at once

--- The exact RGBA bytes of a `count`-pixel image from its decoded number pixels (`numbers`,
--- RGBA bytes, number in red) and its palette row (`row`, 4 bytes per colour). Pure.
function Atlas._expand(numbers, count, row)
  local byte, sub = string.byte, string.sub
  local colours = {}
  for i = 0, math.floor(#row / 4) - 1 do colours[i] = sub(row, i * 4 + 1, i * 4 + 4) end
  local out = {}
  local transparent = "\0\0\0\0"
  for i = 1, count do out[i] = colours[byte(numbers, i * 4 - 3)] or transparent end
  return table.concat(out)
end

--- Columns of the grid a block of `frames` frames, `fs` px square, is laid out in: about square,
--- so no side passes the texture limit (182 px x 172 frames -> 14 x 13). Pure.
function Atlas.blockCols(frames)
  return math.max(1, math.ceil(math.sqrt(math.max(1, frames or 1))))
end

--- The key of a cell in the numbers index (tools/build_numbers.py cell_key). Pure.
function Atlas.blockKey(variant, cell)
  return string.format("%s:%d:%d:%d:%d", variant, cell.sheet or 0, cell.start or 0, cell.ox or 0, cell.oy or 0)
end

-- the palette lookup done on the GPU: number (red) -> column of a one-row palette image
local DECODE_SHADER = [[
extern Image pal;
extern number palW;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  number n = floor(Texel(tex, tc).r * 255.0 + 0.5);
  return Texel(pal, vec2((n + 0.5) / palW, 0.5));
}
]]

local function loadIndex(load)
  local index = load("data/atlas_index.lua")
  if type(index) ~= "table" or type(index.species) ~= "table" then return nil end
  -- keyed by the engine's species SLOT: a base species (dex + 64) and an
  -- alternate form (a slot of its own, with its base's dex number) are both
  -- one entry, so a form never replaces its base. An index without `slot`
  -- (an older build) is read as dex + 64.
  -- A female sheet (MEOWSTIC_FEMALE) has `female_of` instead: the slot of the species
  -- it is the female look of. It is kept under the NEGATIVE of that slot, so it never
  -- replaces the species and the hooks can ask for it by gender.
  local bySlot = {}
  for id, rec in pairs(index.species) do
    if type(rec) == "table" and tonumber(rec.female_of) then
      bySlot[-tonumber(rec.female_of)] = { id = id, cells = rec }
    else
      local slot = type(rec) == "table" and (tonumber(rec.slot) or (tonumber(rec.dex) and tonumber(rec.dex) + 64))
      if slot then bySlot[slot] = { id = id, cells = rec } end
    end
  end
  return bySlot
end

-- A window mode change (love.window.setMode / updateMode / setFullscreen) may recreate the
-- graphics context, which empties every Canvas: the decoded colour-number blocks and every
-- rendered frame would draw as nothing from then on (an Image is reloaded by LOVE itself). Each
-- change is counted (`love.window.__woobleGfx.n`, shared by every copy of this module, so a
-- reload of the mod still sees it), and an atlas that sees a new count drops its canvases.
function Atlas.watchWindow()
  local W = type(love) == "table" and love.window or nil
  if type(W) ~= "table" then return nil end
  if type(W.__woobleGfx) == "table" then return W.__woobleGfx end
  local gfx = { n = 0 }
  W.__woobleGfx = gfx
  local function after(...)
    gfx.n = gfx.n + 1
    return ...
  end
  for _, name in ipairs({ "setMode", "updateMode", "setFullscreen" }) do
    local orig = W[name]
    if type(orig) == "function" then
      W[name] = function(...) return after(orig(...)) end
    end
  end
  return gfx
end

--- How many window mode changes there have been: a canvas made before the last one may be empty.
function Atlas.gfxEpoch()
  local W = type(love) == "table" and love.window or nil
  local gfx = type(W) == "table" and W.__woobleGfx or nil
  return type(gfx) == "table" and gfx.n or 0
end

-- mod: the mod table (for mod.path and mod.log); load: loadSibling-style reader
function Atlas.new(mod, load)
  local bySlot = loadIndex(load)
  if not bySlot then return nil end
  Atlas.watchWindow()

  local self = { pages = {}, icons = {}, frames = {}, feetOf = Atlas.feetOf, restBox = Atlas.restBox,
    backFeet = BACK_FEET }

  -- Hand-tuned sizes (data/sprite_scale.lua), used with gen3-hd-sprites. A missing or broken
  -- file just means the defaults.
  local tuning = {}
  do
    local ok, t = pcall(load, "data/sprite_scale.lua")
    if ok and type(t) == "table" then tuning = t end
  end
  -- (where an enemy front pic's feet go is in the atlas itself: the cell's drop `fy`, which
  -- tools/build_atlas.py works out for every species, with or without gen3-hd-sprites)
  -- realism scaling's settings (data/sprite_scale.lua `realism`, over Atlas.REALISM)
  local realismCfg = {}
  for k, v in pairs(Atlas.REALISM) do realismCfg[k] = v end
  if type(tuning.realism) == "table" then
    for k, v in pairs(tuning.realism) do realismCfg[k] = v end
  end
  self.realismCfg = realismCfg
  -- -> a species' height as it stands, in decimetres: the index's `ht` (the Pokedex's) times
  -- its tuning's `height` (a long Pokemon's Pokedex height is its length, end to end: Gyarados
  -- 0.5). A female sheet takes its species' tuning unless it has its own.
  local function standingHt(rec)
    local ht = rec and tonumber(rec.cells.ht)
    if not ht then return nil end
    local own = tuning[rec.id]
    if type(own) ~= "table" and tonumber(rec.cells.female_of) then
      local base = bySlot[tonumber(rec.cells.female_of)]
      own = base and tuning[base.id]
    end
    local k = type(own) == "table" and tonumber(own.height) or 1
    return ht * k
  end

  -- -> the species' own tuning, the `all` row, and its realism scale (1 when off)
  local function tuned(slot)
    local rec = bySlot[tonumber(slot)]
    local own = rec and tuning[rec.id]
    local all = type(tuning.all) == "table" and tuning.all or {}
    local real = rec and Atlas.realism(standingHt(rec), realismCfg) or 1
    return type(own) == "table" and own or {}, all, real
  end

  -- -> a species' `size` (its share of the size it would have, with or without Battle Fit), 1
  -- by default; a female sheet takes its species' unless it has its own tuning
  local function sizeOf(slot)
    local rec = bySlot[tonumber(slot)]
    if not rec then return 1 end
    local own = tuning[rec.id]
    if type(own) ~= "table" and tonumber(rec.cells.female_of) then
      local base = bySlot[tonumber(rec.cells.female_of)]
      own = base and tuning[base.id]
    end
    local k = type(own) == "table" and tonumber(own.size) or 1
    return k > 0 and k or 1
  end
  self.sizeOf = sizeOf

  -- A battle tag's `art` (the art's box over the whole animation, frame px) for WoobleView's
  -- Battle Fit, which fills a battler's room with that box: for a species with a `size`, the box
  -- grown about the feet (px, py) by 1 / size, so the art itself fills that share of the room.
  -- The art's height at its fill is the same, so the other battler is sized as before.
  local function fitArt(slot, cell, px, py)
    if not cell.ux0 then return nil end
    local x0, y0, x1, y1 = cell.ux0, cell.uy0, cell.ux1, cell.uy1
    local k = sizeOf(slot)
    if k == 1 then return { x0, y0, x1, y1 } end
    local g = 1 / k
    return { px - (px - x0) * g, py - (py - y0) * g, px + (x1 - px) * g, py + (y1 - py) * g }
  end
  self.fitArt = fitArt

  -- A battle pic's size on Gen 3's terms, in the atlas's own px (1 = the sprite's own size):
  -- hand-set x realism x (front) perspective or (back) its own front's size, x `all`; and the
  -- hand-set nudge (game px): what picFrame's HD tag works out (Gen 3), for boxFrame's battle
  -- tag (Gen 1 / 2, times GB_UNIT).
  local function battleSize(slot, cell, isBack)
    local own, all, real = tuned(slot)
    if isBack then
      local bn = 1
      if realismCfg.on ~= false and realismCfg.match_backs ~= false then bn = tonumber(cell.bn) or 1 end
      return (tonumber(own.back) or 1) * real * bn * (tonumber(all.back) or 1) * sizeOf(slot),
        tonumber(own.back_dx) or 0, tonumber(own.back_dy) or 0
    end
    local persp = realismCfg.on == false and 1 or (tonumber(realismCfg.front) or 1)
    return (tonumber(own.front) or 1) * real * persp * (tonumber(all.front) or 1) * sizeOf(slot),
      tonumber(own.front_dx) or 0, tonumber(own.front_dy) or 0
  end
  self.battleSize = battleSize

  -- A species' real height in metres (standingHt: the Pokedex's, a long one's halved), or nil:
  -- WoobleView's Battle Fit sizes the two battlers against each other by it.
  local function heightOf(slot)
    local ht = standingHt(bySlot[tonumber(slot)])
    return ht and ht > 0 and ht / 10 or nil
  end
  self.heightOf = heightOf

  -- -> the height a battle pic's tag carries: heightOf's, which is measured on the front (its art
  -- from the feet row to the top of the art over the whole animation); a back's art can reach
  -- far more, or less, over its resting body than the front's (Finizen leaps on its front only,
  -- Galarian Stunfisk on its back), so a back's is that height times its art's share of its
  -- resting height over the front's. `cell` is the pic's own (a back or a front).
  local function headroom(c, feet)
    local top, rest = c and tonumber(c.uy0), c and tonumber(c.cy0)
    feet = tonumber(feet)
    if not (top and rest and feet) or feet - rest <= 0 or feet - top <= 0 then return nil end
    return (feet - top) / (feet - rest)
  end
  local function tagHeight(slot, cell, isBack)
    local h = heightOf(slot)
    if not (h and isBack) then return h end
    local rec = bySlot[tonumber(slot)]
    local front = rec and rec.cells.front
    local fr = front and headroom(front, front.ffr or front.cy1)
    local bk = headroom(cell, cell and (cell.bfr or cell.cy1))
    if not (fr and bk) then return h end
    return h * bk / fr
  end
  self.tagHeight = tagHeight

  -- A page is loaded once and kept. A failed load is NOT kept: assets:path()
  -- answers nil until the mod service is ready, so the next draw retries. The
  -- first failure of each page is logged, once, with the reason.
  local failed = {}
  local function page(name)
    local hit = self.pages[name]
    if hit then return hit end
    -- the mod's own folder (mod.path, as the sibling loader uses), not
    -- mod.assets, which is the dataset helper for generated data
    local path = mod.path .. "/assets/atlas/" .. name .. ".png"
    local ok, img = pcall(love.graphics.newImage, path)
    if ok and img then
      -- icons are drawn straight to the screen by the engine; an Image defaults to
      -- linear filtering, which smears pixel art whenever it lands off the pixel
      -- grid (the engine sets nearest on its own icons for this reason). Battle
      -- pages are sampled into canvases by picFrame, which sets its own filters.
      if (name:find("^party_icons") or name:find("^dex_fronts")) and img.setFilter then img:setFilter("nearest", "nearest") end
      self.pages[name] = img
      return img
    end
    if not failed[name] then
      failed[name] = true
      if mod.log then
        mod.log:warn("could not load atlas page %s (path %s): %s", name, tostring(path),
          tostring(img))
      end
    end
    return nil
  end

  -- Colour numbers (see the section above Atlas.new). Without the index (an older build, the
  -- tests) every battle pic is read from the pages as before.
  local numbers
  do
    local ok, t = pcall(load, "data/numbers_index.lua")
    if ok and type(t) == "table" and type(t.blocks) == "table" and type(t.shards) == "table"
      and type(t.palette) == "table" then
      numbers = t
    end
  end
  self.numbers = numbers ~= nil
  local blocks, blockOrder = {}, {}
  local shardData, shardOrder = {}, {}
  local paletteData             -- palette.png as ImageData (false: unusable)
  local decodeShader            -- nil = not tried, false = unavailable, else the Shader
  local gpuTrusted              -- nil = not checked yet, true / false after the self-check

  local function numbersPath(name) return mod.path .. "/assets/numbers/" .. name .. ".png" end

  local function shard(n)
    local hit = shardData[n]
    if hit then return hit end
    local meta = numbers.shards[n + 1]
    if type(meta) ~= "table" then return nil end
    local ok, data = pcall(love.image.newImageData, numbersPath(meta.file))
    if not ok or not data then return nil end
    shardData[n] = data
    shardOrder[#shardOrder + 1] = n
    if #shardOrder > SHARD_CAP then shardData[table.remove(shardOrder, 1)] = nil end
    return data
  end

  local function paletteRow(row)
    if paletteData == nil then
      local ok, data = pcall(love.image.newImageData, numbersPath(numbers.palette.file))
      paletteData = ok and data or false
    end
    if not paletteData then return nil end
    local w = numbers.palette.w
    local p = love.image.newImageData(w, 1)
    p:paste(paletteData, 0, 0, 0, row, w, 1)
    return p
  end

  -- the strip (frames stacked) laid out as a grid of `cols` columns
  local function grid(stripData, fs, frames, cols)
    local rows = math.ceil(frames / cols)
    local g = love.image.newImageData(cols * fs, rows * fs)
    for f = 0, frames - 1 do
      g:paste(stripData, (f % cols) * fs, math.floor(f / cols) * fs, 0, f * fs, fs, fs)
    end
    return g
  end

  -- CPU decode: the exact colours as ImageData
  local function decodeCpu(numberGrid, pal)
    local w, h = numberGrid:getDimensions()
    return love.image.newImageData(w, h, "rgba8", Atlas._expand(numberGrid:getString(), w * h, pal:getString()))
  end

  -- GPU decode: the numbers drawn through the palette shader into a canvas (no per-pixel Lua)
  local function decodeGpu(numberGrid, pal)
    if decodeShader == nil then
      local ok, sh = pcall(love.graphics.newShader, DECODE_SHADER)
      decodeShader = ok and sh or false
    end
    if not decodeShader then return nil end
    local ok, canvas = pcall(function()
      local nimg = love.graphics.newImage(numberGrid)
      nimg:setFilter("nearest", "nearest")
      local pimg = love.graphics.newImage(pal)
      pimg:setFilter("nearest", "nearest")
      local c = love.graphics.newCanvas(numberGrid:getWidth(), numberGrid:getHeight())
      local G = love.graphics
      local sx, sy, sw, sh
      if G.getScissor then sx, sy, sw, sh = G.getScissor() end
      G.push("all")
      local okDraw, err = pcall(function()
        G.origin()
        if G.setScissor then G.setScissor() end
        G.setCanvas(c)
        G.clear(0, 0, 0, 0)
        G.setColor(1, 1, 1, 1)
        G.setBlendMode("replace", "premultiplied")  -- write the palette's bytes as they are
        G.setShader(decodeShader)
        decodeShader:send("pal", pimg)
        decodeShader:send("palW", pal:getWidth())
        G.draw(nimg, 0, 0)
      end)
      G.pop()
      Atlas.rescissor(sx, sy, sw, sh)
      nimg:release()
      pimg:release()
      if not okDraw then error(err, 0) end
      return c
    end)
    return ok and canvas or nil
  end

  -- The texture holding every frame of the cell (a grid of `cols` columns) and `cols`, or nil.
  local function block(variant, cell)
    local key = Atlas.blockKey(variant, cell)
    local hit = blocks[key]
    if hit then return hit.tex, hit.cols end
    local b = numbers.blocks[key]
    if type(b) ~= "table" then return nil end
    local data = shard(b[1])
    if not data then return nil end
    local fs, frames = cell.fs, cell.frames or 1
    local ok, tex, cols = pcall(function()
      local stripData = love.image.newImageData(b[3], b[4])
      stripData:paste(data, 0, 0, 0, b[2], b[3], b[4])
      local c = Atlas.blockCols(frames)
      local numberGrid = grid(stripData, fs, frames, c)
      local pal = paletteRow(b[5])
      if not pal then return nil end
      local t
      if gpuTrusted ~= false then
        t = decodeGpu(numberGrid, pal)
        if t and gpuTrusted == nil then
          -- once per session: the GPU's result must be the exact colours, else the CPU does it
          local want = decodeCpu(numberGrid, pal)
          gpuTrusted = t:newImageData():getString() == want:getString()
          if not gpuTrusted then
            if mod.log then mod.log:warn("GPU colour decode is not exact on this device; decoding on the CPU") end
            t = love.graphics.newImage(want)
          end
        elseif not t then
          gpuTrusted = false
        end
      end
      if not t then t = love.graphics.newImage(decodeCpu(numberGrid, pal)) end
      return t, c
    end)
    if not ok or not tex then
      if mod.log and not ok then mod.log:warn("could not build the pic block %s: %s", key, tostring(tex)) end
      return nil
    end
    -- dropped, not released, when the cache is full: a pic canvas or an HD tag may still draw it
    blocks[key] = { tex = tex, cols = cols }
    blockOrder[#blockOrder + 1] = key
    if #blockOrder > BLOCK_CAP then blocks[table.remove(blockOrder, 1)] = nil end
    return tex, cols
  end

  --- Where frame `f` of the cell is drawn from: the texture and the frame's top-left in it.
  local function frameSource(variant, cell, f)
    local fs = cell.fs
    if numbers then
      local tex, cols = block(variant, cell)
      if tex then return tex, (f % cols) * fs, math.floor(f / cols) * fs end
    end
    local img = page(string.format("battle_%s_%s", variant, cell.sheet))
    if not img then return nil end
    -- frame n of a species is cell start + n; cells are fs x fs, cols per row,
    -- in a block whose corner is (ox, oy) on the page
    local idx = (cell.start or 0) + f
    local cols = cell.cols or 1
    return img, (cell.ox or 0) + (idx % cols) * fs, (cell.oy or 0) + math.floor(idx / cols) * fs
  end
  self._frameSource = frameSource -- for the tests and tools

  -- The rendered pic frames, the least recently used dropped past CANVAS_CAP. A battle pic's
  -- canvas (a back, or a front for the battle: asked for again every frame, which is how it
  -- animates) is set aside when dropped and rendered into again for a frame of its shape, rather
  -- than left to the garbage collector: four battlers' animations (a double battle, a mod's raid)
  -- run through more frames than the cap, and a new canvas for each - ~30 a second - left hundreds
  -- for the collector to destroy in one frame, a hitch every few seconds. Any other pic is
  -- dropped, not released: whoever else still holds it (the save editor keeps the ones it has
  -- drawn) keeps a valid image, and the collector frees it once nothing does. Gen 1 / 2's box
  -- frames (boxFrame) are never rendered into again either: their battle mods know a pic by
  -- its image.
  local SPARE_CAP = 8          -- dropped battle canvases kept per shape, to render into again
  local useTick, count = 0, 0
  local used = {}              -- key -> its last use
  local shapeOf = setmetatable({}, { __mode = "k" })   -- a battle pic's canvas -> its shape
  local spare = {}             -- shape -> canvases to render into again
  local function touch(key)
    useTick = useTick + 1
    used[key] = useTick
  end
  local function remember(key, canvas)
    if self.frames[key] == nil then count = count + 1 end
    self.frames[key] = canvas
    touch(key)
    if count <= CANVAS_CAP then return end
    local old, oldT
    for k, t in pairs(used) do
      if k ~= key and (oldT == nil or t < oldT) then old, oldT = k, t end
    end
    if not old then return end
    local c = self.frames[old]
    self.frames[old], used[old] = nil, nil
    count = count - 1
    local shape = c and shapeOf[c]
    if shape then
      local list = spare[shape]
      if not list then
        list = {}
        spare[shape] = list
      end
      if #list < SPARE_CAP then list[#list + 1] = c end
    end
  end
  local function spareFor(shape)
    local list = spare[shape]
    local n = list and #list or 0
    if n == 0 then return nil end
    local c = list[n]
    list[n] = nil
    return c
  end

  -- After a window mode change (Atlas.watchWindow) every canvas made before it may be empty:
  -- the decoded blocks and the cached frames are dropped and made again when next asked for
  -- (a spare is cleared before it is drawn into, so it is kept), and a live pic redraws its
  -- canvas. Checked where a pic is asked for.
  local seenEpoch = Atlas.gfxEpoch()
  local function fresh()
    local n = Atlas.gfxEpoch()
    if n == seenEpoch then return end
    seenEpoch = n
    blocks, blockOrder = {}, {}
    for k in pairs(self.frames) do self.frames[k] = nil end
    used, count = {}, 0
    if self.dexPics then self.dexPics = {} end
    if self.iconPics then self.iconPics = {} end
    for _, rec in pairs(self.live or {}) do rec.f = nil end
  end
  self.fresh = fresh
  self.epoch = Atlas.gfxEpoch

  -- The cell for one species slot and variant ("front", "front_shiny", "back",
  -- "back_shiny"), or nil when the atlas has none. (The first argument is just
  -- a key: picFrame and icon cache by it.)
  function self.cell(slot, variant)
    local rec = bySlot[tonumber(slot)]
    return rec and rec.cells[variant] or nil
  end

  function self.hasSlot(slot)
    return bySlot[tonumber(slot)] ~= nil
  end

  -- Species ids to atlas keys, for the games that name a species by its id (Gen 1 / 2). The
  -- index's ids are the National Dex mods' own (NIDORAN_F, MR_MIME, RATTATA_ALOLA ...); a dex
  -- number finds its base species, the lowest slot with that number (forms and Unown's letters
  -- sit above it).
  local byId, byDex = {}, {}
  for key, rec in pairs(bySlot) do
    if key > 0 then
      byId[rec.id] = key
      local dex = tonumber(rec.cells.dex)
      if dex and (byDex[dex] == nil or key < byDex[dex]) then byDex[dex] = key end
    end
  end

  --- The atlas key for a species `id`, else for `base` (a form the atlas has no art for, a
  --- Mega say, shows its base species), else for its dex number; nil when it has none.
  function self.keyFor(id, dex, base)
    return (id ~= nil and byId[id]) or (base ~= nil and byId[base])
      or (tonumber(dex) and byDex[tonumber(dex)]) or nil
  end

  --- The key of a species' female sheet (Meowstic, Oinkologne ...), or nil.
  function self.femaleKey(key)
    local k = tonumber(key)
    return k and k > 0 and bySlot[-k] and -k or nil
  end

  -- Which frame plays now. Each cell has `frames`; the clock is shared, so
  -- every battler of one species animates in step.
  --- The player's option `key` (options.lua), through the getter main.lua sets as `self.option`;
  --- `default` when unset or unreadable. Read as a pic is drawn, so a change shows at once.
  function self.opt(key, default)
    local ok, v = pcall(function() return self.option and self.option(key) end)
    if not ok or v == nil then return default end
    return v
  end
  -- ANIMATE off: the first frame
  local function still() return self.opt("animate_sprites", true) == false end
  self.still = still

  -- (`time`: seconds on the caller's own clock, for a game that has one)
  function self.frameIndex(cell, time)
    if still() then return 0 end
    local n = math.max(1, cell.frames or 1)
    return math.floor((time or love.timer.getTime()) * PIC_FPS) % n
  end

  -- Canvas creation can fail on a platform/GPU this was never tried on (an
  -- unsupported size or the dpiscale option, say). Logged once; after that,
  -- every pic the atlas draws quietly falls back to the game's own sprite
  -- instead of erroring out of the draw loop.
  local canvasFailed = false
  local function warnCanvas(where, err)
    if canvasFailed then return end
    canvasFailed = true
    if mod.log then
      mod.log:warn("could not create a canvas for atlas pics (%s): %s -- species "
        .. "the species it draws will show the game's own sprites instead", where, tostring(err))
    end
  end

  -- Runs fn(), which draws into a canvas, with the graphics state cleaned and then restored.
  -- A pic is rendered the first time it is asked for, which can be in the middle of another
  -- screen's draw: that screen's scissor, transform, shader and colour would otherwise apply
  -- to the canvas too (the save editor draws its party rows inside a scissor, and the sprite
  -- came out as a small clipped piece). push("all") also puts the previous canvas back, and
  -- Atlas.rescissor the caller's scissor at its own canvas's scale.
  local function drawClean(fn)
    local G = love.graphics
    if not (G.push and G.pop) then return fn() end
    local sx, sy, sw, sh
    if G.getScissor then sx, sy, sw, sh = G.getScissor() end
    G.push("all")
    local ok, err = pcall(function()
      G.origin()
      if G.setScissor then G.setScissor() end
      if G.setShader then G.setShader() end
      if G.setBlendMode then G.setBlendMode("alpha") end
      G.setColor(1, 1, 1, 1)
      fn()
    end)
    G.pop()
    Atlas.rescissor(sx, sy, sw, sh)
    if not ok then error(err, 0) end
  end

  -- Halves the source until it is within 2x of the detailed box, one 2x2
  -- average per halving, so every pixel of the source contributes. A single
  -- bilinear step from a much larger frame samples only 2x2 of each block and
  -- reads as nearest-neighbour. Returns the (image, quad, w, h) to draw from,
  -- or nil when canvas creation fails.
  local function reduce(img, quad, w, h)
    local tmp = {}
    local box = PIC_BOX * PIC_SCALE
    while w / 2 >= box and h / 2 >= box do
      local nw, nh = math.floor(w / 2), math.floor(h / 2)
      local ok, c = pcall(love.graphics.newCanvas, nw, nh)
      if not ok then
        warnCanvas("reduce", c)
        for _, t in ipairs(tmp) do t:release() end
        return nil
      end
      c:setFilter("linear", "linear")
      local from, fromQuad, fromW, fromH = img, quad, w, h
      drawClean(function()
        love.graphics.setCanvas(c)
        love.graphics.clear(0, 0, 0, 0)
        if fromQuad then
          love.graphics.draw(from, fromQuad, 0, 0, 0, nw / fromW, nh / fromH)
        else
          love.graphics.draw(from, 0, 0, 0, nw / fromW, nh / fromH)
        end
      end)
      tmp[#tmp + 1] = c
      img, quad, w, h = c, nil, nw, nh
    end
    return img, quad, w, h, tmp
  end

  -- A canvas holding frame `f` of the cell. Front pics are bottom-centred at 1:1 with
  -- the game's pixels (shrunk only when they would overflow the box); back pics are
  -- a full-size close-up cut off at the bottom (Atlas.backLayout). It is stored at
  -- PIC_SCALE times the pic box and declared with dpiscale, so it reports
  -- 64x64 to the engine (whose draw origin is 32,32) and draws at full detail.
  -- `battle` (front pics only): the caller is the battle screen, which draws a pic with
  -- its centre on the battler's spot, so the pic may be full size in a canvas bigger
  -- than the box. Every other screen (Pokedex, summary, PC ...) draws the pic as a
  -- plain 64x64 image, so it gets the fit-to-box one.
  -- `kind` (front pics only): what the screen is ("dex" for the Pokedex screens). Every front pic
  -- off the battle screen is tagged for WoobleView (gen3-hd-sprites), which draws the ones its
  -- Pokedex and summary screens draw at window resolution (fitted to the box, the size the plain
  -- pic has); on any other screen the tagged canvas is simply drawn, as the plain pic.
  --- `frontal` (3DB FRONTAL, the player's battle pic): nil, or "front" / "flip" with a front
  --- variant: the front art stood where the back stands (its feet row `ffr` on the back's feet
  --- line `bfl`, placed and sized as a back), "flip" mirrored to face the foe.
  function self.picFrame(dex, variant, cell, f, battle, kind, frontal)
    fresh()
    local isFront = variant ~= "back" and variant ~= "back_shiny"
    frontal = isFront and (frontal == "front" or frontal == "flip") and frontal or nil
    -- (a frontal pic is laid out as a back: `lc` is its front cell with the back's feet line)
    local isBack = not isFront or frontal ~= nil
    local mirror = frontal == "flip"
    local lc = cell
    if frontal then
      lc = {}
      for k, v in pairs(cell) do lc[k] = v end
      local back = self.cell(dex, "back")
      lc.bfr = tonumber(cell.ffr) or tonumber(cell.cy1) or cell.fs
      lc.bfl = back and back.bfl or nil
      lc.bn = nil
    end
    local big = isBack or battle == true
    -- gen3-hd-sprites (when installed and on): the pic is drawn from the atlas at the
    -- window's resolution, so the canvas only has to be the low-res stand-in (a mirrored one
    -- only where WoobleView mirrors a tag: its `features.flip`)
    local hd = big and self.hd and self.hd.enabled("battle") and self.hd or nil
    if hd and mirror then
      local feats = type(hd.features) == "table" and hd.features or {}
      if feats.flip ~= true then hd = nil end
    end
    local dexHd = not big and self.hd and self.hd.enabled("dex") and self.hd or nil
    -- battle pics sit by this game's offsets against FireRed's (Atlas.coordShift)
    local gdy = big and Atlas.coordShift[isBack and "back" or "front"][dex] or nil
    local key = tostring(dex) .. ":" .. variant .. ":" .. f
      .. (hd and ":hd" or big and ":w" or dexHd and ":dex" or "") .. (gdy and ":" .. gdy or "")
      .. (frontal and ":" .. frontal or "")
    local hit = self.frames[key]
    if hit then
      touch(key)
      return hit
    end
    local img, qx, qy = frameSource(variant, cell, f)
    if not img then return nil end
    local fs = cell.fs
    local quad = love.graphics.newQuad(qx, qy, fs, fs, img:getDimensions())
    local fw, fh = fs, fs
    local src, sq, w, h, temps = reduce(img, quad, fw, fh)
    if not src then return nil end
    -- the canvas is PIC_SCALE times the box in pixels, but drawing on a dpiscale
    -- canvas uses the logical box, so layout below is in PIC_BOX units
    -- 1:1 with the game's pixel grid (the atlas already holds game pixels), so a
    -- small species stays small; only a sprite larger than the box is reduced
    local s, ox, oy, wide, ls, feet
    local own, all, real = tuned(dex)
    local xmin, xmax, ymin, ymax = 0, PIC_BOX, 0, PIC_BOX
    if hd then
      -- the same layout as the wide canvas, but the canvas stays the 64x64 box: the
      -- full frame is drawn by gen3-hd-sprites, this is only what shows if it cannot
      if isBack then
        -- its size scales about the feet line: hand-set, times realism, times `bn` (the back art
        -- brought to its own front art's size, so a Pokemon is the same size from both sides)
        local bn = 1
        if realismCfg.on ~= false and realismCfg.match_backs ~= false then bn = tonumber(lc.bn) or 1 end
        ls, ox, oy = Atlas.backLayout(lc, true, (tonumber(own.back) or 1) * real * bn, gdy)
      else
        ls, ox, oy = Atlas.frontLayout(cell, gdy)
      end
      s = ls / (w / fw)
    elseif not isBack and battle and BACK_WIDE and installDrawWrap() then
      ls, ox, oy, xmin, xmax, ymin, ymax = Atlas.frontLayout(cell, gdy)
      s = ls / (w / fw)
    elseif isBack then
      -- a close-up at full size, cropped at the bottom (Atlas.backLayout); the layout
      -- is in source px, and `src` may be a reduced copy of the frame
      local ls
      wide = BACK_WIDE and installDrawWrap()
      ls, ox, oy, xmin, xmax, ymin, ymax = Atlas.backLayout(lc, wide, nil, gdy)
      s = ls / (w / fw)
      feet = oy + ls * (tonumber(lc.bfr) or tonumber(lc.cy1) or fs)
    else
      -- fitted by the art, not the frame (Atlas.boxLayout); `src` may be a reduced copy
      local ls
      ls, ox, oy = Atlas.boxLayout(cell)
      s = ls / (w / fw)
    end
    -- px; bigger than the box only for a back pic whose animation needs the room. newCanvas
    -- takes its size in DPI-scaled units (LOVE 11): the box's own size, `dpi` times the pixels,
    -- so a host that fits the pic by its size (Kanto Gear's party) sees the 64x64 box
    local dpi = (xmax - xmin > PIC_BOX or ymax - ymin > PIC_BOX) and PIC_SCALE_BIG or PIC_SCALE
    local cw, ch = xmax - xmin, ymax - ymin
    -- (a battle pic: a dropped canvas of its shape rendered into again, else a new one)
    local shape = big and string.format("%s:%s:%s:%s", hd and "hd" or "w", cw, ch, dpi) or nil
    local canvas = shape and spareFor(shape)
    if not canvas then
      local okC, made = pcall(love.graphics.newCanvas, cw, ch, { dpiscale = dpi })
      if not okC then
        warnCanvas("picFrame", made)
        for _, t in ipairs(temps) do t:release() end
        return nil
      end
      canvas = made
      if shape then shapeOf[canvas] = shape end
    end
    -- (what a reused canvas was set up with before)
    pivots[canvas] = nil
    faints[canvas] = nil
    feetRows[canvas] = feet
    noteRest(canvas, lc, isBack, ox - xmin, oy - ymin, s * w / fw, cw, mirror)
    -- nearest, as the game draws its own pics: linear here blurs the sprite
    canvas:setFilter("nearest", "nearest")
    drawClean(function()
      love.graphics.setCanvas(canvas)
      love.graphics.clear(0, 0, 0, 0)
      if mirror then
        love.graphics.translate(cw, 0)
        love.graphics.scale(-1, 1)
      end
      if sq then
        love.graphics.draw(src, sq, ox - xmin, oy - ymin, 0, s, s)
      else
        love.graphics.draw(src, ox - xmin, oy - ymin, 0, s, s)
      end
    end)
    for _, t in ipairs(temps) do t:release() end
    if hd then
      -- the point the HD frame is anchored on: the FEET (the resting pose's bottom row, `ffr`
      -- / `bfr`), so a size change (hand-set, realism) keeps the Pokemon standing on its pad
      local lx, ly
      if isBack then
        local cx = ((lc.cx0 or 0) + (lc.cx1 or fs)) / 2
        lx, ly = ox + ls * cx, oy + ls * (tonumber(lc.bfr) or fs / 2)
      else
        lx, ly = ox + ls * fs / 2, oy + ls * (tonumber(cell.ffr) or fs)
      end
      -- hand-tuned size and nudge (data/sprite_scale.lua); a back's own size and its realism
      -- are already in `ls` (backLayout); a front's realism carries the perspective factor too
      -- (and its `size`: on the HD frame only, the stand-in keeps its layout)
      local mul = (tonumber(isBack and all.back or all.front) or 1) * sizeOf(dex)
      local dx = tonumber(isBack and own.back_dx or own.front_dx) or 0
      local dy = tonumber(isBack and own.back_dy or own.front_dy) or 0
      -- (the HD frame's feet, where gen3-hd-sprites draws them)
      if isBack then feetRows[canvas] = ly + dy end
      local k = 1
      if not isBack then
        local persp = realismCfg.on == false and 1 or (tonumber(realismCfg.front) or 1)
        k = (tonumber(own.front) or 1) * real * persp
      end
      hd.tag(canvas, {
        texture = img, quad = quad,
        -- (mirrored: the stand-in canvas is too, so its pivot is on the other side of the box)
        lowPivot = { (mirror and PIC_BOX - lx or lx) + dx, ly + dy },
        pivot = { (lx - ox) / ls, (ly - oy) / ls },
        scale = ls * k * mul,
        flip = mirror or nil,
        -- the first row of art over the whole animation: gen3-hd-sprites' Battle Fit pulls the
        -- camera back to fit the art, not the frame's empty margin above it
        top = tonumber(cell.uy0),
        -- whose Pokemon this is; its resting body box (frame px): a back's Battle Fit keeps
        -- mostly out from under the HP boxes and the text box, and either side's is what
        -- WoobleView's minimum size measures (a flier's animation spans far more than itself)
        side = isBack and "player" or "enemy",
        body = cell.cx0 and { cell.cx0, cell.cy0, cell.cx1, cell.cy1 } or nil,
        -- the art's box over the whole animation (frame px) and its height (metres: tagHeight):
        -- WoobleView's Battle Fit fills the taller battler's room with its art, the other by height
        -- (grown by a hand-set `size`, so Battle Fit draws it at that share: fitArt). A frontal
        -- pic is the front art, so its height is the front's.
        art = fitArt(dex, cell, (lx - ox) / ls, (ly - oy) / ls),
        height = tagHeight(dex, cell, isBack and not frontal),
      })
    elseif dexHd then
      -- the Pokedex and the summary: the whole frame at window resolution, fitted to the box exactly as the
      -- plain pic above is (whose canvas stays the stand-in): the art's bottom-centre on the box's
      -- (Atlas.boxLayout)
      local spec = {
        texture = img, quad = quad,
        lowPivot = { PIC_BOX / 2, PIC_BOX },
        pivot = { fs / 2, tonumber(cell.uy1) or fs },
        scale = (Atlas.boxLayout(cell)),
      }
      dexHd.tag(canvas, spec)
      self.dexSpecs[canvas] = spec
    elseif xmin ~= 0 or xmax ~= PIC_BOX or ymin ~= 0 or ymax ~= PIC_BOX then
      local px = PIC_BOX / 2 - xmin
      pivots[canvas] = { mirror and cw - px or px, PIC_BOX / 2 - ymin }
    end
    if battle and not isBack and not hd and wrapState then
      -- the ground: the box row the cart's own pic of it ends on, or the art's bottom if lower
      local full = PIC_BOX - 8 * math.floor((tonumber(Atlas.frontY[dex]) or 0) / 8)
      faints[canvas] = { oy + ls * (tonumber(cell.uy0) or 0) - ymin,
        math.max(full, oy + ls * (tonumber(cell.uy1) or fs)) - ymin, full }
    end
    remember(key, canvas)
    return canvas
  end

  --- A species' own record in the index (its dex, height, `fl` floats, `pm` its shadow ...).
  function self.info(key)
    local rec = bySlot[tonumber(key)]
    return rec and rec.cells or nil
  end

  -- The pack's contact shadows (assets/shadow/1..3.png: small, medium, large), each with the
  -- box of its opaque pixels. Loaded once; false when one cannot be.
  local shadows = {}
  local function shadowArt(n)
    local hit = shadows[n]
    if hit ~= nil then return hit or nil end
    shadows[n] = false
    local ok, data = pcall(love.image.newImageData, mod.path .. "/assets/shadow/" .. n .. ".png")
    if not (ok and data) then return nil end
    local w, h = data:getDimensions()
    local x0, y0, x1, y1 = w, h, -1, -1
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local _, _, _, a = data:getPixel(x, y)
        if a > 0 then
          if x < x0 then x0 = x end
          if x > x1 then x1 = x end
          if y < y0 then y0 = y end
          if y > y1 then y1 = y end
        end
      end
    end
    if x1 < x0 then return nil end
    local okI, img = pcall(love.graphics.newImage, data)
    if not okI then return nil end
    img:setFilter("nearest", "nearest")
    shadows[n] = { image = img, quad = love.graphics.newQuad(x0, y0, x1 - x0 + 1, y1 - y0 + 1, w, h),
                   cw = x1 - x0 + 1, ch = y1 - y0 + 1 }
    return shadows[n]
  end

  local FLOAT_LIFT, FLOAT_LIFT_MIN = 0.35, 2        -- a floater's lift: share of its height, px
  local PACK_FRONT, PACK_BACK = 2, 3                -- the pack's own render scale (`pm`'s units)
  local SHADOW_W = { base = 0.55, step = 0.10, neg = 0.05, min = 0.15, max = 1 }

  -- The Game Boy's four shades, by brightness: Gen 1's colour pass recolours a pic by its
  -- shade (the red channel: above 0.83, 0.5, 0.17), so full-colour art it does not keep as it
  -- is would come out in blotches. Drawn through this, the art is the cart's kind of pic, and
  -- the pass colours it with the species' palette as it does the game's own.
  local shadesShader = nil
  function self.shadesShader()
    if shadesShader == nil then
      shadesShader = false
      if love.graphics.newShader then
        local ok, sh = pcall(love.graphics.newShader, [[
          vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec4 p = Texel(tex, tc) * color;
            float y = dot(p.rgb, vec3(0.299, 0.587, 0.114));
            float q = y > 0.75 ? 1.0 : (y > 0.5 ? 0.6667 : (y > 0.25 ? 0.3333 : 0.0));
            return vec4(q, q, q, p.a);
          }
        ]])
        if ok then shadesShader = sh end
      end
    end
    return shadesShader or nil
  end

  -- A picture on its way in or out of a Ball, or evolving: `amount` of a colour over it, and its
  -- pixels in blocks (HeartGold / SoulSilver bake both into the picture). nil when it cannot be made.
  local tintShader = nil
  local function tint()
    if tintShader == nil then
      tintShader = false
      local ok, sh = pcall(love.graphics.newShader, [[
        extern vec4 tone;    // the colour, and how much of it
        extern vec4 grid;    // the frame's corner in the texture (px), the block's size (px), 0
        extern vec2 size;    // the texture, px
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
          if (grid.z > 1.0) {
            vec2 p = tc * size - grid.xy;
            tc = (grid.xy + floor(p / grid.z) * grid.z + 0.5) / size;
          }
          vec4 p = Texel(tex, tc);
          return vec4(mix(p.rgb, tone.rgb, tone.a), p.a) * color;
        }
      ]])
      if ok then tintShader = sh end
    end
    return tintShader or nil
  end

  --- Frame `f` of a cell stood in a square box by its feet (HeartGold / SoulSilver's 80 px
  --- pictures: src/gen4.lua): its resting feet on box row `opts.feet`, centred.
  ---   opts.box      the box's side, px
  ---   opts.wide     a battle's: at its own size, on a canvas that reaches past the box as far as
  ---                 its animation does; the draw wrap makes it stand in for the box. Shrunk only
  ---                 if its resting body is taller than `opts.room` rows. Otherwise it is kept
  ---                 inside the box, shrunk to fit.
  ---   opts.spill    ...but its animation may reach this many px past each edge (its resting body
  ---                 stays inside), on a canvas that stands in for the box the same way
  ---   opts.ground   the box row it sinks into when it faints
  ---   opts.fade, opts.color   0 .. 16 of a DS colour (5 bits each) over it
  ---   opts.mosaic   blocks of twice that many px
  --- Shrunk art keeps every one of its pixels: its canvas is finer (dpiscale 1 / the size), the same
  --- in units. (At 1 the rows and columns that did not fit were dropped: Lugia's wing lines broke.)
  --- nil when the atlas has no such frame or a canvas cannot be made.
  function self.standFrame(key, variant, f, opts)
    fresh()
    local cell = self.cell(key, variant)
    if not cell then return nil end
    local isBack = variant == "back" or variant == "back_shiny"
    local box, wide = opts.box, opts.wide and installDrawWrap() or false
    local spill = not wide and opts.spill and installDrawWrap() and opts.spill or 0
    local fade = math.max(0, math.min(16, tonumber(opts.fade) or 0))
    local color = fade > 0 and tonumber(opts.color) or 0
    local mosaic = math.max(0, tonumber(opts.mosaic) or 0)
    local ckey = string.format("stand:%s:%s:%d:%d:%g:%s%d:%g:%g:%d:%d", tostring(key), variant, f, box, opts.feet,
      wide and "w" or "", spill, opts.room or 0, fade, color, mosaic)
    local hit = self.frames[ckey]
    if hit then
      touch(ckey)
      return hit
    end
    local img, qx, qy = frameSource(variant, cell, f)
    if not img then return nil end
    local fs = cell.fs
    local x0, y0 = tonumber(cell.ux0) or 0, tonumber(cell.uy0) or 0
    local x1, y1 = tonumber(cell.ux1) or fs, tonumber(cell.uy1) or fs
    local feet = tonumber(isBack and cell.bfr or not isBack and cell.ffr) or y1
    -- (a back on its body's middle, a front on its frame's: as FireRed to Emerald)
    local mid = isBack and ((cell.cx0 or 0) + (cell.cx1 or fs)) / 2 or fs / 2
    local s, ox, oy
    if wide then
      local tall = feet - (tonumber(cell.cy0) or y0)
      s = opts.room and tall > opts.room and opts.room / tall or 1
      ox, oy = math.floor(box / 2 - s * mid + 0.5), math.floor(opts.feet - s * feet + 0.5)
    else
      -- the whole animation inside the box and `spill`, the resting body inside the box
      local room = box + 2 * spill
      s = math.min(1, room / math.max(1, x1 - x0), room / math.max(1, y1 - y0))
      if spill > 0 then
        s = math.min(s, box / math.max(1, (cell.cx1 or x1) - (cell.cx0 or x0)),
          box / math.max(1, (cell.cy1 or y1) - (cell.cy0 or y0)))
      end
      ox, oy = math.floor(box / 2 - s * mid + 0.5), math.floor(opts.feet - s * feet + 0.5)
      ox = math.max(-spill - s * x0, math.min(box + spill - s * x1, ox))
      oy = math.max(-spill - s * y0, math.min(box + spill - s * y1, oy))
    end
    local xmin, xmax, ymin, ymax = 0, box, 0, box
    if wide or spill > 0 then
      local m = wide and BACK_WIDE_MAX or spill
      xmin = math.max(-m, math.min(0, math.floor(ox + s * x0)))
      xmax = math.min(box + m, math.max(box, math.ceil(ox + s * x1)))
      ymin = math.max(-m, math.min(0, math.floor(oy + s * y0)))
      ymax = math.min(box + m, math.max(box, math.ceil(oy + s * y1)))
    end
    local cw, ch = xmax - xmin, ymax - ymin
    -- (a battle's picture is asked for again every frame: a dropped canvas of its size is used again)
    local dpi = s < 1 and 1 / s or 1
    local shape = wide and string.format("stand:%d:%d:%g", cw, ch, dpi) or nil
    local canvas = shape and spareFor(shape)
    if not canvas then
      local okC, made = pcall(love.graphics.newCanvas, cw, ch, { dpiscale = dpi })
      if not okC then
        warnCanvas("standFrame", made)
        return nil
      end
      canvas = made
      canvas:setFilter("nearest", "nearest")
      if shape then shapeOf[canvas] = shape end
    end
    -- one art pixel on one of the canvas's, exactly (its size in pixels is rounded, so its own scale
    -- is not quite `dpi`)
    local px, py, sx, sy = ox - xmin, oy - ymin, s, s
    if dpi > 1 then
      local pw, ph = canvas:getPixelDimensions()
      sx, sy = cw / pw, ch / ph
      px, py = math.floor(px / sx + 0.5) * sx, math.floor(py / sy + 0.5) * sy
    end
    local iw, ih = img:getDimensions()
    local quad = love.graphics.newQuad(qx, qy, fs, fs, iw, ih)
    local fmin, fmag = img:getFilter()
    img:setFilter("nearest", "nearest")
    drawClean(function()
      local G = love.graphics
      G.setCanvas(canvas)
      G.clear(0, 0, 0, 0)
      local sh = (fade > 0 or mosaic > 0) and tint() or nil
      if sh then
        sh:send("tone", { color % 32 / 31, math.floor(color / 32) % 32 / 31, math.floor(color / 1024) % 32 / 31, fade / 16 })
        sh:send("grid", { qx, qy, 2 * mosaic, 0 })
        sh:send("size", { iw, ih })
        G.setShader(sh)
      end
      G.draw(img, quad, px, py, 0, sx, sy)
    end)
    img:setFilter(fmin, fmag)
    noteRest(canvas, cell, isBack, ox - xmin, oy - ymin, s, cw, false)
    boxes[canvas] = (wide or cw ~= box or ch ~= box) and { size = box, x = -xmin, y = -ymin,
      sink = wide and opts.ground and { oy + s * y0 - ymin, math.max(opts.ground, oy + s * y1) - ymin, opts.ground } or nil } or nil
    remember(ckey, canvas)
    return canvas
  end

  --- Frame `f` of a cell fitted to a bw x bh box, for the games whose screens draw a pic as a
  --- plain image of the box's size (Gen 1 / 2): none of Gen 3's placement data is used. The
  --- art's union over the whole animation (ux0..uy1) is what is placed, so the Pokemon stays
  --- still in its box while it animates: 1:1, shrunk only to fit, bottom-centred, and a floating
  --- species (`fl`) lifted by a share of its height.
  ---   opts.shadow   the pack's contact shadow behind it, on the box's bottom (a battle pic)
  ---   opts.mirror   flipped left to right
  ---   opts.dpi      the canvas's dpiscale (1: the game's own pixels)
  ---   opts.silhouette  all black (Gen 1's credits show each Pokemon as a silhouette)
  ---   opts.shades   in the Game Boy's four shades (shadesShader), for the game's colour pass
  ---   opts.hdSide   a battle pic in its own colours: "enemy" / "player". With WoobleView
  ---                 (gen3-hd-sprites) on for battles, the canvas is tagged so WoobleView draws
  ---                 the full frame at window resolution where the canvas is drawn (the canvas
  ---                 stays the stand-in it shows when it cannot). Not for a shaded frame or a
  ---                 silhouette (the tag has no shade of its own), and a mirrored one only
  ---                 where WoobleView has `features.flip`.
  ---   opts.hdDex    a Pokedex / summary pic: tagged the same way (no side) when WoobleView is
  ---                 on for its "dex" pass; a shaded one too where it has `features.shades`
  ---                 (the tag carries the shades shader). Not with the shadow or a silhouette.
  --- Nearest-neighbour throughout, as the game draws its own pics. nil when the atlas has no
  --- such frame or a canvas cannot be made.
  function self.boxFrame(key, variant, f, bw, bh, opts)
    fresh()
    opts = opts or {}
    local cell = self.cell(key, variant)
    if not cell then return nil end
    local info = self.info(key) or {}
    local isBack = variant == "back" or variant == "back_shiny"
    local shadowSize = type(info.pm) == "table" and tonumber(info.pm.sz) or 1
    local shadow = opts.shadow and shadowSize ~= 0
      and shadowArt(math.max(1, math.min(3, shadowSize))) or nil
    local mirror = opts.mirror and true or false
    local dpi = tonumber(opts.dpi) or 1
    local black = opts.silhouette and true or false
    local shades = not black and opts.shades and self.shadesShader() or nil
    -- WoobleView: a battle pic (hdSide) in its own colours, or a Pokedex / summary pic (hdDex),
    -- shaded too where WoobleView can draw through the shades shader (`features.shades`).
    -- Never a silhouette. (The shadow is in the stand-in only: a battle pic is tagged with it
    -- all the same, a Pokedex / summary pic is not)
    local hd, hdPass = nil, opts.hdSide and "battle" or opts.hdDex and "dex" or nil
    if hdPass and self.hd and not black and not (shadow and hdPass == "dex") then
      local okH, live = pcall(function()
        local feats = type(self.hd.features) == "table" and self.hd.features or {}
        if shades and not (hdPass == "dex" and feats.shades == true) then return false end
        if opts.shades and not shades then return false end
        -- (a mirrored frame only where WoobleView can mirror it: its `flip` spec field)
        return (self.hd.isActive == nil or self.hd.isActive()) and self.hd.enabled(hdPass)
          and (not mirror or feats.flip == true)
      end)
      if okH and live then hd = self.hd end
    end
    local ckey = string.format("box:%s:%s:%d:%dx%d:%g:%s%s%s%s%s", tostring(key), variant, f, bw, bh, dpi,
      shadow and "s" or "", mirror and "m" or "", black and "k" or "", shades and "g" or "",
      hd and (opts.hdSide and ":hd:" .. opts.hdSide or ":dex") or "")
    local hit = self.frames[ckey]
    if hit then
      touch(ckey)
      return hit
    end
    local img, qx, qy = frameSource(variant, cell, f)
    if not img then return nil end
    local fs = cell.fs
    local x0, y0, x1, y1 = 0, 0, fs, fs
    if cell.ux0 then x0, y0, x1, y1 = cell.ux0, cell.uy0, cell.ux1, cell.uy1 end
    local cw, ch = math.max(1, x1 - x0), math.max(1, y1 - y0)
    -- the size: 1:1 when it fits (never larger), else shrunk to fit
    local s = math.min(1, bw / cw, bh / ch)
    local dw, dh = math.max(1, math.floor(cw * s + 0.5)), math.max(1, math.floor(ch * s + 0.5))
    -- the place: bottom-centred, lifted off the bottom when it floats (`fl` is true, or the
    -- species' own share of its height: tools/build_atlas.py FLOAT_LIFTS); kept inside the box
    local lift = 0
    if info.fl then
      local share = type(info.fl) == "number" and info.fl or FLOAT_LIFT
      lift = math.max(FLOAT_LIFT_MIN, math.floor(ch * share + 0.5))
    end
    local ox = math.floor((bw - dw) / 2)
    local oy = math.floor(bh - dh - lift * s)
    ox = math.max(0, math.min(bw - dw, ox))
    oy = math.max(0, math.min(bh - dh, oy))
    -- (always a new canvas, never a dropped one rendered into again: Gen 1 / 2's battle mods
    -- know a pic by its image - Battle Art caches what it reads back from one and keeps the
    -- battler's last one to put back - so a canvas that took another frame showed the frame it
    -- had held, often the last battle's Pokemon. Their battles are singles, which never fill
    -- the cache in one battle)
    local okC, canvas = pcall(love.graphics.newCanvas, bw, bh, { dpiscale = dpi })
    if not okC then
      warnCanvas("boxFrame", canvas)
      return nil
    end
    canvas:setFilter("nearest", "nearest")
    local quad = love.graphics.newQuad(qx, qy, fs, fs, img:getDimensions())
    -- the page is sampled nearest for this draw only (it keeps its own filter for picFrame)
    local fmin, fmag = img:getFilter()
    img:setFilter("nearest", "nearest")
    -- the shadow, drawn first so the Pokemon is drawn over it: a share of its width (by the
    -- pack's ShadowSize), on the box's bottom, under its middle plus the pack's x offset
    local shadowAt
    if shadow and not black then
      local frac = shadowSize >= 1 and SHADOW_W.base + (shadowSize - 1) * SHADOW_W.step
        or SHADOW_W.base + shadowSize * SHADOW_W.neg
      frac = math.max(SHADOW_W.min, math.min(SHADOW_W.max, frac))
      local sW = math.max(3, math.floor(dw * frac + 0.5))
      local k = sW / shadow.cw
      local sH = math.max(1, math.floor(shadow.ch * k + 0.5))
      local d = isBack and PACK_BACK or PACK_FRONT
      local shX = (tonumber(type(info.pm) == "table" and info.pm.sx) or 0) * 2 / d * s
      shadowAt = { x = math.floor(ox + dw / 2 + shX - sW / 2 + 0.5), w = sW, h = sH, k = k }
    end
    drawClean(function()
      local G = love.graphics
      G.setCanvas(canvas)
      G.clear(0, 0, 0, 0)
      if mirror then
        G.translate(bw, 0)
        G.scale(-1, 1)
      end
      if shades then G.setShader(shades) end
      if shadowAt then
        G.draw(shadow.image, shadow.quad, shadowAt.x, bh - shadowAt.h, 0, shadowAt.k, shadowAt.k)
      end
      if black then G.setColor(0, 0, 0, 1) end
      G.draw(img, quad, ox - x0 * s, oy - y0 * s, 0, s, s)
    end)
    img:setFilter(fmin, fmag)
    if hd then
      -- anchored on the FEET (the resting pose's bottom row, `ffr` / `bfr`; a back's x is its
      -- body's centre), where they sit in the stand-in, in its own units (the box's px)
      local px, py
      if isBack then
        px, py = ((cell.cx0 or 0) + (cell.cx1 or fs)) / 2, tonumber(cell.bfr) or fs / 2
      else
        px, py = fs / 2, tonumber(cell.ffr) or fs
      end
      local bx, by = ox - x0 * s, oy - y0 * s
      local lx = bx + px * s
      -- a battle pic at its species' size, as on Gen 3 (hand-set, realism, perspective), about
      -- where the stand-in's feet are: not the box-fitted size, so a Diglett stays far smaller
      -- than a Typhlosion and a Lugia is not squeezed into the box (Battle Fit frames it). A
      -- Pokedex / summary pic keeps the box's size.
      local size, ndx, ndy = s, 0, 0
      if opts.hdSide then
        size, ndx, ndy = battleSize(key, cell, isBack)
        size = size * Atlas.GB_UNIT
      end
      local spec = {
        texture = img, quad = quad,
        pivot = { px, py },
        -- (a mirrored stand-in: its feet mirrored about the box; WoobleView mirrors the frame
        -- about its pivot)
        lowPivot = { (mirror and bw - lx or lx) + ndx, by + py * s + ndy },
        flip = mirror or nil,
        scale = size,
        -- (the four shades: WoobleView draws the frame through the same shader)
        shades = shades or nil,
      }
      if opts.hdSide then
        spec.top = tonumber(cell.uy0)
        spec.side = opts.hdSide
        spec.body = cell.cx0 and { cell.cx0, cell.cy0, cell.cx1, cell.cy1 } or nil
        spec.art = fitArt(key, cell, px, py)
        spec.height = tagHeight(key, cell, isBack)
        -- the shadow, which WoobleView would otherwise drop with the stand-in: in the frame's
        -- pixels from the feet (the pivot), so it keeps its place and share of the width at the
        -- species' size (where WoobleView draws one: `features.shadow`)
        local feats = type(hd.features) == "table" and hd.features or {}
        if shadowAt and feats.shadow == true and s > 0 then
          spec.shadow = { texture = shadow.image, quad = shadow.quad, w = shadowAt.w / s,
                          dx = (shadowAt.x + shadowAt.w / 2 - lx) / s,
                          dy = (bh - (by + py * s)) / s }
        end
      end
      pcall(hd.tag, canvas, spec)
    end
    -- the ground under it, a box row (Atlas.feetOf): the resting pose's feet, and for a floating
    -- species its lift below them, so it hovers over the ground
    local rest = tonumber(isBack and cell.bfr or not isBack and cell.ffr) or y1
    feetRows[canvas] = math.max(1, math.min(bh, oy + (rest - y0 + lift) * s))
    noteRest(canvas, cell, isBack, ox - x0 * s, oy - y0 * s, s, bw, mirror)
    remember(ckey, canvas)
    return canvas
  end

  -- The box of an icon frame's opaque pixels in its cell, { x, y, w, h } (cached), or nil when
  -- the page cannot be read: other mods crop a portrait from the icon by it.
  local iconData, iconBoxes = {}, {}
  function self.iconBox(key, f)
    local cell = self.cell(key, "icon")
    if not cell then return nil end
    local id = tostring(key) .. ":" .. tostring(f)
    if iconBoxes[id] ~= nil then return iconBoxes[id] or nil end
    iconBoxes[id] = false
    local data = iconData[cell.page]
    if data == nil then
      local ok, d = pcall(love.image.newImageData,
        mod.path .. "/assets/atlas/party_icons_" .. tostring(cell.page) .. ".png")
      data = ok and d or false
      iconData[cell.page] = data
    end
    if not data then return nil end
    local size = cell.cell or 32
    local cx, cy = cell.x + (f or 0) * size, cell.y
    local x0, y0, x1, y1 = size, size, -1, -1
    for y = 0, size - 1 do
      for x = 0, size - 1 do
        local _, _, _, a = data:getPixel(cx + x, cy + y)
        if a > 0 then
          if x < x0 then x0 = x end
          if x > x1 then x1 = x end
          if y < y0 then y0 = y end
          if y > y1 then y1 = y end
        end
      end
    end
    if x1 < x0 then return nil end
    iconBoxes[id] = { x = x0, y = y0, w = x1 - x0 + 1, h = y1 - y0 + 1 }
    return iconBoxes[id]
  end

  -- The engine's icon entry for an atlas icon cell: two frames side by side in
  -- the icon page, each a cell x cell quad.
  local function iconEntry(cell)
    local img = page(string.format("party_icons_%d", cell.page))
    if not img then return nil end
    local w, h = img:getDimensions()
    local size = cell.cell or 32
    local quads = {}
    for f = 0, (cell.frames or 2) - 1 do
      quads[f] = love.graphics.newQuad(cell.x + f * size, cell.y, size, size, w, h)
    end
    return { image = img, w = size, h = size, sheetH = h,
             frames = cell.frames or 2, quads = quads }
  end

  -- The icon entry for a species slot, cached per slot.
  function self.icon(dex)
    dex = tonumber(dex)
    if self.icons[dex] ~= nil then return self.icons[dex] or nil end
    local cell = self.cell(dex, "icon")
    local entry = cell and iconEntry(cell)
    if not entry then self.icons[dex] = false return nil end
    self.icons[dex] = entry
    return entry
  end

  -- The Ruby/Sapphire/Emerald Pokedex builds an entry's pic ONCE (when the page opens) and
  -- keeps that image, so a pic for one frame would stand still. It gets a "live" canvas
  -- instead, redrawn with the current frame each time the screen draws (refreshLive, from the
  -- hooks' wrap of the screen's draw): the cart's two-frame front pic, or for a species without
  -- one the battle sheet (whose gen3-hd-sprites tag then follows the frame). The wheel's
  -- sprites are live too: opening an entry slides the wheel's sprite over and keeps its image.
  -- The last LIVE_CAP asked for are kept.
  local LIVE_CAP = 24          -- a FORMS page shows up to 9 at once (Alcremie)
  self.dexSpecs = setmetatable({}, { __mode = "k" })   -- frame canvas -> its Pokedex HD spec
  self.live, self.liveOrder = {}, {}

  -- The game's own front pic for a Gen 1-3 slot: function(key, f, personality) -> frame f's
  -- 64x64 image, or nil (not a Gen 1-3 slot, or no such frame). Set by the hooks: these pics
  -- are not packed, the game already has them.
  self.cartFrame = nil

  -- The cart's front pic: frame f (0 or 1) as a 64x64 image, or nil when the species has none.
  -- #387+ come from dex_fronts_<n>.png (pokeemerald-expansion), cached two per species;
  -- Gen 1-3 from cartFrame (the game caches its own).
  self.dexPics = {}
  function self.dexPic(key, f, personality)
    fresh()
    local c = self.cell(key, "dexpic")
    if not c and self.cartFrame then
      local ok, img = pcall(self.cartFrame, key, f, personality)
      if ok and img then return img end
    end
    local id = tostring(key) .. ":" .. f
    local hit = self.dexPics[id]
    if hit ~= nil then return hit or nil end
    local img = c and page(string.format("dex_fronts_%d", c.page))
    local ok, canvas = false, nil
    if img then ok, canvas = pcall(love.graphics.newCanvas, PIC_BOX, PIC_BOX) end
    if not (img and ok) then self.dexPics[id] = false return nil end
    canvas:setFilter("nearest", "nearest")
    local w, h = img:getDimensions()
    local quad = love.graphics.newQuad(c.x + f * PIC_BOX, c.y, PIC_BOX, PIC_BOX, w, h)
    drawClean(function()
      love.graphics.setCanvas(canvas)
      love.graphics.clear(0, 0, 0, 0)
      love.graphics.draw(img, quad, 0, 0)
    end)
    self.dexPics[id] = canvas
    return canvas
  end

  -- function() -> true while the cart pics hold their first frame (the RSE Pokedex wheel: its
  -- sprites become the entry's when one opens, so they are live, but still until then). Set by
  -- the hooks.
  self.holdLive = nil

  local function refresh(rec)
    if rec.dex then
      -- the cart pic: its two frames in turn (never HD: it is 64x64 already)
      local f = math.floor(love.timer.getTime() / DEX_FRAME_TIME) % 2
      -- (ANIMATE off holds the pack's own two-frame pic; the cart's is the game's, left alone)
      if (self.holdLive and self.holdLive()) or (still() and self.cell(rec.key, "dexpic")) then f = 0 end
      if f == rec.f then return end
      local src = self.dexPic(rec.key, f, rec.personality) or self.dexPic(rec.key, 0, rec.personality)
      if not src then return end
      drawClean(function()
        love.graphics.setCanvas(rec.canvas)
        love.graphics.clear(0, 0, 0, 0)
        love.graphics.draw(src, 0, 0)
      end)
      rec.f = f
      return
    end
    local f = self.frameIndex(rec.cell)
    local hdOn = self.hd and self.hd.enabled("dex") and true or false
    if f == rec.f and hdOn == rec.hdOn then return end
    local src = self.picFrame(rec.key, rec.variant, rec.cell, f, false, "dex")
    if not src then return end
    drawClean(function()
      love.graphics.setCanvas(rec.canvas)
      love.graphics.clear(0, 0, 0, 0)
      love.graphics.draw(src, 0, 0)
    end)
    rec.f, rec.hdOn = f, hdOn
    if self.hd then
      local spec = self.dexSpecs[src]
      if spec then self.hd.tag(rec.canvas, spec) elseif self.hd.untag then self.hd.untag(rec.canvas) end
    end
  end

  --- A live pic for an RSE Pokedex entry: the cart's two-frame front pic when the species has
  --- one (`variant` is then ignored: the Pokedex never shows a shiny), else the battle sheet.
  --- `personality`: handed to the game's own pic (Spinda's spots), one live canvas each.
  function self.livePic(key, variant, cell, personality)
    fresh()
    local dex = self.dexPic(key, 0, personality) ~= nil
    local id = tostring(key) .. ":" .. (dex and ("dexpic:" .. tostring(personality or 0)) or variant)
    local rec = self.live[id]
    if not rec then
      local ok, c
      if dex then
        ok, c = pcall(love.graphics.newCanvas, PIC_BOX, PIC_BOX)
      else
        ok, c = pcall(love.graphics.newCanvas, PIC_BOX, PIC_BOX, { dpiscale = PIC_SCALE })
      end
      if not ok then return nil end
      c:setFilter("nearest", "nearest")
      rec = { canvas = c, key = key, variant = variant, cell = cell, dex = dex, personality = personality }
      self.live[id] = rec
      self.liveOrder[#self.liveOrder + 1] = id
      if #self.liveOrder > LIVE_CAP then self.live[table.remove(self.liveOrder, 1)] = nil end
    else
      -- asked for again: the last to be dropped (the wheel asks for each row as it scrolls in)
      for i, v in ipairs(self.liveOrder) do
        if v == id then table.remove(self.liveOrder, i) break end
      end
      self.liveOrder[#self.liveOrder + 1] = id
    end
    refresh(rec)
    return rec.canvas
  end

  function self.refreshLive()
    fresh()
    for _, rec in pairs(self.live) do refresh(rec) end
  end

  -- A 64x64 pic made of a species' party icon (its first frame at 2x, nearest), for screens that
  -- list many Pokemon (the RSE Pokedex wheel) and should not play the full animated sheet.
  -- Cached per slot; nil when the atlas has no icon for it.
  function self.iconPic(dex)
    fresh()
    dex = tonumber(dex)
    self.iconPics = self.iconPics or {}
    if self.iconPics[dex] ~= nil then return self.iconPics[dex] or nil end
    local entry = self.icon(dex)
    local ok, canvas = false, nil
    if entry then ok, canvas = pcall(love.graphics.newCanvas, PIC_BOX, PIC_BOX) end
    if not (entry and ok) then self.iconPics[dex] = false return nil end
    canvas:setFilter("nearest", "nearest")
    local k = PIC_BOX / entry.w
    drawClean(function()
      love.graphics.setCanvas(canvas)
      love.graphics.clear(0, 0, 0, 0)
      love.graphics.draw(entry.image, entry.quads[0], 0, 0, 0, k, k)
    end)
    self.iconPics[dex] = canvas
    return canvas
  end

  return self
end

return Atlas
