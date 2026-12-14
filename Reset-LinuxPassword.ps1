#requires -Version 5.1
<#
Reset password for an existing Linux user in WSL.
Default distro: Ubuntu-24.04
Run in Windows PowerShell. Windows Administrator rights are not normally required.
The password is changed interactively by Linux passwd as WSL root.
#>
$ErrorActionPreference = 'Stop'
$WslExe = Join-Path $env:WINDIR 'System32\wsl.exe'

function Invoke-Wsl {
    param([string[]]$WslArgs)
    $output = & $script:WslExe @WslArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        throw "WSL gagal (exit $code): $($output -join ' ')"
    }
    return ,@($output)
}

try {
    Write-Host "`n=== WSL Linux Password Reset ===" -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $WslExe)) {
        throw "wsl.exe tidak ditemukan: $WslExe"
    }

    $raw = & $WslExe --list --quiet 2>&1
    $listExit = $LASTEXITCODE
    $distros = @( (($raw -join "`n") -replace "`0", "") -split "`r? `n" |
        ForEach-Object { $_.Trim() } | Where-Object { $_ } )
    if ($listExit -ne 0 -or $distros.Count -eq 0) {
        throw "Tidak ada distro WSL terdaftar atau WSL belum siap."
    }

    $distro = 'Ubuntu-24.04'
    if ($distros -notcontains $distro) {
        if ($distros.Count -eq 1) {
            $distro = $distros[0]
        } else {
            Write-Host "`nDistro tersedia:"
            for ($i = 0; $i -lt $distros.Count; $i++) {
                Write-Host ("  {0}. {1}" -f ($i + 1), $distros[$i])
            }
            $choice = Read-Host 'Pilih nomor distro'
            if ($choice -notmatch '^\d+$' -or [int]$choice -lt 1 -or [int]$choice -gt $distros.Count) {
                throw 'Pilihan distro tidak valid.'
            }
            $distro = $distros[[int]$choice - 1]
        }
    }
    Write-Host "Distro: $distro" -ForegroundColor Green

    $null = Invoke-Wsl -WslArgs @('-d', $distro, '-u', 'root', '--exec', '/usr/bin/id', '-u')

    $uid1000 = & $WslExe -d $distro -u root --exec /usr/bin/getent passwd 1000 2>$null
    $uidExit = $LASTEXITCODE
    $suggestedUser = $null
    if ($uidExit -eq 0 -and $uid1000) {
        $suggestedUser = (($uid1000 -join "`n") -split ':')[0]
    }

    if ($suggestedUser) {
        $entered = Read-Host "Username Linux (Enter untuk '$suggestedUser')"
        if ([string]::IsNullOrWhiteSpace($entered)) {
            $linuxUser = $suggestedUser
        } else {
            $linuxUser = $entered.Trim()
        }
    } else {
        $linuxUser = (Read-Host 'Username Linux yang akan di-reset').Trim()
    }

    if ($linuxUser -notmatch '^[a-z_][a-z0-9_-]*[$]?$') {
        throw 'Username tidak valid. Gunakan huruf kecil, angka, underscore, atau tanda hubung.'
    }

    $userCheck = & $WslExe -d $distro -u root --exec /usr/bin/id -u $linuxUser 2>$null
    $userExit = $LASTEXITCODE
    if ($userExit -ne 0 -or -not $userCheck) {
        throw "User '$linuxUser' tidak ditemukan. Tidak ada akun yang diubah."
    }

    Write-Host "`nAkan mengubah password user '$linuxUser' pada distro '$distro'." -ForegroundColor Yellow
    Write-Host 'Masukkan password baru langsung pada prompt Linux. Karakter password tidak akan ditampilkan.' -ForegroundColor Cyan
    Write-Host 'Jangan tutup jendela PowerShell sampai proses selesai.' -ForegroundColor Cyan

    & $WslExe -d $distro -u root --exec /usr/bin/passwd $linuxUser
    $passwdExit = $LASTEXITCODE
    if ($passwdExit -ne 0) {
        throw "Perintah passwd gagal (exit $passwdExit). Password belum dapat dipastikan berubah."
    }

    $status = & $WslExe -d $distro -u root --exec /usr/bin/passwd -S $linuxUser 2>&1
    $statusExit = $LASTEXITCODE
    if ($statusExit -ne 0) {
        throw "Perintah passwd berhasil keluar, tetapi verifikasi status gagal: $($status -join ' ')"
    }

    $fields = (($status -join ' ').Trim() -split '\s+')
    if ($fields.Count -lt 2 -or $fields[1] -ne 'P') {
        throw "Status password belum terverifikasi aktif: $($status -join ' ')"
    }

    Write-Host "`nPassword berhasil diubah dan diverifikasi." -ForegroundColor Green
    Write-Host "Distro: $distro"
    Write-Host "User  : $linuxUser"
    Write-Host 'Password baru dapat digunakan untuk sudo.'
} catch {
    Write-Host "`nRESET PASSWORD GAGAL: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host "`nSelesai. Tekan Enter untuk keluar."
[void](Read-Host)
exit 0
