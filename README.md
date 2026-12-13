# WSL Ubuntu 24.04 Auto Setup

Installer otomatis untuk menyiapkan WSL 2 + Ubuntu 24.04 di Windows 10/11.

## Instalasi cepat

Buka PowerShell. Script akan meminta elevasi Administrator melalui UAC jika diperlukan. Salin-tempel:

```powershell
curl.exe -fL "https://raw.githubusercontent.com/abdulmalikkarimamarullah/wsl-ubuntu24-auto-setup/main/Setup-WSL-Ubuntu24.ps1?rev=ff8f7a7" -o "$env:TEMP\Setup-WSL-Ubuntu24.ps1"; if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\Setup-WSL-Ubuntu24.ps1" }
```

## Fitur

- Mengaktifkan fitur Windows Subsystem for Linux dan Virtual Machine Platform.
- Memeriksa dan mencoba memperbarui WSL modern.
- Mengatur WSL 2 sebagai default.
- Menginstal Ubuntu 24.04 hanya jika belum terdaftar.
- Membuat user Linux dan meminta password secara interaktif hanya untuk distro baru.
- Mengaktifkan systemd dan menetapkan default user.
- Mengatur WSL agar tidak berhenti otomatis saat idle.
- Mengaktifkan service ssh, cron, tailscaled, dan onvif-agent hanya jika unit service tersedia.
- Membuat Scheduled Task `Ubuntu-24.04 KeepAlive` dengan trigger **At log on**.
- Saat charger terpasang: layar mati setelah 5 menit, sleep/hibernate otomatis dinonaktifkan, dan lid close tidak membuat laptop sleep.
- Pengaturan daya baterai tidak diubah.

## Catatan penting

1. Jika fitur Windows baru diaktifkan, restart bila diminta lalu jalankan script lagi.
2. Script tidak menjalankan unregister, reset, atau penghapusan distro.
3. Jika Ubuntu sudah memiliki user UID 1000, user dan password yang ada dipertahankan.
4. Task KeepAlive berjalan setelah user Windows login, bukan sebelum login.
5. Password Linux diminta secara interaktif dan tidak disimpan di repository.
6. Untuk operasi terus-menerus, laptop harus tetap mendapat daya, ventilasi tidak tertutup, dan Windows tidak dimatikan/restart.
7. Tinjau isi script sebelum menjalankannya.

## Verifikasi

PowerShell:

```powershell
wsl --list --verbose
Get-ScheduledTask -TaskName "Ubuntu-24.04 KeepAlive"
```

Ubuntu:

```bash
systemctl --failed
```
