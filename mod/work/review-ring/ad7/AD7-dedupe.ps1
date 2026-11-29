# AD7-dedupe.ps1 -- collapse the four general variants so counts are per-surface, not per-general.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$RowCsv)
$ErrorActionPreference = 'Stop'
$row = Import-Csv $RowCsv

# one canonical general = Zel. The other three are the same layout.
$row | Group-Object CommandSet | ForEach-Object { }

'=== RETAIL-GLA LEAKS IN THE BUILD ROWS (these load from the base game, not from us) ==='
$leaks = @('SSScorpionRocketBuild','SSTNT','SSCaptureBuilding','SSJunkRepair','SUcamo')
foreach ($n in $leaks) {
    $hit = $row | Where-Object { $_.Image -eq $n } | Select-Object -First 1
    if ($hit) { '{0,-24} used by {1,-44} on {2}' -f $n, $hit.Command, $hit.Surface }
}
''
'=== CANONICAL WORKER ROW (Zel set only) ==='
$canon = @('Ukr_Zel_GLAWorkerCommandSet','Ukr_Zel_GLACommandCenterCommandSet','Ukr_GLABarracksCommandSet','Ukr_Zel_GLAArmsDealerCommandSet','Ukr_Zel_GLAArmsDealerCommandSetDelivered','Ukr_GLAPalaceCommandSet')
foreach ($s in $canon) {
    $rs = $row | Where-Object { $_.CommandSet -eq $s } | Sort-Object Slot
    if (-not $rs) { continue }
    "--- $s"
    foreach ($r in $rs) {
        if (-not $r.Image) { continue }
        '   s{0,-3} {1,-46} {2,-30} {3,-10} {4,4}x{5,-4}' -f $r.Slot, $r.Command, $r.Image, $r.Lang, $r.CW, $r.CH
    }
}
''
'=== THE TELL: what a ButtonImage points at, canonical Zel rows only ==='
$zel = $row | Where-Object { $_.CommandSet -notmatch '^(Ukr_Hrom_|Ukr_Melnik_|Melnik_|Hrom_|Zel_)' }
$zel = $zel | Where-Object { $_.Surface -ne 'OTHER' -and $_.CommandSet -ne 'Ukr_GLAWorkerCommandSet' -and $_.CommandSet -ne 'Ukr_Hrom_GLAWorkerCommandSet' -and $_.CommandSet -ne 'Ukr_Melnik_GLAWorkerCommandSet' -and $_.CommandSet -ne 'Ukr_GLACommandCenterCommandSet' -and $_.CommandSet -ne 'Ukr_Hrom_GLACommandCenterCommandSet' -and $_.CommandSet -ne 'Ukr_Melnik_GLACommandCenterCommandSet' -and $_.CommandSet -ne 'Ukr_Melnik_GLABarracksCommandSet' -and $_.CommandSet -ne 'Ukr_GLAArmsDealerCommandSet' -and $_.CommandSet -ne 'Ukr_GLAArmsDealerCommandSetDelivered' -and $_.CommandSet -ne 'Ukr_Hrom_GLAArmsDealerCommandSet' -and $_.CommandSet -ne 'Ukr_Hrom_GLAArmsDealerCommandSetDelivered' }
$zel | Where-Object { $_.Image } | Group-Object Lang | Sort-Object Count -Descending | ForEach-Object { '{0,-12} {1,3} buttons' -f $_.Name, $_.Count }
''
'--- and by SOURCE SIZE ---'
$zel | Where-Object { $_.Image } | Group-Object { "$($_.CW)x$($_.CH)" } | Sort-Object Count -Descending | ForEach-Object { '{0,-10} {1,3} buttons' -f $_.Name, $_.Count }
