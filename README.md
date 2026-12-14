# WSL Ubuntu 24.04 Auto Setup

Installer otomatis untuk menyiapkan **WSL 2 + Ubuntu 24.04** pada Windows 10/11.

Script dirancang agar dapat dijalankan ulang dengan aman. Script tidak menjalankan `wsl --unregister`, reset, atau penghapusan distro yang sudah ada.

## Instalasi cepat (copy-paste)

1. Buka **Windows PowerShell**. Script akan meminta hak Administrator melalui UAC jika belum dijalankan sebagai Administrator.
2. Salin seluruh perintah berikut dan tekan Enter:

```powershell
$url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/main/Setup-WSL-Ubuntu24.ps1"
$file = "$env:TEMP\Setup-WSL-Ubuntu24.ps1"

curl.exe -fL $url -o $file

if ($LASTEXITCODE -ne 0) {
    throw "Download script gagal."
}

$content = Get-Content -Raw $file

if ($content -notmatch "v7 / skip repeat WSL update / detect pending upgrade") {
    throw "Script yang terunduh bukan revisi yang diharapkan. Dibatalkan."
}

Write-Host "Script berhasil diunduh dan diverifikasi." -ForegroundColor Green

powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
```

Perintah tersebut mengambil script dari commit tertentu, bukan dari file lokal atau cache versi sebelumnya. Pemeriksaan penanda revisi mencegah menjalankan file yang tidak sesuai.

## Yang dilakukan installer

- Memeriksa fitur Windows **Windows Subsystem for Linux** dan **Virtual Machine Platform**; mengaktifkannya jika belum aktif.
- Jika WSL CLI modern belum tersedia, memasang paket `Microsoft.WSL` melalui `winget` terlebih dahulu; mencoba `wsl --update --web-download` sebagai fallback jika WinGet tidak tersedia atau belum berhasil.
- Mengenali WSL modern berdasarkan keberhasilan `wsl --version` (exit code 0), bukan mencocokkan format teks output yang dapat berbeda antarversi/lingkungan.
- Jika server update WSL mengembalikan HTTP 403 (`HTTP_E_STATUS_FORBIDDEN`), installer menganggapnya sebagai akses update yang ditolak, bukan kegagalan instalasi WSL; konfigurasi tetap dilanjutkan jika `wsl --version` berhasil.
- Jika Windows meminta restart setelah pemasangan/pembaruan WSL, installer berhenti dengan instruksi restart. Setelah masuk Windows kembali, jalankan perintah instalasi di atas lagi.
- Mengatur WSL 2 sebagai versi default.
- Memasang Ubuntu 24.04 hanya jika distro tersebut belum terdaftar.
- Jika distro belum memiliki user Linux UID 1000, meminta username dan password secara interaktif, lalu membuat user dengan hak sudo.
- Jika user UID 1000 sudah ada, mempertahankan user dan password yang sudah ada.
- Mengaktifkan `systemd` dan menetapkan default user pada Ubuntu.
- Mengatur konfigurasi idle WSL agar instance/VM tidak dihentikan otomatis karena idle.
- Mengaktifkan service `ssh`, `cron`, `tailscaled`, dan `onvif-agent` hanya jika unit service tersebut memang tersedia di Ubuntu.
- Membuat Scheduled Task **Ubuntu-24.04 KeepAlive** dengan trigger **At log on**, agar Ubuntu dimulai setelah user Windows login.
- Pada kondisi charger/AC: mengatur layar mati setelah 5 menit, menonaktifkan sleep dan hibernate otomatis, serta mengatur aksi tutup lid menjadi *Do nothing*.
- Tidak mengubah pengaturan daya ketika menggunakan baterai.

## Troubleshooting: WSL belum terpasang atau update gagal (HTTP 403)

Jika installer berhenti dengan pesan seperti:

- `Windows Subsystem for Linux must be updated to the latest version`
- `wsl --status` menyatakan WSL belum terpasang
- `wsl --list --verbose` meminta pembaruan WSL terlebih dahulu

Jangan langsung menghapus distro atau mengulang instalasi Ubuntu. Selesaikan pemasangan paket WSL terlebih dahulu.

### 1. Periksa kondisi Windows dan WinGet

Buka **PowerShell sebagai Administrator**, lalu jalankan:

```powershell
winver
winget --version
winget source list
wsl --status
```

