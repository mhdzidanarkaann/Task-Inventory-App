Aplikasi ini jalan offline tanpa database (nggak pakai Firebase, MySQL, atau SQLite). Data akun cuma disimpan di SharedPreferences bawaan Flutter dan di file kodingan (lib/models/item_model.dart).

Sebelumnya, karna datanya kepisah antara laptop dan HP, tiap ada akun baru harus bolak-balik build ulang ke HP lewat kabel USB. Sekarang sudah dibuatkan jembatan sinkronisasi lewat Wi-Fi lokal (tools/sync_server.dart di port 4545) supaya HP dan laptop bisa langsung kirim-terima data akun selama berada di Wi-Fi yang sama.

Cara pakainya:
1. Pastikan HP dan laptop nyambung ke Wi-Fi atau hotspot yang sama.
   (Catatan: kalau jaringan Wi-Fi di Windows masih mode Public, ubah dulu ke Private di Settings -> Network & internet -> Wi-Fi biar koneksi dari HP nggak diblokir firewall).
2. Jalanin server jembatannya di laptop dengan klik 2x file JALANKAN_SERVER.bat, atau lewat terminal di folder project:
   dart tools/sync_server.dart
   Nanti bakal muncul alamat IP laptop (misalnya 192.168.0.253:4545). Biarin jendela servernya tetap kebuka.
3. Di terminal lain, jalanin aplikasi web di laptop:
   flutter run -d chrome
   Kalau di HP belum terpasang versi terbaru, jalankan flutter run ke HP sekali saja lewat USB, setelah itu nggak perlu colok kabel lagi.
4. Buka aplikasi di HP, klik tombol Server Wi-Fi di halaman login, masukin alamat IP yang muncul di terminal laptop tadi, lalu klik Simpan. Untuk di Chrome laptop cukup pakai 127.0.0.1:4545.
5. Buat ngetes: daftar akun baru dari HP -> login admin1 (password: password) di laptop -> klik Terima -> akunnya langsung bisa dipakai login di HP tanpa perlu build ulang.
