# Changelog

All notable changes for players. The newest version is on top.

## 1.2.0 – 2026-12-20

### Added

- Emotes: the smiley in the cat's top-right corner (shown while the mouse is over the cat) opens a
  ring of 20 emotes around it: thumbs up and down, heart, tears of joy, crying, angry, facepalm and
  more. Only the cat plays them: your character does nothing and nothing appears in the chat.
- Party members see your emotes too. They need FURAS 1.2.0 for the new ones; with 1.1.0 they see
  your cat idle.
- `/sleep`: the cat sleeps until you move or something else happens. In dungeons without a map
  walking does not wake it.
- An Emotes group in the settings, where each emote can be switched off. Dance and Wave moved there.

### Changed

- Plainsrunning: the grass now speeds up and slows down smoothly between stages instead of
  disappearing and starting again.

### Fixed

- The cat no longer gets stuck at the mailbox when a teleport or a warlock's summon takes you away
  from it. The same goes for the bank, the auction house, vendors, NPCs, quests and profession
  windows.

## 1.1.0 – 2026-12-16

First public release.

### Added

- A cat on your screen that shows what your character is doing, with nearly 150 states:
  combat (a picture for each class), class abilities, loss of control and debuffs, racials,
  professions (including OctoWoW's Survival and Gardening), PvP, one-time events, travel, resting
  and game windows.
- Idle animations: blinking, seven idle variants and six rare idle scenes. On flight paths the cat
  now and then plays a game on its phone.
- Holidays: on Feast of Winter Veil, Lunar Festival, Love is in the Air, Noblegarden, Midsummer
  Fire Festival and Hallow's End the cat wears something festive while idle or resting.
- Petting: click the cat's head.
- Settings menu (the gear in the cat's corner, or `/furas config`): size, opacity, hide in combat,
  low health threshold, minimum state time, blinking, seasonal look, and every state and idle
  animation can be switched off on its own, with a Test button to see it first. Settings are
  saved for the whole account.
- Party cats: party members who also have FURAS see each other's cats, in a row next to their
  own (in a raid: the members of your group in it).
  - Each cat shows what its owner's character is doing, with their name above it in their class
    colour. The longer idle scenes play at the same time on everyone's screen.
  - Click the head of a party member's cat to pet it: their own cat is petted too, with a hand in
    your class colour.
  - Drag a cat anywhere. The lock in its corner (shown while the mouse is over it) locks or
    unlocks that one alone. FURAS remembers each cat's place by name. With Move with my cat (on by
    default), dragged cats move with your cat.
  - Party cats window (in the settings menu): hide party members' cats, hide yours from them,
    their size (25–200% of your cat) and opacity, Move with my cat, a Test with example cats,
    Reset positions, and each party member's cat on or off. A Party column in every group of
    states chooses which states their cats show.
  - FURAS tells your party, and only your party, the name of the state your cat shows, in a hidden
    addon message that never appears in the chat. Changes go out only while someone else in your
    party has FURAS. Hide me from party members hides your cat from them, and party cats are off
    in battlegrounds and arenas.
  - Lock the frame (`/furas lock`), Hide in combat and `/furas reset` work on party cats too.
- Commands: `/furas`, `/furas config`, `/furas lock`, `/furas reset`, `/furas buffs`.
