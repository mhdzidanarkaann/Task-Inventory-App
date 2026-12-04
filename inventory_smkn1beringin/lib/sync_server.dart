// ===========================================================================
// LOCAL WI-FI SYNC SERVER (SMKN 1 Beringin - Inventory App)
// Server lokal untuk menyinkronkan akun antara Laptop dan HP via jaringan Wi-Fi
// ===========================================================================

import 'dart:convert';
import 'dart:io';

File findModelFile() {
  final File cwdFile = File('lib/models/item_model.dart');
  if (cwdFile.existsSync()) return cwdFile;

  final Directory scriptDir = File(Platform.script.toFilePath()).parent;
  final File relativeFile =
      File('${scriptDir.parent.path}/lib/models/item_model.dart');
  if (relativeFile.existsSync()) return relativeFile;

  return cwdFile;
}

File findDbFile() {
  final Directory scriptDir = File(Platform.script.toFilePath()).parent;
  final File dbFile = File('${scriptDir.path}/sync_cache.json');
  return dbFile;
}

const List<int> _transparentPng = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82
];

void addCors(HttpResponse response, [HttpRequest? request]) {
  final String? origin = request?.headers.value('origin');
  if (origin != null && origin.isNotEmpty) {
    response.headers.set('Access-Control-Allow-Origin', origin);
  } else {
    response.headers.set('Access-Control-Allow-Origin', '*');
  }
  response.headers
    ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS, PUT, DELETE')
    ..set('Access-Control-Allow-Headers', '*')
    ..set('Access-Control-Allow-Credentials', 'true')
    ..set('Access-Control-Allow-Private-Network', 'true')
    ..set('Access-Control-Max-Age', '86400');
}

String escapeStr(String str) {
  return str
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$');
}

String generateCode(List<dynamic> accounts) {
  final StringBuffer buffer = StringBuffer();
  buffer.writeln('final List<UserAccount> _registeredAccounts = [');

  for (final dynamic item in accounts) {
    if (item is! Map) continue;
    final Map<String, dynamic> map = Map<String, dynamic>.from(item);
    final String email = (map['email'] ?? '').toString().trim();
    final String username = (map['username'] ?? '').toString().trim();
    final String password = (map['password'] ?? '').toString();
    final String role = (map['role'] ?? 'User').toString();
    final String approvalStatus =
        (map['approvalStatus'] ?? 'Diterima').toString();
    final bool isRegistrationRequest = map['isRegistrationRequest'] == true;

    final String emailLower = email.toLowerCase();
    final String userLower = username.toLowerCase();

    // Jangan masukkan akun bawaan admin1 / user1 ke _registeredAccounts
    if (email.isEmpty ||
        emailLower == 'admin1' ||
        userLower == 'admin1' ||
        emailLower == 'user1' ||
        userLower == 'user1') {
      continue;
    }

    buffer.writeln('  UserAccount(');
    buffer.writeln("    email: '${escapeStr(email)}',");
    buffer.writeln(
        "    username: '${escapeStr(username.isNotEmpty ? username : email)}',");
    buffer.writeln("    password: '${escapeStr(password)}',");
    buffer.writeln("    role: '${escapeStr(role)}',");
    buffer.writeln("    approvalStatus: '${escapeStr(approvalStatus)}',");
    if (isRegistrationRequest) {
      buffer.writeln('    isRegistrationRequest: true,');
    }
    buffer.writeln('  ),');
  }

  buffer.write('];');
  return buffer.toString();
}