Windows 10/11 harus memenuhi persyaratan WSL. Pastikan WinGet tersedia dan sumber paketnya dapat diakses.

### 2. Pasang atau perbarui paket WSL melalui WinGet

Jalankan:

```powershell
winget install --id Microsoft.WSL --exact --source winget --accept-source-agreements --accept-package-agreements
```

Jika WinGet menyatakan paket sudah terpasang, periksa pembaruan paket:

```powershell
winget upgrade --id Microsoft.WSL --exact --source winget --accept-source-agreements --accept-package-agreements
```

Jika Windows meminta restart, simpan pekerjaan lalu restart Windows. Setelah login kembali, buka PowerShell sebagai Administrator dan periksa:

```powershell
wsl --version
wsl --status
```

Jika `wsl --version` masih gagal atau WSL belum terdeteksi, installer mencoba jalur `wsl --update --web-download` sebagai fallback. Jika kedua jalur gagal, jangan lanjutkan ke instalasi Ubuntu. Simpan pesan error lengkap untuk diagnosis.

### 3. Bedakan HTTP 403 GitHub API dan HTTP 403 pembaruan WSL

Kedua pesan ini tidak otomatis berasal dari layanan atau penyebab yang sama.

Jika menjalankan:

```powershell
curl.exe -I https://api.github.com/repos/microsoft/WSL/releases/latest
```

dan hasilnya memuat:

- `403 rate limit exceeded`
- `X-RateLimit-Remaining: 0`

artinya kuota permintaan GitHub API anonim telah habis. Permintaan ke endpoint API tersebut dapat ditolak sampai kuotanya pulih. Mengulang perintah yang sama berkali-kali tidak menyelesaikan masalah.

Namun, hasil tersebut **tidak membuktikan** bahwa HTTP 403 dari `wsl --update` berasal dari GitHub API. Catat perintah yang menghasilkan 403 dan pesan lengkapnya. Jangan menyamakan kegagalan GitHub API dengan kegagalan paket WSL.

Perintah instalasi cepat pada README mengambil file script dari GitHub Raw, bukan dari endpoint GitHub API `/repos/.../releases/latest`. Karena itu, rate limit API tidak otomatis berarti unduhan file script dari GitHub Raw juga gagal.

### 4. Jalankan kembali installer

Setelah `wsl --version` berhasil dan Windows tidak lagi meminta pembaruan WSL, jalankan ulang installer menggunakan metode instalasi cepat atau file lokal yang sudah disiapkan.

Installer akan memeriksa ulang fitur Windows, WSL, dan Ubuntu 24.04. Script tidak menjalankan `wsl --unregister`, reset, atau penghapusan distro yang sudah ada.

**Jangan menghapus distro Ubuntu atau melakukan reset WSL sebagai langkah awal troubleshooting.** Jika pemasangan paket WSL melalui WinGet gagal, catat output lengkap dari perintah WinGet, versi Windows, dan hasil `wsl --version` untuk pemeriksaan lebih lanjut.

## Jika diminta restart

Jika installer menyatakan Windows perlu restart:

1. Simpan pekerjaan dan restart Windows.
2. Login kembali ke akun Windows.
3. Jalankan ulang perintah instalasi cepat di atas.
4. Installer akan melanjutkan pemeriksaan dan konfigurasi.

Jangan menghapus atau unregister distro Ubuntu untuk mengatasi pesan restart tersebut.

## Cek WSL aktif atau tidak

Jalankan di PowerShell untuk memeriksa status WSL, distro yang terpasang, distro yang sedang berjalan, dan task auto-start:

```powershell
Write-Host "`n=== 1. Status WSL ===" -ForegroundColor Cyan
wsl.exe --status

Write-Host "`n=== 2. Distro terpasang ===" -ForegroundColor Cyan
wsl.exe --list --verbose

Write-Host "`n=== 3. Distro yang sedang berjalan ===" -ForegroundColor Cyan
wsl.exe --list --running

Write-Host "`n=== 4. Status Ubuntu 24.04 ===" -ForegroundColor Cyan
$running = wsl.exe --list --running --quiet
if ($LASTEXITCODE -ne 0) {
    Write-Host "GAGAL membaca status WSL." -ForegroundColor Red
} elseif (($running -join " ") -match "Ubuntu-24\.04") {
    Write-Host "AKTIF: Ubuntu-24.04 sedang berjalan." -ForegroundColor Green
} else {
    Write-Host "TIDAK AKTIF: Ubuntu-24.04 belum berjalan." -ForegroundColor Yellow
}

