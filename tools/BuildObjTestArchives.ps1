# BuildObjTestArchives.ps1 - produce the block-bisect test archives under mod\work\objtest\.
#
# Each archive is a FULL copy of the shipped UkraineMod.big with exactly ONE file replaced:
#   Data\INI\Object\UkraineFaction.ini  -> a subset emitted by tools\EmitObjectSubset.ps1
# Everything else (art, csf, every other INI) stays byte-identical to what ships, so a boot result
# is attributable to the object blocks and nothing else.
#
# -BaseBig is passed as an ABSOLUTE path on purpose. BigPack resolves its overlay against
# (Resolve-Path -OverlayDir); an earlier generation of these tools produced garbage in-archive paths
# from relative roots and silently shipped an archive that was just the base game (see the comment at
# the top of tools\BigPack.ps1). Absolute-only is the rule here.
param(
  [string]$Work    = 'C:\Users\libby\Default Project\mod\work\objtest',
  [string]$Out     = 'C:\Users\libby\Default Project\mod\work\objtest',
  # Default base: the archive currently installed, i.e. what the tester will overwrite.
  [string]$BaseBig = "$env:USERPROFILE\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\UkraineMod.big",
  [string[]]$Only
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$emit = Join-Path $w 'tools\EmitObjectSubset.ps1'
$pack = Join-Path $w 'tools\BigPack.ps1'

$BaseBig = [System.IO.Path]::GetFullPath($BaseBig)
if (-not (Test-Path $BaseBig)) { throw "base archive not found: $BaseBig (pass -BaseBig explicitly)" }
if (-not (Test-Path $Out)) { New-Item -ItemType Directory -Path $Out -Force | Out-Null }

$jobs = @(
  # ---- T1: the objects the four PlayerTemplates name in StartingBuilding / StartingUnit0.
  # These are instantiated first in every match, so they are the first things whose model gets made.
  @{ Id='T1'; Objects=@(
      'Ukr_GLACommandCenter'; 'Ukr_GLAInfantryWorker'
      'Ukr_Zel_UkraineCommandCenter'; 'Ukr_Zel_GLAInfantryWorker'
      'Ukr_Hrom_UkraineCommandCenter'; 'Ukr_Hrom_GLAInfantryWorker'
      'Ukr_Melnik_UkraineCommandCenter'; 'Ukr_Melnik_GLAInfantryWorker'
    ); Why='the 8 starting-object blocks named by the 4 PlayerTemplates' }

  # ---- T2: only FactionUkraine's own starting pair.
  @{ Id='T2'; Objects=@('Ukr_GLACommandCenter'; 'Ukr_GLAInfantryWorker')
     Why="FactionUkraine only: StartingBuilding + StartingUnit0" }

  # ---- T3: one archive per large object family, plus the command centre as the control.
  @{ Id='T3-01-CommandCenter'; Objects=@('Ukr_GLACommandCenter'); Why='largest building; the control case' }
  @{ Id='T3-02-HimarsBattery'; Objects=@('Ukr_HimarsBattery'); Why='largest single block (1306 lines)' }
  @{ Id='T3-03-Airfield';      Objects=@('Ukr_Airfield'); Why='second largest block (1196 lines)' }
  @{ Id='T3-04-ArmsDealer';    Objects=@('Ukr_GLAArmsDealer'); Why='868 lines; also the Zel/Hrom clones below' }
  @{ Id='T3-05-Palace';        Objects=@('Ukr_GLAPalace'); Why='776 lines' }
  @{ Id='T3-06-BlackMarket';   Objects=@('Ukr_GLABlackMarket'); Why='770 lines' }
  @{ Id='T3-07-Barracks';      Objects=@('Ukr_GLABarracks'); Why='682 lines; plus the Melnik clone' }
  @{ Id='T3-08-SupplyStash';   Objects=@('Ukr_GLASupplyStash'); Why='650 lines' }
  @{ Id='T3-09-StingerSite';   Objects=@('Ukr_GLAStingerSite'); Why='512 lines' }
  @{ Id='T3-10-TunnelNetwork'; Objects=@('Ukr_GLATunnelNetwork'); Why='500 lines' }
  @{ Id='T3-11-PatriotBattery';Objects=@('Ukr_PatriotBattery'); Why='485 lines' }
  @{ Id='T3-12-HoleBase';      Objects=@('Ukr_GLAHoleBase'); Why='the reskin base every GLAHole* is built on' }
  @{ Id='T3-13-WorkerClones';  Objects=@('Ukr_Zel_GLAInfantryWorker';'Ukr_Hrom_GLAInfantryWorker';'Ukr_Melnik_GLAInfantryWorker')
     Why='the three general worker clones on their own' }
  @{ Id='T3-14-Tanks';         Objects=@('Ukr_GALightTank';'Ukr_GATankMarauder';'Ukr_GATankScorpion')
     Why='the tank line (there is no Ukr_SovietTank*; the tank family is these three)' }
  @{ Id='T3-15-Drones';        Objects=@('Ukr_FPVDrone';'Ukr_Bober';'Ukr_SpyDrone';'Ukr_Liutyi')
     Why='all four drone blocks together' }
  @{ Id='T3-16-Technical';     Objects=@('Ukr_GAVehicleTechnical')
     Why='Technical; carries BuildVariations into three chassis templates that do not exist in any INI' }
  @{ Id='T3-17-Air';           Objects=@('Ukr_ChinaJetMIG';'Ukr_Airfield'); Why='the air pair' }
  @{ Id='T3-18-Infantry';      Objects=@('Ukr_GLAInfantryRebel';'Ukr_StormVolunteer';'Ukr_GLAInfantryRPGTrooper';
      'Ukr_GLAInfantryTerrorist';'Ukr_GLAInfantryAngryMob';'Ukr_GLAInfantryHijacker';'Ukr_GLAInfantrySaboteur';
      'Ukr_Sokol';'Ukr_Vesna';'Ukr_Shtab')
     Why='every non-worker infantry block' }
  @{ Id='T3-19-Vehicles';      Objects=@('Ukr_GAVehicleQuadCannon';'Ukr_GAVehicleBombTruck';'Ukr_GAVehicleHimarsTruck';
      'Ukr_AmericaTankAbrams')
     Why='the remaining vehicles' }
  @{ Id='T3-20-Everything';    Objects=@()   # empty = whole file, the control that must equal the installed big
     Why='all blocks, unmodified: reproduces the shipped archive as a sanity check on the packer' }
)

$allNames = $null
$manifestRows = New-Object System.Collections.Generic.List[object]

foreach ($j in $jobs) {
  $id = $j.Id
  if ($Only -and -not ($Only -contains $id)) { continue }

  $stage = Join-Path $Work "_stage\$id"
  if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
  New-Item -ItemType Directory -Path $stage -Force | Out-Null

  $reportPath = Join-Path $Work "_reports\$id.md"
  $emitArgs = @('-Objects', ($j.Objects -join ','), '-OutDir', $stage, '-OverlayOnly', '-ReportPath', $reportPath)

  if ($j.Objects.Count -eq 0) {
    # Control: copy the real object file verbatim, so this archive differs from the base only by repacking.
    $d = Join-Path $stage 'Data\INI\Object'
    New-Item -ItemType Directory -Path $d -Force | Out-Null
    Copy-Item (Join-Path $w 'mod\uk\Data\INI\Object\UkraineFaction.ini') (Join-Path $d 'UkraineFaction.ini') -Force
    [System.IO.File]::WriteAllText($reportPath, "# $id`n`nall 65 blocks, verbatim from mod\uk.`n")
    $emitOut = 'verbatim copy'
  } else {
    $emitOut = & powershell -NoProfile -ExecutionPolicy Bypass -File $emit @emitArgs 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "EmitObjectSubset FAILED for $id`n$emitOut" }
  }

  $big = Join-Path $Out ("objtest-$id.big")
  & powershell -NoProfile -ExecutionPolicy Bypass -File $pack -OutPath $big -BaseBig $BaseBig -OverlayDir ([System.IO.Path]::GetFullPath($stage)) | Out-Null
  if (-not (Test-Path $big)) { throw "pack produced nothing for $id" }

  $manifestRows.Add([pscustomobject]@{
    Id      = $id
    File    = (Split-Path $big -Leaf)
    Bytes   = (Get-Item $big).Length
    Objects = ($j.Objects -join ' ')
    Why     = $j.Why
    Report  = "_reports\$id.md"
  })
  Write-Host ("{0,-22} {1,12:N0} bytes  {2}" -f $id, (Get-Item $big).Length, ($j.Objects -join ','))
  Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
}

$manifestRows | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Work '_archives.json') -Encoding UTF8
Write-Host ("built {0} archives" -f $manifestRows.Count)
