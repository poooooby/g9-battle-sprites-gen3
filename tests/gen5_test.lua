-- Run from the mod root: luajit tests/gen5_test.lua
-- Black / White: the art of each species, form, shiny and female, where a picture stands, hovers and
-- dips, the still pictures, the options, what keeps the game's own, added species and the session end.
local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

local draws, pixels = {}, {}
local noop = function() end
local function image(w, h)
  return { getDimensions = function() return w or 4096, h or 4096 end, setFilter = noop, release = noop,
    getFilter = function() return "linear", "linear" end,
    newImageData = function()
      return { release = noop, getPixel = function(_, x, y) return 1, 1, 1, pixels[x .. "," .. y] and 1 or 0 end }
    end }
end
local function quad(x, y, w, h)
  local q = { v = { x, y, w, h } }
  function q:getViewport() return self.v[1], self.v[2], self.v[3], self.v[4] end
  function q:setViewport(...) self.v = { ... } end
  return q
end
love = { graphics = {
  newImage = function() return image() end, newQuad = quad, newCanvas = function(w, h) return image(w, h) end,
  newShader = function() return { send = noop } end,
  setCanvas = noop, clear = noop, push = noop, pop = noop, reset = noop, origin = noop, translate = noop,
  scale = noop, setScissor = noop, setShader = noop, setBlendMode = noop, setColor = noop,
  draw = function(...) draws[#draws + 1] = { ... } end,
}, timer = { getTime = function() return 0 end } }

local Atlas = dofile("src/atlas.lua")
local index = dofile("data/atlas_index.lua")
local atlas = Atlas.new({ path = "x", log = { warn = noop } },
  function(path) return path == "data/atlas_index.lua" and index or nil end)
local opts = {}
atlas.option = function(key) return opts[key] end
atlas.warn = function(message) check(false, message) end
local Gen5, DS = dofile("src/gen5.lua"), dofile("src/ds.lua")
package.loaded["src.core.game5.battle.Data"] = { formIndex = function(id, form)
  if id == 550 and form == 2 or (id == 585 or id == 586) and (form == 4 or form == 6) then return form / 2 end
  return form or 0
end }

-- ------- which art
local function named(id) return atlas.keyFor(id) end
local function keyOf(id, back) return Gen5.keyOf(DS, atlas, id, back) end
local missing = {}
for species = 1, 649 do
  if not (keyOf(species) and keyOf(species, true)) then missing[#missing + 1] = species end
end
check(#missing == 0, "every species of the game has art, both sides (" .. table.concat(missing, " ") .. ")")
for species, forms in pairs(Gen5.FORMS) do
  for form, id in pairs(forms) do
    check(named(id) and keyOf({ id = species, form = form }) == named(id), id .. " has art")
  end
end
check(keyOf({ id = 585, form = 4 }) == named("DEERLING_AUTUMN"), "an older record's form number")
check(keyOf({ id = 550, form = 1 }) == nil, "Blue-Striped Basculin keeps the game's own")
local k, v = keyOf({ id = 643, shiny = true }, true)
check(k == named("RESHIRAM") and v == "back_shiny", "a shiny back")
check(keyOf({ id = 592, gender = 1 }) == nil and keyOf({ id = 592, gender = 0 }) == named("FRILLISH"),
  "a female Frillish keeps the game's own")
check(keyOf(650) == nil and keyOf(651) == nil and keyOf({ id = 495, egg = true }) == nil and keyOf("boy") == nil,
  "so do Eggs and trainers")

-- ------- in the game's module
local OWN = { origin = 20, baseline = 40, height = 40, width = 40 }
local track = { { frame = { translate_y = 0 } } }
local inside = {}
local Art = { atlases = {} }
Art.__index = Art
function Art:pose() return OWN, "quad", track[1].frame, 0 end
function Art:actor() return { tracks = { [0] = track } } end
function Art:sprite(id, x, y, scale, time, back, bottom)
  inside[#inside + 1] = { self:pose(id, time, back) }
end
function Art:shadow(id, x, y, scale, time, back) inside[#inside + 1] = { self:pose(id, time, back) } end
function Art:still() inside[#inside + 1] = "still" end
function Art:lean() return 7 end
local vanilla = { pose = Art.pose, sprite = Art.sprite, shadow = Art.shadow, still = Art.still, lean = Art.lean }
check(Gen5.install(DS, atlas, Art), "installs")
local ours = Art.pose
check(Gen5.install(DS, atlas, Art) and Art.pose == ours and Art.__wooble.pose == vanilla.pose, "a second install changes nothing")
local second = dofile("src/gen5.lua")
second.install(DS, atlas, Art)
check(Art.__wooble.pose == vanilla.pose, "another copy of the mod wraps the game's functions, not ours")
Gen5.install(DS, atlas, Art)

local function new() return setmetatable({}, Art) end
local art = new()
local at, q, frame = art:pose(495, 0, false)
local cell = atlas.cell(named("SNIVY"), "front")
check(at ~= OWN and q.v[3] == cell.ux1 - cell.ux0 and q.v[4] == cell.uy1 - cell.uy0, "one frame of our art")
check(at.width == q.v[3] and at.height == q.v[4], "its size is the quad's: the faint cuts by it")
check(at.baseline == cell.cy1 - cell.uy0, "it stands on the ground")
check(frame.translate_y == 0 and frame.scale_x == 4096 and frame.rotation == 0, "and moves only by its own frames")
local x0 = q.v[1]
local _, q2 = art:pose(495, 1 / 8, false)
check(q2.v[1] ~= x0, "the game's clock moves it, 8 frames a second")
opts.animate_sprites = false
_, q2 = art:pose(495, 1 / 8, false)
check(q2.v[1] == x0, "ANIMATE off: its first frame")
opts.animate_sprites = nil

-- hovering: rows + movement; a bob about its middle
local function base(o, t) OWN, track = o, t Gen5.uninstall(DS, Art) Gen5.install(DS, atlas, Art) return (new():pose(495, 0, false)) end
local air = { origin = 20, baseline = 60, height = 40, width = 40 }
check(base(air, { { frame = { translate_y = 0 } } }).baseline == at.baseline + 20, "it hovers as high as the game's own")
check(base(air, { { frame = { translate_y = 0 } }, { frame = { translate_y = 10 } } }).baseline == at.baseline + 15,
  "...at the middle of its bob")
check(base({ origin = 20, baseline = 40, height = 40, width = 40 },
  { { frame = { translate_y = 0 } }, { frame = { translate_y = -10 } } }).baseline == at.baseline, "one that hops stands")
do
  local dipper
  for species = 1, 649 do
    local c = atlas.cell(keyOf(species), "front")
    if c.uy1 - c.cy1 > 8 then dipper = species break end
  end
  OWN, track = air, { { frame = { translate_y = 5 } } }
  Gen5.uninstall(DS, Art) Gen5.install(DS, atlas, Art)
  local p = new():pose(dipper, 0, false)
  check(p.baseline == p.height + 15, "one that dips ends where the game's own does (#" .. dipper .. ")")
end
OWN, track = { origin = 20, baseline = 40, height = 40, width = 40 }, { { frame = { translate_y = 0 } } }
Gen5.uninstall(DS, Art) Gen5.install(DS, atlas, Art)

-- ------- the options, and what stays the game's
local function shown() local got = inside[#inside][1] return got == OWN and "own" or "ours" end
art:sprite(495, 0, 0, 1, 0, false, true, nil, nil, nil, "battle")
check(shown() == "ours", "a battle's picture")
opts.enable_battle_sprites = false
art:sprite(495, 0, 0, 1, 0, false, true, nil, nil, nil, "battle")
check(shown() == "own", "BATTLE SPRITES off: the game's own in battle")
art:shadow(495, 0, 0, 1, 0, false)
check(shown() == "own", "...with its own shadow")
art:sprite(495, 0, 0, 1, 0, false, true)
check(shown() == "ours", "...and ours elsewhere")
check(art:pose({ id = 495 }, 0, true) == OWN, "...and its own height, for one that goes underground")
do
  local n = #draws
  art:still({ id = 643 }, 100, 100, 1)
  check(#draws == n + 1 and draws[#draws][1] ~= OWN.image, "...and ours in the still pictures")
end
check(art:pose({ id = 495 }, 0, true) == OWN, "...which leave the switch as it was")
opts.enable_battle_sprites = nil
local musical = setmetatable({ path = "a/0/5/2" }, Art)
check(musical:pose(495, 0) == OWN and musical:lean({ id = 495 }) == 7, "a Musical has its own")
check(art:pose(495, 0, false, nil, true) == OWN, "closed eyes too")
check(art:pose(650, 0) == OWN and art:pose("boy", 0) == OWN and art:pose({ id = 550, form = 1 }, 0) == OWN,
  "Eggs, trainers and a form without art")
check(art:lean({ id = 495 }) == 0 and art:lean({ id = 550, form = 1 }) == 7, "ours is on its middle")

-- ------- still pictures: on the lowest row and the middle of the game's own
pixels = { ["30,20"] = true, ["49,79"] = true }
art:still({ id = 495 }, 100, 100, 2)
local d = draws[#draws]
check(d[3] == 100 + 2 * (40 - 48) and d[4] == 100 + 2 * (80 - 48) and d[6] == 2 and d[9] == cell.cy1 - cell.uy0,
  "a still picture stands where the game's own does")
local hooked = true
package.loaded["src.mods.DSArt"] = { sprite = function() return hooked and "x.png" or nil end, iconSheet = function() return false end }
local n = #draws
art:still({ id = 495 }, 0, 0)
check(#draws == n and inside[#inside] == "still", "a hook's picture goes before ours")

-- ------- added species
do
  package.loaded["src.core.game5.Species"] = { added = function(id) return id == 900 or id == 901 end }
  package.loaded["src.mods.DSRecords"] = { id = function(id) return id == 900 and "SYLVEON" or "SPROUT" end }
  package.loaded["src.mods.DSHost"] = { game = function() return {} end }
  check(keyOf(900) == named("SYLVEON") and named("SYLVEON"), "an added species by its id")
  check(keyOf(901) == nil, "another mod's creature keeps its own")
  opts.enable_battle_sprites = false
  art:sprite({ id = 900 }, 0, 0, 1, 0, false, true, nil, nil, nil, "battle")
  check(shown() == "ours", "BATTLE SPRITES off: still ours, the game has none")
  opts.enable_battle_sprites = nil
  local DSArt = package.loaded["src.mods.DSArt"]
  local plain = DSArt.iconSheet
  Gen5.uninstall(DS, Art) Gen5.install(DS, atlas, Art)
  local claimed, sheet = DSArt.iconSheet(900)
  check(claimed and sheet and sheet.w == 32 and sheet[1], "and has our icon")
  check(DSArt.iconSheet(495) == false, "the game's own species keep theirs")
  Gen5.uninstall(DS, Art)
  check(DSArt.iconSheet == plain, "the icons are put back")

  -- the screens that read the cartridge's icon themselves: the naming screen, the Pokedex's list, the save window ...
  local own = { tiles = function() return "tiles" end, cell = function() return "cell" end }
  local Icons = { tiles = own.tiles, cell = own.cell }
  package.loaded["src.core.game5.Icons"] = Icons
  Gen5.install(DS, atlas, Art)
  local entry = atlas.icon(named("SYLVEON"))
  draws = {}
  local top = Icons.tiles({}, { id = 900 }, 4, 0)
  check(type(top) == "table" and draws[1] and draws[1][1] == entry.image and draws[1][2] == entry.quads[0] and draws[1][4] == 0
    and draws[2][2] == entry.quads[1] and draws[2][4] == 32, "the first half of its tiles: our first frame")
  draws = {}
  Icons.tiles({}, { id = 900 }, 4, 16)
  check(draws[1][4] == -32 and draws[2][4] == 0, "...the other half: our second")
  draws = {}
  local cell = Icons.cell({}, { id = 900 })
  check(type(cell) == "function" and #draws == 0, "an icon to be drawn")
  if type(cell) == "function" then cell(40, 104) end
  check(draws[1] and draws[1][2] == entry.quads[0] and draws[1][3] == 24 and draws[1][4] == 88, "...by its middle")
  check(Icons.tiles({}, { id = 495 }, 4) == "tiles" and Icons.cell({}, { id = 495 }) == "cell"
    and Icons.tiles({}, { id = 900, egg = true }, 4) == "tiles" and Icons.tiles({}, { id = 901 }, 4) == "tiles",
    "the game's own species, an Egg and a creature without art keep the game's")
  Gen5.uninstall(DS, Art)
  check(Icons.tiles == own.tiles and Icons.cell == own.cell and Icons.__wooble == nil, "and both are put back")
  Gen5.install(DS, atlas, Art)
  check(Icons.tiles ~= own.tiles and Icons.__wooble.tiles == own.tiles, "a session after that has them again")
  Gen5.uninstall(DS, Art)
end

-- ------- the session ends
for name, fn in pairs(vanilla) do check(Art[name] == fn, name .. " is put back") end
check(Art.__wooble == nil, "and nothing is left")
Gen5.uninstall(DS, Art)

print(("%d/%d checks passed (g9-battle-sprites-gen3 gen 5)"):format(passed, passed + failed))
if failed > 0 then os.exit(1) end
