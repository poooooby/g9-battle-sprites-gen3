-- WoobleSpritePack (g9-battle-sprites-gen3): animated true-colour battle pics, Pokedex and
-- summary front pics for every species, #1-1025, and party icons, from Red to White.
--
-- Everything is drawn from the atlases in assets/atlas/ (built by
-- tools/build_atlas.py). On FireRed to Emerald the game's own party icons for #1-386 are kept.
-- Unown's letters have a sheet each, at the cart's letter slots, and Castform's weather looks too.
--
-- Module map:
--   src/atlas.lua     every game: reads the atlases, renders animation frames, builds icons
--   src/hooks.lua     FireRed to Emerald: wraps Pokemon.frontPic / backPic / icon
--   src/trainers.lua  ... their animated trainers, and src/vs.lua the VS screens
--   src/classic.lua   Red to Crystal: which art a Pokemon gets, its frame, the exports
--   src/gen1.lua      ... Red / Blue / Yellow's screens
--   src/gen2.lua      ... Gold / Silver / Crystal's screens
--   src/gen4.lua      HeartGold / SoulSilver: every picture of a Pokemon
--   src/gen5.lua      Black / White: the same
--   src/ds.lua        both: the species mods add, and their icons
--   src/editor.lua    the save editor's pictures with a Red to Crystal save
--   src/api.lua       mod.exports

local function loadSibling(mod, name)
  local source = mod:read(name)
  if not source then
    mod.log:error("%s is missing -- reinstall the mod", name)
    return nil
  end
  local chunk, err = load(source, "@" .. mod.path .. "/" .. name)
  if not chunk then
    mod.log:error("%s failed to compile (%s) -- reinstall the mod", name, tostring(err))
    return nil
  end
  local ok, result = pcall(chunk)
  if not ok then
    mod.log:error("%s errored while loading (%s) -- reinstall the mod", name, tostring(result))
    return nil
  end
  return result
end

-- Is the save editor the host? Only while it is open: its App has a session from App.load (made
-- before it loads mods) until App.unload, and closing it evicts its modules. Its require path
-- stays set for the rest of the run, so `require("Gen")` alone would also answer yes in a game
-- started after the editor was opened (a Red to Crystal game then got the Gen 3 hooks, and drew
-- the game's own pics). (Mods have no `package`: in such a game App is loaded afresh, with no
-- session.)
local function inEditor()
  local okG, Gen = pcall(require, "Gen")
  if not (okG and type(Gen) == "table" and type(Gen.bindGame3Data) == "function") then return false end
  local okA, App = pcall(require, "App")
  if not (okA and type(App) == "table" and type(App.getState) == "function") then return false end
  local ok, S = pcall(App.getState)
  return ok and S ~= nil
end

