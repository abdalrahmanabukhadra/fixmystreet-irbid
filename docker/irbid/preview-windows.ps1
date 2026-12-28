# Preview the Irbid site on a Windows computer, in one step.
# In a normal (not Administrator) PowerShell window, paste:
#
#   irm https://raw.githubusercontent.com/abdalrahmanabukhadra/fixmystreet-irbid/irbid/docker/irbid/preview-windows.ps1 | iex
#
# Needs Git for Windows and Docker Desktop. Running it again updates the
# code and starts the site again.

$Repo  = 'https://github.com/abdalrahmanabukhadra/fixmystreet-irbid.git'
$Dir   = Join-Path $HOME 'fixmystreet-irbid'
$Files = @('-f', 'docker/irbid/compose.yml', '-f', 'docker/irbid/compose.preview.yml')

function Say($text) { Write-Host ''; Write-Host "==> $text" -ForegroundColor Green }
function Stop-With($text) {
    Write-Host ''
    Write-Host "PROBLEM: $text" -ForegroundColor Red
    Write-Host 'Take a screenshot of this window and send it.' -ForegroundColor Red
    throw 'stopped'
}

# This computer's address on the Wi-Fi (or cable), for phones on the same network.
function Get-LanIp {
    try {
        return Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop |
            Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
                           $_.InterfaceAlias -notmatch 'vEthernet|WSL|Docker|Loopback|VirtualBox|VMware|Bluetooth' } |
            Sort-Object { if ($_.InterfaceAlias -match 'Wi-?Fi|Wireless|WLAN') { 0 } else { 1 } } |
            Select-Object -First 1 -ExpandProperty IPAddress
    } catch { return $null }
}

# Write LAN_IP into docker/irbid/.env, so the phone address gets a certificate.
function Set-LanIp($ip) {
    $envFile = 'docker/irbid/.env'
    $lines = @(Get-Content $envFile | Where-Object { $_ -notmatch '^LAN_IP=' })
    if ($ip) { $lines += "LAN_IP=$ip" }
    Set-Content -Path $envFile -Value $lines -Encoding ascii
}

function Start-IrbidPreview {
    # 1. The two programs
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Start-Process 'https://git-scm.com/download/win'
        Stop-With 'Git is not installed. Install it from the page that just opened (keep every default option), then close this window, open a new PowerShell window and paste the line again.'
    }
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Start-Process 'https://www.docker.com/products/docker-desktop/'
        Stop-With 'Docker Desktop is not installed. Install it from the page that just opened, restart the computer if it asks, open Docker Desktop once, then paste the line again.'
    }

    # 2. Docker Desktop must be running
    docker info *> $null
    if ($LASTEXITCODE -ne 0) {
        Say 'Starting Docker Desktop (this can take a minute or two)...'
        if ($env:ProgramFiles) {
            $exe = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
            if (Test-Path $exe) { Start-Process $exe }
        }
        for ($i = 0; $i -lt 60; $i++) {
            Start-Sleep -Seconds 5
            docker info *> $null
            if ($LASTEXITCODE -eq 0) { break }
        }
        if ($LASTEXITCODE -ne 0) { Stop-With 'Docker Desktop is not running. Open it from the Start menu, wait until it says it is running, then paste the line again.' }
    }

    # 3. The code, in your home folder
    if (Test-Path (Join-Path $Dir '.git')) {
        Say "Updating the code in $Dir"
        Set-Location $Dir
        git checkout irbid
        git pull
    } else {
        Say "Downloading the code to $Dir"
        Set-Location $HOME
        git clone $Repo $Dir
        if ($LASTEXITCODE -ne 0) { Stop-With 'Could not download the code.' }
        Set-Location $Dir
        git checkout irbid
    }
    if ($LASTEXITCODE -ne 0) { Stop-With 'Could not get the irbid version of the code.' }
    git config submodule.commonlib.url https://github.com/mysociety/commonlib.git
    git -c core.autocrlf=false submodule update --init commonlib
    if ($LASTEXITCODE -ne 0) { Stop-With 'Could not download the commonlib part of the code.' }
    # Git for Windows gives files Windows line endings by default, and then
    # commonlib's scripts cannot run inside the (Linux) container. This repo
    # turns that off in .gitattributes, but commonlib does not: turn it off
    # there and write its files out again (also repairs an earlier download).
    git -C commonlib config core.autocrlf false
    git -C commonlib rm -r -q --cached .
    git -C commonlib reset -q --hard
    if ($LASTEXITCODE -ne 0) { Stop-With 'Could not fix the line endings in commonlib.' }

    if (-not (Test-Path 'docker/irbid/.env')) {
        Copy-Item 'docker/irbid/preview.env' 'docker/irbid/.env'
    }
    $ip = Get-LanIp
    Set-LanIp $ip

    # 4. Build and start (slow the first time)
    Say 'Building and starting the site. The FIRST time this takes 15 to 40 minutes. Leave this window open.'
    docker compose @Files up -d --build --wait
    if ($LASTEXITCODE -ne 0) { Stop-With 'The site did not start. If the message above mentions port 80 or 443, another program is using it: close it (often Skype or IIS) and paste the line again.' }

    # 5. Demo staff and sample reports (safe to repeat)
    Say 'Adding demo staff and sample reports...'
    docker compose @Files run --rm app bin/irbid/seed --commit
    if ($LASTEXITCODE -ne 0) { Stop-With 'Could not add the demo data.' }

    # 6. The address for phones on the same Wi-Fi
    $PhoneUrl = $null
    if ($ip) { $PhoneUrl = "https://${ip}:8443" }

    # 7. Open it
    Start-Process 'https://irbid.localhost'
    Start-Process 'http://localhost:8025'
    Write-Host ''
    Write-Host '=====================================================' -ForegroundColor Green
    Write-Host ' The site is running.' -ForegroundColor Green
    Write-Host ''
    Write-Host ' Arabic:   https://irbid.localhost'
    Write-Host ' English:  https://en.irbid.localhost'
    Write-Host '   (the browser warns about the certificate: click'
    Write-Host '    "Advanced", then "Continue" / "Proceed")'
    Write-Host ''
    Write-Host ' Staff login:  supervisor@irbid.example'
    Write-Host ' Password:     irbid-demo-2026'
    Write-Host ' Staff pages:  https://irbid.localhost/admin'
    Write-Host ''
    Write-Host ' Emails the site sends:  http://localhost:8025'
    Write-Host ''
    if ($PhoneUrl) {
        Write-Host ' ON YOUR PHONE (connected to the same Wi-Fi as this computer):' -ForegroundColor Yellow
        Write-Host "   $PhoneUrl" -ForegroundColor Yellow
        Write-Host '   (the phone warns about the certificate: tap "Advanced", then'
        Write-Host '    "Proceed"; then allow the site to use your location)'
        Write-Host '   The first time, also paste this line to let phones in'
        Write-Host '   (Windows asks for permission once: click Yes):'
        Write-Host '   irm https://raw.githubusercontent.com/abdalrahmanabukhadra/fixmystreet-irbid/irbid/docker/irbid/phone-windows.ps1 | iex'
        Write-Host ''
    }
    Write-Host ' To stop it: Docker Desktop > Containers > irbid > Stop'
    Write-Host '=====================================================' -ForegroundColor Green
}

try { Start-IrbidPreview } catch { if ($_.Exception.Message -ne 'stopped') { Write-Host $_ -ForegroundColor Red } }
