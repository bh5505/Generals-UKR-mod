try {
  & 'C:\Users\libby\Default Project\tools\ReplaceStarWithTryzub.ps1' -File 'C:\Users\libby\Default Project\mod\work\starfix\ukr_cb_logo.orig.tga' -OutDir 'C:\Users\libby\Default Project\mod\work\starfix\t56' -RimScale 0.14 -MaxHeight 56
} catch {
  Write-Output ('ERR : ' + $_.Exception.Message)
  Write-Output ('LINE: ' + $_.InvocationInfo.ScriptLineNumber)
  Write-Output ('TEXT: ' + $_.InvocationInfo.Line.Trim())
  Write-Output ('STACK: ' + $_.ScriptStackTrace)
}
