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

if ($content -notmatch "v13 / KeepAlive launcher validation / independent task query / persistent diagnostics") {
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
- Membuat `C:\ProgramData\WSL-Setup\KeepAlive.vbs` dan Scheduled Task **Ubuntu-24.04 KeepAlive** dengan trigger **At log on**. Task memakai `wscript.exe` tanpa jendela console. WScript memulai `wsl.exe -d Ubuntu-24.04 --exec /bin/sleep infinity` secara detached (`wait=False`), lalu launcher boleh selesai sementara proses WSL tetap berjalan.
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
- Action harus menjalankan `wscript.exe` secara tersembunyi (`//B //NoLogo`) dengan file `C:\ProgramData\WSL-Setup\KeepAlive.vbs`. File VBS menjalankan `wsl.exe -d Ubuntu-24.04 --exec /bin/sleep infinity` tanpa membuka terminal.
- `LastRunTime` harus menunjukkan waktu login/eksekusi terakhir, bukan `N/A`.
- Task biasanya berstatus `Ready` setelah launcher WScript selesai.
- Action task menjalankan `wscript.exe` dengan launcher tersembunyi di `C:\\ProgramData\\WSL-Setup\\KeepAlive.vbs`. Launcher memanggil `C:\\Windows\\System32\\wsl.exe` melalui path absolut, sehingga tidak bergantung pada PATH Task Scheduler.
- Installer menentukan akun sesi desktop interaktif melalui `Win32_ComputerSystem.UserName`; ini menghindari task terdaftar atas akun elevated yang berbeda ketika UAC memakai kredensial administrator lain.
- Setelah registrasi, installer memverifikasi file launcher dan action task, lalu menunggu hingga 15 detik untuk memastikan `Ubuntu-24.04` benar-benar muncul pada `wsl --list --running`.
- Pembuatan Scheduled Task mencoba `Register-ScheduledTask` terlebih dahulu, lalu fallback ke `schtasks.exe` jika API PowerShell gagal. Jika keduanya gagal, installer menampilkan detail error dari kedua metode agar penyebabnya dapat didiagnosis.
- v13 memvalidasi pembuatan `KeepAlive.vbs`, memeriksa task secara independen dengan `schtasks.exe /Query`, dan menyimpan diagnostik ke `%ProgramData%\\WSL-Setup\\KeepAlive-setup.log`. Jika task tidak ditemukan, installer menampilkan lokasi log. Ini normal karena VBS memakai `shell.Run(..., 0, False)`.
- Output `wsl --list --running` harus memuat `Ubuntu-24.04` dengan status `Running`. Itulah verifikasi bahwa KeepAlive benar-benar berhasil.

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

Bagian ini digunakan jika perintah berikut tidak menampilkan task:

```powershell
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" -ErrorAction SilentlyContinue
```

**Jangan langsung membuat task manual atau mengubah BIOS.** Pada installer v13, pembuatan launcher dan task sudah memiliki validasi serta log diagnostik. Lakukan pemulihan melalui installer agar konfigurasi task, akun Windows, dan launcher tetap konsisten.

1. Buka **PowerShell sebagai Administrator** pada akun Windows yang biasa digunakan untuk menjalankan Ubuntu.
2. Unduh installer terbaru dan pastikan marker v13 terdeteksi:

   ```powershell
   $ErrorActionPreference = 'Stop'
   $url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/main/Setup-WSL-Ubuntu24.ps1"
   $file = Join-Path $env:TEMP "Setup-WSL-Ubuntu24.ps1"

   curl.exe -fL --retry 2 --retry-delay 2 $url -o $file
   if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $file)) {
       throw "Download installer gagal."
   }

   $content = Get-Content -LiteralPath $file -Raw
   if ($content -notmatch "v13 / KeepAlive launcher validation / independent task query / persistent diagnostics") {
       throw "Marker v13 tidak ditemukan. Installer dibatalkan."
   }

   Unblock-File -LiteralPath $file -ErrorAction SilentlyContinue
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
   ```

3. Jika installer gagal pada tahap KeepAlive, **jangan mengulanginya berkali-kali**. Baca log diagnostik yang dibuat installer:

   ```powershell
   $log = Join-Path $env:ProgramData "WSL-Setup\KeepAlive-setup.log"
   if (Test-Path -LiteralPath $log) {
       Get-Content -LiteralPath $log -Tail 100
   } else {
       Write-Host "Log belum dibuat: $log" -ForegroundColor Yellow
   }
   ```

4. Periksa apakah launcher dan task sudah terbentuk:

   ```powershell
   Test-Path "$env:ProgramData\WSL-Setup\KeepAlive.vbs"
   schtasks.exe /Query /TN "Ubuntu-24.04 KeepAlive" /FO LIST /V
   Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive" -ErrorAction SilentlyContinue |
       Select-Object TaskName, TaskPath, State
   ```

5. Jika task terdaftar, jalankan dan verifikasi:

   ```powershell
   Start-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive"
   Start-Sleep -Seconds 3
   wsl.exe --list --running
   ```

**Cara membaca hasil:**

- VBS tidak ada: kegagalan terjadi pada pembuatan folder atau file launcher. Periksa pesan dan log installer.
- VBS ada, task tidak ada: kegagalan terjadi pada registrasi Scheduled Task. Periksa output Register-ScheduledTask dan schtasks.exe di log.
- Task ada, tetapi action tidak mengarah ke KeepAlive.vbs: konfigurasi task tidak sesuai; jalankan installer v13 kembali setelah membaca log.
- Task ada dan action benar, tetapi Ubuntu tidak Running: periksa riwayat Task Scheduler dan jalankan VBS secara terkontrol untuk mengisolasi masalah WSL.

Log utama:

```text
C:\ProgramData\WSL-Setup\KeepAlive-setup.log
```

### Jika masih belum bisa, buat KeepAlive secara manual

Gunakan langkah ini **hanya jika installer tetap gagal**. Perintah berikut membuat ulang launcher VBS dan Scheduled Task dengan nama yang sama. Jalankan seluruh blok dalam **Windows PowerShell sebagai Administrator**, menggunakan akun Windows yang biasa dipakai untuk login dan menjalankan Ubuntu.

> Blok ini hanya membuat launcher dan task KeepAlive. Tidak menghapus, menginstal ulang, atau mereset distro Ubuntu.

**Salin seluruh blok berikut sekaligus:**

```powershell
$ErrorActionPreference = 'Stop'

# 1. Tetapkan konfigurasi
$distro = 'Ubuntu-24.04'
$taskName = 'Ubuntu-24.04 KeepAlive'
$folder = Join-Path $env:ProgramData 'WSL-Setup'
$vbsFile = Join-Path $folder 'KeepAlive.vbs'
$wscript = Join-Path $env:WINDIR 'System32\wscript.exe'
$wsl = Join-Path $env:WINDIR 'System32\wsl.exe'

# 2. Pastikan distro dapat dijalankan.
# Jangan mengandalkan parsing output "wsl --list --quiet": pada sebagian
# Windows PowerShell 5.1 output native WSL dapat terbaca dengan karakter NUL.
# Uji langsung distro yang dituju menjadi pemeriksaan yang lebih akurat.
Write-Host "Menguji distro $distro..." -ForegroundColor Cyan
$testOutput = & $wsl -d $distro --exec /bin/true 2>&1
$testExit = $LASTEXITCODE
if ($testExit -ne 0) {
    $testOutput | ForEach-Object { Write-Host $_ }
    throw "Ubuntu-24.04 tidak dapat dijalankan (exit $testExit). Periksa nama distro dengan: wsl.exe --list --verbose"
}
Write-Host "Ubuntu-24.04 terdeteksi dan perintah uji berhasil." -ForegroundColor Green

# 3. Buat folder dan launcher VBS tersembunyi
New-Item -ItemType Directory -Path $folder -Force | Out-Null

$vbs = @'
Option Explicit
Dim shell, wslPath, command
Set shell = CreateObject("WScript.Shell")
wslPath = shell.ExpandEnvironmentStrings("%WINDIR%") & "\System32\wsl.exe"
command = """" & wslPath & """ -d Ubuntu-24.04 --exec /bin/sleep infinity"
shell.Run command, 0, False
Set shell = Nothing
'@

Set-Content -LiteralPath $vbsFile -Value $vbs -Encoding ASCII -Force
if (-not (Test-Path -LiteralPath $vbsFile -PathType Leaf)) {
    throw "Gagal membuat launcher: $vbsFile"
}
if ((Get-Content -LiteralPath $vbsFile -Raw) -notmatch 'sleep infinity') {
    throw 'Isi KeepAlive.vbs tidak valid.'
}

# 4. Gunakan akun Windows yang sedang menjalankan PowerShell
$userId = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
Write-Host "Akun task: $userId" -ForegroundColor Cyan

# 5. Hapus task lama dengan nama sama jika ada, lalu daftarkan ulang
$oldTask = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($oldTask) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
}

$action = New-ScheduledTaskAction -Execute $wscript -Argument "//B //NoLogo `"$vbsFile`""
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
$principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Starts Ubuntu 24.04 WSL invisibly after Windows user logon.' -Force | Out-Null

# 6. Verifikasi task dan action
$task = Get-ScheduledTask -TaskName $taskName -ErrorAction Stop
$task | Select-Object TaskName, TaskPath, State
$task.Actions | Format-List Execute, Arguments

if ($task.Actions.Execute -ne $wscript -or $task.Actions.Arguments -notmatch [regex]::Escape($vbsFile)) {
    throw 'Task terdaftar, tetapi action tidak mengarah ke KeepAlive.vbs.'
}

# 7. Uji jalankan task sekarang
Start-ScheduledTask -TaskName $taskName
Start-Sleep -Seconds 5
& $wsl --list --running

Write-Host "Selesai. Launcher: $vbsFile" -ForegroundColor Green
Write-Host "Task dibuat untuk berjalan saat akun Windows ini login." -ForegroundColor Green
```

**Hasil yang diharapkan:**
- Perintah `Test-Path` untuk file VBS bernilai True.
- Task `Ubuntu-24.04 KeepAlive` muncul pada hasil `Get-ScheduledTask`.
- Setelah uji jalan, `wsl.exe --list --running` menampilkan `Ubuntu-24.04`.

Jika task berhasil dibuat tetapi Ubuntu tetap tidak Running, kirimkan seluruh output blok tersebut. Jangan mengulang blok berkali-kali sebelum memeriksa error yang tampil.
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

Jika GitHub Raw tidak dapat diakses, gunakan file `Setup-WSL-Ubuntu24.ps1` yang sudah diunduh dari repository atau salinan installer yang disimpan secara lokal. Jangan menyalin kode installer dari README karena dokumentasi tidak lagi menyimpan salinan script yang bisa tertinggal dari versi terbaru.

Jalankan file lokal melalui PowerShell:

```powershell
$File = Join-Path $env:USERPROFILE 'Downloads\Setup-WSL-Ubuntu24.ps1'
if (-not (Test-Path -LiteralPath $File)) { throw "File tidak ditemukan: $File" }
Unblock-File -LiteralPath $File -ErrorAction SilentlyContinue
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $File
```

Installer akan memperbarui task KeepAlive dan membuat VBS tersembunyi di `C:\ProgramData\WSL-Setup\KeepAlive.vbs`.

### Menjalankan file installer

Gunakan file `Setup-WSL-Ubuntu24.ps1` dari repository. Hindari menyalin salinan script panjang ke README karena salinan dapat tertinggal dari versi installer terbaru. Cara instalasi cepat di bagian atas README selalu mengambil versi terbaru dari branch `main`.
