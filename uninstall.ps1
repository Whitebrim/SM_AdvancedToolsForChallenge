<#
.SYNOPSIS
    Reverts Scrap Mechanic Challenge mode to the vanilla state by restoring
    backed-up files and removing everything install.ps1 added.

.PARAMETER GamePath
    Folder containing the "ChallengeData" subfolder.
    Default: E:\SteamLibrary\steamapps\common\Scrap Mechanic
#>

param(
    [string]$GamePath = "E:\SteamLibrary\steamapps\common\Scrap Mechanic"
)

$ErrorActionPreference = "Stop"

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok  ($msg) { Write-Host "    $msg" -ForegroundColor Green }
function Write-Skip($msg) { Write-Host "    $msg" -ForegroundColor DarkGray }

if (-not (Test-Path "$GamePath\ChallengeData")) {
    throw "Game not found at '$GamePath' (no ChallengeData folder). Pass -GamePath."
}
$GamePath = (Resolve-Path $GamePath).Path
Write-Step "Game     : $GamePath"

# --- Restore originals from .bak files ---------------------------------------
Write-Step "Restoring original game files from .bak"
$patched = @(
    "ChallengeData\Tools\toolsets.json",
    "ChallengeData\Gui\Language\English\inventoryDescriptions.json",
    "ChallengeData\Gui\IconMapChallenge.xml",
    "ChallengeData\Gui\IconMapChallenge.png"
)
foreach ($rel in $patched) {
    $src = Join-Path $GamePath $rel
    $bak = "$src.bak"
    if (Test-Path $bak) {
        Copy-Item -Force $bak $src
        Remove-Item $bak
        Write-Ok "restored $rel"
    } else {
        Write-Skip "no backup for $rel (skipped)"
    }
}

# --- Restore legacy backups from earlier package versions -------------------
$legacyBaks = @(
    "ChallengeData\Gui\GuiConfigChallenge.xml",
    "ChallengeData\Scripts\challenge\BuilderWorld.lua"
)
foreach ($rel in $legacyBaks) {
    $src = Join-Path $GamePath $rel
    $bak = "$src.bak"
    if (Test-Path $bak) {
        Copy-Item -Force $bak $src
        Remove-Item $bak
        Write-Ok "restored legacy $rel"
    }
}

# --- Remove our additions ----------------------------------------------------
Write-Step "Removing added files"
$toRemove = @(
    "ChallengeData\Tools\ToolSets\advanced_tools_bridge.json",
    "ChallengeData\Scripts\AdvancedToolsShim",
    "ChallengeData\Tools\AdvancedTools_Patched",
    # Legacy artifacts from earlier package versions
    "ChallengeData\Gui\IconMapAdvancedTools.xml",
    "ChallengeData\Gui\AdvancedToolsIconMap.png"
)
foreach ($rel in $toRemove) {
    $path = Join-Path $GamePath $rel
    if (Test-Path $path) {
        Remove-Item -Recurse -Force $path
        Write-Ok "removed $rel"
    } else {
        Write-Skip "$rel not present"
    }
}

# --- Remove junctions --------------------------------------------------------
Write-Step "Removing junctions"
$junctions = @(
    "$GamePath\ChallengeData\Scripts\AdvancedTools",
    "$GamePath\ChallengeData\Gui\AdvancedTools"
)
foreach ($j in $junctions) {
    if (Test-Path $j) {
        cmd /c "rmdir `"$j`"" | Out-Null
        if (-not (Test-Path $j)) { Write-Ok "removed $j" }
        else { Write-Skip "could not remove $j" }
    } else {
        Write-Skip "$j not present"
    }
}

Write-Host ""
Write-Host "Uninstall complete. Game is back to vanilla." -ForegroundColor Green
