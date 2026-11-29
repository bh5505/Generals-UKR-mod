$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$l=[System.Collections.ArrayList](Get-Content $p)

# replace the blunt sheet rule (lines 217..226, 1-based -> indexes 216..225)
$new = @(
'  # SHEET-LEVEL rule: insignia systems repeat as MANY SMALL cogs. A rank sheet',
'  # carries a ladder of 2-4 stars per shield across a dozen shields; a medal sheet',
'  # repeats its device per cell. Those pips are all small (under 32px).',
'  # A faction emblem is ONE regional device and is large.',
'  # So the exemption is tied to SIZE: repeated SMALL cogs are insignia, while a',
'  # LARGE star-like device is never exempt no matter how many small ones share',
'  # the sheet. (Counting alone suppressed real findings on the very files this',
'  # guard exists to catch.)',
'  $script:SheetExempt = $false',
'  $smallCount = 0',
'  foreach ($c in $list) { if ($c.W -lt 32 -and $c.H -lt 32) { $smallCount++ } }',
'  if ($smallCount -ge 6) { $script:SheetExempt = $true }',
'  $script:PipMaxDim = 40',
'  return $isPip',
'}'
)
# find the line index of the SHEET-LEVEL comment
$startIdx=-1
for($i=0;$i -lt $l.Count;$i++){ if($l[$i] -match '^\s*# SHEET-LEVEL rule'){ $startIdx=$i; break } }
if($startIdx -lt 0){ throw 'sheet comment not found' }
# find the closing '}' of the function (first line that is exactly '}')
$endIdx=-1
for($i=$startIdx;$i -lt $l.Count;$i++){ if($l[$i] -match '^\}'){ $endIdx=$i; break } }
if($endIdx -lt 0){ throw 'function close not found' }
Write-Output "replacing lines $($startIdx+1)..$($endIdx+1)"
$l.RemoveRange($startIdx, $endIdx-$startIdx+1)
$l.InsertRange($startIdx, [string[]]$new)

# now fix the CheckOne gate
$txt = ($l -join "`r`n")
$old2 = "    if (`$ExemptInsignia -and `$pipIds.ContainsKey(`$id)) { continue }`r`n    if (`$ExemptInsignia -and `$script:SheetExempt) { continue }`r`n    `$st = `$lr.Stats[`$id]"
$new2 = "    `$st = `$lr.Stats[`$id]`r`n    if (`$ExemptInsignia -and `$pipIds.ContainsKey(`$id)) { continue }`r`n    if (`$ExemptInsignia -and `$script:SheetExempt) {`r`n      # only SMALL repeated cogs are exempt; a large device never is`r`n      `$sw2 = `$st.X1 - `$st.X0 + 1; `$sh2 = `$st.Y1 - `$st.Y0 + 1`r`n      if (`$sw2 -lt `$script:PipMaxDim -and `$sh2 -lt `$script:PipMaxDim) { continue }`r`n    }"
if($txt.IndexOf($old2) -lt 0){ throw 'checkone gate not found' }
$txt = $txt.Replace($old2,$new2)

[System.IO.File]::WriteAllText($p,$txt,(New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard: exemption size-tied'
Select-String -Path $p -Pattern 'PipMaxDim|smallCount' | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }
