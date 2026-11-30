# Game sounds

Leavitt Lanes plays the recordings listed in `manifest.json` (all CC0, see `CREDITS.md`).
Any sound without a file falls back to a version the game makes live (`src/audio.js`,
`src/music.js`, `src/engines.js`), so deleting an entry never breaks anything.

## Swapping in a recorded sound

1. Add the file under `audio/sfx/`, `audio/music/` or `audio/voices/<racer>/`
   (`.mp3`, `.ogg` or `.wav`).
2. List it in `audio/manifest.json`:

```json
{
  "sfx": { "roar": ["sfx/trex-roar.ogg"], "pickup": ["sfx/crystal-1.wav", "sfx/crystal-2.wav"] },
  "music": { "creakwood": "music/creakwood.mp3", "menu": "music/menu.mp3" },
  "voices": { "robot": { "win": ["voices/robot/win.wav"] } }
}
```

Several files for one sound are picked at random. An entry can also be
`{ "src": "sfx/x.mp3", "rate": 1.2, "vol": 0.8, "withSynth": true }` to change its pitch or
volume, or to add the game's own extra layer on top. `"engine"` is a short engine loop that the
game speeds up and slows down with each racer's speed. Sound names are listed in `SYNTH` in
`src/audio.js` (for example `boost`, `slip`, `lasso`, `roar`, `stomp`, `go`, `finallap`).
Songs: `menu`, `creakwood`, `podium`.

3. Add the file's source and license to `CREDITS.md`. Use only files you made yourself or
   ones marked CC0 (no rights reserved).

## Racer voices

Open `record.html` (the "Record racer voices" link in the lobby). Each racer has five lines:
`pick`, `item`, `hit`, `win`, `finish`. Recordings stay in that browser and play straight
away. To keep them for good, press **Save file** and add the file as above.
