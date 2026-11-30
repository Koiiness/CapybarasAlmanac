# Installs or updates Capybaras' Almanac (formerly Forever Companion) in WoW: Forever's AddOns folder (Windows).
# Run it with "Update Capybaras Almanac.bat" (double-click). Safe to run any time:
# it only replaces the CapybarasAlmanac addon folder. Your settings and notes
# live in WTF; the first time, they're copied over from Forever Companion
# (nothing is deleted). If anything goes wrong, your current version stays installed.
#
#   -Dev   install the latest work in progress (the main branch) instead of
#          the latest release. For testing; guildmates don't need it.
#   -Branch <name>  install an experiment branch (testing only).

param([switch]$Dev, [string]$Branch)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow
$releaseZip = 'https://github.com/Koiiness/CapybarasAlmanac/releases/latest/download/CapybarasAlmanac.zip'
$mainZip = 'https://github.com/Koiiness/CapybarasAlmanac/archive/refs/heads/main.zip'
if ($Branch) { $Dev = $true; $mainZip = "https://github.com/Koiiness/CapybarasAlmanac/archive/refs/heads/$Branch.zip" }
$configFile = Join-Path $PSScriptRoot 'wow-forever-path.txt'

# Accepts the _forever_ folder itself, or a folder that contains it
# (e.g. "World of Warcraft"). Returns the _forever_ path or $null.
function Resolve-Forever([string]$path) {
    if (-not $path -or -not (Test-Path $path)) { return $null }
    if ((Split-Path $path -Leaf) -eq '_forever_') { return $path }
    $inside = Join-Path $path '_forever_'
    if (Test-Path $inside) { return $inside }
    return $null
}

function Find-Forever {
    if (Test-Path $configFile) {
        $saved = Resolve-Forever ((Get-Content $configFile -Raw).Trim())
        if ($saved) { return $saved }
    }
    # Common install folders on every drive.
    foreach ($drive in Get-PSDrive -PSProvider FileSystem) {
        foreach ($sub in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft',
                         'World of Warcraft', 'Games\World of Warcraft', 'Battle.net\World of Warcraft') {
            $found = Resolve-Forever (Join-Path $drive.Root $sub)
            if ($found) { return $found }
        }
    }
    # Ask, until the pick is right or the user cancels.
    Add-Type -AssemblyName System.Windows.Forms
    while ($true) {
        $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
        $dialog.Description = 'Pick your "World of Warcraft" folder (the one that contains _forever_)'
        if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
        $found = Resolve-Forever $dialog.SelectedPath
        if ($found) { return $found }
        [System.Windows.Forms.MessageBox]::Show(
            "That folder doesn't contain WoW: Forever (a folder named _forever_). Please pick your World of Warcraft folder.",
            'Capybaras Almanac') | Out-Null
    }
}

