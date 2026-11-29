# Creakwood Manor (haunted house track)

Design doc for track 2 of Leavitt Lanes. It replaces the flat "Haunted Hollow" loop. Visuals stay as simple
shapes (boxes, cylinders, cones, spheres, emissive colors, fog). The excitement comes from the layout, the height
changes, things that move, and the lighting changing from room to room.

## 1. Pitch

**Creakwood Manor**: the old house on the hill has a giant haunted cuckoo clock for a heart, and it wakes up when
racers drive in.

**One lap, as a story:** you leave the graveyard gate under a stone bridge, roll over the bumpy pumpkin patch past
hopping jack-o'-lanterns, and drive straight into the manor's grinning front door. You weave between scooting
armchairs in the Musical Chairs Ballroom, squeeze through the Peekaboo Gallery while the lights blink out, then
corkscrew up the inside of the Cuckoo Tower. At the top you cross the Rocking Attic, burst out onto the roof, race
along the ridge and launch off the gutter in the Big Leap. You land on the Banister Slide, a long banked road
down the hill that crosses the bridge over the start line. Back on the ground you slalom the Popping Graves, sweep
around the Wisp Bog (or risk the secret Mausoleum shortcut), and coast down Lantern Lane to the finish.

- Lap length **1708 m**. Estimated CPU lap time **66-70 s** (64.5 s simulated with no hazards). 3 laps take about
  3.5 minutes.
- Height runs from 0 m to 21.5 m. There are 3 stacked crossings and 1 jump gap.
- 11 sections, 6 kinds of moving hazard, 1 moving road piece, 1 optional shortcut.

Conventions used in this doc:
- `d` = distance along the main centerline in meters, from the start line. `lat` = sideways offset in meters, using
  the engine's sign: **+ = the driver's right**, - = the driver's left (see `pointAt` in `src/track.js`).
- Coordinates are three.js world meters: `x`, `z` on the ground and `y` up. The top-down map below draws **+z
  downward** so that its left and right match the driver's left and right.

## 2. Sections in driving order

Distances come from the verification script (section 3). The `t` values are simulated CPU times into the lap.

### S1 Moonrise Gate (d 0-115, 115 m, t 0-4 s): calm start
- Flat at y 0, width 16, almost straight (16 degrees of right drift).
- The stone **Banister Bridge** spans the straight at d 25-60 (its deck is 9.1-10.3 m above this road). From the
  grid you can see racers fly over it later in the race.
- Visuals: purple twilight, the start arch, and lantern posts (the existing instanced pumpkins and posts). A row of
  10 instanced gravestone "spectators" sits outside the left wall.
- Why it's fun: you see the bridge and the manor on the hill ahead, so the lap promises a journey.

### S2 Pumpkin Patch Rollers (d 115-305, 190 m, t 4-11.5 s): bouncy and playful
- Width 18. Rolling hills: y 0 → 1.5 (d 159) → 3.5 (d 199) → 1.0 (d 237) → 3.0 (d 274) → 3.0 (d 305). The
  steepest grade is about 10 %.
- An S-chain of turns: right R21 (d 195-208), left R20 (d 228-245), right R26 (d 267-275), then right R29
  (d 298-313) onto the porch.
- **Hopping Jack-o'-Lanterns** (6 hazards): orange spheres, radius 1.6, emissive face.
  - Positions (d, lat): (150, +5.5) (172, -5.5) (222, +5.5) (240, -5.5) (268, +5.5) (290, -5.5).
  - Hop height `h = 2.8 * |sin(pi * (t + 0.4 i) / 1.6)|`, so each pumpkin bounces every 1.6 s and pumpkin i is
    0.4 s behind the one before it.
  - A pumpkin collides only while `h < 0.9` (about 35 % of each bounce). On a hit: speed × 0.75, a sideways push of
    3 m/s away from the pumpkin, and a squash animation. No stun.
  - **Safe lane:** |lat| ≤ 2.4 is never touched (pumpkin edge at 3.9, kart radius ≤ 1.45). The middle lane is
    marked with a dotted line of glowing seeds.
- Visuals: small pumpkins instanced on the hillsides. Hay bales are boxes.
- Why it's fun: the crests give a little "floaty" feeling. Bold players can take the inside of each bend and time
  the bounces.

### S3 Grinning Door & Musical Chairs Ballroom (d 305-430, 125 m, t 11.5-16 s): first wow moment
- y 3 (the porch is a 3 m high box plinth reached by the last roller). The road narrows from 16 to **12 at the
  door (d 336)**, then opens to **24 in the ballroom (d 366-402)**, then tapers to 20 at d 423.