Write-Host "`n=== 5. Status task auto-start ===" -ForegroundColor Cyan
$task = Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" -ErrorAction SilentlyContinue
if ($task) {
    $task | Select-Object TaskName, State
} else {
    Write-Host "Task KeepAlive tidak ditemukan." -ForegroundColor Red
}
```

**Cara membaca hasil:**

- Ubuntu muncul pada `wsl --list --verbose` tetapi tidak muncul pada `wsl --list --running`: distro terpasang tetapi sedang tidak berjalan.
- Ubuntu muncul pada `wsl --list --running`: distro sedang aktif.
- Task KeepAlive berstatus `Running`: proses penjaga WSL sedang berjalan. Ini berbeda dari status distro.
- Task tidak ditemukan: auto-start belum didaftarkan. Ikuti bagian **Jika task KeepAlive tidak ditemukan**.

Untuk memulai Ubuntu secara manual:

```powershell
wsl.exe -d Ubuntu-24.04
```

Untuk menghentikan semua distro WSL secara manual:

```powershell
wsl.exe --shutdown
```

Jangan jalankan perintah shutdown ketika layanan Ubuntu sedang dibutuhkan.

## Verifikasi setelah instalasi

Jalankan di PowerShell:

```powershell
wsl --version
wsl --status
wsl --list --verbose
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive"
powercfg /query SCHEME_CURRENT SUB_SLEEP
```

Di Ubuntu:

```bash
systemctl --failed
systemctl is-enabled ssh cron tailscaled onvif-agent
```

Perintah `systemctl is-enabled` dapat menampilkan error untuk service yang memang tidak terpasang; installer tidak memasang Tailscale atau ONVIF Agent yang belum tersedia.

## Cek apakah auto-start dan KeepAlive benar-benar berjalan

Task Scheduler hanya membuktikan konfigurasi terdaftar jika task ada. Untuk memeriksa apakah task dipicu, apakah action-nya sesuai, dan apakah Ubuntu benar-benar berjalan, buka **PowerShell dengan akun Windows yang sama** lalu jalankan blok berikut:

```powershell
$taskName = "Ubuntu-24.04 KeepAlive"

Write-Host "`n=== 1. Task terdaftar ===" -ForegroundColor Cyan
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

if (-not $task) {
    Write-Host "GAGAL: Task '$taskName' tidak ditemukan." -ForegroundColor Red
} else {
    $task | Select-Object TaskName, State
    Write-Host "`n=== 2. Trigger dan action ===" -ForegroundColor Cyan
    $task.Triggers | Format-List *
    $task.Actions | Format-List Execute, Arguments, WorkingDirectory

    Write-Host "`n=== 3. Riwayat eksekusi terakhir ===" -ForegroundColor Cyan
    Get-ScheduledTaskInfo -TaskName $taskName |
        Format-List LastRunTime, LastTaskResult, NextRunTime, NumberOfMissedRuns

    Write-Host "`n=== 4. Status distro WSL ===" -ForegroundColor Cyan
    wsl.exe --list --running
}
```

**Cara membaca hasil:**

- Task tidak ditemukan: installer belum membuat task atau task dibuat pada akun Windows lain.
- Trigger harus menunjukkan **At log on**.
- Action harus menjalankan `wsl.exe` dengan argumen `-d Ubuntu-24.04 --exec /bin/sleep infinity`.
- `LastRunTime` harus menunjukkan waktu login/eksekusi terakhir, bukan `N/A`.
- `LastTaskResult = 0` biasanya menunjukkan proses task selesai dengan kode sukses. Karena action KeepAlive memang dirancang berjalan terus, task yang masih berstatus `Running` adalah kondisi yang diharapkan; jangan menilai keberhasilan hanya dari LastTaskResult.
- Output `wsl --list --running` harus memuat `Ubuntu-24.04` dengan status `Running`.

### Uji auto-start secara nyata

1. Simpan pekerjaan, lalu pilih **Sign out** dari Windows (bukan hanya menutup terminal).
2. Login kembali menggunakan akun Windows yang sama.
3. Tunggu sekitar 30–60 detik.
4. Jalankan:

```powershell
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" | Select-Object TaskName, State
wsl.exe --list --running
```

Jika Ubuntu muncul sebagai `Running` tanpa kamu membuka terminal Ubuntu secara manual, trigger auto-start bekerja.

### Jika muncul pesan `Task 'Ubuntu-24.04 KeepAlive' tidak ditemukan`

Pesan ini berarti Windows tidak menemukan task dengan nama persis tersebut. Jangan langsung menyimpulkan Task Scheduler rusak: task mungkin belum dibuat oleh installer, dibuat di akun Windows lain, atau tersimpan dengan nama/lokasi berbeda.

Buka **PowerShell sebagai Administrator** dan jalankan pemeriksaan berikut:

```powershell
Write-Host "`n=== 1. Cari task terkait WSL/Ubuntu ===" -ForegroundColor Cyan
Get-ScheduledTask |
    Where-Object {
        $_.TaskName -match 'Ubuntu|WSL|KeepAlive' -or
        $_.TaskPath -match 'Ubuntu|WSL'
    } |
    Select-Object TaskName, TaskPath, State |
    Format-Table -AutoSize

