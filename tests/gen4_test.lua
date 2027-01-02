-- Run from the mod root: luajit tests/gen4_test.lua
-- HeartGold / SoulSilver: the art of each species, form, shiny and female, where a picture's feet
-- are put, its canvas standing in for the game's 80 x 80 picture through the draw wrap, a faint,
-- the options and what keeps the game's own picture.
local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

local draws, sent = {}, {}
local function image(w, h)
  return { getDimensions = function() return w or 4096, h or 4096 end,
           getWidth = function() return w or 4096 end, getHeight = function() return h or 4096 end,
           setFilter = function() end, getFilter = function() return "linear", "linear" end }
end
local function quad(x, y, w, h)
  local q = { v = { x, y, w, h } }
  function q:getViewport() return self.v[1], self.v[2], self.v[3], self.v[4] end
  function q:setViewport(...) self.v = { ... } end
  return q
end
local noop = function() end
love = { graphics = {
  newImage = function() return image() end, newQuad = quad,
  newCanvas = function(w, h, how)
    local c = image(w, h)
    c.dpi = how and how.dpiscale or 1
    c.getPixelDimensions = function() return math.floor(w * c.dpi + 0.5), math.floor(h * c.dpi + 0.5) end
    return c
  end,
  newShader = function() return { send = function(_, k, v) sent[k] = v end } end,
  setCanvas = noop, clear = noop, push = noop, pop = noop, origin = noop, translate = noop, scale = noop,
  setScissor = noop, setShader = noop, setBlendMode = noop, setColor = noop,
  draw = function(...) draws[#draws + 1] = { ... } end,
}, timer = { getTime = function() return 0 end } }

local Atlas = dofile("src/atlas.lua")
local index = dofile("data/atlas_index.lua")
local atlas = Atlas.new({ path = "x", log = { warn = noop } },
  function(path) return path == "data/atlas_index.lua" and index or nil end)
local opts = {}
atlas.option = function(key) return opts[key] end
local Gen4, DS = dofile("src/gen4.lua"), dofile("src/ds.lua")

-- ------- which art
local function named(id) return atlas.keyFor(id) end
check(Gen4.keyOf(DS, atlas, 155, false) == named("CYNDAQUIL"), "a species by its number")
local k, v = Gen4.keyOf(DS, atlas, 130, true, false, true)
check(k == named("GYARADOS") and v == "back_shiny", "a shiny back")
local missing = {}
for species = 1, 493 do
  for _, back in ipairs({ false, true }) do
    if not Gen4.keyOf(DS, atlas, species, back) then missing[#missing + 1] = species end
  end
end
check(#missing == 0, "every species of the game has art, both sides (" .. table.concat(missing, " ") .. ")")
for species, forms in pairs(Gen4.FORMS) do
  for form, id in pairs(forms) do
    if id then
      check(Gen4.keyOf(DS, atlas, species + 1000 * form, false) == named(id) and named(id), id .. " has art")
    end
  end
end
check(Gen4.keyOf(DS, atlas, 201 + 26000, false) == named("UNOWN_EMARK"), "Unown's 27th letter is !")
check(Gen4.keyOf(DS, atlas, 351 + 4000, false) == nil, "a form the atlas has no art for keeps the game's picture")
check(Gen4.keyOf(DS, atlas, 493 + 9000, false) == nil, "so does a ??? Arceus")
check(Gen4.keyOf(DS, atlas, 494, false) == nil and Gen4.keyOf(DS, atlas, 1494, false) == nil, "and an Egg")
check(Gen4.keyOf(DS, atlas, 327 + 1000 * 4000000000, false) == named("SPINDA"), "Spinda, whatever its personality")

-- ------- in the game's module
local asked = 0
local LIFT, HOVER = 12, 0
local Portrait = {
  get = function() asked = asked + 1 return "OWN" end,
  lift = function() return LIFT end,
  timing = function() return { shadowHeight = HOVER } end,
}
local vanilla = Portrait.get
check(Gen4.install(DS, atlas, Portrait), "installs")
local ours = Portrait.get
check(Gen4.install(DS, atlas, Portrait) and Portrait.get == ours and Portrait.__woobleGet == vanilla,
  "a second install changes nothing")
local second = dofile("src/gen4.lua")
second.install(DS, atlas, Portrait)
check(Portrait.__woobleGet == vanilla, "another copy of the mod wraps the game's function, not ours")
Gen4.install(DS, atlas, Portrait)

local cart = {}
local pic = Portrait.get(cart, 155, false, 1, false, false, "summary")
local w, h = pic:getDimensions()
check(w == 80 and h == 80, "off the battle screen a picture is the game's 80 x 80")
local _, _, _, bottom, feet = atlas.restBox(pic)
check(math.abs(feet - (80 - LIFT)) <= 1, "its feet are on the game's own row (" .. tostring(feet) .. ")")
for species = 1, 493 do
  -- anywhere: the plain box; the Pokedex: the box and up to 12 px past it, standing in for the box
  local plain = Portrait.get(cart, species, false, 1, false, false)
  local pw, ph = plain:getDimensions()
  if pw ~= 80 or ph ~= 80 or Atlas._boxes[plain] then check(false, "picture of " .. species) end
  local p = Portrait.get(cart, species, false, 1, false, false, "dex")
  local dw, dh = p:getDimensions()
  local at = Atlas._boxes[p]
  if dw > 104 or dh > 104 or ((dw ~= 80 or dh ~= 80) and not (at and at.size == 80 and at.x <= 12 and at.y <= 12)) then
    check(false, "dex picture of " .. species)
  end
  local _, _, _, _, stand = atlas.restBox(p)
  if stand - (at and at.y or 0) > 80.5 - LIFT + 12 then check(false, "dex feet of " .. species) end
end
do
  local function wide(kind)
    local l, _, r = atlas.restBox((Portrait.get(cart, 249, false, 1, false, false, kind)))
    return r - l
  end
  check(wide("dex") > 1.25 * wide(nil), "Lugia is bigger where its wings have room")
end

local foe = Portrait.get(cart, 130, false, { frame = 1 }, false, false, "battle")
local fw, fh = foe:getDimensions()
check(fw > 80 and fh > 80, "a big foe's battle picture is larger than the box (" .. fw .. "x" .. fh .. ")")
local b = Atlas._boxes[foe]
check(b and b.size == 80, "...and stands in for it")
_, _, _, _, feet = atlas.restBox(foe)
check(math.abs(feet - b.y - (80 - LIFT)) <= 1, "...its feet where the game's would be")

-- whole, as MotionView draws it
love.graphics.draw(foe, 192, 62, 0, 1, 1, 40, 40)
local d = draws[#draws]
check(d[2] == 192 and d[3] == 62 and d[7] == 40 + b.x and d[8] == 40 + b.y, "drawn about the box's own middle")
love.graphics.draw(foe, 88, 32)
d = draws[#draws]
check(d[2] == 88 and d[7] == b.x and d[8] == b.y and d[5] == 1 and d[6] == 1, "and by the box's corner")
-- the faint: its top rows, through a quad of the box
love.graphics.draw(foe, quad(0, 0, 80, 80 - LIFT), 152, 22)
d = draws[#draws]
local whole = d[2].v[4]
check(d[2].v[3] == fw and d[4] == 22, "a faint starts with all of it, where it stood")
local function groundOf(e) return e[4] - e[9] + e[2].v[4] end
local ground = groundOf(d)
love.graphics.draw(foe, quad(0, 0, 80, (80 - LIFT) / 2), 152, 22 + (80 - LIFT) / 2)
d = draws[#draws]
check(d[2].v[4] < whole and math.abs(groundOf(d) - ground) < 0.01, "it sinks, and the ground stays")
-- a part of it, as a move's animation cuts it
love.graphics.draw(foe, quad(10, 20, 30, 40), 100, 100)
d = draws[#draws]
check(d[2].v[1] == 10 + b.x and d[2].v[2] == 20 + b.y and d[2].v[3] == 30 and d[2].v[4] == 40 and d[8] == 0,
  "a part of the box is that part of ours")

HOVER = 30
local lugia = Portrait.get({}, 249, false, 1, false, false, "battle")
local _, top = atlas.restBox(lugia)
check(50 + LIFT - HOVER - 40 + top - Atlas._boxes[lugia].y >= 0, "a hovering giant's head stays on the screen")
-- shrunk to fit, it keeps every pixel of its art: a finer canvas, one art pixel on one of its own
do
  local e, cw, ch = draws[#draws], lugia:getDimensions()
  local pw, ph = lugia:getPixelDimensions()
  check(lugia.dpi > 1 and e[6] < 1, "a shrunk foe's canvas is finer (" .. lugia.dpi .. ")")
  check(math.abs(e[6] * pw / cw - 1) < 1e-9 and math.abs(e[7] * ph / ch - 1) < 1e-9, "...by as much as it is shrunk")
  local x, y = e[3] * pw / cw, e[4] * ph / ch
  check(math.abs(x - math.floor(x + 0.5)) < 1e-6 and math.abs(y - math.floor(y + 0.5)) < 1e-6, "...on whole pixels of it")
  check(foe.dpi == 1, "one at its own size is not")
end
HOVER = 0

local back = Portrait.get(cart, 157, true, 1, false, false, "battle")
_, _, _, _, feet = atlas.restBox(back)
local y = 112 + LIFT - 40 + feet - Atlas._boxes[back].y
check(y >= 144 and y <= 152, "a back's feet are just under the text box's edge (" .. y .. ")")

-- ------- a Ball's light and the blocks
sent = {}
local lit = Portrait.get(cart, 6, false, { frame = 1, fade = 8, color = 0x7fff }, false, false, "battle")
check(sent.tone and sent.tone[1] == 1 and sent.tone[4] == 0.5, "a fade is in the picture")
check(lit ~= Portrait.get(cart, 6, false, 1, false, false, "battle"), "...and not in the plain one")
Portrait.get(cart, 6, false, { frame = 1, mosaic = 3 }, false, false, "battle")
check(sent.grid and sent.grid[3] == 6, "blocks of twice the grain")

-- ------- the options, and what stays the game's
asked = 0
opts.enable_battle_sprites = false
check(Portrait.get(cart, 6, false, 1, false, false, "battle") == "OWN" and
  Portrait.get(cart, 6, false, 1, false, false, "battle_anim") == "OWN", "BATTLE SPRITES off: the game's own in battle")
check(Portrait.get(cart, 6, false, 1, false, false, "summary") ~= "OWN", "...and ours elsewhere")
opts.enable_battle_sprites = nil
check(Portrait.get(cart, 494, false, 1) == "OWN", "an Egg is the game's own")
Portrait.lift = function() error("no such member") end
check(Portrait.get({}, 6, false, 1, false, false, "battle") == "OWN", "an error leaves the game's own picture")

-- ------- the session ends: the next one may run without this mod
do
  local own, Encounter = function() return "OWN" end, {}
  Encounter.portrait = own
  package.loaded["src.core.game4.battle.Encounter"] = Encounter
  local P = { get = own, lift = function() return 0 end, timing = function() return {} end }
  Gen4.install(DS, atlas, P)
  check(P.get ~= own and Encounter.portrait == P.get, "installed in both places")
  Gen4.uninstall(DS, P)
  check(P.get == own and Encounter.portrait == own and P.__woobleGet == nil, "and taken out of both")
  Gen4.uninstall(DS, P)
  Gen4.install(DS, atlas, P)
  check(P.get ~= own and P.__woobleGet == own, "a session after that has it again")
  package.loaded["src.core.game4.battle.Encounter"] = nil
end

-- ------- engine 0.4.27 on: a form counts 10000, and mods add species past the game's own
do
  local names = { [558] = "VICTINI", [9001] = "VULPIX_ALOLA", [701] = "SPROUT" }
  package.loaded["src.core.game4.Species"] = { FORM = 10000, added = function(n) return names[n] ~= nil end }
  package.loaded["src.mods.DSRecords"] = { id = function(n) return names[n] end }
  package.loaded["src.mods.DSHost"] = { game = function() return {} end }
  local art = {}
  check(Gen4.keyOf(DS, atlas, 558, false, false, false) == named("VICTINI") and named("VICTINI"), "an added species by its id")
  check(Gen4.keyOf(DS, atlas, 9001, true, false, false) == named("VULPIX_ALOLA"), "an added form, past 1000 and past 9000")
  check(Gen4.keyOf(DS, atlas, 701, false, false, false) == nil, "another mod's creature is never taken for a National number")
  check(Gen4.keyOf(DS, atlas, 600, false, false, false) == nil, "nor is one nobody added")
  check(Gen4.keyOf(DS, atlas, 479 + 20000, false) == named("ROTOM_WASH"), "a form of the game's own")
  check(Gen4.keyOf(DS, atlas, 327 + 10000 * 4294967296, false) == named("SPINDA"), "Spinda, whatever its personality")

  local P = { get = function() return "OWN" end, lift = function() return 0 end, timing = function() return {} end }
  local claims, plain = nil, function() end
  local DSArt = { iconSheet = function() if claims then return true, claims end return false end }
  plain = DSArt.iconSheet
  package.loaded["src.mods.DSArt"] = DSArt
  Gen4.install(DS, atlas, P)
  opts.enable_battle_sprites = false
  check(P.get(art, 558, false, 1, false, false, "battle") ~= "OWN", "BATTLE SPRITES off: still ours, the game has none")
  check(P.get(art, 479, false, 1, false, false, "battle") == "OWN", "...and the game's own for its own")
  opts.enable_battle_sprites = nil
  local claimed, sheet = DSArt.iconSheet(558)
  local entry = atlas.icon(named("VICTINI"))
  check(claimed == true and sheet and sheet.image == entry.image and sheet[0] == entry.quads[0] and sheet[1] == entry.quads[1]
    and sheet.w == 32 and sheet.h == 32, "an added species has our icon")
  check(select(2, DSArt.iconSheet(558)) == sheet, "...one sheet, kept")
  check(DSArt.iconSheet(155) == false and DSArt.iconSheet(558, { egg = true }) == false and DSArt.iconSheet(701) == false,
    "the game's own species, an Egg and another mod's creature keep theirs")
  claims = {}
  check(select(2, DSArt.iconSheet(558)) == claims, "a hook's icon goes before ours")
  Gen4.uninstall(DS, P)
  check(DSArt.iconSheet == plain and DSArt.__woobleIconSheet == nil, "and the icons are put back")
  -- a letter's three, read from the cartridge by their screen
  do
    claims = nil
    local real, drawn, seen = love.graphics.draw, {}, nil
    local own = function(_, letter) seen = { letter.icons[1], letter.icons[2], letter.icons[3], author = letter.author } end
    local Letter = { drawAuthor = own }
    package.loaded["src.core.game4.mail.Letter"] = Letter
    love.graphics.draw = function(...) drawn[#drawn + 1] = { ... } end
    Gen4.install(DS, atlas, P)
    local mine, theirs, egg = { species = 558 }, { species = 155 }, { species = 558, egg = true }
    Letter.drawAuthor({}, { icons = { mine, theirs, egg }, author = "Lyra" })
    check(seen and not seen[1] and seen[2] == theirs and seen[3] == egg and seen.author == "Lyra", "a letter draws its own species and Eggs")
    check(#drawn == 1 and drawn[1][1] == entry.image and drawn[1][3] == 112 and drawn[1][4] == 144, "...and an added one is ours, in its place")
    local plainLetter = { icons = { theirs } }
    drawn = {}
    Letter.drawAuthor({}, plainLetter)
    check(seen[1] == theirs and #drawn == 0, "a letter without one is the game's alone")
    Gen4.uninstall(DS, P)
    check(Letter.drawAuthor == own and Letter.__wooble == nil, "and the letter is put back")
    love.graphics.draw, package.loaded["src.core.game4.mail.Letter"] = real, nil
  end
  for _, name in ipairs({ "src.core.game4.Species", "src.mods.DSRecords", "src.mods.DSArt", "src.mods.DSHost" }) do
    package.loaded[name] = nil
  end
end

print(("%d/%d checks passed (g9-battle-sprites-gen3 gen 4)"):format(passed, passed + failed))
if failed > 0 then os.exit(1) end
