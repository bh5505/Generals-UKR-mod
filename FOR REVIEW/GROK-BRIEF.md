# UkraineMod ? Icon & Portrait Production Brief

You are producing every icon and portrait for a Ukrainian faction mod for the 2003 RTS game
"Command & Conquer Generals: Zero Hour". The game renders icons at small sizes (60?48 and
120?96 pixels) inside a dark military UI. Your images will be cut into sprite sheets and
shipped exactly as provided ? so **follow the size and format rules exactly**.

## THE DESIGN LANGUAGE (this is not negotiable ? it is the project's established style)

Study the reference SVGs embedded at the bottom of this document. They define the look:

- **Flat, geometric, stencil-style illustrations** ? not photorealistic, not painterly
- **Dark olive/khaki palette** for the subject silhouettes (military hardware tones):
  #14160f, #20241c, #3d4338, #4a5240, #59614d, #6b7a5a, #7d8a6c, #8fa476
- **One accent colour per icon**, used sparingly: #FFD500 (Ukrainian yellow), #c0392b (red),
  #0057B7 (Ukrainian blue), #9fb4d8 (steel blue)
- **Near-white detail lines**: #cfd4c4 (for cockpit glass, highlights, edge definition)
- **Dark olive background plate**: #1a1e16 or similar, NOT transparent, NOT white
- **Thick, clean silhouettes** ? the subject must be readable as a shape at 60?48 px
- **One focal element per icon** ? a drone, a tank, a radar dish, a person. Do not crowd.
- **No text, no labels, no watermarks, no borders, no frames** in the image itself

## TECHNICAL REQUIREMENTS

| What | Size | Format | Notes |
|---|---|---|---|
| Build-bar cameo | 60?48 px | PNG or TGA | landscape, will be scaled 1:1 in-game |
| Science/upgrade icon | 60?48 px | PNG or TGA | same UI slot as cameos |
| Unit portrait | 120?96 px | PNG or TGA | larger, shown in the side panel |
| General portrait | 120?96 px | PNG or TGA | hero/painted style acceptable |

- **PNG preferred.** No compression artifacts. No interlacing.
- **Opaque background** (the dark olive plate) ? do NOT use transparency; the game's UI
  draws the background itself and transparent icons look broken.
- **Pixel-perfect edges** ? no anti-aliasing blur at the silhouette boundary.
- **Deliver at exactly the stated size.** Do not upscale, do not pad.

## THE IMAGES NEEDED

Every image below is a cell in a sprite sheet. The "Used by" line tells you what the icon
represents in the game so you can draw the right subject.


## 

Sprite sheet: **** (512?512 px) -- 202 cells

- **UkrMelnykGeneral_slvr** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrMelnykGeneral_blue** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrMelnykGeneral_orng** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrHromGeneral_slvr** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrHromGeneral_blue** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrHromGeneral_orng** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrPortrait_CmdCenter** -- 120?96 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrHromPortrait192** -- 192?192 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrCB_Base** -- 799?200 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **ukr_sci_recon** -- 60?48 px, sheet pos row 0 col 0
  Used by: Ukr_Command_UpgradeStarlinkUplink
- **WatermarkUkr** -- 96?160 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **GameinfoUkr** -- 24?22 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrZelenskyPortrait** -- 48?48 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrFactionLogoPage** -- 799?599 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrMelnykPortrait192** -- 192?192 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrZelenskyPortrait192** -- 192?192 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrMelnykPortrait** -- 48?48 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrHromPortrait** -- 48?48 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrZelGeneral_slvr** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrZelGeneral_blue** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrZelGeneral_orng** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrGeneral_slvr** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrGeneral_blue** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrGeneral_orng** -- 40?40 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrCB_Logo** -- 139?109 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **Rank_PrivateUkraine** -- 160?160 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrShotP_CC** -- 120?96 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **ukr_upg2_coats** -- 60?48 px, sheet pos row 0 col 0
  Used by: Ukr_Command_UpgradeWinterCoats
- **UkrCap_cc** -- 60?48 px, sheet pos row 0 col 0
  Used by: Ukr_GLACommandCenter, Ukr_Zel_UkraineCommandCenter, Ukr_Hrom_UkraineCommandCenter
- **UkrCap_cc_P** -- 120?96 px, sheet pos row 0 col 0
  Used by: Ukr_GLACommandCenter, Ukr_Zel_UkraineCommandCenter, Ukr_Hrom_UkraineCommandCenter
- **UkrCB_Tray** -- 60?214 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrCB_TraySmall** -- 60?56 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrCB_PowerWindow** -- 392?430 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrCB_Options_I** -- 34?24 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrSAACommand** -- 60?48 px, sheet pos row 0 col 0
  Used by: Command_ConstructUkrShtab
- **UkrCB_LevelUP** -- 97?430 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **UkrShotB_CC** -- 60?48 px, sheet pos row 0 col 0
  Used by: (not referenced by any current button or object)
- **ukr_upg2_roofcages** -- 60?48 px, sheet pos row 0 col 1
  Used by: Ukr_Command_UpgradeRoofCages
- **Rank_CorporalUkraine** -- 160?160 px, sheet pos row 0 col 1
  Used by: (not referenced by any current button or object)
- **UkrSAArtillery** -- 60?48 px, sheet pos row 0 col 1
  Used by: (not referenced by any current button or object)
- **UkrShotB_Hole** -- 60?48 px, sheet pos row 0 col 1
  Used by: Ukr_GLAHoleBase, Ukr_Zel_GLAHoleBase, Ukr_Hrom_GLAHoleBase
- **UkrCB_Options** -- 34?24 px, sheet pos row 0 col 1
  Used by: (not referenced by any current button or object)
- **ukr_sci_repair** -- 60?48 px, sheet pos row 0 col 1
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Saper** -- 120?96 px, sheet pos row 0 col 1
  Used by: (not referenced by any current button or object)
- **UkrCap_aid_P** -- 120?96 px, sheet pos row 0 col 1
  Used by: Ukr_GLASupplyStash