Write-Host "`n=== 2. Periksa distro Ubuntu ===" -ForegroundColor Cyan
wsl.exe --list --verbose

Write-Host "`n=== 3. Periksa dukungan virtualisasi CPU ===" -ForegroundColor Cyan
Get-CimInstance Win32_Processor |
    Select-Object Name, VirtualizationFirmwareEnabled,
        VMMonitorModeExtensions,
        SecondLevelAddressTranslationExtensions |
    Format-List

Write-Host "`n=== 4. Periksa status hypervisor Windows ===" -ForegroundColor Cyan
bcdedit.exe /enum '{current}' | Select-String 'hypervisorlaunchtype'
```

**Interpretasi hasil:**

- Tidak ada task terkait WSL/Ubuntu dan Ubuntu belum terdaftar: instalasi distro belum selesai. Selesaikan prasyarat virtualisasi dan jalankan installer kembali.
- Tidak ada task terkait WSL/Ubuntu tetapi `Ubuntu-24.04` sudah terdaftar: bagian pembuatan Scheduled Task belum berhasil dijalankan. Periksa output/error installer; setelah penyebabnya diperbaiki, jalankan installer kembali agar task dibuat.
- Task ditemukan dengan nama atau `TaskPath` berbeda: periksa task tersebut sebelum membuat task baru. Jangan membuat task duplikat.
- `VirtualizationFirmwareEnabled` bernilai `False`: Windows belum mendeteksi virtualisasi firmware. Pastikan Intel VT-x/AMD-V aktif di BIOS/UEFI, simpan perubahan, lalu lakukan shutdown penuh dan nyalakan kembali PC. Jika tetap `False`, periksa versi BIOS dan dukungan motherboard.
- `VMMonitorModeExtensions` dan `SecondLevelAddressTranslationExtensions` juga perlu diperiksa; dukungan firmware virtualisasi saja tidak cukup jika prasyarat CPU/platform tidak terpenuhi.

Setelah task berhasil dibuat, verifikasi dengan:

```powershell
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" |
    Select-Object TaskName, TaskPath, State
