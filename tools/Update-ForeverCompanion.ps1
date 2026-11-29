# Updates Forever Companion from GitHub into WoW: Forever's AddOns folder (Windows).
# Run it with "Update Forever Companion.bat" (double-click). Safe to run any time:
# it only replaces the ForeverCompanion addon folder; your settings and notes
# live in WTF and are not touched.

$ErrorActionPreference = 'Stop'
$repoZip = 'https://github.com/Koiiness/ForeverCompanion/archive/refs/heads/main.zip'

# Where WoW: Forever is installed: remembered after the first run.
$configFile = Join-Path $PSScriptRoot 'wow-forever-path.txt'
$forever = $null
if (Test-Path $configFile) {
    $forever = (Get-Content $configFile -Raw).Trim()
    if (-not (Test-Path $forever)) { $forever = $null }
}
if (-not $forever) {
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'World of Warcraft\_forever_'),
        (Join-Path $env:ProgramFiles 'World of Warcraft\_forever_'),
        'C:\World of Warcraft\_forever_',
        'D:\World of Warcraft\_forever_',
        'D:\Games\World of Warcraft\_forever_',
        'E:\World of Warcraft\_forever_'
    )
    $forever = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}
if (-not $forever) {
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = 'Pick your World of Warcraft\_forever_ folder'
    if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        Write-Host 'No folder picked; nothing was changed.'
        exit 1
    }
    $forever = $dialog.SelectedPath
}
Set-Content -Path $configFile -Value $forever

$addons = Join-Path $forever 'Interface\AddOns'
New-Item -ItemType Directory -Force -Path $addons | Out-Null

$tmp = Join-Path $env:TEMP ('forevercompanion-update-' + [guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'forevercompanion.zip'
    Write-Host 'Downloading the latest Forever Companion from GitHub...'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $repoZip -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $tmp

    # The download contains ForeverCompanion-main\ForeverCompanion\ (the addon).
    $source = Get-ChildItem -Path $tmp -Directory |
        ForEach-Object { Join-Path $_.FullName 'ForeverCompanion' } |
        Where-Object { Test-Path (Join-Path $_ 'ForeverCompanion.toc') } |
        Select-Object -First 1
    if (-not $source) { throw 'Could not find the addon inside the download.' }

    $dest = Join-Path $addons 'ForeverCompanion'
    if (Test-Path $dest) { Remove-Item -Path $dest -Recurse -Force }
    Copy-Item -Path $source -Destination $dest -Recurse

    $version = (Select-String -Path (Join-Path $dest 'ForeverCompanion.toc') -Pattern '^## Version:\s*(.+)$').Matches[0].Groups[1].Value
    Write-Host ''
    Write-Host "Forever Companion $version is installed in:"
    Write-Host "  $dest"
    Write-Host 'If the game is running, type /reload to load it.'
}
finally {
    Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
