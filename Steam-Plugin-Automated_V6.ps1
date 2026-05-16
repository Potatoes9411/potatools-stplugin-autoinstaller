#Requires -Version 5.1
$Host.UI.RawUI.WindowTitle = "Potatools Automatic Steam Plugin Installer V6 by Potatoes9411"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 > $null
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression

# ── Constants ────────────────────────────────────────────────────────────────
$PLUGIN_NAME    = "potatools-stplug"
$PLUGIN_REPO    = "Potatoes9411/potatools-stplugin"
$ML_COUNTDOWN   = 5   # seconds before Millennium auto-installs

# ── Logging ──────────────────────────────────────────────────────────────────
function Log {
    param ([string]$Type, [string]$Message, [boolean]$NoNewline = $false)
    $Type = $Type.ToUpper()
    $fg = switch ($Type) {
        "OK"   { "Green"    }
        "INFO" { "Cyan"     }
        "ERR"  { "Red"      }
        "WARN" { "Yellow"   }
        "LOG"  { "Magenta"  }
        "AUX"  { "DarkGray" }
        default { "White"   }
    }
    $date   = Get-Date -Format "HH:mm:ss"
    $prefix = if ($NoNewline) { "`r[$date] " } else { "[$date] " }
    Write-Host $prefix -ForegroundColor Cyan -NoNewline
    Write-Host "[$Type] $Message" -ForegroundColor $fg -NoNewline:$NoNewline
    if (-not $NoNewline) { Write-Host "" }
}

# ── Helpers ──────────────────────────────────────────────────────────────────
function Show-Banner {
    Clear-Host
    Write-Host " ██▓███   ▒█████  ▄▄▄█████▓ ▄▄▄     ▄▄▄█████▓ ▒█████   ▒█████   ██▓      ██████ " -ForegroundColor Red
    Write-Host "▓██░  ██▒▒██▒  ██▒▓  ██▒ ▓▒▒████▄   ▓  ██▒ ▓▒▒██▒  ██▒▒██▒  ██▒▓██▒    ▒██    ▒ " -ForegroundColor Red
    Write-Host "▓██░ ██▓▒▒██░  ██▒▒ ▓██░ ▒░▒██  ▀█▄ ▒ ▓██░ ▒░▒██░  ██▒▒██░  ██▒▒██░    ░ ▓██▄   " -ForegroundColor Red
    Write-Host "▒██▄█▓▒ ▒▒██   ██░░ ▓██▓ ░ ░██▄▄▄▄██░ ▓██▓ ░ ▒██   ██░▒██   ██░▒██░      ▒   ██▒" -ForegroundColor Red
    Write-Host "▒██▒ ░  ░░ ████▓▒░  ▒██▒ ░  ▓█   ▓██▒ ▒██▒ ░ ░ ████▓▒░░ ████▓▒░░██████▒▒██████▒▒" -ForegroundColor DarkRed
    Write-Host "▒▓▒░ ░  ░░ ▒░▒░▒░   ▒ ░░    ▒▒   ▓▒█░ ▒ ░░   ░ ▒░▒░▒░ ░ ▒░▒░▒░ ░ ▒░▓  ░▒ ▒▓▒ ▒ ░" -ForegroundColor DarkRed
    Write-Host "░▒ ░       ░ ▒ ▒░     ░      ▒   ▒▒ ░   ░      ░ ▒ ▒░   ░ ▒ ▒░ ░ ░ ▒  ░░ ░▒  ░ ░" -ForegroundColor DarkRed
    Write-Host "░░       ░ ░ ░ ▒    ░        ░   ▒    ░      ░ ░ ░ ▒  ░ ░ ░ ▒    ░ ░   ░  ░  ░  " -ForegroundColor DarkRed
    Write-Host "             ░ ░                 ░  ░            ░ ░      ░ ░      ░  ░      ░  " -ForegroundColor DarkRed
    Write-Host "==========================" -ForegroundColor White
}

