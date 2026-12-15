-- What Red / Blue / Yellow (src/gen1.lua) and Gold / Silver / Crystal (src/gen2.lua) share: how a
-- Pokemon of those games finds its art in the atlas, and the frame their screens are handed.
-- The save editor uses it too, for their saves (src/editor.lua).
--
-- They name a species by its id (mon.species = "ABRA"), so a pic is found by id, then by the
-- base species of a form the atlas has no art for (a Mega shows its base), then by dex number
-- (Atlas keyFor). Their screens draw a pic as a plain image the size of its box, in Game Boy
-- pixels, so every frame comes from Atlas boxFrame, fitted to that box. Everything else follows
-- FireRed to Emerald (src/hooks.lua): the same options (atlas.opt), the same animation clock, and
-- shiny and female art wherever there is some.

local Classic = {}

Classic.lastDex = 151        -- the cart's last species (Gen2.install: 251)

function Classic.require(name)
  local ok, m = pcall(require, name)
  return ok and type(m) == "table" and m or nil
end

--- Replaces T[name] with make(current). Asked again on every install: a function that is no
--- longer ours (a mod that loaded later put its own there, the National Dex's Pokedex page)
--- is wrapped in turn, and ours is never wrapped twice. True when ours is in place.
function Classic.wrap(T, name, make)
  if type(T) ~= "table" or type(T[name]) ~= "function" then return false end
  T.__woobleSprites = type(T.__woobleSprites) == "table" and T.__woobleSprites or {}
  if T.__woobleSprites[name] == T[name] then return true end
  local fn = make(T[name])
  T[name] = fn
  T.__woobleSprites[name] = fn
  return true
end

-- ------- which art

local function recordOf(data, species)
  local def = type(data) == "table" and type(data.pokemon) == "table" and data.pokemon[species] or nil
  return type(def) == "table" and def or nil
end

--- The atlas key of a species id: the id itself, else its record's base species (a form with
--- no art), else its dex number.
function Classic.keyOf(atlas, data, species)
  if species == nil then return nil end
  local def = recordOf(data, species)
  return atlas.keyFor(species, def and tonumber(def.dex) or nil, def and def.baseSpecies or nil)
end

--- By its DVs, as Gold and Silver tell (the engine keeps the rule for Red / Blue / Yellow, which
--- have no shiny Pokemon); a mod may also set mon.shiny.
function Classic.shinyOf(mon)
  if type(mon) ~= "table" then return false end
  if mon.shiny ~= nil then return mon.shiny == true end
  if type(mon.dvs) ~= "table" then return false end
  local Stats = Classic.require("src.pokemon.Stats")
  if not (Stats and type(Stats.isShiny) == "function") then return false end
  local ok, shiny = pcall(Stats.isShiny, mon.dvs)
  return ok and shiny == true
end

--- (Gold / Silver / Crystal's, or a National Dex mod's, gender fields)
function Classic.femaleOf(mon)
  if type(mon) ~= "table" then return false end
  return mon.isFemale == true or mon.gender == "female" or mon.gender == "F" or mon.sex == "female"
end

--- The key of a Pokemon's own art: its species', or its female sheet's for a female with one.
function Classic.monKey(atlas, data, species, mon)
  local key = Classic.keyOf(atlas, data, species)
  if key and Classic.femaleOf(mon) then return atlas.femaleKey(key) or key end
  return key
end

--- The key of a Pokemon's party icon, or nil when it has none (an egg, no art): its own, or its
--- species' (a female sheet has no icon).
function Classic.iconKey(atlas, data, species, mon)
  if type(mon) == "table" and mon.isEgg then return nil end
  local key = Classic.monKey(atlas, data, species, mon)
  if key and not atlas.icon(key) then key = Classic.keyOf(atlas, data, species) end
  return key and atlas.icon(key) and key or nil
end

--- The variant to draw: the shiny one when the Pokemon is shiny and the atlas has it.
function Classic.variantFor(atlas, key, side, shiny)
  if shiny and atlas.cell(key, side .. "_shiny") then return side .. "_shiny" end
  return side
end

--- Does a battle show our art for this species? With BATTLE SPRITES off only where the game has
--- no pic of its own: a species past the cart's last, or a form (as gameBattlePic in
--- src/hooks.lua does for Gen 3).
function Classic.battleArt(atlas, data, species)
  if atlas.opt("enable_battle_sprites", true) ~= false then return true end
  local def = recordOf(data, species)
  if not def then return false end
  local base = def.baseSpecies
  return (tonumber(def.dex) or 0) > Classic.lastDex or (base ~= nil and base ~= species)
end

-- ------- the frame

--- The frame of `species` playing now, for one side ("front" / "back") in a w x h box, or nil
--- when the atlas has no art for it. `mon` (optional) picks shiny and female art; `extra` is a
--- screen's boxFrame options (shadow, mirror, shades ...).
function Classic.frame(atlas, data, species, side, w, h, mon, extra)
  local key = Classic.monKey(atlas, data, species, mon)
  if not key then return nil end
  local variant = Classic.variantFor(atlas, key, side, Classic.shinyOf(mon))
  local cell = atlas.cell(key, variant)
  if not cell then return nil end
  return atlas.boxFrame(key, variant, atlas.frameIndex(cell), w, h, extra)
