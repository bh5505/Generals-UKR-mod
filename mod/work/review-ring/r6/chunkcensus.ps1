$b=[IO.File]::ReadAllBytes('mod\uk\Art\W3D\UKRL2TANK.w3d')
Write-Host "chunk census (0x38 material passes and 0x4A uv chunks):"
$c38=0;$c4a=0;$c48=0
for($i=0;$i -lt ($b.Length-8);$i++){
  if($b[$i+1] -eq 0 -and $b[$i+2] -eq 0 -and $b[$i+3] -eq 0){
    $id=$b[$i]
    if($id -eq 0x38){$c38++}
    elseif($id -eq 0x4A){$c4a++}
    elseif($id -eq 0x48){$c48++}
  }
}
Write-Host ("  0x38 MATERIAL_PASS = {0}" -f $c38)
Write-Host ("  0x48 TEXTURE_STAGE = {0}" -f $c48)
Write-Host ("  0x4A TEXCOORDS     = {0}" -f $c4a)
Write-Host ("  meshes             = 11")
Write-Host ""
Write-Host "If passes > meshes, the renderer's 'first pass wins' + 'first 0x4A wins' is unsafe."
