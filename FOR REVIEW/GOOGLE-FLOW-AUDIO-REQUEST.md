# UKRAINE MOD — GOOGLE FLOW AUDIO REQUEST

**Give this file to Google Flow. Bring the files back under the names below. They replace the robotic set.**

Written 29 November 2026. Every filename is the name the 2003 engine already looks up. A wrong character plays silence, with no error.

**Flow limit:** at most **10 generations per request** (19 failed). Flow returns **video**, not `.wav` / `.mp3`, and cannot run ffmpeg or write `delivery/` on your machine. Use `GOOGLE-FLOW-BATCHES.md` for paste-ready chunks. Batch 01 is done; next is Batch 02 (10 announcer lines).

## What is still needed

The game already has audio. Almost all of it is a text-to-speech robot, one speaker, one pitch. A previous Grok pass made five announcer lines in Ukrainian; those were the wrong language and were pulled. Decision D7 stands: **English, spoken with a Ukrainian accent.** No real person's voice. No singing.

| Job | Files | What is in the game today | Drops in on the same name? |
|---|---|---|---|
| **1. Announcer (EVA)** | **43** | Robot English. The five most-heard lines are the ones a player hears all match. | Yes |
| **2. Unit voices** | **154** | Same robot. Two units sound closer to each other than two takes of one line. | Yes |
| **3. Load theme + score theme** | **2** | A synthesised tune. Approved as a stand-in. Instrumentation is Ukrainian; the tune is a Western chorale. | Yes. These retire the stand-in. |
| **4. In-match music** | **4** | Does not exist. A Ukraine match plays the United States score. | **No.** Make the files. They will not play until a script branch is added later. Do not name them after any American track. |

**203 files.** If the session runs out, stop at the end of a cast. Do the jobs in the order above. Inside job 1, do the five lines marked **FIRST** before the other 38.

## How to drive Flow

Flow returns a video. This game needs the sound only.

1. Stay inside one cast until that cast is finished, and paste that cast's description unchanged every time. The whole point of the unit job is that a tanker and a pilot are different people.
2. Paste the cast block, then the one sentence in quotes. Generate. Download.
3. The person says the sentence **once**, then stops talking. Cut any second reading.
4. Extract with the commands in the last section. Name the file **exactly** as the table says, including case.
5. Write `NOTES.md` as specified at the end. A file with no note of which tool made it cannot be installed.

## Rules for every spoken file

- Language: **English.** Accent: **Ukrainian.** An American or British announcer is a failed take.
- Room: silent. Dry. No music under the voice. No echo. No radio crackle. No whisper. The game adds its own radio.
- One sentence, the words in the table, no extra words, no second sentence.
- Length: announcer **0.8–2.0 seconds**. Unit lines **0.4–1.4 seconds**. A line that runs past that got padded or repeated. Cut it or redo it.
- Loudness: speak at a normal level. Peaks around three-quarters of the meter. A clipped take is unusable.
- Do not clone a real person, living or dead. These are fictional soldiers and one fictional announcer.

Pronounce these the same way every time:

| Word | Say it as |
|---|---|
| HIMARS | HIGH-marz |
| Shilka | SHIL-kah |
| Strilets | strih-LETS |
| Diversant | dee-vehr-SAHNT |
| Dobrobat | DOH-bro-baht |
| MiG | mig |
| Fox two | standard English, "fox two" |

## Rules for every music file

- Instrumental. No singer, no choir, no spoken word.
- Mode: D Dorian. The notes are **D E F G A B C**. **B natural**, not B-flat. **C natural**, not C-sharp.
- Metre: **2/4**. Accent on beat 1. Tempo **70–80 BPM**, felt in two.
- At least one phrase of an odd length (3, 5 or 7 bars). At least a fifth of the melodic moves are leaps, not steps. A square, stepwise tune is the failure this request exists to replace.
- Instruments to evoke: sopilka (wooden flute), drymba (jaw harp), bandura, tsymbaly (hammered dulcimer), violin, frame drum.
- Mood: people who intend to win. Resolute. Not a funeral, not a Hollywood trailer, not a Soviet war march.
- Leave out: balalaika, military snare cadences, trailer drums, EDM, anything in harmonic minor with a raised 7th.
- Original generation only. Name the model in `NOTES.md`.