wsl.exe --list --running
```

### Jika task KeepAlive tidak ditemukan

Bagian ini **hanya perlu dilakukan jika** pemeriksaan berikut menyatakan task tidak ditemukan:

```powershell
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" -ErrorAction SilentlyContinue
```

Jika perintah tidak menampilkan task, tetapi `wsl --list --verbose` menunjukkan `Ubuntu-24.04` sudah terdaftar, daftarkan task secara manual dengan langkah berikut.

1. Login ke Windows menggunakan akun yang akan menjalankan Ubuntu.
2. Pastikan Ubuntu 24.04 dapat dijalankan:

   ```powershell
   wsl.exe -d Ubuntu-24.04 --exec /bin/true
   ```

3. Buka **Windows PowerShell** menggunakan akun Windows tersebut. Tidak perlu membuat task dari akun Windows yang berbeda.
4. Salin dan jalankan seluruh blok berikut:

   ```powershell
   $taskName = "Ubuntu-24.04 KeepAlive"
   $distro = "Ubuntu-24.04"
   $wslExe = (Get-Command wsl.exe).Source
   $userId = [Security.Principal.WindowsIdentity]::GetCurrent().Name

   # Pastikan distro terdaftar.
   $distros = wsl.exe --list --quiet
   if ($LASTEXITCODE -ne 0 -or (($distros -join " ") -notmatch "Ubuntu-24\.04")) {
       throw "Distro Ubuntu-24.04 belum terdaftar. Task tidak dibuat."
   }

   # Jangan membuat task duplikat.
   $existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
   if ($existing) {
       throw "Task '$taskName' sudah ada. Tidak dibuat duplikat."
   }

   $action = New-ScheduledTaskAction -Execute $wslExe -Argument "-d $distro --exec /bin/sleep infinity"
   $trigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
   $principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
   $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable

   Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description "Keeps Ubuntu 24.04 WSL running after Windows user logon."

   # Jalankan task sekarang, tidak perlu menunggu login berikutnya.
   Start-ScheduledTask -TaskName $taskName
   Start-Sleep -Seconds 5

   Get-ScheduledTask -TaskName $taskName |
       Select-Object TaskName, TaskPath, State
   wsl.exe --list --running
   ```

5. Pastikan task `Ubuntu-24.04 KeepAlive` muncul dan distro `Ubuntu-24.04` tampil pada daftar WSL yang sedang berjalan.
6. Uji auto-start: pilih **Sign out** dari Windows, login kembali ke akun yang sama, tunggu 30–60 detik, lalu jalankan:

   ```powershell
   Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" |
       Select-Object TaskName, State
   wsl.exe --list --running
   ```

Jika task sudah ditemukan pada langkah pertama, **jangan jalankan prosedur pembuatan manual ini**. Lanjutkan ke bagian verifikasi dan uji auto-start.

Jika perintah `Register-ScheduledTask` gagal, simpan pesan error lengkapnya untuk diagnosis. Jangan membuat task duplikat atau mengubah pengaturan BIOS untuk mengatasi kegagalan pendaftaran task.

### Jika task tidak berjalan

Periksa log Task Scheduler:

```powershell
Get-WinEvent -LogName "Microsoft-Windows-TaskScheduler/Operational" -MaxEvents 30 |
    Select-Object TimeCreated, Id, LevelDisplayName, Message |
    Format-List
```

Juga periksa apakah task menggunakan akun Windows yang benar dan apakah status task `Disabled`. Jangan membuat task duplikat sebelum memeriksa task yang sudah ada.

## Batasan dan catatan daya

- Scheduled Task berjalan **setelah user Windows login**, bukan sebelum login atau sebagai layanan boot Windows.
- Pengaturan daya yang diterapkan hanya untuk kondisi **AC/charger**. Pengaturan baterai sengaja tidak diubah.
- Layar laptop akan mati setelah 5 menit saat menggunakan AC; ini tidak sama dengan sleep.
- Laptop harus tetap mendapat daya, memiliki ventilasi memadai, dan Windows tidak dimatikan atau direstart jika ingin layanan tetap berjalan.
- WSL bukan pengganti server Linux dedicated. Update Windows, restart, kehilangan daya, atau gangguan jaringan tetap dapat menghentikan layanan.
- Script tidak menginstal aplikasi Tailscale atau ONVIF Agent; hanya mengaktifkan service jika sudah ada.
- Tinjau isi script sebelum menjalankannya.

## File

- [Setup-WSL-Ubuntu24.ps1](./Setup-WSL-Ubuntu24.ps1) — installer utama.

### Instalasi cepat reset password (PowerShell)

Jalankan blok berikut di PowerShell. Script reset akan diunduh ke folder TEMP, diperiksa keberadaannya, lalu dieksekusi. Tidak perlu GitHub CLI atau login GitHub.

```powershell
$ErrorActionPreference = 'Stop'
$Url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/main/Reset-LinuxPassword.ps1"
$File = Join-Path $env:TEMP 'Reset-LinuxPassword.ps1'

