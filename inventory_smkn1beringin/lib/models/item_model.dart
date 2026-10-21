import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

// ==========================================
// MODEL USER ACCOUNT
// ==========================================

const String defaultAdminUsername = 'admin1';
const String defaultUserUsername = 'user1';

// Identifier akun bawaan lama dibersihkan saat membaca data lokal agar
// kredensial demo sebelumnya tidak tetap aktif setelah perubahan akun.
const Set<String> _legacyDefaultAccountIdentifiers = {
  'mhdzidanarkaanofc@gmail.com',
  'zidanarkaan8@gmail.com',
};

class UserAccount {
  final String email;
  final String username;
  final String password;
  final String role; // 'Admin' atau 'User'
  // Akun hasil registrasi wajib menunggu keputusan Admin.
  final String approvalStatus; // 'Menunggu Konfirmasi', 'Diterima', 'Ditolak'
  final bool isRegistrationRequest;

  // Hanya akun Admin bawaan yang mendapat akses konfirmasi pendaftaran.
  // Penanda ini tidak dimuat dari penyimpanan/JSON akun registrasi.
  final bool canReviewRegistrations;
  bool get isDefaultAdmin =>
      canReviewRegistrations &&
      normalizeUsername(username) == defaultAdminUsername &&
      normalizeRole(role) == 'Admin';

  UserAccount({
    required this.email,
    required this.username,
    required this.password,
    required this.role,
    this.approvalStatus = 'Diterima',
    this.isRegistrationRequest = false,
    this.canReviewRegistrations = false,
  });

  static String normalizeRole(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'admin') {
      return 'Admin';
    }
    return 'User';
  }

  static String normalizeEmail(String? raw) {
    return (raw ?? '').trim().toLowerCase();
  }

  static String normalizeUsername(String? raw) {
    return (raw ?? '').trim().toLowerCase();
  }

  static String normalizeApprovalStatus(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'menunggu' ||
        clean == 'pending' ||
        clean == 'menunggu konfirmasi') {
      return 'Menunggu Konfirmasi';
    }
    if (clean == 'ditolak' || clean == 'rejected') {
      return 'Ditolak';
    }
    if (clean == 'diterima' ||
        clean == 'disetujui' ||
        clean == 'approved' ||
        clean == 'accepted' ||
        clean == 'active' ||
        clean == 'aktif') {
      return 'Diterima';
    }
    // Status eksplisit yang tidak dikenal diperlakukan sebagai menunggu
    // konfirmasi agar data registrasi yang tidak valid tidak otomatis aktif.
    return 'Menunggu Konfirmasi';
  }

  UserAccount copyWithApprovalStatus(String status) {
    return UserAccount(
      email: email,
      username: username,
      password: password,
      role: role,
      approvalStatus: normalizeApprovalStatus(status),
      isRegistrationRequest: isRegistrationRequest,
      canReviewRegistrations: canReviewRegistrations,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': normalizeEmail(email),
      'username': normalizeUsername(username),
      'password': password,
      'role': normalizeRole(role),
      'approvalStatus': normalizeApprovalStatus(approvalStatus),
      'isRegistrationRequest': isRegistrationRequest,
    };
  }

  factory UserAccount.fromMap(Map<String, dynamic> map) {
    final String email = normalizeEmail(map['email']?.toString());
    final String storedUsername = normalizeUsername(
      map['username']?.toString(),
    );
    // Kompatibilitas data lokal versi lama yang belum menyimpan username:
    // ambil bagian sebelum @ agar akun lama tetap bisa login.
    final String username = storedUsername.isNotEmpty
        ? storedUsername
        : (email.contains('@') ? email.split('@').first : email);

    final bool isRegistrationRequest =
        map['isRegistrationRequest'] == true;
    final bool hasExplicitApprovalStatus =
        map['approvalStatus'] != null || map['status'] != null;
    final String approvalStatus = hasExplicitApprovalStatus
        ? normalizeApprovalStatus(
            (map['approvalStatus'] ?? map['status']).toString(),
          )
        : (isRegistrationRequest ? 'Menunggu Konfirmasi' : 'Diterima');

    return UserAccount(
      email: email,
      username: normalizeUsername(username),
      password: map['password']?.toString() ?? '',
      role: normalizeRole(map['role']?.toString()),
      approvalStatus: approvalStatus,
      isRegistrationRequest: isRegistrationRequest,
      // Jangan pernah menerima hak konfirmasi dari data yang tersimpan.
    );
  }
}

// ==========================================
// MODEL ITEM (TASK & INVENTORY)
// ==========================================