- **UkrShotP_Hole** -- 120?96 px, sheet pos row 0 col 1
  Used by: Ukr_GLAHoleBase, Ukr_Zel_GLAHoleBase, Ukr_Hrom_GLAHoleBase
- **UkrCap_aid** -- 60?48 px, sheet pos row 0 col 1
  Used by: Ukr_GLASupplyStash
- **ukr_upg2_netpaint** -- 60?48 px, sheet pos row 0 col 2
  Used by: Ukr_Command_UpgradeNetPaint
- **UkrPortrait_Strilets** -- 120?96 px, sheet pos row 0 col 2
  Used by: Ukr_GLAInfantryRebel, Ukr_Command_PurchaseScienceTerritorialDefence
- **UkrCap_kazarma** -- 60?48 px, sheet pos row 0 col 2
  Used by: Ukr_GLABarracks, Ukr_Melnik_GLABarracks
- **UkrCap_kazarma_P** -- 120?96 px, sheet pos row 0 col 2
  Used by: Ukr_GLABarracks, Ukr_Melnik_GLABarracks
- **ukr_sci_fpv** -- 60?48 px, sheet pos row 0 col 2
  Used by: (not referenced by any current button or object)
- **Rank_SergeantUkraine** -- 160?160 px, sheet pos row 0 col 2
  Used by: (not referenced by any current button or object)
- **UkrSABattleDrone** -- 60?48 px, sheet pos row 0 col 2
  Used by: (not referenced by any current button or object)
- **UkrCB_Options_H** -- 34?24 px, sheet pos row 0 col 3
  Used by: (not referenced by any current button or object)
- **Rank_LieutenantUkraine** -- 160?160 px, sheet pos row 0 col 3
  Used by: (not referenced by any current button or object)
- **UkrCap_saper** -- 60?48 px, sheet pos row 0 col 3
  Used by: Ukr_GLAInfantryWorker, Ukr_Zel_GLAInfantryWorker, Ukr_Hrom_GLAInfantryWorker
- **ukr_sci_territorial** -- 60?48 px, sheet pos row 0 col 3
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Hranatometnyk** -- 120?96 px, sheet pos row 0 col 3
  Used by: Ukr_GLAInfantryRPGTrooper
- **UkrSARadarUpgrade** -- 60?48 px, sheet pos row 0 col 3
  Used by: Ukr_Command_UpgradeUkrRadar
- **UkrCap_saper_P** -- 120?96 px, sheet pos row 0 col 3
  Used by: Ukr_GLAInfantryWorker, Ukr_Zel_GLAInfantryWorker, Ukr_Hrom_GLAInfantryWorker
- **ukr_upg2_vehiclecages** -- 60?48 px, sheet pos row 0 col 3
  Used by: Ukr_Command_UpgradeVehicleCages
- **UkrPortrait_Pidryvnyk** -- 120?96 px, sheet pos row 0 col 4
  Used by: Ukr_GLAInfantryTerrorist
- **ukr_sci_salvage** -- 60?48 px, sheet pos row 0 col 4
  Used by: (not referenced by any current button or object)
- **UkrSAScout** -- 60?48 px, sheet pos row 0 col 4
  Used by: Command_ConstructUkrBober
- **Rank_CaptainUkraine** -- 160?160 px, sheet pos row 0 col 5
  Used by: (not referenced by any current button or object)
- **ukr_sci_motorpool** -- 60?48 px, sheet pos row 0 col 5
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Diversant** -- 120?96 px, sheet pos row 0 col 5
  Used by: Ukr_GLAInfantrySaboteur
- **UkrCB_Options_P** -- 34?24 px, sheet pos row 0 col 5
  Used by: (not referenced by any current button or object)
- **UkrSASpGunship** -- 60?48 px, sheet pos row 0 col 5
  Used by: (not referenced by any current button or object)
- **ukr_sci_relay** -- 60?48 px, sheet pos row 0 col 6
  Used by: 
- **UkrSNBLKLotus2** -- 60?48 px, sheet pos row 0 col 6
  Used by: (not referenced by any current button or object)
- **UkrPortrait_TrophyTeam** -- 120?96 px, sheet pos row 0 col 6
  Used by: Ukr_GLAInfantryHijacker, Ukr_Command_PurchaseScienceSalvage
- **UkrCB_Chat_I** -- 34?24 px, sheet pos row 0 col 7
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Volunteer** -- 120?96 px, sheet pos row 0 col 7
  Used by: Ukr_StormVolunteer
- **UkrSNInferno** -- 60?48 px, sheet pos row 0 col 7
  Used by: (not referenced by any current button or object)
- **ukr_sci_fibre** -- 60?48 px, sheet pos row 0 col 7
  Used by: (not referenced by any current button or object)
- **UkrCB_Chat** -- 34?24 px, sheet pos row 0 col 9
  Used by: (not referenced by any current button or object)
- **UkrCB_Chat_H** -- 34?24 px, sheet pos row 0 col 11
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Mobilisation** -- 120?96 px, sheet pos row 1 col 0
  Used by: Ukr_GLAInfantryAngryMob
- **ukr_sci_artillery** -- 60?48 px, sheet pos row 1 col 0
  Used by: 
- **Rank_MajorUkraine** -- 160?160 px, sheet pos row 1 col 0
  Used by: (not referenced by any current button or object)
- **UkrSNMig** -- 60?48 px, sheet pos row 1 col 0
  Used by: Command_ConstructUkrMiG
- **UkrCB_Chat_P** -- 34?24 px, sheet pos row 1 col 0
  Used by: (not referenced by any current button or object)
- **UkrSSAnthraxBomb** -- 60?48 px, sheet pos row 1 col 1
  Used by: (not referenced by any current button or object)
- **Rank_ColonelUkraine** -- 160?160 px, sheet pos row 1 col 1
  Used by: (not referenced by any current button or object)
- **UkrCB_Beacon_I** -- 34?24 px, sheet pos row 1 col 1
  Used by: (not referenced by any current button or object)
- **ukr_sci_spg** -- 60?48 px, sheet pos row 1 col 1
  Used by: 
- **UkrPortrait_Sokol** -- 120?96 px, sheet pos row 1 col 1
  Used by: Ukr_Sokol