function Show-Menu {
    Show-Banner
    Write-Host "1) " -ForegroundColor Red -NoNewline
    Write-Host "Install "  -ForegroundColor DarkRed -NoNewline
    Write-Host "The "      -ForegroundColor Red -NoNewline
    Write-Host "Plugin"    -ForegroundColor White

    Write-Host "2) " -ForegroundColor Red -NoNewline
    Write-Host "Uninstall " -ForegroundColor DarkYellow -NoNewline
    Write-Host "The "       -ForegroundColor Yellow -NoNewline
    Write-Host "Plugin"     -ForegroundColor Red

    Write-Host "3) " -ForegroundColor Magenta -NoNewline
    Write-Host "Exit "     -ForegroundColor DarkMagenta -NoNewline
    Write-Host "the "      -ForegroundColor White -NoNewline
    Write-Host "Installer" -ForegroundColor Magenta
}

function Get-SteamPath {
    # Try HKCU SteamPath first, then HKLM WOW6432Node InstallPath
    $p = $null
    try { $p = (Get-ItemProperty "HKCU:\Software\Valve\Steam"                       -ErrorAction Stop).SteamPath    } catch {}
    if (-not $p) {
    try { $p = (Get-ItemProperty "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam"            -ErrorAction Stop).InstallPath  } catch {}
    }
    if (-not $p) {
    try { $p = (Get-ItemProperty "HKLM:\SOFTWARE\Valve\Steam"                        -ErrorAction Stop).InstallPath  } catch {}
    }
    if (-not $p) { Log "ERR" "Steam path not found in registry." }
    return $p
}

function Pause-Continue { Read-Host "`nPress Enter to return to menu" | Out-Null }

# ── SteamTools detection (DLL-based, most reliable) ─────────────────────────
function Test-SteamTools {
    param ([string]$SteamPath)
    foreach ($dll in @("dwmapi.dll", "xinput1_4.dll")) {
        if (-not (Test-Path (Join-Path $SteamPath $dll))) { return $false }
    }
    return $true
}

# ── Millennium config: enable plugin in ext/config.json ─────────────────────
function Enable-PluginInConfig {
    param ([string]$SteamPath, [string]$PluginName)

    $configPath = Join-Path $SteamPath "ext\config.json"

    if (-not (Test-Path $configPath)) {
        New-Item -Path (Split-Path $configPath) -ItemType Directory -Force | Out-Null
        @{
            plugins = @{ enabledPlugins = @($PluginName) }
            general = @{ checkForMillenniumUpdates = $false }
        } | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
        Log "OK" "Created ext/config.json and enabled $PluginName"
        return
    }

    $cfg = (Get-Content $configPath -Raw -Encoding UTF8) | ConvertFrom-Json

    # Ensure general section
    if (-not $cfg.PSObject.Properties["general"]) {
        $cfg | Add-Member -MemberType NoteProperty -Name "general" -Value ([PSCustomObject]@{}) -Force
    }
    $cfg.general | Add-Member -MemberType NoteProperty -Name "checkForMillenniumUpdates" -Value $false -Force

    # Ensure plugins section
    if (-not $cfg.PSObject.Properties["plugins"]) {
        $cfg | Add-Member -MemberType NoteProperty -Name "plugins" -Value ([PSCustomObject]@{ enabledPlugins = @() }) -Force
    }
    if (-not $cfg.plugins.PSObject.Properties["enabledPlugins"]) {
        $cfg.plugins | Add-Member -MemberType NoteProperty -Name "enabledPlugins" -Value @() -Force
    }

    $list = @($cfg.plugins.enabledPlugins)
    if ($list -notcontains $PluginName) {
        $list += $PluginName
        $cfg.plugins.enabledPlugins = $list
    }

    $cfg | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
    Log "OK" "Plugin '$PluginName' enabled in ext/config.json"
}

