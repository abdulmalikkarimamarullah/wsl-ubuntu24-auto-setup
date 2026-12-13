# WSL Ubuntu 24.04 Auto Setup

Installer otomatis untuk menyiapkan **WSL 2 + Ubuntu 24.04** pada Windows 10/11.

Script dirancang agar dapat dijalankan ulang dengan aman. Script tidak menjalankan `wsl --unregister`, reset, atau penghapusan distro yang sudah ada.

## Instalasi cepat (copy-paste)

1. Buka **Windows PowerShell**. Script akan meminta hak Administrator melalui UAC jika belum dijalankan sebagai Administrator.
2. Salin seluruh perintah berikut dan tekan Enter:

```powershell
$url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/c898545a1978e7100b8fee0bb1216b3800353939/Setup-WSL-Ubuntu24.ps1"
$file = "$env:TEMP\Setup-WSL-Ubuntu24.ps1"

curl.exe -fL $url -o $file

if ($LASTEXITCODE -ne 0) {
    throw "Download script gagal."
}

$content = Get-Content -Raw $file

if ($content -notmatch "v4 / exit-code detection") {
    throw "Script yang terunduh bukan revisi yang diharapkan. Dibatalkan."
}

Write-Host "Script berhasil diunduh dan diverifikasi." -ForegroundColor Green

powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
```

Perintah tersebut mengambil script dari commit tertentu, bukan dari file lokal atau cache versi sebelumnya. Pemeriksaan penanda revisi mencegah menjalankan file yang tidak sesuai.

## Yang dilakukan installer

- Memeriksa fitur Windows **Windows Subsystem for Linux** dan **Virtual Machine Platform**; mengaktifkannya jika belum aktif.
- Memeriksa versi WSL dan mencoba pembaruan melalui jalur download web; menggunakan `winget` sebagai alternatif bila diperlukan.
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

## Jika diminta restart

Jika installer menyatakan Windows perlu restart:

1. Simpan pekerjaan dan restart Windows.
2. Login kembali ke akun Windows.
3. Jalankan ulang perintah instalasi cepat di atas.
4. Installer akan melanjutkan pemeriksaan dan konfigurasi.

Jangan menghapus atau unregister distro Ubuntu untuk mengatasi pesan restart tersebut.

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

### Kasus: Ubuntu `Running`, tetapi task tidak ditemukan

Contoh hasil diagnosis yang pernah ditemui:

- `wsl --list --verbose` menampilkan `Ubuntu-24.04`, status `Running`, versi `2`.
- `Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive"` menghasilkan `No MSFT_ScheduledTask objects found`.
- `bcdedit` menampilkan `hypervisorlaunchtype Auto`.
- WMI dapat menampilkan `VirtualizationFirmwareEnabled`, `VMMonitorModeExtensions`, dan `SecondLevelAddressTranslationExtensions` sebagai `False`.

**Kesimpulan yang aman:** distro WSL 2 terlihat sedang berjalan, tetapi Scheduled Task KeepAlive memang belum terdaftar. Ini dua hal yang berbeda. Nilai WMI `False` pada kondisi tersebut tidak boleh langsung dipakai untuk menyimpulkan bahwa WSL 2 tidak dapat berjalan atau CPU tidak mendukung virtualisasi. Catat hasilnya dan lakukan pemeriksaan firmware/BIOS terpisah jika masalah virtualisasi masih muncul.

Jika Ubuntu sudah terdaftar dan dapat dijalankan, task dapat didaftarkan secara manual untuk akun Windows yang sedang login. Jalankan **PowerShell dengan akun Windows yang sama** (gunakan Administrator jika kebijakan komputer meminta elevasi):

```powershell
$taskName = "Ubuntu-24.04 KeepAlive"
$distro = "Ubuntu-24.04"
$wslExe = (Get-Command wsl.exe).Source
$userId = [Security.Principal.WindowsIdentity]::GetCurrent().Name

# Pastikan distro terdaftar sebelum membuat task.
$distros = wsl.exe --list --quiet
if ($LASTEXITCODE -ne 0 -or (($distros -join " ") -notmatch "Ubuntu-24\.04")) {
    throw "Distro Ubuntu-24.04 belum terdaftar. Task tidak dibuat."
}

# Hindari menimpa task yang mungkin sudah ada.
$existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($existing) {
    throw "Task '$taskName' sudah ada. Periksa task tersebut; tidak dibuat duplikat."
}

$action = New-ScheduledTaskAction -Execute $wslExe -Argument "-d $distro --exec /bin/sleep infinity"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $userId
$principal = New-ScheduledTaskPrincipal -UserId $userId -LogonType Interactive -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description "Keeps Ubuntu 24.04 WSL running after Windows user logon."

# Mulai sekarang juga, tanpa menunggu login Windows berikutnya.
Start-ScheduledTask -TaskName $taskName
Start-Sleep -Seconds 5

Get-ScheduledTask -TaskName $taskName |
    Select-Object TaskName, TaskPath, State
wsl.exe --list --running
```

Hasil yang diharapkan: task terdaftar dan Ubuntu-24.04 muncul pada daftar distro yang sedang berjalan. Setelah itu, lakukan **Sign out** lalu login kembali untuk menguji trigger `At log on`.

Jika perintah pembuatan task gagal, simpan pesan error lengkapnya. Jangan mengubah BIOS atau membuat task tambahan secara acak hanya untuk mengatasi error pendaftaran task.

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
