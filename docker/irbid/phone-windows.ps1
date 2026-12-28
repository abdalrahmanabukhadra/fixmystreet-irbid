# Let phones on the same Wi-Fi open the Irbid preview, and show the address.
# In a normal PowerShell window, after the site is running, paste:
#
#   irm https://raw.githubusercontent.com/abdalrahmanabukhadra/fixmystreet-irbid/irbid/docker/irbid/phone-windows.ps1 | iex
#
# It checks the preview answers on port 8080, opens that port in Windows'
# firewall (Windows asks once for permission), and prints the addresses to
# type on the phone.

$RuleName = 'Irbid preview (phones on the Wi-Fi)'

function Say($text) { Write-Host ''; Write-Host "==> $text" -ForegroundColor Green }
function Stop-With($text) {
    Write-Host ''
    Write-Host "PROBLEM: $text" -ForegroundColor Red
    Write-Host 'Take a screenshot of this window and send it.' -ForegroundColor Red
    throw 'stopped'
}

function Open-IrbidForPhones {
    # 1. Is the phone door of the site running?
    Say 'Checking the site is running for phones...'
    $ok = $false
    try {
        $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 20 -Uri 'http://localhost:8080/'
        $ok = ($r.StatusCode -eq 200)
    } catch { }
    if (-not $ok) {
        Stop-With ('The site is not answering for phones yet. Open Docker Desktop, then paste the START line again ' +
                   '(it updates the site and adds the phone part), wait for "The site is running", then paste this line again.')
    }
    Write-Host '   OK'

    # 2. Open port 8080 in the Windows firewall (asks for permission once)
    Say 'Opening the Windows firewall for phones on your Wi-Fi...'
    $rule = Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue
    if ($rule) {
        Write-Host '   Already open.'
    } else {
        Write-Host '   Windows will ask "Do you want to allow this app to make changes to your device?". Click YES.' -ForegroundColor Yellow
        $cmd = "New-NetFirewallRule -DisplayName '$RuleName' -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow -Profile Any | Out-Null"
        try {
            Start-Process powershell -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList @('-NoProfile', '-Command', $cmd)
        } catch {
            Stop-With 'Windows did not give permission (you need to click YES). Paste this line again and click YES.'
        }
        if (-not (Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue)) {
            Stop-With 'The firewall was not opened. Paste this line again and click YES when Windows asks.'
        }
        Write-Host '   Done.'
    }

    # 3. This computer's address on the Wi-Fi
    $ips = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
                       $_.InterfaceAlias -notmatch 'vEthernet|WSL|Docker|Loopback|VirtualBox|VMware|Bluetooth' } |
        Sort-Object { if ($_.InterfaceAlias -match 'Wi-?Fi|Wireless|WLAN') { 0 } else { 1 } })
    if (-not $ips) { Stop-With 'This computer does not seem to be connected to a network.' }

    Write-Host ''
    Write-Host '=====================================================' -ForegroundColor Green
    Write-Host ' ON YOUR PHONE, type this address in the browser:' -ForegroundColor Green
    Write-Host ''
    Write-Host "     http://$($ips[0].IPAddress):8080" -ForegroundColor Yellow
    Write-Host ''
    Write-Host ' For English, use this one (it may not work on every router):'
    Write-Host "     http://en.$($ips[0].IPAddress).nip.io:8080"
    if ($ips.Count -gt 1) {
        Write-Host ''
        Write-Host ' If the first address does not open, try:'
        foreach ($ip in $ips[1..($ips.Count - 1)]) { Write-Host "     http://$($ip.IPAddress):8080   ($($ip.InterfaceAlias))" }
    }
    Write-Host ''
    Write-Host ' The phone must be on the SAME Wi-Fi as this computer (not a'
    Write-Host ' "guest" Wi-Fi), with mobile data off. Type http:// at the start.'
    Write-Host '=====================================================' -ForegroundColor Green
}

try { Open-IrbidForPhones } catch { if ($_.Exception.Message -ne 'stopped') { Write-Host $_ -ForegroundColor Red } }
