# Recorded melee impacts (T-042)

Human-recorded originals live in `sounds/hits/` and `sounds/kicks/` at the repository root.
These source recordings are preserved untouched (currently untracked). Runtime exports are
48 kHz, mono, 16-bit PCM WAVs in `game/audio/hits/`. No looping or pitch randomization.

Rebuild with Python and `numpy`, `scipy`, `imageio-ffmpeg` installed:

```powershell
python art/audio/process_hits.py --sounds <folder with hits/ and kicks/>
```

The script decodes at floating-point precision because several AAC transients exceed 0 dBFS.
It removes sub-40 Hz rumble, applies light FFT denoising (10 dB), adds 3 dB at 160 Hz,
reduces treble by 5 dB and rolls off above 3.5 kHz. Each isolated impact is trimmed close to
its onset, gently expanded near the noise floor, faded over 1 ms in / 25 ms out, and peak
normalized.

T-064 body-and-punch stage (before the fades): +5 dB bell at 220 Hz for low-mid body, a
+7 dB low shelf at 110 Hz on the thin `hit_2` only, then tanh saturation with the gentlest
drive that reaches -13.5 dBFS RMS for lights and -11.5 dBFS for the charged heavies
(`kick_2a`, `kick_2c`) at a -1 dBFS peak. Playback volume is 0.35 (was 0.2).
`exports.json` records the source windows, output lengths, RMS and drive.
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

## T-115 combat vocals and attack slide

Rebuild vocals with `py art/audio/process_combat_vocals.py --sounds <original sounds folder>`.
The originals remain untouched. `--analyze` prints candidate regions without exporting.
The source recordings are `attacks/attack_grunts.m4a` and the three `hits/hit_grunt*.m4a`
recordings. 16 attack and 12 hurt clips are 48 kHz mono PCM WAV, 0.195-0.365 seconds.
The script detects separate phrases using 10 ms RMS windows, joins gaps up to 180 ms,
keeps 25 ms pre-roll and 80 ms release, high-passes rumble, lightly denoises and adds
5/20 ms endpoint fades. Normalization targets -20 dBFS RMS with a -3 dBFS peak ceiling.
Exact source windows and output levels are in `combat_vocals.json`.

`game/data/audio/combat_voice.tres` owns the sample banks; `CombatVoiceProfile` exposes
bank gains, hurt cooldown (0.22 s), per-actor voice budget (2), and spatial attenuation.
`CombatVoice` chooses without immediate repeats per actor/bank. Hurt interrupts effort;
rapid damage ticks are throttled. Player vocals use the same sound toggle and volume as
impact feedback. Enemy vocals use the shared default sound settings. Lethal enemy vocals
finish in the same world after the actor is removed. Existing per-move impact samples stay.

The player exports `attack_slide_duration` (0.30 s). A fresh attack captures actual planar
velocity before aim assist; its speed eases quadratically to zero along that direction,
adding 0.6 m at 6 m/s. Authored attack travel and target pull stay additive. Buffered chains
keep the original decaying slide instead of treating lunge speed as fresh run momentum.
The slide uses actor time and collision movement, so hit stop and walls remain authoritative;
defensive actions take over immediately. Stationary attacks add no momentum slide.

Integration check (loads the existing Shader Lab and arena):
`godot --headless --path game -s ../art/audio/check_combat_vocals.gd`.

Combat vocals are currently disabled in `game/data/audio/combat_voice.tres` at the human's request. Existing impact sounds and attack momentum remain active. Vocal diagnostics explicitly opt in.