try {
    Write-Host "Mengunduh script reset password..." -ForegroundColor Cyan
    curl.exe -fL --retry 2 --retry-delay 2 $Url -o $File

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $File)) {
        throw "Download script gagal. Periksa koneksi dan URL."
    }

    $Content = Get-Content -LiteralPath $File -Raw
    if ($Content -notmatch 'WSL Linux Password Reset') {
        Remove-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue
        throw "File yang diunduh bukan script reset password yang diharapkan."
    }

    Unblock-File -LiteralPath $File -ErrorAction SilentlyContinue
    Write-Host "Download berhasil. Menjalankan reset password..." -ForegroundColor Green
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $File
    if ($LASTEXITCODE -ne 0) {
        throw "Script reset password gagal dengan exit code $LASTEXITCODE."
    }
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
```

## Reset password user Linux (tanpa instal ulang Ubuntu)

Gunakan script terpisah ini jika password Linux untuk `sudo` terlupa, salah, atau perlu diganti. Script menjalankan utilitas Linux `passwd` secara interaktif sebagai root WSL, sehingga tidak membutuhkan password lama dan tidak menghapus distro maupun data.

File: [`Reset-LinuxPassword.ps1`](Reset-LinuxPassword.ps1)

### Cara menjalankan reset password otomatis

**Gunakan metode ini. Tidak perlu mengunduh file secara manual ke Downloads.**

1. Buka Windows PowerShell. Hak Administrator Windows biasanya tidak diperlukan.
2. Salin dan jalankan seluruh blok berikut sekaligus:

```powershell
$ErrorActionPreference = 'Stop'
$Url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/main/Reset-LinuxPassword.ps1"
$File = Join-Path $env:TEMP 'Reset-LinuxPassword.ps1'