class ItemModel {
  final String id;
  String nama;
  String kategori; // 'Barang' atau 'Tugas'
  String status; // Pengajuan awal: Pending untuk Barang maupun Tugas; status akhir diatur Admin.
  String keterangan;
  int jumlah;
  String createdBy;

  ItemModel({
    required this.id,
    required this.nama,
    required this.kategori,
    required this.status,
    required this.keterangan,
    required this.jumlah,
    required this.createdBy,
  });

  static String generateId() {
    final int timestamp = DateTime.now().microsecondsSinceEpoch;
    final int random = Random().nextInt(99999);
    return 'item_${timestamp}_$random';
  }

  static String normalizeCategory(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'tugas' || clean == 'task') {
      return 'Tugas';
    }
    if (clean == 'barang' ||
        clean == 'inventaris' ||
        clean == 'inventory' ||
        clean == 'item') {
      return 'Barang';
    }
    // Nilai kategori yang tidak dikenal dipetakan ke Barang sebagai nilai aman.
    return 'Barang';
  }

  static String normalizeStatus(String? rawStatus, String kategori) {
    final String cleanStatus = (rawStatus ?? '').trim();

    final String lower = cleanStatus.toLowerCase();

    if (kategori == 'Tugas') {
      // Normalisasi status Bahasa Indonesia dan label dari versi LKPU awal.
      if (lower == 'belum selesai' ||
          lower == 'pending' ||
          lower == 'pending approval' ||
          lower == 'to do' ||
          lower == 'todo') {
        return 'Pending';
      }
      if (lower == 'proses' ||
          lower == 'in progress' ||
          lower == 'in-progress' ||
          lower == 'ongoing') {
        return 'Proses';
      }
      if (lower == 'selesai' ||
          lower == 'completed' ||
          lower == 'complete' ||
          lower == 'done') {
        return 'Selesai';
      }
      return 'Pending';
    }

    if (lower == 'pending' ||
        lower == 'menunggu' ||
        lower == 'menunggu persetujuan' ||
        lower == 'pending approval') {
      return 'Pending';
    }
    if (lower == 'tersedia' || lower == 'available') return 'Tersedia';
    if (lower == 'dipinjam' || lower == 'borrowed' || lower == 'loaned') {
      return 'Dipinjam';
    }
    if (lower == 'rusak' || lower == 'damaged' || lower == 'broken') {
      return 'Rusak';
    }
    if (lower == 'habis' ||
        lower == 'out of stock' ||
        lower == 'out-of-stock') {
      return 'Habis';
    }
    return 'Tersedia';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama': nama.trim(),
      'kategori': kategori,
      'status': status,
      'keterangan': keterangan.trim(),
      'jumlah': jumlah,
      'createdBy': createdBy.trim(),
    };
  }

  factory ItemModel.fromMap(Map<String, dynamic> map) {
    // Nama field Inggris menerima data yang pernah disimpan oleh contoh LKPU.
    final dynamic rawCategory = map['kategori'] ?? map['category'];
    final dynamic rawName = map['nama'] ?? map['title'] ?? map['name'];
    final dynamic rawQuantity = map['jumlah'] ?? map['quantity'] ?? map['count'];
    final dynamic rawDescription =
        map['keterangan'] ?? map['description'] ?? map['notes'];
    final dynamic rawCreator = map['createdBy'] ?? map['created_by'];

    final String cat = normalizeCategory(rawCategory?.toString());
    final String stat = normalizeStatus(map['status']?.toString(), cat);

    // Pertahankan aturan asli: jumlah Tugas boleh 0, tetapi jumlah Barang
    // minimal 1. Batasi nilai yang terlalu besar agar tetap konsisten dengan form.
    int parsedJumlah =
        int.tryParse(rawQuantity?.toString() ?? '') ?? (cat == 'Barang' ? 1 : 0);
    if (parsedJumlah < 0) {
      parsedJumlah = 0;
    }
    if (cat == 'Barang' && parsedJumlah == 0) {
      parsedJumlah = 1;
    }
    if (parsedJumlah > 99999) {
      parsedJumlah = 99999;
    }

    final String rawId = map['id']?.toString() ?? '';
    final String finalId = rawId.trim().isNotEmpty ? rawId.trim() : generateId();

    final String rawCreated = rawCreator?.toString() ?? '';
    final String finalCreated = rawCreated.trim().isNotEmpty
        ? rawCreated.trim()
        : 'Sistem';

    return ItemModel(
      id: finalId,
      nama: rawName?.toString() ?? '',
      kategori: cat,
      status: stat,
      keterangan: rawDescription?.toString() ?? '',
      jumlah: parsedJumlah,
      createdBy: finalCreated,
    );
  }
}

