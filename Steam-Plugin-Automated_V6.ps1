#Requires -Version 5.1
$Host.UI.RawUI.WindowTitle = "Potatools Automatic Steam Plugin Installer V6 by Potatoes9411"

# ── Helpers ─────────────────────────────────────────────────────────────────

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
    try {
        $p = (Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -Name "SteamPath" -ErrorAction Stop).SteamPath
        if ($p) { return $p }
    } catch {}
    Write-Host "Steam path not found in registry." -ForegroundColor Red
    return $null
}

function Pause-Continue { Read-Host "Press Enter to return to menu" | Out-Null }

# ── Install ──────────────────────────────────────────────────────────────────

function Install-Plugin {
    Clear-Host

    # ── Step 0: 7-Zip ────────────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Step 0: Ensure 7-Zip is installed" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""

    $sevenZip = $null
    foreach ($candidate in @(
        "$env:ProgramFiles\7-Zip\7z.exe",
        "${env:ProgramFiles(x86)}\7-Zip\7z.exe"
    )) {
        if (Test-Path $candidate) { $sevenZip = $candidate; break }
    }

    if (-not $sevenZip) {
        Write-Host "7-Zip not found. Installing automatically..." -ForegroundColor Yellow
        Write-Host ""
        $installer = "$env:TEMP\7z-setup.exe"
        Invoke-WebRequest -Uri "https://7-zip.org/a/7z2501-x64.exe" -OutFile $installer -UseBasicParsing
        Start-Process -FilePath $installer -ArgumentList "/S" -Wait
        Remove-Item $installer -Force -ErrorAction SilentlyContinue

        foreach ($candidate in @(
            "$env:ProgramFiles\7-Zip\7z.exe",
            "${env:ProgramFiles(x86)}\7-Zip\7z.exe"
        )) {
            if (Test-Path $candidate) { $sevenZip = $candidate; break }
        }

        if (-not $sevenZip) {
            Write-Host "Failed to install 7-Zip. Please install manually from https://7-zip.org" -ForegroundColor Red
            Pause-Continue; return
        }
    }

    Write-Host "7-Zip ready: $sevenZip" -ForegroundColor Green
    Start-Sleep -Seconds 2
    Clear-Host

    # ── Step 1: SteamTools ───────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Step 1: Install SteamTools" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""

    # Check if SteamTools is already installed
    $stInstalled = $false
    if (Get-Service -Name "SteamToolsService" -ErrorAction SilentlyContinue) { $stInstalled = $true }
    if (-not $stInstalled) {
        $stPaths = @(
            "$env:ProgramFiles\SteamTools",
            "${env:ProgramFiles(x86)}\SteamTools",
            "$env:LocalAppData\SteamTools"
        )
        foreach ($p in $stPaths) { if (Test-Path $p) { $stInstalled = $true; break } }
    }
    if (-not $stInstalled) {
        $stReg = Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall","HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue |
            Get-ItemProperty -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like "*SteamTools*" }
        if ($stReg) { $stInstalled = $true }
    }

    if ($stInstalled) {
        Write-Host "SteamTools is already installed — skipping." -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    } else {
        Write-Host "Running SteamTools installer via: irm steam.run | iex" -ForegroundColor Gray
        Write-Host ""
        Start-Sleep -Seconds 2
        # Run in a child process so steam.run's exit call doesn't kill this script
        Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"irm steam.run | iex`"" -Wait
        Write-Host "SteamTools installation complete." -ForegroundColor Green
        Start-Sleep -Seconds 2
    }
    Clear-Host

    # ── Step 2: Millennium ───────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Magenta
    Write-Host "Step 2: Install Millennium" -ForegroundColor Magenta
    Write-Host "==========================" -ForegroundColor Magenta
    Write-Host ""

    # Check if Millennium is already installed
    $mlInstalled = $false
    $mlSteamPath = Get-SteamPath
    if ($mlSteamPath) {
        $mlIndicators = @(
            "$mlSteamPath\millennium.dll",
            "$mlSteamPath\plugins",
            "$mlSteamPath\ext\data\cache"
        )
        foreach ($p in $mlIndicators) { if (Test-Path $p) { $mlInstalled = $true; break } }
    }
    if (-not $mlInstalled) {
        $mlReg = Get-ChildItem "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall","HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue |
            Get-ItemProperty -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like "*Millennium*" }
        if ($mlReg) { $mlInstalled = $true }
    }

    if ($mlInstalled) {
        Write-Host "Millennium is already installed — skipping." -ForegroundColor Yellow
        Start-Sleep -Seconds 2
    } else {
        # Verify the install script URL is reachable before attempting
        Write-Host "Checking Millennium installer URL..." -ForegroundColor Magenta
        $mlUrl = 'https://steambrew.app/install.ps1'
        try {
            $mlCheck = Invoke-WebRequest -Uri $mlUrl -Method Head -UseBasicParsing -ErrorAction Stop
            if ($mlCheck.StatusCode -ne 200) { throw "HTTP $($mlCheck.StatusCode)" }
        } catch {
            Write-Host ""
            Write-Host "ERROR: Millennium installer URL returned an error ($_)" -ForegroundColor Red
            Write-Host "Visit https://steambrew.app to install manually, then re-run this script." -ForegroundColor Yellow
            Pause-Continue; return
        }

        Write-Host "Installing Millennium..." -ForegroundColor Magenta
        Write-Host ""
        Start-Sleep -Seconds 2
        # Run in a child process so any exit call doesn't kill this script
        Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"irm '$mlUrl' | iex`"" -Wait

        # Verify installation succeeded by re-checking indicators
        $mlSuccess = $false
        if ($mlSteamPath) {
            foreach ($p in $mlIndicators) { if (Test-Path $p) { $mlSuccess = $true; break } }
        }

        if ($mlSuccess) {
            Write-Host "Millennium installation complete." -ForegroundColor Green
        } else {
            Write-Host ""
            Write-Host "WARNING: Millennium installer ran but no Millennium files were detected." -ForegroundColor Red
            Write-Host "It may have failed silently. Check https://steambrew.app and install manually if needed." -ForegroundColor Yellow
            Pause-Continue
        }
        Start-Sleep -Seconds 2
    }
    Clear-Host

    # ── Step 3: Download plugin archive ─────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Step 3: Download plugin archive" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Fetching latest release info from GitHub..." -ForegroundColor White
    Start-Sleep -Seconds 2

    try {
        $release     = Invoke-RestMethod -Uri "https://api.github.com/repos/Potatoes9411/potatools-stplugin/releases/latest"
        $downloadUrl = $release.assets[0].browser_download_url
    } catch {
        Write-Host "Failed to fetch release info: $_" -ForegroundColor Red
        Pause-Continue; return
    }

    Write-Host "Found download URL: $downloadUrl" -ForegroundColor White
    Write-Host ""
    Start-Sleep -Seconds 2

    $pluginArchive = "$env:TEMP\potatools-stplugin.rar"
    Invoke-WebRequest -Uri $downloadUrl -OutFile $pluginArchive -UseBasicParsing
    Clear-Host
    Write-Host "Plugin download complete." -ForegroundColor Green
    Start-Sleep -Seconds 2
    Clear-Host

    # ── Locate Steam path ────────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Locate Steam Path" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""
    Start-Sleep -Seconds 1

    $steamPath = Get-SteamPath
    if (-not $steamPath) { Pause-Continue; return }

    Write-Host "Steam path found: $steamPath" -ForegroundColor Green
    Start-Sleep -Seconds 2
    Clear-Host

    # ── Extract plugin ───────────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Extract plugin" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""

    $pluginDir = "$steamPath\plugins\potatools-stplug"
    if (-not (Test-Path $pluginDir)) { New-Item -ItemType Directory -Path $pluginDir -Force | Out-Null }

    Write-Host "Extracting plugin files with 7-Zip..." -ForegroundColor White
    Start-Sleep -Seconds 1
    & $sevenZip x $pluginArchive "-o$pluginDir" -y
    Clear-Host
    Write-Host "Plugin extraction complete." -ForegroundColor Green
    Start-Sleep -Seconds 2
    Clear-Host

    # ── Restart Steam ────────────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Restart Steam" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Restarting Steam..." -ForegroundColor White
    Write-Host ""
    Start-Sleep -Seconds 2

    Stop-Process -Name "steam" -Force -ErrorAction SilentlyContinue
    Start-Process "$steamPath\steam.exe"

    Write-Host "Enabling Plugin Automatically..." -ForegroundColor White
    Write-Host ""
    Start-Process "steam://millennium/settings/plugins"
    Start-Process "steam://millennium/settings/plugins/enable/potatools-stplug"
    Start-Sleep -Seconds 2
    Clear-Host
    Write-Host "Plugin Automatically Enabled (if it fails just manually enable it.)..." -ForegroundColor Green
    Start-Sleep -Seconds 2

    # ── Cleanup ──────────────────────────────────────────────────────────────
    Write-Host "==========================" -ForegroundColor Green
    Write-Host "Delete Leftover Files" -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Deleting leftover installation files..." -ForegroundColor White
    Start-Sleep -Seconds 2
    Remove-Item $pluginArchive -Force -ErrorAction SilentlyContinue
    Write-Host "Done." -ForegroundColor Green
    Start-Sleep -Seconds 2
    Clear-Host

    Write-Host "==========================" -ForegroundColor Green
    Write-Host "All tasks completed." -ForegroundColor Green
    Write-Host "==========================" -ForegroundColor Green
    Write-Host ""
    Write-Host "Thank you for using Potatoes9411's Potatools Automatic Steam Plugin Installer V6!" -ForegroundColor White
    Write-Host ""
    Write-Host "If you have any questions or need support please join the Discord: https://discord.gg/xybumeRUY4" -ForegroundColor White
    Write-Host ""
    Write-Host "Returning to main menu in 5 seconds..." -ForegroundColor Gray
    Start-Sleep -Seconds 5
}