- Turns: a gentle right R36 (d 367-371) and a left R29 (d 392-401).
- **The Grinning Door** (d 330-340): the manor front is a big box with two emissive yellow eye windows. The doorway
  is a mouth 18 m wide and 9 m tall (interiors use a 2 m shoulder, so the walls sit at ±8), with box "teeth" along the top edge. The upper jaw rises and falls 1.5 m every
  2 s; it is visual only and always more than 7 m above the road.
- **Interior:** roof ribbon 10 m above the road, walls 10 m tall. Lighting switches to warm gold (ambience table in section 8).
- **Musical Chairs** (5 hazards): giant armchairs made of a seat box and a tall back box, collider radius 1.6.
  - Each chair drives a circle of radius 2.0 m around its center: (366, -8) (378, +8) (390, -8) (402, +8)
    (414, -8; this one uses radius 1.5 because the road is narrower there).
  - Period 5 s. Neighboring chairs spin in opposite directions.
  - Every 8 s the "organ" stops for 1 s and the chairs freeze. This is a sound and visual beat; it changes nothing
    about fairness.
  - On a hit: speed × 0.7 and a sideways push of 4 m/s.
  - **Safe lane:** |lat| ≤ 2.9, shown by a 6 m wide red carpet runner. The chairs never reach |lat| < 4.4.
- Visuals: 3 chandeliers (a cone with emissive candle spheres) swing slowly overhead, ±10 degrees with a 3 s
  period, purely visual. Tall emissive windows line the walls.
- Why it's fun: driving into a house, then a sudden big room full of furniture moving to music.

### S4 Peekaboo Gallery (d 430-529, 99 m, t 16-20 s): tight and spooky
- y 3. The **narrow** stretch: width 11 from d 448 to d 529 (tapering from 20 at d 423), with walls 7 m tall and a
  roof. Gentle kinks: right R26 (d 445-454), a slight left (d 467), then a straight run west into the tower.
- No colliding hazards. Being narrow and dark is the challenge.
- Visuals:
  - Portraits (emissive planes in frames) every 8 m on both walls. Each has two small white eye spheres that turn
    to face the nearest human player.
  - **Peekaboo ghosts** at d 455, 480 and 505 (alternating sides): a white sphere with a cone body slides 1.5 m
    out of the wall when a human is within 25 m, then pulls back in. They stay outside the curb and never collide.
  - **Blackout:** at d 490-505 the gallery's fog darkens to 20 % brightness for 0.6 s whenever a human enters it.
    Only the eyes and the item crystals stay lit. The road edges keep emissive strips so the road stays readable.
- Why it's fun: a quiet, creepy squeeze between two loud set pieces, and it gives the sense of being inside.

### S5 Cuckoo Tower Corkscrew (d 529-810, 281 m, t 20-30.5 s): the big climb
- A **left-turning helix**, 1.5 turns, centered at (-50, 212), radius 30. It climbs from y 3 to y 21 (12 m per
  turn, a steady 6.4 % grade). Width 14, banked **6 degrees** toward the inside.
- The layers are 10.1-13.6 m apart vertically (checked), so each deck is a ceiling over the one below.
- The central core is a column of radius 14 (a cylinder) with 6 giant gear discs (thin cylinders with box teeth)
  turning at different speeds, and a big pendulum (box rod plus sphere) swinging inside an open slot. All visual.
- The outer shell is 32 instanced box pillars at radius 44 with a cone roof above y 34. Gaps between the pillars
  show the night outside. There is no solid cylinder.
- **Cuckoo moment:** at d 760 a giant ghost cuckoo (a sphere head, a cone beak and emissive eyes) shoots out of a
  door in the core on a 6 m arm, says "cuck-BOO!", and pulls back. Triggered by the first human each lap. Visual only.
- No hazards: this is the breather. Boost pads sit on the inside line.
- Lighting: deep blue fog with amber emissive gear teeth.
- Why it's fun: you climb in circles and can see racers above and below you through the open decks.

### S6 Rocking Attic (d 810-895, 85 m, t 30.5-34 s): the floor moves
- y 21, width 14, roof 6 m above the road (an A-frame of instanced rafter boxes). Straight from d 810 to 865, then
  a left R25 (d 888-904) out onto the roof.
