# UKRAINE — new Zero Hour faction: design document (v1)

Concept line (in-game flavor voice): *"They came for the country and found a war they couldn't outlast. Now the country fights back with everything it can build, borrow, or fly at you."*

Identity: **asymmetric defender** — drone swarm & deep strikes, conscripted masses, borrowed Western steel, air defense as a strategic pillar. Deliberately the weakest faction in raw air power and early heavy armor; strongest in strike depth, cheap infantry volume, and air defense.

Faction color: yellow-blue. Command Center unlock = General's Abilities (same 1★/3★/5★ GP system as other factions).

---

## BUILDINGS

| Building | Cost | Power | Notes (game-style flavor) |
|---|---|---|---|
| Command Center | $5000 | 0 | Unlocks General's Abilities. |
| Barracks | $800 | 0 | Trains all infantry. |
| Armory (War Factory equiv.) | $1500 | 0 | Trains vehicles & artillery; builds HIMARS Battery. |
| Airfield | $2000 | 0 | Trains air units. |
| Drone Workshop | $1000 | 0 | **Signature building.** Trains FPV Drone, Recon Drone; hosts drone upgrades & Deep-Strike Program. |
| Aid Depot | $600 | 0 | **Signature building.** Receives Western aid: +$150 every 45s; every 3rd delivery drops a free supply crate (random vehicle upgrade or $500). Vulnerable, must be defended. |
| Diesel Generator | $800 | 3 | Standard power. |
| Field Radar | $500 | 0 | Radar coverage; upgrade Radar Scan (scan any revealed area). |
| BMD Emplacement | $600 | 0 | Ground/air turret (equivalent of GLA Quad Cannon/USA Turret). |
| SAM Turret (Strela-10) | $800 | 0 | AA turret; strong vs aircraft & FPVs. |
| Bunker | $300 | 0 | Garrisons 5 infantry; can be mined. |
| Minefield | $400 | 0 | Lays 6 mines; kills infantry, damages light vehicles. |
| HIMARS Battery (SUPERWEAPON) | $5000 | 0 | **Ukraine superweapon.** Charges 10:00, then fires a 6-rocket salvo at any revealed map point (full map range). Each rocket: strong vs structures/logistics, medium vs units. Upgrade: Precision Warheads $2500 (+40% damage). |

Design notes:
- No second superweapon (parity: each faction has exactly one).
- HIMARS Battery differs from GLA Scud Storm (9 cheap bio scuds, medium range) and China Nuclear Missile (single massive nuke): **precision long-range salvo** — the logistics/economy-strike stereotype.
- Aid Depot = the "Western aid" systemic trait; it's income, so it's a target — attacking enemy Depots is a legit strategy against Ukraine.

## INFANTRY (Barracks)

| Unit | Cost | Role | Strengths | Weaknesses |
|---|---|---|---|---|
| Rifleman (Bohr) | $225 | basic infantry (Ranger equiv.) | cheap, can garrison, capture | weak vs vehicles |
| Sapper | $300 | MD equiv. | laser lock vs vehicles; repairs; clears mines/toxins | weak in close combat |
| Kornet Team | $300 | ATGM infantry (Tank Hunter equiv.) | one-shot kills light vehicles | very weak otherwise |
| Drone Operator (FPV Pilot) | $400 | **signature** | flies one FPV drone (suicide, ~300 damage); cheap anti-tank | pilot dies with drone; useless in a gunfight |
| Territorial Militia (wave of 5) | $300 | Red Guard equiv. | wave grows +1 every 30s; garrison fodder | individually weak; can BREAK (see desertion) |
| Pathfinder equiv.: Shteput? — **Pathfinder (Sniper)** | $600 | garrison sniper (3★ GP unlock) | one-shot kills infantry | one role only |
| Sokol (HERO) | $1500 | Burton/Kell equiv. (kinetic infiltrator) | stealth when not firing; sniper kills drivers (makes vehicles capturable); timed + remote C4; climbs cliffs | single unit, expensive |
| Vesna (SPECIAL) | $1500 | **Black Lotus equiv.** (electronic infiltrator; 3★ GP "SBU Special Training", Barracks) | stealth; disables enemy buildings (power/radar/Internet); disables enemy vehicles (Super Lotus-class); steals $300 from enemy supply structures; **Drone Jammer: destroys incoming one-way drones in range (FPVs and Liutyi) — the hard counter to drone spam** | fragile; useless in a brawl |
| Storm Volunteer | $450 | **Melnyk-only** unit | veteran from start, better weapons than militia | no wave growth; pricier |

Hero vs. Special note: Ukraine is the only faction with BOTH a kinetic hero (Sokol, Burton/Kell slot) and an economic/electronic special (Vesna, Black Lotus slot) — paying for it with no third hero-class unit and with Vesna being fragile and GP-gated.

Upgrades (Barracks): Advanced Training $1000 (+25% damage/HP); AK-47 Issue $800 (militia get rifles, +damage); Capture Training $1000 (can capture buildings); Amnesty Warrant $1500 (**Melnyk-only**, see below).

## VEHICLES (Armory)

