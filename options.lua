-- Mod Manager option schema (manifest.json "options_schema"), read by the manager even while
-- the mod is off; main.lua defines the same table with mod.options:define at load. Every option is
-- read through atlas.opt (src/atlas.lua). ANIMATED TRAINERS is FireRed to Emerald's alone, and the
-- 3DB ones are not for HeartGold / SoulSilver: main.lua (NOT_LISTED) leaves them out of the in-game
-- list there.
-- A saved value for a key that is not here is ignored.
return {
  {
    key = "enable_battle_sprites",
    label = "BATTLE SPRITES",
    type = "toggle",
    default = true,
    description = "Every game. ON (default): battle Pokemon use the animated true-colour art. OFF: battles keep the game's own pics (a Pokemon the game has no pic for keeps the art).",
  },
  {
    key = "animate_sprites",
    label = "ANIMATE",
    type = "toggle",
    default = true,
    description = "Every game. ON (default): the art plays its animation. OFF: its first frame only, as a still picture.",
  },
  {
    key = "battle_frontal",
    label = "3DB FRONTAL",
    type = "toggle",
    default = false,
    description = "Red to Emerald. OFF (default): your Pokemon shows its back in battle, as the game intends. ON: it shows its front, so both Pokemon face you. Turn on 3DB FLIP too to have it face the foe.",
  },
  {
    key = "battle_front_flip",
    label = "3DB FLIP",
    type = "toggle",
    default = false,
    description = "Red to Emerald. With 3DB FRONTAL on: your Pokemon's front art is mirrored so it faces the foe. Does nothing while your Pokemon shows its back.",
  },
  {
    key = "animated_trainers",
    label = "ANIMATED TRAINERS",
    type = "toggle",
    default = true,
    description = "FireRed/LeafGreen and Ruby/Sapphire/Emerald. ON (default): trainers you battle are drawn from the Animated Trainer Intros pack and play their animation as they slide in (those it has no art for keep the game's own), and on FireRed/LeafGreen Kanto's gym leaders, Giovanni, your rival, Bruno and Lance get an HGSS-style VS screen across the whole window before the battle. OFF: the game's own trainer pics and transitions.",
  },
}