---

# JOB 1 — ANNOUNCER

**One person for all 43. Cast name: ANN.**

Paste this, then the sentence:

> Silent studio, no music, no sound effects, no echo, no radio filter. A woman of about forty, a calm military announcer, speaks English with a clear Ukrainian accent. Medium-low voice, steady, slightly detached, not a newsreader and not a soldier. She says the following sentence exactly once and then is silent. She does not shout and she does not whisper. Sentence: "…"

| File | Say exactly this | How |
|---|---|---|
| `EvaUkr_BaseUnderAttack.wav` | Base under attack. | **FIRST.** Urgent, controlled. A small downward push on "attack". This line plays dozens of times a match, under gunfire. |
| `EvaUkr_UnitLost.wav` | Unit lost. | **FIRST.** Flat, slightly regretful. Heard constantly. It must not nag. |
| `EvaUkr_InsufficientFunds.wav` | Insufficient funds. | **FIRST.** Almost bored. It fires on its own, over and over. Irritated is wrong. |
| `EvaUkr_BuildingLost.wav` | Building lost. | **FIRST.** Same register as "Unit lost", heavier. A building costs more. |
| `EvaUkr_GeneralLevelUp.wav` | New rank achieved. | **FIRST.** A small lift. This is a reward, not an alarm. |
| `EvaUkr_LowPower.wav` | Low power. | Flat report. |
| `EvaUkr_AllyUnderAttack.wav` | Ally under attack. | Urgent, one step calmer than "Base under attack." |
| `EvaUkr_BeaconDetected.wav` | Beacon detected. | Neutral. |
| `EvaUkr_UpgradeComplete.wav` | Upgrade complete. | Short, satisfied. |
| `EvaUkr_CashStolen.wav` | Funds stolen. | Sharp report. Not angry. |
| `EvaUkr_VehicleStolen.wav` | Vehicle stolen. | Sharp report. |
| `EvaUkr_BuildingStolen.wav` | Building captured. | Heavier than a unit loss. |
| `EvaUkr_BuildingBeingStolen.wav` | Building being captured. | A warning, still controlled. |
| `EvaUkr_BuildingSabotaged.wav` | Building sabotaged. | A warning. |
| `EvaUkr_SuperweaponDetected_Enemy_Nuke.wav` | Enemy nuclear missile detected. | Controlled alarm. |
| `EvaUkr_SuperweaponDetected_Enemy_ParticleCannon.wav` | Enemy particle cannon detected. | Controlled alarm. |
| `EvaUkr_SuperweaponDetected_Enemy_ScudStorm.wav` | Enemy superweapon detected. | Controlled alarm. Do not say "Scud". |
| `EvaUkr_SuperweaponLaunched_Enemy_Nuke.wav` | Enemy nuclear missile in the air. | Alarm, still not a shout. |
| `EvaUkr_SuperweaponLaunched_Enemy_ParticleCannon.wav` | Enemy particle cannon firing. | Alarm. |
| `EvaUkr_SuperweaponLaunched_Enemy_ScudStorm.wav` | Enemy superweapon launched. | Alarm. Do not say "Scud". |
| `EvaUkr_SuperweaponLaunched_Enemy_Sneak_Attack.wav` | Enemy attack from behind. | Urgent. |
| `EvaUkr_SuperweaponLaunched_Enemy_GPS_Scrambler.wav` | Enemy jamming our radar. | Warning, technical. |
| `EvaUkr_SuperweaponReady_Own_Nuke.wav` | Nuclear missile ready. | Reward. A small lift. |
| `EvaUkr_SuperweaponReady_Own_ParticleCannon.wav` | Particle cannon ready. | Reward. |
| `EvaUkr_SuperweaponReady_Own_ScudStorm.wav` | HIMARS ready. | Reward. HIGH-marz. |
| `EvaUkr_SuperweaponLaunched_Own_Nuke.wav` | Our nuclear missile is away. | Confirmation, confident. |
| `EvaUkr_SuperweaponLaunched_Own_ParticleCannon.wav` | Our particle cannon has fired. | Confirmation. |
| `EvaUkr_SuperweaponLaunched_Own_ScudStorm.wav` | Our HIMARS is away. | Confirmation. HIGH-marz. |
| `EvaUkr_SuperweaponDetected_Own_Nuke.wav` | Our nuclear missile detected. | Confirmation. |
| `EvaUkr_SuperweaponDetected_Own_ParticleCannon.wav` | Our particle cannon detected. | Confirmation. |
| `EvaUkr_SuperweaponDetected_Own_ScudStorm.wav` | Our HIMARS is online. | Confirmation. HIGH-marz. |
| `EvaUkr_SuperweaponLaunched_Ally_Nuke.wav` | Ally launched nuclear missile. | Report, not an alarm. |
| `EvaUkr_SuperweaponLaunched_Ally_ParticleCannon.wav` | Ally particle cannon fired. | Report. |
| `EvaUkr_SuperweaponLaunched_Ally_ScudStorm.wav` | Ally superweapon launched. | Report. Do not say "Scud". An ally may not be Ukraine. |
| `EvaUkr_SuperweaponDetected_Ally_Nuke.wav` | Ally nuclear missile detected. | Report. |
| `EvaUkr_SuperweaponDetected_Ally_ParticleCannon.wav` | Ally particle cannon detected. | Report. |
| `EvaUkr_SuperweaponDetected_Ally_ScudStorm.wav` | Ally scud storm detected. | Report. This one **does** say "scud storm": the ally may be the GLA faction, who fires a Scud. |
| `EvaUkr_EnemyBlackLotusDetected.wav` | Enemy infiltrator detected. | Warning. |
| `EvaUkr_EnemyJarmenKellDetected.wav` | Enemy sniper detected. | Warning. |
| `EvaUkr_EnemyColonelBurtonDetected.wav` | Enemy commando detected. | Warning. |
| `EvaUkr_OwnBlackLotusDetected.wav` | Our agent is compromised. | Bad news, flat. |
| `EvaUkr_OwnJarmenKellDetected.wav` | Our sniper is compromised. | Flat. |
| `EvaUkr_OwnColonelBurtonDetected.wav` | Our commando is compromised. | Flat. |

