-- Run from the mod root: luajit tests/dex_hd_test.lua
-- The Pokedex and summary pics with gen3-hd-sprites: a front pic off the battle screen is the
-- plain fit-to-box pic, tagged so the library draws the whole frame at window resolution, fitted
-- to the same box. Without the library, or with its Pokedex option off, nothing is tagged.
local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

-- a graphics fake that tracks the state a real draw would be affected by
local state = { scissor = nil, identity = true, canvas = "screen" }
local stack, draws = {}, {}
local function image() return { getDimensions = function() return 4096, 4096 end, setFilter = function() end } end
love = { graphics = {
  newImage = function() return image() end,
  newQuad = function() return {} end,
  newCanvas = function(w, h)
    return { getDimensions = function() return w, h end, setFilter = function() end, release = function() end }
  end,
  getCanvas = function() return state.canvas end,
  setCanvas = function(c) state.canvas = c or "screen" end,
  setScissor = function(x, y, w, h) state.scissor = x and { x, y, w, h } or nil end,
  getScissor = function() return state.scissor and unpack(state.scissor) end,
  origin = function() state.identity = true end,
  setShader = function() end, setBlendMode = function() end, setColor = function() end,
  clear = function() end,
  push = function(what)
    stack[#stack + 1] = { scissor = state.scissor, identity = state.identity, canvas = state.canvas }
  end,
  pop = function()
    local s = table.remove(stack)
    state.scissor, state.identity, state.canvas = s.scissor, s.identity, s.canvas
  end,
  draw = function()
    draws[#draws + 1] = { scissor = state.scissor, identity = state.identity, canvas = state.canvas }
  end,
}, timer = { getTime = function() return NOW or 0 end } }

local Atlas = dofile("src/atlas.lua")
local index = { species = {
  BIG = { dex = 387, slot = 451, front = { sheet = 0, start = 0, fs = 96, cols = 10, frames = 1, ox = 0, oy = 0 } },
  CART = { dex = 390, slot = 454, front = { sheet = 0, start = 0, fs = 96, cols = 10, frames = 4, ox = 0, oy = 0 },
    dexpic = { page = 0, x = 128, y = 0 } },
  MOVER = { dex = 389, slot = 453, front = { sheet = 0, start = 0, fs = 96, cols = 10, frames = 4, ox = 0, oy = 0 } },
  SMALL = { dex = 388, slot = 452, front = { sheet = 0, start = 0, fs = 48, cols = 10, frames = 1, ox = 0, oy = 0 } },
  ARTBOX = { dex = 391, slot = 455, front = { sheet = 0, start = 0, fs = 96, cols = 10, frames = 1, ox = 0, oy = 0,
                                               ux0 = 27, uy0 = 26, ux1 = 68, uy1 = 70 } },
  PIKACHU = { dex = 25, slot = 25, front = { sheet = 0, start = 0, fs = 96, cols = 10, frames = 4, ox = 0, oy = 0 } },
} }
local function newAtlas()
  return Atlas.new({ path = "x", log = { warn = function() end } },
    function(path) return path == "data/atlas_index.lua" and index or nil end)
end

-- a fake gen3-hd-sprites
local function fakeHd(on)
  local hd = { tags = {} }
  function hd.enabled(pass) return on[pass] == true end
  function hd.tag(image, spec) hd.tags[image] = spec end
  function hd.isActive() return true end
  return hd
end

do
  local atlas = newAtlas()
  local hd = fakeHd({ dex = true, battle = true })
  atlas.hd = hd
  local big = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false, "dex")
  local spec = hd.tags[big]
  check(spec ~= nil, "a Pokedex pic is tagged")
  check(spec and spec.quad ~= nil and spec.texture ~= nil, "...with the atlas page and its frame")
  check(spec and spec.pivot[1] == 48 and spec.pivot[2] == 96, "...standing on the frame's bottom-centre")
  check(spec and spec.lowPivot[1] == 32 and spec.lowPivot[2] == 64, "...on the box's bottom-centre")
  check(spec and math.abs(spec.scale - 64 / 96) < 1e-9, "...fitted to the box (" .. tostring(spec and spec.scale) .. ")")
  local small = atlas.picFrame(452, "front", atlas.cell(452, "front"), 0, false, "dex")
  check(hd.tags[small] and hd.tags[small].scale == 1, "a frame smaller than the box is not enlarged")
  local summary = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false, "summary")
  check(hd.tags[summary] and hd.tags[summary].scale == spec.scale, "a summary pic is tagged the same way")
  -- a frame with its art box (every cell the build writes): fitted by the art, its bottom on the box's
  local boxed = atlas.picFrame(455, "front", atlas.cell(455, "front"), 0, false, "dex")
  local bs = hd.tags[boxed]
  check(bs and bs.scale == 1, "a small creature in a 96 px frame is drawn 1:1 (" .. tostring(bs and bs.scale) .. ")")
  check(bs and bs.pivot[1] == 48 and bs.pivot[2] == 70, "...standing on its art's bottom-centre")
  local rse = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false)
  check(hd.tags[rse] ~= nil, "...and one asked for with no kind (Emerald's summary)")
  local battle = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, true)
  check(battle ~= big and hd.tags[battle] ~= spec, "the battle pic is its own canvas")
  check(atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false, "dex") == big, "the Pokedex pic is cached")
