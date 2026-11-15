Aplikasi ini jalan full offline (nggak pakai database online kayak Firebase atau MySQL). Jadi, data di laptop sama di HP itu kepisah, nggak otomatis nyambung lewat internet.

Karna kepisah, satu-satunya cara biar akun baru yang baru didaftarin lewat Chrome di laptop bisa ikut kebawa ke HP adalah dengan nyelipin data akunnya langsung ke dalam file kodingan (lib/models/item_model.dart) sebelum aplikasinya di-build ke HP lewat kabel USB (flutter run).

Masalahnya, Chrome punya sistem keamanan yang ngeblokir website buat ngedit file di harddisk laptop secara langsung. Makanya, kita butuh "jembatan" berupa script ringan yang jalan di PowerShell (port 4545). Tugasnya simpel: nangkep data akun baru dari Chrome, terus otomatis nulisin datanya ke file kodingan tadi.

Cara ngetesnya:
1. buka powershell, terus jalanin script jembatannya
(dart $env:TEMP\account_sync_server.dart)