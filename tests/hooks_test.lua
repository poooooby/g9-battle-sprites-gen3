-- Headless check of the slot gate in src/hooks.lua: the slots the atlas has art for (Gen 1-3
-- at their internal ids, #387-1025 and the forms above them) reach the atlas, everything else
-- (here a fake without Unown's letters, and the Egg) reaches the engine's own functions untouched, and a second install
-- must not stack wrappers. Run from the mod root:
--   luajit tests/hooks_test.lua
local Hooks = dofile("src/hooks.lua")

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

-- a fake atlas: answers every slot it has art for -- the base species (451-1089,
-- dex + 64) and the alternate forms (1090-1217), plus the female Meowstic sheet kept under -742 -- with one cell per variant
-- the Gen 1-3 slots: 1-251, then Treecko .. Deoxys (277-411), minus Unown (201)
local looks = false               -- whether it has Castform's weather looks (9001-9003)
local function has(slot)
  return (looks and slot >= 9001 and slot <= 9003) or (slot >= 451 and slot <= 1217) or slot == -742
    or (slot >= 1 and slot <= 251 and slot ~= 201) or (slot >= 277 and slot <= 411)
end
local calls = {}
local atlas = {
  hasSlot = has,
  opt = function(_, default) return default end,
  cell = function(slot, variant)
    if has(slot) then return { page = 0, x = 0, y = 0, fw = 64, fh = 64, cols = 1, frames = 1 } end
    return nil
  end,
  frameIndex = function() return 0 end,
  picFrame = function(dex, variant, _cell, _f, battle, kind)
    calls[#calls + 1] = dex .. ":" .. variant; calls.battle = battle; calls.kind = kind; return { fake = variant }
  end,
  -- the atlas has icons for Gen 1-3 too (Red / Blue / Yellow's); Gen 3 keeps its own
  icon = function(slot) return has(slot) and { fake_icon = slot } or nil end,
}

local function origFront(species) return { orig = "front", species = species } end
local function origBack(species) return { orig = "back", species = species } end
local function origIcon(species) return { orig = "icon", species = species } end
local Pokemon = { frontPic = origFront, backPic = origBack, icon = origIcon }

local n = Hooks.install(Pokemon, atlas)
check(n == 3, "three functions wrapped, got " .. tostring(n))

-- Gen 1-3 come from the atlas, at their internal slots, except for the party icon
check(Pokemon.frontPic(25, 0, false).image.fake == "front", "slot 25 (Pikachu) front comes from the atlas")
check(Pokemon.backPic(25, 0, false).image.fake == "back", "slot 25 back comes from the atlas")
check(Pokemon.frontPic(277, 0, false).image.fake == "front", "slot 277 (Treecko, dex 252) front comes from the atlas")
check(Pokemon.icon(25).orig == "icon", "slot 25 icon stays the game's own")
check(Pokemon.icon(277).orig == "icon", "slot 277 icon stays the game's own")
-- what has no sheet stays the engine's: Unown, the Egg and Unown's letters, the unused slots
check(Pokemon.frontPic(201, 0, false).orig == "front", "Unown (201) front stays vanilla")
check(Pokemon.frontPic(412, 0, false).orig == "front", "the Egg (412) stays vanilla")
check(Pokemon.frontPic(413, 0, false).orig == "front", "Unown B (413) stays vanilla")
check(Pokemon.backPic(260, 0, false).orig == "back", "an unused slot (260) stays vanilla")
-- a pic asked for in a form with art (Castform's weather looks) is that look's, else the engine's
looks = true
check(Pokemon.frontPic(385, 1, false).image.fake == "front" and calls[#calls] == "9001:front", "Castform in the sun: its own art")
check(Pokemon.frontPic(385, 2, true).image.fake == "front_shiny" and calls[#calls] == "9002:front_shiny", "...in the rain, shiny")
check(Pokemon.backPic(385, 3, false).image.fake == "back" and calls[#calls] == "9003:back", "...its back in the hail")
check(Pokemon.frontPic(25, 1, false).orig == "front", "no other species has a look by its form number")
looks = false
check(Pokemon.frontPic(385, 2, false).orig == "front", "Castform in a weather form (form 2) front stays vanilla")
check(Pokemon.backPic(385, 3, false).orig == "back", "...and back")
check(Pokemon.frontPic(385, 0, false).image.fake == "front", "...but form 0 is the atlas's")
-- slot 451 is dex 387, the first new species
check(Pokemon.frontPic(451, 0, false).image.fake == "front", "dex 387 front comes from the atlas")
check(Pokemon.backPic(451, 0, false).image.fake == "back", "dex 387 back comes from the atlas")
check(Pokemon.icon(451).fake_icon == 451, "dex 387 icon comes from the atlas")
-- the top of the range, and one past it
check(Pokemon.frontPic(1089, 0, false).image.fake == "front", "dex 1025 (slot 1089) from the atlas")
check(Pokemon.frontPic(1218, 0, false).orig == "front", "slot 1218 (past the last form) stays vanilla")

-- a female Meowstic (slot 742) has a sheet of its own, reached by the personality
do
  local P = { frontPic = origFront, backPic = origBack, icon = origIcon,
              gender = function(slot, personality) return personality % 2 == 1 and "F" or "M" end }
  Hooks.install(P, atlas)
  calls[#calls + 1] = "mark"
  P.frontPic(742, 0, false, 3)
  check(calls[#calls] == "-742:front", "a female Meowstic gets the female sheet, got " .. tostring(calls[#calls]))
  P.frontPic(742, 0, false, 2)
  check(calls[#calls] == "742:front", "a male gets the species' own, got " .. tostring(calls[#calls]))
  P.frontPic(742, 0, false)
  check(calls[#calls] == "742:front", "with no personality too, got " .. tostring(calls[#calls]))
  P.frontPic(742, 0, true, 3)
  check(calls[#calls] == "-742:front_shiny", "shiny and female, got " .. tostring(calls[#calls]))
  P.frontPic(743, 0, false, 3)
  check(calls[#calls] == "743:front", "a species with no female sheet keeps its own, got " .. tostring(calls[#calls]))
end
-- an alternate form has a slot of its own and is answered like any other
check(Pokemon.frontPic(1105, 0, false).image.fake == "front", "a form slot (ROTOM_HEAT, 1105) comes from the atlas")
check(Pokemon.backPic(1105, 0, false).image.fake == "back", "and its back")
check(Pokemon.icon(1105).fake_icon == 1105, "and its icon")
-- shiny asks for the shiny variant
Pokemon.frontPic(500, 0, true)
check(calls[#calls] == "500:front_shiny", "shiny asks for front_shiny, got " .. tostring(calls[#calls]))

-- the battle scene gets the full-size front pic, every other screen the plain one:
-- the engine's Battle.draw is wrapped, and a pic asked for inside it is a battle pic
do
  local drawn = 0
  local Battle = { draw = function(...)
    drawn = drawn + 1
    calls.battle = nil
    Pokemon.frontPic(451, 0, false)
    calls.inside = calls.battle
    return "drew"
  end }
  local P2 = { frontPic = origFront, backPic = origBack, icon = origIcon }
  Hooks.install(P2, atlas, Battle)
  Pokemon = P2 -- the wrappers on P2 are the ones under test
  calls.battle = nil
  P2.frontPic(451, 0, false)
  check(calls.battle == false, "outside the battle scene: the plain pic")
  check(Battle.draw(1, 2, 3) == "drew", "Battle.draw still returns what the engine's does")
  check(calls.inside == true, "inside Battle.draw: the battle pic")
  calls.battle = nil
  P2.frontPic(451, 0, false)
  check(calls.battle == false, "after it: the plain pic again")
  -- an error in the scene's draw still leaves the flag cleared and propagates
  local Broken = { draw = function() Pokemon.frontPic(451, 0, false); error("boom", 0) end }
  local P3 = { frontPic = origFront, backPic = origBack, icon = origIcon }
  Hooks.install(P3, atlas, Broken)
  Pokemon = P3
  local ok, err = pcall(Broken.draw)
  check(not ok and err == "boom", "an error in Battle.draw propagates")
  calls.battle = nil
  P3.frontPic(451, 0, false)
  check(calls.battle == false, "...and does not leave the scene flagged as drawing")
  -- installing twice does not wrap Battle.draw twice
  local before = Battle.draw
  Hooks.install(P2, atlas, Battle)
  check(Battle.draw == before, "a second install leaves Battle.draw alone")
  Pokemon = P2
end

-- the RSE entry animation: on its frame 1 the battle asks MonAnim.framePic for the cart's own
-- art; a species with atlas art answers nil (its pic stays), the rest keep the cart's frame
do
  local function cartFrame(species, frame) return { cart = species, frame = frame } end
  local MonAnim = { framePic = cartFrame }
  local P4 = { frontPic = origFront, backPic = origBack, icon = origIcon }
  local n4 = Hooks.install(P4, atlas, false, MonAnim)
  check(n4 == 4, "framePic is wrapped too, got " .. tostring(n4))
  check(MonAnim.framePic(16, 1, false) == nil, "Pidgey (16) mid-intro keeps our pic, not the cart's frame")
  check(MonAnim.framePic(451, 1, true) == nil, "...a new species too")
  check(MonAnim.framePic(201, 1, false).cart == 201, "Unown (no atlas art) keeps the cart's frame")
  local wrappedFrame = MonAnim.framePic
  Hooks.install(P4, atlas, false, MonAnim)
  check(MonAnim.framePic == wrappedFrame, "a second install leaves framePic's wrapper alone")
end

-- the RSE Pokedex's Gen 1-3 cart pics are the game's own (not packed): its front pic, and the
-- entry animation's frame-1 art
do
  local MonAnim = { framePic = function(species, frame) return { image = { cart = species, frame = frame } } end }
  local P6 = { backPic = origBack, icon = origIcon,
    frontPic = function(species, _form, _shiny, personality, kind)
      return { image = { front = species, p = personality, kind = kind } }
    end }
  Hooks.install(P6, atlas, false, MonAnim)
  local f0 = atlas.cartFrame(25, 0, 9)
  check(f0 and f0.front == 25 and f0.p == 9 and f0.kind == "dex", "a Gen 1-3 cart pic's frame 0 is the game's front pic")
  local f1 = atlas.cartFrame(25, 1)
  check(f1 and f1.cart == 25 and f1.frame == 1, "...its frame 1 the engine's entry-animation art, not our wrapper's nil")
  check(atlas.cartFrame(308, 0, 5).front == 308 and atlas.cartFrame(308, 1) == nil,
    "Spinda keeps its spotted front pic alone")
  check(atlas.cartFrame(451, 0) == nil and atlas.cartFrame(-742, 0) == nil, "#387+ have no game pic to take")
  -- a reload after another mod wrapped ours: the chain we capture leads back into our first
  -- wrapper, which must hand the call on, not answer with the atlas's pic
  local first = P6.frontPic
  P6.frontPic = function(...) return first(...) end
  Hooks.install(P6, atlas, false, MonAnim)
  local again = atlas.cartFrame(25, 0, 9)
  check(again and again.front == 25, "after a reload through another mod's wrapper: still the game's pic")
  check(atlas.cartFrame(25, 1) and atlas.cartFrame(25, 1).cart == 25, "...and the game's frame 1")
  check(P6.frontPic(25, 0, false).image.fake == "front", "...while a plain call still gets the atlas's")
  atlas.cartFrame = nil
end

-- gen1recomp 0.3.95+ passes more than the old arguments (backPic's `kind`, and the Pokemon to
-- both): a pic that is not ours hands them on to the engine untouched
do
  local got = {}
  local P5 = {
    frontPic = function(...) got.front = { n = select("#", ...), ... } return { orig = "front" } end,
    backPic = function(...) got.back = { n = select("#", ...), ... } return { orig = "back" } end,
    icon = origIcon,
  }
  Hooks.install(P5, atlas, false, false)
  local mon = { species = 412 }
  P5.frontPic(412, 0, true, 7, "summary", mon)
  check(got.front and got.front.n == 6 and got.front[5] == "summary" and got.front[6] == mon,
    "frontPic falls through with kind and the Pokemon")
  P5.backPic(412, 0, true, "battle", mon)
  check(got.back and got.back.n == 5 and got.back[4] == "battle" and got.back[5] == mon,
    "backPic falls through with kind and the Pokemon")
end

-- a second install (a reload) must not wrap the wrappers
local before = Pokemon.frontPic
Hooks.install(Pokemon, atlas)
check(Pokemon.frontPic == before, "second install leaves the wrapper in place")
check(Pokemon.frontPic(413, 0, false).orig == "front", "still falls through after a second install")

-- the RSE Pokedex wheel gets the party icon, an entry's page keeps the animated sheet
do
  atlas.iconPic = function(slot) return (slot >= 451 and has(slot)) and { fake_icon_pic = slot } or nil end
  local dexState = { page = 0 }
  Hooks._resetRseDex({ PAGE = { MAIN = 0, INFO = 1, SEARCH_RESULTS = 3 }, active = function() return dexState end })
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake_icon_pic == 500, "the dex list draws the icon pic")
  check(Pokemon.frontPic(25, 0, false, 0, "dex").orig == "front", "no icon (Gen 1-3): the game's own pic in the list")
  check(Pokemon.frontPic(500, 0, false, 0).image.fake == "front", "no kind: still the animated sheet")
  dexState.page = 1
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake == "front", "an entry's page keeps the animated sheet")
  check(calls.kind == "dex", "...and the atlas is told it is for the Pokedex")
  Pokemon.frontPic(500, 0, false, 0)
  check(calls.kind == nil, "a pic for another screen has no kind")
  dexState.page = 0; dexState.caught = {}
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake == "front", "the caught screen keeps the animated sheet")
  -- with an atlas that has live pics, an RSE entry page gets the live canvas
  dexState.caught = nil; dexState.page = 1
  atlas.livePic = function(key, variant) return { live = key .. ":" .. variant } end
  atlas.refreshLive = function() end
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.live == "500:front", "an RSE entry page gets the live pic")
  check(Pokemon.frontPic(500, 0, true, 0, "dex").image.live == "500:front_shiny", "...the shiny one when shiny")
  dexState.page = 0
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake_icon_pic == 500, "...and the wheel still the icon")
  -- a species with a cart pic gets a live canvas on the wheel too (opening an entry keeps the
  -- wheel sprite's image), held still there by holdLive
  atlas.dexPic = function(key) return key == 25 and { cart = 25 } or nil end
  check(Pokemon.frontPic(25, 0, false, 7, "dex").image.live == "25:front", "a cart pic on the wheel is live")
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake_icon_pic == 500, "...one without keeps the icon pic")
  check(atlas.holdLive() == true, "...held still on the wheel")
  dexState.page = 1
  check(atlas.holdLive() == false, "...and moving on an entry")
  atlas.dexPic = nil
  atlas.livePic, atlas.refreshLive = nil, nil
  Hooks._resetRseDex(nil)
  check(Pokemon.frontPic(500, 0, false, 0, "dex").image.fake == "front", "no Pokedex screen: the animated sheet")
end

-- the save editor: a front pic asked for without a kind is cut to the creature's own pixels
do
  local savedLove = love
  local pasted
  love = {
    image = { newImageData = function(w, h)
      return { w = w, h = h, paste = function(self, _, dx, dy, sx, sy, sw, sh) pasted = { sx, sy, sw, sh } end }
    end },
    graphics = { newImage = function(data)
      return { data = data, setFilter = function() end, getDimensions = function() return data.w, data.h end }
    end },
  }
  -- a 64x64 canvas whose creature fills x 20..29, y 40..59
  local canvas = { newImageData = function()
    return { getDimensions = function() return 64, 64 end,
             getPixel = function(_, x, y) return 0, 0, 0, (x >= 20 and x <= 29 and y >= 40 and y <= 59) and 1 or 0 end }
  end }
  local out = Hooks.fit({ image = canvas, w = 64, h = 64 })
  check(out.w == 10 and out.h == 20, "the editor's pic is the creature's own size")
  check(pasted and pasted[1] == 20 and pasted[2] == 40, "cut from where the creature is")
  check(Hooks.fit({ image = canvas }).image == out.image, "read once per canvas")
  local blank = { newImageData = function()
    return { getDimensions = function() return 4, 4 end, getPixel = function() return 0, 0, 0, 0 end }
  end }
  local entry = { image = blank, w = 64, h = 64 }
  check(Hooks.fit(entry) == entry, "an empty canvas is returned as it is")
  local image = { getDimensions = function() return 64, 64 end }   -- an Image cannot be read back
  local plain = { image = image }
  check(Hooks.fit(plain) == plain, "and so is a pic that cannot be read back")
  love = savedLove
end

-- Gen 3's options (atlas.option, main.lua): BATTLE SPRITES off hands the battle the game's own
-- pics where the cart has one; 3DB FRONTAL / FLIP give the player's side its front art
do
  local opts = {}
  local seen = {}
  local A = {
    hasSlot = has,
    cell = atlas.cell,
    frameIndex = function() return 0 end,
    picFrame = function(dex, variant, _c, _f, battle, kind, frontal)
      seen[#seen + 1] = { dex = dex, variant = variant, battle = battle, frontal = frontal }
      -- (the real atlas records a feet row for the pics laid out as a back: Atlas.feetOf)
      return { fake = variant, feet = (variant:find("back") or frontal) and 67 or nil }
    end,
    feetOf = function(canvas) return canvas.feet end,
    icon = atlas.icon,
    option = function(key) return opts[key] end,
    opt = function(key, default) local v = opts[key]; if v == nil then return default end; return v end,
  }
  local inside
  local Battle = { draw = function(fn) return fn() end }
  local MonAnim = { framePic = function(species, frame) return { cart = species, frame = frame } end }
  local P = { frontPic = origFront, backPic = origBack, icon = origIcon,
              gender = function(_, personality) return personality % 2 == 1 and "F" or "M" end }
  Hooks.install(P, A, Battle, MonAnim)
  local function battle(fn) return Battle.draw(fn) end

  -- the defaults: ours in battle, the back as the player's
  check(battle(function() return P.frontPic(25, 0, false) end).image.fake == "front", "default: our front in battle")
  check(P.backPic(25, 0, false).image.fake == "back", "default: our back")
  -- Papermon's Battle Scenes stands a back with a feet row on its ground
  check(P.backPic(25, 0, false).feet == 67, "default: our back says where its feet are")
  check(battle(function() return P.frontPic(25, 0, false) end).feet == nil, "...a front does not")
  check(Pokemon.backPic(25, 0, false).feet == nil, "...nor a back from an atlas without feet rows")
  check(battle(function() return MonAnim.framePic(25, 1, false) end) == nil, "default: our pic mid-intro")

  -- BATTLE SPRITES off
  opts.enable_battle_sprites = false
  check(battle(function() return P.frontPic(25, 0, false) end).orig == "front", "off: the game's front in battle")
  check(P.backPic(25, 0, false).orig == "back", "off: the game's back")
  check(battle(function() return MonAnim.framePic(25, 1, false) end).cart == 25, "off: the cart's frame-1 art mid-intro")
  check(P.frontPic(25, 0, false).image.fake == "front", "off: the Pokedex / summary keep our art")
  check(MonAnim.framePic(25, 1, false) == nil, "off: outside the battle framePic keeps ours")
  check(battle(function() return P.frontPic(451, 0, false) end).image.fake == "front",
    "off: a species the cart has no pic for keeps ours in battle")
  check(P.backPic(451, 0, false).image.fake == "back", "...its back too")
  opts.enable_battle_sprites = nil

  -- 3DB FRONTAL: the front art on the player's side, a battle pic; FLIP mirrors it
  opts.battle_frontal = true
  local e = P.backPic(25, 0, false, nil, { personality = 2 })
  local s = seen[#seen]
  check(e.image.fake == "front" and s.frontal == "front" and s.battle == true, "frontal: the front art, as a battle pic")
  check(e.feet == 67, "frontal: it says where its feet are, as a back")
  P.backPic(25, 0, true, nil, { personality = 2 })
  check(seen[#seen].variant == "front_shiny", "frontal: a shiny's shiny front")
  P.backPic(742, 0, false, nil, { personality = 3 })
  check(seen[#seen].dex == -742, "frontal: a female Meowstic's own front")
  opts.battle_front_flip = true
  P.backPic(25, 0, false)
  check(seen[#seen].frontal == "flip", "3DB FLIP: mirrored")
  check(P.backPic(385, 2, false).orig == "back", "frontal: a weather Castform with no art stays the game's")
  looks = true
  P.backPic(385, 2, false)
  check(seen[#seen].dex == 9002 and seen[#seen].variant == "front", "frontal: a weather Castform's own front")
  looks = false
  opts.enable_battle_sprites = false
  check(P.backPic(25, 0, false).orig == "back", "frontal with BATTLE SPRITES off: the game's back")
  opts.enable_battle_sprites, opts.battle_frontal, opts.battle_front_flip = nil, nil, nil
  P.backPic(25, 0, false)
  check(seen[#seen].variant == "back" and seen[#seen].frontal == nil, "frontal off: the back again")
end

print(string.format("%d/%d checks passed (g9-battle-sprites-gen3 hooks)", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
