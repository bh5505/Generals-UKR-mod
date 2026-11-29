# A19-Manifest.ps1 - build the pack manifest (name, class, capture, rect) for the subjects with
# VERIFIED evidence. Rects are phys-pixel crops in the named capture; aspect locked to 1.25
# (60x48 cameo window / 120x96 portrait window). Generated from the numeric Rect passes and
# the placement grid; every row was sanity-checked against A19-Subject/A19-Rect output.
$w = 'C:\Users\libby\Default Project'
$ev = 'mod\work\qa\captures\evidence'
$rows = @()

# --- buildings: anchor-view captures, subject at the known placement point ---
# CC cameo: A19-CC-cameo2 (anchor); CC blob (389,224)-(858,571), centre (623,397)
$rows += ,@('CC','cameo',"$ev\A19-CC-cameo2.png",373,182,500,400)
$rows += ,@('CC','portrait',"$ev\A19-CC-portrait3.png",340,120,560,448)   # zoomed dome view
# hole: blob (392,296)-(538,488) centre (465,392) on the same camera state
$rows += ,@('Hole','cameo',"$ev\A19y-hole-cameo.png",315,240,400,320)
$rows += ,@('Hole','portrait',"$ev\A19y-hole-cameo.png",355,262,320,256)
# barracks at (430,300) design = phys (1008,480) in A19s-barracks-*
$rows += ,@('Barracks','cameo',"$ev\A19s-barracks-cameo.png",748,280,520,416)
$rows += ,@('Barracks','portrait',"$ev\A19s-barracks-cameo.png",788,320,440,352)
# trap at (660,300) = phys (1376,480) - crop pulled left to stay on-frame
$rows += ,@('Trap','cameo',"$ev\A19s-trap-cameo.png",1036,320,360,288)
$rows += ,@('Trap','portrait',"$ev\A19s-trap-cameo.png",1096,340,300,240)
# tunnel at (200,380) = phys (640,608)
$rows += ,@('Tunnel','cameo',"$ev\A19s-tunnel-cameo.png",420,448,440,352)
$rows += ,@('Tunnel','portrait',"$ev\A19s-tunnel-cameo.png",460,472,360,288)
# supply at (560,420) = phys (1216,672)
$rows += ,@('Supply','cameo',"$ev\A19y-supply-cameo.png",896,472,400,320)
$rows += ,@('Supply','portrait',"$ev\A19y-supply-cameo.png",976,532,320,256)
# arms dealer at (620,380) = phys (1312,608) in A19v-arms-*
$rows += ,@('Arms','cameo',"$ev\A19v-arms-cameo.png",952,408,360,288)
$rows += ,@('Arms','portrait',"$ev\A19v-arms-cameo.png",1012,448,300,240)
# --- vehicles: spawned at the arms-dealer door area (cluster right of (1312,608)) ---
$rows += ,@('Scorpion','cameo',"$ev\A19v-scorpion-cameo.png",1012,488,360,288)
$rows += ,@('Scorpion','portrait',"$ev\A19v-scorpion-portrait.png",1072,528,300,240)
$rows += ,@('Technical','cameo',"$ev\A19v-technical-cameo.png",1012,488,360,288)
$rows += ,@('Technical','portrait',"$ev\A19v-technical-portrait.png",1072,528,300,240)
$rows += ,@('Shilka','cameo',"$ev\A19v-shilka-cameo.png",1012,488,360,288)
$rows += ,@('Shilka','portrait',"$ev\A19v-shilka-portrait.png",1072,528,300,240)
$rows += ,@('Marauder','cameo',"$ev\A19v-marauder-cameo.png",1012,488,360,288)
$rows += ,@('Marauder','portrait',"$ev\A19v-marauder-portrait.png",1072,528,300,240)

$out = New-Object System.Collections.Generic.List[string]
$out.Add('# A-19 pack manifest: name, class, capture, x,y,w,h (phys px in the capture)')
foreach ($r in $rows) { $out.Add(($r -join "`t")) }
Set-Content -Path (Join-Path $w 'mod\work\ui\A19-manifest.tsv') -Value $out -Encoding ASCII
"manifest rows: $($rows.Count)"
