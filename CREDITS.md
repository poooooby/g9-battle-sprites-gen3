# Credits

## Original project

This is a gen3 rewrite of **g9-battle-sprites** by **tectorifter**
(<https://github.com/tectorifter/g9-battle-sprites>), licensed GPL-3.0-or-later.
The gen1/gen2 mod it came from is the original work this project builds on;
its licence text ships unchanged as [LICENSE](LICENSE). The artwork credits
below carry over from that project. On Red, Blue, Yellow, Gold, Silver and Crystal this mod takes its place: the way it
hooks those games' screens, its options, its exports, and the pack data behind GROUND ANCHOR,
FLOATERS and BATTLE SHADOWS (`dbk_metrics.lua`, `dbk_float.lua`) are tectorifter's.

This mod ships **full-colour animated battle sprites** for the national dex,
**party / UI icons**, and the effect art it composites over them. Nearly all of
that artwork is community **fan art**; the credits below belong to its authors.
The animated sheet format and the pack the battle sheets come from are **La Base
de Sky**'s DBK "solo sprites", and the underlying sprite and icon art is the
**EeveeExpo Resource Pack** (resource 1544), credited here in full.

## Pokemon sprites & icons

**Gen 1-9 Front/Back Sprites & Assets** via EeveeExpo Resource Pack:
<https://eeveeexpo.com/resources/1544/>

- **Gen 1-5 Base:** Luka S.J.
- **Gen 6:** Smogon X/Y Sprite Project Contributors
- **Gen 7:** Smogon Sun/Moon Sprite Project Contributors
- **Gen 8:** Smogon Sword/Shield Sprite Project Contributors
- **Gen 9:** Smogon Scarlet/Violet Sprite Project Contributors
- **Sprite Artists & Contributors:** Adrix, Antiant, arinoelle, Aronousqui, AshnixsLaw, AyanoCloud, Azrita, Batin, BR0DE0, Caruban, Creobnil, DanEx, Diegotoon20, dimbly, DPertierra, Ebaru, ekurepu, EricLostie, Esneider, Falcon7, Federico97_ez, flea_alex, Fleimer_, Franark122k, Hellfire_raptor, hexagonereal, HM100, HyperactiveFlummi, iametrine, Involuntary-Twitch, ItsYugen, jinta, justnyxnow, kayzering, KingOfThe-X-Roads, kiriaura, Legitimate Username, localghost, lucasomi, Lucidious89, Lucifer, Luis, Luka S.J., MallowOut, mangalos810, Marty, MCBMechachu, MCH4R1Z4RD, Miguel, MizterBubu, N-Kin, NoelleMBrooks, Nolo33, Noobiess, OldSoulja, OmegalingYT, Pepsiman, PKMarioG, Pokepachito, Poki Papillon, PomPomKing, PumpkinPastel, RadicalCharizard, Regis, RetroNC, Robert, Rod, seleccion, SelenaArmorclaw, SkidMarc25, Snivy101, Sopita_Yorita, SoulWardenInfinity, Tenshi of War, The King, TheAetherPlayer, TheCynicalPoet, Tinkatooni, Turi, Typhlito, uppababy.

### Generation X starters (WoobleDex #1026-1034)

- **Browt and Pombon battle sprites:** BluebirdDxD (<https://www.deviantart.com/bluebirddxd>)
- **Gecqua's battle sprite and the three party icons:** collected with them; artist not yet
  identified.
- **Evolutions (Brumpeak, Bushawk, Bonshin, Baronguard, Tailash, Shengong):** battle sprites,
  idle animations and party icons generated with Sprite Fusion (<https://www.spritefusion.com>),
  in the style of the starters' sprites above, then touched up and framed by this project.
  Designs from fan art:
  - Brumpeak, Bushawk (the Browt line) and Tailash, Shengong (the Gecqua line): sbg1990
    (<https://www.deviantart.com/sbg1990>)
  - Bonshin, Baronguard (the Pombon line): Nooklaus (<https://www.deviantart.com/nooklaus>)
- **Shinies:** made by this project's build (`tools/shiny_borrow.py`): each colour moved as the
  nearest colour of Torchic's (the Browt line), Charmander's (the Pombon line) or Quaxly's (the
  Gecqua line) sprite moves in that starter's own shiny, from the EeveeExpo pack's sheets above.

### Party Menu & UI Icon Sprites

- **Gen 1-6 Icons:** Alaguesia, harveydentmd
- **Gen 7 Icons:** Marin, MapleBranchWing, Contributors to DS-Styled Gen 7+ Repo
- **Gen 8 Icons:** Larry Turbo, Leparagon, magnusbanette
- **Gen 9 Icons:** ezerart, JordanosArt
- **Shiny Icons:** StarrWolf, Pokemon Shattered Light Team
- **PLA Icons:** LuigiTKO, Pikafan2000, Cesare_CBass, Vent, MultiDiegoDani, leParagon, JWNutz
- **Vanilla Gen 9 Icons:** Vent, Katten, leParagon, Cesare_CBass, AlexandreV2.0, Carmanekko, GRAFAIAIMX
- **PLZA Icons:** ezerart, camiloveso, Caruban
- **Special Thanks for Icon Resources:** Axel Loquendo, Carmanekko, Divaruta 666, Okyo, JLauz735, ClaraDragon, and the "Pokemon Icons Act 2.9 - Teracristalizando" Project.

### Ruby/Sapphire/Emerald Pokédex front pics

The cart-style 64×64 front pics on the Ruby/Sapphire/Emerald Pokédex (`assets/atlas/dex_fronts_0.png`)
come from **pokeemerald-expansion** by the **Rom Hacking Hideout** (rh-hideout) team and its
contributors (<https://github.com/rh-hideout/pokeemerald-expansion>), `graphics/pokemon/`. Only
the later generations' pics are packed (Generation 1-3 show the game's own), and their art comes
from the community projects that pokeemerald-expansion credits in its own `CREDITS.md`:

- **Sugimori Palettes and Sprites** (<https://www.pokecommunity.com/showthread.php?t=336945>)
- **DS Style Gen VI Sprites** (<https://www.pokecommunity.com/showthread.php?t=314422>)
- **Gen VII and Beyond Sprites** (<https://www.pokecommunity.com/showthread.php?t=368703>)

The same checkout's 64×64 back sprites are used by the build tools (`tools/back_framing.py`,
`tools/back_fit.py`) as references for framing the battle back pics; they are not shipped.

### Animated trainers and VS screens (FireRed to Emerald)

The animated trainer sprites (`assets/trainers/fronts_*.png`, with the pack's shadows baked in)
and the Bruno, Lance and generic bar VS art come from **Animated Trainer Intros** (a Deluxe
Battle Kit add-on for Pokémon Essentials v21.1, v1.0.1) by **Lucidious89**, built on the animated
sprite code of **EBDX** by **Luka S.J.**:

- <https://www.pokecommunity.com/threads/animated-trainer-intros-dbk-add-on-v21-1.535934/#post-10927205>
- <https://eeveeexpo.com/resources/1667/>

The sprites are taken from the Generation 3, 4 and 5 games (© Nintendo / Creatures / GAME FREAK),
the Generation 4 and 5 back sprites cut and resized by Lucidious89. The HGSS VS screen
(`src/vs.lua`) is a port of **Pokémon Essentials v21.1**'s `VSTrainer` transition (Maruno and the
Essentials team), and its logos (`hgss_vs1`, `hgss_vs2`), Kanto gym leader, Giovanni and champion
portraits and bars come from Essentials' `Graphics/Transitions`.

## Graphical effects & backgrounds

- **Transparent Dynamax Clouds:** bearbro123 (DeviantArt)
  <https://www.deviantart.com/bearbro123/art/Transparent-Dynamax-Clouds-(Free-to-Use)-894709373>
- **Crystal Texture Background:** designed by rawpixel.com / Freepik
  <https://www.magnific.com/free-vector/crystal-textured-background-illustration_3841868.htm>

Two further pieces of bundled art come from **La Base de Sky**'s
`Graphics/Pokemon/` folders: the egg picture (`assets/egg.png`) and the three
generic contact shadows (`assets/shadow/1|2|3.png`). The party-icon atlases are
built by this project's own tools from the community **"icones animados"** icon
pack. See `THIRD-PARTY-NOTICES.md` for the licence notes on all of the above.

## Legal disclaimer

Pokemon is a registered trademark of Nintendo, Creatures Inc., and GAME FREAK
inc. This is a **non-profit fan-made modification**. No copyright infringement is
intended. All original sprite work belongs to the respective artists listed
above. See `THIRD-PARTY-NOTICES.md` for the full Pokemon IP statement, and
`LICENSE` for this project's own code licence.
