$p = "C:\Users\libby\Default Project\tools\ART-CBLogoFix.cs"
$c = Get-Content $p -Raw

$dbg1 = @"
        if (System.Environment.GetEnvironmentVariable("CBFIX_DEBUG") == "1" && name == "UkrCB_General")
        {
            for (int y = iy0; y <= iy1; y++)
                Console.WriteLine("    y" + y + " plate #" + rowR[y].ToString("X2") + rowG[y].ToString("X2") + rowB[y].ToString("X2") + " L=" + Math.Round(rowL[y],1));
        }

        // ---- 3. deviate mask
"@
$c = $c -replace '(?s)// ---- 3\. deviate mask', ($dbg1 -replace '\$','$$$$')

$dbg2 = @"
        if (System.Environment.GetEnvironmentVariable("CBFIX_DEBUG") == "1" && name == "UkrCB_General")
        {
            for (int y = iy0; y <= iy1; y++)
            {
                string ln = "    y" + y + " ";
                for (int x = ix0; x <= ix1; x++) ln += dev[y * cw + x] ? "#" : ".";
                Console.WriteLine(ln);
            }
        }

        int[] lab = new int[cw * ch];
"@
$c = $c -replace '(?s)int\[\] lab = new int\[cw \* ch\];', ($dbg2 -replace '\$','$$$$')

Set-Content $p $c -Encoding ASCII
Write-Output "patched"
