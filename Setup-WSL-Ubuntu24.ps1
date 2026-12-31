#requires -Version 5.1
<#
WSL Ubuntu 24.04 - One-file setup.
Safe: never unregisters, resets, or deletes an existing distro.
Run in Windows PowerShell. Elevation is requested automatically.
#>
$ErrorActionPreference = 'Stop'
$Distro = 'Ubuntu-24.04'
$TaskName = 'Ubuntu-24.04 KeepAlive'
$WslExe = Join-Path $env:WINDIR 'System32\wsl.exe'

function Write-Step([string]$Message) { Write-Host "`n=== $Message ===" -ForegroundColor Cyan }
function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Invoke-Wsl {
    param([string[]]$WslArgs, [switch]$AllowFailure)
    $output = & $script:WslExe @WslArgs 2>&1
    $code = $LASTEXITCODE
    if (-not $AllowFailure -and $code -ne 0) {
        throw "WSL command failed (exit $code): wsl.exe $($WslArgs -join ' ')`n$($output -join "`n")"
    }
    return ,@($output)
}
function Get-WslDistroNames {
    $raw = Invoke-Wsl -WslArgs @('--list', '--quiet') -AllowFailure
    $joined = ($raw -join "`n") -replace "`0", ""
    return @($joined -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}
function Set-IniValue {
    param([string]$Content,[string]$Section,[string]$Key,[string]$Value)
    $lines = [System.Collections.Generic.List[string]]::new()
    if ($Content) { foreach ($line in ($Content -split "`r?`n")) { $lines.Add($line) } }
    $sectionPattern = '^\s*\[' + [regex]::Escape($Section) + '\]\s*$'
    $sectionIndex = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $sectionPattern) { $sectionIndex = $i; break } }
    if ($sectionIndex -lt 0) {
        if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -ne '') { $lines.Add('') }
        $lines.Add("[$Section]"); $lines.Add("$Key=$Value")
        return ($lines -join "`n").TrimEnd() + "`n"
    }
    $nextSection = $lines.Count
    for ($i = $sectionIndex + 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\[.+\]\s*$') { $nextSection = $i; break } }
    $keyPattern = '^\s*' + [regex]::Escape($Key) + '\s*='
    for ($i = $sectionIndex + 1; $i -lt $nextSection; $i++) {
        if ($lines[$i] -match $keyPattern) { $lines[$i] = "$Key=$Value"; return ($lines -join "`n").TrimEnd() + "`n" }
    }
    $lines.Insert($nextSection, "$Key=$Value")
    return ($lines -join "`n").TrimEnd() + "`n"
}
function ConvertTo-PlainText([Security.SecureString]$Secure) {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}
function Set-LinuxPasswordFromStdin([string]$UserName, [string]$Password) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:WslExe
    $psi.Arguments = "-d $script:Distro -u root --exec /usr/sbin/chpasswd"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    [void]$process.Start()
    $process.StandardInput.WriteLine("${UserName}:$Password")
    $process.StandardInput.Close()
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) { throw "Gagal mengatur password Linux. $stderr $stdout" }
}

try {
    Write-Host 'WSL Ubuntu 24.04 automatic setup' -ForegroundColor Green
    if (-not (Test-Admin)) {
        Write-Step 'Meminta hak Administrator'
        $args = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`""
        Start-Process -FilePath 'powershell.exe' -ArgumentList $args -Verb RunAs
        exit
    }

    Write-Step 'Memeriksa fitur Windows'
    $needReboot = $false
    foreach ($feature in @('Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform')) {
        $state = (Get-WindowsOptionalFeature -Online -FeatureName $feature).State
        Write-Host "$feature : $state"
        if ($state -ne 'Enabled') { Enable-WindowsOptionalFeature -Online -FeatureName $feature -All -NoRestart | Out-Host; $needReboot = $true }
    }
    if ($needReboot) {
        Write-Host "`nFitur Windows baru diaktifkan. Restart Windows, lalu jalankan script ini sekali lagi." -ForegroundColor Yellow
        Read-Host 'Tekan Enter untuk keluar'
        exit 3010
    }

    Write-Step 'Memeriksa dan memperbarui WSL'
    Write-Host 'Script revision: v13 / KeepAlive launcher validation / independent task query / persistent diagnostics' -ForegroundColor DarkGray
    $versionOutput = & $WslExe --version 2>&1
    $versionExit = $LASTEXITCODE
    $versionText = ($versionOutput -join "`n")
    $modernWsl = ($versionExit -eq 0)

    if (-not $modernWsl) {
        Write-Host 'WSL modern belum terdeteksi. Mencoba memasang paket Microsoft.WSL melalui WinGet terlebih dahulu...' -ForegroundColor Yellow
        $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
        $wingetText = ''
        $wingetExit = $null

        if ($winget) {
            $wingetOutput = & winget.exe install --exact --id Microsoft.WSL --source winget --accept-source-agreements --accept-package-agreements 2>&1
            $wingetExit = $LASTEXITCODE
            $wingetText = ($wingetOutput -join "`n")
            $wingetOutput | Out-Host

            if ($wingetExit -ne 0) {
                Write-Host 'Perintah WinGet install belum berhasil. Mencoba jalur upgrade untuk menangani paket yang mungkin sudah terdaftar...' -ForegroundColor Yellow
                $wingetUpgradeOutput = & winget.exe upgrade --exact --id Microsoft.WSL --source winget --accept-source-agreements --accept-package-agreements 2>&1
                $wingetUpgradeExit = $LASTEXITCODE
                $wingetUpgradeText = ($wingetUpgradeOutput -join "`n")
                $wingetUpgradeOutput | Out-Host
                $wingetText = "$wingetText`n$wingetUpgradeText"
                $wingetExit = $wingetUpgradeExit
            }

            if ($wingetText -match '(?i)restart is required|restart required|reboot required|restart your computer|restart to complete') {
                Write-Host "`nWinGet memasang/memperbarui WSL dan Windows meminta restart." -ForegroundColor Yellow
                Write-Host 'Restart Windows, login kembali, lalu jalankan ulang script yang sama. Jangan uninstall atau unregister Ubuntu.' -ForegroundColor Yellow
                Read-Host 'Tekan Enter untuk keluar'
                exit 3010
            }

            Start-Sleep -Seconds 2
            $versionOutput = & $WslExe --version 2>&1
            $versionExit = $LASTEXITCODE
            $versionText = ($versionOutput -join "`n")
            $modernWsl = ($versionExit -eq 0)

            if ($modernWsl) {
                Write-Host 'Paket WSL berhasil terdeteksi setelah proses WinGet.' -ForegroundColor Green
            } else {
                Write-Host 'WinGet belum membuat CLI WSL modern terdeteksi. Beralih ke pembaruan langsung WSL sebagai fallback...' -ForegroundColor Yellow
            }
        } else {
            $wingetText = 'winget.exe tidak tersedia.'
            Write-Host 'WinGet tidak tersedia. Beralih ke pembaruan langsung WSL sebagai fallback...' -ForegroundColor Yellow
        }

        if (-not $modernWsl) {
            $webUpdateOutput = & $WslExe --update --web-download 2>&1
            $webUpdateExit = $LASTEXITCODE
            $webUpdateText = ($webUpdateOutput -join "`n")
            $webUpdateOutput | Out-Host

            if ($webUpdateText -match '(?i)finishing an upgrade|restart is required|restart required|reboot required|restart your computer') {
                Write-Host "`nPembaruan WSL sedang diselesaikan dan Windows meminta restart." -ForegroundColor Yellow
                Write-Host 'Restart Windows, login kembali, lalu jalankan ulang script. Jangan uninstall atau unregister Ubuntu.' -ForegroundColor Yellow
                Read-Host 'Tekan Enter untuk keluar'
                exit 3010
            }

            $versionOutput = & $WslExe --version 2>&1
            $versionExit = $LASTEXITCODE
            $versionText = ($versionOutput -join "`n")
            $modernWsl = ($versionExit -eq 0)
        }

        if (-not $modernWsl) {
            throw "WSL modern belum berhasil dipasang/dideteksi. WinGet exit: $wingetExit. Web update exit: $webUpdateExit. Periksa sumber WinGet, koneksi internet, atau Windows Update; restart jika diminta. Detail: $versionText"
        }
    } else {
        Write-Host (($versionOutput | Select-Object -First 5) -join "`n")
        Write-Host 'WSL modern sudah terdeteksi. Pembaruan otomatis dilewati agar setup ulang tidak memicu upgrade berulang.' -ForegroundColor Green
    }

    Write-Step 'Memeriksa apakah WSL masih menyelesaikan upgrade'
    $preflightOutput = & $WslExe --list --quiet 2>&1
    $preflightExit = $LASTEXITCODE
    $preflightText = ($preflightOutput -join "`n")
    if ($preflightText -match '(?i)finishing (an )?upgrade|upgrade is (in )?progress|restart (is )?required|reboot required') {
        Write-Host "`nWSL masih menyelesaikan upgrade dan belum siap menerima perintah." -ForegroundColor Yellow
        Write-Host 'Restart Windows satu kali, tunggu Windows siap, lalu jalankan ulang installer. Update WSL tidak akan diulang jika WSL modern sudah terpasang.' -ForegroundColor Yellow
        Read-Host 'Tekan Enter untuk keluar'
        exit 3010
    }
    if ($preflightExit -ne 0) {
        throw "Pemeriksaan kesiapan WSL gagal: $preflightText"
    }

    Write-Step 'Mengatur WSL 2 sebagai default'
    & $WslExe --set-default-version 2 2>&1 | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'Tidak dapat mengatur WSL 2 sebagai default.' }

    Write-Step 'Memeriksa Ubuntu 24.04'
    $distros = Get-WslDistroNames
    if ($distros -notcontains $Distro) {
        & $WslExe --install -d $Distro --web-download --no-launch 2>&1 | Out-Host
        if ($LASTEXITCODE -ne 0) { & $WslExe --install -d $Distro --no-launch 2>&1 | Out-Host }
        if ($LASTEXITCODE -ne 0) { throw 'Instalasi Ubuntu gagal. Periksa koneksi internet, proxy, atau VPN.' }
        Start-Sleep -Seconds 5
        $distros = Get-WslDistroNames
    }
    if ($distros -notcontains $Distro) { throw 'Ubuntu belum muncul di daftar WSL. Periksa wsl --list --verbose.' }

    Write-Step 'Konfigurasi akun Linux'
    $null = Invoke-Wsl -WslArgs @('-d', $Distro, '-u', 'root', '--exec', '/bin/bash', '-lc', 'id -u')

    $existingUid1000 = (& $WslExe -d $Distro -u root --exec /bin/bash -lc "getent passwd 1000 | cut -d: -f1" 2>$null | Out-String).Trim()
    if (-not $existingUid1000) {
        do {
            $LinuxUser = Read-Host 'Username Linux (huruf kecil, angka, _ atau -)'
            if ($LinuxUser -notmatch '^[a-z_][a-z0-9_-]*[$]?$') {
                Write-Host 'Username tidak valid.' -ForegroundColor Yellow
                $LinuxUser = $null
            }
        } until ($LinuxUser)

        $userExists = & $WslExe -d $Distro -u root --exec /usr/bin/id -u $LinuxUser 2>$null
        if ($LASTEXITCODE -eq 0) {
            throw "Username '$LinuxUser' sudah digunakan, tetapi bukan akun UID 1000. Periksa akun Ubuntu sebelum melanjutkan."
        }

        $null = Invoke-Wsl -WslArgs @('-d', $Distro, '-u', 'root', '--exec', '/usr/sbin/useradd', '-m', '-s', '/bin/bash', '-G', 'sudo', $LinuxUser)
        Write-Host "Akun '$LinuxUser' berhasil dibuat." -ForegroundColor Green
    } else {
        $LinuxUser = $existingUid1000
        Write-Host "Akun Linux yang ditemukan: '$LinuxUser' (UID 1000)." -ForegroundColor Green
        Write-Host 'Password akun ini akan disetel sesuai password yang dimasukkan sekarang.' -ForegroundColor Yellow
    }

    $passwordSet = $false
    for ($attempt = 1; $attempt -le 3 -and -not $passwordSet; $attempt++) {
        $securePassword = Read-Host "Masukkan password Linux untuk '$LinuxUser'" -AsSecureString
        $securePassword2 = Read-Host 'Ulangi password Linux' -AsSecureString
        $password = ConvertTo-PlainText $securePassword
        $password2 = ConvertTo-PlainText $securePassword2

        if ($password -ne $password2) {
            $password = $null
            $password2 = $null
            Write-Host 'Password tidak sama. Silakan ulangi.' -ForegroundColor Yellow
            continue
        }
        if ([string]::IsNullOrWhiteSpace($password) -or $password.Contains(':') -or $password.Contains("`n") -or $password.Contains("`r")) {
            $password = $null
            $password2 = $null
            throw 'Password kosong atau mengandung karakter yang tidak didukung (titik dua atau baris baru).'
        }

        try {
            Set-LinuxPasswordFromStdin -UserName $LinuxUser -Password $password
            $check = & $WslExe -d $Distro -u root --exec /bin/bash -lc "id -u '$LinuxUser' >/dev/null 2>&1 && passwd -S '$LinuxUser' | cut -d' ' -f2" 2>&1
            if ($LASTEXITCODE -ne 0 -or (($check -join '').Trim() -notmatch '^P$')) {
                throw "Pemeriksaan status password gagal: $($check -join ' ')"
            }
            $passwordSet = $true
            Write-Host "Password untuk '$LinuxUser' berhasil disetel dan diverifikasi." -ForegroundColor Green
        } catch {
            if ($attempt -ge 3) { throw }
            Write-Host "Gagal menyetel/memverifikasi password: $($_.Exception.Message)" -ForegroundColor Yellow
            Write-Host 'Silakan coba masukkan password kembali.' -ForegroundColor Yellow
        } finally {
            $password = $null
            $password2 = $null
        }
    }
    if (-not $passwordSet) { throw 'Password Linux belum berhasil disetel.' }

    Write-Step 'Mengaktifkan systemd dan default user'
    $currentWslConf = (& $WslExe -d $Distro -u root --exec /bin/bash -lc 'cat /etc/wsl.conf 2>/dev/null' 2>$null | Out-String)
    $newWslConf = Set-IniValue -Content $currentWslConf -Section 'boot' -Key 'systemd' -Value 'true'
    $newWslConf = Set-IniValue -Content $newWslConf -Section 'user' -Key 'default' -Value $LinuxUser
    $wslConfB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($newWslConf))
    $writeWslConf = "echo '$wslConfB64' | base64 -d > /etc/wsl.conf"
    $null = Invoke-Wsl -WslArgs @('-d', $Distro, '-u', 'root', '--exec', '/bin/bash', '-lc', $writeWslConf)

    Write-Step 'Mengatur timeout idle WSL'
    $wslConfigPath = Join-Path $env:USERPROFILE '.wslconfig'
    $configContent = ''
    if (Test-Path $wslConfigPath) {
        $configContent = Get-Content -Raw -Path $wslConfigPath
        Copy-Item $wslConfigPath "$wslConfigPath.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    }
    $configContent = Set-IniValue -Content $configContent -Section 'general' -Key 'instanceIdleTimeout' -Value '-1'
    $configContent = Set-IniValue -Content $configContent -Section 'wsl2' -Key 'vmIdleTimeout' -Value '-1'
    [System.IO.File]::WriteAllText($wslConfigPath, $configContent, (New-Object System.Text.UTF8Encoding($false)))

    Write-Step 'Pengaturan daya saat charger terpasang (AC)'
    $powercfg = Join-Path $env:WINDIR 'System32\powercfg.exe'
    $powerCommands = @(
        @('/change', 'monitor-timeout-ac', '5'),
        @('/change', 'standby-timeout-ac', '0'),
        @('/change', 'hibernate-timeout-ac', '0'),
        @('/setacvalueindex', 'SCHEME_CURRENT', 'SUB_BUTTONS', 'LIDACTION', '0'),
        @('/setactive', 'SCHEME_CURRENT')
    )
    foreach ($powerArgs in $powerCommands) {
        & $powercfg @powerArgs 2>&1 | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Gagal menerapkan powercfg $($powerArgs -join ' ')" }
    }

    Write-Step 'Mengaktifkan service yang tersedia'
    foreach ($service in @('ssh', 'cron', 'tailscaled', 'onvif-agent')) {
        # Jalankan command Linux tanpa membiarkan stderr native menjadi
        # NativeCommandError yang menghentikan Windows PowerShell 5.1.
        $probeOutput = Invoke-Wsl -WslArgs @('-d', $Distro, '-u', 'root', '--exec', '/bin/bash', '-lc', "systemctl list-unit-files --type=service --no-legend '$service.service' 2>/dev/null | grep -q '$service.service'") -AllowFailure
        $probeExit = $LASTEXITCODE
        if ($probeExit -eq 0) {
            $serviceOutput = Invoke-Wsl -WslArgs @('-d', $Distro, '-u', 'root', '--exec', '/bin/bash', '-lc', "systemctl enable --now '$service.service'") -AllowFailure
            $serviceExit = $LASTEXITCODE
            if ($serviceExit -eq 0) {
                Write-Host "$service enabled." -ForegroundColor Green
            } else {
                Write-Host "$service ditemukan tetapi gagal diaktifkan (exit $serviceExit); setup dilanjutkan." -ForegroundColor Yellow
                if ($serviceOutput) { $serviceOutput | ForEach-Object { Write-Host $_ -ForegroundColor DarkYellow } }
            }
        } else {
            Write-Host "$service tidak ditemukan atau pemeriksaan gagal (exit $probeExit); dilewati." -ForegroundColor DarkGray
        }
    }

    Write-Step 'Membuat KeepAlive tersembunyi dan Scheduled Task At log on'
    $keepAliveDirectory = Join-Path $env:ProgramData 'WSL-Setup'
    $keepAliveVbs = Join-Path $keepAliveDirectory 'KeepAlive.vbs'
    $keepAliveLog = Join-Path $keepAliveDirectory 'KeepAlive-setup.log'
    $wscriptExe = Join-Path $env:WINDIR 'System32\wscript.exe'
    $schtasksExe = Join-Path $env:WINDIR 'System32\schtasks.exe'

    # Simpan diagnostik agar kegagalan pembuatan launcher/task tidak hilang
    # ketika installer menutup atau ketika dijalankan ulang.
    New-Item -ItemType Directory -Path $keepAliveDirectory -Force -ErrorAction Stop | Out-Null
    "[$(Get-Date -Format s)] Starting KeepAlive setup." | Set-Content -LiteralPath $keepAliveLog -Encoding UTF8

    $userId = (Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).UserName
    if ([string]::IsNullOrWhiteSpace($userId)) {
        $userId = [Security.Principal.WindowsIdentity]::GetCurrent().Name
        "Interactive user not detected; fallback identity: $userId" | Add-Content -LiteralPath $keepAliveLog
    } else {
        "Interactive user: $userId" | Add-Content -LiteralPath $keepAliveLog
    }

    if (-not (Test-Path -LiteralPath $wscriptExe -PathType Leaf)) {
        throw "Windows Script Host tidak ditemukan: $wscriptExe"
    }

    $keepAliveVbsContent = @'
Option Explicit
Dim shell, wslPath, command
Set shell = CreateObject("WScript.Shell")
wslPath = shell.ExpandEnvironmentStrings("%WINDIR%") & "\System32\wsl.exe"
command = """" & wslPath & """ -d Ubuntu-24.04 --exec /bin/sleep infinity"
shell.Run command, 0, False
Set shell = Nothing
'@

    try {
        Set-Content -LiteralPath $keepAliveVbs -Value $keepAliveVbsContent -Encoding ASCII -Force -ErrorAction Stop
        if (-not (Test-Path -LiteralPath $keepAliveVbs -PathType Leaf)) {
            throw "File tidak ditemukan setelah Set-Content: $keepAliveVbs"
        }
        $vbsContentCheck = Get-Content -LiteralPath $keepAliveVbs -Raw -ErrorAction Stop
        if ($vbsContentCheck -notmatch 'sleep infinity') {
            throw 'Isi KeepAlive.vbs tidak sesuai; perintah sleep infinity tidak ditemukan.'
        }
        "Launcher created and verified: $keepAliveVbs" | Add-Content -LiteralPath $keepAliveLog
        Write-Host "Launcher dibuat: $keepAliveVbs" -ForegroundColor Green
    } catch {
        "Launcher creation failed: $($_.Exception.Message)" | Add-Content -LiteralPath $keepAliveLog
        throw
    }

    # Register-ScheduledTask adalah metode utama. schtasks.exe menjadi fallback.
    $taskCreated = $false
    $taskCreateErrors = [System.Collections.Generic.List[string]]::new()
    try {
        $action = New-ScheduledTaskAction -Execute $wscriptExe -Argument "//B //NoLogo `"$keepAliveVbs`""
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
        $principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
        $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Starts Ubuntu 24.04 WSL invisibly after Windows user logon.' -Force -ErrorAction Stop | Out-Null
        $taskCreated = $true
        "Register-ScheduledTask succeeded." | Add-Content -LiteralPath $keepAliveLog
    } catch {
        $message = "Register-ScheduledTask failed: $($_.Exception.Message)"
        $taskCreateErrors.Add($message)
        $message | Add-Content -LiteralPath $keepAliveLog
        Write-Host 'Register-ScheduledTask gagal; mencoba schtasks.exe...' -ForegroundColor Yellow
    }

    if (-not $taskCreated) {
        try {
            # /IT memakai token interaktif user yang sedang login; tidak meminta
            # password task service dan tidak menjalankan WSL di session 0.
            $taskRun = "`"$wscriptExe`" //B //NoLogo `"$keepAliveVbs`""
            $taskOutput = & $schtasksExe /Create /F /SC ONLOGON /TN $TaskName /TR $taskRun /RU $userId /IT /RL LIMITED 2>&1
            $taskExit = $LASTEXITCODE
            $taskOutputText = ($taskOutput | Out-String).Trim()
            "schtasks.exe exit=$taskExit output=$taskOutputText" | Add-Content -LiteralPath $keepAliveLog
            if ($taskExit -eq 0) {
                $taskCreated = $true
                Write-Host 'Scheduled Task berhasil dibuat melalui schtasks.exe.' -ForegroundColor Green
            } else {
                $taskCreateErrors.Add("schtasks.exe exit ${taskExit}: $taskOutputText")
            }
        } catch {
            $message = "schtasks.exe exception: $($_.Exception.Message)"
            $taskCreateErrors.Add($message)
            $message | Add-Content -LiteralPath $keepAliveLog
        }
    }

    # Verifikasi independen melalui schtasks.exe; jangan hanya percaya pada
    # exit code metode pembuatan atau keberadaan objek PowerShell.
    $queryOutput = & $schtasksExe /Query /TN $TaskName /FO LIST 2>&1
    $queryExit = $LASTEXITCODE
    $queryText = ($queryOutput | Out-String).Trim()
    "Task query exit=$queryExit output=$queryText" | Add-Content -LiteralPath $keepAliveLog

    if ($queryExit -ne 0) {
        throw "Scheduled Task '$TaskName' tidak ditemukan setelah proses pembuatan. Detail: $($taskCreateErrors -join ' | '). Log: $keepAliveLog"
    }
    if (-not (Test-Path -LiteralPath $keepAliveVbs -PathType Leaf)) {
        throw "Task ditemukan tetapi launcher tidak ada: $keepAliveVbs. Log: $keepAliveLog"
    }

    try {
        $registeredTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction Stop
        if ($registeredTask.Actions.Execute -ne $wscriptExe -or $registeredTask.Actions.Arguments -notmatch [regex]::Escape($keepAliveVbs)) {
            throw 'Action Scheduled Task tidak mengarah ke launcher KeepAlive.vbs.'
        }
        "Task verified with ScheduledTasks module." | Add-Content -LiteralPath $keepAliveLog
    } catch {
        # schtasks /Query tetap menjadi verifikasi utama bila modul ScheduledTasks
        # tidak dapat membaca task pada build Windows yang digunakan.
        "PowerShell task detail unavailable or action check failed: $($_.Exception.Message)" | Add-Content -LiteralPath $keepAliveLog
        if ($queryText -notmatch [regex]::Escape($keepAliveVbs)) {
            throw "Task terdaftar tetapi action tidak dapat diverifikasi. Log: $keepAliveLog"
        }
    }

    Write-Host "Scheduled Task '$TaskName' berhasil diverifikasi untuk $userId." -ForegroundColor Green
    Write-Host "Log diagnostik: $keepAliveLog" -ForegroundColor DarkGray

    Write-Step 'Restart WSL dan verifikasi'
    & $WslExe --shutdown
    Start-ScheduledTask -TaskName $TaskName
    $ubuntuRunning = $false
    for ($attempt = 1; $attempt -le 15; $attempt++) {
        Start-Sleep -Seconds 1
        $runningOutput = & $WslExe --list --running 2>&1
        $runningText = (($runningOutput -join "`n") -replace "`0", "")
        if ($runningText -match [regex]::Escape($Distro)) {
            $ubuntuRunning = $true
            break
        }
    }
    & $WslExe --list --verbose
    Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State | Format-Table -AutoSize
    if (-not $ubuntuRunning) {
        throw "Scheduled Task terdaftar, tetapi Ubuntu belum terdeteksi Running setelah 15 detik. Periksa Task Scheduler Operational log dan launcher: $keepAliveVbs"
    }
    Write-Host "`nSelesai. Ubuntu otomatis dijalankan saat user Windows login." -ForegroundColor Green
    Write-Host 'AC: layar mati 5 menit; sleep/hibernate otomatis off; tutup lid = do nothing. Baterai tidak diubah.'
}
catch {
    Write-Host "`nSETUP GAGAL: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Script tidak menghapus atau mereset distro.'
    Read-Host 'Tekan Enter untuk keluar'
    exit 1
}
Read-Host 'Setup selesai. Tekan Enter untuk menutup'
