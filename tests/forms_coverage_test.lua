-- Run from the mod root: luajit tests/forms_coverage_test.lua
-- Every alternate form national_dex_gen3 registers has an atlas entry, and every form
-- the packs have art for has art of its own: only the forms the packs have none for
-- (the tea set's looks) and the party icons the Gen 9 Pack shares between sizes
-- (Pumpkaboo, Gourgeist) may be drawn with their base species' picture.
-- Skipped when the sibling national_dex_gen3 checkout is not there.
local formsPath = "../national_dex_gen3/data/species/forms.lua"
local okForms, forms = pcall(dofile, formsPath)
if not okForms then
  print("skipped: " .. formsPath .. " not found")
  os.exit(0)
end
local index = dofile("data/atlas_index.lua").species

local passed, failed = 0, 0
local function check(cond, msg)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

local function same(a, b)
  if a == nil or b == nil then return a == b end
  return a.sheet == b.sheet and a.start == b.start and a.ox == b.ox and a.oy == b.oy
    and a.fs == b.fs and a.page == b.page and a.x == b.x and a.y == b.y
end

-- no sheet or icon of their own anywhere in the packs: shown as their base species
local NO_ART = { SINISTEA_ANTIQUE = true, POLTEAGEIST_ANTIQUE = true,
                 POLTCHAGEIST_ARTISAN = true, SINISTCHA_MASTERPIECE = true }
-- one party icon per line in the Gen 9 Pack
local SHARED_ICON = { PUMPKABOO_SMALL = true, PUMPKABOO_LARGE = true, PUMPKABOO_SUPER = true,
                      GOURGEIST_SMALL = true, GOURGEIST_LARGE = true, GOURGEIST_SUPER = true,
                      GENESECT_SHOCK = true, GENESECT_BURN = true, GENESECT_CHILL = true, GENESECT_DOUSE = true,
                      -- no Mega Floette icon in the pack: its menu icon is Floette's
                      FLOETTE_MEGA = true,
                      -- nor a Spiky-eared Pichu icon: Pichu's
                      PICHU_SPIKY_EARED = true }

check(#forms >= 128, "forms.lua lists the forms (" .. #forms .. ")")
for _, form in ipairs(forms) do
  local entry, base = index[form.id], index[form.baseSpecies]
  check(entry ~= nil, form.id .. " has an atlas entry")
  check(entry and entry.slot == form.slot, form.id .. " answers for slot " .. tostring(form.slot))
  if entry and base then
    for _, key in ipairs({ "front", "front_shiny", "back", "back_shiny" }) do
      check(entry[key] ~= nil, form.id .. " has " .. key)
      if not NO_ART[form.id] then
        check(not same(entry[key], base[key]), form.id .. " " .. key .. " is not its base's")
      end
    end
    if not NO_ART[form.id] and not SHARED_ICON[form.id] then
      check(entry.icon ~= nil and not same(entry.icon, base.icon), form.id .. " icon is not its base's")
    end
  end
end

-- every species from #387 to #1025 and every form has a cart-style Pokedex pic (the RSE
-- Pokedex); Generations 1-3 have none, they show the game's own, and WoobleDex's species past
-- #1025 have no cart pic, the Pokedex shows their battle art. Castform's weather looks (slots
-- 9001-9003, the atlas's own) are only ever seen in battle
for id, rec in pairs(index) do
  if rec.slot and rec.slot >= 451 and rec.slot < 9000 and (rec.dex or 0) <= 1025 then
    check(rec.dexpic ~= nil, id .. " has a cart Pokedex pic")
  elseif rec.slot and rec.slot > 0 then
    check(rec.dexpic == nil, id .. " (Gen 1-3, past #1025) has no packed Pokedex pic")
  end
end

-- WoobleDex's Generation X starters and their evolutions (tools/build_atlas.py NEW_ART): at their
-- own slots, with all four battle variants (the shinies borrowed, SHINY_FROM: a sheet of their
-- own, not the normal one) and an icon; the ones drawn above the pad are lowered onto it
-- (tools/front_drop.json), the rest stand on it as drawn
local DROPPED = { BROWT = true, POMBON = true, GECQUA = true, TAILASH = true }
for id, slot in pairs({ BROWT = 1301, BRUMPEAK = 1302, BUSHAWK = 1303, POMBON = 1304, BONSHIN = 1305,
                        BARONGUARD = 1306, GECQUA = 1307, TAILASH = 1308, SHENGONG = 1309 }) do
  local rec = index[id]
  check(rec ~= nil and rec.slot == slot, id .. " is at slot " .. slot)
  if rec then
    for _, v in ipairs({ "front", "front_shiny", "back", "back_shiny" }) do
      check(rec[v] ~= nil, id .. " has " .. v)
    end
    check(rec.front_shiny and rec.front_shiny.frames == rec.front.frames, id .. " shiny front has its frames")
    check(rec.icon ~= nil, id .. " has an icon")
    check(rec.ht ~= nil, id .. " has its height")
    if DROPPED[id] then
      check(rec.front and rec.front.fy ~= nil, id .. " front is lowered onto the pad (fy)")
    end
  end
end

print(string.format("%d/%d checks passed (g9-battle-sprites-gen3 forms coverage)", passed, passed + failed))
os.exit(failed == 0 and 0 or 1)
