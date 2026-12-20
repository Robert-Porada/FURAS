# FURAS

[![WoW 1.12 (OctoWoW)](https://img.shields.io/badge/WoW-1.12%20%28OctoWoW%29-blue)](https://octowow.st)
[![Addon version 1.2.0](https://img.shields.io/badge/addon%20version-1.2.0-brightgreen)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-support-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/robertporada)

**F**eline **U**nit **R**eflecting **A**dventurer's **S**tatus – a little cat that lives on your
screen and does whatever you do, with your party's cats right next to it.

<p>
  <img src="media/idle.gif" width="200" alt="The cat idling and blinking">
  <img src="media/petting.gif" width="200" alt="Petting the cat">
  <img src="media/movie_night.gif" width="200" alt="Idle scene: movie night with popcorn">
  <img src="media/bags_full.gif" width="200" alt="Bags full">
</p>

A cosmetic addon for [OctoWoW](https://octowow.st) (World of Warcraft 1.12). Your cat fights with
you, casts your spells, fishes, rides, drowns, gets polymorphed, sells things at the auction
house – and when nothing is going on, it blinks, yawns and now and then plays a little scene.

Group up with friends who have FURAS and their cats join yours: you see at a glance what everyone
is up to, watch the same idle scenes together, pet each other's cats and answer with a thumbs up.

## Party cats

<img src="media/party.gif" width="506" alt="Your cat petted by a party member with an orange druid hand, next to that party member's cat in Bear Form and another party member's cat fishing">

Play in a party with friends who also have FURAS, and their cats appear on your screen in a row
next to yours – and yours on theirs. Each cat shows what its owner's character is doing at that
very moment: fighting, casting a spell, fishing, drinking or sitting AFK. Their name is above
their cat in their class colour, so one glance at the row tells you what your whole party is up
to.

## Emotes

<img src="media/emotes.gif" width="636" alt="Two party members' cats play the Cool and Please emotes; your cat opens its ring of emotes and answers with a thumbs up">

Hover over your cat, click the smiley in its top-right corner and pick one of **20 emotes**: thumbs
up or down, a heart, tears of joy, a facepalm, puppy eyes, sunglasses and more. Only your cat plays
them – your character does nothing and nothing appears in the chat – and your party sees them on
your cat too.

## Your cat

- **Over 160 states**, each with its own picture, many of them animated:
  - **combat** – a picture for each class, low health, a boss in your target, mounted combat;
  - **class abilities** – up to five per class (forms, cooldowns, signature spells), plus healing,
    resurrecting, stealth, sprinting and fury;
  - **loss of control and debuffs** – stun, fear, polymorph, frozen, rooted, burning, bleeding,
    curse, poison, drowning and more;
  - **racials** – War Stomp, Stoneform, Shadowmeld, Plainsrunning and the rest;
  - **professions** – gathering, crafting at every profession window, fishing, cooking, and
    OctoWoW's Survival and Gardening;
  - **PvP** – duels, getting ready, flag carrier (including Thorn Gorge), Berserking, wins,
    losses and honorable kills;
  - **events, travel and windows** – level up, loot rolls, whispers, typing, eating, drinking,
    flight paths, mounts, resting, AFK, the bank, mail and the auction house.
- **Idle animations** – blinking, yawning, stretching, grooming, humming and more, plus six rare
  idle scenes (a movie night, bubble gum, a butterfly, soap bubbles...).
- **Holidays** – on six WoW holidays (Feast of Winter Veil, Lunar Festival, Love is in the Air,
  Noblegarden, Midsummer Fire Festival and Hallow's End) the cat wears something festive.
- **Petting** – click the cat's head.
- **Settings menu** – size, opacity, hide in combat, seasonal look, the party cats, and every
  state and idle animation can be switched off on its own (with a Test button to see it first).

## Example states

<img src="media/states.png" width="600" alt="Mage in combat, Icicles, Bear Form, Shadowform, Polymorphed, Stunned, Chain Lightning, Ghost, Fishing, Gardening, Auction house, Flag carrier">

## Requirements

- **OctoWoW** (World of Warcraft 1.12 client).
- **English game client.** Many states are recognised by the English names and descriptions of
  spells, buffs and debuffs, and by English chat and server messages.
- **No client mods needed.** FURAS works on a clean client, without SuperWoW, nampower or
  ClassicAPI.
- **For party cats:** your party members need FURAS too.

## Installation

### With the OctoWoW launcher

In the launcher open **Addons**, click **+ Add custom git addon**, paste the link to this page
(`https://github.com/Robert-Porada/FURAS`) and click **Install**. When a new version comes out,
the launcher shows an update for FURAS and installs it with one click.

### By hand

Download the ZIP of the newest version from **Releases** (on the right of this page) and unpack
it into `World of Warcraft\Interface\AddOns`. Its folder is already called `FURAS`, so there is
nothing to rename.

You can also use **Code → Download ZIP** on this page:

1. Unpack it into `World of Warcraft\Interface\AddOns`.
2. Rename the folder from `FURAS-master` to **`FURAS`**. The path must end with
   `Interface\AddOns\FURAS\FURAS.toc` – watch out for a folder inside a folder
   (`FURAS-master\FURAS-master\...`), which some unpackers make.

To update, delete the old `FURAS` folder and install the new one the same way.

Either way, start the game afterwards – restart it if it was running (the game finds new addons
only when it starts). Your settings are kept between versions – they are saved in the game's
`WTF` folder, not in the addon.

## Usage

- Hover over the cat and click the **gear** in its bottom-left corner to open the settings.
- Click the **smiley** in its top-right corner for the emotes. The arrows turn the pages; Escape,
  a second click or moving the mouse away closes them.
- The game's own `/dance`, `/wave`, `/hello` and `/sleep` work on the cat too. After `/sleep` it
  sleeps until you move.
- **Move** the cat by dragging it, **resize** it with the grip in its bottom-right corner
  (both while unlocked).
- **Click the head** to pet the cat – also when it is locked.
- Party members' cats work the same way: drag one to move it, click its head to pet it. The lock
  in its bottom-left corner (shown while the mouse is over it) locks or unlocks that one alone.
- The **Party cats** button in the settings opens their window; its **Test** shows example cats
  without a party.

| Command | What it does |
|---|---|
| `/furas` | show or hide the cat |
| `/furas config` | open the settings |
| `/furas lock` | lock or unlock, party cats too (a locked cat lets clicks through, except on its head and the gear) |
| `/furas reset` | put the cat back in its starting place above the chat window, at the default size, and the party cats back next to it |
| `/furas buffs` | list your buffs and debuffs and what the addon makes of them (for bug reports) |

Settings are saved for your whole account. In the menu every option has a `(?)` that explains
it and gives its default.

## Known limitations

- English game client only (see Requirements).
- In dungeons without a map, walking does not wake the cat after `/sleep`; a fight or anything else
  it reacts to does.
- Party members who still have FURAS 1.1.0 see your cat idle while it plays one of the new emotes.

## Bug reports

Open an issue on GitHub (the **Issues** tab of this page) and say:

- what you did and what the cat showed (or did not show);
- your class and race, and the spell, item or buff involved;
- for a mount, food, stun or fear the cat does not recognise: the output of `/furas buffs`
  while it is on you;
- for party cats: what you and your party member each saw, and which FURAS version each of you
  has.

## About

This project was made with the help of generative AI: the pictures were generated with Google
Gemini and then cleaned up with scripts and by hand, and the code was written with the help of
Claude (Anthropic).

FURAS is free and will stay free. If the cat made your game a bit more fun, you can buy me a
coffee on [Ko-fi](https://ko-fi.com/robertporada). Small tips in in-game gold are welcome too:
mail them to Chylinska on N'Zoth, with a note that it's for FURAS.

## License

[MIT](LICENSE)
