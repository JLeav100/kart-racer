# Leavitt Lanes (Godot version)

The Godot 4 rebuild of Leavitt Lanes, made for couch play on a Mac hooked up to the TV with up to four
Xbox controllers. The web version (`index.html`, `src/`) is the gameplay reference and keeps working
on GitHub Pages until this version is approved.

## Playing on the Mac

1. Download `Leavitt Lanes.zip` and double-click it. You get **Leavitt Lanes.app**. Drag it into your
   Applications folder.
2. The first time only: the Mac doesn't know us yet, so it blocks the game.
   - Double-click **Leavitt Lanes**. When the Mac says it can't check the app, click **Done** (or **OK**).
   - Open **System Settings → Privacy & Security**, scroll down, and click **Open Anyway** next to
     "Leavitt Lanes was blocked". Type your Mac password if it asks, then click **Open Anyway** again.
   - After that it opens with a normal double-click.
3. Turn on the Xbox controllers (they connect over Bluetooth in **System Settings → Bluetooth**).
4. Each player presses **A** to join. The game opens full screen; press **F** to switch to a window.

Controls: stick or d-pad steers, **A** or right trigger is gas, **B** or left trigger is brake, either
bumper hops and drifts, **X** uses an item (push the stick up to throw it forward or down to drop it behind;
hold **X** with an oil slick, tumbleweed or dino egg to trail it behind you as a guard), **Y** turns the
driving helper on or off in the lobby, **Menu** pauses (in the lobby it opens Settings).

In the lobby each player has a turntable showing their ride. They move up and down through Racer, Ride, Engine,
Wheels and Paint and change them with left and right: every engine and set of wheels looks different on the ride,
and the six big stat bars flash green or red on whatever the last change made better or worse. More paint jobs
unlock by playing cups.

**Settings** (Menu in the lobby): music and effects volume, laps (1 to 5), items on or off, and how many races
make a cup (1, 3 or 4). They're saved, along with best lap and race times, trophies and unlocked paint.

**Cups:** races score points (10, 8, 6, 5, 4, 3, 2, 1). The first grid is shuffled; after that the leader starts at
the back. The last race ends on the podium, and players in the top three get a trophy.

**Pause** (Menu): only the player who paused controls the menu, and restarting or quitting asks first. If a
controller drops out mid-race the game pauses until it reconnects (or press A to let the computer drive for them). **X** changes how many computer racers join and a
bumper changes their level: **Pup** (easy, no drifting), **Wolf** (drifts and races hard) or **T-Rex**
(drifts every corner, takes the shortcut, sneaky with items). In the pause menu, **Y** switches the graphics between Best and Faster (use Faster if
four players feels slow). Keyboards work too for testing (WASD + Space + E, or the arrow keys + Enter).

## Racing tips

- **Drift through corners.** At full speed normal steering is gentle, so tight corners need a drift (hold a
  bumper and steer). Hold it for blue, then orange, then purple sparks; let go for a boost.
- **Rocket start:** press the gas while the **1** is showing. Hold it from the start and the engine sputters.
- **Slipstream:** tuck in right behind someone for a second for a burst of speed.
- **Candy** on the risky lines raises your top speed a little (up to 10). A hit drops 3.
- **Mausoleum Run:** a shortcut on the inside of Wisp Bog, through a crypt with a coffin-lid door. It is
  sealed on lap 1. Green lantern means go, red means the door is about to slam.
- **Final lap:** the manor's hazards move faster.
- **Driving helper:** steers, brakes and gets a perfect start for little ones. Hold a bumper and it drifts
  through the corners too.

Power-ups: Rocket Boost, Bubble Shield, Oil Slick, Lasso, Swap, T-Rex Stomp, Boomerang Bat (flies ahead,
bonks up to two racers, comes back), Tumbleweed (rolls down the track), Dino Eggs (three eggs that hatch
into wandering baby dinos), Ghost Mode (four seconds of passing through everything), Zombie Hands (pop up in
front of the racer ahead, or behind you in first place) and Chicken Bomb (runs down the racer ahead).
Every hit is short and silly, about a second.

## How it's put together

- `scripts/track.gd`, `kart.gd`, `ai.gd`, `items.gd`, `trackfx.gd`: the race itself, ported line by line from
  the web version so the karts, drifting, computer racers, driving helper and items behave the same.
- `scripts/creakwood.gd`: the Creakwood Manor track (layout, hazards, rooms, set pieces).
- `scripts/extras.gd`: the Mausoleum Run shortcut, candy and lap-by-lap changes.
- `scripts/roster.gd`: racers, rides, engines, wheels and how the six stat bars turn into driving numbers.
- `scripts/track_builder.gd`: builds the road, walls and rooms, plus the sky, sun and shadows.
- `scripts/racer_model.gd`, `models.gd`: racers in their rides, using the full-detail Meshy models in `models/`
  (made from `art/models/` by `tools/make_godot_models.py`: racers lose their legs so they sit, the saucer gets
  a glass dome).
- `scripts/game.gd`: lobby, split screen (one camera per player), HUD, results, pause.
- `scripts/sfx.gd`: sounds, music and engine sounds (the same CC0 recordings as the web game).

## Building the Mac app (from Linux or a Mac)

You need Godot 4.5.1 and its export templates.

```
godot --headless --path godot --import
godot --headless --path godot --export-release "macOS" "build/Leavitt Lanes.zip"
```

The app is signed "ad-hoc" (no Apple developer account), which is why the Mac asks once before opening it.

## Testing in the cloud without a screen

```
# a whole race with every racer driven by the computer, physics only
godot --headless --path godot -- --auto=sim --players=4 --cpus=4 --botplayers
# options: --level=pup|wolf|trex, --full (keep going until everyone finishes), --assistbots --holddrift
# (players use the driving helper and its auto-drift), --botskill=pup|wolf|trex
# screenshots (needs a GPU or a software Vulkan driver)
godot --path godot -- --auto=race --players=4 --cpus=4 --seconds=30 --botplayers --warp --shots=/tmp/shots
godot --path godot -- --auto=lobby --players=2 --shots=/tmp/shots
# drop every new item in front of player 1 at 8.5 s; screenshots along the shortcut; rebuild item icons
godot --path godot -- --auto=race --players=1 --cpus=3 --seconds=9.5 --every=0.25 --demo=8.5 --botplayers --shots=/tmp/shots
godot --path godot -- --auto=race --players=1 --cpus=0 --seconds=5 --btour=5,30,60,100,150 --botplayers --shots=/tmp/shots
godot --path godot -- --auto=icons
```
