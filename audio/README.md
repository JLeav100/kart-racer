# Game sounds

Every sound and song in Leavitt Lanes is made live by the game's code (`src/audio.js`,
`src/music.js`, `src/engines.js`), so this folder can stay empty. Put a file here only to
replace a built-in sound with a recording.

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

Several files for one sound are picked at random. Sound names are listed in `SYNTH` in
`src/audio.js` (for example `boost`, `slip`, `lasso`, `roar`, `stomp`, `go`, `finallap`).
Songs: `menu`, `creakwood`, `podium`.

3. Add the file's source and license to `CREDITS.md`. Use only files you made yourself or
   ones marked CC0 (no rights reserved).

## Racer voices

Open `record.html` (the "Record racer voices" link in the lobby). Each racer has five lines:
`pick`, `item`, `hit`, `win`, `finish`. Recordings stay in that browser and play straight
away. To keep them for good, press **Save file** and add the file as above.
