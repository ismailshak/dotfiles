# .bootstrap/windows/bootstrap.ps1 - sets up Windows for development in a Debian WSL2 distro: WSL, WezTerm, VS Code, fonts, .wslconfig.
#
# Run in PowerShell. It can run from a clone of this repo or straight from the web:
#   irm https://raw.githubusercontent.com/ismailshak/dotfiles/main/.bootstrap/windows/bootstrap.ps1 | iex
#
# Every step checks whether it already ran, so rerunning is safe. Run it again after bootstrapping Debian to set WEZTERM_CONFIG_FILE.

# Everything runs in a script block so that, under iex, none of it leaks into the PowerShell session and `return` ends only the script.
& {
    $ErrorActionPreference = 'Stop'

    $Distro = 'Debian'
    $Repo = 'ismailshak/dotfiles'
    $FontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $FontRegistry = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $WslConfig = Join-Path $env:USERPROFILE '.wslconfig'
    $VSCodeCli = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd'
    # winget id, the name shown in the output, and the install scope. VS Code is per user because the WSL extension step and the Debian `code` link look under %LOCALAPPDATA%.
    $WingetApps = @(
        @('wez.wezterm', 'WezTerm', $null),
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
        Invoke-RestMethod "https://api.github.com/repos/$Repo/contents/fonts" |
            Where-Object { $_.name -like '*.otf' } |
            ForEach-Object {
                [pscustomobject]@{ Name = $_.name; BaseName = [IO.Path]::GetFileNameWithoutExtension($_.name); Source = $_.download_url }
            }
    }

    function Test-FontsInstalled {
        foreach ($f in Get-FontList) {
            if (-not (Test-Path (Join-Path $FontDir $f.Name))) { return $false }
            if (-not (Get-ItemProperty $FontRegistry -Name "$($f.BaseName) (OpenType)" -ErrorAction SilentlyContinue)) { return $false }
        }
        $true
    }

    function Install-Fonts {
        New-Item -ItemType Directory -Force $FontDir | Out-Null
        foreach ($f in Get-FontList) {
            $dest = Join-Path $FontDir $f.Name
            if ($f.Source -like 'http*') { Invoke-WebRequest $f.Source -OutFile $dest } else { Copy-Item $f.Source $dest -Force }
            New-ItemProperty $FontRegistry -Name "$($f.BaseName) (OpenType)" -Value $dest -PropertyType String -Force | Out-Null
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

    # The WezTerm config in the Debian clone, which exists once the Debian bootstrap has run
    function Get-WezTermConfigPath {
        $user = (wsl.exe -d $Distro -- whoami) -replace "`0", '' | Select-Object -First 1
        if ($LASTEXITCODE -ne 0 -or -not $user) { return $null }
        "\\wsl.localhost\$Distro\home\$($user.Trim())\code\dotfiles\.config\wezterm\wezterm.lua"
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
    Step '.wslconfig' { Test-WslConfig } { Write-WslConfig }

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

    Write-Host "`n- WezTerm config"
    $weztermConfig = Get-WezTermConfigPath
    if ($weztermConfig -and (Test-Path $weztermConfig)) {
        Step 'WEZTERM_CONFIG_FILE' { [Environment]::GetEnvironmentVariable('WEZTERM_CONFIG_FILE', 'User') -eq $weztermConfig } {
            [Environment]::SetEnvironmentVariable('WEZTERM_CONFIG_FILE', $weztermConfig, 'User')
        }
    } else {
        Write-Note "The dotfiles clone isn't in $Distro yet. Bootstrap Debian, then run this script again to set WEZTERM_CONFIG_FILE."
    }

    Write-Host "`nAll done. Restart WezTerm to pick up the fonts and WEZTERM_CONFIG_FILE."
}