The six lines that used to say "scud storm" on Ukraine's own weapon now say HIMARS or "superweapon". Those words are the correction. Do not restore "scud" except on the single ally-detected line in the table.

---

# JOB 2 — UNIT VOICES

Same technical rules as the announcer. Shorter. These are soldiers on a radio answering an order, not the announcer.

**Different cast = different person.** Do not pitch-shift one recording into the next cast. Two takes of one line may be the same person. Two casts may not.

A few sets are shared on purpose. Use one person for the whole set:

- The T-72 crew voice also plays on the light tank and on the inflatable T-72 decoy. Same person, or the decoy gives itself away.
- The HIMARS crew voice also plays on the inflatable HIMARS.
- The saboteur voice also plays on Sokol.
- The four worker units share one builder.
- Rifleman move, attack, fear, capture and garrison lines also play for the Volunteer and for the barracks demo infantry. Those shared lines must not contain the word "Strilets". The two lines that do say "Strilets" are the rifleman's own select and create, and they also play on the demo infantry. Leave those words as written.

Paste this shape, swapping the cast paragraph and the sentence:

> Silent studio, no music, no sound effects, no echo, no radio filter. [CAST]. The line is English with a Ukrainian accent. It is said exactly once, then silence. No extra words. Sentence: "…"

### RIFLE — young infantryman

Man, early twenties. Light voice, eager, medium-fast. A rifleman on a radio. Not a tanker, not a pilot.