-- The generation being played: 1, 2, 4 or 5 from the engine's version, else 3. The save editor is a
-- Gen 3 host whatever the version module says (its default version is Red's).
local function generation(mod)
  if inEditor() then return 3 end
  local own = mod and tonumber(mod.generation)       -- (API 3 names the host's generation)
  if own then return (own == 1 or own == 2 or own == 4 or own == 5) and own or 3 end
  local ok, GameVersion = pcall(require, "src.core.GameVersion")
  if not (ok and type(GameVersion) == "table" and type(GameVersion.generation) == "function") then
    return 3
  end
  local okG, gen = pcall(GameVersion.generation)
  gen = okG and tonumber(gen) or 3
  return (gen == 1 or gen == 2 or gen == 4 or gen == 5) and gen or 3
end

-- Every game takes the same options (options.lua) but these: ANIMATED TRAINERS is FireRed to
-- Emerald's, and the DS games have no 3D battle mod to show your Pokemon's front to.
local NOT_LISTED = {
  [1] = { animated_trainers = true }, [2] = { animated_trainers = true }, [3] = {},
  [4] = { animated_trainers = true, battle_frontal = true, battle_front_flip = true },
  [5] = { animated_trainers = true, battle_frontal = true, battle_front_flip = true },
}

-- HeartGold / SoulSilver (src/gen4.lua) and Black / White (src/gen5.lua): one module of the game
-- draws every picture of a Pokemon. src/ds.lua is what both share.
local DS_ART = { [4] = "src.core.game4.battle.Portrait", [5] = "src.core.game5.battle.Art" }
local function playDS(mod, gen, Api, Atlas)
  local DS = loadSibling(mod, "src/ds.lua")
  local Game = DS and loadSibling(mod, "src/gen" .. gen .. ".lua")
  local atlas = Game and Atlas.new(mod, function(path) return loadSibling(mod, path) end)
  if Game and not atlas then mod.log:error("data/atlas_index.lua is missing -- reinstall the mod") end
  local done = false
  if atlas then
    atlas.option = function(key) return mod.options:get(key) end
    atlas.warn = function(message) mod.log:warn("%s", message) end
    local ok, art = pcall(require, DS_ART[gen])
    done = ok and Game.install(DS, atlas, art)
    if done then
      mod.log:info("Gen %d: hooked every Pokemon picture", gen)
    else
      mod.log:error("the Gen %d picture module is not available -- no sprites will draw", gen)
    end
  end
  mod.events:on("session.ending", function()
    local ok, art = pcall(require, DS_ART[gen])
    if done and ok then Game.uninstall(DS, art) end
    done = false
  end)
  Api(mod, { active = done, atlas = function() return atlas end })
end

-- A hook the engine does not call itself: API 3 refuses a name that is not in its own list, so
-- it goes on the engine's hook bus directly, under this mod's id (released with it).
local function wrapOwnHook(mod, name, fn)
  local ok = pcall(function() mod.hooks:wrap(name, fn) end)
  if ok then return true end
  local okR, Runtime = pcall(require, "src.mods.Runtime")
  local bus = okR and type(Runtime) == "table" and Runtime.hooks or nil
  if not (type(bus) == "table" and type(bus.wrap) == "function") then return false end
  return (pcall(bus.wrap, bus, name, fn, 0, mod.id))
end

-- Gen 1 / 2: the same atlas, fitted to those games' pic boxes (src/classic.lua, with src/gen1.lua
-- or src/gen2.lua for the game's screens).
local function playClassic(mod, gen, Api, Atlas)
  local Classic = loadSibling(mod, "src/classic.lua")
  local Screens = Classic and loadSibling(mod, gen == 2 and "src/gen2.lua" or "src/gen1.lua")
  local atlas, logged = nil, nil
  local function install()
    if not Screens then return end
    if not atlas then
      atlas = Atlas.new(mod, function(path) return loadSibling(mod, path) end)
      if not atlas then
        mod.log:error("data/atlas_index.lua is missing -- reinstall the mod")
        Screens = nil
        return
      end
      atlas.option = function(key) return mod.options:get(key) end
    end
    local done = table.concat(Screens.install(atlas, Classic), ", ")
    if done ~= "" and done ~= logged then
      logged = done
      mod.log:info("Gen %d: hooked %s", gen, done)
    end
  end
  -- WoobleView (gen3-hd-sprites, optional): the battle frames are tagged for it (Atlas
  -- boxFrame's hdSide), and it redraws them at window resolution in the original battle screen
  local function linkHd()
    if not atlas then return end
    local hd = mod:find("gen3-hd-sprites")
    local ex = hd and hd.exports
    atlas.hd = (type(ex) == "table" and type(ex.tag) == "function" and type(ex.enabled) == "function")
      and ex or nil
  end
  local game = nil
  mod.events:on("game.ready", function(ev)
    game = ev and ev.game or game
    install()
    linkHd()
  end, 0)
  -- (the library may finish installing after this mod's game.ready ran)
  mod.events:on("battle.started", function() pcall(linkHd) end)
  -- (a screen another mod replaces after this one loaded is wrapped once it is pushed)
  -- (and WoobleView linked for the Pokedex / summary, which may be opened before any battle)
  mod.events:on("screen.pushed", function()
    pcall(install)
    pcall(linkHd)
  end)
  pcall(install)
  Api(mod, { active = Screens ~= nil, atlas = function() return atlas end })
  -- the exports other mods read (src/classic.lua Classic.exports)
  if Screens then
    local function dataOf()
      local g = game or mod.game
      return type(g) == "table" and g.data or nil
    end
    local ex = nil
    local function exports()
      if not atlas then return nil end
      ex = ex or Screens.exports(atlas, dataOf)
      return ex
    end
    for _, name in ipairs({ "frontArt", "iconArtHD", "iconArt16", "drawSummaryFrame" }) do
      mod.exports[name] = function(...)
        local e = exports()
        if not e then return nil end
        return e[name](...)
      end
    end
    -- the engine's seam for a sprite mod's pictures outside the game's own screens: answered at
    -- natural size (NaviPlay's MODDED pictures); any other request gets the caller's own
    if mod.hooks and mod.hooks.wrap then
      wrapOwnHook(mod, "battle.mon_pic", function(nxt, img, ctx)
        local e = exports()
        local ok, pic = pcall(function() return e and e.monPic(ctx) end)
        if ok and pic then return pic end
        return nxt(img, ctx)
      end)
    end
  end
end

return function(mod)
  local Hooks = loadSibling(mod, "src/hooks.lua")
  local Api = loadSibling(mod, "src/api.lua")
  local Atlas = loadSibling(mod, "src/atlas.lua")
  if not (Hooks and Api and Atlas) then return end

  -- the options (options.lua, also the manifest's options_schema): the in-game Mod Manager lists
  -- the ones this game uses (the launcher, which knows no game, reads options.lua itself and
  -- lists them all)
  local gen = generation(mod)
  local schema = loadSibling(mod, "options.lua")
  local skip = NOT_LISTED[gen]
  if type(schema) == "table" and next(skip) then
    local rows = {}
    for _, row in ipairs(schema) do
      if type(row) == "table" and not skip[row.key] then rows[#rows + 1] = row end
    end
    schema = rows
  end
  if type(schema) == "table" and mod.options and mod.options.define then
    local ok, err = pcall(mod.options.define, mod.options, schema)
    if not ok then mod.log:warn("options could not be defined: %s", tostring(err)) end
  end

  if gen >= 4 then return playDS(mod, gen, Api, Atlas) end
  if gen ~= 3 then return playClassic(mod, gen, Api, Atlas) end

  -- national_dex_gen3 is optional: without it the species slots are simply
  -- never asked for, and the hooks answer nothing. Checked once every mod has loaded
  -- (game.ready): national_dex_gen3 lists this mod as optional, so it loads after it.
  local dexChecked = false
  local function checkDex()
    if dexChecked then return end
    dexChecked = true
    if not mod:find("national_dex_gen3") then
      mod.log:info("national_dex_gen3 is not installed -- only species #1-386 to draw")
    end
  end
  local atlas = nil
  -- ANIMATED TRAINERS (src/trainers.lua, src/vs.lua): the pack's animated trainer fronts through
  -- the engine's TrainerPic.front, and (FireRed / LeafGreen: data/trainer_map.lua has no Hoenn VS
  -- art) the HGSS VS screens in place of the transition's effect, drawn over the whole window from
  -- render.hud
  local trainers, vs = nil, nil
  local function installTrainers()
    local Trainers = loadSibling(mod, "src/trainers.lua")
    local VS = loadSibling(mod, "src/vs.lua")
    if not (Trainers and VS) then return end
    local okT, TrainerPic = pcall(require, "src.core.game3.trainer_pic")
    if not (okT and type(TrainerPic) == "table") then return end
    trainers = trainers or Trainers.new(mod, function(path) return loadSibling(mod, path) end, Atlas)
    if not trainers then return end
    trainers.option = function(key) return mod.options:get(key) end
    trainers.inBattle = Hooks._inBattle
    trainers.hd = atlas and atlas.hd or nil
    Trainers.install(trainers, TrainerPic)
    if not vs then
      vs = VS.new(mod, trainers)
      if mod.hooks and mod.hooks.wrap then
        mod.hooks:wrap("render.hud", function(nxt, game, viewport, ...)
          local r = nxt(game, viewport, ...)
          if type(viewport) == "table" then
            local ok, err = pcall(vs.drawHud, viewport.width, viewport.height)
            if not ok then mod.log:warn("VS screen: %s", tostring(err)) end
          end
          return r
        end)
      end
    end
    local okB, BT = pcall(require, "src.core.game3.battle_transition")
    if okB then vs.install(BT) end
  end
  local function install(game)
    if atlas then return end
    atlas = Atlas.new(mod, function(path) return loadSibling(mod, path) end)
    if not atlas then
      mod.log:error("data/atlas_index.lua is missing -- reinstall the mod")
      return
    end
    atlas.option = function(key) return mod.options:get(key) end
    -- (Hooks.fit; a FireRed to Emerald game started after the editor closed is a game)
    Hooks.inEditor = inEditor()
    -- the editor with a Red to Crystal save open loads its pictures itself (src/editor.lua);
    -- there the Gen 3 Pokemon module below is not loaded
    if Hooks.inEditor then
      local Classic = loadSibling(mod, "src/classic.lua")
      local Editor = loadSibling(mod, "src/editor.lua")
      if Classic and Editor and Editor.install(atlas, Classic, Hooks.fit) then
        mod.log:info("save editor: Gen 1 / 2 pictures drawn from the atlas")
      end
    end
    local okPok, Pokemon = pcall(require, "src.core.game3.pokemon")
    if not (okPok and type(Pokemon) == "table") then
      if not Hooks.inEditor then
        mod.log:error("the gen 3 Pokemon module is not available -- no sprites will draw")
      end
      return
    end
    local n = Hooks.install(Pokemon, atlas)
    mod.log:info("hooked %d picture functions", n)
    if type(Pokemon.onReload) == "function" then
      Pokemon.onReload(function() Hooks.install(Pokemon, atlas) end, "g9-battle-sprites-gen3")
    end
    if not Hooks.inEditor then installTrainers() end
  end

  -- gen3-hd-sprites (optional): battle pics are then drawn from the atlas at the window's
  -- resolution, at any size, instead of through the 64x64 canvases' pixel grid
  local hdLogged = false
  local function linkHd()
    if not atlas then return end
    local hd = mod:find("gen3-hd-sprites")
    local ex = hd and hd.exports
    -- linked as soon as the library is there: its enabled(pass) is false until it has
    -- installed, so a pic asked for before then is the plain one
    atlas.hd = (type(ex) == "table" and type(ex.tag) == "function" and type(ex.enabled) == "function")
      and ex or nil
    if trainers then trainers.hd = atlas.hd end
    local ok, active = pcall(function() return atlas.hd and atlas.hd.isActive() end)
    if ok and active and not hdLogged then
      hdLogged = true
      mod.log:info("gen3-hd-sprites found: battle and Pokedex pics are drawn at window resolution")
    end
  end

  -- Ruby / Sapphire draw the player's pic 4 px higher than FireRed / LeafGreen / Emerald
  -- (battle/ui.lua battler_sprite_center): lower the backs by those 4 so the feet line holds
  local function setBackShift()
    local ok, rs = pcall(function()
      local ui = require("src.core.game3.profile").forSession().ui
      return ui and ui.battleSpriteLayout == "rs"
    end)
    Atlas.backShift = (ok and rs) and 4 or 0
    -- the atlas places feet against FireRed's per-species offsets: cancel this game's own
    -- (Emerald's Pidgey hovers 16 px for its flying-pose art, the Gen 9 one stands)
    local okC, shift = pcall(function()
      local PicCoords = require("src.core.game3.battle.pic_coords")
      return Atlas.gameCoordShift(PicCoords.FRLG, PicCoords.active())
    end)
    Atlas.coordShift = (okC and type(shift) == "table") and shift or { front = {}, back = {} }
    local okF, frontY = pcall(function()
      return require("src.core.game3.battle.pic_coords").active().front
    end)
    Atlas.frontY = (okF and type(frontY) == "table") and frontY or {}
  end

  mod.events:on("game.ready", function(ev)
    checkDex()
    setBackShift()
    install(ev and ev.game or mod.game)
    linkHd()
  end, 0)
  -- the library may have finished installing after this mod's game.ready ran
  mod.events:on("battle.started", function()
    linkHd()
    -- each battle's trainers play their strip again once they have slid in
    if trainers then trainers.resetBattle() end
  end)
  -- Also at load: tools that load mods without starting a game (the save
  -- editor) never fire game.ready, and draw species pics through the same
  -- Pokemon.frontPic. install() is idempotent, so the game.ready call above
  -- is then a no-op.
  pcall(install, mod.game)

  Api(mod, { active = true, atlas = function() return atlas end })
end