end

do
  local atlas = newAtlas()
  local hd = fakeHd({ battle = true })                -- the Pokedex option off
  atlas.hd = hd
  local c = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false, "dex")
  check(c ~= nil and next(hd.tags) == nil, "Pokedex HD off: the plain pic, nothing tagged")
end

do
  local atlas = newAtlas()                            -- no library
  local c = atlas.picFrame(451, "front", atlas.cell(451, "front"), 0, false, "dex")
  check(c ~= nil, "no library: the plain pic")
  -- newCanvas sizes are in DPI-scaled units: a pic reports the 64x64 box (more pixels behind it),
  -- else a host that fits it by its size (Kanto Gear's party) draws it a quarter size
  local w, h = c:getDimensions()
  check(w == 64 and h == 64, "a plain pic reports the 64x64 box (" .. w .. "x" .. h .. ")")
  local b = atlas.picFrame(452, "front", atlas.cell(452, "front"), 0, true)
  local bw, bh = b:getDimensions()
  check(bw == 64 and bh == 64, "a battle pic that fits the box reports it too (" .. bw .. "x" .. bh .. ")")
  local live = atlas.livePic(451, "front", atlas.cell(451, "front"))
  local lw = live and live:getDimensions()
  check(lw == 64, "a live Pokedex canvas reports the box (" .. tostring(lw) .. ")")
end

-- the RSE entry page keeps the image it is given: a live canvas that follows the frame
do
  local atlas = newAtlas()
  local hd = fakeHd({ dex = true })
  hd.untag = function(image) hd.tags[image] = nil end
  atlas.hd = hd
  NOW = 0
  local cell = atlas.cell(453, "front")
  local live = atlas.livePic(453, "front", cell)
  check(live ~= nil, "a live pic is made")
  local first = hd.tags[live]
  check(first ~= nil, "...tagged for Pokedex HD")
  check(atlas.livePic(453, "front", cell) == live, "...and the same canvas next time")
  NOW = 1 / 8 + 0.01                                  -- the next frame at 8 fps
  local n = #draws
  atlas.refreshLive()
  check(#draws > n, "a new frame is drawn into it")
  check(hd.tags[live] ~= nil and hd.tags[live] ~= first, "...and its tag follows the new frame")
  n = #draws
  atlas.refreshLive()
  check(#draws == n, "the same frame is not drawn again")
  NOW = nil
end

-- the cart's two-frame front pic, for the RSE Pokedex
do
  local atlas = newAtlas()
  local hd = fakeHd({ dex = true })
  hd.untag = function(image) hd.tags[image] = nil end
  atlas.hd = hd
  check(atlas.dexPic(453, 0) == nil, "no cart pic for a species without one")
  local still = atlas.dexPic(454, 0)
  check(still ~= nil and atlas.dexPic(454, 0) == still, "the cart pic's first frame, cached")
  check(atlas.dexPic(454, 1) ~= still, "its second frame is another canvas")
  NOW = 0
  local live = atlas.livePic(454, "front", atlas.cell(454, "front"))
  check(live ~= nil and hd.tags[live] == nil, "an entry with a cart pic is live, and not HD (it is 64x64 already)")
  local n = #draws
  NOW = 0.1
  atlas.refreshLive()
  check(#draws == n, "it holds its frame for half a second")
  NOW = 0.6
  atlas.refreshLive()
  check(#draws > n, "then shows the other frame")
  NOW = nil
end

-- Gen 1-3 are not packed: their cart pic is the game's own (cartFrame, set by the hooks)
do
  local atlas = newAtlas()
  local hd = fakeHd({ dex = true })
  hd.untag = function(image) hd.tags[image] = nil end
  atlas.hd = hd
  check(atlas.dexPic(25, 0) == nil, "no game pic source: no cart pic for a Gen 1-3 slot")
  local asked = {}
  local game = { [0] = { game = 0 }, [1] = { game = 1 } }
  atlas.cartFrame = function(key, f, personality)
    asked[#asked + 1] = personality
    return key == 25 and game[f] or nil
  end
  check(atlas.dexPic(25, 0, 7) == game[0] and asked[#asked] == 7, "the game's frame 0, with the personality")
  check(atlas.dexPic(25, 1) == game[1], "...and its frame 1")
  check(atlas.dexPic(454, 0) ~= game[0] and atlas.dexPic(454, 0) ~= nil, "a packed pic still comes from the page")
  NOW = 0
  local live = atlas.livePic(25, "front", atlas.cell(25, "front"), 7)
  check(live ~= nil and hd.tags[live] == nil, "a Gen 1-3 entry is live on the game's pic, not HD")
  check(atlas.livePic(25, "front", atlas.cell(25, "front"), 8) ~= live, "...one canvas per personality (Spinda)")
  local n = #draws
  NOW = 0.6
  atlas.refreshLive()
  check(#draws > n, "...and alternates its frames")
  NOW = nil
end

print(string.format("%d/%d checks passed (g9-battle-sprites-gen3 dex hd)", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