| File | Say exactly this | How |
|---|---|---|
| `ukrebseb.wav` | Yes, command? | **FIRST.** The first bark a new player hears. Relaxed, half a beat of confidence. |
| `ukrebsea.wav` | Strilets here, command. | Select. strih-LETS. |
| `ukrebmoa.wav` | Moving out now. | Acknowledging an order. |
| `ukrebmob.wav` | On the move. | Acknowledging. |
| `ukrebmoc.wav` | Going to position. | Acknowledging. |
| `ukrebata.wav` | Opening fire! | Committed. Not a scream. |
| `ukrebatb.wav` | Attacking target. | Committed. |
| `ukrebseh.wav` | Strilets ready for duty. | Just finished training. Slightly raw. strih-LETS. |
| `ukrebsba.wav` | We take them alive. | Firm, not excited. |
| `ukrebgaa.wav` | Taking the building. | Acknowledging. |
| `ukrebfea.wav` | We must fall back! | Afraid, still intelligible. |
| `ukrebcaa.wav` | Capturing the building. | Working, concentrated. |
| `ukrebcab.wav` | Flag going up! | A small lift. The capture succeeded. |
| `ukreba2a.wav` | Trap is set. | Flat, quiet, satisfied. |

### VOL — a different young man

Rougher than RIFLE, a little older in the voice. Not the same actor. These three lines are the only ones that are his alone; his move and attack lines are RIFLE's, above.

| File | Say exactly this | How |
|---|---|---|
| `ukvsea.wav` | Volunteer here. | Select. Short. |
| `ukvseb.wav` | Dobrobat ready. | Select. DOH-bro-baht. |
| `ukvseh.wav` | Volunteer ready for duty. | Just built. Slightly raw. |

### BUILD — the foreman

Man, late thirties. Practical, unhurried. A builder, not a fighter. One voice for every worker unit.

| File | Say exactly this | How |
|---|---|---|
| `ukwsea.wav` | Builder here. | Select. |
| `ukwseb.wav` | Ready to work. | Select. |
| `ukwmoa.wav` | Going to site. | Move. |
| `ukwmob.wav` | Moving. | Move. |
| `ukwmua.wav` | Quick march! | A bit quicker. He has been upgraded. |
| `ukwfea.wav` | We must run! | Afraid. |
| `ukwbca.wav` | Building complete. | Satisfied, short. |
| `ukwbna.wav` | Cannot build there. | Flat refusal. Not angry. |
| `ukwcma.wav` | Clearing mines. | Working. |
| `ukwcra.wav` | Builder ready. | Just trained. |
| `ukwrea.wav` | Repairing. | Working. |
| `ukwsua.wav` | Collecting supplies. | Working. |
| `ukwbua.wav` | Building now. | Working. |
| `ukwgaa.wav` | Going inside. | Acknowledging. |
| `ukwsda.wav` | Supplies are gone. | Flat bad news. |

### MOB — three men, together

Not one narrator. Three adult men say the line together, slightly ragged, Ukrainian accent, English. Angry civilians. Loud is right. Screaming is wrong. No woman in this cast, so it cannot be mistaken for the announcer.

| File | Say exactly this | How |
|---|---|---|
| `ukmsea.wav` | We are many! | Select. |
| `ukmseb.wav` | The crowd is angry. | Select. |
| `ukmmoa.wav` | Forward! | Move. |
| `ukmmob.wav` | This way! | Move. |
| `ukmata.wav` | Get them! | Attack. |
| `ukmcra.wav` | The mob rises! | Just spawned. |

### VSN — the infiltrator

Woman, early thirties. Quiet, close to the mic, slow, procedural. Narrow voice, almost no chest. She must not sound like ANN. Three lines only; her select is silence on purpose and is not in this request.

| File | Say exactly this | How |
|---|---|---|
| `uklhab.wav` | Hacking the building. | Calm, working. |
| `uklhav.wav` | Disabling the vehicle. | Calm, working. |
| `uklhac.wav` | Stealing the funds. | Calm, working. |

### SAB — the saboteur

Man, thirties. Quiet, slow, close. Softer than any crew voice, lower than RIFLE. Also speaks for Sokol. Same person on all eight.