List<Map<String, dynamic>> loadStoredAccounts(File dbFile, File modelFile) {
  if (dbFile.existsSync()) {
    try {
      final String content = dbFile.readAsStringSync();
      final dynamic decoded = jsonDecode(content);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }
    } catch (e) {
      stderr.writeln('Gagal membaca sync_cache.json: $e');
    }
  }

  // Jika belum ada file cache, inisialisasi dari item_model.dart
  final List<Map<String, dynamic>> initial = [];
  if (modelFile.existsSync()) {
    try {
      final String code = modelFile.readAsStringSync();
      final RegExp accountBlockRegex = RegExp(
        r"UserAccount\s*\(([\s\S]*?)\)",
        multiLine: true,
      );
      final Iterable<RegExpMatch> matches = accountBlockRegex.allMatches(code);
      for (final match in matches) {
        final String block = match.group(1) ?? '';
        final String? email =
            RegExp(r"email:\s*'([^']*)'").firstMatch(block)?.group(1);
        final String? username =
            RegExp(r"username:\s*'([^']*)'").firstMatch(block)?.group(1);
        final String? password =
            RegExp(r"password:\s*'([^']*)'").firstMatch(block)?.group(1);
        final String? role =
            RegExp(r"role:\s*'([^']*)'").firstMatch(block)?.group(1);
        final String? status =
            RegExp(r"approvalStatus:\s*'([^']*)'").firstMatch(block)?.group(1);
        final bool isReq = block.contains('isRegistrationRequest: true');

        if (email != null &&
            email.isNotEmpty &&
            email != 'admin1' &&
            email != 'user1') {
          initial.add({
            'email': email,
            'username': username ?? email,
            'password': password ?? '',
            'role': role ?? 'User',
            'approvalStatus': status ?? 'Diterima',
            'isRegistrationRequest': isReq,
          });
        }
      }
    } catch (_) {}
  }

  try {
    dbFile.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(initial));
  } catch (_) {}

  return initial;
}

void saveAccountsToDbAndModel(
  List<dynamic> accounts,
  File dbFile,
  File modelFile,
) {
  final Map<String, Map<String, dynamic>> byEmail = {};

  // Baca yang tersimpan sekarang dulu
  for (final acc in loadStoredAccounts(dbFile, modelFile)) {
    final em = (acc['email'] ?? '').toString().trim().toLowerCase();
    if (em.isNotEmpty) byEmail[em] = acc;
  }

  // Gabungkan dengan data baru
  for (final it in accounts) {
    if (it is! Map) continue;
    final map = Map<String, dynamic>.from(it);
    final em = (map['email'] ?? '').toString().trim().toLowerCase();
    if (em.isEmpty || em == 'admin1' || em == 'user1') continue;

    final existing = byEmail[em];
    if (existing != null &&
        existing['approvalStatus'] == 'Diterima' &&
        map['approvalStatus'] != 'Diterima') {
      // Jangan timpa akun yang sudah diterima menjadi pending
      continue;
    }
    byEmail[em] = map;
  }

  final List<Map<String, dynamic>> finalAccounts = byEmail.values.toList();

  // 1. Simpan ke JSON file
  try {
    dbFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(finalAccounts),
    );
  } catch (e) {
    stderr.writeln('Gagal menyimpan ke sync_cache.json: $e');
  }

  // 2. Simpan juga ke lib/models/item_model.dart agar kodingan tetap sinkron
  if (modelFile.existsSync()) {
    try {
      final String content = modelFile.readAsStringSync();
      final RegExp pattern = RegExp(
        r'final List<UserAccount> _registeredAccounts = \[[\s\S]*?\];',
      );
      if (pattern.hasMatch(content)) {
        final String newBlock = generateCode(finalAccounts);
        modelFile.writeAsStringSync(content.replaceFirst(pattern, newBlock));
      }
    } catch (e) {
      stderr.writeln('Gagal memperbarui item_model.dart: $e');
    }
  }
}

