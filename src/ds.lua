-- What the two DS modules share (src/gen4.lua, src/gen5.lua): the species that mods add to those
-- games (src.core.game4 / game5.Species: WoobleDex's), by their id, and their icons.

local DS = {}

function DS.module(name)
  local ok, m = pcall(require, name)
  return ok and type(m) == "table" and m or nil
end
local module = DS.module

--- The id of a species that a mod added, or nil. Its number says nothing by itself: a mod's own
--- creature may have any, and shows what its mod gave it.
function DS.addedId(gen, species)
  local Species = module("src.core.game" .. gen .. ".Species")
  if not (Species and Species.added and Species.added(species)) then return nil end
  local host, records = module("src.mods.DSHost"), module("src.mods.DSRecords")
  local game = host and host.game()
  if not (game and records) then return nil end
  local ok, id = pcall(records.id, species, "species", gen, game.data)
  return ok and id or nil
end

--- The atlas key of an added species, or nil.
function DS.addedKey(atlas, gen, species)
  local id = DS.addedId(gen, species)
  return id and atlas.keyFor(id) or nil
end

--- The icons of added species: DSArt.iconSheet(species, mon, name) -> claimed, sheet, where a sheet
--- is an image and its two frames ([0], [1]). One that a hook or the species' own mod answers for
--- is left alone, and so are the game's own species and Eggs.
function DS.installIcons(atlas, gen)
  local DSArt = module("src.mods.DSArt")
  if not (DSArt and type(DSArt.iconSheet) == "function") or DSArt.iconSheet == DS.iconSheet then return end
  local own = DSArt.__woobleIconSheet or DSArt.iconSheet
  DSArt.__woobleIconSheet = own
  local sheets = {}             -- (an entry of the atlas -> its sheet)
  local function ours(species, mon)
    if type(species) ~= "number" or mon and mon.egg then return nil end
    local key = DS.addedKey(atlas, gen, species)
    local entry = key and atlas.icon(key)
    if not entry then return nil end
    if not sheets[entry] then
      sheets[entry] = { image = entry.image, w = entry.w, h = entry.h or entry.w,
        [0] = entry.quads[0], [1] = entry.quads[1] or entry.quads[0] }
    end
    return sheets[entry]
  end
  DS.iconSheet = function(species, mon, name)
    local claimed, sheet = own(species, mon, name)
    if claimed then return claimed, sheet end
    local ok, mine = pcall(ours, species, mon)
    if ok and mine then return true, mine end
    return claimed, sheet
  end
  DSArt.iconSheet = DS.iconSheet
end

function DS.uninstallIcons()
  local DSArt = module("src.mods.DSArt")
  if not (DSArt and DSArt.__woobleIconSheet) then return end
  if DSArt.iconSheet == DS.iconSheet then DSArt.iconSheet = DSArt.__woobleIconSheet end
  DSArt.__woobleIconSheet = nil
end

return DS
