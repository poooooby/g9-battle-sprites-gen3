-- Headless check of Atlas.backLayout (src/atlas.lua): where a back pic's frame goes
-- in the 64x64 pic box. No LOVE needed. Run from the mod root:
--   luajit tests/atlas_layout_test.lua
local Atlas = dofile("src/atlas.lua")

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end
local function near(a, b) return math.abs(a - b) < 1e-9 end

-- every back is stood on its feet: the row `bfr` (else its box's bottom) on the feet line `bfl`
-- (else box row 67), centred on the creature

-- not wide (the draw wrap could not be installed): a giant is reduced only as far as needed to
-- keep a useful share in view, anything else is drawn at its own size
do
  local s, ox, oy = Atlas.backLayout({ fs = 94, cx0 = 7, cy0 = 15, cx1 = 90, cy1 = 85, bfr = 85, bfl = 67 })
  check(s == 1 and near(ox, 32 - 48.5) and near(oy, 67 - 85), "Abomasnow: full size, centred, on its feet")
  local giant = Atlas.backLayout({ fs = 182, cx0 = 0, cy0 = 0, cx1 = 182, cy1 = 182 })
  check(giant < 1, "a giant is reduced (s = " .. giant .. ")")
  check(64 / (182 * giant) >= 0.7 - 1e-9, "...but still shows at least 70% of its width")
  local tall = Atlas.backLayout({ fs = 160, cx0 = 60, cy0 = 0, cx1 = 100, cy1 = 160 })
  check(near(tall, 64 / (0.5 * 160)), "a tall, narrow one is limited by its height share (s = " .. tall .. ")")
end

-- a cell with no feet line or box: the standard line, the whole frame as the creature
do
  local s, ox, oy = Atlas.backLayout({ fs = 80 }, true)
  check(s == 1 and near(ox, -8) and near(oy, 67 - 80), "no feet line, no box: the frame's bottom on row 67")
end

-- ------- wide mode: the canvas grows to hold the whole creature, never shrunk
do
  -- Noivern (160x107 box in a 182 frame): 160 px of wing, centred, spills past both sides
  local s, ox, oy, xmin, xmax = Atlas.backLayout({ fs = 182, cx0 = 11, cy0 = 38, cx1 = 171, cy1 = 145 }, true)
  check(s == 1, "wide: a giant is not shrunk at all")
  check(xmin < 0 and xmax > 64, "wide: the canvas extends past both sides of the box (" .. xmin .. " .. " .. xmax .. ")")
  check(near(ox + 11, xmin) or ox + 11 >= xmin, "wide: the creature's left edge is inside the canvas")
  check(ox + 171 <= xmax + 1e-9, "wide: ...and so is its right edge")
  check(near(oy, 67 - 145), "wide: on its feet")
  -- Abomasnow (x 7-90): a little past the box
  local _, _, _, ax0, ax1 = Atlas.backLayout({ fs = 94, cx0 = 7, cy0 = 15, cx1 = 90, cy1 = 85 }, true)
  check(ax0 == -10 and ax1 == 74, "wide: Abomasnow gets the 10px it needs each side (" .. ax0 .. " .. " .. ax1 .. ")")
  -- a small creature keeps the plain box
  local _, _, _, sx0, sx1 = Atlas.backLayout({ fs = 60, cx0 = 10, cy0 = 12, cx1 = 50, cy1 = 48 }, true)
  check(sx0 == 0 and sx1 == 64, "wide: a creature that fits keeps the 64px canvas")
  -- the canvas never grows without limit
  local _, _, _, wx0, wx1 = Atlas.backLayout({ fs = 600, cx0 = 0, cy0 = 0, cx1 = 600, cy1 = 300 }, true)
  check(wx0 >= -96 and wx1 <= 160, "wide: capped at 96px past the box each side (" .. wx0 .. " .. " .. wx1 .. ")")
  -- not wide: always the plain box
  local _, _, _, nx0, nx1 = Atlas.backLayout({ fs = 182, cx0 = 11, cy0 = 38, cx1 = 171, cy1 = 145 }, false)
  check(nx0 == 0 and nx1 == 64, "not wide: the canvas stays 64px")
end

-- ------- wide mode: a head that swings above its typical pose is not cut off either
do
  -- Blacephalon: typical pose x 38-100, y 69-144; over the animation x 29-114, y 0-144
  local cell = { fs = 144, cx0 = 38, cy0 = 69, cx1 = 100, cy1 = 144, ux0 = 29, uy0 = 0, ux1 = 114, uy1 = 144,
                 bfr = 144, bfl = 67 }
  local s, ox, oy, xmin, xmax, ymin, ymax = Atlas.backLayout(cell, true)
  check(s == 1, "tall: not shrunk")
  check(near(oy, 67 - 144), "tall: anchored on its feet (oy = " .. oy .. ")")
  check(ymin == 67 - 144, "tall: the canvas reaches up to where the head swings (ymin = " .. ymin .. ")")
  check(ymax == 67, "tall: ...and down to the feet, past the box (ymax = " .. ymax .. ")")
  check(xmin <= ox + 29 and xmax >= ox + 114, "tall: and holds the animation's full width")
  -- the vertical extent is capped too
  local _, _, _, _, _, tmin, tmax = Atlas.backLayout({ fs = 600, cx0 = 0, cy0 = 300, cx1 = 64, cy1 = 600, ux0 = 0, uy0 = 0, ux1 = 64, uy1 = 600 }, true)
  check(tmin >= -96 and tmax <= 160, "tall: capped at 96px past the box (" .. tmin .. " .. " .. tmax .. ")")
  -- not wide: the box
  local _, _, _, _, _, nmin, nmax = Atlas.backLayout(cell, false)
  check(nmin == 0 and nmax == 64, "not wide: the canvas stays the box")
end

-- ------- front pics in battle: the whole frame at 1:1, bottom-centred, nothing shrunk or cut
do
  -- a 100px frame: same anchor as the fit layout (bottom on the box bottom, centred), no scaling
  local s, ox, oy, xmin, xmax, ymin, ymax = Atlas.frontLayout({ fs = 100 })
  check(s == 1, "front: not shrunk")
  check(near(ox, -18) and near(oy, -36), "front: bottom-centred on the box (ox = " .. ox .. ", oy = " .. oy .. ")")
  check(xmin == -18 and xmax == 82, "front: the canvas holds the frame's full width (" .. xmin .. " .. " .. xmax .. ")")
  check(ymin == -36 and ymax == 64, "front: ...and full height, ending at the box bottom (" .. ymin .. " .. " .. ymax .. ")")
  -- a frame that fits the box keeps the plain box
  local _, ox2, oy2, x0, x1, y0, y1 = Atlas.frontLayout({ fs = 48 })
  check(near(ox2, 8) and near(oy2, 16) and x0 == 0 and x1 == 64 and y0 == 0 and y1 == 64, "front: a small frame stays in the 64px box")
  -- capped, not unbounded
  local _, _, _, cx0, cx1, cy0 = Atlas.frontLayout({ fs = 600 })
  check(cx0 >= -96 and cx1 <= 160 and cy0 >= -96, "front: capped at 96px past the box")
end

-- ------- a front pic dropped below its frame's bottom edge (`fy`)
do
  local s, ox, oy, xmin, xmax, ymin, ymax = Atlas.frontLayout({ fs = 100, fy = 20 })
  check(s == 1 and near(oy, -36 + 20), "front drop: 20px lower than the plain layout (oy = " .. oy .. ")")
  check(ymin == -16 and ymax == 84, "front drop: the canvas holds the frame in its new place (" .. ymin .. " .. " .. ymax .. ")")
  local _, _, oy0, _, _, y0, y1 = Atlas.frontLayout({ fs = 100 })
  check(near(oy0, -36) and y0 == -36 and y1 == 64, "front drop: no `fy` is the plain layout")
end

-- ------- the draw wrap swaps the engine's (32, 32) origin for a wide canvas's own pivot
do
  local calls = {}
  love = { graphics = { draw = function(...) calls[#calls + 1] = { ... } end } }
  check(Atlas._installDrawWrap() == true, "the wrap installs over love.graphics.draw")
  check(Atlas._installDrawWrap() == true, "...and a second call is a no-op (still installed once)")
  local wide, plain = {}, {}
  Atlas._pivots[wide] = { 80, 32 }

  love.graphics.draw(wide, 100, 90, 0, 1, 1, 32, 32)
  local c = calls[#calls]
  check(c[7] == 80 and c[8] == 32, "a wide canvas drawn with origin (32, 32) gets its own pivot (" .. tostring(c[7]) .. ", " .. tostring(c[8]) .. ")")
  check(c[2] == 100 and c[3] == 90 and c[6] == 1, "...and its position and scale are untouched")

  love.graphics.draw(wide, 100, 90, 0, 1, 1, 5, 6)
  c = calls[#calls]
  check(c[7] == 5 and c[8] == 6, "a wide canvas drawn with any other origin is left alone")

  love.graphics.draw(plain, 100, 90, 0, 1, 1, 32, 32)
  c = calls[#calls]
  check(c[7] == 32 and c[8] == 32, "any other image keeps its origin")

  love.graphics.draw(wide, "quad", 100, 90, 0, 1, 1, 32, 32)
  c = calls[#calls]
  check(c[8] == 32 and c[9] == 32, "the quad form is passed through unchanged")

  -- the engine's faint: the box's top rows through a quad of a 64x64 image
  local function quad(x, y, w, h)
    local q = { v = { x, y, w, h } }
    function q:getViewport() return self.v[1], self.v[2], self.v[3], self.v[4] end
    function q:setViewport(...) self.v = { ... } end
    return q
  end
  love.graphics.newQuad = quad
  local tall = { getDimensions = function() return 102, 100 end }
  Atlas._pivots[tall] = { 51, 58 }
  Atlas._faints[tall] = { 2, 98, 64 }
  love.graphics.draw(tall, quad(0, 0, 64, 64), 100, 90, 0, 1, 1, 32, 32)
  c = calls[#calls]
  check(c[2].v[3] == 102 and c[2].v[4] == 98, "a faint starts with the whole of a bigger canvas, not squashed into the box")
  check(c[3] == 100 and c[4] == 90 and c[8] == 51 and c[9] == 58, "...on the canvas's own pivot, where it stood")
  love.graphics.draw(tall, quad(0, 0, 64, 32), 100, 122, 0, 1, 1, 32, 32)
  c = calls[#calls]
  check(c[2].v[4] == 50 and c[4] == 138, "half way, half of the art is in the ground")
  check(c[4] - 58 + c[2].v[4] == 90 - 58 + 98, "...and the ground it sinks into has not moved")
  love.graphics.draw(plain, quad(0, 0, 64, 32), 100, 90, 0, 1, 1, 32, 32)
  c = calls[#calls]
  check(c[2].v[3] == 64 and c[2].v[4] == 32 and c[8] == 32, "a faint of the game's own pic is left alone")
  local rows, down = Atlas.faintCut({ 20, 48, 48 }, 40)
  check(rows == 40 and down == 0, "art shorter than the box sinks at the game's own pace")

  love.graphics.draw(plain, 10, 20)
  c = calls[#calls]
  check(c[1] == plain and c[2] == 10 and c[3] == 20, "a short call (image, x, y) still works")
  love = nil
end

-- stood on its feet: the resting pose's bottom row (bfr) on the feet line (bfl), at 1:1
do
  local cell = { fs = 96, cx0 = 20, cy0 = 10, cx1 = 70, cy1 = 80, ux0 = 18, uy0 = 4, ux1 = 74, uy1 = 82,
                 bfr = 80, bfl = 67 }
  local s, ox, oy, _, _, ymin = Atlas.backLayout(cell, true)
  check(s == 1, "a back on its feet is drawn at its own size (s = " .. s .. ")")
  check(near(oy + 80, 67), "its feet row lands on the feet line (oy = " .. oy .. ")")
  check(near(ox, 32 - 45), "centred on the body (ox = " .. ox .. ")")
  check(ymin <= oy + 4, "the canvas reaches up to the animation's top (ymin = " .. ymin .. ")")
  local s2, _, oy2 = Atlas.backLayout(cell, true, 0.5)
  check(s2 == 0.5 and near(oy2 + 0.5 * 80, 67), "a size set by hand scales about the feet")
  Atlas.backShift = 4
  local _, _, oy3 = Atlas.backLayout(cell, true)
  check(near(oy3, oy + 4), "Ruby / Sapphire lower it 4 px (their pic sits 4 px higher)")
  Atlas.backShift = 0
end

-- each game's own per-species offsets, cancelled against FireRed's (the atlas is placed for
-- FireRed): Emerald's Pidgey hovers 16 px, its Bulbasaur sits 2 px higher, its backs differ too
do
  local frlg = { front = { [1] = 16, [16] = 13, [17] = 7 }, back = { [1] = 10, [16] = 8 }, elev = {} }
  local em = { front = { [1] = 14, [16] = 13, [17] = 11 }, back = { [1] = 10, [16] = 6 },
               elev = { [16] = 16 } }
  local d = Atlas.gameCoordShift(frlg, em)
  check(d.front[16] == 16, "Emerald's Pidgey is lowered by its 16 px hover (" .. tostring(d.front[16]) .. ")")
  check(d.front[1] == 2, "a smaller Emerald offset is made up (Bulbasaur +2, " .. tostring(d.front[1]) .. ")")
  check(d.front[17] == -4, "a larger one is taken back (Pidgeotto -4, " .. tostring(d.front[17]) .. ")")
  check(d.back[16] == 2 and d.back[1] == nil, "backs by their own offset; equal ones are left alone")
  check(next(Atlas.gameCoordShift(frlg, frlg).front) == nil, "FireRed itself: nothing moves")

  local cell = { fs = 48, fy = -18 }
  local _, _, oy0 = Atlas.frontLayout(cell)
  local _, _, oy1, _, _, ymin, ymax = Atlas.frontLayout(cell, 16)
  check(oy1 == oy0 + 16, "a front is lowered by its shift")
  check(ymin <= oy1 and ymax >= oy1 + 48, "... inside a canvas that still holds the whole frame")
  local back = { fs = 47, cx0 = 1, cy0 = 6, cx1 = 41, cy1 = 46, bfr = 46, bfl = 59 }
  local _, _, b0 = Atlas.backLayout(back, true)
  local _, _, b1 = Atlas.backLayout(back, true, nil, 2)
  check(b1 == b0 + 2, "a back is lowered by its shift")
end

-- off the battle screen (Atlas.boxLayout): fitted by the art, not the frame
do
  -- Torchic: a tight 46 px frame, the art 6-40 x 0-46: 1:1, as before
  local s, ox, oy = Atlas.boxLayout({ fs = 46, ux0 = 6, uy0 = 0, ux1 = 40, uy1 = 46 })
  check(s == 1 and near(ox, 9) and near(oy, 18), "a tight frame: 1:1 on the box bottom (" .. s .. ", " .. ox .. ", " .. oy .. ")")
  -- Browt: a 96 px frame, the art 27-68 x 26-70: 1:1 (was 2/3), the art's bottom on the box's
  s, ox, oy = Atlas.boxLayout({ fs = 96, ux0 = 27, uy0 = 26, ux1 = 68, uy1 = 70 })
  check(s == 1, "a small creature in a 96 px frame is not shrunk (s = " .. s .. ")")
  check(near(ox, 32 - 48), "...the frame's centre on the box's (ox = " .. ox .. ")")
  check(near(oy + 70 * s, 64), "...the art's bottom on the box's bottom (oy = " .. oy .. ")")
  check(near(oy + 26 * s, 20), "...its top inside the box")
  -- Charizard: the art 89 x 91 in a 91 px frame: shrunk to the box by its height
  s, ox, oy = Atlas.boxLayout({ fs = 91, ux0 = 1, uy0 = 0, ux1 = 90, uy1 = 91 })
  check(near(s, 64 / 91), "a big creature is shrunk to fit (s = " .. s .. ")")
  -- an art box off centre: the wider half decides, so nothing is cut at either side
  s, ox = Atlas.boxLayout({ fs = 96, ux0 = 0, uy0 = 40, ux1 = 60, uy1 = 80 })
  check(near(s, 64 / 96) and near(ox + 0 * s, 0), "an art box reaching the frame's edge is fitted by its wider half")
  -- no art box: the frame, as before
  s, ox, oy = Atlas.boxLayout({ fs = 96 })
  check(near(s, 64 / 96) and near(ox, 0) and near(oy, 0), "a cell with no art box is fitted by its frame")
end

print(string.format("%d/%d checks passed (atlas back layout)", passed, passed + failed))
if failed > 0 then os.exit(1) end
