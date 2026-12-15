-- Gen 1 (Red / Blue / Yellow): the atlas art on the game's own screens (which art, and the
-- frames: src/classic.lua, shared with Gold / Silver / Crystal).
--
-- The battle's pic is chosen by locals (makeBattler, getImage), so the frame is put in the
-- battler's `sprite` on every draw of the pics layer.
--
--   battle   BattleState.drawPicsLayer   the frame for each battler, every draw
--            BattleState.resolveBattleScale  1 for ours (the frames come at their box's size;
--                                         the game draws its 28x28 back pic at 2x)
--            BattleState.drawBattlerPic  marks the pic's rect true colour for the colour pass
--            BattleState.speciesSprite   notes whom a Transform copies

local Gen1 = {}

local FRONT_BOX = 56         -- the enemy's 7x7-tile pic box
local BACK_BOX = 64          -- the player's back pic (the cart's is 28x28 drawn at 2x), its feet
                             -- on the text box at y 96

local Classic = nil          -- src/classic.lua (Gen1.use)
function Gen1.use(classic) Classic = classic end

-- Colour. The colour pass recolours a pic by its shade unless it keeps the pic's own colours:
-- off the battle screen only with the ADVANCED COLORS (PaletteFX.honorsTrueColor), and in
-- battle in every mode but the mono ones (OG, OG INV, CLASSIC), which re-shade the whole
-- screen. Where it would recolour, the art goes in the Game Boy's four shades (Atlas
-- shadesShader), so the pass colours it as it does the game's own pics, not in blotches.
local function paletteFX()
  local ok, P = pcall(require, "src.render.PaletteFX")
  return ok and type(P) == "table" and P or nil
end
function Gen1.keepsColour()
  local P = paletteFX()
  if not (P and type(P.honorsTrueColor) == "function") then return true end
  local ok, keeps = pcall(P.honorsTrueColor)
  return not ok or keeps == true
end
function Gen1.monoBattle()
  local P = paletteFX()
  if not P then return false end
  if P.mode == "og" or P.mode == "og_inv" or P.mode == "classic" then return true end
  local ok, raw = pcall(function() return type(P.forcesRawGrays) == "function" and P.forcesRawGrays() end)
  return ok and raw == true
end

-- the engine's own fields for the Pokemon Tower ghost's disguise: the pic stays the game's
-- ghost until the Silph Scope reveals what is underneath (species-blind on purpose: a
-- randomizer may put anything there)
local function ghostEncounter(battle)
  return type(battle) == "table" and (battle.ghost == true or battle.scopeReveal == true
    or battle.ghostReveal ~= nil) or false
end

