<#
Forever Companion installer for Windows.

What it does:
  1. Finds your WoW Forever folder (World of Warcraft\_forever_).
  2. Downloads the latest Forever Companion from GitHub and installs it
     into _forever_\Interface\AddOns (replacing any older copy).
  3. Downloads the latest Questie release from GitHub and installs it.
  4. Installs AtlasLoot Classic Forever from CurseForge. CurseForge blocks
     scripted downloads, so this opens its download page in your browser
     and picks the zip up from your Downloads folder once it arrives.
     If an AtlasLoot zip from the last week is already there, that is used.
  5. Moves every other addon out of AddOns into a dated backup folder next
     to it (nothing is deleted). Questie, AtlasLoot, Auctionator and
     TradeSkillMaster are kept, because Forever Companion uses them.

Your settings and saved data live in _forever_\WTF and are not touched.

Run it from PowerShell:
  & ([scriptblock]::Create((irm 'https://raw.githubusercontent.com/Koiiness/ForeverCompanion/main/install-windows.ps1')))

Options (add after the closing parenthesis):
  -WowPath 'D:\Games\World of Warcraft'   use this folder instead of searching
  -KeepOtherAddons                        don't move any other addons
  -SkipQuestie                            don't download Questie
  -SkipAtlasLoot                          don't install AtlasLoot
  -UpdateAtlasLoot                        reinstall AtlasLoot even if it's already there
#>
param(
    [string]$WowPath,
    [switch]$KeepOtherAddons,
    [switch]$SkipQuestie,
    [switch]$SkipAtlasLoot,
    [switch]$UpdateAtlasLoot
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is very slow with the progress bar on PS 5.1
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$RepoZip = 'https://github.com/Koiiness/ForeverCompanion/archive/refs/heads/main.zip'
$QuestieApi = 'https://api.github.com/repos/Questie/Questie/releases/latest'
$AtlasLootPage = 'https://www.curseforge.com/wow/addons/atlasloot-forever/download'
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

# Installs every addon folder (a folder with a .toc file in it) found at the
# top of an extracted zip, or one level down.
function Install-AddonsFrom([string]$Extracted, [string]$AddOns) {
    $folders = Get-ChildItem -Path $Extracted -Directory | ForEach-Object {
        if (Get-ChildItem -Path $_.FullName -Filter '*.toc' -File) { $_ }
        else { Get-ChildItem -Path $_.FullName -Directory | Where-Object { Get-ChildItem -Path $_.FullName -Filter '*.toc' -File } }
    }
    if (-not $folders) { throw "couldn't find an addon folder in the zip" }
    foreach ($f in $folders) { Install-AddonFolder $f.FullName $AddOns }
}

function Get-DownloadsFolder {
    try {
        $p = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
        if ($p -and (Test-Path $p)) { return $p }
    } catch { }
    return (Join-Path $env:USERPROFILE 'Downloads')
}

function Find-AtlasLootZip([string]$Folder, [datetime]$Since) {
    Get-ChildItem -Path $Folder -Filter '*.zip' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match 'atlas' -and $_.LastWriteTime -ge $Since -and
                       -not (Test-Path ($_.FullName + '.part')) } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

# Uses a recent AtlasLoot zip from Downloads, or opens CurseForge in the
# browser and waits (up to 5 minutes) for the download to finish.
function Get-AtlasLootZip {
    $downloads = Get-DownloadsFolder
    $zip = Find-AtlasLootZip $downloads (Get-Date).AddDays(-7)
    if ($zip) { Write-Host "  Using $($zip.Name) from your Downloads folder"; return $zip.FullName }

    $start = (Get-Date).AddSeconds(-5)
    Write-Host '  Opening CurseForge in your browser. The download starts after a few seconds;'
    Write-Host "  if it asks where to save, pick your Downloads folder ($downloads)."
    Start-Process $AtlasLootPage
    Write-Host '  Waiting for the download (up to 5 minutes)...'
    $deadline = (Get-Date).AddMinutes(5)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 2
        $zip = Find-AtlasLootZip $downloads $start
        if ($zip) {
            # Wait until the browser has finished writing it.
            do { $size = $zip.Length; Start-Sleep -Seconds 2; $zip.Refresh() } while ($zip.Length -ne $size)
            Write-Host "  Got $($zip.Name)"
            return $zip.FullName
        }
    }
    throw 'no AtlasLoot zip showed up in Downloads within 5 minutes'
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
            Install-AddonsFrom $qx $addOns
        } catch {
            Write-Host "  Skipped Questie: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host '  You can install it by hand from https://github.com/Questie/Questie/releases'
        }
    }

    # 3. AtlasLoot Classic Forever (from CurseForge, via the browser)
    if (-not $SkipAtlasLoot) {
        Write-Host ''
        Write-Host 'AtlasLoot' -ForegroundColor Cyan
        $existing = Get-ChildItem -Path $addOns -Directory -Filter 'AtlasLoot*' -ErrorAction SilentlyContinue
        if ($existing -and -not $UpdateAtlasLoot) {
            Write-Host '  Already installed (run with -UpdateAtlasLoot to reinstall).'
        } else {
            try {
                $zipPath = Get-AtlasLootZip
                $ax = Join-Path $env:TEMP ("fc-install-" + [guid]::NewGuid().ToString('N'))
                Expand-Archive -Path $zipPath -DestinationPath $ax -Force
                # Remove old AtlasLoot module folders so none are left over from an older version.
                $existing | ForEach-Object { Remove-Item -Recurse -Force $_.FullName }
                Install-AddonsFrom $ax $addOns
            } catch {
                Write-Host "  Skipped AtlasLoot: $($_.Exception.Message)" -ForegroundColor Yellow
                Write-Host "  Download it from $AtlasLootPage and run this again; it picks the zip up from Downloads."
            }
        }
    }

    # 4. Move other addons aside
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
Write-Host 'Start WoW Forever (or type /reload). On the character screen click AddOns and make sure'
Write-Host 'Forever Companion is ticked; tick "Load out of date AddOns" if needed. Then type /fc.'
