-- Black / White (the engine's DS host, API 3): the atlas's art wherever the game draws a Pokemon.
--
-- Both games draw one through src.core.game5.battle.Art:
--
--   Art:pose(id, time, back, speaking, shut) -> atlas, quad, frame, age
--       the picture at a time, which Art:sprite draws and Art:shadow lays on the ground (battles,
--       the summary, the Boxes, evolution, trades ...). It is replaced here, so the camera, the
--       size, the light, the faint and the shadow stay the game's own.
--   Art:still(mon, x, y, scale, back)   a 96 x 96 picture by its middle (the Pokedex, Hall of Fame)
--   Art:lean(mon, back)                 how far the body's middle is from the origin
--
--   id      a Pokemon {id, form, gender, shiny}, a species number, or a trainer's name
--   atlas   image, origin / baseline (the spot on the ground, inside the quad), width, height
--   frame   the movement of the whole picture. Ours is in its frames, so this is none
--
-- A Musical has art of its own (Art.path) and keeps it. Trainers and Eggs are the game's too.

local Gen5 = {}

local LAST = 649                -- 650 and 651 are Eggs, and from 712 on those mods added
local GEN = 5
local STILL = 96
local DIP = 4                   -- rows an animation may go below its rest and still stand
local NONE = { translate_x = 0, translate_y = 0, rotation = 0, scale_x = 4096, scale_y = 4096 }
-- Females that look quite unlike the males, whom the atlas has no art for: the game's own
local OWN_FEMALE = { [521] = true, [592] = true, [593] = true }

local LETTERS = {}
for i = 1, 25 do LETTERS[i] = "UNOWN_" .. string.char(65 + i) end
LETTERS[26], LETTERS[27] = "UNOWN_EMARK", "UNOWN_QMARK"

-- the atlas id of each form (its number in src/core/game5/battle/Data.lua formIndex). One that is
-- not here keeps the game's own picture: Blue-Striped Basculin.
Gen5.FORMS = {
  [201] = LETTERS,
  [351] = { "CASTFORM_SUNNY", "CASTFORM_RAINY", "CASTFORM_SNOWY" },
  [386] = { "DEOXYS_ATTACK", "DEOXYS_DEFENSE", "DEOXYS_SPEED" },
  [412] = { "BURMY_SANDY", "BURMY_TRASH" },
  [413] = { "WORMADAM_SANDY", "WORMADAM_TRASH" },
  [421] = { "CHERRIM_SUNSHINE" },
  [422] = { "SHELLOS_EAST" },
  [423] = { "GASTRODON_EAST" },
  [479] = { "ROTOM_HEAT", "ROTOM_WASH", "ROTOM_FROST", "ROTOM_FAN", "ROTOM_MOW" },
  [487] = { "GIRATINA_ORIGIN" },
  [492] = { "SHAYMIN_SKY" },
  -- (by type number, which has no ??? here)
  [493] = { "ARCEUS_FIGHTING", "ARCEUS_FLYING", "ARCEUS_POISON", "ARCEUS_GROUND", "ARCEUS_ROCK",
    "ARCEUS_BUG", "ARCEUS_GHOST", "ARCEUS_STEEL", "ARCEUS_FIRE", "ARCEUS_WATER", "ARCEUS_GRASS",
    "ARCEUS_ELECTRIC", "ARCEUS_PSYCHIC", "ARCEUS_ICE", "ARCEUS_DRAGON", "ARCEUS_DARK" },
  [555] = { "DARMANITAN_ZEN" },
  [585] = { "DEERLING_SUMMER", "DEERLING_AUTUMN", "DEERLING_WINTER" },
  [586] = { "SAWSBUCK_SUMMER", "SAWSBUCK_AUTUMN", "SAWSBUCK_WINTER" },
  [648] = { "MELOETTA_PIROUETTE" },
  [649] = { "GENESECT_DOUSE", "GENESECT_SHOCK", "GENESECT_BURN", "GENESECT_CHILL" },
}

--- The atlas key and variant of a Pokemon, or nil: the game's own picture.
function Gen5.keyOf(DS, atlas, id, back)
  local mon = type(id) == "table" and id or nil
  local species = mon and mon.id or id
  if type(species) ~= "number" or species < 1 or mon and mon.egg then return nil end
  local female = mon and mon.gender == 1
  local key
  if species > LAST then
    key = DS.addedKey(atlas, GEN, species)
  elseif not (female and OWN_FEMALE[species]) then
    local form = tonumber(mon and mon.form) or 0
    local Data = form > 0 and DS.module("src.core.game5.battle.Data")
    if Data and Data.formIndex then form = Data.formIndex(species, form) end
    if form > 0 then
      local name = Gen5.FORMS[species] and Gen5.FORMS[species][form]
      key = name and atlas.keyFor(name) or nil
    else
      key = atlas.keyFor(nil, species)
    end
  end
  if not key then return nil end
  if female then key = atlas.femaleKey(key) or key end
  local side = back and "back" or "front"
  if mon and mon.shiny == true and atlas.cell(key, side .. "_shiny") then return key, side .. "_shiny" end
  return atlas.cell(key, side) and key or nil, side
end

--- Puts our pictures in Art. The game's own functions are kept on it, so a second copy of this mod
--- never wraps the first.
function Gen5.install(DS, atlas, Art)
  if type(Art) ~= "table" or type(Art.pose) ~= "function" or type(Art.sprite) ~= "function" then return false end
  if Art.pose == Gen5.pose then return true end
  local own = Art.__wooble
  if not own then
    own = { pose = Art.pose, still = Art.still, lean = Art.lean, sprite = Art.sprite, shadow = Art.shadow }
    Art.__wooble = own
  end
  -- a battle is asking: BATTLE SPRITES is about those. (Also outside of `sprite` and `shadow`: only
  -- a battle asks for a pose itself, for the height of one that goes underground, as in Dig.)
  local battle = true

  local function guard(what, fn, ...)
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
    if not Gen5.failed then
      Gen5.failed = true
      if atlas.warn then atlas.warn("Black / White " .. what .. ": " .. tostring(a)) end
    end
  end

  -- rows below the spot on the ground that the game's own picture reaches (less than 0: it hovers),
  -- at rest or (`lowest`) over its whole movement. An added species has none of its own, and stands.
  local reaches = {}
  local function reach(self, id, back, lowest)
    local mon = type(id) == "table" and id or nil
    local species = mon and mon.id or id
    if species > LAST then return 0 end
    local name = species .. ":" .. tostring(mon and mon.form or 0) .. (back and "b" or "f")
      .. (mon and mon.gender == 1 and "F" or "") .. (lowest and "l" or "")
    if reaches[name] then return reaches[name] end
    local at, _, frame = own.pose(self, id, 0, back)
    local rows, moved = at.height - at.baseline, frame.translate_y
    local track, most, sum = self:actor(id, back).tracks[0] or {}, moved, 0
    for _, step in ipairs(track) do
      most, sum = math.max(most, step.frame.translate_y), sum + step.frame.translate_y
    end
    if lowest then moved = most
    elseif rows + most < 0 then moved = sum / #track end     -- (always in the air: the middle of its bob)
    reaches[name] = math.floor(rows + moved + 0.5)
    return reaches[name]
  end

  local pictures = {}           -- key:variant:reach -> its picture (the quad moves over its frames)
  local function picture(self, id, time, back)
    if self.path then return nil end
    local key, variant = Gen5.keyOf(DS, atlas, id, back)
    if not key then return nil end
    -- (off: the game's own, but it has none of an added species)
    local species = type(id) == "table" and id.id or id
    if battle and species <= LAST and atlas.opt("enable_battle_sprites", true) == false then return nil end
    local cell = atlas.cell(key, variant)
    local image, qx, qy = atlas._frameSource(variant, cell, atlas.frameIndex(cell, time))
    if not image then return nil end
    local rest, low = tonumber(cell.cy1) or cell.fs, tonumber(cell.uy1) or cell.fs
    local dips = species <= LAST and low - rest > DIP
    local below = reach(self, id, back, dips)
    local name = key .. ":" .. variant .. ":" .. below
    local at = pictures[name]
    local fs = cell.fs
    local x0, y0 = tonumber(cell.ux0) or 0, tonumber(cell.uy0) or 0
    if not at or at.image ~= image then
      local x1, y1 = tonumber(cell.ux1) or fs, tonumber(cell.uy1) or fs
      -- the row that goes where the game's own picture ends: the lowest at rest, or of the whole
      -- animation for one that dips below that (a flier's wings). An added species: its feet row,
      -- which is under the art of some that float.
      local feet = dips and low or rest
      if species > LAST then feet = tonumber(back and cell.bfr or not back and cell.ffr) or rest end
      local mid = back and ((cell.cx0 or 0) + (cell.cx1 or fs)) / 2 or fs / 2
      image:setFilter("nearest", "nearest")
      at = { image = image, width = x1 - x0, height = y1 - y0, frames = {}, ticks = 1,
        origin = math.floor(mid - x0), baseline = feet - y0 - below, rest = rest - y0,
        quad = love.graphics.newQuad(0, 0, x1 - x0, y1 - y0, image:getDimensions()) }
      pictures[name] = at
    end
    at.quad:setViewport(qx + x0, qy + y0, at.width, at.height)
    return at, at.quad, NONE, 0
  end

  Gen5.pose = function(self, id, time, back, speaking, shut)
    if type(id) ~= "string" and not shut then
      local at, quad, frame, age = guard("picture", picture, self, id, time, back)
      if at then return at, quad, frame, age end
    end
    return own.pose(self, id, time, back, speaking, shut)
  end

  local function inBattle(is, fn, ...)
    local was = battle
    battle = is
    local ok, err = pcall(fn, ...)
    battle = was
    if not ok then error(err, 0) end
    return err
  end
  local SPRITE_KIND = 11        -- Art:sprite(id, x, y, scale, time, back, bottom, speaking, sink, shut, kind)
  Gen5.sprite = function(self, ...)
    return inBattle(select(SPRITE_KIND, ...) == "battle", own.sprite, self, ...)
  end
  Gen5.shadow = function(self, ...) return inBattle(true, own.shadow, self, ...) end

  -- the lowest row and the middle of the game's still picture: ours stands there
  local spots = {}
  local function spotOf(self, mon, back)
    local id = mon.id .. ":" .. tostring(mon.form or 0) .. (back and "b" or "f") .. (mon.gender == 1 and "F" or "")
    if spots[id] then return spots[id] end
    local g = love.graphics
    local canvas = g.newCanvas(STILL, STILL, { dpiscale = 1 })
    g.push("all")
    g.reset()
    g.setCanvas(canvas)
    local ok = pcall(own.still, self, mon, STILL / 2, STILL / 2, 1, back)
    g.pop()
    local x0, x1, y1 = STILL, -1, -1
    if ok then
      local data = canvas:newImageData()
      for y = 0, STILL - 1 do
        for x = 0, STILL - 1 do
          local _, _, _, a = data:getPixel(x, y)
          if a > 0 then x0, x1, y1 = math.min(x0, x), math.max(x1, x), y end
        end
      end
      data:release()
    end
    canvas:release()
    spots[id] = y1 >= 0 and { x = math.floor((x0 + x1 + 1) / 2) - STILL / 2, y = y1 + 1 - STILL / 2 }
      or { x = 0, y = STILL / 2 }
    return spots[id]
  end

  local function still(self, mon, x, y, scale, back)
    local DSArt = DS.module("src.mods.DSArt")
    if DSArt and DSArt.sprite(mon.id, back, nil, nil, mon.shiny) then return false end
    local at, quad = picture(self, mon, nil, back)
    if not at then return false end
    local spot = spotOf(self, mon, back)
    scale = scale or 1
    love.graphics.draw(at.image, quad, x + scale * spot.x, y + scale * spot.y, 0, scale, scale, at.origin, at.rest)
    return true
  end
  Gen5.still = function(self, mon, x, y, scale, back)
    if guard("still picture", inBattle, false, still, self, mon, x, y, scale, back) then return end
    return own.still(self, mon, x, y, scale, back)
  end

  -- (ours is on its middle already)
  Gen5.lean = function(self, mon, back)
    if not self.path and guard("place", Gen5.keyOf, DS, atlas, mon, back) then return 0 end
    return own.lean(self, mon, back)
  end

  for name in pairs(own) do Art[name] = Gen5[name] end
  DS.installIcons(atlas, GEN)
  return true
end

--- Puts the game's own functions back: the session is over (`session.ending`), and the next one may
--- run without this mod.
function Gen5.uninstall(DS, Art)
  DS.uninstallIcons()
  local own = type(Art) == "table" and Art.__wooble
  if not own then return end
  for name, fn in pairs(own) do
    if Art[name] == Gen5[name] then Art[name] = fn end
  end
  Art.__wooble = nil
end

return Gen5