- **The rocking floor (moving road, d 818-862):** the floor, its curbs and its walls roll around the centerline
  axis with angle `theta = 8 degrees * sin(2 pi t / 6)`.
  - Physics: ground height = road y + lat × tan(theta), plus a sideways pull of `9.8 * sin(theta) * 0.6`
    (at most 0.8 m/s²) toward the low side. The walls still hold you.
  - The ends blend over 4 m to meet the fixed floor (hinge boxes).
- Visuals: dusty brown fog, bare bulbs swinging (emissive spheres), and trunks and rocking chairs (boxes) that
  tilt with the floor.
- Why it's fun: the room "moves" under you with zero risk. Kids feel the kart sway.

### S7 Rooftop Ridge & the Big Leap (d 895-985, 90 m, t 34-37 s): the money shot
- Out into bright moonlight at y 21. Width 12 along the ridge (d 922-962), a straight run heading -z. The ridge
  passes **18 m above** the ballroom and gallery roof (checked). Chimney boxes stand on both sides, outside the
  walls, and puff smoke spheres.
- **Launch ramp** at d 954-962: the road rises 0.5 m to the lip at y 21.5. Gap **d 962-978**: no road is built
  there. The landing starts at d 978 (y 17.8) and slopes down to y 16.3 at d 990.
  - On the lip every kart gets `speed = max(speed, 25)` and `vy = 4.5`. That gives about 0.8 s in the air and a
    jump of 20.5 m, so **everyone clears the 16 m gap with 4.5 m to spare**. A boosting kart flies about 32 m and
    lands near d 994, still on the downslope.
  - The ridge has walls right up to the lip, and the landing pad widens from 12 to 16.
- **Boo Moon:** a giant smiling ghost face (white emissive sphere, radius 12, black sphere eyes) rises above the
  trees straight ahead while a human is at d 935-962, then sinks. The moon sits low and dead ahead (about
  (40, 60, -600), fog off) so you leap "into the moon".
- Why it's fun: the highest point of the lap, the whole course spread out in front of you, and a guaranteed big jump.

### S8 Banister Slide (d 985-1198, 213 m, t 37-45 s): fast and flowing
- A long downhill S on a "wooden banister" road: brown road, cylinder rail tops on the walls, and box support
  pillars every 20 m. y 16.7 → 9.5 at the bridge → 4.0 at d 1198. Grade up to 12 % (d 1175). Width 16.
- Turns: a long left sweep (left 76 degrees in total, tightest R36 at d 1054-1061, **banked 10 degrees**), then a
  right sweep (31 degrees) that lines up with the bridge.
- **Banister Bridge** (d 1110-1150): a stone deck crossing over the start straight. The road-to-road gap is
  9.1-10.3 m; with a 1 m deck that leaves ≥ 8.1 m of headroom. Box arches go under it, outside the start
  straight's walls. Orange lanterns line the deck.
- No hazards. Pure speed: boost pads plus one item row at the landing.
- Visuals: moonlit fog (far 500 m) and spooky trees passing below.
- Why it's fun: speed, height, banked turns, and flying over the start line where everyone began.

### S9 Popping Graves (d 1198-1290, 92 m, t 45-49 s): slalom
- Ground again: y 4 → 0 (flat from d 1254). Width 16. A gentle left (49 degrees in total; R38 at d 1256).
- **Popping Gravestones** (10 hazards): boxes 2.4 wide × 0.8 deep × 2.2 tall, collider radius 1.3.
  - Each one rises out of the road (up 0.4 s, stays up 1.2 s, down 0.4 s, stays down 1.2 s: a 3.2 s cycle). The
    road patch under it glows green for 0.6 s before it rises. Grave i starts `(d - 1228) * 0.05` s after the first,
    so the rises ripple along the road.
  - A grave collides only while it is more than 0.5 m tall. On a hit: speed × 0.65 and a bounce of 4 m/s.
  - Positions (d, lat): (1228, -2.5) (1228, -6.5) (1237, -2.5) (1246, -2.5) (1246, -6.5) (1264, +2.5)
    (1264, +6.5) (1273, +2.5) (1282, +2.5) (1282, +6.5).
  - **Safe lane:** a snake of glowing ghost-green road paint with center `c(d)` = 0 at d 1210, +3 at d 1228-1246,
    0 at d 1255, -3 at d 1264-1282, 0 at d 1295 (linear between those points), half-width 2.5. Every grave center
    is at least 5.5 m from `c`. Lowered graves can be driven over, so skilled players can cut straight through on
    the timing.
- Visuals: green graveyard fog and an instanced iron fence (thin boxes) outside the walls.
- Why it's fun: "follow the glowing path" is easy for kids to read; for adults, timing the gaps is faster.