| Unit | Cost | Role | Strengths | Weaknesses |
|---|---|---|---|---|
| UAZ Technical (DShK) | $500 | Technical equiv. | fast, cheap, garrisons 4 | paper armor |
| BMP | $700 | Humvee equiv. | garrisons 4 + cannon; fast | cannon weak vs armor |
| T-72BV Tank | $900 | Crusader equiv. | solid main battle tank | weaker than Abrams; vulnerable to Kornets |
| M1 Abrams | $1100 | Paladin-class heavy | **requires "Western Aid" upgrade** (Aid Depot, $2000); composite armor, strong gun | expensive; none of your units |
| 2S3 Akatsiya SPG | $1200 | Tomahawk equiv. | long-range shells, strong vs buildings/infantry | can't fire while moving; slow |
| HIMARS (mobile) | $1200 | mobile MLRS | 2 long-range rockets; strikes depots/logistics | only 2 shots, long reload |
| ZU-23-2 | $800 | Avenger-lite AA | fast AA gun | weak vs ground |
| MTU Recovery | $600 | Ambulance equiv. | repairs vehicles; carries 3 infantry; clears mines | unarmed |
| Kazakh Scout (UAZ-469) | $400 | scout | fast, reveals | no weapons |

Upgrades (Armory): Composite Armor $1000 (+armor); ATGM Pods $1000 (Technical/BMP gain TOW); **Western Aid $2000 at Aid Depot** (unlocks Abrams for any general **except** Hrom); Junk-Proof? no.

## AIR (Airfield) — deliberately the weakest pillar (UAF air force is the smallest branch)

| Unit | Cost | Role | Strengths | Weaknesses |
|---|---|---|---|---|
| Mi-24 Hind | $1500 | Comanche/Helix equiv. | heavy gunship; rocket pods upgrade | slow; vulnerable to SAMs |
| MiG-29 | $1600 | Stealth Fighter equiv. | air superiority; 3★ GP unlock | single role; expensive |
| An-26 Transport | $1200 | Chinook equiv. | collects supply drops; combat drop of Riflemen; can rush-drop a Technical | unarmed; prime target |

Upgrades (Airfield): Rocket Pods $1000 (Hind); Countermeasures $1000 (flares vs missiles).

## DRONES (Drone Workshop) — the faction's signature

| Unit | Cost | Role | Strengths | Weaknesses |
|---|---|---|---|---|
| FPV Drone (Rizhovik) | $400 | one-way suicide drone | swarmable; ~300 dmg vs vehicles/structures; cheap | tiny warhead; AA kills it |
| Recon Drone | $500 | stealth scout | reveals; detects stealth; 90s scan | no weapon; fragile |
| Bober (Heavy FPV) | $600 | **Hrom-only** | 25 kg warhead; anti-structure | slow to deploy |
| Liutyi (Deep-Strike Drone) | $800 | **requires Deep-Strike Program upgrade ($2500)** | launched from your Command Center; flies to ANY revealed point on map; 75 kg warhead — hits enemy economy/industry from across the map | long flight time; small for a 75 kg class; limited stockpile (max 3 in flight) |

Upgrades (Drone Workshop): FPV Warhead+ $1000 (warhead 50→75 kg); Catapult Launchers $1500 (+25% range & speed); **Deep-Strike Program $2500** (unlocks Liutyi).

## SHARED GP POOL (all 3 Ukrainian generals)
- 1★: **Reserve Call-up** (Territorial Militia built veteran); **FPV Drone** (unlocks at Workshop); **Sapper Training** (Sappers built veteran).
- 3★: **Aid Airdrop** L1/2/3 — transport plane drops supplies anywhere: $300/$500/$800 (4:00); **Airborne Drop** L1/2/3 — 5/10/15 Riflemen parachuted (4:00); **Recon Sweep** — Recon Drone reveals a large area for 45s (2:30); **Emergency Repair** L1/2/3 (4:00, as other factions).
- 5★: **HIMARS Salvo** — 6-rocket salvo anywhere, 10:00 (same as superweapon but usable without building it? NO — requires HIMARS Battery built; instead 5★ = **Patriot Grid** L1/2/3: deploy 1/2/3 temporary SAM emplacements anywhere, 60/90/120s (4:00)).

## BALANCING RULES (parity with existing 9)
1. No faction-unique superweapon class: HIMARS Battery is a salvo (between GLA Scud Storm and China Nuclear Missile in profile: more shots than nuke, less than scud storm; no bio/radiation).
2. Personal powers = pool-power equivalents (Address to Nation ≈ Frenzy; Drone Swarm ≈ Rebel Ambush; Conscription Rally ≈ Rebel Ambush; Aid Airdrop ≈ Cash Bounty; Command Reform ≈ Elite promotion; Patriot Grid ≈ Sentry Drone).
3. Deliberate deficits vs each pillar: air (2 real units vs USA's 5+), early heavy armor (Abrams behind a $2000 upgrade), no toxin/stealth-cloak system (GLA's), no nuke (China's).
4. Deliberate surplus: strike depth (Liutyi is the only unit in the game that can hit the enemy Command Center from your own base without a superweapon), air defense (Patriot = best AA), infantry volume (Melnyk), cheap swarm economy (Hrom).
5. Every surplus has a named counter: AA kills FPVs; Depots are kill targets; militia break; Liutyi has max-3 stockpile and long flight; Abrams costs upgrade + money; Patriot is expensive and slow.