Future<void> main() async {
  final File modelFile = findModelFile();
  final File dbFile = findDbFile();

  // Inisialisasi file DB
  loadStoredAccounts(dbFile, modelFile);

  final HttpServer server = await HttpServer.bind(
    InternetAddress.anyIPv4,
    4545,
    shared: true,
  );

  // Dapatkan daftar IP Laptop di jaringan lokal / Wi-Fi
  final List<String> wifiIps = [];
  try {
    final List<NetworkInterface> interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    for (final interface in interfaces) {
      for (final addr in interface.addresses) {
        if (!addr.isLoopback) {
          wifiIps.add(addr.address);
        }
      }
    }
  } catch (_) {}

  stdout.writeln('========================================================');
  stdout.writeln('  JEMBATAN SINKRONISASI WI-FI (SMKN 1 BERINGIN - 4545)  ');
  stdout.writeln('========================================================');
  stdout.writeln('Status: ONLINE & MENUNGGU KONEKSI');
  stdout.writeln('Target File Kodingan: ${modelFile.path}');
  stdout.writeln('--------------------------------------------------------');
  if (wifiIps.isNotEmpty) {
    stdout.writeln('Gunakan salah satu alamat IP berikut di menu HP Anda:');
    for (final ip in wifiIps) {
      stdout.writeln('👉 http://$ip:4545');
    }
  } else {
    stdout.writeln('Gunakan: http://<IP_LAPTOP_ANDA>:4545');
  }
  stdout.writeln('--------------------------------------------------------');
  stdout.writeln('Untuk browser Laptop (Chrome):');
  stdout.writeln('👉 http://127.0.0.1:4545');
  stdout.writeln('========================================================\n');

  await for (final HttpRequest request in server) {
    final HttpResponse response = request.response;
    addCors(response, request);

    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.ok;
      await response.close();
      continue;
    }

    final String path = request.uri.path;
    final String clientIp = request.connectionInfo?.remoteAddress.address ?? '-';

    // 1. Endpoint PING / Tes Koneksi
    if (path == '/api/ping' || path == '/ping') {
      stdout.writeln('[PING / TES KONEKSI] dari $clientIp');
      response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'status': 'ok',
          'app': 'Inventaris SMKN 1 Beringin',
          'serverTime': DateTime.now().toIso8601String(),
        }));
      await response.close();
      continue;
    }

    // 2. Endpoint AMBIL DAFTAR AKUN (GET /api/accounts)
    if (path == '/api/accounts' && request.method == 'GET') {
      stdout.writeln('[GET AKUN] Permintaan data dari $clientIp');
      final accounts = loadStoredAccounts(dbFile, modelFile);
      response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(accounts));
      await response.close();
      continue;
    }

    // 3. Endpoint SIMPAN / UPDATE AKUN VIA POST (POST /api/accounts)
    if (path == '/api/accounts' && request.method == 'POST') {
      try {
        final String body = await utf8.decoder.bind(request).join();
        final dynamic decoded = jsonDecode(body);
        final List toSave = decoded is List ? decoded : [decoded];
        saveAccountsToDbAndModel(toSave, dbFile, modelFile);
        stdout.writeln('>>> [SINKRONISASI SUKSES (POST)] Akun tersimpan dari $clientIp');

        final updated = loadStoredAccounts(dbFile, modelFile);
        response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(updated));
      } catch (e) {
        response
          ..statusCode = HttpStatus.badRequest
          ..write('{"error":"$e"}');
      }
      await response.close();
      continue;
    }

    // 4. Endpoint SINKRONISASI VIA GET (GET /api/sync atau GET /sync)
    if (path.contains('sync')) {
      final String? data = request.uri.queryParameters['data'];

      if (data != null && data.trim().isNotEmpty) {
        try {
          String clean = data.trim().replaceAll(' ', '+');
          clean = clean.replaceAll('-', '+').replaceAll('_', '/');
          while (clean.length % 4 != 0) {
            clean += '=';
          }

          final List<int> bytes = base64.decode(clean);
          final String jsonStr = utf8.decode(bytes);
          final dynamic decoded = jsonDecode(jsonStr);

          if (decoded is List) {
            saveAccountsToDbAndModel(decoded, dbFile, modelFile);
            stdout.writeln('========================================================');
            stdout.writeln('>>> [SINKRONISASI SUKSES] Data diterima dari $clientIp:');
            for (final dynamic it in decoded) {
              if (it is Map) {
                final em = (it['email'] ?? '').toString();
                if (em != 'admin1' && em != 'user1') {
                  stdout.writeln('    ✓ $em (${it['role']}) -> Status: ${it['approvalStatus']}');
                }
              }
            }
            stdout.writeln('========================================================');
          }
        } catch (e) {
          stderr.writeln('Error parsing sync data: $e');
        }
      }

      // Jika ada header accept image (dari NetworkImage Flutter lama)
      final String accept = request.headers.value('accept') ?? '';
      if (accept.contains('image/png') || path == '/sync') {
        response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType('image', 'png')
          ..add(_transparentPng);
      } else {
        final updated = loadStoredAccounts(dbFile, modelFile);
        response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(updated));
      }
      await response.close();
      continue;
    }

    // 404 Not Found
    response.statusCode = HttpStatus.notFound;
    response.write('{"error":"not found"}');
    await response.close();
  }
}
