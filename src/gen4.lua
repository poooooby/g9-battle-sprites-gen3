-- HeartGold / SoulSilver (the engine's DS host, API 3): the atlas's art wherever the game draws a
-- Pokemon's picture.
--
-- Every one of them comes from one function, src.core.game4.battle.Portrait.get(cart, look, back,
-- frame, female, shiny, kind, mon), an 80 x 80 image: battles (`kind` "battle", and
-- "battle_anim" while a move plays), the summary, the Pokedex, evolution, hatching, trades, the
-- Hall of Fame ... It is replaced here. The icons stay the game's own for its own species, as in
-- FireRed to Emerald; those a mod added (src.core.game4.Species: WoobleDex's #494 on, and its forms)
-- get ours, through src.mods.DSArt.iconSheet. Added ones are looked up by their id only: a mod's
-- own creature may have any number, and shows what its mod gave it.
--
--   look    species + Species.FORM x form (Spinda: its personality in place of the form).
--           FORM is 10000; engines before 0.4.27 had no such field and used 1000
--   frame   a cel number, or a pose (Portrait.pose): `fade` / `color` (a Ball's light, an
--           evolution's white) and `mosaic` are in the picture itself, so the frame is made with
--           them; its movement (x, y, rotation, size) is the screen's to draw
--
-- Where it stands: the cart keeps how many rows are empty under each picture's feet
-- (Portrait.lift), and its screens lower the picture by that. Our art's feet go on that same row,
-- so it stands, hovers (shadowHeight), sinks and lands where the game's own picture does.

local Gen4 = {}

local BOX = 80                  -- the game's picture
local LAST = 493                -- past it: 494 is an Egg, and from 552 on those mods added
local SPINDA = 327
local TEXT_TOP = 144            -- the battle's text box, on the 192-row screen
local BACK_Y, FRONT_Y = 112, 50 -- the middle of a back / front picture, before `lift`
local HEAD = 4                  -- rows kept free above a foe's head
-- Screens with room around the picture, which they draw whole: how far an animation may reach past
-- its box there, px each side. (Without it wide wings shrank the whole Pokemon: Lugia to half.)
local SPILL = { dex = 12, summary = 12, evolution = 12 }

local LETTERS = { [0] = "UNOWN" }
for i = 1, 25 do LETTERS[i] = "UNOWN_" .. string.char(65 + i) end
LETTERS[26], LETTERS[27] = "UNOWN_EMARK", "UNOWN_QMARK"

-- the atlas id of each form the game has (its form number; src/core/game4/Forms.lua). A form that
-- is not here, or that the atlas has no art for, keeps the game's own picture.
Gen4.FORMS = {
  [172] = { "PICHU_SPIKY_EARED" },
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
  -- (by type number; 9 is the ??? type)
  [493] = { "ARCEUS_FIGHTING", "ARCEUS_FLYING", "ARCEUS_POISON", "ARCEUS_GROUND", "ARCEUS_ROCK",
    "ARCEUS_BUG", "ARCEUS_GHOST", "ARCEUS_STEEL", false, "ARCEUS_FIRE", "ARCEUS_WATER",
    "ARCEUS_GRASS", "ARCEUS_ELECTRIC", "ARCEUS_PSYCHIC", "ARCEUS_ICE", "ARCEUS_DRAGON", "ARCEUS_DARK" },
}

local function module(name)
  local ok, m = pcall(require, name)
  return ok and type(m) == "table" and m or nil
end

--- What a form counts for in a `look`.
function Gen4.formStep()
  local Species = module("src.core.game4.Species")
  return Species and tonumber(Species.FORM) or 1000
end

--- The id of a species that a mod added, or nil. Its number says nothing by itself.
function Gen4.addedId(cart, species)
  local Species = module("src.core.game4.Species")
  if not (cart and Species and Species.added and Species.added(species)) then return nil end
  local Ids = module("src.mods.gen4.Ids")
  local ok, id = pcall(function() return Ids.of(cart):name("species", species) end)
  return ok and id or nil
end

--- The atlas key and variant of a `look`, or nil: the game's own picture.
function Gen4.keyOf(atlas, look, back, female, shiny, cart)
  look = tonumber(look)
  if not look then return nil end
  local step = Gen4.formStep()
  local species = look % step
  local form = species == SPINDA and 0 or math.floor(look / step)
  if species < 1 then return nil end
  local key
  if species > LAST then
    local id = Gen4.addedId(cart, species)
    key = id and atlas.keyFor(id) or nil
  elseif form > 0 then
    local id = Gen4.FORMS[species] and Gen4.FORMS[species][form]
    key = id and atlas.keyFor(id) or nil
  else
    key = atlas.keyFor(nil, species)
  end
  if not key then return nil end
  if female then key = atlas.femaleKey(key) or key end
  local side = back and "back" or "front"
  if shiny and atlas.cell(key, side .. "_shiny") then return key, side .. "_shiny" end
  return atlas.cell(key, side) and key or nil, side
end

--- Puts our pictures in Portrait. Asked again on every install; the game's own function is kept
--- on the module, so a second copy of this mod never wraps the first.
function Gen4.install(atlas, Portrait)
  if type(Portrait) ~= "table" or type(Portrait.get) ~= "function" then return false end
  if Portrait.get == Gen4.get then return true end
  local own = Portrait.__woobleGet or Portrait.get
  Portrait.__woobleGet = own

  local lifts = setmetatable({}, { __mode = "k" })
  local function liftOf(cart, look, back, female)
    local list = lifts[cart]
    if not list then
      list = {}
      lifts[cart] = list
    end
    local at = (look % Gen4.formStep() == SPINDA and SPINDA or look) * 4 + (back and 2 or 0) + (female and 1 or 0)
    if not list[at] then list[at] = tonumber(Portrait.lift(cart, look, back, female)) or 0 end
    return list[at]
  end

  local function picture(cart, look, back, frame, female, shiny, kind)
    local battle = kind == "battle" or kind == "battle_anim"
    local species = look % Gen4.formStep()
    -- (off: the game's own pictures, but it has none of an added species)
    if battle and species <= LAST and atlas.opt("enable_battle_sprites", true) == false then return nil end
    local key, variant = Gen4.keyOf(atlas, look, back, female, shiny, cart)
    if not key then return nil end
    local lift = liftOf(cart, look, back, female)
    local ground = BOX - lift
    local spec = { box = BOX, feet = ground, ground = ground, wide = battle, spill = SPILL[kind] }
    if battle and back then
      -- on the same line against the text box as FireRed's backs (`byo`: that game's own offset for
      -- the species, taken off its `bfl`; there is none here)
      local cell = atlas.cell(key, variant)
      local line = (tonumber(cell.bfl) or atlas.backFeet) + (tonumber(cell.byo) or 0)
      spec.feet = TEXT_TOP + line - 64 - (BACK_Y + lift - BOX / 2)
    elseif battle then
      local timing = Portrait.timing(cart, species, false)
      spec.room = FRONT_Y + BOX / 2 - (tonumber(timing and timing.shadowHeight) or 0) - HEAD
    end
    if type(frame) == "table" then
      spec.fade, spec.color, spec.mosaic = frame.fade, frame.color, frame.mosaic
    end
    return atlas.standFrame(key, variant, atlas.frameIndex(atlas.cell(key, variant)), spec)
  end

  Gen4.get = function(cart, look, back, frame, female, shiny, kind, mon)
    local ok, img = pcall(picture, cart, look, back and true or false, frame, female, shiny, kind)
    if ok and img then return img end
    if not ok and not Gen4.failed then
      Gen4.failed = true
      if atlas.warn then atlas.warn("HeartGold picture: " .. tostring(img)) end
    end
    return own(cart, look, back, frame, female, shiny, kind, mon)
  end
  Portrait.get = Gen4.get
  -- (the battle keeps the function it was loaded with)
  local ok, Battle = pcall(require, "src.core.game4.battle.Encounter")
  if ok and type(Battle) == "table" and Battle.portrait then Battle.portrait = Gen4.get end
  Gen4.installIcons(atlas)
  return true
end

--- The icons of the species mods added: DSArt.iconSheet(species, mon, name) -> claimed, sheet, where
--- a sheet is an image and its two frames ([0], [1]). One that a hook or the species' own mod
--- answers for is left alone.
function Gen4.installIcons(atlas)
  local DSArt = module("src.mods.DSArt")
  if not (DSArt and type(DSArt.iconSheet) == "function") or DSArt.iconSheet == Gen4.iconSheet then return end
  local own = DSArt.__woobleIconSheet or DSArt.iconSheet
  DSArt.__woobleIconSheet = own
  local sheets = setmetatable({}, { __mode = "k" })     -- (an entry of the atlas -> its sheet)
  local function ours(species, mon)
    if type(species) ~= "number" or species <= LAST or mon and mon.egg then return nil end
    local host = module("src.mods.DSHost")
    local game = host and host.game()
    local id = game and Gen4.addedId(game.cart, species)
    local key = id and atlas.keyFor(id)
    local entry = key and atlas.icon(key)
    if not entry then return nil end
    if not sheets[entry] then
      sheets[entry] = { image = entry.image, w = entry.w, h = entry.h or entry.w,
        [0] = entry.quads[0], [1] = entry.quads[1] or entry.quads[0] }
    end
    return sheets[entry]
  end
  Gen4.iconSheet = function(species, mon, name)
    local claimed, sheet = own(species, mon, name)
    if claimed then return claimed, sheet end
    local ok, mine = pcall(ours, species, mon)
    if ok and mine then return true, mine end
    return claimed, sheet
  end
  DSArt.iconSheet = Gen4.iconSheet
end

--- Puts the game's own function back: the session is over (`session.ending`), and the next one may
--- run without this mod. The engine drops a mod's hooks itself, but not this.
function Gen4.uninstall(Portrait)
  local DSArt = module("src.mods.DSArt")
  if DSArt and DSArt.__woobleIconSheet then
    if DSArt.iconSheet == Gen4.iconSheet then DSArt.iconSheet = DSArt.__woobleIconSheet end
    DSArt.__woobleIconSheet = nil
  end
  local own = type(Portrait) == "table" and Portrait.__woobleGet
  if not own then return end
  if Portrait.get == Gen4.get then Portrait.get = own end
  Portrait.__woobleGet = nil
  local ok, Battle = pcall(require, "src.core.game4.battle.Encounter")
  if ok and type(Battle) == "table" and Battle.portrait == Gen4.get then Battle.portrait = own end
end

return Gen4
