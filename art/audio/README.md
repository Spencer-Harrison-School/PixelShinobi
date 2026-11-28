# Recorded melee impacts (T-042)

Human-recorded originals live in `sounds/hits/` and `sounds/kicks/` at the repository root.
These source recordings are preserved untouched (currently untracked). Runtime exports are
48 kHz, mono, 16-bit PCM WAVs in `game/audio/hits/`. No looping or pitch randomization.

Rebuild with Python and `numpy`, `scipy`, `imageio-ffmpeg` installed:

```powershell
python art/audio/process_hits.py
```

The script decodes at floating-point precision because several AAC transients exceed 0 dBFS.
It removes sub-40 Hz rumble, applies light FFT denoising (10 dB), adds 3 dB at 160 Hz,
reduces treble by 5 dB and rolls off above 3.5 kHz. Each isolated impact is trimmed close to
its onset, gently expanded near the noise floor, faded over 1 ms in / 25 ms out, and peak
normalized to -2 dBFS. `exports.json` records the source windows and output lengths.
No added bass oscillator, synthetic click, time stretch, or layered second sound.

| Style | Move | Sample |
|---|---|---|
| Wind Step | mawashi geri R | kick_1a |
| Wind Step | mawashi geri L | kick_1b |
| Wind Step | ushiro mawashi geri | kick_2b |
| Wind Step | mae geri (charged) | kick_2a |
| Gentle Palm | opening palm | hit_1 |
| Gentle Palm | piercing palm | hit_2 |
| Gentle Palm | double pushing palm | hit_3 |
| Gentle Palm | double pushing palm (charged) | kick_2c |

The fifth kick impact supplies the charged palm's distinct heavier thud. Each move plays its
one assigned sample on first confirmed contact; additional enemies in the same swing do not
stack copies, and misses stay silent. Volume uses the existing combat feedback profile.
Flowing Hands/Wing Chun is omitted from the current shader lab picker; its resources and
animation clips remain available for future work.

Listening in the live game remains the human's final acceptance of tone and balance.
