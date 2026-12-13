# WSL Ubuntu 24.04 Auto Setup

Installer otomatis untuk menyiapkan **WSL 2 + Ubuntu 24.04** pada Windows 10/11.

Script dirancang agar dapat dijalankan ulang dengan aman. Script tidak menjalankan `wsl --unregister`, reset, atau penghapusan distro yang sudah ada.

## Instalasi cepat (copy-paste)

1. Buka **Windows PowerShell**. Script akan meminta hak Administrator melalui UAC jika belum dijalankan sebagai Administrator.
2. Salin seluruh perintah berikut dan tekan Enter:

```powershell
$url = "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/edd28e765709f7f2a52fc7ca387994369d25eec8/Setup-WSL-Ubuntu24.ps1"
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