| File | Say exactly this | How |
|---|---|---|
| `ukssea.wav` | Diversant here. | Select, quiet. dee-vehr-SAHNT. |
| `uksseb.wav` | Silent and ready. | Select, quiet. |
| `uksmoa.wav` | Moving unseen. | Move. |
| `uksmob.wav` | Quietly now. | Move. |
| `uksata.wav` | Sabotage! | Short, committed, still quiet. |
| `uksatb.wav` | Striking now. | Committed. |
| `ukscra.wav` | Diversant ready. | Just trained. dee-vehr-SAHNT. |
| `uksfea.wav` | We must run! | Afraid, hushed. |

### TRP — the trophy team

A different man from SAB. Late twenties, tense, on foot, a little breathless. Hijack crew.

| File | Say exactly this | How |
|---|---|---|
| `ukhsea.wav` | Trophy team here. | Select. |
| `ukhseb.wav` | Looking for a ride. | Select. A hint of a grin, not a joke. |
| `ukhmoa.wav` | Moving quiet. | Move. |
| `ukhmob.wav` | On foot. | Move. |
| `ukhata.wav` | Taking them down! | Attack. |
| `ukhcra.wav` | Trophy team ready. | Just trained. |
| `ukheaa.wav` | Getting in. | Climbing into a vehicle. |
| `ukheha.wav` | Carjacking! | Hostile entry. Sharper. |
| `ukhfea.wav` | We must run! | Afraid. |
| `ukhgaa.wav` | Hiding inside. | Garrison. Quiet. |

### T72 — tank crew, low and slow

Man, forties. Low, slow, gravel, close-miked as if inside a hull. Also the light tank, the inflatable T-72, and the armour-piercing upgrade line. One person.

| File | Say exactly this | How |
|---|---|---|
| `ukcsea.wav` | Armor here. | Select. |
| `ukcseb.wav` | Crew ready. | Select. |
| `ukcmoa.wav` | Rolling out. | Move. |
| `ukcmob.wav` | Moving. | Move. |
| `ukcata.wav` | Firing! | Attack. Short. |
| `ukcatb.wav` | Target acquired. | Attack. Clipped. |
| `ukccra.wav` | Vehicle ready. | Just built. |
| `ukccua.wav` | Crushing. | Flat, heavy. |
| `ukura.wav` | Armour-piercing shells loaded. | Upgrade, at the moment of purchase. Satisfied, technical. |

### ABR — a different tank crew

Man, thirties. Clipped, professional. Not the T-72 voice. Abrams crew.

| File | Say exactly this | How |
|---|---|---|
| `ukasea.wav` | Armor here. | Select. Same words as the T-72, different man. |
| `ukaseb.wav` | Tank reporting. | Select. |
| `ukamoa.wav` | Rolling out. | Move. |
| `ukamob.wav` | Treads moving. | Move. |
| `ukaata.wav` | Firing main gun! | Attack. |
| `ukabatb.wav` | Target in sights. | Attack. |
| `ukacra.wav` | Tank ready. | Just built. |
| `ukacua.wav` | Crushing. | Flat, heavy. |

### MAR — the heavy gun

A heavier, slower man than either tank crew above. The big-gun tank.

| File | Say exactly this | How |
|---|---|---|
| `ukmrsea.wav` | Big gun ready. | Select. |
| `ukmrseb.wav` | Marauder here. | Select. |
| `ukmrmoa.wav` | Repositioning. | Move. |
| `ukmrmob.wav` | Rolling. | Move. |
| `ukmrata.wav` | Firing main gun! | Attack. |
| `ukmrcra.wav` | Marauder ready. | Just built. |
| `ukmrcua.wav` | Crushing. | Flat, heavy. |
| `ukmrsaa.wav` | Salvaging parts. | Working. |

### SHK — anti-air, quicker

Man, thirties. Sharper and faster than the tank crews. The Shilka. SHIL-kah.