# ── Install ──────────────────────────────────────────────────────────────────
function Install-Plugin {
    Clear-Host

    # Resolve Steam path early — needed by almost every step
    $steamPath = Get-SteamPath
    if (-not $steamPath) { Pause-Continue; return }
    Log "INFO" "Steam path: $steamPath"

    # Kill Steam before touching anything
    Log "WARN" "Stopping Steam..."
    Get-Process steam -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1

    # ── Step 0: 7-Zip ────────────────────────────────────────────────────────
    Write-Host ""
    Log "INFO" "Step 0: Ensuring 7-Zip is installed"

    $sevenZip = $null
    foreach ($c in @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe")) {
        if (Test-Path $c) { $sevenZip = $c; break }
    }

    if (-not $sevenZip) {
        Log "WARN" "7-Zip not found — installing automatically..."
        $installer = "$env:TEMP\7z-setup.exe"
        Invoke-WebRequest -Uri "https://7-zip.org/a/7z2501-x64.exe" -OutFile $installer -UseBasicParsing
        Start-Process -FilePath $installer -ArgumentList "/S" -Wait
        Remove-Item $installer -Force -ErrorAction SilentlyContinue
        foreach ($c in @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe")) {
            if (Test-Path $c) { $sevenZip = $c; break }
        }
        if (-not $sevenZip) {
            Log "ERR" "Failed to install 7-Zip. Please install manually from https://7-zip.org"
            Pause-Continue; return
        }
    }
    Log "OK" "7-Zip ready: $sevenZip"

    # ── Step 1: SteamTools ───────────────────────────────────────────────────
    Write-Host ""
    Log "INFO" "Step 1: SteamTools"

    if (Test-SteamTools $steamPath) {
        Log "INFO" "SteamTools already installed — skipping."
    } else {
        Log "ERR" "SteamTools not found."

        # Download the installer script, filter out UI noise / restarts / exits,
        # then run it silently in-process (avoids child-process exit killing us)
        $stInstalled = $false
        for ($attempt = 1; $attempt -le 5; $attempt++) {
            Log "WARN" "Press any key to install SteamTools (attempt $attempt/5), or close this window to cancel."
            [void][System.Console]::ReadKey($true)
            Write-Host ""
            Log "WARN" "Installing SteamTools..."

            try {
                $raw = Invoke-RestMethod "https://steam.run" -ErrorAction Stop
                $filtered = ($raw -split "`n" | Where-Object {
                    -not (($_ -imatch "Start-Process" -and $_ -imatch "steam") -or
                          ($_ -imatch "steam\.exe") -or
                          ($_ -imatch "Start-Sleep" -or $_ -imatch "Write-Host") -or
                          ($_ -imatch "\bcls\b" -or $_ -imatch "\bexit\b") -or
                          ($_ -imatch "Stop-Process" -and -not ($_ -imatch "Get-Process")))
                }) -join "`n"
                Invoke-Expression $filtered *> $null
            } catch {
                Log "ERR" "Failed to fetch/run SteamTools installer: $_"
            }

            if (Test-SteamTools $steamPath) {
                Log "OK" "SteamTools installed successfully."
                $stInstalled = $true
                break
            } else {
                Log "ERR" "SteamTools installation failed — retrying..."
            }
        }

        if (-not $stInstalled) {
            Log "ERR" "Could not install SteamTools after 5 attempts. Please install manually from https://steam.run"
            Pause-Continue; return
        }
    }

    # ── Step 2: Millennium ───────────────────────────────────────────────────
    Write-Host ""
    Log "INFO" "Step 2: Millennium"

    $mlInstalled = (Test-Path (Join-Path $steamPath "millennium.dll")) -and
                   (Test-Path (Join-Path $steamPath "python311.dll"))

    if ($mlInstalled) {
        Log "INFO" "Millennium already installed — skipping."
    } else {
        Log "ERR" "Millennium not found. Installation will begin in $ML_COUNTDOWN seconds."
        Log "WARN" "Press any key to cancel."

        $cancelled = $false
        for ($i = $ML_COUNTDOWN; $i -ge 0; $i--) {
            if ([Console]::KeyAvailable) {
                [void][Console]::ReadKey($true)
                Write-Host ""
                Log "ERR" "Millennium installation cancelled."
                $cancelled = $true
                break
            }
            Log "LOG" "Installing Millennium in $i second(s)... Press any key to cancel." $true
            Start-Sleep -Seconds 1
        }
        Write-Host ""

        if (-not $cancelled) {
            Log "INFO" "Fetching latest Millennium release from GitHub..."
            try {
                $mlRelease = Invoke-RestMethod "https://api.github.com/repos/SteamClientHomebrew/Millennium/releases/latest" -ErrorAction Stop
                $mlAsset   = $mlRelease.assets | Where-Object { $_.name -like "*windows*x86_64*.zip" } | Select-Object -First 1
                if (-not $mlAsset) { throw "No Windows zip asset found." }
            } catch {
                Log "ERR" "Failed to fetch Millennium release info: $_"
                Pause-Continue; return
            }

            Log "LOG" "Downloading $($mlAsset.name)..."
            $mlZip = "$env:TEMP\millennium-windows.zip"
            try {
                Invoke-WebRequest -Uri $mlAsset.browser_download_url -OutFile $mlZip -UseBasicParsing -ErrorAction Stop
            } catch {
                Log "ERR" "Download failed: $_"
                Pause-Continue; return
            }

            Log "LOG" "Extracting into Steam directory..."
            & $sevenZip x $mlZip "-o$steamPath" -y | Out-Null
            Remove-Item $mlZip -Force -ErrorAction SilentlyContinue

            if (Test-Path (Join-Path $steamPath "millennium.dll")) {
                Log "OK" "Millennium installed."
            } else {
                Log "ERR" "millennium.dll not found after extraction — install may have failed."
                Pause-Continue
            }
        }
    }

    # ── Step 3: Plugin ───────────────────────────────────────────────────────
    Write-Host ""
    Log "INFO" "Step 3: Potatools plugin"

    # Ensure plugins directory exists
    $pluginsRoot = Join-Path $steamPath "plugins"
    if (-not (Test-Path $pluginsRoot)) {
        New-Item -Path $pluginsRoot -ItemType Directory -Force | Out-Null
    }

    # Check if plugin already installed by reading plugin.json in each folder
    $pluginDir = Join-Path $pluginsRoot $PLUGIN_NAME
    foreach ($dir in Get-ChildItem -Path $pluginsRoot -Directory -ErrorAction SilentlyContinue) {
        $pj = Join-Path $dir.FullName "plugin.json"
        if (Test-Path $pj) {
            try {
                $pjData = Get-Content $pj -Raw | ConvertFrom-Json
                if ($pjData.name -eq $PLUGIN_NAME) {
                    Log "INFO" "Plugin already installed at $($dir.FullName) — updating in-place."
                    $pluginDir = $dir.FullName
                    break
                }
            } catch {}
        }
    }

    Log "LOG" "Fetching latest release from GitHub..."
    try {
        $release     = Invoke-RestMethod "https://api.github.com/repos/$PLUGIN_REPO/releases/latest" -ErrorAction Stop
        $downloadUrl = $release.assets[0].browser_download_url
    } catch {
        Log "ERR" "Failed to fetch release info: $_"
        Pause-Continue; return
    }
    Log "AUX" "URL: $downloadUrl"

    $pluginArchive = "$env:TEMP\potatools-stplugin.zip"
    Log "LOG" "Downloading plugin..."
    try {
        Invoke-WebRequest -Uri $downloadUrl -OutFile $pluginArchive -UseBasicParsing -ErrorAction Stop
    } catch {
        Log "ERR" "Download failed: $_"
        Pause-Continue; return
    }

    if (-not (Test-Path $pluginArchive)) {
        Log "ERR" "Archive not found after download."
        Pause-Continue; return
    }

    if (-not (Test-Path $pluginDir)) {
        New-Item -Path $pluginDir -ItemType Directory -Force | Out-Null
    }

    Log "LOG" "Extracting plugin..."
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead($pluginArchive)
        foreach ($entry in $zip.Entries) {
            $dest = Join-Path $pluginDir $entry.FullName
            if ($entry.FullName.EndsWith('/') -or $entry.FullName.EndsWith('\')) { continue }
            $parentDir = Split-Path $dest -Parent
            [System.IO.Directory]::CreateDirectory($parentDir) | Out-Null
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $true)
        }
        $zip.Dispose()
    } catch {
        if ($zip) { $zip.Dispose() }
        Log "WARN" "Native extraction failed ($($_.Exception.Message)) — trying Expand-Archive..."
        try {
            Expand-Archive -Path $pluginArchive -DestinationPath $pluginDir -Force
        } catch {
            Log "ERR" "Extraction failed: $_"
            Pause-Continue; return
        }
    }
    Remove-Item $pluginArchive -Force -ErrorAction SilentlyContinue
    Log "OK" "Plugin extracted to $pluginDir"

    # ── Step 4: Enable plugin in Millennium config ───────────────────────────
    Write-Host ""
    Log "INFO" "Step 4: Enabling plugin in Millennium config"
    Enable-PluginInConfig -SteamPath $steamPath -PluginName $PLUGIN_NAME

    # ── Step 5: Steam cleanup (beta branch / x32 / cfg) ─────────────────────
    Write-Host ""
    Log "INFO" "Step 5: Steam cleanup"

    $betaPath = Join-Path $steamPath "package\beta"
    if (Test-Path $betaPath) {
        Remove-Item $betaPath -Recurse -Force -ErrorAction SilentlyContinue
        Log "OK" "Removed Steam beta branch lock."
    }

    $cfgPath = Join-Path $steamPath "steam.cfg"
    if (Test-Path $cfgPath) {
        Remove-Item $cfgPath -Force -ErrorAction SilentlyContinue
        Log "OK" "Removed steam.cfg."
    }

    foreach ($regPath in @(
        "HKCU:\Software\Valve\Steam",
        "HKLM:\SOFTWARE\Valve\Steam",
        "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam"
    )) {
        Remove-ItemProperty -Path $regPath -Name "SteamCmdForceX86" -ErrorAction SilentlyContinue
    }
    Log "OK" "Cleared SteamCmdForceX86 registry keys."

    # ── Step 6: Restart Steam ────────────────────────────────────────────────
    Write-Host ""
    Log "INFO" "Step 6: Starting Steam"
    $steamExe = Join-Path $steamPath "steam.exe"
    Start-Process $steamExe -ArgumentList "-clearbeta"
    Log "OK" "Steam launched with -clearbeta."

    # ── Done ─────────────────────────────────────────────────────────────────
    Write-Host ""
    Log "OK" "All done! Potatools is installed and enabled."
    Log "INFO" "If Steam takes longer to start than usual the first time, that's normal — don't touch anything."
    Log "INFO" "Join the Discord if you need help: https://discord.gg/xybumeRUY4"
    Write-Host ""
    Log "AUX" "Returning to main menu in 5 seconds..."
    Start-Sleep -Seconds 5
}