$tmp = $null
try {
    $forever = Find-Forever
    if (-not $forever) {
        Write-Host 'No WoW: Forever folder picked; nothing was changed.'
        exit 1
    }
    Set-Content -Path $configFile -Value $forever
    # WoW writes your settings when it quits: install with the game closed,
    # so nothing from this session is lost.
    while (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like ($forever + '\*') }) {
        Write-Host 'WoW: Forever is running. Please quit the game fully, then press Enter here.'
        Read-Host | Out-Null
    }
    $addons = Join-Path $forever 'Interface\AddOns'
    New-Item -ItemType Directory -Force -Path $addons | Out-Null

    $tmp = Join-Path $env:TEMP ('capybarasalmanac-update-' + [guid]::NewGuid().ToString())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    $zip = Join-Path $tmp 'capybarasalmanac.zip'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    if ($Dev) {
        $branchName = if ($Branch) { $Branch } else { 'main' }
        Write-Host "Downloading the latest work in progress ($branchName) from GitHub..."
        # GitHub caches branch zips for a few minutes after a push, so ask for
        # the branch's newest commit and download exactly that one.
        $url = $mainZip
        try {
            $sha = Invoke-RestMethod -Uri "https://api.github.com/repos/Koiiness/CapybarasAlmanac/commits/$branchName" -Headers @{ Accept = 'application/vnd.github.sha' } -UseBasicParsing
            if ("$sha" -match '^[0-9a-f]{40}$') {
                $url = "https://github.com/Koiiness/CapybarasAlmanac/archive/$sha.zip"
                Write-Host ('Newest commit: ' + "$sha".Substring(0, 7))
            }
        } catch { }
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    } else {
        Write-Host "Downloading the latest Capybaras' Almanac release from GitHub..."
        try {
            Invoke-WebRequest -Uri $releaseZip -OutFile $zip -UseBasicParsing
        } catch {
            Write-Host 'No release found; using the latest version on GitHub instead.'
            Invoke-WebRequest -Uri $mainZip -OutFile $zip -UseBasicParsing
        }
    }
    Expand-Archive -Path $zip -DestinationPath $tmp

    # The addon is the folder holding CapybarasAlmanac.toc, wherever it is in the zip.
    $toc = Get-ChildItem -Path $tmp -Recurse -Filter 'CapybarasAlmanac.toc' | Select-Object -First 1
    if (-not $toc) { throw 'Could not find the addon inside the download.' }
    $source = $toc.DirectoryName

    # Install next to the old copy first, then swap, so a failure never leaves you without it.
    $dest = Join-Path $addons 'CapybarasAlmanac'
    $staging = Join-Path $addons 'CapybarasAlmanac.new'
    if (Test-Path $staging) { Remove-Item -Path $staging -Recurse -Force }
    Copy-Item -Path $source -Destination $staging -Recurse
    if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
    Rename-Item -Path $staging -NewName 'CapybarasAlmanac'

    # Renamed from Forever Companion: remove the old addon folder (so it
    # doesn't load twice) and copy its saved settings across, once.
    # Only ours: another, unrelated addon is also called "Forever Companion".
    $old = Join-Path $addons 'ForeverCompanion'
    $oldToc = Join-Path $old 'ForeverCompanion.toc'
    $renamed = (Test-Path $oldToc) -and (Select-String -Path $oldToc -Pattern '^## Author: Koiiness' -Quiet)
    if ($renamed) { Remove-Item -Path $old -Recurse -Force }
    $wtf = Join-Path $forever 'WTF\Account'
    if (Test-Path $wtf) {
        Get-ChildItem -Path $wtf -Directory | ForEach-Object {
            $sv = Join-Path $_.FullName 'SavedVariables'
            $from = Join-Path $sv 'ForeverCompanion.lua'
            $to = Join-Path $sv 'CapybarasAlmanac.lua'
            # Same data under the new name (the file has a line "ForeverCompanionDB = {").
            # Copy when there's no new file yet, or the new one was only just
            # started (marked fresh) before the old data came across.
            $utf8 = New-Object System.Text.UTF8Encoding($false)
            $fresh = (Test-Path $to) -and ([System.IO.File]::ReadAllText($to, $utf8) -match '\["fresh"\] = true')
            if ((Test-Path $from) -and ((-not (Test-Path $to)) -or $fresh)) {
                # UTF-8 without a byte-order mark, exactly as WoW wrote it.
                $text = [System.IO.File]::ReadAllText($from, $utf8)
                # Only our own old data (another addon shares the old name).
                if ($text -match '\["dbVersion"\]' -or $text -match '\["trainingDB"\]') {
                    if (Test-Path $to) { Copy-Item -Path $to -Destination ($to + '.bak') -Force }
                    $text = $text -replace '(?m)^ForeverCompanionDB = ', 'CapybarasAlmanacDB = '
                    [System.IO.File]::WriteAllText($to, $text, $utf8)
                }
            }
        }
    }

    $version = (Select-String -Path (Join-Path $dest 'CapybarasAlmanac.toc') -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value
    Write-Host ''
    Write-Host "Capybaras Almanac $version is installed in:"
    Write-Host "  $dest"
    if ($renamed) {
        # WoW only finds a new addon folder when the game starts.
        Write-Host 'Forever Companion is now Capybaras Almanac. If the game is running, quit it fully and start it again (a /reload is not enough this time).'
    } else {
        Write-Host 'If the game is running, type /reload in chat and press Enter.'
    }
    Write-Host '(Installed into the wrong place? Delete wow-forever-path.txt next to this file and run it again.)'
}
catch {
    Write-Host ''
    Write-Host "Couldn't update Capybaras' Almanac: $($_.Exception.Message)"
    Write-Host 'Check your internet connection and run this again. Your current version is still installed.'
    exit 1
}
finally {
    if ($tmp) { Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
