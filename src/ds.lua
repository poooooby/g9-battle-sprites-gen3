-- What the two DS modules share (src/gen4.lua, src/gen5.lua): the species that mods add to those
-- games (src.core.game4 / game5.Species: WoobleDex's), by their id, and their icons. Most screens
-- ask DSArt.iconSheet for one; those that read the cartridge's own, which has only the stand-in's,
-- get the same sheet through `readers`.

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
  DS.installReaders(gen)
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
  DS.uninstallReaders()
  local DSArt = module("src.mods.DSArt")
  if not (DSArt and DSArt.__woobleIconSheet) then return end
  if DSArt.iconSheet == DS.iconSheet then DSArt.iconSheet = DSArt.__woobleIconSheet end
  DSArt.__woobleIconSheet = nil
end

-- ------- the screens that read an icon from the cartridge

local ICON = 32                 -- px, of the game's icons

--- The sheet an added species shows (a hook's, its own mod's or ours), or nil.
local function sheetOf(gen, species, mon)
  if type(species) ~= "number" or mon and mon.egg then return nil end
  local Species, DSArt = module("src.core.game" .. gen .. ".Species"), module("src.mods.DSArt")
  if not (Species and Species.added and Species.added(species) and DSArt and DSArt.iconSheet) then return nil end
  local _, sheet = DSArt.iconSheet(species, mon)
  return type(sheet) == "table" and sheet.image and sheet[0] and sheet or nil
end

local function drawSheet(sheet, frame, x, y)
  love.graphics.draw(sheet.image, sheet[frame] or sheet[0], x, y, 0, ICON / sheet.w, ICON / sheet.h)
end

--- An image like the game's tiles of an icon: both frames one over the other, four tiles a row;
--- `rows` of them from tile `first` on.
local function strip(sheet, rows, first)
  local g = love.graphics
  local height = (rows or 4) * 8
  local canvas = g.newCanvas(ICON, height, { dpiscale = 1 })
  canvas:setFilter("nearest", "nearest")
  g.push("all")
  local ok, err = pcall(function()
    g.reset()
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    for frame = 0, 1 do drawSheet(sheet, frame, 0, frame * ICON - (first or 0) / 4 * 8) end
  end)
  g.pop()
  if not ok then error(err, 0) end
  -- (an image of its own: a canvas is empty after the phone took the graphics away)
  local read, data = pcall(function() return canvas:newImageData() end)
  if not (read and data) then return canvas end
  local image = g.newImage(data)
  image:setFilter("nearest", "nearest")
  data:release()
  canvas:release()
  return image
end

-- By generation: module, function, build(own) -> what stands in for it. `own` answers for the
-- game's own species, for Eggs, and where an added one has no icon.
local READERS = {
  -- the naming screen, the Pokedex's list, the save window, the Battle Institute, Poke Transfer
  [5] = {
    { "src.core.game5.Icons", "tiles", function(own)
      return function(cart, mon, rows, first)
        local sheet = sheetOf(5, mon.id, mon)
        if not sheet then return own(cart, mon, rows, first) end
        local ok, image = pcall(strip, sheet, rows, first)
        return ok and image or own(cart, mon, rows, first)
      end
    end },
    { "src.core.game5.Icons", "cell", function(own)
      return function(cart, mon)
        local sheet = sheetOf(5, mon.id, mon)
        if not sheet then return own(cart, mon) end
        return function(x, y) drawSheet(sheet, 0, x - ICON / 2, y - ICON / 2) end
      end
    end },
  },
  -- a letter shows its writer's team
  [4] = {
    { "src.core.game4.mail.Letter", "drawAuthor", function(own)
      return function(self, letter)
        local rest, sheets = {}, nil
        for i = 1, 3 do
          local icon = type(letter.icons) == "table" and letter.icons[i] or nil
          local sheet = icon and sheetOf(4, icon.species, icon.egg and icon or nil)
          if sheet then sheets = sheets or {} sheets[i] = sheet end
          rest[i] = not sheet and icon or false
        end
        if not sheets then return own(self, letter) end
        own(self, setmetatable({ icons = rest }, { __index = letter }))
        love.graphics.setColor(1, 1, 1)
        for i = 1, 3 do
          if sheets[i] then drawSheet(sheets[i], 0, 152 - 40 * i, 144) end
        end
      end
    end },
  },
}

--- Puts them in. The game's own functions are kept on their module, so a second copy of this mod
--- never wraps the first.
local placed = {}
function DS.installReaders(gen)
  for _, row in ipairs(READERS[gen] or {}) do
    local m, name = module(row[1]), row[2]
    if m and type(m[name]) == "function" and not (placed[row] and m[name] == placed[row]) then
      m.__wooble = m.__wooble or {}
      local own = m.__wooble[name] or m[name]
      m.__wooble[name], placed[row] = own, row[3](own)
      m[name] = placed[row]
    end
  end
end

function DS.uninstallReaders()
  local done = {}
  for row, fn in pairs(placed) do
    local m, name = module(row[1]), row[2]
    local own = m and m.__wooble
    if own then
      if m[name] == fn then m[name] = own[name] end
      done[m] = true
    end
    placed[row] = nil
  end
  for m in pairs(done) do m.__wooble = nil end
end

return DS
