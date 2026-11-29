$f = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$t = Get-Content $f
$cur = ''; $tex = ''; $rows = @()
foreach($l in $t){
  if($l -match '^\s*MappedImage\s+(\S+)'){ $cur = $Matches[1]; $tex='' }
  elseif($l -match '^\s*Texture\s*=\s*(\S+)'){ $tex = $Matches[1] }
  elseif($l -match '^\s*End\s*$'){ if($cur){ $rows += [pscustomobject]@{ Img = $cur; Tex = $tex }; $cur='' } }
}
$rows | Where-Object { $_.Img -match '^UkrPortrait' } | Group-Object Tex | Sort-Object Count -Descending | Select-Object Count,Name | Format-Table -AutoSize
Write-Host ""
Write-Host ("total UkrPortrait MappedImages: " + ($rows | Where-Object { $_.Img -match '^UkrPortrait' }).Count)