| File | Say exactly this | How |
|---|---|---|
| `ukqsea.wav` | Shilka here. | **FIRST** among vehicles. This unit used to announce itself as a quad cannon. SHIL-kah. |
| `ukqseb.wav` | Guns ready. | Select. |
| `ukqmoa.wav` | Repositioning. | Move. |
| `ukqmob.wav` | Moving. | Move. |
| `ukqata.wav` | Firing! | Attack. |
| `ukqatb.wav` | Engaging! | Attack. |
| `ukqaaa.wav` | Aircraft targeted! | Anti-air. A lift, not a shout. |
| `ukqaab.wav` | Guns up! | Anti-air. |
| `ukqcra.wav` | Shilka ready. | Just built. SHIL-kah. |
| `ukqcua.wav` | Crushing. | Flat. |
| `ukqsaa.wav` | Salvaging parts. | Working. |

### HIM — artillery

Man, mid-thirties. Measured, an artillery officer. Not the tank voices. HIGH-marz on every HIMARS. Same man on the real launcher, the inflatable decoy, and the counter-battery upgrade.

| File | Say exactly this | How |
|---|---|---|
| `ukhmsea.wav` | HIMARS here. | **FIRST.** Select. HIGH-marz. |
| `ukhmseb.wav` | Battery ready. | Select. |
| `ukhmmoa.wav` | Redeploying. | Move. |
| `ukhmmob.wav` | Moving. | Move. |
| `ukhmata.wav` | Rockets away! | Attack. Lift, not a shout. |
| `ukhmatb.wav` | Firing volley! | Attack. |
| `ukhmcra.wav` | HIMARS ready. | Just built. HIGH-marz. |
| `ukhmcua.wav` | Crushing. | Flat. |
| `ukhmha.wav` | High-explosive rockets. | Switching ammunition. Technical, calm. |
| `ukhmaa.wav` | Switching rocket type. | Switching ammunition. Technical, calm. |
| `ukurb.wav` | Counter-battery systems online. | Upgrade, at purchase. Same officer, satisfied. |

### BOM — the bomb truck

Man, thirties. Careful, tense. He is driving explosives. He does not yell.

| File | Say exactly this | How |
|---|---|---|
| `ukbsea.wav` | Bomb truck here. | Select. |
| `ukbseb.wav` | Cargo checked. | Select. |
| `ukbmoa.wav` | Moving the cargo. | Move. |
| `ukbmob.wav` | En route. | Move. |
| `ukbata.wav` | Ramming target! | Attack. Committed, still controlled. |
| `ukbatb.wav` | Armed and ready! | Attack. |
| `ukbcra.wav` | Bomb truck ready. | Just built. |
| `ukbdsa.wav` | Disguise engaged. | Quiet, procedural. |

### PIK — the pickup

Young man, early twenties. Loose, fast. A gunner in a truck. Not RIFLE, not a tank crew.

| File | Say exactly this | How |
|---|---|---|
| `uktsa.wav` | Pickup here. | Select. |
| `uktsb.wav` | Gunner ready. | Select. |
| `uktma.wav` | Rolling. | Move. |
| `uktmb.wav` | Moving out. | Move. |
| `uktaa.wav` | Opening fire! | Attack. |
| `uktab.wav` | Suppression fire! | Attack. |
| `uktca.wav` | Pickup ready. | Just built. |
| `uktva.wav` | Salvaging parts. | Working. |
| `uktua.wav` | Crushing. | Flat. |
| `uktla.wav` | Disembarking. | Unload. Short. |

### RPG — the grenadier

A young man who is neither RIFLE nor PIK. Harder, shorter.

| File | Say exactly this | How |
|---|---|---|
| `ukrgsea.wav` | Grenadier here. | Select. |
| `ukrgseb.wav` | RPG ready. | Select. Say the three letters, R-P-G. |
| `ukrgmoa.wav` | Moving. | Move. |
| `ukrgmob.wav` | Relocating. | Move. |
| `ukrgata.wav` | Rocket away! | Attack. |
| `ukrgatb.wav` | Firing! | Attack. |
| `ukrgcra.wav` | Grenadier ready. | Just trained. |
| `ukrgfea.wav` | Fall back! | Afraid. |
| `ukrggaa.wav` | Going inside. | Garrison. |

### MIG — jet pilot

Man, late twenties. Higher, faster, thin, a cockpit radio. Not any of the ground casts.

| File | Say exactly this | How |
|---|---|---|
| `ukgsea.wav` | MiG here. | Select. "mig", one syllable. |
| `ukgseb.wav` | Pilot reporting. | Select. |
| `ukgmoa.wav` | Vectoring in. | Move. |
| `ukgmob.wav` | Proceeding. | Move. |
| `ukgata.wav` | Firing missiles! | Attack. |
| `ukgatb.wav` | Fox two! | Attack. Short, the standard call. |
| `ukgaaa.wav` | Engaging aircraft! | Anti-air. |
| `ukgapa.wav` | On patrol. | Guard. Flat, professional. |
| `ukgcra.wav` | MiG airborne. | Just built. |

### F16 — the other pilot

A different man from MIG. Late twenties, a little more clipped. The eject line is his voice too, and the Abrams tank also plays that one file, so the eject stays a bare word.

| File | Say exactly this | How |
|---|---|---|
| `ukfsea.wav` | F-16 here. | Select. Say "F sixteen". |
| `ukfseb.wav` | Pilot ready. | Select. |
| `ukfmoa.wav` | Vectoring. | Move. |
| `ukfmob.wav` | Proceeding. | Move. |
| `ukfata.wav` | Missiles away! | Attack. |
| `ukfatb.wav` | Fox two! | Attack. Same call as the MiG, different man. |
| `ukfaaa.wav` | Bogey engaged! | Anti-air. |
| `ukfapa.wav` | On patrol. | Guard. |
| `ukfcra.wav` | F-16 airborne. | Just built. "F sixteen". |
| `ukflfa.wav` | Fuel low. | Warning, clipped, not panicked. |
| `ukpeja.wav` | Ejecting! | Urgent, one word. Also plays when the Abrams crew bails out. |

### STG — the missile site

One line. A man, flat, sitting at a fixed site. Not the Shilka crew.

| File | Say exactly this | How |
|---|---|---|
| `ukzsea.wav` | Stinger site ready. | Flat, on duty. |

---

# JOB 3 — LOAD THEME AND SCORE THEME

These two already exist as a synthesised stand-in. Replace them. Same filenames, so they play on the load screen and the score screen with no other change.

### `UKR_Theme.mp3`

Paste:

> Instrumental music only, no singer, no choir, no spoken word. A Ukrainian folk band: wooden flute (sopilka) states the melody alone for the opening, then jaw harp, bandura, hammered dulcimer, low strings and a light frame drum join. The mode is D Dorian: D, E, F, G, A, B natural, C natural. Never B-flat, never C-sharp. Metre 2/4, about 76 BPM, a strong accent on beat one and a light beat two. Phrases of uneven length, including at least one 3-bar or 5-bar phrase. The melody leaps; it is not a hymn of only stepwise notes. Mood: resolute, forward, people who intend to win. Not mournful, not a military march, not a film trailer, not Russian or Soviet. No balalaika, no snare cadence, no electronic drums. About two minutes. Stereo. Clean ending, no fade into noise.

| | |
|---|---|
| Filename | `UKR_Theme.mp3` |
| Container | MP3, constant bitrate, **not** variable |
| Bitrate | 192 kbps |
| Rate / channels | 44100 Hz, stereo |
| Length | 90–150 seconds, aim near 120 |
| Peak | at or under −1 dBFS. Leave headroom. Do not brick-wall the master. |

### `UKR_Score.mp3`

A shorter arrangement in the same band and the same mode. Calmer. It plays under a victory screen and must not be a copy of the theme file.

> Same band and the same rules as the theme: D Dorian, 2/4, about 76 BPM, sopilka, bandura, dulcimer, low strings, frame drum, no singer. This one is the closing cue, 25 to 35 seconds, fewer instruments, a clear final note, no fade. It shares the theme's character and it is not the same recording cut short. No trailer drums, no snare march, no balalaika.