try {
    Write-Host "Mengunduh script reset password terbaru..." -ForegroundColor Cyan
    curl.exe -fL --retry 2 --retry-delay 2 $Url -o $File

    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $File)) {
        throw "Download script gagal. Periksa koneksi internet dan URL."
    }

    $Content = Get-Content -LiteralPath $File -Raw
    if ($Content -notmatch 'WSL Linux Password Reset') {
        Remove-Item -LiteralPath $File -Force -ErrorAction SilentlyContinue
        throw "File yang diunduh bukan script reset password yang diharapkan."
    }

    Unblock-File -LiteralPath $File -ErrorAction SilentlyContinue
    Write-Host "Download berhasil. Menjalankan reset password..." -ForegroundColor Green

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $File
    if ($LASTEXITCODE -ne 0) {
        throw "Script reset password gagal dengan exit code $LASTEXITCODE."
    }
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
```

3. Tunggu hingga proses unduh selesai dan menu reset password muncul.
4. Pilih distro `Ubuntu-24.04` jika diminta.
5. Masukkan username Linux yang akan diubah. Tekan Enter untuk memakai username yang terdeteksi otomatis.
6. Ketika prompt Linux `New password` muncul, masukkan password baru lalu ulangi saat diminta. Karakter password tidak akan terlihat saat diketik.
7. Pastikan muncul pesan **Password berhasil diubah dan diverifikasi**.

**Penting:** launcher otomatis menyimpan file di folder TEMP Windows, bukan Downloads. Jangan menjalankan perintah yang menunjuk ke `$env:USERPROFILE\Downloads\Reset-LinuxPassword.ps1` kecuali Bos memang mengunduh file ke folder tersebut.

**Metode 2 — cara manual jika script baru tetap gagal**

Versi script terbaru sudah menggunakan `passwd` secara interaktif dan tidak lagi menjalankan `chpasswd`. Jika masih ada pesan `chpasswd gagal`, berarti yang dijalankan kemungkinan file script versi lama. Unduh ulang `Reset-LinuxPassword.ps1`. Jika versi terbaru tetap gagal, jangan mengulang input password berkali-kali; gunakan perintah manual berikut untuk melihat error secara langsung.

1. Buka Windows PowerShell.
2. Jalankan perintah berikut. Ganti `jasjus123` dengan username Linux yang benar:

```powershell
wsl.exe -d Ubuntu-24.04 -u root --exec /usr/bin/passwd jasjus123
```

3. Saat muncul prompt `New password`, ketik password baru lalu tekan Enter.
4. Saat muncul prompt `Retype new password`, ketik ulang password yang sama lalu tekan Enter.
5. Jika muncul `password updated successfully`, password berhasil diganti.
6. Verifikasi status akun:

```powershell
wsl.exe -d Ubuntu-24.04 -u root --exec /usr/bin/passwd -S jasjus123
```

Status password yang aktif ditandai dengan huruf `P` pada kolom kedua. Contoh format keluaran: `jasjus123 P ...`.

**Jika metode manual gagal**, jalankan pemeriksaan berikut dan simpan seluruh output untuk diagnosis:

```powershell
wsl.exe --list --verbose
wsl.exe -d Ubuntu-24.04 -u root --exec /usr/bin/id
wsl.exe -d Ubuntu-24.04 -u root --exec /usr/bin/id jasjus123
wsl.exe -d Ubuntu-24.04 -u root --exec /usr/bin/ls -l /usr/bin/passwd
```

Pastikan nama distro dan username sesuai dengan hasil pemeriksaan. Jangan menjalankan `wsl --unregister`, menghapus distro, atau menginstal ulang Ubuntu untuk mengatasi kegagalan reset password.

### Isi file: `Reset-LinuxPassword.ps1`

```powershell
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
    $distros = @( (($raw -join "`n") -replace "`0", "") -split "`r?`n" |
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
```
Catatan:
- Script hanya mengganti password user Linux yang sudah ada.
- Script tidak membuat ulang user, mengubah default user, menghapus distro, atau menghapus data.
- Password lama tidak diperlukan karena perubahan dilakukan melalui root WSL.
- Password diubah melalui perintah Linux `passwd` secara interaktif sebagai root WSL. Script tidak mengirim password melalui `chpasswd` atau menyimpannya ke file.
- Jika script gagal, kirim seluruh pesan error berwarna merah untuk diagnosis.

---

## Instalasi manual tanpa download atau GitHub CLI

Jika laptop pengguna tidak dapat mengakses GitHub Raw atau tidak memiliki GitHub CLI, buat file installer secara manual. Tidak perlu memasang aplikasi tambahan dan tidak perlu login GitHub.

### File: `Setup-WSL-Ubuntu24.ps1`

1. Buka Notepad.
2. Salin seluruh isi blok kode berikut, mulai dari baris pertama sampai baris terakhir.
3. Simpan di folder Downloads dengan nama persis `Setup-WSL-Ubuntu24.ps1`. Pada pilihan **Save as type**, pilih **All Files** dan gunakan encoding **UTF-8**.
4. Jalankan perintah pada bagian **Menjalankan file installer** di bawah.

```powershell
﻿#requires -Version 5.1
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
    Write-Host 'Script revision: v7 / skip repeat WSL update / detect pending upgrade / safe resume' -ForegroundColor DarkGray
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
        & $WslExe -d $Distro -u root --exec /bin/bash -lc "systemctl list-unit-files --type=service --no-legend '$service.service' 2>/dev/null | grep -q '$service.service'"
        if ($LASTEXITCODE -eq 0) {
            & $WslExe -d $Distro -u root --exec /bin/bash -lc "systemctl enable --now '$service.service'" 2>&1 | Out-Host
            if ($LASTEXITCODE -eq 0) { Write-Host "$service enabled." -ForegroundColor Green }
            else { Write-Host "$service ditemukan tetapi gagal diaktifkan." -ForegroundColor Yellow }
        } else { Write-Host "$service tidak ditemukan; dilewati." -ForegroundColor DarkGray }
    }

    Write-Step 'Membuat Scheduled Task At log on'
    $userId = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $action = New-ScheduledTaskAction -Execute $WslExe -Argument "-d $Distro --exec /bin/sleep infinity"
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
    $principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Keeps Ubuntu 24.04 WSL running after Windows user logon.' -Force | Out-Null

    Write-Step 'Restart WSL dan verifikasi'
    & $WslExe --shutdown
    Start-ScheduledTask -TaskName $TaskName
    Start-Sleep -Seconds 4
    & $WslExe --list --verbose
    Get-ScheduledTask -TaskName $TaskName | Select-Object TaskName, State | Format-Table -AutoSize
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
```

### Menjalankan file installer

Buka Windows PowerShell, lalu jalankan:

```powershell
$File = Join-Path $env:USERPROFILE 'Downloads\Setup-WSL-Ubuntu24.ps1'

if (-not (Test-Path -LiteralPath $File)) {
    throw "File installer tidak ditemukan: $File"
}

Unblock-File -LiteralPath $File -ErrorAction SilentlyContinue
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $File
```

Jika file disimpan di folder lain, sesuaikan nilai `$File` dengan lokasi file tersebut.

**Penting:** isi blok di atas adalah salinan installer `Setup-WSL-Ubuntu24.ps1` dari repository. Jika installer diperbarui, salin ulang isi blok ini agar tidak menjalankan versi lama.
