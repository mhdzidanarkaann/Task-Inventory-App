import 'dart:convert';
import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// start model user account
const String defaultAdminUsername = 'admin1';
const String defaultUserUsername = 'user1';

class UserAccount {
  final String email;
  final String username;
  final String password;
  final String role; // 'Admin' atau 'User'
  final String approvalStatus; // 'Menunggu Konfirmasi', 'Diterima', 'Ditolak'
  final bool isRegistrationRequest;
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
    final String username = storedUsername.isNotEmpty
        ? storedUsername
        : (email.contains('@') ? email.split('@').first : email);

    final bool isRegistrationRequest = map['isRegistrationRequest'] == true;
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
    );
  }
}
// end model user account

// start model item (task & inventory)
class ItemModel {
  final String id;
  String nama;
  String kategori; // 'Barang' atau 'Tugas'
  String status;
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
    return 'Barang';
  }

  static String normalizeStatus(String? rawStatus, String kategori) {
    final String cleanStatus = (rawStatus ?? '').trim();
    final String lower = cleanStatus.toLowerCase();

    if (kategori == 'Tugas') {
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
    final dynamic rawCategory = map['kategori'] ?? map['category'];
    final dynamic rawName = map['nama'] ?? map['title'] ?? map['name'];
    final dynamic rawQuantity = map['jumlah'] ?? map['quantity'] ?? map['count'];
    final dynamic rawDescription =
        map['keterangan'] ?? map['description'] ?? map['notes'];
    final dynamic rawCreator = map['createdBy'] ?? map['created_by'];

    final String cat = normalizeCategory(rawCategory?.toString());
    final String stat = normalizeStatus(map['status']?.toString(), cat);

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
// end model item

// start penyimpanan akun
const String _accountsStorageKey = 'task_inventory_accounts_v3';

// start default accounts
final List<UserAccount> _defaultAccounts = [
  UserAccount(
    email: defaultAdminUsername,
    username: defaultAdminUsername,
    password: 'password',
    role: 'Admin',
    approvalStatus: 'Diterima',
    canReviewRegistrations: true,
  ),
  UserAccount(
    email: defaultUserUsername,
    username: defaultUserUsername,
    password: 'password',
    role: 'User',
    approvalStatus: 'Diterima',
  ),
];
// end default accounts

// start registered accounts
final List<UserAccount> _registeredAccounts = [
  UserAccount(
    email: 'zidanarkaan6@gmail.com',
    username: 'zidanarkaan6',
    password: 'qwerty2019',
    role: 'Admin',
    approvalStatus: 'Menunggu Konfirmasi',
    isRegistrationRequest: true,
  ),
  UserAccount(
    email: 'mhdzidanarkaann@gmail.com',
    username: 'mhdzidanarkaann',
    password: 'qwerty2019',
    role: 'User',
    approvalStatus: 'Menunggu Konfirmasi',
    isRegistrationRequest: true,
  ),
];
// end registered accounts

List<UserAccount> registeredUsers = [
  ..._defaultAccounts,
  ..._registeredAccounts,
];

void _mergeDecodedAccounts(
  dynamic decoded,
  Map<String, UserAccount> accountsByEmail,
) {
  if (decoded is! List) return;

  for (final dynamic entry in decoded) {
    if (entry is Map) {
      final Map<String, dynamic> mapEntry = Map<String, dynamic>.from(entry);
      final UserAccount user = UserAccount.fromMap(mapEntry);

      if (user.email.isEmpty || user.password.isEmpty) {
        continue;
      }

      final String normalizedEmail = UserAccount.normalizeEmail(user.email);
      if (normalizedEmail == defaultAdminUsername ||
          normalizedEmail == defaultUserUsername) {
        continue;
      }

      final UserAccount? existing = accountsByEmail[normalizedEmail];
      if (existing != null &&
          existing.approvalStatus == 'Diterima' &&
          user.approvalStatus != 'Diterima') {
        continue;
      }

      accountsByEmail[normalizedEmail] = user;
    }
  }
}

// start konfigurasi & sinkronisasi server wifi
const String _serverHostKey = 'task_inventory_server_host';
const String defaultServerHost = '127.0.0.1:4545';

Future<String> getServerHost() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? saved = prefs.getString(_serverHostKey);
    if (saved != null && saved.trim().isNotEmpty) {
      return saved.trim();
    }
  } catch (_) {}
  return defaultServerHost;
}

