try {
  & 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1' -File 'C:\Users\libby\Default Project\mod\work\starfix\ukr_ui_factionpage.orig.tga' -OutDir 'C:\Users\libby\Default Project\mod\work\starfix\fp' -RimScale 0.14
} catch {
  Write-Output ('ERR : ' + $_.Exception.Message)
  Write-Output ('STACK: ' + $_.ScriptStackTrace)
}
