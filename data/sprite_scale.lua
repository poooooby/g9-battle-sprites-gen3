-- Fine-tune how big each Pokemon is drawn in battle. Edit and restart the game (no rebuild).
--
-- Only used when the WoobleView mod (gen3-hd-sprites) is installed and Battle HD is on (on every
-- game: Red to Crystal's battles use the same sizes, in the Game Boy's pixels):
-- it draws these at your screen's full resolution, so ANY value keeps every pixel of the art.
-- Without it, the sizes are fixed (the game's pixel grid can only do clean steps).
--
-- Key: the species id (the names in data/atlas_index.lua, e.g. NOIVERN, MR_MIME, WORMADAM_SANDY).
-- Each field is optional; leave it out to keep the default:
--
--   front    size of the ENEMY's front pic, 1 = 100%. Default 1 (the sprite's own size). It scales
--            about the feet, so a smaller Pokemon keeps standing on its spot.
--   back     size of YOUR Pokemon's back pic, 1 = 100%. Default 1, about the feet too.
--   height   how tall its art stands, 1 = the Pokedex's height. Default 1. The art is measured from
--            its feet to the top of its art over the whole animation (a leap counts), so this is
--            that height in metres over the Pokedex's: Finizen leaps to 2.27, and a long Pokemon,
--            whose Pokedex height is its length end to end, stands lower (Gyarados 0.49).
--            WoobleView's Battle Fit sizes the battlers against each other by it, and `realism`
--            uses it. The rows below are measured (poke-scale-realism); edit any to taste.
--   size     its share of the size it is drawn at, front and back, 1 = 100%. Default 1. Unlike
--            front / back it holds with WoobleView's Battle Fit too, which otherwise sizes the
--            battlers itself; the other battler keeps its size. About the feet, like the rest.
--   front_dx, front_dy, back_dx, back_dy
--            nudge in game pixels (positive = right / down), on top of where the sprite already
--            stands: feet on the middle of its pad (worked out in the atlas, with or without HD
--            Sprites). These nudges are WoobleView only; a nudge for everyone goes in the atlas
--            (FRONT_NUDGE, tools/build_atlas.py).
--
-- `all` below scales every Pokemon on top of the above (1 = no change).
--
-- `realism` sizes each Pokemon by its real height (the Pokedex's), on top of the above:
--   on       false turns it off (every Pokemon at its sprite's own size)
--   center   the neutral height in metres (1.65 = 5'5"): a Pokemon this tall keeps its size
--   grow     how much the tallest grows (0.25 = 25% bigger at `tallest`)
--   shrink   how much the shortest shrinks (0.15 = 15% smaller at `shortest`)
--   curve    the rubber band: 1 = even steps, higher = more Pokemon stay near their own size
--            and only the true extremes reach the limits (1.5: Pikachu 95%, Gyarados 110%)
--   shortest, tallest   the heights (m) that get the full shrink / grow
--   front    the enemy's front pic is this much smaller for perspective (it stands farther
--            away; the cart's own fronts are about 0.90 the width of its backs, and 0.85 reads
--            better next to the art's own sizes)
--   match_backs   true: each Pokemon's back is first brought to its own front's size (the two
--            sheets are drawn at different sizes for some species: Tinkaton's back is small,
--            Tatsugiri's big), so a Pokemon is the same size from both sides
--
-- Examples:
--   NOIVERN  = { front = 0.6 },                        -- 60% (the front frame is 182 px tall)
--   TYRANITAR = { back = 1.15, back_dy = 4 },         -- 15% bigger, 4 px lower
--   PIKACHU  = { back = 1.4, back_dx = -2 },           -- 40% bigger, 2 px left

return {
  all = { front = 1, back = 1 },

  realism = { on = true, center = 1.65, grow = 0.25, shrink = 0.15, curve = 1.5,
              shortest = 0.1, tallest = 20, front = 0.9, match_backs = true },

  -- How tall each Pokemon's art stands (`height`), measured by poke-scale-realism from each
  -- front sprite and PokeAPI's heights: the metres its art stands, what the Pokedex number
  -- measures (its height, or a long one's length) and how sure the measure is. Rows at 1 are
  -- left out (1 is the default).
  -- PokeAPI e98f2ad82f, pack pitch 31.0 deg, 1182 sprites.
  BULBASAUR = { height = 1.152 },  -- 0.81 m, height, conf 0.82
  CHARIZARD = { height = 1.197 },  -- 2.04 m, height, conf 0.87
  SQUIRTLE = { height = 1.103 },  -- 0.55 m, height, conf 0.90
  BLASTOISE = { height = 1.066 },  -- 1.71 m, height, conf 0.86
  WEEDLE = { height = 1.189 },  -- 0.36 m, height, conf 0.73
  BEEDRILL = { height = 1.088 },  -- 1.09 m, height, conf 0.97
  PIDGEY = { height = 1.146 },  -- 0.34 m, height, conf 0.85
  PIDGEOTTO = { height = 1.227 },  -- 1.35 m, height, conf 0.98
  RATTATA_ALOLA = { height = 1.045 },  -- 0.31 m, height, conf 0.74
  RATICATE_ALOLA = { height = 1.022 },  -- 0.71 m, height, conf 0.97
  EKANS = { height = 0.395 },  -- 0.79 m, length, conf 0.90
  ARBOK = { height = 0.456 },  -- 1.60 m, length, conf 0.90
  RAICHU = { height = 1.180 },  -- 0.94 m, height, conf 0.87
  RAICHU_ALOLA = { height = 1.353 },  -- 0.95 m, rescaled to the form's own height (0.8 -> 0.7 m)
  SANDSHREW = { height = 1.054 },  -- 0.63 m, height, conf 0.94
  SANDSHREW_ALOLA = { height = 1.000 },  -- 0.70 m, rescaled to the form's own height (0.6 -> 0.7 m)
  SANDSLASH = { height = 1.082 },  -- 1.08 m, height, conf 0.93
  SANDSLASH_ALOLA = { height = 1.018 },  -- 1.22 m, rescaled to the form's own height (1 -> 1.2 m)
  NIDORAN_M = { height = 1.029 },  -- 0.51 m, height, conf 0.93
  NIDORINO = { height = 1.098 },  -- 0.99 m, height, conf 0.93
  NIDOKING = { height = 1.045 },  -- 1.46 m, height, conf 0.88
  CLEFAIRY = { height = 1.077 },  -- 0.65 m, height, conf 0.91
  VULPIX = { height = 1.065 },  -- 0.64 m, height, conf 0.98
  NINETALES_ALOLA = { height = 1.032 },  -- 1.14 m, height, conf 0.76
  JIGGLYPUFF = { height = 1.324 },  -- 0.66 m, height, conf 0.96
  WIGGLYTUFF = { height = 1.404 },  -- 1.40 m, height, conf 0.87
  GOLBAT = { height = 1.125 },  -- 1.80 m, height, conf 0.79
  ODDISH = { height = 1.429 },  -- 0.71 m, height, conf 0.97
  VILEPLUME = { height = 1.020 },  -- 1.22 m, height, conf 0.74
  PARASECT = { height = 1.053 },  -- 1.05 m, height, conf 0.98
  DIGLETT = { height = 1.148 },  -- 0.23 m, height, conf 0.92
  MEOWTH_GALAR = { height = 1.286 },  -- 0.51 m, height, conf 0.78
  PERSIAN_ALOLA = { height = 1.047 },  -- 1.15 m, rescaled to the form's own height (1 -> 1.1 m)
  PSYDUCK = { height = 1.022 },  -- 0.82 m, height, conf 0.98
  MANKEY = { height = 1.224 },  -- 0.61 m, height, conf 0.69
  PRIMEAPE = { height = 1.071 },  -- 1.07 m, height, conf 0.97
  GROWLITHE_HISUI = { height = 1.311 },  -- 1.05 m, rescaled to the form's own height (0.7 -> 0.8 m)
  ARCANINE_HISUI = { height = 1.000 },  -- 2.00 m, rescaled to the form's own height (1.9 -> 2 m)
  POLIWHIRL = { height = 1.196 },  -- 1.20 m, height, conf 0.83
  ABRA = { height = 1.243 },  -- 1.12 m, height, conf 0.88
  KADABRA = { height = 1.071 },  -- 1.39 m, height, conf 0.90
  ALAKAZAM = { height = 1.030 },  -- 1.54 m, height, conf 0.86
  MACHOKE = { height = 1.029 },  -- 1.54 m, height, conf 0.98
  MACHAMP = { height = 1.118 },  -- 1.79 m, height, conf 0.98
  TENTACOOL = { height = 1.218 },  -- 1.10 m, height, conf 0.81
  TENTACRUEL = { height = 1.404 },  -- 2.25 m, height, conf 0.77
  GEODUDE = { height = 1.909 },  -- 0.76 m, height, conf 0.94
  GEODUDE_ALOLA = { height = 1.121 },  -- 0.45 m, height, conf 0.79
  GRAVELER_ALOLA = { height = 1.045 },  -- 1.04 m, height, conf 0.96
  GOLEM_ALOLA = { height = 1.072 },  -- 1.82 m, rescaled to the form's own height (1.4 -> 1.7 m)
  PONYTA_GALAR = { height = 1.000 },  -- 0.80 m, rescaled to the form's own height (1 -> 0.8 m)
  RAPIDASH_GALAR = { height = 1.012 },  -- 1.72 m, height, conf 0.92
  SLOWPOKE = { height = 1.205 },  -- 1.45 m, height, conf 0.84
  SLOWPOKE_GALAR = { height = 1.034 },  -- 1.24 m, height, conf 0.68
  MAGNEMITE = { height = 1.286 },  -- 0.39 m, height, conf 0.85
  MAGNETON = { height = 1.075 },  -- 1.07 m, height, conf 0.93
  FARFETCHD_GALAR = { height = 1.043 },  -- 0.83 m, height, conf 0.87
  DODRIO = { height = 1.027 },  -- 1.85 m, height, conf 0.98
  DEWGONG = { height = 1.045 },  -- 1.78 m, height, conf 0.95
  GRIMER = { height = 1.135 },  -- 1.02 m, height, conf 0.91
  GRIMER_ALOLA = { height = 1.000 },  -- 0.70 m, rescaled to the form's own height (0.9 -> 0.7 m)
  MUK = { height = 1.172 },  -- 1.41 m, height, conf 0.79
  MUK_ALOLA = { height = 1.000 },  -- 1.00 m, rescaled to the form's own height (1.2 -> 1 m)
  SHELLDER = { height = 1.200 },  -- 0.36 m, height, conf 0.89
  CLOYSTER = { height = 1.049 },  -- 1.57 m, height, conf 1.00
  GASTLY = { height = 1.024 },  -- 1.33 m, length, conf 0.90
  HAUNTER = { height = 1.019 },  -- 1.63 m, height, conf 0.00
  GENGAR = { height = 1.125 },  -- 1.69 m, height, conf 0.60
  ONIX = { height = 0.433 },  -- 3.81 m, length, conf 0.90
  DROWZEE = { height = 1.115 },  -- 1.11 m, height, conf 0.96
  VOLTORB_HISUI = { height = 1.567 },  -- 0.78 m, height, conf 0.91
  ELECTRODE = { height = 1.106 },  -- 1.33 m, height, conf 0.95
  ELECTRODE_HISUI = { height = 1.283 },  -- 1.54 m, height, conf 0.95
  EXEGGCUTE = { height = 1.167 },  -- 0.47 m, height, conf 0.84
  EXEGGUTOR = { height = 1.043 },  -- 2.09 m, height, conf 0.91
  EXEGGUTOR_ALOLA = { height = 0.659 },  -- 7.19 m, rescaled to the form's own height (2 -> 10.9 m)
  CUBONE = { height = 1.077 },  -- 0.43 m, height, conf 0.84
  MAROWAK = { height = 1.149 },  -- 1.15 m, height, conf 0.97
  MAROWAK_ALOLA = { height = 1.014 },  -- 1.01 m, height, conf 0.60
  HITMONLEE = { height = 1.130 },  -- 1.70 m, height, conf 0.99
  KOFFING = { height = 1.103 },  -- 0.66 m, height, conf 0.68
  WEEZING = { height = 1.051 },  -- 1.26 m, height, conf 0.61
  WEEZING_GALAR = { height = 0.412 },  -- 1.23 m, rescaled to the form's own height (1.2 -> 3 m)
  CHANSEY = { height = 1.045 },  -- 1.15 m, height, conf 0.87
  SEADRA = { height = 1.174 },  -- 1.41 m, height, conf 0.84
  STARMIE = { height = 1.341 },  -- 1.48 m, height, conf 0.95
  MR_MIME_GALAR = { height = 1.056 },  -- 1.48 m, rescaled to the form's own height (1.3 -> 1.4 m)
  JYNX = { height = 1.074 },  -- 1.50 m, height, conf 0.80
  ELECTABUZZ = { height = 1.066 },  -- 1.17 m, height, conf 0.95
  PINSIR = { height = 1.016 },  -- 1.52 m, height, conf 0.90
  TAUROS_PALDEA_AQUA_BREED = { height = 1.074 },  -- 1.50 m, height, conf 0.96
  TAUROS_PALDEA_BLAZE_BREED = { height = 1.033 },  -- 1.45 m, height, conf 0.97
  TAUROS_PALDEA_COMBAT_BREED = { height = 1.036 },  -- 1.45 m, height, conf 1.00
  MAGIKARP = { height = 1.107 },  -- 1.00 m, height, conf 0.92
  GYARADOS = { height = 0.494 },  -- 3.21 m, length, conf 0.90
  LAPRAS = { height = 0.695 },  -- 1.74 m, length, conf 0.79
  DITTO = { height = 1.103 },  -- 0.33 m, height, conf 0.89
  VAPOREON = { height = 1.057 },  -- 1.06 m, height, conf 0.98
  FLAREON = { height = 1.204 },  -- 1.08 m, height, conf 0.93
  PORYGON = { height = 1.333 },  -- 1.07 m, height, conf 0.94
  OMANYTE = { height = 1.294 },  -- 0.52 m, height, conf 0.88
  OMASTAR = { height = 1.213 },  -- 1.21 m, height, conf 0.95
  KABUTO = { height = 1.286 },  -- 0.64 m, height, conf 0.97
  AERODACTYL = { height = 1.048 },  -- 1.89 m, height, conf 0.79
  SNORLAX = { height = 1.090 },  -- 2.29 m, height, conf 0.99
  ARTICUNO_GALAR = { height = 1.115 },  -- 1.90 m, height, conf 0.81
  ZAPDOS_GALAR = { height = 1.014 },  -- 1.62 m, height, conf 0.91
  MOLTRES = { height = 1.025 },  -- 2.05 m, height, conf 0.85
  MOLTRES_GALAR = { height = 1.072 },  -- 2.15 m, height, conf 0.76
  DRATINI = { height = 0.663 },  -- 1.19 m, length, conf 0.90
  DRAGONAIR = { height = 0.442 },  -- 1.77 m, length, conf 0.90
  DRAGONITE = { height = 1.012 },  -- 2.23 m, height, conf 0.97
  MEWTWO = { height = 1.062 },  -- 2.12 m, height, conf 0.93
  MEW = { height = 1.159 },  -- 0.46 m, height, conf 0.83
  CHIKORITA = { height = 1.273 },  -- 1.15 m, height, conf 0.81
  BAYLEEF = { height = 1.295 },  -- 1.55 m, height, conf 0.85
  CYNDAQUIL = { height = 1.028 },  -- 0.51 m, height, conf 0.95
  QUILAVA = { height = 1.178 },  -- 1.06 m, height, conf 0.87
  TYPHLOSION_HISUI = { height = 1.116 },  -- 1.78 m, rescaled to the form's own height (1.7 -> 1.6 m)
  TOTODILE = { height = 1.639 },  -- 0.98 m, height, conf 0.99
  CROCONAW = { height = 1.036 },  -- 1.14 m, height, conf 0.97
  SENTRET = { height = 1.016 },  -- 0.81 m, height, conf 1.00
  FURRET = { height = 1.055 },  -- 1.90 m, height, conf 0.73
  HOOTHOOT = { height = 1.326 },  -- 0.93 m, height, conf 0.88
  LEDYBA = { height = 1.041 },  -- 1.04 m, height, conf 0.85
  LEDIAN = { height = 1.220 },  -- 1.71 m, height, conf 0.84
  ARIADOS = { height = 1.020 },  -- 1.12 m, height, conf 0.96
  CROBAT = { height = 1.082 },  -- 1.95 m, height, conf 0.91
  CHINCHOU = { height = 1.278 },  -- 0.64 m, height, conf 0.90
  LANTURN = { height = 0.679 },  -- 0.81 m, length, conf 0.99
  PICHU = { height = 1.324 },  -- 0.40 m, height, conf 0.82
  CLEFFA = { height = 1.111 },  -- 0.33 m, height, conf 0.88
  IGGLYBUFF = { height = 1.387 },  -- 0.42 m, height, conf 0.99
  TOGEPI = { height = 1.286 },  -- 0.39 m, height, conf 0.96
  TOGETIC = { height = 1.429 },  -- 0.86 m, height, conf 0.99
  NATU = { height = 1.051 },  -- 0.21 m, height, conf 0.59
  XATU = { height = 1.113 },  -- 1.67 m, height, conf 0.76
  MAREEP = { height = 1.051 },  -- 0.63 m, height, conf 0.94
  FLAAFFY = { height = 1.020 },  -- 0.82 m, height, conf 1.00
  BELLOSSOM = { height = 1.400 },  -- 0.56 m, height, conf 0.85
  MARILL = { height = 1.029 },  -- 0.41 m, height, conf 0.86
  AZUMARILL = { height = 1.034 },  -- 0.83 m, height, conf 0.86
  SUDOWOODO = { height = 1.036 },  -- 1.24 m, height, conf 0.97
  POLITOED = { height = 1.345 },  -- 1.48 m, height, conf 0.98
  HOPPIP = { height = 1.719 },  -- 0.69 m, height, conf 0.68
  SKIPLOOM = { height = 1.030 },  -- 0.62 m, height, conf 0.62
  JUMPLUFF = { height = 1.160 },  -- 0.93 m, height, conf 0.71
  SUNKERN = { height = 1.267 },  -- 0.38 m, height, conf 0.89
  SUNFLORA = { height = 1.062 },  -- 0.85 m, height, conf 0.92
  YANMA = { height = 1.019 },  -- 1.22 m, height, conf 0.95
  WOOPER = { height = 1.032 },  -- 0.41 m, height, conf 0.84
  WOOPER_PALDEA = { height = 1.031 },  -- 0.41 m, height, conf 0.77
  QUAGSIRE = { height = 1.057 },  -- 1.48 m, height, conf 0.93
  ESPEON = { height = 1.074 },  -- 0.97 m, height, conf 0.88
  SLOWKING = { height = 1.015 },  -- 2.03 m, height, conf 0.87
  SLOWKING_GALAR = { height = 1.000 },  -- 1.80 m, rescaled to the form's own height (2 -> 1.8 m)
  UNOWN = { height = 1.370 },  -- 0.69 m, height, conf 0.97
  UNOWN_B = { height = 1.400 },  -- 0.70 m, height, conf 1.00
  UNOWN_C = { height = 1.577 },  -- 0.79 m, height, conf 0.94
  UNOWN_D = { height = 1.522 },  -- 0.76 m, height, conf 0.91
  UNOWN_E = { height = 1.345 },  -- 0.67 m, height, conf 0.93
  UNOWN_EMARK = { height = 1.323 },  -- 0.66 m, height, conf 0.87
  UNOWN_F = { height = 1.385 },  -- 0.69 m, height, conf 0.99
  UNOWN_G = { height = 1.286 },  -- 0.64 m, height, conf 0.87
  UNOWN_H = { height = 1.385 },  -- 0.69 m, height, conf 0.90
  UNOWN_I = { height = 1.370 },  -- 0.69 m, height, conf 0.90
  UNOWN_J = { height = 1.435 },  -- 0.72 m, height, conf 0.97
  UNOWN_K = { height = 1.357 },  -- 0.68 m, height, conf 0.95
  UNOWN_L = { height = 1.526 },  -- 0.76 m, height, conf 0.91
  UNOWN_M = { height = 1.455 },  -- 0.73 m, height, conf 0.82
  UNOWN_N = { height = 1.647 },  -- 0.82 m, height, conf 0.76
  UNOWN_O = { height = 1.385 },  -- 0.69 m, height, conf 0.88
  UNOWN_P = { height = 1.500 },  -- 0.75 m, height, conf 0.93
  UNOWN_Q = { height = 1.714 },  -- 0.86 m, height, conf 0.75
  UNOWN_QMARK = { height = 1.294 },  -- 0.65 m, height, conf 0.85
  UNOWN_R = { height = 1.500 },  -- 0.75 m, height, conf 0.94
  UNOWN_S = { height = 1.312 },  -- 0.66 m, height, conf 0.92
  UNOWN_T = { height = 1.579 },  -- 0.79 m, height, conf 0.88
  UNOWN_U = { height = 1.556 },  -- 0.78 m, height, conf 0.76
  UNOWN_V = { height = 1.458 },  -- 0.73 m, height, conf 0.96
  UNOWN_W = { height = 1.455 },  -- 0.73 m, height, conf 0.94
  UNOWN_X = { height = 1.524 },  -- 0.76 m, height, conf 0.92
  UNOWN_Y = { height = 1.455 },  -- 0.73 m, height, conf 0.94
  UNOWN_Z = { height = 1.367 },  -- 0.68 m, height, conf 0.88
  WOBBUFFET = { height = 1.118 },  -- 1.45 m, height, conf 0.83
  GIRAFARIG = { height = 1.087 },  -- 1.63 m, height, conf 0.95
  PINECO = { height = 1.130 },  -- 0.68 m, height, conf 0.97
  DUNSPARCE = { height = 0.680 },  -- 1.02 m, length, conf 0.75
  GLIGAR = { height = 1.078 },  -- 1.19 m, height, conf 1.00
  STEELIX = { height = 0.542 },  -- 4.98 m, length, conf 0.90
  SNUBBULL = { height = 1.025 },  -- 0.61 m, height, conf 0.98
  GRANBULL = { height = 1.130 },  -- 1.58 m, height, conf 0.88
  QWILFISH = { height = 1.089 },  -- 0.54 m, height, conf 0.95
  QWILFISH_HISUI = { height = 1.188 },  -- 0.59 m, height, conf 0.88
  SHUCKLE = { height = 1.022 },  -- 0.61 m, height, conf 0.79
  HERACROSS = { height = 1.111 },  -- 1.67 m, height, conf 0.96
  SNEASEL = { height = 1.062 },  -- 0.96 m, height, conf 0.96
  URSARING = { height = 1.067 },  -- 1.92 m, height, conf 0.96
  MAGCARGO = { height = 1.054 },  -- 0.84 m, height, conf 0.84
  SWINUB = { height = 1.091 },  -- 0.44 m, height, conf 0.99
  REMORAID = { height = 1.111 },  -- 0.67 m, height, conf 0.91
  OCTILLERY = { height = 1.089 },  -- 0.98 m, height, conf 0.99
  DELIBIRD = { height = 1.020 },  -- 0.92 m, height, conf 0.93
  MANTINE = { height = 1.113 },  -- 2.34 m, height, conf 0.99
  SKARMORY = { height = 1.029 },  -- 1.75 m, height, conf 0.87
  HOUNDOOM = { height = 1.060 },  -- 1.48 m, height, conf 0.92
  KINGDRA = { height = 1.111 },  -- 2.00 m, height, conf 0.90
  PHANPY = { height = 1.065 },  -- 0.53 m, height, conf 0.77
  DONPHAN = { height = 1.042 },  -- 1.15 m, height, conf 1.00
  STANTLER = { height = 1.085 },  -- 1.52 m, height, conf 0.91
  HITMONTOP = { height = 1.173 },  -- 1.64 m, height, conf 0.91
  SMOOCHUM = { height = 1.222 },  -- 0.49 m, height, conf 0.81
  ELEKID = { height = 1.075 },  -- 0.65 m, height, conf 0.83
  MAGBY = { height = 1.410 },  -- 0.99 m, height, conf 0.87
  MILTANK = { height = 1.042 },  -- 1.25 m, height, conf 0.99
  BLISSEY = { height = 1.037 },  -- 1.56 m, height, conf 0.80
  RAIKOU = { height = 1.015 },  -- 1.93 m, height, conf 0.93
  ENTEI = { height = 1.015 },  -- 2.13 m, height, conf 0.90
  SUICUNE = { height = 1.029 },  -- 2.06 m, height, conf 0.92
  LARVITAR = { height = 1.182 },  -- 0.71 m, height, conf 0.57
  PUPITAR = { height = 1.167 },  -- 1.40 m, height, conf 0.86
  LUGIA = { height = 1.048 },  -- 5.45 m, height, conf 0.53
  HO_OH = { height = 1.022 },  -- 3.88 m, height, conf 0.67
  CELEBI = { height = 1.541 },  -- 0.92 m, height, conf 0.99
  TREECKO = { height = 1.267 },  -- 0.63 m, height, conf 0.92
  GROVYLE = { height = 1.228 },  -- 1.10 m, height, conf 1.00
  SCEPTILE = { height = 1.028 },  -- 1.75 m, height, conf 0.87
  TORCHIC = { height = 1.070 },  -- 0.43 m, height, conf 0.86
  MUDKIP = { height = 1.167 },  -- 0.47 m, height, conf 0.78
  MARSHTOMP = { height = 1.018 },  -- 0.71 m, height, conf 0.82
  SWAMPERT = { height = 1.017 },  -- 1.53 m, height, conf 0.84
  POOCHYENA = { height = 1.100 },  -- 0.55 m, height, conf 0.85
  ZIGZAGOON = { height = 1.105 },  -- 0.44 m, height, conf 0.81
  ZIGZAGOON_GALAR = { height = 1.128 },  -- 0.45 m, height, conf 0.80
  LINOONE = { height = 1.206 },  -- 0.60 m, height, conf 0.89
  LINOONE_GALAR = { height = 1.147 },  -- 0.57 m, height, conf 0.91
  WURMPLE = { height = 0.941 },  -- 0.28 m, length, conf 0.90
  SILCOON = { height = 1.070 },  -- 0.64 m, height, conf 0.94
  BEAUTIFLY = { height = 1.104 },  -- 1.10 m, height, conf 0.92
  CASCOON = { height = 1.026 },  -- 0.72 m, height, conf 0.97
  DUSTOX = { height = 1.070 },  -- 1.28 m, height, conf 0.80
  LOTAD = { height = 1.241 },  -- 0.62 m, height, conf 0.78
  LOMBRE = { height = 1.133 },  -- 1.36 m, height, conf 0.89
  LUDICOLO = { height = 1.087 },  -- 1.63 m, height, conf 0.87
  NUZLEAF = { height = 1.036 },  -- 1.04 m, height, conf 0.95
  SWELLOW = { height = 1.036 },  -- 0.72 m, height, conf 0.93
  WINGULL = { height = 1.024 },  -- 0.61 m, height, conf 0.87
  KIRLIA = { height = 1.167 },  -- 0.93 m, height, conf 0.87
  GARDEVOIR = { height = 1.014 },  -- 1.62 m, height, conf 0.93
  SURSKIT = { height = 1.048 },  -- 0.52 m, height, conf 0.98
  SHROOMISH = { height = 1.424 },  -- 0.57 m, height, conf 0.95
  BRELOOM = { height = 1.164 },  -- 1.40 m, height, conf 1.00
  SLAKOTH = { height = 1.071 },  -- 0.86 m, height, conf 0.85
  VIGOROTH = { height = 1.189 },  -- 1.66 m, height, conf 0.85
  SLAKING = { height = 1.053 },  -- 2.10 m, height, conf 0.74
  WHISMUR = { height = 1.132 },  -- 0.68 m, height, conf 0.91
  LOUDRED = { height = 1.016 },  -- 1.02 m, height, conf 0.99
  MAKUHITA = { height = 1.189 },  -- 1.19 m, height, conf 0.85
  HARIYAMA = { height = 1.039 },  -- 2.39 m, height, conf 0.90
  AZURILL = { height = 1.465 },  -- 0.29 m, height, conf 0.69
  SKITTY = { height = 1.125 },  -- 0.68 m, height, conf 0.95
  DELCATTY = { height = 1.036 },  -- 1.14 m, height, conf 1.00
  SABLEYE = { height = 1.116 },  -- 0.56 m, height, conf 0.60
  MAWILE = { height = 1.087 },  -- 0.65 m, height, conf 1.00
  AGGRON = { height = 1.056 },  -- 2.22 m, height, conf 0.99
  MEDITITE = { height = 1.150 },  -- 0.69 m, height, conf 0.94
  MEDICHAM = { height = 1.121 },  -- 1.46 m, height, conf 0.97
  ELECTRIKE = { height = 1.029 },  -- 0.62 m, height, conf 0.98
  MANECTRIC = { height = 1.045 },  -- 1.57 m, height, conf 0.90
  PLUSLE = { height = 1.140 },  -- 0.46 m, height, conf 0.81
  MINUN = { height = 1.195 },  -- 0.48 m, height, conf 0.81
  VOLBEAT = { height = 1.080 },  -- 0.76 m, height, conf 0.91
  ROSELIA = { height = 1.130 },  -- 0.34 m, height, conf 0.87
  GULPIN = { height = 1.128 },  -- 0.45 m, height, conf 0.71
  SWALOT = { height = 1.051 },  -- 1.79 m, height, conf 0.83
  CARVANHA = { height = 1.060 },  -- 0.85 m, height, conf 0.91
  SHARPEDO = { height = 1.014 },  -- 1.82 m, height, conf 0.98
  WAILMER = { height = 0.423 },  -- 0.85 m, length, conf 0.51
  WAILORD = { height = 0.438 },  -- 6.36 m, length, conf 0.90
  NUMEL = { height = 1.021 },  -- 0.71 m, height, conf 0.90
  CAMERUPT = { height = 1.017 },  -- 1.93 m, height, conf 0.89
  TORKOAL = { height = 1.032 },  -- 0.52 m, height, conf 0.59
  SPOINK = { height = 1.703 },  -- 1.19 m, height, conf 0.81
  GRUMPIG = { height = 1.030 },  -- 0.93 m, height, conf 0.80
  SPINDA = { height = 1.020 },  -- 1.12 m, height, conf 0.70
  VIBRAVA = { height = 1.283 },  -- 1.41 m, height, conf 0.79
  FLYGON = { height = 1.182 },  -- 2.36 m, height, conf 0.81
  CACNEA = { height = 1.108 },  -- 0.44 m, height, conf 0.59
  ZANGOOSE = { height = 1.082 },  -- 1.41 m, height, conf 0.94
  SEVIPER = { height = 0.360 },  -- 0.97 m, length, conf 0.92
  LUNATONE = { height = 1.186 },  -- 1.19 m, height, conf 0.82
  BARBOACH = { height = 1.069 },  -- 0.43 m, height, conf 0.89
  WHISCASH = { height = 1.295 },  -- 1.17 m, height, conf 0.84
  CORPHISH = { height = 1.045 },  -- 0.63 m, height, conf 0.98
  CRAWDAUNT = { height = 1.050 },  -- 1.16 m, height, conf 0.93
  BALTOY = { height = 1.027 },  -- 0.51 m, height, conf 0.70
  CLAYDOL = { height = 1.098 },  -- 1.65 m, height, conf 0.94
  LILEEP = { height = 1.111 },  -- 1.11 m, height, conf 0.98
  ANORITH = { height = 1.040 },  -- 0.73 m, height, conf 0.92
  ARMALDO = { height = 1.015 },  -- 1.52 m, height, conf 0.89
  FEEBAS = { height = 1.021 },  -- 0.61 m, height, conf 0.94
  MILOTIC = { height = 0.313 },  -- 1.94 m, length, conf 0.90
  CASTFORM = { height = 1.353 },  -- 0.41 m, height, conf 0.98
  CASTFORM_SUNNY = { height = 1.353 },  -- (its weather looks: the same Pokemon's)
  CASTFORM_RAINY = { height = 1.353 },
  CASTFORM_SNOWY = { height = 1.353 },
  KECLEON = { height = 1.019 },  -- 1.02 m, height, conf 0.98
  SHUPPET = { height = 1.559 },  -- 0.94 m, height, conf 0.60
  DUSKULL = { height = 1.075 },  -- 0.86 m, height, conf 0.60
  DUSCLOPS = { height = 1.029 },  -- 1.65 m, height, conf 0.60
  CHIMECHO = { height = 1.132 },  -- 0.68 m, height, conf 0.86
  ABSOL = { height = 1.167 },  -- 1.40 m, height, conf 0.97
  WYNAUT = { height = 1.375 },  -- 0.82 m, height, conf 0.89
  SPHEAL = { height = 1.118 },  -- 0.89 m, height, conf 0.95
  SEALEO = { height = 1.043 },  -- 1.15 m, height, conf 0.98
  WALREIN = { height = 1.061 },  -- 1.49 m, height, conf 0.96
  HUNTAIL = { height = 0.717 },  -- 1.22 m, length, conf 0.90
  GOREBYSS = { height = 0.491 },  -- 0.88 m, length, conf 0.82
  BAGON = { height = 1.020 },  -- 0.61 m, height, conf 0.63
  SHELGON = { height = 1.021 },  -- 1.12 m, height, conf 0.91
  SALAMENCE = { height = 1.014 },  -- 1.52 m, height, conf 0.92
  BELDUM = { height = 1.194 },  -- 0.72 m, height, conf 0.71
  METANG = { height = 1.132 },  -- 1.36 m, height, conf 0.87
  METAGROSS = { height = 1.096 },  -- 1.75 m, height, conf 0.90
  REGIROCK = { height = 1.014 },  -- 1.73 m, height, conf 0.99
  REGICE = { height = 1.045 },  -- 1.88 m, height, conf 0.94
  LATIAS = { height = 1.220 },  -- 1.71 m, height, conf 0.82
  LATIOS = { height = 1.145 },  -- 2.29 m, height, conf 0.81
  KYOGRE = { height = 0.484 },  -- 2.18 m, length, conf 0.66
  GROUDON = { height = 1.014 },  -- 3.55 m, height, conf 0.89
  RAYQUAZA = { height = 0.472 },  -- 3.31 m, length, conf 0.90
  JIRACHI = { height = 1.189 },  -- 0.36 m, height, conf 0.94
  GROTLE = { height = 1.052 },  -- 1.16 m, height, conf 0.95
  TORTERRA = { height = 1.026 },  -- 2.26 m, height, conf 0.94
  CHIMCHAR = { height = 1.200 },  -- 0.60 m, height, conf 0.86
  MONFERNO = { height = 1.308 },  -- 1.18 m, height, conf 0.99
  PIPLUP = { height = 1.147 },  -- 0.46 m, height, conf 0.86
  PRINPLUP = { height = 1.053 },  -- 0.84 m, height, conf 0.92
  EMPOLEON = { height = 1.013 },  -- 1.72 m, height, conf 0.94
  STARLY = { height = 1.026 },  -- 0.31 m, height, conf 0.86
  STARAVIA = { height = 1.019 },  -- 0.61 m, height, conf 0.81
  STARAPTOR = { height = 1.062 },  -- 1.27 m, height, conf 0.90
  BIDOOF = { height = 1.128 },  -- 0.56 m, height, conf 0.84
  KRICKETUNE = { height = 1.121 },  -- 1.12 m, height, conf 0.99
  SHINX = { height = 1.056 },  -- 0.53 m, height, conf 0.94
  LUXIO = { height = 1.021 },  -- 0.92 m, height, conf 1.00
  BUDEW = { height = 1.350 },  -- 0.27 m, height, conf 0.69
  CRANIDOS = { height = 1.036 },  -- 0.93 m, height, conf 0.87
  RAMPARDOS = { height = 1.026 },  -- 1.64 m, height, conf 0.97
  SHIELDON = { height = 1.026 },  -- 0.51 m, height, conf 0.62
  BASTIODON = { height = 1.070 },  -- 1.39 m, height, conf 0.99
  MOTHIM = { height = 1.022 },  -- 0.92 m, height, conf 0.89
  COMBEE = { height = 1.267 },  -- 0.38 m, height, conf 0.88
  VESPIQUEN = { height = 1.017 },  -- 1.22 m, height, conf 0.94
  PACHIRISU = { height = 1.122 },  -- 0.45 m, height, conf 0.89
  FLOATZEL = { height = 1.029 },  -- 1.13 m, height, conf 0.99
  CHERUBI = { height = 1.094 },  -- 0.44 m, height, conf 0.95
  GASTRODON = { height = 1.074 },  -- 0.97 m, height, conf 0.94
  GASTRODON_EAST = { height = 1.093 },  -- 0.98 m, height, conf 0.95
  AMBIPOM = { height = 1.057 },  -- 1.27 m, height, conf 0.89
  DRIFLOON = { height = 1.240 },  -- 0.50 m, height, conf 0.60
  DRIFBLIM = { height = 1.245 },  -- 1.49 m, height, conf 0.60
  MISMAGIUS = { height = 1.136 },  -- 1.02 m, height, conf 0.60
  HONCHKROW = { height = 1.054 },  -- 0.95 m, height, conf 0.98
  PURUGLY = { height = 1.069 },  -- 1.07 m, height, conf 0.99
  CHINGLING = { height = 1.677 },  -- 0.34 m, height, conf 0.90
  STUNKY = { height = 1.190 },  -- 0.48 m, height, conf 0.69
  SKUNTANK = { height = 1.037 },  -- 1.04 m, height, conf 0.92
  BRONZOR = { height = 1.361 },  -- 0.68 m, height, conf 0.61
  BRONZONG = { height = 1.103 },  -- 1.43 m, height, conf 0.92
  BONSLY = { height = 1.120 },  -- 0.56 m, height, conf 0.69
  MIME_JR = { height = 1.052 },  -- 0.63 m, height, conf 0.75
  HAPPINY = { height = 1.190 },  -- 0.71 m, height, conf 0.73
  CHATOT = { height = 1.049 },  -- 0.52 m, height, conf 0.91
  SPIRITOMB = { height = 1.192 },  -- 1.19 m, height, conf 0.60
  GIBLE = { height = 1.059 },  -- 0.74 m, height, conf 0.90
  GARCHOMP = { height = 1.053 },  -- 2.00 m, height, conf 0.87
  MUNCHLAX = { height = 1.021 },  -- 0.61 m, height, conf 0.55
  RIOLU = { height = 1.067 },  -- 0.75 m, height, conf 0.86
  HIPPOPOTAS = { height = 1.050 },  -- 0.84 m, height, conf 0.98
  CROAGUNK = { height = 1.167 },  -- 0.82 m, height, conf 0.90
  TOXICROAK = { height = 1.111 },  -- 1.44 m, height, conf 0.91
  CARNIVINE = { height = 1.067 },  -- 1.49 m, height, conf 0.79
  FINNEON = { height = 1.303 },  -- 0.52 m, height, conf 0.86
  MANTYKE = { height = 1.289 },  -- 1.29 m, height, conf 0.95
  SNOVER = { height = 1.039 },  -- 1.04 m, height, conf 0.99
  ABOMASNOW = { height = 1.130 },  -- 2.49 m, height, conf 0.80
  WEAVILE = { height = 1.246 },  -- 1.37 m, height, conf 0.97
  MAGNEZONE = { height = 1.071 },  -- 1.29 m, height, conf 0.87
  LICKILICKY = { height = 1.167 },  -- 1.98 m, height, conf 0.98
  RHYPERIOR = { height = 1.015 },  -- 2.44 m, height, conf 0.82
  ELECTIVIRE = { height = 1.169 },  -- 2.10 m, height, conf 0.92
  MAGMORTAR = { height = 1.108 },  -- 1.77 m, height, conf 0.88
  TOGEKISS = { height = 1.190 },  -- 1.79 m, height, conf 0.69
  YANMEGA = { height = 1.368 },  -- 2.60 m, height, conf 0.79
  LEAFEON = { height = 1.180 },  -- 1.18 m, height, conf 0.96
  GLISCOR = { height = 1.164 },  -- 2.33 m, height, conf 0.66
  MAMOSWINE = { height = 1.043 },  -- 2.61 m, height, conf 0.81
  PORYGON_Z = { height = 1.100 },  -- 0.99 m, height, conf 0.81
  DUSKNOIR = { height = 1.161 },  -- 2.56 m, height, conf 0.60
  FROSLASS = { height = 1.214 },  -- 1.58 m, height, conf 0.60
  ROTOM = { height = 1.125 },  -- 0.34 m, height, conf 0.60
  ROTOM_FAN = { height = 1.345 },  -- 0.40 m, height, conf 0.78
  ROTOM_FROST = { height = 1.292 },  -- 0.39 m, height, conf 0.75
  ROTOM_HEAT = { height = 1.436 },  -- 0.43 m, height, conf 0.82
  ROTOM_MOW = { height = 1.111 },  -- 0.33 m, height, conf 0.86
  ROTOM_WASH = { height = 1.436 },  -- 0.43 m, height, conf 0.75
  UXIE = { height = 1.243 },  -- 0.37 m, height, conf 0.77
  MESPRIT = { height = 1.560 },  -- 0.47 m, height, conf 0.86
  AZELF = { height = 1.094 },  -- 0.33 m, height, conf 0.71
  DIALGA_ORIGIN = { height = 1.021 },  -- 7.15 m, rescaled to the form's own height (5.4 -> 7 m)
  PALKIA = { height = 1.149 },  -- 4.83 m, height, conf 0.59
  PALKIA_ORIGIN = { height = 1.055 },  -- 6.65 m, rescaled to the form's own height (4.2 -> 6.3 m)
  HEATRAN = { height = 1.036 },  -- 1.76 m, height, conf 0.95
  GIRATINA = { height = 1.099 },  -- 4.94 m, height, conf 0.60
  GIRATINA_ORIGIN = { height = 1.104 },  -- 7.62 m, rescaled to the form's own height (4.5 -> 6.9 m)
  CRESSELIA = { height = 1.059 },  -- 1.59 m, height, conf 1.00
  PHIONE = { height = 1.324 },  -- 0.53 m, height, conf 0.98
  MANAPHY = { height = 1.316 },  -- 0.40 m, height, conf 0.95
  DARKRAI = { height = 1.092 },  -- 1.64 m, height, conf 0.90
  SHAYMIN = { height = 1.097 },  -- 0.22 m, height, conf 0.75
  SHAYMIN_SKY = { height = 1.327 },  -- 0.53 m, rescaled to the form's own height (0.2 -> 0.4 m)
  ARCEUS = { height = 1.081 },  -- 3.46 m, height, conf 0.85
  VICTINI = { height = 1.148 },  -- 0.46 m, height, conf 0.81
  SNIVY = { height = 1.162 },  -- 0.70 m, height, conf 0.98
  SERVINE = { height = 1.017 },  -- 0.81 m, height, conf 0.87
  SERPERIOR = { height = 0.395 },  -- 1.30 m, length, conf 0.90
  TEPIG = { height = 1.154 },  -- 0.58 m, height, conf 0.82
  PIGNITE = { height = 1.175 },  -- 1.18 m, height, conf 0.93
  EMBOAR = { height = 1.068 },  -- 1.71 m, height, conf 0.96
  OSHAWOTT = { height = 1.500 },  -- 0.75 m, height, conf 0.97
  DEWOTT = { height = 1.018 },  -- 0.81 m, height, conf 0.84
  SAMUROTT = { height = 1.150 },  -- 1.73 m, height, conf 1.00
  PATRAT = { height = 1.125 },  -- 0.56 m, height, conf 0.88
  LILLIPUP = { height = 1.116 },  -- 0.45 m, height, conf 0.88
  HERDIER = { height = 1.094 },  -- 0.98 m, height, conf 0.92
  STOUTLAND = { height = 1.015 },  -- 1.22 m, height, conf 0.96
  LIEPARD = { height = 1.161 },  -- 1.28 m, height, conf 0.97
  PANSAGE = { height = 1.143 },  -- 0.69 m, height, conf 0.95
  SIMISAGE = { height = 1.071 },  -- 1.18 m, height, conf 1.00
  PANSEAR = { height = 1.093 },  -- 0.66 m, height, conf 0.94
  PANPOUR = { height = 1.068 },  -- 0.64 m, height, conf 0.90
  MUSHARNA = { height = 1.207 },  -- 1.33 m, height, conf 0.99
  TRANQUILL = { height = 1.018 },  -- 0.61 m, height, conf 0.78
  BLITZLE = { height = 1.051 },  -- 0.84 m, height, conf 0.81
  ZEBSTRIKA = { height = 1.028 },  -- 1.64 m, height, conf 1.00
  ROGGENROLA = { height = 1.056 },  -- 0.42 m, height, conf 0.57
  BOLDORE = { height = 1.040 },  -- 0.94 m, height, conf 0.82
  WOOBAT = { height = 1.206 },  -- 0.48 m, height, conf 0.88
  SWOOBAT = { height = 1.357 },  -- 1.22 m, height, conf 0.82
  DRILBUR = { height = 1.020 },  -- 0.31 m, height, conf 0.67
  EXCADRILL = { height = 1.095 },  -- 0.77 m, height, conf 0.87
  TIMBURR = { height = 1.619 },  -- 0.97 m, height, conf 0.96
  GURDURR = { height = 1.141 },  -- 1.37 m, height, conf 1.00
  CONKELDURR = { height = 1.078 },  -- 1.51 m, height, conf 0.88
  TYMPOLE = { height = 1.294 },  -- 0.65 m, height, conf 0.97
  PALPITOAD = { height = 1.213 },  -- 0.97 m, height, conf 0.97
  SEISMITOAD = { height = 1.066 },  -- 1.60 m, height, conf 0.81
  THROH = { height = 1.039 },  -- 1.35 m, height, conf 0.88
  SAWK = { height = 1.143 },  -- 1.60 m, height, conf 0.89
  SEWADDLE = { height = 1.059 },  -- 0.32 m, height, conf 0.86
  SWADLOON = { height = 1.073 },  -- 0.54 m, height, conf 0.94
  WHIRLIPEDE = { height = 1.419 },  -- 1.70 m, height, conf 0.91
  SCOLIPEDE = { height = 1.098 },  -- 2.74 m, height, conf 0.92
  COTTONEE = { height = 1.778 },  -- 0.53 m, height, conf 0.79
  WHIMSICOTT = { height = 1.308 },  -- 0.92 m, height, conf 0.81
  PETILIL = { height = 1.133 },  -- 0.57 m, height, conf 0.84
  LILLIGANT_HISUI = { height = 1.000 },  -- 1.20 m, rescaled to the form's own height (1.1 -> 1.2 m)
  BASCULIN = { height = 1.154 },  -- 1.15 m, height, conf 0.86
  BASCULIN_WHITE_STRIPED = { height = 0.709 },  -- 0.71 m, length, conf 0.60
  SANDILE = { height = 1.308 },  -- 0.92 m, height, conf 0.87
  KROKOROK = { height = 1.033 },  -- 1.03 m, height, conf 0.95
  DARUMAKA = { height = 1.139 },  -- 0.68 m, height, conf 0.78
  DARUMAKA_GALAR = { height = 1.464 },  -- 1.02 m, rescaled to the form's own height (0.6 -> 0.7 m)
  DARMANITAN = { height = 1.015 },  -- 1.32 m, height, conf 0.91
  DARMANITAN_GALAR_STANDARD = { height = 1.072 },  -- 1.82 m, rescaled to the form's own height (1.3 -> 1.7 m)
  MARACTUS = { height = 1.014 },  -- 1.01 m, height, conf 0.95
  DWEBBLE = { height = 1.061 },  -- 0.32 m, height, conf 0.66
  SCRAGGY = { height = 1.051 },  -- 0.63 m, height, conf 0.89
  SCRAFTY = { height = 1.246 },  -- 1.37 m, height, conf 0.98
  SIGILYPH = { height = 1.068 },  -- 1.50 m, height, conf 0.83
  YAMASK = { height = 1.211 },  -- 0.60 m, height, conf 0.60
  YAMASK_GALAR = { height = 1.158 },  -- 0.58 m, height, conf 0.60
  COFAGRIGUS = { height = 1.066 },  -- 1.81 m, height, conf 0.60
  TIRTOUGA = { height = 1.051 },  -- 0.74 m, height, conf 0.98
  ARCHEN = { height = 1.205 },  -- 0.60 m, height, conf 0.95
  ARCHEOPS = { height = 1.036 },  -- 1.45 m, height, conf 0.92
  TRUBBISH = { height = 1.054 },  -- 0.63 m, height, conf 0.77
  ZOROARK_HISUI = { height = 1.041 },  -- 1.67 m, height, conf 0.60
  MINCCINO = { height = 1.061 },  -- 0.42 m, height, conf 0.89
  GOTHORITA = { height = 1.173 },  -- 0.82 m, height, conf 0.88
  SOLOSIS = { height = 1.179 },  -- 0.35 m, height, conf 0.91
  DUOSION = { height = 1.333 },  -- 0.80 m, height, conf 0.95
  REUNICLUS = { height = 1.151 },  -- 1.15 m, height, conf 0.81
  VANILLITE = { height = 1.056 },  -- 0.42 m, height, conf 0.80
  VANILLISH = { height = 1.017 },  -- 1.12 m, height, conf 0.89
  VANILLUXE = { height = 1.081 },  -- 1.41 m, height, conf 0.97
  DEERLING = { height = 1.020 },  -- 0.61 m, height, conf 0.73
  SAWSBUCK = { height = 1.027 },  -- 1.95 m, height, conf 0.97
  EMOLGA = { height = 1.222 },  -- 0.49 m, height, conf 0.89
  KARRABLAST = { height = 1.286 },  -- 0.64 m, height, conf 0.87
  ESCAVALIER = { height = 1.044 },  -- 1.04 m, height, conf 0.98
  FOONGUS = { height = 1.091 },  -- 0.22 m, height, conf 0.80
  AMOONGUSS = { height = 1.056 },  -- 0.63 m, height, conf 0.98
  JELLICENT = { height = 1.103 },  -- 2.43 m, height, conf 0.60
  ALOMOMOLA = { height = 1.095 },  -- 1.31 m, height, conf 0.96
  JOLTIK = { height = 1.125 },  -- 0.11 m, height, conf 0.63
  GALVANTULA = { height = 1.019 },  -- 0.81 m, height, conf 0.93
  FERROSEED = { height = 1.111 },  -- 0.67 m, height, conf 0.84
  KLINK = { height = 1.025 },  -- 0.31 m, height, conf 0.50
  KLINKLANG = { height = 1.018 },  -- 0.61 m, height, conf 0.70
  EELEKTRIK = { height = 1.063 },  -- 1.28 m, height, conf 0.92
  EELEKTROSS = { height = 0.623 },  -- 1.31 m, length, conf 0.99
  ELGYEM = { height = 1.119 },  -- 0.56 m, height, conf 0.85
  BEHEEYEM = { height = 1.102 },  -- 1.10 m, height, conf 0.92
  LITWICK = { height = 1.108 },  -- 0.33 m, height, conf 0.60
  CHANDELURE = { height = 1.078 },  -- 1.08 m, height, conf 0.60
  FRAXURE = { height = 1.052 },  -- 1.05 m, height, conf 0.99
  BEARTIC = { height = 1.027 },  -- 2.67 m, height, conf 0.88
  CRYOGONAL = { height = 1.114 },  -- 1.23 m, height, conf 0.82
  SHELMET = { height = 1.086 },  -- 0.43 m, height, conf 0.88
  ACCELGOR = { height = 1.442 },  -- 1.15 m, height, conf 0.94
  STUNFISK = { height = 1.071 },  -- 0.75 m, height, conf 0.92
  STUNFISK_GALAR = { height = 1.316 },  -- 0.92 m, height, conf 0.99
  MIENFOO = { height = 1.476 },  -- 1.33 m, height, conf 0.99
  MIENSHAO = { height = 1.045 },  -- 1.46 m, height, conf 0.94
  DRUDDIGON = { height = 1.042 },  -- 1.67 m, height, conf 0.99
  GOLURK = { height = 1.053 },  -- 2.95 m, height, conf 0.60
  PAWNIARD = { height = 1.045 },  -- 0.52 m, height, conf 0.84
  BISHARP = { height = 1.028 },  -- 1.65 m, height, conf 0.99
  BOUFFALANT = { height = 1.053 },  -- 1.68 m, height, conf 0.89
  RUFFLET = { height = 1.125 },  -- 0.56 m, height, conf 0.81
  BRAVIARY = { height = 1.073 },  -- 1.61 m, height, conf 0.84
  BRAVIARY_HISUI = { height = 1.000 },  -- 1.70 m, rescaled to the form's own height (1.5 -> 1.7 m)
  VULLABY = { height = 1.034 },  -- 0.52 m, height, conf 0.81
  DEINO = { height = 1.042 },  -- 0.83 m, height, conf 0.92
  ZWEILOUS = { height = 1.050 },  -- 1.47 m, height, conf 0.92
  HYDREIGON = { height = 1.256 },  -- 2.26 m, height, conf 1.00
  LARVESTA = { height = 1.065 },  -- 1.17 m, height, conf 0.94
  VOLCARONA = { height = 1.104 },  -- 1.77 m, height, conf 0.79
  COBALION = { height = 1.039 },  -- 2.18 m, height, conf 0.93
  TERRAKION = { height = 1.017 },  -- 1.93 m, height, conf 0.91
  VIRIZION = { height = 1.029 },  -- 2.06 m, height, conf 0.93
  TORNADUS = { height = 1.190 },  -- 1.78 m, height, conf 0.95
  TORNADUS_THERIAN = { height = 1.023 },  -- 1.43 m, rescaled to the form's own height (1.5 -> 1.4 m)
  THUNDURUS = { height = 1.081 },  -- 1.62 m, height, conf 0.90
  THUNDURUS_THERIAN = { height = 1.083 },  -- 3.25 m, rescaled to the form's own height (1.5 -> 3 m)
  RESHIRAM = { height = 1.012 },  -- 3.24 m, height, conf 0.75
  LANDORUS = { height = 1.013 },  -- 1.52 m, height, conf 0.91
  LANDORUS_THERIAN = { height = 1.012 },  -- 1.32 m, rescaled to the form's own height (1.5 -> 1.3 m)
  KYUREM = { height = 1.027 },  -- 3.08 m, height, conf 0.84
  KYUREM_BLACK = { height = 1.052 },  -- 3.47 m, rescaled to the form's own height (3 -> 3.3 m)
  KYUREM_WHITE = { height = 1.033 },  -- 3.72 m, rescaled to the form's own height (3 -> 3.6 m)
  KELDEO = { height = 1.085 },  -- 1.52 m, height, conf 0.95
  MELOETTA = { height = 1.176 },  -- 0.71 m, height, conf 0.95
  CHESPIN = { height = 1.020 },  -- 0.41 m, height, conf 0.72
  QUILLADIN = { height = 1.060 },  -- 0.74 m, height, conf 0.90
  CHESNAUGHT = { height = 1.039 },  -- 1.66 m, height, conf 0.89
  FENNEKIN = { height = 1.021 },  -- 0.41 m, height, conf 0.77
  BRAIXEN = { height = 1.030 },  -- 1.03 m, height, conf 0.96
  DELPHOX = { height = 1.024 },  -- 1.54 m, height, conf 0.88
  FROGADIER = { height = 1.068 },  -- 0.64 m, height, conf 0.96
  BUNNELBY = { height = 1.033 },  -- 0.41 m, height, conf 0.75
  DIGGERSBY = { height = 1.043 },  -- 1.04 m, height, conf 0.99
  FLETCHLING = { height = 1.061 },  -- 0.32 m, height, conf 0.90
  FLETCHINDER = { height = 1.293 },  -- 0.91 m, height, conf 0.88
  TALONFLAME = { height = 1.011 },  -- 1.21 m, height, conf 1.00
  SPEWPA = { height = 1.086 },  -- 0.33 m, height, conf 0.71
  VIVILLON = { height = 1.014 },  -- 1.22 m, height, conf 0.84
  LITLEO = { height = 1.022 },  -- 0.61 m, height, conf 0.89
  PYROAR = { height = 1.055 },  -- 1.58 m, height, conf 0.97
  FLOETTE = { height = 1.048 },  -- 0.21 m, height, conf 0.62
  FLOETTE_BLUE = { height = 1.048 },  -- 0.21 m, height, conf 0.62
  FLOETTE_ETERNAL = { height = 1.146 },  -- 0.23 m, height, conf 0.71
  FLOETTE_ORANGE = { height = 1.048 },  -- 0.21 m, height, conf 0.62
  FLOETTE_WHITE = { height = 1.048 },  -- 0.21 m, height, conf 0.62
  FLOETTE_YELLOW = { height = 1.048 },  -- 0.21 m, height, conf 0.62
  FLORGES = { height = 1.014 },  -- 1.11 m, height, conf 0.80
  FLORGES_BLUE = { height = 1.014 },  -- 1.11 m, height, conf 0.80
  FLORGES_ORANGE = { height = 1.014 },  -- 1.11 m, height, conf 0.80
  FLORGES_WHITE = { height = 1.014 },  -- 1.11 m, height, conf 0.80
  FLORGES_YELLOW = { height = 1.014 },  -- 1.11 m, height, conf 0.80
  SKIDDO = { height = 1.160 },  -- 1.04 m, height, conf 0.95
  MEOWSTIC_FEMALE = { height = 1.034 },  -- 0.62 m, height, conf 0.94
  HONEDGE = { height = 1.056 },  -- 0.84 m, height, conf 0.60
  DOUBLADE = { height = 1.077 },  -- 0.86 m, height, conf 0.60
  SPRITZEE = { height = 1.167 },  -- 0.23 m, height, conf 0.94
  INKAY = { height = 1.205 },  -- 0.48 m, height, conf 0.93
  SKRELP = { height = 1.039 },  -- 0.52 m, height, conf 0.83
  DRAGALGE = { height = 1.150 },  -- 2.07 m, height, conf 0.95
  CLAWITZER = { height = 1.026 },  -- 1.33 m, height, conf 0.87
  HELIOPTILE = { height = 1.316 },  -- 0.66 m, height, conf 0.94
  TYRUNT = { height = 1.087 },  -- 0.87 m, height, conf 0.99
  TYRANTRUM = { height = 1.038 },  -- 2.60 m, height, conf 0.89
  AURORUS = { height = 1.198 },  -- 3.23 m, height, conf 0.92
  SYLVEON = { height = 1.069 },  -- 1.07 m, height, conf 1.00
  HAWLUCHA = { height = 1.033 },  -- 0.83 m, height, conf 0.97
  CARBINK = { height = 1.125 },  -- 0.34 m, height, conf 0.72
  GOOMY = { height = 1.116 },  -- 0.34 m, height, conf 0.82
  SLIGGOO = { height = 1.067 },  -- 0.85 m, height, conf 0.88
  GOODRA_HISUI = { height = 1.060 },  -- 1.80 m, rescaled to the form's own height (2 -> 1.7 m)
  KLEFKI = { height = 1.080 },  -- 0.22 m, height, conf 0.42
  PHANTUMP = { height = 1.100 },  -- 0.44 m, height, conf 0.60
  TREVENANT = { height = 1.024 },  -- 1.53 m, height, conf 0.60
  PUMPKABOO = { height = 1.179 },  -- 0.47 m, height, conf 0.60
  PUMPKABOO_LARGE = { height = 1.166 },  -- 0.58 m, rescaled to the form's own height (0.4 -> 0.5 m)
  PUMPKABOO_SMALL = { height = 1.181 },  -- 0.35 m, rescaled to the form's own height (0.4 -> 0.3 m)
  PUMPKABOO_SUPER = { height = 1.151 },  -- 0.92 m, rescaled to the form's own height (0.4 -> 0.8 m)
  GOURGEIST = { height = 1.047 },  -- 0.94 m, height, conf 0.60
  GOURGEIST_LARGE = { height = 1.041 },  -- 1.14 m, rescaled to the form's own height (0.9 -> 1.1 m)
  GOURGEIST_SMALL = { height = 1.029 },  -- 0.72 m, rescaled to the form's own height (0.9 -> 0.7 m)
  GOURGEIST_SUPER = { height = 1.038 },  -- 1.76 m, rescaled to the form's own height (0.9 -> 1.7 m)
  BERGMITE = { height = 1.023 },  -- 1.02 m, height, conf 0.81
  AVALUGG = { height = 1.032 },  -- 2.06 m, height, conf 0.99
  AVALUGG_HISUI = { height = 1.069 },  -- 1.50 m, rescaled to the form's own height (2 -> 1.4 m)
  NOIBAT = { height = 1.070 },  -- 0.54 m, height, conf 0.85
  NOIVERN = { front = 0.6, front_dy = -2, height = 1.039 },  -- 1.56 m, height, conf 0.94
  YVELTAL = { height = 1.065 },  -- 6.17 m, height, conf 0.53
  ZYGARDE = { height = 0.805 },  -- 4.03 m, length, conf 0.90
  ZYGARDE_10 = { height = 1.017 },  -- 1.22 m, rescaled to the form's own height (5 -> 1.2 m)
  ZYGARDE_COMPLETE = { height = 1.000 },  -- 4.50 m, rescaled to the form's own height (5 -> 4.5 m)
  DIANCIE = { height = 1.121 },  -- 0.79 m, height, conf 0.96
  -- forms whose own height the atlas now carries (2026-12-07), and the forms added then
  SLIGGOO_HISUI = { height = 1.143 },  -- 0.80 m, rescaled to the form's own height (0.8 -> 0.7 m)
  ARCEUS_FIGHTING = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_FLYING = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_POISON = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_GROUND = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_ROCK = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_BUG = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_GHOST = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_STEEL = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_FIRE = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_WATER = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_GRASS = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_ELECTRIC = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_PSYCHIC = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_ICE = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_DRAGON = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_DARK = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  ARCEUS_FAIRY = { height = 1.081 },  -- as ARCEUS (the same height; not measured yet)
  KELDEO_RESOLUTE = { height = 1.085 },  -- as KELDEO (the same height; not measured yet)
  MINIOR_RED = { height = 1.243 },  -- as MINIOR (the same height; not measured yet)
  EISCUE_NOICE = { height = 1.037 },  -- as EISCUE (the same height; not measured yet)
  DARMANITAN_ZEN = { height = 1.015 },  -- as DARMANITAN (the same height; not measured yet)
  CRAMORANT_GULPING = { height = 1.013 },  -- as CRAMORANT (the same height; not measured yet)
  CRAMORANT_GORGING = { height = 1.013 },  -- as CRAMORANT (the same height; not measured yet)
  MELOETTA_PIROUETTE = { height = 1.176 },  -- as MELOETTA (the same height; not measured yet)
  DEERLING_SUMMER = { height = 1.020 },  -- as tall as its base
  DEERLING_AUTUMN = { height = 1.020 },  -- as tall as its base
  DEERLING_WINTER = { height = 1.020 },  -- as tall as its base
  SAWSBUCK_SUMMER = { height = 1.027 },  -- as tall as its base
  SAWSBUCK_AUTUMN = { height = 1.027 },  -- as tall as its base
  SAWSBUCK_WINTER = { height = 1.027 },  -- as tall as its base
  HOOPA = { height = 1.220 },  -- 0.61 m, height, conf 0.60
  HOOPA_UNBOUND = { height = 1.043 },  -- 6.78 m, rescaled to the form's own height (0.5 -> 6.5 m)
  VOLCANION = { height = 1.047 },  -- 1.78 m, height, conf 0.96
  TORRACAT = { height = 1.059 },  -- 0.74 m, height, conf 0.88
  INCINEROAR = { height = 1.104 },  -- 1.99 m, height, conf 0.86
  POPPLIO = { height = 1.026 },  -- 0.41 m, height, conf 0.83
  BRIONNE = { height = 1.018 },  -- 0.61 m, height, conf 0.80
  PRIMARINA = { height = 0.688 },  -- 1.24 m, length, conf 0.91
  PIKIPEK = { height = 1.024 },  -- 0.31 m, height, conf 0.85
  TOUCANNON = { height = 1.053 },  -- 1.16 m, height, conf 0.94
  YUNGOOS = { height = 1.057 },  -- 0.42 m, height, conf 0.97
  VIKAVOLT = { height = 1.098 },  -- 1.65 m, height, conf 0.85
  CRABOMINABLE = { height = 1.049 },  -- 1.78 m, height, conf 0.96
  ORICORIO = { height = 1.033 },  -- 0.62 m, height, conf 0.96
  ORICORIO_POM_POM = { height = 1.125 },  -- 0.68 m, height, conf 0.85
  CUTIEFLY = { height = 1.400 },  -- 0.14 m, height, conf 0.70
  RIBOMBEE = { height = 1.118 },  -- 0.22 m, height, conf 0.86
  LYCANROC = { height = 1.069 },  -- 0.85 m, height, conf 0.97
  LYCANROC_DUSK = { height = 1.031 },  -- 0.82 m, height, conf 0.94
  LYCANROC_MIDNIGHT = { height = 1.081 },  -- 1.19 m, rescaled to the form's own height (0.8 -> 1.1 m)
  WISHIWASHI = { height = 1.038 },  -- 0.21 m, height, conf 0.85
  TOXAPEX = { height = 1.045 },  -- 0.73 m, height, conf 0.99
  MUDBRAY = { height = 1.196 },  -- 1.20 m, height, conf 0.75
  MUDSDALE = { height = 1.235 },  -- 3.09 m, height, conf 0.96
  DEWPIDER = { height = 1.049 },  -- 0.32 m, height, conf 0.75
  ARAQUANID = { height = 1.086 },  -- 1.96 m, height, conf 0.79
  FOMANTIS = { height = 1.133 },  -- 0.34 m, height, conf 0.86
  MORELULL = { height = 1.020 },  -- 0.20 m, height, conf 0.55
  SHIINOTIC = { height = 1.061 },  -- 1.06 m, height, conf 0.78
  SALANDIT = { height = 1.048 },  -- 0.63 m, height, conf 0.86
  SALAZZLE = { height = 1.016 },  -- 1.22 m, height, conf 0.94
  STUFFUL = { height = 1.410 },  -- 0.70 m, height, conf 0.96
  BEWEAR = { height = 1.015 },  -- 2.13 m, height, conf 0.87
  BOUNSWEET = { height = 1.056 },  -- 0.32 m, height, conf 0.82
  TSAREENA = { height = 1.028 },  -- 1.23 m, height, conf 0.91
  COMFEY = { height = 1.250 },  -- 0.12 m, height, conf 0.62
  ORANGURU = { height = 1.237 },  -- 1.86 m, height, conf 0.83
  WIMPOD = { height = 1.026 },  -- 0.51 m, height, conf 0.88
  GOLISOPOD = { height = 1.012 },  -- 2.02 m, height, conf 0.83
  SANDYGAST = { height = 1.098 },  -- 0.55 m, length, conf 0.90
  PYUKUMUKU = { height = 1.034 },  -- 0.31 m, height, conf 0.93
  TYPE_NULL = { height = 1.013 },  -- 1.93 m, height, conf 0.94
  MINIOR = { height = 1.243 },  -- 0.37 m, height, conf 0.46
  KOMALA = { height = 1.026 },  -- 0.41 m, height, conf 0.72
  TOGEDEMARU = { height = 1.100 },  -- 0.33 m, height, conf 0.82
  BRUXISH = { height = 1.143 },  -- 1.03 m, height, conf 0.87
  DRAMPA = { height = 0.472 },  -- 1.42 m, length, conf 0.90
  DHELMISE = { height = 1.050 },  -- 4.09 m, height, conf 0.60
  HAKAMO_O = { height = 1.029 },  -- 1.24 m, height, conf 0.93
  KOMMO_O = { height = 1.049 },  -- 1.68 m, height, conf 0.91
  TAPU_KOKO = { height = 1.119 },  -- 2.02 m, height, conf 0.63
  TAPU_BULU = { height = 1.133 },  -- 2.15 m, height, conf 0.81
  TAPU_FINI = { height = 1.134 },  -- 1.47 m, height, conf 0.88
  COSMOG = { height = 1.130 },  -- 0.23 m, height, conf 0.87
  COSMOEM = { height = 1.054 },  -- 0.10 m, height, conf 0.00
  SOLGALEO = { height = 1.071 },  -- 3.64 m, height, conf 0.71
  LUNALA = { height = 1.212 },  -- 4.85 m, height, conf 0.51
  NIHILEGO = { height = 1.042 },  -- 1.25 m, height, conf 0.89
  PHEROMOSA = { height = 1.011 },  -- 1.82 m, height, conf 0.74
  CELESTEELA = { height = 1.093 },  -- 10.05 m, height, conf 0.50
  KARTANA = { height = 1.294 },  -- 0.39 m, height, conf 0.67
  GUZZLORD = { height = 1.095 },  -- 6.02 m, height, conf 0.62
  NECROZMA = { height = 1.034 },  -- 2.48 m, height, conf 0.94
  NECROZMA_DAWN = { height = 1.200 },  -- 5.04 m, rescaled to the form's own height (2.4 -> 4.2 m)
  NECROZMA_DUSK = { height = 1.041 },  -- 3.96 m, rescaled to the form's own height (2.4 -> 3.8 m)
  MAGEARNA = { height = 1.047 },  -- 1.05 m, height, conf 0.78
  MARSHADOW = { height = 1.062 },  -- 0.74 m, height, conf 0.60
  POIPOLE = { height = 1.054 },  -- 0.63 m, height, conf 0.91
  NAGANADEL = { height = 1.047 },  -- 3.77 m, height, conf 0.78
  STAKATAKA = { height = 1.011 },  -- 5.56 m, height, conf 0.69
  BLACEPHALON = { height = 1.907 },  -- 3.43 m, height, conf 0.60
  ZERAORA = { height = 1.062 },  -- 1.59 m, height, conf 0.87
  MELMETAL = { height = 1.014 },  -- 2.53 m, height, conf 0.94
  GROOKEY = { height = 1.071 },  -- 0.32 m, height, conf 0.70
  THWACKEY = { height = 1.018 },  -- 0.71 m, height, conf 0.92
  SCORBUNNY = { height = 1.059 },  -- 0.32 m, height, conf 0.63
  CINDERACE = { height = 1.012 },  -- 1.42 m, height, conf 1.00
  SOBBLE = { height = 1.043 },  -- 0.31 m, height, conf 0.71
  ROOKIDEE = { height = 1.405 },  -- 0.28 m, height, conf 0.74
  CORVISQUIRE = { height = 1.283 },  -- 1.03 m, height, conf 0.95
  CORVIKNIGHT = { height = 1.029 },  -- 2.27 m, height, conf 0.81
  BLIPBUG = { height = 1.023 },  -- 0.41 m, height, conf 0.66
  ORBEETLE = { height = 1.065 },  -- 0.43 m, height, conf 0.52
  GOSSIFLEUR = { height = 1.071 },  -- 0.43 m, height, conf 0.94
  ELDEGOSS = { height = 1.017 },  -- 0.51 m, height, conf 0.89
  WOOLOO = { height = 1.050 },  -- 0.63 m, height, conf 0.89
  CHEWTLE = { height = 1.022 },  -- 0.31 m, height, conf 0.58
  DREDNAW = { height = 1.122 },  -- 1.12 m, height, conf 0.94
  YAMPER = { height = 1.023 },  -- 0.31 m, height, conf 0.60
  BOLTUND = { height = 1.061 },  -- 1.06 m, height, conf 0.97
  ROLYCOLY = { height = 1.103 },  -- 0.33 m, height, conf 0.69
  CARKOL = { height = 1.033 },  -- 1.14 m, height, conf 0.90
  COALOSSAL = { height = 1.012 },  -- 2.83 m, height, conf 0.87
  APPLIN = { height = 1.026 },  -- 0.20 m, height, conf 0.89
  FLAPPLE = { height = 1.083 },  -- 0.33 m, height, conf 0.96
  APPLETUN = { height = 1.014 },  -- 0.41 m, height, conf 0.72
  SILICOBRA = { height = 0.397 },  -- 0.87 m, length, conf 0.90
  SANDACONDA = { height = 0.203 },  -- 0.77 m, length, conf 0.90
  CRAMORANT = { height = 1.013 },  -- 0.81 m, height, conf 0.86
  ARROKUDA = { height = 0.600 },  -- 0.30 m, length, conf 0.98
  BARRASKEWDA = { height = 0.423 },  -- 0.55 m, length, conf 0.53
  TOXEL = { height = 1.020 },  -- 0.41 m, height, conf 0.73
  SIZZLIPEDE = { height = 0.788 },  -- 0.55 m, length, conf 0.90
  CENTISKORCH = { height = 1.114 },  -- 3.34 m, height, conf 0.69
  GRAPPLOCT = { height = 1.032 },  -- 1.65 m, height, conf 0.77
  SINISTEA = { height = 1.233 },  -- 0.12 m, height, conf 0.60
  SINISTEA_ANTIQUE = { height = 1.233 },  -- 0.12 m, height, conf 0.60
  HATENNA = { height = 1.049 },  -- 0.42 m, height, conf 0.85
  HATTREM = { height = 1.102 },  -- 0.66 m, height, conf 0.88
  IMPIDIMP = { height = 1.064 },  -- 0.43 m, height, conf 0.87
  MORGREM = { height = 1.117 },  -- 0.89 m, height, conf 0.97
  GRIMMSNARL = { height = 1.039 },  -- 1.56 m, height, conf 0.89
  OBSTAGOON = { height = 1.013 },  -- 1.62 m, height, conf 0.87
  PERRSERKER = { height = 1.017 },  -- 0.81 m, height, conf 0.93
  CURSOLA = { height = 1.011 },  -- 1.01 m, height, conf 0.38
  SIRFETCHD = { height = 1.092 },  -- 0.87 m, height, conf 0.54
  MR_RIME = { height = 1.070 },  -- 1.60 m, height, conf 0.90
  RUNERIGUS = { height = 1.037 },  -- 1.66 m, height, conf 0.60
  MILCERY = { height = 1.655 },  -- 0.33 m, height, conf 0.91
  ALCREMIE = { height = 1.036 },  -- 0.31 m, height, conf 0.94
  ALCREMIE_CARAMEL_SWIRL = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_LEMON_CREAM = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_MATCHA_CREAM = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_MINT_CREAM = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_RAINBOW_SWIRL = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_RUBY_CREAM = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_RUBY_SWIRL = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  ALCREMIE_SALTED_CREAM = { height = 1.036 },  -- 0.31 m, height, conf 0.80
  FALINKS = { height = 0.274 },  -- 0.82 m, length, conf 0.90
  PINCURCHIN = { height = 1.345 },  -- 0.40 m, height, conf 0.95
  SNOM = { height = 1.040 },  -- 0.31 m, height, conf 0.91
  FROSMOTH = { height = 1.027 },  -- 1.33 m, height, conf 0.93
  STONJOURNER = { height = 1.052 },  -- 2.63 m, height, conf 0.99
  EISCUE = { height = 1.037 },  -- 1.45 m, height, conf 0.92
  CUFANT = { height = 1.038 },  -- 1.25 m, height, conf 0.97
  DRACOVISH = { height = 1.012 },  -- 2.33 m, height, conf 0.94
  ARCTOVISH = { height = 0.666 },  -- 1.33 m, length, conf 0.70
  DURALUDON = { height = 1.027 },  -- 1.85 m, height, conf 0.80
  DREEPY = { height = 0.898 },  -- 0.45 m, length, conf 0.60
  DRAKLOAK = { height = 1.062 },  -- 1.49 m, height, conf 0.60
  DRAGAPULT = { height = 1.013 },  -- 3.04 m, height, conf 0.57
  ZACIAN = { height = 1.079 },  -- 3.02 m, height, conf 0.67
  ZAMAZENTA = { height = 1.067 },  -- 3.09 m, height, conf 0.83
  ZAMAZENTA_CROWNED = { height = 1.011 },  -- 2.93 m, height, conf 1.00
  ETERNATUS = { height = 0.655 },  -- 13.11 m, length, conf 0.90
  KUBFU = { height = 1.078 },  -- 0.65 m, height, conf 0.87
  URSHIFU = { height = 1.024 },  -- 1.95 m, height, conf 0.94
  URSHIFU_RAPID_STRIKE = { height = 1.096 },  -- 2.08 m, height, conf 0.90
  ZARUDE = { height = 1.072 },  -- 1.93 m, height, conf 0.81
  REGIELEKI = { height = 1.096 },  -- 1.31 m, height, conf 0.85
  REGIDRAGO = { height = 1.042 },  -- 2.19 m, height, conf 0.90
  SPECTRIER = { height = 1.080 },  -- 2.16 m, height, conf 0.60
  CALYREX_ICE = { height = 1.000 },  -- 2.40 m, rescaled to the form's own height (1.1 -> 2.4 m)
  CALYREX_SHADOW = { height = 1.050 },  -- 2.52 m, rescaled to the form's own height (1.1 -> 2.4 m)
  WYRDEER = { height = 1.022 },  -- 1.84 m, height, conf 0.98
  URSALUNA = { height = 1.123 },  -- 2.69 m, height, conf 0.84
  SNEASLER = { height = 1.169 },  -- 1.52 m, height, conf 0.98
  OVERQWIL = { height = 1.043 },  -- 2.61 m, height, conf 0.74
  ENAMORUS = { height = 1.136 },  -- 1.82 m, height, conf 0.92
  SPRIGATITO = { height = 1.103 },  -- 0.44 m, height, conf 0.94
  FUECOCO = { height = 1.083 },  -- 0.43 m, height, conf 0.73
  CROCALOR = { height = 1.157 },  -- 1.16 m, height, conf 0.95
  SKELEDIRGE = { height = 1.018 },  -- 1.63 m, height, conf 0.60
  QUAXWELL = { height = 1.068 },  -- 1.28 m, height, conf 0.97
  QUAQUAVAL = { height = 1.013 },  -- 1.82 m, height, conf 0.95
  LECHONK = { height = 1.030 },  -- 0.52 m, height, conf 0.95
  SPIDOPS = { height = 1.013 },  -- 1.01 m, height, conf 0.93
  NYMBLE = { height = 1.175 },  -- 0.23 m, height, conf 0.83
  LOKIX = { height = 1.062 },  -- 1.06 m, height, conf 0.99
  PAWMI = { height = 1.462 },  -- 0.44 m, height, conf 0.92
  PAWMO = { height = 1.020 },  -- 0.41 m, height, conf 0.79
  PAWMOT = { height = 1.152 },  -- 1.04 m, height, conf 0.87
  TANDEMAUS = { height = 1.025 },  -- 0.31 m, height, conf 0.94
  MAUSHOLD = { height = 1.025 },  -- 0.31 m, height, conf 0.97
  FIDOUGH = { height = 1.025 },  -- 0.31 m, height, conf 0.72
  DACHSBUN = { height = 1.233 },  -- 0.62 m, height, conf 0.96
  SMOLIV = { height = 1.194 },  -- 0.36 m, height, conf 0.69
  DOLLIV = { height = 1.018 },  -- 0.61 m, height, conf 0.80
  ARBOLIVA = { height = 1.134 },  -- 1.59 m, height, conf 0.94
  NACLI = { height = 1.032 },  -- 0.41 m, height, conf 0.74
  NACLSTACK = { height = 1.077 },  -- 0.65 m, height, conf 0.70
  TADBULB = { height = 1.189 },  -- 0.36 m, height, conf 0.98
  BELLIBOLT = { height = 1.067 },  -- 1.28 m, height, conf 0.99
  KILOWATTREL = { height = 1.053 },  -- 1.47 m, height, conf 0.81
  MASCHIFF = { height = 1.128 },  -- 0.56 m, height, conf 0.91
  MABOSSTIFF = { height = 1.115 },  -- 1.23 m, height, conf 0.95
  BRAMBLIN = { height = 1.059 },  -- 0.64 m, height, conf 0.52
  BRAMBLEGHAST = { height = 1.128 },  -- 1.35 m, height, conf 0.60
  TOEDSCOOL = { height = 1.100 },  -- 0.99 m, height, conf 0.80
  TOEDSCRUEL = { height = 1.014 },  -- 1.93 m, height, conf 0.79
  KLAWF = { height = 1.054 },  -- 1.37 m, height, conf 0.83
  CAPSAKID = { height = 1.073 },  -- 0.32 m, height, conf 0.77
  SCOVILLAIN = { height = 1.062 },  -- 0.95 m, height, conf 0.96
  RABSCA = { height = 1.022 },  -- 0.31 m, height, conf 0.71
  FLITTLE = { height = 1.049 },  -- 0.21 m, height, conf 0.77
  ESPATHRA = { height = 1.028 },  -- 1.95 m, height, conf 0.92
  TINKATON = { height = 1.286 },  -- 0.90 m, height, conf 0.77
  WIGLETT = { height = 1.140 },  -- 1.37 m, height, conf 0.56
  BOMBIRDIER = { height = 1.041 },  -- 1.56 m, height, conf 0.88
  FINIZEN = { height = 2.275 },  -- 2.96 m, height, conf 0.90
  PALAFIN = { height = 2.275 },  -- 2.96 m, height, conf 0.90
  VAROOM = { height = 1.341 },  -- 1.34 m, height, conf 0.91
  REVAVROOM = { height = 1.446 },  -- 2.60 m, height, conf 0.77
  CYCLIZAR = { height = 1.030 },  -- 1.65 m, height, conf 0.93
  ORTHWORM = { height = 1.143 },  -- 2.86 m, height, conf 0.88
  GLIMMET = { height = 1.742 },  -- 1.22 m, height, conf 0.91
  GREAVARD = { height = 1.014 },  -- 0.61 m, height, conf 0.60
  FLAMIGO = { height = 1.029 },  -- 1.65 m, height, conf 0.97
  CETODDLE = { height = 1.026 },  -- 1.23 m, height, conf 0.83
  CETITAN = { height = 1.278 },  -- 5.75 m, height, conf 0.66
  VELUZA = { height = 0.848 },  -- 2.12 m, length, conf 0.90
  DONDOZO = { height = 0.369 },  -- 4.43 m, length, conf 0.90
  TATSUGIRI = { height = 1.033 },  -- 0.31 m, height, conf 0.69
  ANNIHILAPE = { height = 1.015 },  -- 1.22 m, height, conf 0.60
  CLODSIRE = { height = 1.447 },  -- 2.60 m, height, conf 0.79
  FARIGIRAF = { height = 1.059 },  -- 3.39 m, height, conf 0.85
  DUDUNSPARCE = { height = 0.507 },  -- 1.82 m, length, conf 0.90
  KINGAMBIT = { height = 1.022 },  -- 2.04 m, height, conf 0.98
  GREAT_TUSK = { height = 1.017 },  -- 2.24 m, height, conf 0.85
  SCREAM_TAIL = { height = 1.769 },  -- 2.12 m, height, conf 0.62
  FLUTTER_MANE = { height = 1.094 },  -- 1.53 m, height, conf 0.51
  SLITHER_WING = { height = 1.014 },  -- 3.24 m, height, conf 0.63
  SANDY_SHOCKS = { height = 1.036 },  -- 2.38 m, height, conf 0.78
  IRON_TREADS = { height = 1.226 },  -- 1.10 m, height, conf 0.75
  IRON_BUNDLE = { height = 1.038 },  -- 0.62 m, height, conf 0.92
  IRON_HANDS = { height = 1.057 },  -- 1.90 m, height, conf 1.00
  IRON_JUGULIS = { height = 1.048 },  -- 1.36 m, height, conf 0.95
  FRIGIBAX = { height = 1.057 },  -- 0.53 m, height, conf 0.78
  BAXCALIBUR = { height = 1.065 },  -- 2.23 m, height, conf 0.97
  GHOLDENGO = { height = 1.125 },  -- 1.35 m, height, conf 0.60
  WO_CHIEN = { height = 1.081 },  -- 1.62 m, height, conf 0.90
  CHIEN_PAO = { height = 1.450 },  -- 2.75 m, height, conf 0.87
  CHI_YU = { height = 1.250 },  -- 0.50 m, height, conf 0.93
  ROARING_MOON = { height = 1.033 },  -- 2.07 m, height, conf 0.90
  IRON_VALIANT = { height = 1.024 },  -- 1.43 m, height, conf 0.93
  KORAIDON = { height = 1.391 },  -- 3.48 m, height, conf 0.91
  MIRAIDON = { height = 1.177 },  -- 4.12 m, height, conf 0.79
  WALKING_WAKE = { height = 1.064 },  -- 3.72 m, height, conf 0.72
  DIPPLIN = { height = 1.036 },  -- 0.41 m, height, conf 0.70
  POLTCHAGEIST = { height = 1.118 },  -- 0.11 m, height, conf 0.46
  POLTCHAGEIST_ARTISAN = { height = 1.118 },  -- 0.11 m, height, conf 0.46
  SINISTCHA = { height = 1.079 },  -- 0.22 m, height, conf 0.56
  SINISTCHA_MASTERPIECE = { height = 1.079 },  -- 0.22 m, height, conf 0.56
  OGERPON = { height = 1.041 },  -- 1.25 m, height, conf 0.98
  OGERPON_CORNERSTONE_MASK = { height = 1.041 },  -- 1.25 m, height, conf 0.98
  OGERPON_HEARTHFLAME_MASK = { height = 1.027 },  -- 1.23 m, height, conf 0.99
  OGERPON_WELLSPRING_MASK = { height = 1.041 },  -- 1.25 m, height, conf 0.98
  GOUGING_FIRE = { height = 1.024 },  -- 3.58 m, height, conf 0.85
  RAGING_BOLT = { height = 1.011 },  -- 5.26 m, height, conf 0.73
  IRON_CROWN = { height = 1.012 },  -- 1.62 m, height, conf 0.81
  TERAPAGOS = { height = 1.273 },  -- 0.26 m, height, conf 0.47
  PECHARUNT = { height = 1.152 },  -- 0.35 m, height, conf 0.60
  -- the forms a Pokemon changes into (measured 2026-12-08, the same way; a form left out stands
  -- as tall as the Pokedex says, like its base)
  CHERRIM_SUNSHINE = { height = 1.132 },  -- 0.57 m, height, conf 0.70
  ARCEUS_BUG = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_DARK = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_DRAGON = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_ELECTRIC = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_FAIRY = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_FIGHTING = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_FIRE = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_FLYING = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_GHOST = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_GRASS = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_GROUND = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_ICE = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_POISON = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_PSYCHIC = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_ROCK = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_STEEL = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  ARCEUS_WATER = { height = 1.081 },  -- 3.46 m, height, conf 0.46
  DARMANITAN_GALAR_ZEN = { height = 1.075 },  -- 1.83 m, height, conf 0.61
  DARMANITAN_ZEN = { height = 1.175 },  -- 1.53 m, height, conf 0.57
  DEERLING_AUTUMN = { height = 1.020 },  -- 0.61 m, height, conf 0.89
  DEERLING_SUMMER = { height = 1.020 },  -- 0.61 m, height, conf 0.89
  DEERLING_WINTER = { height = 1.020 },  -- 0.61 m, height, conf 0.89
  SAWSBUCK_AUTUMN = { height = 1.024 },  -- 1.95 m, height, conf 0.55
  SAWSBUCK_SUMMER = { height = 1.037 },  -- 1.97 m, height, conf 0.57
  SAWSBUCK_WINTER = { height = 1.027 },  -- 1.95 m, height, conf 0.60
  KELDEO_RESOLUTE = { height = 1.185 },  -- 1.66 m, height, conf 0.57
  MELOETTA_PIROUETTE = { height = 1.156 },  -- 0.69 m, height, conf 0.73
  GRENINJA_ASH = { height = 1.311 },  -- 1.97 m, height, conf 0.48
  WISHIWASHI_SCHOOL = { height = 0.654 },  -- 5.36 m, length, conf 0.00
  CRAMORANT_GORGING = { height = 1.280 },  -- 1.02 m, height, conf 0.72
  CRAMORANT_GULPING = { height = 1.054 },  -- 0.84 m, height, conf 0.73
  EISCUE_NOICE = { height = 1.074 },  -- 1.50 m, height, conf 0.77
  TERAPAGOS_TERASTAL = { height = 1.302 },  -- 0.39 m, height, conf 0.93
}
