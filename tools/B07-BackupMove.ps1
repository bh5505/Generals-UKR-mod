Get-ChildItem -Path . -Recurse -Include 'ukr_sci60*','ukr_ui_upg60*' -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ($_.FullName + '  ' + $_.Length) }
