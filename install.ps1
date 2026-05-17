<#
.SYNOPSIS
    Installs the Advanced Tools bridge into Scrap Mechanic's Challenge mode.

.DESCRIPTION
    Re-applies all the file edits, copies and junctions needed to make
    Block Editor / Paint Bucket / Multi-Connect / Measurement / Gravity Gun
    show up inside Building Challenge mode while still using the original
    Workshop mod. The mod's source files stay in the Workshop folder and are
    referenced via filesystem junctions; only a few small .rend wrappers are
    generated under ChallengeData/Tools/AdvancedTools_Patched.

    Run after the game updates / re-installs / Steam validates files.

.PARAMETER GamePath
    Folder containing the "ChallengeData" subfolder.
    Default: E:\SteamLibrary\steamapps\common\Scrap Mechanic

.PARAMETER WorkshopPath
    Folder of the Advanced Tools workshop mod (id 2851449097).
    If omitted, derived from GamePath.

.PARAMETER PackageRoot
    Root of this package (the folder containing payload/ and patches/).
    Default: the script's own folder.
#>

param(
    [string]$GamePath     = "E:\SteamLibrary\steamapps\common\Scrap Mechanic",
    [string]$WorkshopPath = "",
    [string]$PackageRoot  = $PSScriptRoot
)

$ErrorActionPreference = "Stop"

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok  ($msg) { Write-Host "    $msg" -ForegroundColor Green }
function Write-Skip($msg) { Write-Host "    $msg" -ForegroundColor DarkGray }

# --- Resolve paths -----------------------------------------------------------
if (-not (Test-Path "$GamePath\ChallengeData")) {
    throw "Game not found at '$GamePath' (no ChallengeData folder). Pass -GamePath."
}
$GamePath = (Resolve-Path $GamePath).Path

if (-not $WorkshopPath) {
    $WorkshopPath = Join-Path $GamePath "..\..\workshop\content\387990\2851449097"
}
if (-not (Test-Path "$WorkshopPath\description.json")) {
    throw "Advanced Tools mod not found at '$WorkshopPath'. Subscribe to Workshop id 2851449097, or pass -WorkshopPath."
}
$WorkshopPath = (Resolve-Path $WorkshopPath).Path

Write-Step "Game     : $GamePath"
Write-Step "Workshop : $WorkshopPath"
Write-Step "Package  : $PackageRoot"

# --- Backup originals --------------------------------------------------------
Write-Step "Backing up original game files (only first time)"
$patched = @(
    "ChallengeData\Tools\toolsets.json",
    "ChallengeData\Gui\Language\English\inventoryDescriptions.json",
    "ChallengeData\Gui\IconMapChallenge.xml",
    "ChallengeData\Gui\IconMapChallenge.png"
)
foreach ($rel in $patched) {
    $src = Join-Path $GamePath $rel
    $bak = "$src.bak"
    if (-not (Test-Path $src)) { Write-Skip "missing in game install: $rel"; continue }
    if (Test-Path $bak) { Write-Skip "backup exists: $rel.bak" }
    else { Copy-Item $src $bak; Write-Ok "backup created: $rel.bak" }
}

# --- Apply patched files -----------------------------------------------------
Write-Step "Applying patched files"
foreach ($rel in $patched) {
    $src = Join-Path $PackageRoot "patches\$rel"
    $dst = Join-Path $GamePath $rel
    if (-not (Test-Path $src)) { Write-Skip "no patch for $rel"; continue }
    $dstDir = Split-Path $dst
    if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Path $dstDir | Out-Null }
    Copy-Item -Force $src $dst
    Write-Ok "wrote $rel"
}

# --- Copy new payload files --------------------------------------------------
Write-Step "Copying new files (payload)"
$payload = Join-Path $PackageRoot "payload"
if (-not (Test-Path $payload)) { throw "Missing payload folder in package: $payload" }
Get-ChildItem -Recurse -File $payload | ForEach-Object {
    $rel = $_.FullName.Substring($payload.Length).TrimStart('\','/')
    $dst = Join-Path $GamePath $rel
    $dstDir = Split-Path $dst
    if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Path $dstDir | Out-Null }
    Copy-Item -Force $_.FullName $dst
    Write-Ok "wrote $rel"
}

# --- Junctions to workshop mod -----------------------------------------------
Write-Step "Creating junctions to the Workshop mod folder"
$junctions = @{
    "$GamePath\ChallengeData\Scripts\AdvancedTools" = $WorkshopPath
    "$GamePath\ChallengeData\Gui\AdvancedTools"     = "$WorkshopPath\Gui"
}
foreach ($entry in $junctions.GetEnumerator()) {
    $link   = $entry.Key
    $target = $entry.Value
    if (Test-Path $link) {
        cmd /c "rmdir `"$link`"" | Out-Null
        Write-Skip "removed existing: $link"
    }
    cmd /c "mklink /J `"$link`" `"$target`"" | Out-Null
    if (Test-Path $link) { Write-Ok "junction: $link" }
    else { throw "Failed to create junction: $link -> $target" }
}

# --- Clean up legacy artifacts from earlier package versions ----------------
Write-Step "Removing legacy artifacts (if any)"
$legacy = @(
    "$GamePath\ChallengeData\Gui\IconMapAdvancedTools.xml",
    "$GamePath\ChallengeData\Gui\AdvancedToolsIconMap.png"
)
foreach ($p in $legacy) {
    if (Test-Path $p) { Remove-Item -Force $p; Write-Ok "removed legacy $p" }
}
# Older versions edited GuiConfigChallenge.xml — current version doesn't need to.
# If a .bak exists, restore from it so the file matches vanilla.
$guiCfg = "$GamePath\ChallengeData\Gui\GuiConfigChallenge.xml"
if (Test-Path "$guiCfg.bak") {
    Copy-Item -Force "$guiCfg.bak" $guiCfg
    Remove-Item "$guiCfg.bak"
    Write-Ok "restored vanilla GuiConfigChallenge.xml from legacy .bak"
}

Write-Host ""
Write-Host "Install complete. Launch Scrap Mechanic and test in Building Challenge." -ForegroundColor Green
Write-Host "If something breaks, run uninstall.ps1 to restore originals." -ForegroundColor Green