function Gen1.installBattle(atlas, BattleState)
  if type(BattleState) ~= "table" or type(BattleState.drawPicsLayer) ~= "function" then return false end
  if BattleState.__woobleSprites then return true end
  BattleState.__woobleSprites = true

  local ours = setmetatable({}, { __mode = "k" })         -- our frames
  local transformed = setmetatable({}, { __mode = "k" })  -- a Transform's pic -> the species it copies
  -- species shown with our art on a side this draw ("front" / "back"): the scale wrap answers 1
  -- for them (resolveBattleScale is asked with the species, not the pic)
  local managed = { front = {}, back = {} }

  -- The frame into battler.sprite. A pic the engine set since our last frame (a send-out's, or
  -- a Transform's) is remembered, so it can be put back when there is no art for the species.
  local function swap(battle, battler, back)
    if type(battler) ~= "table" or type(battler.mon) ~= "table" then return end
    local cur = battler.sprite
    if cur ~= nil and not ours[cur] then
      battler.__woobleVanilla = cur
      battler.__woobleAs = transformed[cur]
    end
    local species = battler.__woobleAs or battler.mon.species
    local side = back and "back" or "front"
    -- (shaded in the mono modes, where the pics are drawn after the colour pass)
    local frame = Classic.battleArt(atlas, battle.data, species)
      and Classic.battleFrame(atlas, battle.data, species, back, back and BACK_BOX or FRONT_BOX,
                              battler.mon, Gen1.monoBattle())
    if frame then
      ours[frame] = true
      battler.sprite = frame
      managed[side][battler.mon.species] = true
    else
      if battler.__woobleVanilla ~= nil then battler.sprite = battler.__woobleVanilla end
      managed[side][battler.mon.species] = nil
    end
  end

  local function restoreFoe(battler)
    if type(battler) ~= "table" then return end
    if ours[battler.sprite] and battler.__woobleVanilla ~= nil then battler.sprite = battler.__woobleVanilla end
    if type(battler.mon) == "table" then managed.front[battler.mon.species] = nil end
  end

  local ghostFront = false
  local origLayer = BattleState.drawPicsLayer
  function BattleState:drawPicsLayer(...)
    ghostFront = ghostEncounter(self)
    if ghostFront then restoreFoe(self.enemy) else swap(self, self.enemy, false) end
    swap(self, self.player, true)
    local ok, a, b, c = pcall(origLayer, self, ...)
    ghostFront = false
    if not ok then error(a, 0) end
    return a, b, c
  end

  local origScale = BattleState.resolveBattleScale
  if type(origScale) == "function" then
    BattleState.resolveBattleScale = function(data, side, path, species, ...)
      if species ~= nil and managed[side] and managed[side][species]
          and not (ghostFront and side == "front") then
        return 1
      end
      return origScale(data, side, path, species, ...)
    end
  end

  -- the colour pass (SGB / GBC zones) would shade our pic like the game's four-shade one: the
  -- engine's own opt-out marks its rect as true colour (x, y already carry shake and slide)
  local origPic = BattleState.drawBattlerPic
  if type(origPic) == "function" then
    local PaletteFX
    function BattleState:drawBattlerPic(battler, x, y, scale, shakeX, shakeY)
      local img = type(battler) == "table" and battler.sprite
      if img and ours[img] then
        if PaletteFX == nil then
          local okP, m = pcall(require, "src.render.PaletteFX")
          PaletteFX = okP and type(m) == "table" and m or false
        end
        if PaletteFX and PaletteFX.markTrueColor then
          pcall(PaletteFX.markTrueColor, x, y, img:getWidth() * (scale or 1), img:getHeight() * (scale or 1))
        end
      end
      return origPic(self, battler, x, y, scale, shakeX, shakeY)
    end
  end

  local origSpecies = BattleState.speciesSprite
  if type(origSpecies) == "function" then
    function BattleState:speciesSprite(species, isPlayerSide, ...)
      local img = origSpecies(self, species, isPlayerSide, ...)
      if img ~= nil then transformed[img] = species end
      return img
    end
  end
  return true
end

local function markTrue(x, y, w, h)
  local ok, PaletteFX = pcall(require, "src.render.PaletteFX")
  if ok and type(PaletteFX) == "table" and PaletteFX.markTrueColor then
    pcall(PaletteFX.markTrueColor, x, y, w, h)
  end
end

-- the species id of a pokemon record (DexEntryMenu.render is handed the record, not the id)
local idOfDef = setmetatable({}, { __mode = "k" })
local function speciesOfDef(data, def)
  if type(def) ~= "table" then return nil end
  local hit = idOfDef[def]
  if hit ~= nil then return hit or nil end
  for id, d in pairs(type(data) == "table" and type(data.pokemon) == "table" and data.pokemon or {}) do
    if type(d) == "table" then idOfDef[d] = id end
  end
  if idOfDef[def] == nil then idOfDef[def] = false end
  return idOfDef[def] or nil
end

--- Every other screen that shows a Pokemon's picture. Their pics are kept in a field the
--- screen draws each frame (self.sprite ...) or come from a method; the field is set to the
--- current frame before each draw, so the art animates. Each gets the frame and whether it is
--- true colour (Gen1.keepsColour: else it is in the four shades, for the colour pass to colour).
--- Returns the names of those hooked.
function Gen1.installScreens(atlas)
  local done = {}
  -- -> the frame, and true when it is in its own colours; nil when there is no art
  local function front(game, species, mon, opts)
    if species == nil then return nil end
    local keeps = Gen1.keepsColour()
    local o = { shades = not keeps }
    for k, v in pairs(opts or {}) do o[k] = v end
    local f = Classic.frame(atlas, game and game.data, species, "front", FRONT_BOX, FRONT_BOX, mon, o)
    if not f then return nil end
    return f, keeps
  end
  local wrap, require_ = Classic.wrap, Classic.require
  local function hooked(name, ok) if ok then done[#done + 1] = name end end

  -- the status screen (drawn mirrored, as the cart's)
  hooked("summary", wrap(require_("src.ui.SummaryMenu"), "draw", function(orig)
    return function(self, ...)
      if type(self.mon) == "table" then
        local f, tc = front(self.game, self.mon.species, self.mon, { hdDex = true })
        if f then self.sprite, self.spriteTrueColor = f, tc end
      end
      return orig(self, ...)
    end
  end))

  -- the Pokedex entry: the species or the National Dex form on show (its LEFT / RIGHT form
  -- browsing sets formId); render is also used on its own, by the printer
  local Dex = require_("src.ui.DexEntryMenu")
  local inDexDraw = false
  hooked("pokedex", wrap(Dex, "draw", function(orig)
    return function(self, ...)
      local f, tc = front(self.game, self.formId or self.species, nil, { hdDex = true })
      if f then self.sprite, self.spriteTrueColor = f, tc end
      inDexDraw = true
      local ok, a, b = pcall(orig, self, ...)
      inDexDraw = false
      if not ok then error(a, 0) end
      return a, b
    end
  end))
  wrap(Dex, "render", function(orig)
    return function(game, def, sprite, forceOwned, trueColor, ...)
      if sprite ~= nil and not inDexDraw then
        local f, tc = front(game, speciesOfDef(game and game.data, def), nil, { hdDex = true })
        if f then sprite, trueColor = f, tc end
      end
      return orig(game, def, sprite, forceOwned, trueColor, ...)
    end
  end)

  -- the evolution movie: the species it starts as (noted on the first draw: mon.species
  -- turns into the new one when it ends) and the one it becomes
  hooked("evolution", wrap(require_("src.ui.EvolutionState"), "draw", function(orig)
    return function(self, ...)
      local mon = self.mon
      if type(mon) == "table" then
        self.__woobleFrom = self.__woobleFrom or mon.species
        local a, atc = front(self.game, self.__woobleFrom, mon)
        if a then self.oldSprite, self.oldSpriteTrueColor = a, atc end
        local b, btc = front(self.game, self.newSpecies, mon)
        if b then self.newSprite, self.newSpriteTrueColor = b, btc end
      end
      return orig(self, ...)
    end
  end))

  -- the trade movie: the Pokemon sent and the one received
  hooked("trade", wrap(require_("src.ui.TradeAnim"), "draw", function(orig)
    return function(self, ...)
      if type(self.sent) == "table" then
        local a, tc = front(self.game, self.sent.species, self.sent)
        if a then self.sentSprite, self.sentSpriteTrueColor = a, tc end
      end
      if type(self.received) == "table" then
        local b, tc = front(self.game, self.received.species, self.received)
        if b then self.recvSprite, self.recvSpriteTrueColor = b, tc end
      end
      return orig(self, ...)
    end
  end))

  -- the Hall of Fame: each party member's front, and its back for the sweep ahead of it (a
  -- 28x28 crop the screen draws at 2x: the frame holds twice that, so it keeps its detail)
  local HoF = require_("src.ui.HallOfFame")
  hooked("hall of fame", wrap(HoF, "spriteFor", function(orig)
    return function(self, species, ...)
      local f, tc = front(self.game, species)
      if f then
        if type(self.spriteTrueColor) == "table" then self.spriteTrueColor[species] = tc end
        return f
      end
      return orig(self, species, ...)
    end
  end))
  wrap(HoF, "backPicFor", function(orig)
    return function(self, ...)
      local party = self.game and self.game.save and self.game.save.party
      local mon = type(party) == "table" and party[self.index] or nil
      if type(mon) == "table" then
        local keeps = Gen1.keepsColour()
        local f = Classic.frame(atlas, self.game.data, mon.species, "back", 28, 28, mon,
                             { dpi = 2, shades = not keeps })
        if f then return f, keeps end
      end
      return orig(self, ...)
    end
  end)

  -- the Hall of Fame PC
  hooked("league pc", wrap(require_("src.ui.LeaguePC"), "draw", function(orig)
    return function(self, ...)
      local mon = type(self.currentMon) == "function" and self:currentMon() or nil
      if type(mon) == "table" and type(self.sprites) == "table" then
        local f, tc = front(self.game, mon.species, mon)
        if f then
          self.sprites[mon.species] = f
          if type(self.spriteTrueColor) == "table" then self.spriteTrueColor[mon.species] = tc end
        end
      end
      return orig(self, ...)
    end
  end))

  -- the title screen's cycling Pokemon
  hooked("title", wrap(require_("src.ui.TitleState"), "currentSprite", function(orig)
    return function(self, ...)
      local species = type(self.cycleSpecies) == "table" and self.cycleSpecies[self.cycleIndex] or nil
      local f, tc = front(self.game, species)
      if f then return f, tc end
      return orig(self, ...)
    end
  end))

  -- Oak's speech: the Pokemon he shows (a bare species id, or { type = "pokemon" })
  local Oak = require_("src.ui.OakSpeech")
  local PEOPLE = { oak = true, rival = true, player = true }
  hooked("oak speech", wrap(Oak, "resolvePic", function(orig)
    return function(game, desc, speech, ...)
      local img, flip, trueColor = orig(game, desc, speech, ...)
      local species
      if type(desc) == "string" and not PEOPLE[desc] then
        species = desc
      elseif type(desc) == "table" and desc.type == "pokemon" then
        species = desc.id
      end
      local f, tc = front(game, species)
      if f then return f, flip, tc end
      return img, flip, trueColor
    end
  end))

  -- the credits: each Pokemon as a silhouette (black in every colour mode)
  hooked("credits", wrap(require_("src.ui.Credits"), "monSprite", function(orig)
    return function(self, species, ...)
      local f = front(self.game, species, nil, { silhouette = true })
      if f then return f, false end
      return orig(self, species, ...)
    end
  end))

  -- party icons: ours for every Pokemon (the game's own are a handful of shared shapes), at
  -- full detail on the party page (Gen1.installPartyScreen). Two frames,
  -- alternating as the game's own do.
  hooked("party icons", wrap(require_("src.ui.PartyMenu"), "drawIcon", function(orig)
    return function(game, mon, x, y, selected, counter, forceAlt, obp, ...)
      local key = type(mon) == "table" and Classic.iconKey(atlas, game and game.data, mon.species, mon)
      local entry = key and atlas.icon(key)
      if not entry then return orig(game, mon, x, y, selected, counter, forceAlt, obp, ...) end
      local alt = forceAlt or false
      if selected and type(mon.stats) == "table" then
        -- engine/gfx/mon_icons.asm:24: the lower the HP, the slower the icon steps
        local px = math.floor((mon.hp or 0) * 48 / math.max(1, mon.stats.hp or 1))
        local speed = px >= 27 and 5 or px >= 10 and 16 or 32
        alt = math.floor((counter or 0) / speed) % 2 == 1
      end
      local quad = entry.quads[alt and 1 or 0] or entry.quads[0]
      local keeps = Gen1.keepsColour()
      local shades = not keeps and atlas.shadesShader() or nil
      local G = love.graphics
      local prev = shades and G.getShader and G.getShader() or nil
      if shades then G.setShader(shades) end
      G.draw(entry.image, quad, x, y, 0, 16 / entry.w, 16 / entry.h)
      if shades then G.setShader(prev) end
      if keeps then markTrue(x, y, 16, 16) end
    end
  end))
  return done
end

--- The exports other mods read (Classic.exports), and the summary picture drawn as this game's.
function Gen1.exports(atlas, dataOf)
  local ex = Classic.exports(atlas, dataOf, function(mon) return mon.species end)

  --- The summary screen's picture, live, drawn into the caller's box ({ x, w, bottom }; the
  --- game's own by default): centred, its feet on `bottom`, mirrored as the summary draws it.
  --- false when there is no art.
  ex.drawSummaryFrame = function(mon, box)
    box = type(box) == "table" and box or { x = 8, w = 56, bottom = 56 }
    if type(mon) ~= "table" or mon.isEgg == true then return false end
    local keeps = Gen1.keepsColour()
    local f = Classic.frame(atlas, dataOf(), mon.species, "front", FRONT_BOX, FRONT_BOX, mon,
      { shades = not keeps })
    if not f then return false end
    local w, h = f:getDimensions()
    local x = (box.x or 0) + ((box.w or w) - w) / 2
    local y = math.max(0, (box.bottom or h) - h)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(f, x + w, y, 0, -1, 1)
    if keeps then markTrue(math.floor(x), math.floor(y), w, h) end
    return true
  end
  return ex
end

-- The party page. The game's 160x144 party list would shrink our icons to its own pixels, so the
-- party menu is drawn on a 640x576 page: 4x the Game Boy's screen, filling the window, from the
-- game's own parts (rows, HP bars, cursor, its own action list), each icon at its own detail. A
-- classic screen pushed over it (a message box, the summary) is drawn on the same page.
local PAGE_SCALE = 4
local PAGE_W, PAGE_H = 160 * PAGE_SCALE, 144 * PAGE_SCALE
local function yes() return true end
local function pageSize() return PAGE_W, PAGE_H end

-- `name` on a state, its own or through its class (an __index table or function)
local function methodOf(state, name)
  if type(state[name]) == "function" then return state[name] end
  local mt = getmetatable(state)
  local idx = type(mt) == "table" and mt.__index or nil
  if type(idx) == "table" then
    if type(idx[name]) == "function" then return idx[name] end
  elseif type(idx) == "function" then
    local ok, fn = pcall(idx, state, name)
    if ok and type(fn) == "function" then return fn end
  end
  return nil
end

-- a screen's colour zones are in its own 160x144 pixels: on the page they take its 4x
local function scaleZones(zones)
  if type(zones) ~= "table" then return zones end
  local out = {}
  for i, z in ipairs(zones) do
    if type(z) == "table" then
      out[i] = { colors = z.colors, x = (z.x or 0) * PAGE_SCALE, y = (z.y or 0) * PAGE_SCALE,
                 w = (z.w or 0) * PAGE_SCALE, h = (z.h or 0) * PAGE_SCALE }
    end
  end
  return out
end

-- runs a classic draw under the page's 4x, its true-colour marks scaled with it
local function drawOnPage(draw, self, ...)
  local P = paletteFX()
  local mark = P and P.markTrueColor
  if type(mark) == "function" then
    P.markTrueColor = function(x, y, w, h) return mark(x * PAGE_SCALE, y * PAGE_SCALE, w * PAGE_SCALE, h * PAGE_SCALE) end
  end
  local G = love.graphics
  G.push()
  G.scale(PAGE_SCALE, PAGE_SCALE)
  local ok, a, b = pcall(draw, self, ...)
  G.pop()
  if type(mark) == "function" then P.markTrueColor = mark end
  if not ok then error(a, 0) end
  return a, b
end

-- Is the party menu on the stack this page? Another mod can take the menu over with a page of
-- its own size; dressing a screen over it for 640x576 would then take the surface from it.
local function ownsPage(party)
  local ui = methodOf(party, "uiSize")
  if not ui then return false end
  local ok, w, h = pcall(ui, party)
  return ok and w == PAGE_W and h == PAGE_H
end

-- A classic 160x144 screen pushed over the page is drawn on it at the same 4x (one that already
-- has a wide layout of its own is left alone).
local function dress(state)
  if type(state) ~= "table" or state.__woobleDressed then return end
  if methodOf(state, "uiSize") or methodOf(state, "drawsWidescreen") then return end
  local wideFn = methodOf(state, "isWideBattleLayout")
  if wideFn then
    local ok, wide = pcall(wideFn, state)
    if ok and wide then return end
  end
  local draw = methodOf(state, "draw")
  if not draw then return end
  state.__woobleDressed = true
  state.uiSize, state.isWideBattleLayout, state.wantsFillScale = pageSize, yes, yes
  local sgb = methodOf(state, "sgbPalettes")
  if sgb then
    state.sgbPalettes = function(self, game) return scaleZones(sgb(self, game)) end
  end
  state.draw = function(self, ...) return drawOnPage(draw, self, ...) end
end

--- Installs the page on the party menu and the dressing of what is pushed over it.
function Gen1.installPartyScreen(PartyMenu, StateStack)
  if type(PartyMenu) ~= "table" or type(PartyMenu.draw) ~= "function" then return false end
  if PartyMenu.__wooblePage then return true end
  PartyMenu.__wooblePage = true
  local draw, sgb = PartyMenu.draw, PartyMenu.sgbPalettes
  PartyMenu.uiSize, PartyMenu.isWideBattleLayout, PartyMenu.wantsFillScale = pageSize, yes, yes
  PartyMenu.holdsUIAnchors = yes
  PartyMenu.draw = function(self, ...) return drawOnPage(draw, self, ...) end
  PartyMenu.sgbPalettes = function(self, game) return scaleZones(sgb and sgb(self, game) or nil) end
  -- every screen pushed while the page is on the stack is dressed for it (StateStack.push is
  -- where screen.pushed comes from too)
  if type(StateStack) == "table" and type(StateStack.push) == "function" and not StateStack.__wooblePage then
    StateStack.__wooblePage = true
    local push = StateStack.push
    StateStack.push = function(self, state, ...)
      local a, b = push(self, state, ...)
      if type(self) == "table" and type(self.states) == "table" then
        for i = 1, #self.states do
          local party = self.states[i]
          local mt = getmetatable(party)
          if mt == PartyMenu or (type(mt) == "table" and mt.__index == PartyMenu) then
            if party ~= state and ownsPage(party) then pcall(dress, state) end
            break
          end
        end
      end
      return a, b
    end
  end
  return true
end

--- Installs every Gen 1 hook it can (again on each call: a screen another mod replaced since is
--- wrapped in turn). Returns the names of the screens hooked.
function Gen1.install(atlas, classic)
  Gen1.use(classic)
  local require_ = Classic.require
  local done = {}
  if Gen1.installBattle(atlas, require_("src.battle.BattleState")) then done[#done + 1] = "battle" end
  for _, name in ipairs(Gen1.installScreens(atlas)) do done[#done + 1] = name end
  if Gen1.installPartyScreen(require_("src.ui.PartyMenu"), require_("src.core.StateStack")) then
    done[#done + 1] = "party screen"
  end
  return done
end

return Gen1
