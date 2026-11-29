<#
Forever Companion installer for Windows.

What it does:
  1. Finds your WoW Forever folder (World of Warcraft\_forever_).
  2. Downloads the latest Forever Companion from GitHub and installs it
     into _forever_\Interface\AddOns (replacing any older copy).
  3. Downloads the latest Questie release from GitHub and installs it.
  4. Moves every other addon out of AddOns into a dated backup folder next
     to it (nothing is deleted). Questie, AtlasLoot, Auctionator and
     TradeSkillMaster are kept, because Forever Companion uses them.

Your settings and saved data live in _forever_\WTF and are not touched.

Run it from PowerShell:
  & ([scriptblock]::Create((irm 'https://raw.githubusercontent.com/koiiness/forevercompanion/main/install-windows.ps1')))

Options (add after the closing parenthesis):
  -WowPath 'D:\Games\World of Warcraft'   use this folder instead of searching
  -KeepOtherAddons                        don't move any other addons
  -SkipQuestie                            don't download Questie
#>
param(
    [string]$WowPath,
    [switch]$KeepOtherAddons,
    [switch]$SkipQuestie
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on PS 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$RepoZip = 'https://github.com/koiiness/forevercompanion/archive/refs/heads/main.zip'
$QuestieApi = 'https://api.github.com/repos/Questie/Questie/releases/latest'
# Addon folders whose names start with one of these are kept in AddOns.
$KeepPrefixes = @('ForeverCompanion', 'Questie', 'AtlasLoot', 'Auctionator', 'TradeSkillMaster')

function Find-ForeverFolder {
    $candidates = New-Object System.Collections.Generic.List[string]
    if ($WowPath) { $candidates.Add($WowPath) }

    # Battle.net records the install location in the registry.
    foreach ($key in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft',
                     'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
        try {
            $p = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath
            if ($p) { $candidates.Add((Split-Path ($p.TrimEnd('\')) -Parent)); $candidates.Add($p) }
        } catch { }
    }

    foreach ($drive in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root })) {
        foreach ($rel in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft',
                         'World of Warcraft', 'Games\World of Warcraft', 'Battle.net\World of Warcraft') {
            $candidates.Add((Join-Path $drive.Root $rel))
        }
    }

    foreach ($c in $candidates) {
        if (-not $c) { continue }
        if ((Split-Path $c -Leaf) -eq '_forever_' -and (Test-Path $c)) { return $c }
        $f = Join-Path $c '_forever_'
        if (Test-Path $f) { return $f }
    }
    return $null
}

function Expand-Download([string]$Url, [string]$Name) {
    $work = Join-Path $env:TEMP ("fc-install-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $work | Out-Null
    $zip = Join-Path $work "$Name.zip"
    Write-Host "  Downloading $Name..."
    Invoke-WebRequest -Uri $Url -OutFile $zip -UseBasicParsing -Headers @{ 'User-Agent' = 'ForeverCompanion-installer' }
    $out = Join-Path $work 'x'
    Expand-Archive -Path $zip -DestinationPath $out -Force
    return $out
}

function Install-AddonFolder([string]$Source, [string]$AddOns) {
    $name = Split-Path $Source -Leaf
    $dest = Join-Path $AddOns $name
    if (Test-Path $dest) { Remove-Item -Recurse -Force $dest }
    Copy-Item -Recurse -Path $Source -Destination $dest
    Write-Host "  Installed $name"
}

Write-Host ''
Write-Host 'Forever Companion installer' -ForegroundColor Cyan

$forever = Find-ForeverFolder
if (-not $forever) {
    Write-Host ''
    Write-Host "Couldn't find your WoW Forever folder." -ForegroundColor Yellow
    Write-Host "In the Battle.net app, select WoW Forever, click the gear next to Play, choose Show in Explorer,"
    Write-Host "copy that path, and run this again with -WowPath 'that path'."
    return
}
Write-Host "WoW Forever folder: $forever"

$addOns = Join-Path $forever 'Interface\AddOns'
if (-not (Test-Path $addOns)) { New-Item -ItemType Directory -Path $addOns -Force | Out-Null }

try {
    # 1. Forever Companion
    Write-Host ''
    Write-Host 'Forever Companion' -ForegroundColor Cyan
    $x = Expand-Download $RepoZip 'ForeverCompanion'
    $src = Get-ChildItem -Path $x -Recurse -Directory -Filter 'ForeverCompanion' |
           Where-Object { Test-Path (Join-Path $_.FullName 'ForeverCompanion.toc') } | Select-Object -First 1
    if (-not $src) { throw "The download didn't contain ForeverCompanion\ForeverCompanion.toc." }
    Install-AddonFolder $src.FullName $addOns

    # 2. Questie (optional)
    if (-not $SkipQuestie) {
        Write-Host ''
        Write-Host 'Questie' -ForegroundColor Cyan
        try {
            $rel = Invoke-RestMethod -Uri $QuestieApi -UseBasicParsing -Headers @{ 'User-Agent' = 'ForeverCompanion-installer' }
            $asset = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
            if (-not $asset) { throw "no .zip in release $($rel.tag_name)" }
            Write-Host "  Latest release: $($rel.tag_name)"
            $qx = Expand-Download $asset.browser_download_url 'Questie'
            # The zip holds one or more addon folders, each with a .toc inside.
            $folders = Get-ChildItem -Path $qx -Directory | ForEach-Object {
                if (Get-ChildItem -Path $_.FullName -Filter '*.toc' -File) { $_ }
                else { Get-ChildItem -Path $_.FullName -Directory | Where-Object { Get-ChildItem -Path $_.FullName -Filter '*.toc' -File } }
            }
            if (-not $folders) { throw "couldn't find an addon folder in $($asset.name)" }
            foreach ($f in $folders) { Install-AddonFolder $f.FullName $addOns }
        } catch {
            Write-Host "  Skipped Questie: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host '  You can install it by hand from https://github.com/Questie/Questie/releases'
        }
    }

    # 3. Move other addons aside
    if (-not $KeepOtherAddons) {
        Write-Host ''
        Write-Host 'Other addons' -ForegroundColor Cyan
        $others = Get-ChildItem -Path $addOns -Directory | Where-Object {
            $n = $_.Name
            -not ($KeepPrefixes | Where-Object { $n -like "$_*" }) -and $n -notlike 'Blizzard_*'
        }
        if ($others) {
            $backup = Join-Path $forever ('Interface\AddOns-backup-' + (Get-Date -Format 'yyyy-MM-dd-HHmm'))
            New-Item -ItemType Directory -Path $backup -Force | Out-Null
            foreach ($o in $others) {
                Move-Item -Path $o.FullName -Destination $backup
                Write-Host "  Moved $($o.Name)"
            }
            Write-Host "  Backup: $backup"
            Write-Host '  To bring one back, move its folder from there into AddOns.'
        } else {
            Write-Host '  Nothing to move.'
        }
    }
} catch {
    Write-Host ''
    Write-Host "Install stopped: $($_.Exception.Message)" -ForegroundColor Red
    if ($_.Exception -is [System.UnauthorizedAccessException] -or $_.Exception.Message -match 'denied|in use|being used') {
        Write-Host 'Close WoW, then open PowerShell with "Run as administrator" and run this again.'
    }
    return
}

Write-Host ''
Write-Host 'Done.' -ForegroundColor Green
Write-Host 'Kept in AddOns:'
Get-ChildItem -Path $addOns -Directory | ForEach-Object { Write-Host "  $($_.Name)" }
Write-Host ''
Write-Host 'Optional, from CurseForge (not scripted, it has no public download link):'
Write-Host '  AtlasLoot Classic Forever  https://www.curseforge.com/wow/addons/atlasloot-forever'
Write-Host ''
Write-Host 'Start WoW Forever (or type /reload). On the character screen click AddOns and make sure'
Write-Host 'Forever Companion is ticked; tick "Load out of date AddOns" if needed. Then type /fc.'