# ── Uninstall ────────────────────────────────────────────────────────────────

function Uninstall-Plugin {
    Clear-Host
    Write-Host "------------------------------------------------" -ForegroundColor Red
    Write-Host "Search For Steam Installation Path Via Registry" -ForegroundColor Red
    Write-Host "------------------------------------------------" -ForegroundColor Red
    Write-Host ""
    Start-Sleep -Seconds 1

    $steamPath = Get-SteamPath
    if (-not $steamPath) { Pause-Continue; return }

    Write-Host "Steam path found: $steamPath" -ForegroundColor Green
    Start-Sleep -Seconds 2

    $pluginDir  = "$steamPath\plugins\potatools-stplug"
    $webkitDir  = "$steamPath\steamui\PotatoTools"

    if (Test-Path $pluginDir) {
        Write-Host "Uninstalling Potatools Steam Tools Plugin..." -ForegroundColor Yellow
        Start-Sleep -Seconds 2
        Remove-Item $pluginDir -Recurse -Force
        if (Test-Path $webkitDir) { Remove-Item $webkitDir -Recurse -Force }
        Start-Sleep -Seconds 2
        Write-Host "Restarting Steam to apply changes..." -ForegroundColor White
        Start-Sleep -Seconds 2
        Stop-Process -Name "steam" -Force -ErrorAction SilentlyContinue
        Start-Process "$steamPath\steam.exe"
        Start-Sleep -Seconds 2
        Write-Host "Steam restarted." -ForegroundColor Green
        Write-Host "Plugin uninstalled successfully." -ForegroundColor Green
    } elseif (Test-Path $webkitDir) {
        Write-Host "Restarting Steam to apply changes..." -ForegroundColor White
        Start-Sleep -Seconds 2
        Stop-Process -Name "steam" -Force -ErrorAction SilentlyContinue
        Start-Process "$steamPath\steam.exe"
        Start-Sleep -Seconds 2
        Write-Host "Steam restarted." -ForegroundColor Green
    } else {
        Write-Host "Potatools Steam Tools Plugin is not installed." -ForegroundColor Yellow
    }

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