- **UkrSSAPShells** -- 60?48 px, sheet pos row 1 col 2
  Used by: (not referenced by any current button or object)
- **ukr_sci_ammo** -- 60?48 px, sheet pos row 1 col 2
  Used by: (not referenced by any current button or object)
- **Rank_GeneralUkraine** -- 160?160 px, sheet pos row 1 col 2
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Vesna** -- 120?96 px, sheet pos row 1 col 2
  Used by: Ukr_Vesna
- **UkrPortrait_IglaPost** -- 120?96 px, sheet pos row 1 col 3
  Used by: Ukr_GLAStingerSite
- **UkrSSCompositeArmor** -- 60?48 px, sheet pos row 1 col 3
  Used by: (not referenced by any current button or object)
- **UkrCB_Beacon** -- 34?24 px, sheet pos row 1 col 3
  Used by: (not referenced by any current button or object)
- **Rank_BrigadierUkraine** -- 160?160 px, sheet pos row 1 col 3
  Used by: (not referenced by any current button or object)
- **ukr_sci_armour** -- 60?48 px, sheet pos row 1 col 3
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Himars** -- 120?96 px, sheet pos row 1 col 4
  Used by: Ukr_HimarsBattery, Ukr_Command_PurchaseScienceHimars
- **UkrSSEMP** -- 60?48 px, sheet pos row 1 col 4
  Used by: (not referenced by any current button or object)
- **ukr_sci_ew** -- 60?48 px, sheet pos row 1 col 4
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Barracks** -- 120?96 px, sheet pos row 1 col 5
  Used by: Command_ConstructUkrMelnikBarracks
- **UkrSSHideBomb** -- 69?48 px, sheet pos row 1 col 5
  Used by: (not referenced by any current button or object)
- **UkrSSGLAAmbush** -- 60?48 px, sheet pos row 1 col 5
  Used by: Command_UkrDroneSwarm, Command_UkrDroneSwarmFromShortcut
- **Rank_CommanderUkraine** -- 160?160 px, sheet pos row 1 col 5
  Used by: (not referenced by any current button or object)
- **UkrCB_Beacon_H** -- 34?24 px, sheet pos row 1 col 5
  Used by: (not referenced by any current button or object)
- **ukr_sci_counterbattery** -- 60?48 px, sheet pos row 1 col 5
  Used by: (not referenced by any current button or object)
- **UkrCB_ExpBar** -- 21?107 px, sheet pos row 1 col 5
  Used by: (not referenced by any current button or object)
- **UkrPortrait_ArmourPlant** -- 120?96 px, sheet pos row 1 col 6
  Used by: Ukr_GLAArmsDealer, Ukr_Zel_GLAArmsDealer, Ukr_Hrom_GLAArmsDealer
- **ukr_sci_repair1** -- 60?48 px, sheet pos row 1 col 6
  Used by: (not referenced by any current button or object)
- **UkrCB_Beacon_P** -- 34?24 px, sheet pos row 1 col 7
  Used by: (not referenced by any current button or object)
- **UkrSSJunkRepair** -- 60?48 px, sheet pos row 1 col 7
  Used by: (not referenced by any current button or object)
- **ukr_sci_repair2** -- 60?48 px, sheet pos row 1 col 7
  Used by: (not referenced by any current button or object)
- **UkrPortrait_AidDepot** -- 120?96 px, sheet pos row 1 col 7
  Used by: Ukr_Command_PurchaseScienceSustainment1, Ukr_Command_PurchaseScienceSustainment2, Ukr_Command_PurchaseScienceSustainment3
- **UkrCB_Worker_E** -- 34?25 px, sheet pos row 1 col 9
  Used by: (not referenced by any current button or object)
- **UkrCB_Worker_H** -- 34?25 px, sheet pos row 1 col 11
  Used by: (not referenced by any current button or object)
- **UkrCB_Worker_P** -- 34?25 px, sheet pos row 2 col 0
  Used by: (not referenced by any current button or object)
- **ukr_sci_repair3** -- 60?48 px, sheet pos row 2 col 0
  Used by: (not referenced by any current button or object)
- **UkrSSMigArmor** -- 60?48 px, sheet pos row 2 col 0
  Used by: (not referenced by any current button or object)
- **UkrPortrait_VolunteerCentre** -- 120?96 px, sheet pos row 2 col 0
  Used by: Ukr_GLABlackMarket
- **UkrSSRadarVanScan** -- 60?48 px, sheet pos row 2 col 1
  Used by: (not referenced by any current button or object)
- **ukr_sci_himars** -- 60?48 px, sheet pos row 2 col 1
  Used by: Ukr_Command_UpgradeHimarsDelivery
- **UkrCB_Worker_I** -- 34?25 px, sheet pos row 2 col 1
  Used by: (not referenced by any current button or object)
- **UkrPortrait_OfficersHouse** -- 120?96 px, sheet pos row 2 col 1
  Used by: Ukr_GLAPalace
- **UkrCB_General** -- 65?29 px, sheet pos row 2 col 2
  Used by: (not referenced by any current button or object)
- **ukr_sci_air** -- 60?48 px, sheet pos row 2 col 2
  Used by: Ukr_Command_UpgradeF16Approval
- **UkrSSRepair** -- 60?48 px, sheet pos row 2 col 2
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Pidpillia** -- 120?96 px, sheet pos row 2 col 2
  Used by: Ukr_GLATunnelNetwork
- **UkrCB_General_H** -- 65?29 px, sheet pos row 2 col 3
  Used by: (not referenced by any current button or object)
- **UkrPortrait_ControlledMine** -- 120?96 px, sheet pos row 2 col 3
  Used by: Ukr_GLADemoTrap, Ukr_Minefield, Command_ConstructUkrMinefield
- **UkrSSScudStorm** -- 60?48 px, sheet pos row 2 col 3
  Used by: (not referenced by any current button or object)
- **ukr_sci_deep2** -- 60?48 px, sheet pos row 2 col 3
  Used by: 
- **UkrCB_General_P** -- 65?29 px, sheet pos row 2 col 4
  Used by: (not referenced by any current button or object)