Future<void> setServerHost(String host) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String clean = host.trim().replaceAll('http://', '').replaceAll('https://', '').replaceAll('/', '');
    if (!clean.contains(':')) {
      clean = '$clean:4545';
    }
    await prefs.setString(_serverHostKey, clean);
  } catch (_) {}
}

Future<String?> testServerConnectionResult(String host) async {
  try {
    String clean = host.trim().replaceAll('http://', '').replaceAll('https://', '').replaceAll('/', '');
    if (!clean.contains(':')) {
      clean = '$clean:4545';
    }
    final Uri uri = Uri.parse('http://$clean/');
    final NetworkAssetBundle bundle = NetworkAssetBundle(uri);
    final int ts = DateTime.now().millisecondsSinceEpoch;
    final ByteData data = await bundle
        .load('api/ping?t=$ts')
        .timeout(const Duration(seconds: 4));
    final String respStr = utf8.decode(data.buffer.asUint8List());
    final dynamic decoded = jsonDecode(respStr);
    if (decoded is Map && decoded['status'] == 'ok') {
      return null; // Sukses
    }
    return 'Respon server tidak valid ($respStr)';
  } catch (e) {
    return e.toString();
  }
}

Future<bool> testServerConnection(String host) async {
  final error = await testServerConnectionResult(host);
  return error == null;
}

Future<bool> fetchAccountsFromServer() async {
  try {
    final String host = await getServerHost();
    final Uri uri = Uri.parse('http://$host/');
    final NetworkAssetBundle bundle = NetworkAssetBundle(uri);
    final int ts = DateTime.now().millisecondsSinceEpoch;
    final ByteData data = await bundle
        .load('api/accounts?t=$ts')
        .timeout(const Duration(seconds: 4));
    final String jsonStr = utf8.decode(data.buffer.asUint8List());
    final dynamic decoded = jsonDecode(jsonStr);

    if (decoded is List) {
      final Map<String, UserAccount> accountsByEmail = {
        for (final UserAccount account in [
          ..._defaultAccounts,
          ..._registeredAccounts,
        ])
          UserAccount.normalizeEmail(account.email): account,
      };

      _mergeDecodedAccounts(decoded, accountsByEmail);
      registeredUsers = accountsByEmail.values.toList();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final List rawList = registeredUsers.map((u) => u.toMap()).toList();
      await prefs.setString(_accountsStorageKey, jsonEncode(rawList));
      return true;
    }
  } catch (_) {}
  return false;
}

Future<bool> pushAccountsToServer() async {
  try {
    final String host = await getServerHost();
    final List rawList = registeredUsers.map((u) => u.toMap()).toList();
    final String rawData = jsonEncode(rawList);
    final String encoded = base64Url.encode(utf8.encode(rawData));
    final int ts = DateTime.now().millisecondsSinceEpoch;

    final Uri uri = Uri.parse('http://$host/');
    final NetworkAssetBundle bundle = NetworkAssetBundle(uri);
    final ByteData data = await bundle
        .load('api/sync?data=$encoded&t=$ts')
        .timeout(const Duration(seconds: 5));
    final String respStr = utf8.decode(data.buffer.asUint8List());
    final dynamic decoded = jsonDecode(respStr);

    if (decoded is List) {
      final Map<String, UserAccount> accountsByEmail = {
        for (final UserAccount account in [
          ..._defaultAccounts,
          ..._registeredAccounts,
        ])
          UserAccount.normalizeEmail(account.email): account,
      };
      _mergeDecodedAccounts(decoded, accountsByEmail);
      registeredUsers = accountsByEmail.values.toList();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _accountsStorageKey,
        jsonEncode(registeredUsers.map((u) => u.toMap()).toList()),
      );
    }
    return true;
  } catch (_) {
    return false;
  }
}
// end konfigurasi & sinkronisasi server wifi

