# Items: design

The kids designed six items. This is how each one plays, and how item crystals hand them out fairly.
Art is placeholder shapes until the Meshy models are approved.

## The six items

| Item | Icon | Use | Effect | Blocked by Bubble Shield? |
| --- | --- | --- | --- | --- |
| Rocket Boost | 🚀 | Instantly | 1.6 s of boost (same as a big drift boost) | n/a |
| Bubble Shield | 🛡️ | Instantly | 6 s of invincibility, a little extra top speed, no grass slowdown, bumps others away | n/a |
| Oil Slick | 🛢️ | Dropped 3.5 m behind you | First kart to touch it spins out (two spins, 1.2 s slowdown). Stays 45 s, blinks before it goes. Max 10 on the road | Yes, the shield glides over it |
| Lasso | 🪢 | Racer directly ahead, within 70 m | The rope flies out (0.45 s), then they land 6 m behind you, slowed a little | Yes, the shield pops instead |
| Swap | 🔄 | Racer directly ahead, any distance | You trade spots, speed and direction | Yes, the shield pops instead |
| T-Rex Stomp | 🦖 | The current leader (2nd place if you are leading) | A T-rex runs up the track at 70 m/s, leaps and stomps: flattened, 1.8 s heavy slowdown | Yes, the shield pops instead |

Rules that keep it fair and simple:
- Only one T-rex at a time (crystals won't hand out a second one while one is out or held).
- A Lasso or Swap with nobody to target is not used up: you keep it and see "Too far to lasso!" or "Nobody to swap with!".
- The Lasso icon is faded until the racer ahead is close enough.
- The racer the T-rex is chasing sees "🦖 T-rex is coming!".
- Finished racers don't pick up or use items.

## Fair odds (by place)

| Where you are | Rocket | Shield | Oil | Lasso | Swap | T-rex |
| --- | --- | --- | --- | --- | --- | --- |
| 1st | 2 | 3 | 5 | | | |
| Near the front | 3 | 3 | 4 | 1 | | |
| Middle | 3 | 2 | 2 | 3 | 1 | 1 |
| Back | 3 | 2 | 1 | 3 | 3 | 3 |

Numbers are weights (higher = more likely). "Near the front" is the top 30% after 1st, "back" is the last 35%.

## Computer racers and the driving helper

- Computer racers hold an item for a moment, then: Rocket soon; Shield when the T-rex is coming for them (or after 7 s);
  Oil when someone is right behind them; Lasso only when it reaches; Swap when the racer ahead is well ahead; T-rex right away.
- Computer racers notice about 6 in 10 oil slicks and steer around them.
- The driving helper always steers around oil slicks, to be kind to the youngest players. Helper players press X
  to use items like everyone else.

## Mini map

Bottom-left of every player's screen: the whole track from above (bridges drawn over the roads they cross), a dot
per racer (computer racers in their racer color, other players in their player color), you as a big arrow in a
white ring, plus oil slicks and the T-rex.