- **UkrSSSpySat** -- 60?48 px, sheet pos row 2 col 4
  Used by: (not referenced by any current button or object)
- **ukr_sci_mobilise** -- 60?48 px, sheet pos row 2 col 4
  Used by: 
- **UkrPortrait_Airfield** -- 120?96 px, sheet pos row 2 col 4
  Used by: Ukr_Airfield
- **UkrSUAngryMob** -- 60?48 px, sheet pos row 2 col 5
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Patriot** -- 120?96 px, sheet pos row 2 col 5
  Used by: Ukr_PatriotBattery
- **UkrCB_General_I** -- 65?29 px, sheet pos row 2 col 5
  Used by: (not referenced by any current button or object)
- **ukr_upg_salvage** -- 60?48 px, sheet pos row 2 col 5
  Used by: Ukr_Command_UpgradeSalvage
- **ukr_upg_ap** -- 60?48 px, sheet pos row 2 col 6
  Used by: Ukr_Command_UpgradeAPShells
- **UkrPortrait_Shtab** -- 120?96 px, sheet pos row 2 col 6
  Used by: Ukr_Shtab, Ukr_Command_PurchaseScienceEW
- **UkrSUArmsDealer** -- 60?48 px, sheet pos row 2 col 6
  Used by: (not referenced by any current button or object)
- **UkrPortrait_T72** -- 120?96 px, sheet pos row 2 col 7
  Used by: Ukr_GATankScorpion, Ukr_GAVehicleInflatableT72, Ukr_Command_PurchaseScienceAmmo
- **UkrSUBarracks** -- 60?48 px, sheet pos row 2 col 7
  Used by: (not referenced by any current button or object)
- **ukr_upg_armour** -- 60?48 px, sheet pos row 2 col 7
  Used by: Ukr_Command_UpgradeReactiveArmour, Ukr_Command_UpgradeCompositeArmour
- **UkrCB_UAttack_I** -- 22?24 px, sheet pos row 2 col 17
  Used by: (not referenced by any current button or object)
- **UkrPortrait_TrophyTank** -- 120?96 px, sheet pos row 3 col 0
  Used by: Ukr_GATankMarauder, Ukr_Command_PurchaseScienceArmour
- **UkrCB_UAttack_H** -- 22?24 px, sheet pos row 3 col 0
  Used by: (not referenced by any current button or object)
- **ukr_upg_cbt** -- 60?48 px, sheet pos row 3 col 0
  Used by: Ukr_Command_UpgradeCounterBattery
- **UkrSUBlackMarket** -- 60?48 px, sheet pos row 3 col 0
  Used by: (not referenced by any current button or object)
- **ukr_upg_fibre** -- 60?48 px, sheet pos row 3 col 1
  Used by: Ukr_Command_UpgradeFibreOptic
- **UkrPortrait_Pickup** -- 120?96 px, sheet pos row 3 col 1
  Used by: Ukr_GAVehicleTechnical
- **UkrSUBombTruck** -- 60?48 px, sheet pos row 3 col 1
  Used by: (not referenced by any current button or object)
- **ukr_upg_mig** -- 60?48 px, sheet pos row 3 col 2
  Used by: Ukr_AmericaJetF16, Ukr_Command_UpgradeMiGArmour, Ukr_Command_ConstructUkrF16
- **UkrCB_UAttack_P** -- 22?24 px, sheet pos row 3 col 2
  Used by: (not referenced by any current button or object)
- **UkrCB_MinMax** -- 59?26 px, sheet pos row 3 col 2
  Used by: (not referenced by any current button or object)
- **UkrSUGPS01** -- 60?48 px, sheet pos row 3 col 2
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Shilka** -- 120?96 px, sheet pos row 3 col 2
  Used by: Ukr_GAVehicleQuadCannon, Ukr_Command_PurchaseScienceCounterBattery
- **UkrCB_MinMax_H** -- 59?26 px, sheet pos row 3 col 3
  Used by: (not referenced by any current button or object)
- **UkrSUHeadquarters** -- 60?48 px, sheet pos row 3 col 3
  Used by: (not referenced by any current button or object)
- **ukr_act_repair** -- 60?48 px, sheet pos row 3 col 3
  Used by: Ukr_Command_FieldRepair, Ukr_Command_FieldRepairFromShortcut
- **UkrPortrait_DemolitionTruck** -- 120?96 px, sheet pos row 3 col 3
  Used by: Ukr_GAVehicleBombTruck
- **UkrPortrait_HimarsMobile** -- 120?96 px, sheet pos row 3 col 4
  Used by: Ukr_GAVehicleHimarsTruck, Ukr_GAVehicleInflatableHimars
- **ukr_unit_recon** -- 60?48 px, sheet pos row 3 col 4
  Used by: Ukr_Command_ConstructUkrSpyDrone
- **UkrSUHijacker** -- 60?48 px, sheet pos row 3 col 4
  Used by: (not referenced by any current button or object)
- **UkrCB_MinMax_P** -- 59?26 px, sheet pos row 3 col 4
  Used by: (not referenced by any current button or object)
- **ukr_unit_fpv** -- 60?48 px, sheet pos row 3 col 5
  Used by: Ukr_Command_ConstructUkrFPVDrone
- **UkrCB_TglUp_In** -- 59?26 px, sheet pos row 3 col 5
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Abrams** -- 120?96 px, sheet pos row 3 col 5
  Used by: Ukr_AmericaTankAbrams
- **UkrSUJermanKell1** -- 60?48 px, sheet pos row 3 col 5
  Used by: Command_ConstructUkrSokol
- **UkrCB_TglUp_On** -- 59?26 px, sheet pos row 3 col 6
  Used by: (not referenced by any current button or object)
- **UkrPortrait_T64** -- 120?96 px, sheet pos row 3 col 6
  Used by: Ukr_Command_PurchaseScienceMotorPool
- **UkrSUMarauder** -- 60?48 px, sheet pos row 3 col 6
  Used by: (not referenced by any current button or object)