### S10 Wisp Bog (main d 1290-1500, 210 m, t 49-56.5 s) + Mausoleum Shortcut
- Flat y 0, width 16. A long left sweep of 145 degrees around a bog pond (no corner tighter than about R40, a good
  place to drift). Banked 6 degrees. Off-road mud on the inside shoulder (the standard off-road slowdown).
- **Wisp chain** (pickup, not a hazard): 5 blue-white glowing spheres at d 1380, 1386, 1392, 1398 and 1404, lat -4
  (the inside line). Each one you touch adds 0.35 s of boost (`boostTime = min(1.2, boostTime + 0.35)`).
- The **Mausoleum shortcut** splits off on the inside (left) at d 1290; see section 4.
- Visuals: will-o'-wisps (emissive spheres drifting slowly over the pond), bubbles (spheres that grow and pop), and
  a stone mausoleum (boxes with a cone roof) in the middle with a glowing door.
- Why it's fun: a fast drift sweep with a reward on the inside line, and a visible secret door.

### S11 Lantern Lane (d 1500-1708, 208 m, t 56.5-65 s): home stretch
- Flat y 0, width 16. The road heads north and then curves right onto the start straight (left 80 degrees in
  total, gentle). Ends at the start line.
- A ghost crowd grandstand on the right at d 1640-1690: 40 instanced ghost spheres bobbing 0.3 m at different
  phases.
- In the distance you see racers on the Banister Bridge and on the helix.
- **Midnight lap (final lap only):** the tower clock face turns red, the Grinning Door's eyes turn red, the wisps
  turn pink, and the cuckoo pops out on every pass. Colors change only; no hazard changes.
- Why it's fun: a calm moment to use items and fight for places, then the finish under the arch.

## 3. Layout

### Control points (closed centripetal CatmullRom; start line = P0)

Format `[x, z, y, width]` in meters. Build the curve from `new Vector3(x, y, z)`. The `d` value is where that point
falls on the sampled curve. Width is interpolated between control points with smoothstep (by curve parameter).
Clamp `y >= 0` (the spline dips 0.2 m below zero near P47-P0).

```
points: [
  [0, 0, 0, 16],          // P0  d0    start line, heading +x
  [60, 0, 0, 16],         // P1  d60
  [115, 2, 0, 16],        // P2  d115  Pumpkin Patch begins
  [155, 20, 1.5, 18],     // P3  d159
  [172, 55, 3.5, 18],     // P4  d199  crest
  [160, 90, 1, 18],       // P5  d237
  [172, 125, 3, 18],      // P6  d274
  [165, 155, 3, 16],      // P7  d305  porch
  [140, 172, 3, 12],      // P8  d336  Grinning Door
  [110, 178, 3, 24],      // P9  d366  ballroom
  [80, 172, 3, 24],       // P10 d397
  [55, 178, 3, 20],       // P11 d423
  [30, 183, 3, 11],       // P12 d448  Peekaboo Gallery
  [8, 178, 3, 11],        // P13 d471
  [-50, 182, 3, 14],      // P14 d529  helix entry (center -50,212, R30)
  [-71.2, 190.8, 4.5, 14],  // P15 d553
  [-80, 212, 6, 14],        // P16 d576
  [-71.2, 233.2, 7.5, 14],  // P17 d600
  [-50, 242, 9, 14],        // P18 d623
  [-28.8, 233.2, 10.5, 14], // P19 d646
  [-20, 212, 12, 14],       // P20 d670
  [-28.8, 190.8, 13.5, 14], // P21 d693
  [-50, 182, 15, 14],       // P22 d717  (12 m above P14)
  [-71.2, 190.8, 16.5, 14], // P23 d740
  [-80, 212, 18, 14],       // P24 d764
  [-71.2, 233.2, 19.5, 14], // P25 d787
  [-50, 242, 21, 14],     // P26 d811  helix exit, Rocking Attic
  [-20, 243, 21, 14],     // P27 d840
  [5, 240, 21, 14],       // P28 d866
  [30, 225, 21, 14],      // P29 d895  out onto the roof
  [38, 200, 21, 12],      // P30 d922  ridge
  [38, 175, 21, 12],      // P31 d946
  [38, 160, 21.5, 12],    // P32 d962  LIP. Gap d962-978
  [40, 140, 17, 16],      // P33 d983  landing, Banister Slide
  [55, 105, 15.5, 16],    // P34 d1021
  [65, 70, 13.5, 16],     // P35 d1057
  [55, 35, 11, 16],       // P36 d1094
  [45, 5, 9.5, 16],       // P37 d1126 Banister Bridge over start straight
  [42, -25, 8.5, 16],     // P38 d1156
  [30, -65, 4, 16],       // P39 d1198 Popping Graves
  [-5, -108, 0, 16],      // P40 d1254
  [-45, -122, 0, 16],     // P41 d1297 Wisp Bog (shortcut splits at d1290)
  [-85, -152, 0, 16],     // P42 d1347
  [-135, -155, 0, 16],    // P43 d1398
  [-172, -118, 0, 16],    // P44 d1451
  [-176, -65, 0, 16],     // P45 d1505 (shortcut rejoins at d1500), Lantern Lane
  [-140, -18, 0, 16],     // P46 d1565
  [-90, -2, 0, 16],       // P47 d1618
  [-40, 0, 0, 16],        // P48 d1668
]
```

