#requires -Version 5.1
<#
Reset password for an existing Linux user in WSL.
Default distro: Ubuntu-24.04
Run in Windows PowerShell. Windows Administrator rights are not normally required.
#>
$ErrorActionPreference = 'Stop'
$WslExe = Join-Path $env:WINDIR 'System32\wsl.exe'

function ConvertTo-PlainText([Security.SecureString]$Secure) {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Invoke-Wsl {
    param([string[]]$WslArgs)
    $output = & $script:WslExe @WslArgs 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0) {
        throw "WSL gagal (exit $code): $($output -join ' ')"
    }
    return ,@($output)
}

function Set-LinuxPasswordFromStdin {
    param([string]$Distro, [string]$UserName, [string]$Password)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $script:WslExe
    $psi.Arguments = "-d `"$Distro`" -u root --exec /usr/sbin/chpasswd"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true

    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $psi
    [void]$process.Start()
    try {
        $process.StandardInput.WriteLine("${UserName}:$Password")
        $process.StandardInput.Close()
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        if ($process.ExitCode -ne 0) {
            throw "chpasswd gagal (exit $($process.ExitCode)): $stderr"
        }
    } finally {
        $process.Dispose()
    }
}

try {
    Write-Host "`n=== WSL Linux Password Reset ===" -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $WslExe)) { throw "wsl.exe tidak ditemukan: $WslExe" }

    $raw = & $WslExe --list --quiet 2>&1
    $listExit = $LASTEXITCODE
    $distros = @( (($raw -join "`n") -replace "`0", "") -split "`r?`n" |
        ForEach-Object { $_.Trim() } | Where-Object { $_ } )
    if ($listExit -ne 0 -or $distros.Count -eq 0) {
        throw "Tidak ada distro WSL terdaftar atau WSL belum siap."
    }

    $distro = 'Ubuntu-24.04'
    if ($distros -notcontains $distro) {
        if ($distros.Count -eq 1) { $distro = $distros[0] }
        else {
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
    $suggestedUser = $null
    if ($LASTEXITCODE -eq 0 -and $uid1000) { $suggestedUser = (($uid1000 -join "`n") -split ':')[0] }

    if ($suggestedUser) {
        $entered = Read-Host "Username Linux (Enter untuk '$suggestedUser')"
        if ([string]::IsNullOrWhiteSpace($entered)) { $linuxUser = $suggestedUser }
        else { $linuxUser = $entered.Trim() }
    } else {
        $linuxUser = (Read-Host 'Username Linux yang akan di-reset').Trim()
    }

    if ($linuxUser -notmatch '^[a-z_][a-z0-9_-]*[$]?$') {
        throw 'Username tidak valid. Gunakan huruf kecil, angka, underscore, atau tanda hubung.'
    }

    $userCheck = & $WslExe -d $distro -u root --exec /usr/bin/id -u $linuxUser 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $userCheck) {
        throw "User '$linuxUser' tidak ditemukan. Tidak ada akun yang diubah."
    }

    Write-Host "Akan mengubah password user '$linuxUser'." -ForegroundColor Yellow
    $done = $false
    for ($attempt = 1; $attempt -le 3 -and -not $done; $attempt++) {
        $s1 = Read-Host 'Masukkan password baru' -AsSecureString
        $s2 = Read-Host 'Ulangi password baru' -AsSecureString
        $p1 = ConvertTo-PlainText $s1
        $p2 = ConvertTo-PlainText $s2
        try {
            if ($p1 -ne $p2) { throw 'Kedua password tidak sama.' }
            if ([string]::IsNullOrWhiteSpace($p1) -or $p1.Contains(':') -or $p1.Contains("`n") -or $p1.Contains("`r")) {
                throw 'Password kosong atau mengandung titik dua/baris baru yang tidak didukung.'
            }

            Set-LinuxPasswordFromStdin -Distro $distro -UserName $linuxUser -Password $p1
            $status = & $WslExe -d $distro -u root --exec /usr/bin/passwd -S $linuxUser 2>&1
            if ($LASTEXITCODE -ne 0) { throw "Verifikasi gagal: $($status -join ' ')" }
            $fields = (($status -join ' ').Trim() -split '\s+')
            if ($fields.Count -lt 2 -or $fields[1] -ne 'P') {
                throw "Password belum berstatus aktif: $($status -join ' ')"
            }
            $done = $true
            Write-Host "`nPassword berhasil diubah dan diverifikasi." -ForegroundColor Green
        } catch {
            if ($attempt -eq 3) { throw }
            Write-Host "Percobaan $attempt gagal: $($_.Exception.Message)" -ForegroundColor Yellow
        } finally {
            $p1 = $null; $p2 = $null; $s1 = $null; $s2 = $null
        }
    }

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
