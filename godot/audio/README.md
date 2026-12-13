# Leavitt Lanes sound (Godot)

All sound effects are public-domain (CC0) recordings from [Freesound](https://freesound.org), edited for the game:
trimmed, layered, filtered and leveled. A few sounds are made from noise by a script (wind, tires on road/wood/dirt)
and the countdown beeps are synthesized. The music is CC0 from OpenGameArt. Every source is listed in `/CREDITS.md`.

## How the mix works (`scripts/sfx.gd`)

| Bus | What goes there |
| --- | --- |
| Master | hard limiter (-0.8 dB), so four players at once never crackle |
| Music | ducks a few dB under big moments: GO, laps, finish, T-Rex |
| UI | menu clicks and the countdown |
| Amb | background bed for where most players are: night wind and crickets outside, the creaky house indoors, the crypt drone on the Mausoleum Run, plus owls, crows, thunder, creaks and drips now and then |
| World | gentle "glue" compressor; every player bus feeds it |
| P1-P4 | one per split-screen player: room echo that follows where that player is (ballroom, gallery, attic, crypt, outside), then panned to their side of the TV |

Your own kart has layers that follow the driving: engine on throttle / off throttle, tires (road, wood planks, dirt),
drift skid, wind at speed and the boost roar. The three closest other racers are heard through your bus by distance,
with a little Doppler as they pass. Computer racers' crashes and items are heard by players near them.

Ride parts have their own sound (Jordan's picks, 2026-12-13):
- Engines add a layer over the vehicle: Rocket `eng-rocket.ogg` (louder with speed), Zippy `eng-zippy.ogg`,
  Drift Pipes `eng-drift.ogg` plus `drift-pop.ogg` backfires when you let off the gas. Putt-Putt adds nothing.
- Wheels: Monster rolls on `roll-monster.ogg`, Slick squeals (`squeal.ogg`) when a drift starts, Bouncy squeaks
  (`squeak-1..3.ogg`) on landings, bumps and while drifting.
- Item hits: Dino Eggs `egg-smash.ogg`, Chicken Bomb `chicken-boom.ogg`. The Rocket Boost item plays `rocket.ogg`
  instead of the drift-boost sound.

## Swapping a sound

Put a CC0 (or family-made) `.ogg` in `audio/sfx/` with the same name, and add it to `/CREDITS.md`. Loops (engines,
tires, wind, skid, beds) must loop cleanly. `SOUNDS` in `sfx.gd` maps game events to files; several files per
event are picked at random.

## Racer voices

Every racer has a short line for eight moments, in `audio/sfx/voice/<racer>-<moment>.ogg`: `start` (a beat after GO),
`boost` (rocket starts, rocket items, the biggest drift boosts), `item` (using an item, lasso or swap), `pass` and
`drop` (when the driver cheers for passing someone or slumps after being passed), `hit`, `win` (finishing top 3) and
`lose`. `sfx.voice()` plays them on that racer's player bus; other players within ~24 m hear them quieter. A racer waits
a couple of seconds between lines so nobody chatters, but a hit, GO, or the finish can cut in. To change a line, drop a
new `.ogg` with the same name (a kid's own recording works too) and list it in `/CREDITS.md`.