Future<void> loadRegisteredUsers() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // Bersihkan cache lama versi v1 dan v2 agar storage kembali fresh
    await prefs.remove('task_inventory_accounts_v1');
    await prefs.remove('task_inventory_accounts_v2');

    final String? rawData = prefs.getString(_accountsStorageKey);

    final Map<String, UserAccount> accountsByEmail = {
      for (final UserAccount account in [
        ..._defaultAccounts,
        ..._registeredAccounts,
      ])
        UserAccount.normalizeEmail(account.email): account,
    };

    // Muat akun dari penyimpanan lokal perangkat (SharedPreferences)
    if (rawData != null && rawData.isNotEmpty) {
      try {
        _mergeDecodedAccounts(jsonDecode(rawData), accountsByEmail);
      } catch (_) {}
    }

    registeredUsers = accountsByEmail.values.toList();
  } catch (_) {
    registeredUsers = [
      ..._defaultAccounts,
      ..._registeredAccounts,
    ];
  }

  // Sinkronisasi otomatis dari Server Wi-Fi (background sync)
  fetchAccountsFromServer().then((_) {});
}

// start simpan akun & sync
Future<bool> saveRegisteredUsers() async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List rawList = [];

    for (final UserAccount user in registeredUsers) {
      rawList.add(user.toMap());
    }

    final String rawData = jsonEncode(rawList);
    final bool saved = await prefs.setString(_accountsStorageKey, rawData);

    // Kirim sinkronisasi ke Server Wi-Fi Laptop
    await pushAccountsToServer();

    return saved;
  } catch (_) {
    return false;
  }
}
// end simpan akun & sync
// end penyimpanan akun

// start penyimpanan data inventaris & tugas
const String itemsStorageKey = 'task_inventory_items_v2';
typedef ItemList = List<ItemModel>;

ItemList _getDefaultItems() {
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

Future<ItemList> loadItems() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final String? rawData = prefs.getString(itemsStorageKey);

  if (rawData == null) {
    final ItemList defaults = _getDefaultItems();
    await saveItems(defaults);
    return defaults;
  }

  if (rawData.trim() == '[]') {
    return [];
  }
  if (rawData.trim().isEmpty) {
    throw const FormatException(
      'Penyimpanan data inventaris kosong/tidak valid.',
    );
  }

  final dynamic decoded;
  try {
    decoded = jsonDecode(rawData);
  } catch (_) {
    throw const FormatException('Data inventaris lokal tidak valid.');
  }
  if (decoded is! List || decoded.any((entry) => entry is! Map)) {
    throw const FormatException(
      'Format penyimpanan data inventaris tidak valid.',
    );
  }

  bool schemaMigrationApplied = false;
  final ItemList loadedItems = [];

  for (final dynamic entry in decoded) {
    if (entry is Map) {
      final Map<String, dynamic> rawItem = Map<String, dynamic>.from(entry);
      final ItemModel item = ItemModel.fromMap(rawItem);

      final bool needsMigration =
          !rawItem.containsKey('nama') ||
          !rawItem.containsKey('kategori') ||
          !rawItem.containsKey('jumlah') ||
          !rawItem.containsKey('keterangan') ||
          rawItem['kategori']?.toString() != item.kategori ||
          rawItem['status']?.toString() != item.status ||
          rawItem['jumlah']?.toString() != item.jumlah.toString() ||
          rawItem['createdBy']?.toString() != item.createdBy;

      if (needsMigration) {
        schemaMigrationApplied = true;
      }

      if (item.nama.trim().isNotEmpty) {
        loadedItems.add(item);
      }
    }
  }

  if (schemaMigrationApplied) {
    await saveItems(loadedItems);
  }
  return loadedItems;
}

Future<bool> saveItems(ItemList items) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List rawList = [];
    for (final ItemModel item in items) {
      rawList.add(item.toMap());
    }
    final String rawData = jsonEncode(rawList);
    return await prefs.setString(itemsStorageKey, rawData);
  } catch (_) {
    return false;
  }
}
// end penyimpanan data inventaris & tugas