// ==========================================
// PENYIMPANAN AKUN
// ==========================================

const String _accountsStorageKey = 'task_inventory_accounts_v2';

final List<UserAccount> _defaultAccounts = [
  UserAccount(
    email: defaultAdminUsername,
    username: defaultAdminUsername,
    password: 'password',
    role: 'Admin',
    canReviewRegistrations: true,
  ),
  UserAccount(
    email: defaultUserUsername,
    username: defaultUserUsername,
    password: 'password',
    role: 'User',
  ),
];

List<UserAccount> registeredUsers = List<UserAccount>.from(_defaultAccounts);

Future<void> loadRegisteredUsers() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? rawData = prefs.getString(_accountsStorageKey);

    if (rawData == null || rawData.isEmpty) {
      registeredUsers = List<UserAccount>.from(_defaultAccounts);
      await saveRegisteredUsers();
      return;
    }

    final dynamic decoded = jsonDecode(rawData);
    if (decoded is! List) {
      registeredUsers = List<UserAccount>.from(_defaultAccounts);
      return;
    }

    final List<UserAccount> loadedUsers = decoded
        .whereType<Map<String, dynamic>>()
        .map(UserAccount.fromMap)
        .where((user) => user.username.isNotEmpty && user.password.isNotEmpty)
        .toList();

    // Username menjadi identitas utama akun. Email dari versi lama tetap
    // dibaca agar akun lama tidak hilang saat aplikasi diperbarui.
    final Map<String, UserAccount> accountsByUsername = {
      for (final UserAccount account in _defaultAccounts)
        UserAccount.normalizeUsername(account.username): account,
    };

    for (final UserAccount user in loadedUsers) {
      final String normalizedUsername =
          UserAccount.normalizeUsername(user.username);
      final String normalizedEmail = UserAccount.normalizeEmail(user.email);
      final bool isBuiltInAccount = _defaultAccounts.any(
            (account) =>
                UserAccount.normalizeUsername(account.username) ==
                normalizedUsername,
          ) ||
          _legacyDefaultAccountIdentifiers.contains(normalizedEmail);
      if (isBuiltInAccount || normalizedUsername.isEmpty) continue;
      accountsByUsername[normalizedUsername] = user;
    }

    registeredUsers = accountsByUsername.values.toList();
  } catch (_) {
    // Akun demo tetap tersedia jika penyimpanan lokal gagal dibaca.
    registeredUsers = List<UserAccount>.from(_defaultAccounts);
  }
}

Future<bool> saveRegisteredUsers() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String rawData = jsonEncode(
      registeredUsers.map((user) => user.toMap()).toList(),
    );
    return await prefs.setString(_accountsStorageKey, rawData);
  } catch (_) {
    return false;
  }
}


 // ==========================================
 // PENYIMPANAN DATA INVENTARIS & TUGAS
 // DATA TAMBAHAN SEMENTARA DI MEMORI
 // ==========================================

List<ItemModel> _getDefaultItems() {
  return [
    ItemModel(
      id: 'item_init_1',
      nama: 'Laptop Asus Lab RPL',
      kategori: 'Barang',
      status: 'Tersedia',
      keterangan: 'Kondisi baik, tersimpan di lemari Lab RPL',
      jumlah: 15,
      createdBy: defaultAdminUsername,
    ),
    ItemModel(
      id: 'item_init_2',
      nama: 'Pengecekan Komputer Lab TJKT',
      kategori: 'Tugas',
      status: 'Pending',
      keterangan: 'Periksa sistem operasi dan koneksi internet',
      jumlah: 1,
      createdBy: defaultUserUsername,
    ),
  ];
}

// Data bawaan selalu tersedia ketika aplikasi baru dijalankan.
List<ItemModel> _itemsInMemory = _getDefaultItems();

// Membuat salinan supaya data yang ditampilkan tidak mengubah
// objek asli secara tidak sengaja.
ItemModel _copyItem(ItemModel item) {
  return ItemModel(
    id: item.id,
    nama: item.nama,
    kategori: item.kategori,
    status: item.status,
    keterangan: item.keterangan,
    jumlah: item.jumlah,
    createdBy: item.createdBy,
  );
}

// Membaca data dari list sementara.
Future<List<ItemModel>> loadItems() async {
  return _itemsInMemory.map(_copyItem).toList();
}

// Menyimpan perubahan hanya di memori aplikasi.
// Tidak disimpan ke SharedPreferences atau database.
Future<bool> saveItems(List<ItemModel> items) async {
  _itemsInMemory = items.map(_copyItem).toList();
  return true;
}