- **UkrPortrait_MiG** -- 120?96 px, sheet pos row 3 col 7
  Used by: Ukr_ChinaJetMIG, Ukr_AmericaJetF16, Ukr_Command_PurchaseScienceAir
- **UkrSUPalace** -- 60?48 px, sheet pos row 3 col 7
  Used by: (not referenced by any current button or object)
- **UkrPortrait_FPV** -- 120?96 px, sheet pos row 4 col 0
  Used by: Ukr_FPVDrone, Ukr_Command_PurchaseScienceDrone1, Ukr_Command_PurchaseScienceDrone3
- **UkrCB_TglUp_Push** -- 59?26 px, sheet pos row 4 col 0
  Used by: (not referenced by any current button or object)
- **UkrSUQuadCannon** -- 60?48 px, sheet pos row 4 col 0
  Used by: (not referenced by any current button or object)
- **UkrSURebel** -- 60?48 px, sheet pos row 4 col 1
  Used by: Command_ConstructUkrVolunteer
- **UkrCB_EmptyFrame** -- 55?47 px, sheet pos row 4 col 1
  Used by: (not referenced by any current button or object)
- **UkrCB_TglDn_In** -- 59?26 px, sheet pos row 4 col 1
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Bober** -- 120?96 px, sheet pos row 4 col 1
  Used by: Ukr_Bober
- **UkrCB_TglDn_On** -- 59?26 px, sheet pos row 4 col 2
  Used by: (not referenced by any current button or object)
- **UkrPortrait_ReconDrone** -- 120?96 px, sheet pos row 4 col 2
  Used by: Ukr_SpyDrone, Ukr_Command_PurchaseScienceRecon
- **UkrSURPG** -- 60?48 px, sheet pos row 4 col 2
  Used by: (not referenced by any current button or object)
- **UkrSUSaboteur** -- 60?48 px, sheet pos row 4 col 3
  Used by: (not referenced by any current button or object)
- **UkrPortrait_Liutyi** -- 120?96 px, sheet pos row 4 col 3
  Used by: Ukr_Liutyi, Command_PurchaseScienceUkrDeepStrike
- **UkrCB_TglDn_Push** -- 59?26 px, sheet pos row 4 col 3
  Used by: (not referenced by any current button or object)
- **UkrSUScorpion** -- 60?48 px, sheet pos row 4 col 4
  Used by: (not referenced by any current button or object)
- **UkrSUInflatableT72** -- 60?48 px, sheet pos row 4 col 4
  Used by: (not referenced by any current button or object)
- **UkrPortrait_RebuildSite** -- 120?96 px, sheet pos row 4 col 4
  Used by: Ukr_DragonTeeth, Command_ConstructUkrDragonTeeth
- **UkrSUInflatableHimars** -- 60?48 px, sheet pos row 4 col 5
  Used by: (not referenced by any current button or object)
- **UkrSUScudLauncher** -- 60?48 px, sheet pos row 4 col 5
  Used by: (not referenced by any current button or object)
- **UkrSUScudStorm** -- 60?48 px, sheet pos row 4 col 6
  Used by: (not referenced by any current button or object)
- **UkrSUStinger** -- 60?48 px, sheet pos row 4 col 7
  Used by: (not referenced by any current button or object)
- **UkrSUSupplyCenter** -- 60?48 px, sheet pos row 5 col 0
  Used by: (not referenced by any current button or object)
- **UkrSUTechnical** -- 60?48 px, sheet pos row 5 col 1
  Used by: (not referenced by any current button or object)
- **UkrSUTerrorist** -- 60?48 px, sheet pos row 5 col 2
  Used by: (not referenced by any current button or object)
- **UkrSUTunnel** -- 60?48 px, sheet pos row 5 col 3
  Used by: (not referenced by any current button or object)
- **UkrSUWorker** -- 60?48 px, sheet pos row 5 col 4
  Used by: (not referenced by any current button or object)
- **UkrCB_Queue** -- 54?16 px, sheet pos row 11 col 0
  Used by: (not referenced by any current button or object)

## SUBJECT GUIDE (what each category represents)

- **Cameos prefixed `UkrSU`/`UkrSA`/`UkrSN`/`UkrSS`**: these are building and unit icons.
  The name after the prefix tells you the subject (e.g. `UkrSUBarracks` = barracks building,
  `UkrSUScorpion` = T-72 tank, `UkrSUWorker` = combat engineer).
- **`ukr_sci_*`**: science/purchase icons. The suffix tells you the subject:
  `recon` = aerial drone, `salvage` = mechanics/wrecking, `motorpool` = vehicle factory,
  `fpv` = small quadcopter drone, `fibre` = fibre-optic cable, `ammo` = ammunition,
  `armour` = body armour, `ew` = electronic warfare antenna, `counterbattery` = anti-artillery,
  `repair` = wrench/repair, `himars` = rocket artillery, `air` = fighter jet,
  `territorial` = militia soldier, `relay` = radio relay, `spg` = self-propelled gun,
  `deep2`/`deepstrike` = long-range strike drone, `mobilise` = mobilisation order.
- **`ukr_upg_*` / `ukr_upg2_*`**: upgrade icons. `ap` = anti-armour rounds, `armour` = body
  armour, `cbt` = counter-battery, `fibre` = fibre-optic, `mig` = fighter jet, `salvage` = salvage,
  `coats` = winter coat, `netpaint` = camouflage net, `roofcages` = welded roof cage, `cages` = slat cage.
- **`UkrPortrait_*`**: unit portraits at 120?96. The suffix names the unit
  (e.g. `UkrPortrait_Strilets` = rifleman, `UkrPortrait_T72` = T-72 tank crew).

## REFERENCE SVGs (the exact files the user approved)

These are embedded as raw SVG source. Render them mentally ? they ARE the target style.
If your output does not look like a sibling of these, it will be rejected.