### Top-down sketch (generated from the sampled curve; 5 m per column, 10 m per row, **+z is down**)

Letters: S gate, P pumpkin patch, B door and ballroom, C gallery, T tower helix, A attic, R ridge, J leap gap,
V banister slide, G graves, W bog, L lantern lane, `*` shortcut, M mausoleum, O tower core, `>` start line (heading
right), `=` bridge over the start straight. Where roads stack, the higher one is drawn: R over C, V over S, and the
helix layers over each other.

```
z(m)
 -155          WWWWWWWWWWWWWW
 -145        WWW            WWWW
 -135      WWW                 WWW
 -125     WW       ****************WW
 -115    WW     ****    M         ***GGGGGG
 -105    W   ***                          GGGG
  -95   WW****                               GGG
  -85   W**                                    GG
  -75   W*                                      GG
  -65    L                                       GG
  -55    LL                                        V
  -45     LL                                       VV
  -35       LL                                      V
  -25        LLL                                    VV
  -15           LLLL                                 V
   -5              LLLLLLLLLLLLLLLLLL       SSSSSSSSSVSSS SSSSSSS
    5                               LLLLLLLL>        =  SSS     SSSPPPPPP
   15                                                VV                 PPPP
   25                                                 VV                   PPP
   35                                                  V                     PP
   45                                                  VV                     P
   55                                                   VV                    P
   65                                                    V                    P
   75                                                    V                   PP
   85                                                   VV                  P
   95                                                  VV                   P
  105                                                  V                    PP
  115                                                 VV                     PP
  125                                                VV                       P
  135                                               VV                        P
  145                                               J                         P
  155                                               J                       BB
  165                                               R                    BBBB
  175                               CCCCCCCCCCCC    R CBBBBBBBBBBBBBBBBBBB
  185                         TTTTTTTTT         CCCCRC
  195                        TT       TT            R
  205                       TT         TT          RR
  215                       T     O     T          R
  225                       TT         TT        ARR
  235                        TTTT   TTTT     AAAAA
  245                           TTAAAAAAAAAAAA
      x: -190 ... 185
```

