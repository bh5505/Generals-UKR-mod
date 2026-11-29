# Merge queue

The Integration Engineer (`integrator` agent) drains this directory in age order, one package
at a time, running `ValidateFaction` + `CheckSubObjects` after each.

Naming: `<package>-<lane>.txt`. Reference shape: `mod\work\ukw3d\H1R1F1-INIRETARGET.txt`.

Why this directory exists: `ORG.md` §2.1 specified it as the anti-bottleneck mechanism, but it
was never created — so every INI change fell back to "the orchestrator applies everything in one
pass", which is what stranded hundreds of converted models on disk unmerged.

A package is NOT delivered when its models exist. It is delivered when the manifest is merged,
gates pass, a screenshot shows it, and a version tag exists.