### Reference: portrait-zelenskyy
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 380" font-family="Arial Narrow, Arial, sans-serif">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#20241c"/><stop offset="1" stop-color="#12140e"/>
    </linearGradient>
    <clipPath id="frame"><rect x="8" y="8" width="284" height="364" rx="6"/></clipPath>
  </defs>
  <rect width="300" height="380" fill="#0d0f0a"/>
  <rect x="8" y="8" width="284" height="364" rx="6" fill="url(#bg)"/>
  <g clip-path="url(#frame)">
    <rect x="8" y="8" width="284" height="14" fill="#0057B7"/>
    <rect x="8" y="22" width="284" height="14" fill="#FFD500"/>
    <!-- subtle map grid -->
    <g stroke="#2c3325" stroke-width="1">
      <path d="M8 90 H292 M8 150 H292 M8 210 H292 M8 270 H292 M60 36 V372 M120 36 V372 M180 36 V372 M240 36 V372"/>
    </g>
    <!-- figure: dark suit, white shirt, blue tie -->
    <g>
      <!-- shoulders/suit -->
      <path d="M42 372 L42 330 Q42 300 74 292 L118 276 L182 276 L226 292 Q258 300 258 330 L258 372 Z" fill="#2b2f33"/>
      <path d="M150 276 L120 300 L150 372 L180 300 Z" fill="#e8e6df"/>
      <!-- tie -->
      <path d="M150 292 L141 300 L147 344 L150 352 L153 344 L159 300 Z" fill="#0057B7"/>
      <path d="M144 288 L150 292 L156 288 L150 282 Z" fill="#004394"/>
      <!-- neck -->
      <path d="M138 262 L162 262 L160 284 L140 284 Z" fill="#d9b48f"/>
      <!-- head -->
      <ellipse cx="150" cy="222" rx="34" ry="42" fill="#e2bd97"/>
      <!-- hair (short, dark) -->
      <path d="M116 214 Q114 178 150 172 Q186 178 184 214 Q184 196 172 192 Q176 200 170 196 Q160 188 150 188 Q138 188 130 196 Q124 200 128 192 Q116 196 116 214 Z" fill="#3a2f26"/>
      <!-- beard (short) -->
      <path d="M120 232 Q124 262 150 264 Q176 262 180 232 Q176 252 150 254 Q124 252 120 232 Z" fill="#4a3c2e"/>
      <!-- brows -->
      <path d="M128 212 L142 209 M158 209 L172 212" stroke="#3a2f26" stroke-width="3" stroke-linecap="round"/>
      <!-- eyes -->
      <circle cx="136" cy="220" r="2.6" fill="#26211c"/><circle cx="164" cy="220" r="2.6" fill="#26211c"/>
      <!-- nose + mouth -->
      <path d="M150 222 L148 236 L154 236" fill="none" stroke="#c49a72" stroke-width="2"/>
      <path d="M140 246 Q150 250 160 246" fill="none" stroke="#a0714e" stroke-width="2.5" stroke-linecap="round"/>
      <!-- ear -->
      <path d="M116 222 q-6 4 0 10" fill="none" stroke="#c49a72" stroke-width="2"/>
    </g>
    <!-- stencil crosshair marks (Generals selection-screen flavor) -->
    <g stroke="#8fa476" stroke-width="2" fill="none" opacity="0.85">
      <path d="M24 60 h16 M32 52 v16"/><path d="M260 60 h16 M268 52 v16"/>
      <path d="M24 320 h16 M32 312 v16"/><path d="M260 320 h16 M268 312 v16"/>
    </g>
    <!-- data strip -->
    <rect x="8" y="330" width="284" height="42" fill="#14160f" opacity="0.92"/>
    <text x="22" y="349" font-size="17" font-weight="bold" letter-spacing="2" fill="#FFD500">"VOLODYMYR" ZELENSKYY</text>
    <text x="22" y="365" font-size="10.5" letter-spacing="1.5" fill="#cfd4c4">THE COMMANDER — AIR DEFENSE / WAR ECONOMY</text>
    <!-- rank bar -->
    <rect x="228" y="338" width="50" height="26" fill="#1c1f18" stroke="#c9a227" stroke-width="1.5"/>
    <g fill="#c9a227">
      <path d="M241 351 l2.4 4.8 5.2 .8 -3.8 3.7 .9 5.2 -4.7 -2.5 -4.7 2.5 .9 -5.2 -3.8 -3.7 5.2 -.8 Z"/>
      <path d="M271 351 l2.4 4.8 5.2 .8 -3.8 3.7 .9 5.2 -4.7 -2.5 -4.7 2.5 .9 -5.2 -3.8 -3.7 5.2 -.8 Z"/>
    </g>
  </g>
  <rect x="8" y="8" width="284" height="364" rx="6" fill="none" stroke="#c9a227" stroke-width="2.5"/>
</svg>
```

### Reference: ukraine-emblem
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 240" font-family="Arial Narrow, Arial, sans-serif">
  <defs>
    <clipPath id="circ"><circle cx="120" cy="120" r="104"/></clipPath>
    <linearGradient id="steel" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#3a4034"/><stop offset="1" stop-color="#22261e"/>
    </linearGradient>
  </defs>
  <circle cx="120" cy="120" r="112" fill="#14160f"/>
  <circle cx="120" cy="120" r="104" fill="url(#steel)"/>
  <g clip-path="url(#circ)">
    <rect x="16" y="16" width="208" height="104" fill="#0057B7"/>
    <rect x="16" y="120" width="208" height="104" fill="#FFD500"/>
  </g>
  <circle cx="120" cy="120" r="97" fill="none" stroke="#0d0f0a" stroke-width="3"/>
  <circle cx="120" cy="120" r="70" fill="#1c1f18" stroke="#c9a227" stroke-width="2.5"/>
  <!-- five-pointed star -->
  <path d="M120 62 L132.9 95.2 L167.6 95.9 L139.7 116.8 L149.9 149.9 L120 130 L90.1 149.9 L100.3 116.8 L72.4 95.9 L107.1 95.2 Z" fill="#FFD500" stroke="#0d0f0a" stroke-width="2"/>
  <!-- crossed drone + rifle silhouette behind star -->
  <g stroke="#9fb4d8" stroke-width="3" fill="none" opacity="0.9">
    <path d="M78 160 L162 96 M78 96 L162 160"/>
  </g>
  <g fill="#9fb4d8" opacity="0.9">
    <circle cx="78" cy="160" r="4"/><circle cx="162" cy="160" r="4"/>
    <circle cx="78" cy="96" r="4"/><circle cx="162" cy="96" r="4"/>
  </g>
  <text x="120" y="200" text-anchor="middle" font-size="26" font-weight="bold" letter-spacing="6" fill="#FFD500">UAF</text>
  <text x="120" y="221" text-anchor="middle" font-size="11" letter-spacing="3" fill="#cfd4c4">UKRAINE</text>
  <!-- rank stars -->
  <g fill="#c9a227">
    <path d="M96 214 l3 6 6.5 1 -4.7 4.6 1.1 6.5 -5.9 -3.1 -5.9 3.1 1.1 -6.5 -4.7 -4.6 6.5 -1 Z"/>
    <path d="M120 210 l3 6 6.5 1 -4.7 4.6 1.1 6.5 -5.9 -3.1 -5.9 3.1 1.1 -6.5 -4.7 -4.6 6.5 -1 Z"/>
    <path d="M144 214 l3 6 6.5 1 -4.7 4.6 1.1 6.5 -5.9 -3.1 -5.9 3.1 1.1 -6.5 -4.7 -4.6 6.5 -1 Z"/>
  </g>
  <circle cx="120" cy="120" r="104" fill="none" stroke="#c9a227" stroke-width="4"/>
  <circle cx="120" cy="120" r="112" fill="none" stroke="#0d0f0a" stroke-width="2"/>
</svg>
```

