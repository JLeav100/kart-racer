# Leavitt Lanes

An original 4-player split-screen kart racing game, made with the kids.
Runs in Chrome. Plug the laptop into the TV, connect up to 4 Xbox controllers, and race.

**Play:** https://jleav100.github.io/kart-racer/ (once GitHub Pages is turned on for this repo)

## How to play

1. Open the game in Chrome and press **F** (or double-click) for full screen.
2. Connect Xbox controllers (Bluetooth or USB). Chrome only notices a controller after you press a button on it.
3. Each player presses **A** to join. Then:
   - Stick left/right: pick your racer
   - Stick up/down: pick your ride (go-kart, motorcycle, alien ship)
   - **Y**: turn the driving helper on or off (great for little kids)
   - **X**: change how many computer racers join
   - **A**: ready! The race starts when everyone is ready.
4. Racing:
   - **A** or right trigger: gas
   - **B** or left trigger: brake / reverse
   - Either bumper: hop. Hold it while steering to **drift**. Keep drifting until the sparks change color
     (teal, then gold, then pink) and let go for a speed boost.
   - **X**: use your item (see Items below)
   - The **mini map** in the bottom-left corner shows the whole track. You are the big arrow with the white ring.
   - Glowing arrow pads on the road give a boost
   - **Menu**: pause
   - Fall off the Big Leap or get stuck? Batsy the bat carries you back to the road.

## Items

Drive through a glowing crystal to get an item, then press **X** to use it. The further back you are,
the better the items you get, so everyone stays in the race.

| | Item | What it does |
| --- | --- | --- |
| 🚀 | Rocket Boost | A quick burst of speed |
| 🛡️ | Bubble Shield | A few seconds of invincibility: oil, the lasso, swaps, the T-rex and hazards can't touch you |
| 🛢️ | Oil Slick | Dropped behind you. Whoever drives into it spins out |
| 🪢 | Lasso | Ropes the racer right in front of you and yanks them back behind you. Looks faded until they're close enough |
| 🔄 | Swap | Trade places with the racer right in front of you, wherever they are |
| 🦖 | T-Rex Stomp | A T-rex runs up to whoever is in first place and stomps them flat for a moment |

Computer racers use items too. The driving helper steers around oil slicks. The full design is in
[docs/items.md](docs/items.md).

## The track: Creakwood Manor

The haunted house track. One lap takes about a minute: out of the graveyard gate, over the bumpy Pumpkin Patch
(watch the hopping jack-o'-lanterns, or follow the glowing seeds down the middle), in through the Grinning Door,
past the scooting armchairs of the Musical Chairs Ballroom (the red carpet is the safe lane), through the dark
Peekaboo Gallery, up the Cuckoo Tower corkscrew, across the Rocking Attic, along the roof and off the Big Leap,
down the Banister Slide over the start line, through the Popping Graves (follow the green path), around the Wisp
Bog and home down Lantern Lane. The full design is in [docs/tracks/haunted-house.md](docs/tracks/haunted-house.md).

### Driving helper

When the helper is on, the game steers through corners, keeps you on the road, holds the gas, and turns you
around if you go the wrong way. Pushing the stick still moves you left and right on the road, so kids still feel
in control.

### Keyboard (for testing)

| | Player 1 | Player 2 |
| --- | --- | --- |
| Steer / gas / brake | A D / W / S | Arrows |
| Hop and drift | Space or Left Shift | Right Shift or / |
| Item | E | . |
| Join / ready | Space | Enter |
| Back | X | Backspace |
| Driving helper | Q | ' |
| Pause | Esc | Esc |

## Running it on your computer

It's a plain static website, no build step. From this folder:

```
python3 -m http.server 8000
```

Then open http://localhost:8000 in Chrome.

## How the code is organized

- `src/main.js`: lobby, race rules (laps, places, results), split screen and HUD
- `src/kart.js`: kart handling (speed, steering, drift and boost, walls)
- `src/ai.js`: computer racers and the driving helper
- `src/track.js`: turns a list of points into a track: hills, bridges, banked turns, jumps, indoor rooms, road, walls
- `src/trackfx.js`: things that move or happen on a track: hazards, jump ramps, the rescue bat, room lighting
- `src/tracks/`: one file per map. `creakwood-manor.js` is the haunted house.
- `src/roster.js`: racers and vehicles (simple placeholder shapes for now, to be replaced with Meshy models)
- `src/items.js`: items, item crystals and boost pads
- `src/minimap.js`: the mini map on each player's screen
- `src/input.js`: Xbox controllers and keyboard
- `src/audio.js`: simple sound effects
- `lib/`: Three.js (MIT license)

## Coming next (the kids' plan)

- Maps: haunted house (Creakwood Manor), cowboy / western, zombie, dinosaur
- Racers: robot, alien, ghost, cowboy, cowgirl, Frankie, Bride, angel, chicken, banana (placeholder shapes in now)
- Rides: go-karts, motorcycles, alien ships (placeholder shapes in now)
- Items: all six are in (boost, invincibility, oil slick, lasso, swap, T-rex stomp), as simple shapes for now
- Real art: cartoonish, clean 3D models made with Meshy

## Sound and music

Sound effects and music are free CC0 recordings from OpenGameArt (listed in [CREDITS.md](CREDITS.md)), mixed with sounds the game makes live: engines that rev with your speed (a buzzy go-kart, a motorcycle that
shifts gears, a warbling alien ship), tire squeal when drifting, a sound for every item, a three-note countdown, lap and
final-lap jingles, and original songs for the menu, Creakwood Manor and the podium. The music speeds up on the final lap.

- **Sound settings:** press the View button (two little squares) or **M**, in the lobby or while paused.
- **Split screen:** with 3 or 4 players, each player's sounds lean toward their side of the TV.
- **Sound needs one click or key press** on the page first (browsers require it; a controller button doesn't count).
- **Racer voices:** open [record.html](record.html) ("Record racer voices" in the lobby) and record lines for each racer.
  They play in the next race on that computer.
- Swapping in recorded sound files: see [audio/README.md](audio/README.md). Licenses: [CREDITS.md](CREDITS.md).
