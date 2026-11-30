# Ukraine faction music — delivery

Tool and model: Suno `v6` (account plan Pro). Encoded with FFmpeg 9.1 `libmp3lame` to MP3 CBR 192 kbps, 44100 Hz, stereo. Source peaks were already under −1 dBFS, so no gain was applied. Encoded peaks are between −2.6 and −4.7 dBFS. Frame sizes on `UKR_Theme.mp3` are 626–627 bytes, which is constant bitrate.

The six engine files are the MP3s in this folder. `_raw/` holds the Suno downloads before that encode. Six suno.com download credits were used.

Library tracks already named `UKR_Theme`, `UKR_Score`, and `UKR_Game_01`–`04` (Suno `v6-mini`) were not exported. Every one was past its length cap: Theme 183–189 s, Theme_v2 166 s, Score 167–170 s, game beds 178–204 s. Score in particular was a long cue, not 25–35 s.

```
filename: UKR_Theme.mp3
role: music
prompt_slot: theme
tool/model: Suno v6
length_s: 119.76
vocals: none
notes: Third-round take. Listen check — resolute, Dorian (B natural), about 79 BPM, 2/4. The sopilka does not open alone; plucked strings are already in. Some cinematic hits sit with the hand drum, and the ending fades after a resolved cadence. A solo-flute take was resolute and Dorian but carried snare and trailer drums and read at about 158 BPM, so this 2/4 take was kept instead.
suno_id_or_title: 7dffe21a-ad4c-4f41-8769-081096a149fe / UKR_Theme
```

```
filename: UKR_Score.mp3
role: music
prompt_slot: score
tool/model: Suno v6
length_s: 32.40
vocals: none
notes: Third-round closing cue, written against the Game 02 keeper so it would not be the theme cut short. Listen check — sparse band, Dorian, quietly resolute, soft frame drum, clear final note with a short ring, about 77 BPM, 2/4. The other take of this round had wordless vocals and a fade.
suno_id_or_title: ab495a99-0d99-43ea-a86f-832207bcfedc / UKR_Score
```

```
filename: UKR_Game_01.mp3
role: music
prompt_slot: game_01
tool/model: Suno v6
length_s: 119.36
vocals: none
notes: Fourth-round building bed. Spare sopilka over a drone; frame drum enters around 40–60 s; Dorian B natural; about 76 BPM; 2/4; no snare. The listen check still called the mood mournful and the ending a natural decay rather than a hard stop. It was the only take that was both spare and Dorian in 2/4.
suno_id_or_title: 2b5acdc5-f8a1-411a-83db-42364f6298f4 / UKR_Game_01
```

```
filename: UKR_Game_02.mp3
role: music
prompt_slot: game_02
tool/model: Suno v6
length_s: 119.56
vocals: none
notes: First v6 pair, take A. Listen check — fuller band, motion without panic, Dorian, about 78 BPM, 2/4, frame drum, resolute, clean resolution with a short ring. Take B mixed snare with the frame drum and ended on a cut.
suno_id_or_title: fc67ffb7-7e7a-4300-a809-5c834d23a45f / UKR_Game_02
```

```
filename: UKR_Game_03.mp3
role: music
prompt_slot: game_03
tool/model: Suno v6
length_s: 119.92
vocals: none
notes: Fourth-round take A. Listen check — resolute, likely Dorian, louder low strings, frame drum, clean cadence with a short ring, about 78 BPM. The beat tracker labeled the metre 4/4; no backbeat was reported. Earlier takes had humming, snare, or a natural-minor reading. Take B of this round faded.
suno_id_or_title: 0b6996e6-468d-4268-bd61-1c21979caf0c / UKR_Game_03
```

```
filename: UKR_Game_04.mp3
role: music
prompt_slot: game_04
tool/model: Suno v6
length_s: 120.16
vocals: none
notes: First v6 pair, take B. Listen check — full band, wide leaps, resolute, Dorian, frame drum rather than trailer hits, decisive ending. One measurement read 152 BPM in 4/4, which is the same pulse counted double; looping from the top is not guaranteed. Take A was also Dorian and more clearly loop-friendly, and it had trailer-style impacts.
suno_id_or_title: b6545341-a21f-4cb4-bfef-49107173dc25 / UKR_Game_04
```