### Geometry check (node + three.js CatmullRomCurve3, 1 m samples)
| Check | Result |
| --- | --- |
| Lap length | **1708.4 m** (1708 samples) |
| Minimum turn radius (engine's ±4 m curvature) | **19.6 m** at d 236 (Pumpkin Patch). Every other corner is ≥ 22 m; the helix is R 22-30. |
| Max grade on driven road | 11.9 % (d 1180); the gap at d 962-978 is skipped (it is air) |
| Same-height clearance (pairs ≥ 60 m apart along the track, dy < 7 m): horizontal distance minus ((w1+w2)/2 + 10) | **minimum +14.6 m** (start straight d 38 against the Banister descent d 1172: 40.6 m apart, dy 6.9) |
| Stacked crossings (horizontal < (w1+w2)/2 + 10) | Banister over start: dy **9.1-10.3 m**. Ridge over ballroom and gallery: dy **17.9-18.0 m**. Helix layers: dy **10.1-13.6 m**. Attic exit over helix: dy **9.7 m**. The lowest is 9.1 m, so with a 1 m deck there is ≥ 8.1 m of clearance. |
| Simulated lap (ai.js safeSpeed rule, top 26.5, accel 17, turn 2.25) | 64.5 s. Slow ship: 65.4 s. Fast human with no drifts: 59.9 s. With hazards, lane limits and the helper's wobble, expect **66-70 s** for a CPU. |

## 4. Shortcut: Mausoleum Run (one shortcut only)

- **Split:** main d 1290, on the left (inside) edge. Branch start (-40.1, -116.6).
- **Rejoin:** main d 1500, from the left. Branch end (-174.3, -70.4).
- **Branch centerline** (open centripetal CatmullRom, y 0, width 7, plus a 3 m mud shoulder each side):
  `[[-40.1,-116.6], [-51.4,-120.7], [-85,-128], [-125,-120], [-152,-102], [-176.7,-82.2], [-174.3,-70.4]]`
- Length **164 m** against **210 m** on the main road: it saves 46 m, about 1.7 s at 26.5 m/s. Tightest radius 15 m
  (at the rejoin).
- It is fully separate from the main road (≥ 22 m apart) from branch m 50 to m 120. Over the first 50 m and the
  last 40 m it shares a widening Y-junction: one wall "nose" box at branch m 50 (main d 1335) and another at branch
  m 120 (main d 1461).
- **Risk:**
  1. The **coffin-lid door** at branch m 40-44, the mausoleum entrance. Cycle 4 s: open 2.6 s (green lantern),
     closing 0.4 s, closed 1.0 s (red lantern). A closed door is a soft wall: you bounce back with speed × 0.4.
  2. The dark tunnel, branch m 44-84 (roof, purple candles).
  3. **Plank bridge**, branch m 84-140: planks 7 m wide over bog mud. Off the planks is mud (the off-road
     multiplier). Low fences act as walls 3 m outside the planks.
  - A clean run gains about 1.5 s. A run with a door bounce or mud loses 1-3 s.
- **Why kids still win without it:** the helper holds |lat| ≤ 0.7 hw, so a kid with the helper on stays on the
  main road. The main road has the wisp chain (worth up to about 0.5 s) and a boost pad at d 1610 that the shortcut
  misses. CPUs never take it (v1), so a 1.5 s gain cannot decide a race against CPUs, and the existing catch-up rule
  (CPU speedScale) covers the rest.
- Engine: a second, short `Track`-like curve. While a kart is on the branch, its `progress` maps linearly from
  branch m [0, 164] to main d [1290, 1500].

## 5. Pickups

**Boost pads** (`{at, lateral}`, 4 × 6 m, existing BoostPads):
| d | lat | where |
| --- | --- | --- |
| 250 | 0 | Pumpkin Patch, in the safe lane |
| 398 | 0 | Ballroom carpet |
| 600 | -4 | Helix inside line |
| 720 | -4 | Helix inside line, second turn |
| 948 | 0 | Ridge, run-up to the Leap |
| 1075 | -3 | Banister, exit of the banked left |
| 1610 | 0 | Lantern Lane |

Plus the **wisp chain**: d 1380-1404 at lat -4 (section S10).

**Item crystal rows** (4 crystals each at ±0.2 and ±0.6 of the *local* half-width):
| d | where |
| --- | --- |
| 200 | Pumpkin Patch crest (between pumpkins, which are at d 172 and 222) |
| 470 | Peekaboo Gallery (glowing in the dark) |
| 690 | Helix, half way up |
| 1010 | Banister, just after the landing |
| 1540 | Lantern Lane |

The shortcut has no crystals.

## 6. Pacing chart (simulated CPU times)

```
time(s)  0    5    10   15   20   25   30   35   40   45   50   55   60   65
         |S1 |  S2 rollers |S3 wow |S4 |  S5 corkscrew climb |S6|S7 |  S8 slide |S9 | S10 bog  | S11 home |
calm     ███                        ░░░░░░██████████████                            ░░░░░░░    █████████
medium        █████████       ████                     ████      █████████████          ██████
intense             ███   ████████   ████                   ███████                 ██████
```
| Beat | t (s) | Feel |
| --- | --- | --- |
| Gate | 0-4 | Calm and wide; bridge preview |
| Pumpkin Patch | 4-11.5 | Bouncy, light hazard |
| Door + Ballroom | 11.5-16 | Peak 1: entering the house, moving furniture |
| Gallery | 16-20 | Tense and quiet: narrow, blackout |
| Corkscrew | 20-30.5 | Breather with a long view; items and boosts |
| Rocking Attic | 30.5-34 | Odd and wobbly, no risk |
| Ridge + Leap | 34-37 | **Peak 2**, the top of the lap: open sky, big jump |
| Banister Slide | 37-45 | Fast flow, crossing over the start |
| Popping Graves | 45-49 | Peak 3: slalom |
| Wisp Bog | 49-56.5 | Medium: drift sweep, shortcut choice |
| Lantern Lane | 56.5-65 | Calm finish, item fights |

## 7. Fairness and respawn

**Safe bands (new):** `safeBands: [{from, to, center(d) or c, half}]`.
- Inside a band, `cpuControl` clamps its lane to `[c - half, c + half]` and so does `assistControl`'s target. The
  helper's 6 m stick range is kept but clamped to the band.
- Every colliding hazard is placed so that a kart whose center is inside its band never touches it:

| Hazard | Band (d range: c ± half) | Kart edge vs hazard edge |
| --- | --- | --- |
| Hopping pumpkins | 140-300: 0 ± 2.4 | 3.85 < 3.9 |
| Musical chairs | 356-424: 0 ± 2.9 | 4.35 < 4.4 |
| Popping graves | 1210-1295: snake c(d) ± 2.5 | ≥ 5.5 from the grave center, against 2.5 + 1.45 + 1.3 = 5.25 |

- **Rocking Attic:** no band. The helper and CPU steering already correct the 0.8 m/s² sideways pull, and walls
  stop any drift.
- **Big Leap:** the lip guarantees speed ≥ 25 and vy 4.5, so every follower clears it (20.5 m jump against a 16 m
  gap). CPUs and the helper must not brake in d 940-962 (set `noBrake` there).
- **Narrow gallery (width 11):** the CPU lane clamp `±(hw - 2)` = ±3.5 still works. Safe speed is unaffected (R ≥ 26).
- **Shortcut:** CPUs and helper players stay on the main road (see section 4).
- **Hit penalties are gentle:** speed × 0.65-0.75 plus a push, with no stun, so you never stop dead. After a hazard hit, give 1.0 s of immunity to that hazard type so karts are not juggled.

**Respawn by Batsy the bat (new):**
- Triggers: (a) kart `y < groundY - 3` (falling into the gap; the gap floor is the garden at y 0); (b) `|lateral| >
  wallOffset + 3` (a glitch past a wall); (c) optional: a human with the helper off and speed < 1.5 for 4 s.
- Sequence (1.6 s in total, the kart frozen and not colliding):
  1. A bat (black sphere, 2 box wings flapping, emissive eyes) swoops in, 0.4 s.
  2. It lifts the kart 4 m and carries it along a straight line to the respawn point, 0.8 s.
  3. It drops the kart facing forward with speed 12 m/s, 0.4 s.
  4. Then 1.5 s of "ghost mode": no collisions with karts or hazards, and the kart is drawn at 50 % opacity.
- Respawn point: the last d where the kart was grounded on the road outside any gap or hazard band, at lat 0. For
  the Leap gap, use **d 992** (the landing side). A fall costs about 2-2.5 s, never more.
- Set `kart.trackIndex` explicitly on respawn. A full-scan `project()` could pick the wrong stacked layer.

## 8. Engine features needed (prioritized)

**Must-have (the track doesn't work without these):**
1. **Elevation and width per point.**
   - Points become `[x, z, y, w]`. Store `py[]` and `hw[]` per sample.
   - Road, curbs, shoulders and walls are built at sample height with local width. `wallOffset`, `offroad`, item
     rows and boost pads use the local width.
2. **Kart height and the camera.**
   - `groundY(dist, lat)` = py + bank + rock. The kart snaps to the ground when it is within 0.6 m above it;
     otherwise gravity applies as now.
   - Pitch and roll the model to match the slope and bank.
   - ChaseCam: `pos.y = h + k.y` (not `0.5 * k.y`) and look-at y = k.y + 1.1.
3. **Stacked-road safety:**
   - `project()` always uses the hint (already true), with the hint reset on respawn and on the grid.
   - Kart-to-kart collision skips pairs with |dy| > 3.
   - Item crystal pickup checks |dy| < 2.5. Crystal y = road y + 1.4.
   - `isClear` for decorations is height-aware.
   - Bridge decks get an underside box and support pillars (instanced boxes every 20 m where y > 2, placed only
     where `isClear` at ground level).
4. **Gap + launch ramp:** `gaps: [{from: 962, to: 978}]` (no road built, ground = gap floor) and
   `ramps: [{at: 962, minSpeed: 25, vy: 4.5}]`.
5. **Batsy respawn** (section 7).
6. **Moving hazards:** `hazards: [{type, at, lateral, r, ...params}]`.
   - Types: `hopper` (rise and fall: pumpkins), `orbiter` (circle around a point: chairs), `popper` (timed rise from
     the road: graves), `gate` (timed door: shortcut).
   - One shared update per frame, not per viewport, using race time so all players see the same phase. Circle-circle
     collision against the kart radius only when the hazard is "solid", plus a gentle hit response.
7. **Safe bands** for `cpuControl` and `assistControl`, plus `noBrake` zones.
8. **Interiors and ambience zones.**
   - `interiors: [{from, to, roofH, wallH, shoulder}]` adds a roof ribbon and tall walls. Uses: d 330-430 at
     roofH 10 (door and ballroom), 430-529 at 7 (gallery), 815-890 at 6 (attic), and shortcut m 44-84 at 5. All of
     them use shoulder 2.
   - `ambience: [{from, to, fog, fogNear, fogFar, hemiSky, hemiGround, hemiI}]`, blended over 15 m. Apply it per
     viewport right before that viewport renders (it only sets uniforms).

     | d | Zone | Fog color, near/far | Hemisphere sky / ground, intensity |
     | --- | --- | --- | --- |
     | 0-330, 1500-1708 | Twilight (the current theme) | #4a2f5e, 80/380 | #b9a6ff / #3a2a2a, 1.6 |
     | 330-430 | Ballroom gold | #3a2410, 40/160 | #ffd27a / #3a2010, 1.4 |
     | 430-529 | Gallery green | #1c2a22, 30/120 | #7affb0 / #101810, 0.9 |
     | 529-810 | Tower blue | #1a2040, 40/200 | #8fa8ff / #1a1430, 1.2 |
     | 810-895 | Attic dust | #2e241c, 30/130 | #e0c090 / #2a2018, 1.1 |
     | 895-1198 | Moonlit roof | #5a4a7a, 120/500 | #d0c8ff / #3a2a3a, 1.8 |
     | 1198-1500 | Bog green | #2a3a2a, 50/220 | #a0ffb0 / #1a2a1a, 1.3 |

**Should-have (big part of the wow, moderate work):**
9. **Banking** `bank: [{from, to, deg}]`: helix 529-810 at 6, Banister 1035-1080 at 10, bog 1300-1490 at 6
   (positive = inside of the turn is lower). Visual tilt plus groundY. Physics can ignore it.
10. **Rocking floor** `rocking: {from: 818, to: 862, deg: 8, period: 6}`: a separate road mesh rotated around the
    chord axis, groundY and the sideways pull.
11. Set-piece animations: Grinning Door jaw, chandeliers, gears and pendulum, peekaboo ghosts, blackout, cuckoo,
    Boo Moon, ghost crowd, Midnight-lap recolor. All are simple transforms triggered by a human's d.

**Nice-to-have (can come in a later session):**
12. **Mausoleum shortcut** (branch curve and progress mapping). Without it, build the mausoleum as decoration only.
13. Wisp chain pickup (a variant of boost pads with stacking).
14. Glowing safe-lane paint (decals: flat emissive strips via `flatPiece`).

## 9. Performance notes (4 viewports on a MacBook)

- **Lights:** keep only the existing hemisphere light and one directional light. No point or spot lights and no
  shadows. All glows (windows, eyes, wisps, candles, lanterns, gear teeth) use `MeshBasicMaterial` or an emissive
  Lambert material. Mood comes from per-viewport fog and hemisphere colors (uniform changes only).
- **Chunk the road:** build each ribbon (road, curbs, shoulders, walls, roofs) in chunks of about 100 m (about 17
  chunks) so frustum culling skips most of the track in each viewport. Merge the ribbons of one chunk that share a
  material.
- **Instance everything repeated:** trees (170), gravestones (80), fence posts, pumpkins and lantern posts
  (existing), tower pillars (32), rafters (about 20), support pillars (about 40), portraits (about 24), the ghost
  crowd (40). That is about 15 instanced draw calls.
- **Moving hazards:** 21 meshes in total (6 pumpkins, 5 chairs, 10 graves), plus 1 shortcut door, 3 chandeliers,
  6 gears and about 10 set-piece objects. Update them once per frame.
- Target ≤ 150 draw calls and ≤ 150k triangles per viewport. Use low segment counts: spheres 10 × 8, cylinders 8-12
  sides; the tower core can use 24 sides.
- **Transparency:** avoid large transparent planes (bog mist, ghost-mode karts only). Use fog for mist instead.
  Item crystals are already transparent but small.
- **Fog as culling:** interiors use fogFar 120-200. Optionally set `camera.far` to `fogFar + 20` per viewport.
  Outdoors keep 380-500.
- With 3-4 players, consider `setPixelRatio(1)` (currently up to 1.5).
- **CPU work:** `project()` is already windowed. `distanceToCenter` (a full scan) is used only at build time.
  Hazard collisions cost 21 hazards × up to 12 karts per frame, which is trivial.