# ── Uninstall ────────────────────────────────────────────────────────────────
function Uninstall-Plugin {
    Clear-Host

    $steamPath = Get-SteamPath
    if (-not $steamPath) { Pause-Continue; return }
    Log "INFO" "Steam path: $steamPath"

    $pluginDir = Join-Path $steamPath "plugins\$PLUGIN_NAME"
    $webkitDir = Join-Path $steamPath "steamui\PotatoTools"

    if (-not (Test-Path $pluginDir) -and -not (Test-Path $webkitDir)) {
        Log "WARN" "Potatools is not installed."
        Pause-Continue; return
    }

    Log "WARN" "Stopping Steam..."
    Get-Process steam -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1

    if (Test-Path $pluginDir) {
        Remove-Item $pluginDir -Recurse -Force
        Log "OK" "Removed plugin folder."
    }
    if (Test-Path $webkitDir) {
        Remove-Item $webkitDir -Recurse -Force
        Log "OK" "Removed webkit folder."
    }

    # Remove from Millennium config
    $configPath = Join-Path $steamPath "ext\config.json"
    if (Test-Path $configPath) {
        try {
            $cfg  = (Get-Content $configPath -Raw -Encoding UTF8) | ConvertFrom-Json
            $list = @($cfg.plugins.enabledPlugins) | Where-Object { $_ -ne $PLUGIN_NAME }
            $cfg.plugins.enabledPlugins = $list
            $cfg | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
            Log "OK" "Removed plugin from Millennium config."
        } catch {
            Log "WARN" "Could not update ext/config.json: $_"
        }
    }

    $steamExe = Join-Path $steamPath "steam.exe"
    Start-Process $steamExe -ArgumentList "-clearbeta"
    Log "OK" "Steam restarted."
    Log "OK" "Potatools uninstalled successfully."

    Start-Sleep -Seconds 3
    Clear-Host
}

# ── Main loop ────────────────────────────────────────────────────────────────
while ($true) {
    Show-Menu
    $choice = Read-Host " "
    switch ($choice.Trim()) {
        "1" { Install-Plugin   }
        "2" { Uninstall-Plugin }
        "3" { exit             }
        default { <# invalid — redraw menu #> }
    }
}
