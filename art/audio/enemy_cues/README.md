# Enemy anticipation cues (T-063)

Rebuild the six original, synthesized cues with the Python standard library:

```powershell
py -3 art/audio/enemy_cues/build_enemy_cues.py
```

Exports are small mono 24 kHz, 16-bit PCM WAVs in `game/data/enemies/audio/`, beside their enemy
presentation resources. The script uses fixed random seeds, shaped noise and pitched tones;
it does not modify or derive from the human-recorded impact sounds.

Strike is short and percussive; sweep is broad/noisy; lunge is a breathy falling warning;
projectile is a high pluck; area is a low swell. Chakra gathering has a separate rising,
pulsating tone. Each starts at anticipation, before the active hit window. The shared
`EnemyTelegraphProfile` makes dangerous threats progressively louder and deeper; `EnemyDef`
can override either the ordinary or chakra cue for an individual attack.

Playback is spatial and carries beyond the visible arena. Listening during a live wave is the
human check for final tone and music balance.
