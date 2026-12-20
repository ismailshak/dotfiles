# .bootstrap/windows/bootstrap.ps1 - sets up Windows for development in a Debian WSL2 distro: WSL, .wslconfig, the distro's wsl.conf, Windows Terminal and its settings, VS Code, fonts.
#
# Run in PowerShell. It can run from a clone of this repo or straight from the web:
#   irm https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/windows/bootstrap.ps1 | iex
#
# Every step checks whether it already ran, so rerunning is safe.

# Everything runs in a script block so that, under iex, none of it leaks into the PowerShell session and `return` ends only the script.
& {
    $ErrorActionPreference = 'Stop'

    $Distro = 'Debian'
    $Repo = 'ismailshak/dotfiles'
    $FontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $FontRegistry = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $WslConfig = Join-Path $env:USERPROFILE '.wslconfig'
    $VSCodeCli = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd'
    $TerminalSettings = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
    # winget id, the name shown in the output, and the install scope. VS Code is per user because the WSL extension step and the Debian `code` link look under %LOCALAPPDATA%.
    $WingetApps = @(
        @('Microsoft.WindowsTerminal', 'Windows Terminal', $null),
        @('Microsoft.VisualStudioCode', 'VS Code', 'user')
    )

    function Write-Ok($Text) { Write-Host "  [ok] $Text" -ForegroundColor Green }
    function Write-Skip($Text) { Write-Host "  [--] $Text (already done)" -ForegroundColor DarkGray }
    function Write-Note($Text) { Write-Host "       $Text" -ForegroundColor DarkGray }

    # Step <label> <guard> <action>: skipped when the guard returns true, stops when the action throws
    function Step($Label, [scriptblock]$Guard, [scriptblock]$Action) {
        if (& $Guard) {
            Write-Skip $Label
            return
        }
        & $Action
        Write-Ok $Label
    }

    function Assert-Native($What) {
        if ($LASTEXITCODE -ne 0) { throw "$What failed with exit code $LASTEXITCODE" }
    }

    # wsl.exe prints UTF-16, which shows up here with a NUL after every character
    function Get-WslDistros { (wsl.exe --list --quiet) -replace "`0", '' | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() } }

    function Test-Winget($Id) {
        winget list --id $Id --exact --accept-source-agreements *> $null
        $LASTEXITCODE -eq 0
    }

    # The fonts in a clone of this repo, or the ones listed on GitHub when the script runs from the web. Source is a path or a download URL.
    function Get-FontList {
        $local = if ($PSScriptRoot) { Join-Path $PSScriptRoot '..\..\fonts' }
        if ($local -and (Test-Path $local)) {
            return Get-ChildItem $local -Filter *.otf | ForEach-Object {
                [pscustomobject]@{ Name = $_.Name; BaseName = $_.BaseName; Source = $_.FullName }
            }
        }
        # The parentheses unroll the array: Windows PowerShell 5.1 passes the whole JSON array down the pipeline as one object
        (Invoke-RestMethod "https://api.github.com/repos/$Repo/contents/fonts") |
            Where-Object { $_.name -like '*.otf' } |
            ForEach-Object {
                [pscustomobject]@{ Name = $_.name; BaseName = [IO.Path]::GetFileNameWithoutExtension($_.name); Source = $_.download_url }
            }
    }

    # A font installed another way (e.g. double-clicking it) has a registry value under a different name, so match on the file it points at
    function Test-FontRegistered($Path) {
        $props = Get-ItemProperty $FontRegistry -ErrorAction SilentlyContinue
        if (-not $props) { return $false }
        $leaf = Split-Path $Path -Leaf
        foreach ($p in $props.PSObject.Properties) {
            if ($p.Value -eq $Path -or $p.Value -eq $leaf) { return $true }
        }
        $false
    }

    function Test-FontsInstalled {
        foreach ($f in Get-FontList) {
            $dest = Join-Path $FontDir $f.Name
            if (-not (Test-Path $dest) -or -not (Test-FontRegistered $dest)) { return $false }
        }
        $true
    }

    # Skips a font file that already exists: Windows locks the files of loaded fonts, so overwriting one fails
    function Install-Fonts {
        New-Item -ItemType Directory -Force $FontDir | Out-Null
        if (-not (Test-Path $FontRegistry)) { New-Item $FontRegistry -Force | Out-Null }
        foreach ($f in Get-FontList) {
            $dest = Join-Path $FontDir $f.Name
            if (-not (Test-Path $dest)) {
                if ($f.Source -like 'http*') { Invoke-WebRequest $f.Source -OutFile $dest } else { Copy-Item $f.Source $dest }
            }
            if (-not (Test-FontRegistered $dest)) {
                New-ItemProperty $FontRegistry -Name "$($f.BaseName) (OpenType)" -Value $dest -PropertyType String -Force | Out-Null
            }
        }
    }

    # Half the machine's RAM, in whole GB
    function Get-WslMemory {
        $bytes = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory
        '{0}GB' -f [math]::Floor($bytes / 1GB / 2)
    }

    function Test-WslConfig {
        (Test-Path $WslConfig) -and ((Get-Content $WslConfig -Raw) -match '(?m)^networkingMode=mirrored')
    }

    function Write-WslConfig {
        if (Test-Path $WslConfig) {
            throw "$WslConfig already exists without networkingMode=mirrored. Add it under [wsl2] by hand."
        }
        Set-Content $WslConfig "[wsl2]`nnetworkingMode=mirrored`nmemory=$(Get-WslMemory)`n"
    }

    # terminal-settings.json from a clone of this repo, or from GitHub when the script runs from the web
    function Get-TerminalSnippet {
        $local = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'terminal-settings.json' }
        $text = if ($local -and (Test-Path $local)) {
            [IO.File]::ReadAllText($local)
        } else {
            (Invoke-WebRequest "https://raw.githubusercontent.com/$Repo/main/.bootstrap/windows/terminal-settings.json" -UseBasicParsing).Content
        }
        $text | ConvertFrom-Json
    }

    # Windows PowerShell 5.1 can't parse comments or trailing commas, which Terminal allows in settings.json
    function Read-TerminalSettings {
        try {
            [IO.File]::ReadAllText($TerminalSettings) | ConvertFrom-Json
        } catch {
            throw "$TerminalSettings has comments or trailing commas, which this script can't parse. Remove them, or merge terminal-settings.json by hand."
        }
    }

    function ConvertTo-SettingsJson($Settings) { $Settings | ConvertTo-Json -Depth 32 }

    # Copies From's values into Into, merging nested objects key by key so the settings From doesn't name stay
    function Merge-Object($Into, $From) {
        foreach ($p in $From.PSObject.Properties) {
            $current = $Into.PSObject.Properties[$p.Name]
            if ($current -and $current.Value -is [Management.Automation.PSCustomObject] -and $p.Value -is [Management.Automation.PSCustomObject]) {
                Merge-Object $current.Value $p.Value
            } else {
                $Into | Add-Member -NotePropertyName $p.Name -NotePropertyValue $p.Value -Force
            }
        }
    }

    # settings.json with the snippet merged in and the distro's profile as the default. Schemes are matched by name, so a changed snippet replaces them.
    function Get-MergedTerminalSettings($Snippet) {
        $settings = Read-TerminalSettings
        $schemes = @($settings.schemes | Where-Object { $_ -and $_.name -notin $Snippet.schemes.name }) + $Snippet.schemes
        $rest = $Snippet | Select-Object * -ExcludeProperty schemes
        Merge-Object $settings $rest
        $settings | Add-Member -NotePropertyName schemes -NotePropertyValue $schemes -Force
        $distroProfile = @($settings.profiles.list | Where-Object { $_.name -eq $Distro -and -not $_.hidden })[0]
        if ($distroProfile) { $settings | Add-Member -NotePropertyName defaultProfile -NotePropertyValue $distroProfile.guid -Force }
        $settings
    }

    function Test-TerminalSettings($Snippet) {
        (Test-Path $TerminalSettings) -and
            ((ConvertTo-SettingsJson (Get-MergedTerminalSettings $Snippet)) -eq (ConvertTo-SettingsJson (Read-TerminalSettings)))
    }

    # Terminal writes settings.json on its first launch, with a profile for each WSL distro it finds
    function Write-TerminalSettings($Snippet) {
        if (-not (Test-Path $TerminalSettings)) {
            Write-Note "opening Windows Terminal once so it creates its settings.json"
            Start-Process wt.exe
            $deadline = (Get-Date).AddSeconds(30)
            while (-not (Test-Path $TerminalSettings)) {
                if ((Get-Date) -gt $deadline) { throw "Windows Terminal didn't create $TerminalSettings" }
                Start-Sleep -Seconds 1
            }
            Start-Sleep -Seconds 2
        }
        $merged = Get-MergedTerminalSettings $Snippet
        if (-not @($merged.profiles.list | Where-Object { $_.guid -eq $merged.defaultProfile -and $_.name -eq $Distro })) {
            Write-Note "no $Distro profile in Windows Terminal yet: pick it as the default under Startup"
        }
        Copy-Item $TerminalSettings "$TerminalSettings.bak" -Force
        [IO.File]::WriteAllText($TerminalSettings, (ConvertTo-SettingsJson $merged), [Text.UTF8Encoding]::new($false))
    }

    # Runs a sh command in the distro as root and returns whether it succeeded. Out-Host keeps its output out of the return value.
    function Invoke-InDistro($Command) {
        wsl.exe -d $Distro -u root -e sh -c $Command | Out-Host
        $LASTEXITCODE -eq 0
    }

    # The same keys the Debian wsl module checks. git config edits them one by one, so the rest of the file stays.
    function Test-WslConf {
        Invoke-InDistro 'git config --file /etc/wsl.conf --type=bool --get boot.systemd 2>/dev/null | grep -qx true && git config --file /etc/wsl.conf --type=bool --get interop.appendWindowsPath 2>/dev/null | grep -qx false'
    }

    function Write-WslConf {
        $ok = Invoke-InDistro 'command -v git >/dev/null || { apt-get update -qq && apt-get install -y -qq git; } && git config --file /etc/wsl.conf boot.systemd true && git config --file /etc/wsl.conf interop.appendWindowsPath false'
        if (-not $ok) { throw "writing /etc/wsl.conf in $Distro failed" }
    }

    # systemd is PID 1 and the Windows PATH is off once the distro has restarted with wsl.conf
    function Test-DistroRestarted {
        Invoke-InDistro 'grep -qx systemd /proc/1/comm && ! echo $PATH | grep -q /mnt/c/'
    }

    Write-Host "`n- WSL"
    if ((Get-WslDistros) -contains $Distro) {
        Write-Skip "$Distro distro"
    } else {
        wsl.exe --install -d $Distro
        # 3010 means Windows needs a restart before the install finishes
        if ($LASTEXITCODE -notin 0, 3010) { throw "wsl --install failed with exit code $LASTEXITCODE" }
        if (-not ((Get-WslDistros) -contains $Distro)) {
            Write-Note "Restart Windows if it asks, then run this script again."
            return
        }
        Write-Ok "$Distro distro"
    }
    # .wslconfig applies only when the WSL VM starts, and wsl.conf when the distro does, so a change to either needs a full shutdown
    $changed = -not (Test-WslConfig) -or -not (Test-WslConf)
    Step '.wslconfig' { Test-WslConfig } { Write-WslConfig }
    Step "$Distro wsl.conf" { Test-WslConf } { Write-WslConf }
    Step 'restart WSL to apply them' { -not $changed -and (Test-DistroRestarted) } {
        Write-Note "wsl --shutdown also stops any other distro that is running"
        wsl.exe --shutdown
        Assert-Native 'wsl --shutdown'
    }

    Write-Host "`n- Windows apps"
    foreach ($app in $WingetApps) {
        $id, $name, $scope = $app
        Step $name { Test-Winget $id } {
            $scopeArgs = if ($scope) { '--scope', $scope } else { @() }
            winget install --id $id --exact --silent @scopeArgs --accept-package-agreements --accept-source-agreements
            Assert-Native "winget install $id"
        }
    }
    Step 'VS Code WSL extension' { (Test-Path $VSCodeCli) -and ((& $VSCodeCli --list-extensions) -contains 'ms-vscode-remote.remote-wsl') } {
        & $VSCodeCli --install-extension ms-vscode-remote.remote-wsl
        Assert-Native 'code --install-extension'
    }

    Write-Host "`n- Fonts"
    Step 'CommitMono Nerd Font' { Test-FontsInstalled } { Install-Fonts }

    Write-Host "`n- Windows Terminal"
    $TerminalSnippet = Get-TerminalSnippet
    Step "settings: font, Iceberg, $Distro as default" { Test-TerminalSettings $TerminalSnippet } { Write-TerminalSettings $TerminalSnippet }

    Write-Host "`nAll done. Next, bootstrap $Distro. Open it from here:"
    Write-Host "`n    wsl -d $Distro --cd ~" -ForegroundColor Cyan
    Write-Host "`nThen run, inside it:"
    Write-Host "`n    sudo apt-get update && sudo apt-get install -y wget" -ForegroundColor Cyan
    Write-Host "    wget -qO- https://raw.githubusercontent.com/$Repo/main/.bootstrap/install.sh | sh -s -- --wsl" -ForegroundColor Cyan
}