### Reference: unit-fpv
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" font-family="Arial Narrow, Arial, sans-serif">
  <rect width="96" height="96" fill="#14160f"/>
  <rect x="1.5" y="1.5" width="93" height="93" fill="none" stroke="#4a5240" stroke-width="2"/>
  <path d="M14 12 h8 M18 8 v8 M74 12 h8 M78 8 v8 M14 84 h8 M18 80 v8 M74 84 h8 M78 80 v8" stroke="#8fa476" stroke-width="2"/>
  <!-- FPV quad frame -->
  <g stroke="#3d4338" stroke-width="4">
    <path d="M30 34 L48 48 L66 34 M30 62 L48 48 L66 62"/>
  </g>
  <g fill="#59614d" stroke="#20241c" stroke-width="1.5">
    <rect x="20" y="26" width="20" height="16" rx="4" transform="rotate(45 30 34)"/>
    <rect x="56" y="26" width="20" height="16" rx="4" transform="rotate(45 66 34)"/>
    <rect x="20" y="54" width="20" height="16" rx="4" transform="rotate(-45 30 62)"/>
    <rect x="56" y="54" width="20" height="16" rx="4" transform="rotate(-45 66 62)"/>
  </g>
  <circle cx="30" cy="34" r="10" fill="none" stroke="#7d8a6c" stroke-width="2" stroke-dasharray="4 3"/>
  <circle cx="66" cy="34" r="10" fill="none" stroke="#7d8a6c" stroke-width="2" stroke-dasharray="4 3"/>
  <circle cx="30" cy="62" r="10" fill="none" stroke="#7d8a6c" stroke-width="2" stroke-dasharray="4 3"/>
  <circle cx="66" cy="62" r="10" fill="none" stroke="#7d8a6c" stroke-width="2" stroke-dasharray="4 3"/>
  <!-- body + camera + warhead -->
  <rect x="40" y="42" width="16" height="12" rx="3" fill="#FFD500" stroke="#20241c" stroke-width="1.5"/>
  <circle cx="48" cy="48" r="3" fill="#20241c"/>
  <path d="M44 54 L52 54 L50 62 L46 62 Z" fill="#c0392b" stroke="#20241c" stroke-width="1.2"/>
  <text x="48" y="80" text-anchor="middle" font-size="8" letter-spacing="1" fill="#cfd4c4">FPV "RIZHOVIK"</text>
</svg>
```

### Reference: unit-liutyi
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" font-family="Arial Narrow, Arial, sans-serif">
  <rect width="96" height="96" fill="#14160f"/>
  <rect x="1.5" y="1.5" width="93" height="93" fill="none" stroke="#4a5240" stroke-width="2"/>
  <path d="M14 12 h8 M18 8 v8 M74 12 h8 M78 8 v8 M14 84 h8 M18 80 v8 M74 84 h8 M78 80 v8" stroke="#8fa476" stroke-width="2"/>
  <!-- long-range strike drone: long fuselage, mid wing, single prop -->
  <g>
    <!-- speed lines -->
    <g stroke="#7d8a6c" stroke-width="1.5" opacity="0.7">
      <path d="M10 38 h14 M8 44 h12 M10 50 h14"/>
    </g>
    <!-- wing -->
    <path d="M38 44 L58 26 L62 26 L46 44 Z" fill="#5d6b4e" stroke="#20241c" stroke-width="1.5"/>
    <path d="M38 50 L58 68 L62 68 L46 50 Z" fill="#4a5240" stroke="#20241c" stroke-width="1.5"/>
    <!-- fuselage -->
    <path d="M30 42 L78 42 Q86 42 88 46 Q86 50 78 50 L30 50 Q24 50 24 46 Q24 42 30 42 Z" fill="#6b7a5a" stroke="#20241c" stroke-width="1.5"/>
    <!-- nose + camera -->
    <circle cx="85" cy="46" r="2.6" fill="#20241c"/>
    <!-- prop at tail -->
    <rect x="20" y="36" width="3" height="20" fill="#3d4338" stroke="#20241c" stroke-width="1"/>
    <circle cx="21.5" cy="46" r="7" fill="none" stroke="#8fa476" stroke-width="1.5" stroke-dasharray="3 2.5"/>
    <!-- warhead belly -->
    <path d="M52 50 L68 50 L66 58 L54 58 Z" fill="#c0392b" stroke="#20241c" stroke-width="1.2"/>
    <!-- markings -->
    <rect x="40" y="44.5" width="10" height="3" fill="#FFD500"/>
  </g>
  <text x="48" y="80" text-anchor="middle" font-size="8" letter-spacing="1" fill="#cfd4c4">LIUTYI DEEP-STRIKE</text>
  <text x="48" y="89" text-anchor="middle" font-size="6.5" letter-spacing="1" fill="#8a917c">RANGE 3,000 KM</text>
</svg>
```