end

--- A battle frame in a box x box box: Classic.frame with the contact shadow, and for the player's
--- Pokemon 3DB FRONTAL / 3DB FLIP (its front, optionally facing the foe). `shaded`: in the four
--- shades, for the game to colour; else tagged for WoobleView, which redraws it at window
--- resolution in the original battle screen.
function Classic.battleFrame(atlas, data, species, back, box, mon, shaded, dpi)
  local frontal = back and atlas.opt("battle_frontal", false) == true
  return Classic.frame(atlas, data, species, back and not frontal and "back" or "front", box, box, mon, {
    shadow = true, shades = shaded, dpi = dpi,
    mirror = frontal and atlas.opt("battle_front_flip", false) == true,
    hdSide = not shaded and (back and "player" or "enemy") or nil,
  })
end

--- Frame `f` (nil: the one playing now) of a key's art at its own size, cut to the art's box over
--- the whole animation: (image, width, height), or nil.
function Classic.naturalFrame(atlas, key, variant, f)
  local cell = atlas.cell(key, variant)
  if not cell then return nil end
  local w = (tonumber(cell.ux1) or cell.fs) - (tonumber(cell.ux0) or 0)
  local h = (tonumber(cell.uy1) or cell.fs) - (tonumber(cell.uy0) or 0)
  local img = atlas.boxFrame(key, variant, f or atlas.frameIndex(cell), w, h)
  if not img then return nil end
  return img, w, h
end

-- ------- the exports

--- What other mods (OmniUI, NaviPlay, WoobleDex ...) read for portraits and party icons, with
--- the names, arguments and results g9-battle-sprites gave them. `dataOf()` -> the game's data
--- (nil before a game is up); `speciesOf(mon)` -> the id to look its art up by. src/gen1.lua and
--- src/gen2.lua add `drawSummaryFrame`.
function Classic.exports(atlas, dataOf, speciesOf)
  local ex = {}
  local function keyOfMon(mon)
    if type(mon) ~= "table" or mon.isEgg == true then return nil end
    return Classic.monKey(atlas, dataOf(), speciesOf(mon), mon)
  end
  local function iconOf(mon, frame)
    local key = type(mon) == "table" and Classic.iconKey(atlas, dataOf(), speciesOf(mon), mon)
    if not key then return nil end
    frame = tonumber(frame)
    local f = frame and math.max(0, math.min(1, math.floor(frame))) or atlas.frameIndex({ frames = 2 })
    return atlas.icon(key), f, key
  end

  --- The front art's first frame at 1:1, cut to the art:
  --- (image, width, height, box = the whole image, head = 0), or nil when there is none.
  ex.frontArt = function(mon)
    local key = keyOfMon(mon)
    if not key then return nil end
    local img, w, h = Classic.naturalFrame(atlas, key,
      Classic.variantFor(atlas, key, "front", Classic.shinyOf(mon)), 0)
    if not img then return nil end
    return img, w, h, { x = 0, y = 0, w = w, h = h }, 0
  end

  --- The engine's battle.mon_pic hook, asked at the art's natural size (ctx.natural: NaviPlay's
  --- MODDED pictures for Pokemon-Amie and Super Training): the frame of ctx.mon's front or back
  --- art playing now, at 1:1, so a caller sampling the clock (NaviPlay's stillPic) finds the
  --- resting pose. nil (the caller's own picture) where a battle shows the game's own pic, when
  --- the request is not a natural-size one, or there is no art.
  ex.monPic = function(ctx)
    if type(ctx) ~= "table" or ctx.natural ~= true then return nil end
    local mon = type(ctx.mon) == "table" and ctx.mon or { species = ctx.species }
    local key = keyOfMon(mon)
    if not (key and Classic.battleArt(atlas, dataOf(), mon.species)) then return nil end
    local shiny = ctx.shiny
    if type(shiny) ~= "boolean" then shiny = Classic.shinyOf(mon) end
    local side = ctx.side == "back" and "back" or "front"
    return (Classic.naturalFrame(atlas, key, Classic.variantFor(atlas, key, side, shiny)))
  end

  --- The party icon at its own detail: (quads = { full = quad }, image, cell pixels, box of its
  --- opaque pixels in the cell), or nil when there is none. `frame` (0-based) picks one frame,
  --- else the one playing now.
  ex.iconArtHD = function(mon, frame)
    local entry, f, key = iconOf(mon, frame)
    if not entry then return nil end
    return { full = entry.quads[f] or entry.quads[0] }, entry.image, entry.w, atlas.iconBox(key, f)
  end

  --- The same icon, for callers that draw it in a 16x16 slot: (quads, image, cell pixels).
  ex.iconArt16 = function(mon, frame)
    local entry, f = iconOf(mon, frame)
    if not entry then return nil end
    return { full = entry.quads[f] or entry.quads[0] }, entry.image, entry.w
  end
  return ex
end

return Classic