Same file spec as the theme, except the length.

---

# JOB 4 — IN-MATCH MUSIC (make the files, they will not play yet)

A Ukraine match currently cycles the American score, because the match script has no Ukraine branch. These four tracks are the material for that branch. **New names.** Do not call any of them `USA`, `GLA`, `CHI`, or `Game_USA`.

Same musical rules as the theme. Each one is its own piece, not a remix of `UKR_Theme.mp3`. 90–140 seconds. Same MP3 spec: 192 kbps CBR, 44100 Hz, stereo, peak at or under −1 dBFS.

| File | What it is for | Paste this after the shared music rules |
|---|---|---|
| `UKR_Game_01.mp3` | Match opening, building up | Sopilka over a drone, frame drum enters late. Spare. The player is still placing buildings. |
| `UKR_Game_02.mp3` | Skirmish | Fuller band, still 2/4. Motion, not panic. |
| `UKR_Game_03.mp3` | The base is under pressure | Lower strings, shorter phrases, the drum louder. Still Dorian, still no trailer percussion. |
| `UKR_Game_04.mp3` | Late match, pushing | The widest leaps, the full band, a forward pulse. Ends on a clean cadence so it can loop from the top without a smear. |

Shared prefix, paste in front of each of those four:

> Instrumental only. No singer, no choir, no speech. Ukrainian folk band: sopilka, drymba, bandura, tsymbaly, violin, frame drum. D Dorian (D E F G A B natural C natural). 2/4 at 70 to 80 BPM, accent on beat one. Uneven phrase lengths. No balalaika, no snare march, no Hollywood trailer drums, no Soviet war-film harmony. About two minutes, stereo, clean ending.

---

# DELIVERY

## Folder

```
delivery/
  eva/          43 wav, the EvaUkr_ names
  voices/       154 wav, the short names (ukrebsea.wav and the rest)
  music/        UKR_Theme.mp3
                UKR_Score.mp3
                UKR_Game_01.mp3
                UKR_Game_02.mp3
                UKR_Game_03.mp3
                UKR_Game_04.mp3
  NOTES.md
```

## Turn Flow's video into the file the game accepts

Speech, one file at a time. This forces mono, 22050 Hz, 16-bit, uncompressed, which is the only speech format the engine plays cleanly:

```
ffmpeg -y -i INPUT.mp4 -vn -ac 1 -ar 22050 -sample_fmt s16 -c:a pcm_s16le OUT.wav
```

Then trim the head and tail so silence on either side is under 30 milliseconds. Leading silence is a delay on every click.

Music:

```
ffmpeg -y -i INPUT.mp4 -vn -ac 2 -ar 44100 -b:a 192k -c:a libmp3lame OUT.mp3
```

`-b:a 192k` is constant bitrate. Do not use a variable-bitrate quality flag. The 2003 decoder rejects variable bitrate.

## NOTES.md

One block per file:

- filename
- cast name (ANN, RIFLE, T72, …) or "music"
- the sentence, copied from this request
- tool and model
- length in seconds
- whether the sentence is said once
- anything you had to cut (a second take, a music bed, a breath at the end)

## What comes back unusable

- The sentence said twice, or extra words added.
- Ukrainian language. The withdrawn Grok lines were Ukrainian and were removed for that reason.
- An American accent.
- Music, echo, or radio static under a voice.
- A clipped waveform.
- Two casts that are one voice pitched up and down.
- A theme in 4/4, or in harmonic minor, or with a backbeat.
- A file whose name is close to the table and not identical.
- A voice that is a real, identifiable person.

## What this request does not ask for

- Building clicks. Command posts, barracks, factories and fixed guns are silent on purpose. They have no crew. Leave them silent.
- Explosions, engines, guns. Those stay the game's own effects.
- The announcer's five Ukrainian takes. Do not remake those.
- Any portrait, icon, or video to ship. Flow's picture is throwaway. Only the sound comes back.