### Reference: unit-militia
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" font-family="Arial Narrow, Arial, sans-serif">
  <rect width="96" height="96" fill="#14160f"/>
  <rect x="1.5" y="1.5" width="93" height="93" fill="none" stroke="#4a5240" stroke-width="2"/>
  <path d="M14 12 h8 M18 8 v8 M74 12 h8 M78 8 v8 M14 84 h8 M18 80 v8 M74 84 h8 M78 80 v8" stroke="#8fa476" stroke-width="2"/>
  <!-- three conscript silhouettes, center front -->
  <g fill="#59614d" stroke="#20241c" stroke-width="1.3">
    <g transform="translate(24 30) scale(0.82)">
      <circle cx="0" cy="6" r="7"/>
      <path d="M-11 42 Q-11 16 0 14 Q11 16 11 42 Z"/>
      <path d="M-4 42 L-5 60 L1 60 L2 46 L7 46 L6 60 L12 60 L13 42" fill="#4a5240"/>
    </g>
    <g transform="translate(72 30) scale(0.82)">
      <circle cx="0" cy="6" r="7"/>
      <path d="M-11 42 Q-11 16 0 14 Q11 16 11 42 Z"/>
      <path d="M-4 42 L-5 60 L1 60 L2 46 L7 46 L6 60 L12 60 L13 42" fill="#4a5240"/>
    </g>
    <g transform="translate(48 34)">
      <circle cx="0" cy="6" r="8" fill="#6b7a5a"/>
      <!-- helmet -->
      <path d="M-9 4 Q0 -7 9 4 L9 7 L-9 7 Z" fill="#39422f"/>
      <path d="M-13 48 Q-13 18 0 16 Q13 18 13 48 Z" fill="#6b7a5a"/>
      <path d="M-5 48 L-6 68 L1 68 L2 52 L8 52 L7 68 L14 68 L15 48" fill="#59614d"/>
      <!-- rifle -->
      <path d="M10 26 L26 14 L27 16 L12 29 Z" fill="#3d4338"/>
    </g>
  </g>
  <!-- chevron (recruit) -->
  <path d="M40 70 l8 -5 l8 5 l-8 5 Z" fill="#FFD500" opacity="0.9"/>
  <text x="48" y="82" text-anchor="middle" font-size="8" letter-spacing="1" fill="#cfd4c4">TERRITORIAL MILITIA</text>
</svg>
```

### Reference: unit-patriot
```svg
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" font-family="Arial Narrow, Arial, sans-serif">
  <rect width="96" height="96" fill="#14160f"/>
  <rect x="1.5" y="1.5" width="93" height="93" fill="none" stroke="#4a5240" stroke-width="2"/>
  <path d="M14 12 h8 M18 8 v8 M74 12 h8 M78 8 v8 M14 84 h8 M18 80 v8 M74 84 h8 M78 80 v8" stroke="#8fa476" stroke-width="2"/>
  <!-- Patriot launcher: 4 tilted canisters on trailer -->
  <g>
    <g transform="rotate(-38 34 44)">
      <rect x="22" y="18" width="24" height="11" rx="3" fill="#5d6b4e" stroke="#20241c" stroke-width="1.5"/>
      <ellipse cx="46" cy="23.5" rx="3.4" ry="5.5" fill="#39422f" stroke="#20241c" stroke-width="1"/>
    </g>
    <g transform="rotate(-38 44 40)">
      <rect x="32" y="14" width="24" height="11" rx="3" fill="#6b7a5a" stroke="#20241c" stroke-width="1.5"/>
      <ellipse cx="56" cy="19.5" rx="3.4" ry="5.5" fill="#39422f" stroke="#20241c" stroke-width="1"/>
    </g>
    <g transform="rotate(-38 34 56)">
      <rect x="22" y="52" width="24" height="11" rx="3" fill="#6b7a5a" stroke="#20241c" stroke-width="1.5"/>
      <ellipse cx="46" cy="57.5" rx="3.4" ry="5.5" fill="#39422f" stroke="#20241c" stroke-width="1"/>
    </g>
    <g transform="rotate(-38 44 60)">
      <rect x="32" y="56" width="24" height="11" rx="3" fill="#5d6b4e" stroke="#20241c" stroke-width="1.5"/>
      <ellipse cx="56" cy="61.5" rx="3.4" ry="5.5" fill="#39422f" stroke="#20241c" stroke-width="1"/>
    </g>
    <!-- mount + trailer -->
    <rect x="26" y="40" width="26" height="20" fill="#3d4338" stroke="#20241c" stroke-width="1.5"/>
    <path d="M20 66 L64 66 L70 74 L16 74 Z" fill="#4a5240" stroke="#20241c" stroke-width="1.5"/>
    <circle cx="28" cy="78" r="6" fill="#20241c" stroke="#8fa476" stroke-width="2"/>
    <circle cx="58" cy="78" r="6" fill="#20241c" stroke="#8fa476" stroke-width="2"/>
    <!-- radar dish -->
    <path d="M74 30 a10 10 0 0 1 10 10" fill="none" stroke="#9fb4d8" stroke-width="2.5"/>
    <circle cx="79" cy="31" r="2" fill="#9fb4d8"/>
  </g>
  <text x="48" y="89" text-anchor="middle" font-size="8" letter-spacing="1" fill="#cfd4c4">PATRIOT BATTERY</text>
</svg>
```

## SUMMARY COUNT

Deliver every image listed above. If a cell says "(not referenced by any current button or
object)", it is reserved for future content ? produce it anyway with your best guess at the
subject from the name. Missing cells will be filled with a placeholder, which is what the
user hates.

## WHAT "GOOD" LOOKS LIKE

The four reference SVGs are the floor. Your output should be a sibling of those: same palette
discipline, same silhouette weight, same background plate treatment. If you find yourself
drawing thin stick figures or empty outlines, you have gone wrong ? go back to the references.
