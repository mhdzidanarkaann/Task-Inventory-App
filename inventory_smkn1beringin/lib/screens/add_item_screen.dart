import 'package:flutter/material.dart';

import '../models/item_model.dart';

class AddItemScreen extends StatefulWidget {
  final ItemModel? itemExisting;
  final String userRole; // 'Admin' atau 'User'
  final UserAccount? currentUser;

  const AddItemScreen({
    super.key,
    this.itemExisting,
    this.userRole = 'Admin',
    this.currentUser,
  });

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _namaController;
  late final TextEditingController _keteranganController;
  late final TextEditingController _jumlahController;

  late String _kategoriPilihan;
  late String _statusPilihan;

  bool get _isAdmin => widget.userRole.trim().toLowerCase() == 'admin';
  bool get _isEdit => widget.itemExisting != null;

  List<String> get _statusOptions {
    if (_kategoriPilihan == 'Tugas') {
      return const ['Pending', 'Proses', 'Selesai'];
    }
    return const ['Tersedia', 'Dipinjam', 'Rusak', 'Habis', 'Pending'];
  }

  @override
  void initState() {
    super.initState();

    final ItemModel? item = widget.itemExisting;

    if (_isAdmin) {
      _kategoriPilihan = item?.kategori ?? 'Barang';
      final List<String> available = _kategoriPilihan == 'Tugas'
          ? const ['Pending', 'Proses', 'Selesai']
          : const ['Tersedia', 'Dipinjam', 'Rusak', 'Habis', 'Pending'];
      _statusPilihan = item != null && available.contains(item.status)
          ? item.status
          : (_kategoriPilihan == 'Tugas' ? 'Pending' : 'Tersedia');
    } else {
      // Saat menambah, kategori awal Tugas. Saat mengedit, pertahankan kategori.
      // Semua input/edit dari User tetap berstatus Pending untuk ditinjau Admin.
      _kategoriPilihan = item?.kategori ?? 'Tugas';
      _statusPilihan = 'Pending';
    }

    _namaController = TextEditingController(text: item?.nama ?? '');
    _keteranganController =
        TextEditingController(text: item?.keterangan ?? '');
    _jumlahController = TextEditingController(
      text: item?.jumlah.toString() ?? (_kategoriPilihan == 'Barang' ? '1' : '1'),
    );
  }

  @override
  void dispose() {
    _namaController.dispose();
    _keteranganController.dispose();
    _jumlahController.dispose();
    super.dispose();
  }

  void _ubahKategori(String value) {
    setState(() {
      _kategoriPilihan = value;

      if (_isAdmin) {
        if (!_statusOptions.contains(_statusPilihan)) {
          _statusPilihan = _statusOptions.first;
        }
      } else {
        // User tidak bisa memilih status; semua pengajuan mulai Pending.
        _statusPilihan = 'Pending';
      }
    });
  }

  void _simpanData() {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final int jumlah = int.parse(_jumlahController.text.trim());

    final String finalId =
        _isEdit ? widget.itemExisting!.id : ItemModel.generateId();

    final String finalCreatedBy = _isEdit
        ? widget.itemExisting!.createdBy
        : (widget.currentUser?.username.trim().isNotEmpty == true
            ? widget.currentUser!.username.trim()
            : (_isAdmin ? 'Admin' : 'User'));

    final String finalStatus = _isAdmin ? _statusPilihan : 'Pending';

    final ItemModel result = ItemModel(
      id: finalId,
      nama: _namaController.text.trim(),
      kategori: _kategoriPilihan,
      status: finalStatus,
      keterangan: _keteranganController.text.trim(),
      jumlah: jumlah,
      createdBy: finalCreatedBy,
    );

    Navigator.of(context).pop(result);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Tersedia':
        return const Color(0xFF2E7D32);
      case 'Dipinjam':
        return const Color(0xFFEF8C00);
      case 'Rusak':
        return const Color(0xFFC62828);
      case 'Habis':
        return const Color(0xFF616161);
      case 'Pending':
        return const Color(0xFFEF6C00);
      case 'Proses':
        return const Color(0xFF1565C0);
      case 'Selesai':
        return const Color(0xFF00897B);
      default:
        return const Color(0xFF1B5E20);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        title: Text(
          _isEdit ? 'Edit Data' : 'Tambah Data',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF4EB),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                _isEdit
                                    ? Icons.edit_note_rounded
                                    : Icons.add_box_rounded,
                                color: const Color(0xFF1B5E20),
                                size: 29,
                              ),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isEdit
                                        ? 'Perbarui data'
                                        : 'Input data baru',
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF18231B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _isAdmin
                                        ? 'Lengkapi data inventaris atau tugas dengan status awal yang sesuai.'
                                        : 'Ajukan Barang atau Tugas. Status otomatis Pending sampai ditinjau oleh Admin.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey.shade600,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _namaController,
                          textInputAction: TextInputAction.next,
                          maxLength: 70,
                          decoration: InputDecoration(
                            labelText: 'Nama Barang / Tugas',
                            hintText: _kategoriPilihan == 'Barang'
                                ? 'Contoh: Laptop Lab Komputer'
                                : 'Contoh: Pengecekan Kabel Jaringan Lab',
                            prefixIcon: const Icon(Icons.title_rounded),
                            counterText: '',
                          ),
                          validator: (value) {
                            final String nama = value?.trim() ?? '';
                            if (nama.isEmpty) {
                              return 'Nama wajib diisi.';
                            }
                            if (nama.length < 2) {
                              return 'Nama minimal 2 karakter.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kategori',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                RadioGroup<String>(
                                  groupValue: _kategoriPilihan,
                                  onChanged: (String? value) {
                                    if (value != null) _ubahKategori(value);
                                  },
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: const ['Barang', 'Tugas'].map(
                                      (value) {
                                        final bool active =
                                            _kategoriPilihan == value;
                                        final Color color = value == 'Barang'
                                            ? const Color(0xFFC47A00)
                                            : const Color(0xFF1976D2);
                                        return SizedBox(
                                          width: constraints.maxWidth < 300
                                              ? (constraints.maxWidth - 8) / 2
                                              : 132,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: active
                                                  ? color.withValues(alpha: 0.08)
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: active
                                                    ? color.withValues(alpha: 0.42)
                                                    : const Color(0xFFE0E6E2),
                                              ),
                                            ),
                                            child: RadioListTile<String>(
                                              value: value,
                                              dense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                              ),
                                              visualDensity:
                                                  const VisualDensity(
                                                horizontal: -4,
                                                vertical: -3,
                                              ),
                                              activeColor: color,
                                              selected: active,
                                              title: Text(
                                                value,
                                                style: TextStyle(
                                                  color: active
                                                      ? color
                                                      : Colors.grey.shade700,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ).toList(),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Status',
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: (_isAdmin
                                          ? _statusOptions
                                          : <String>[
                                              'Pending',
                                            ])
                                      .map((status) {
                                    final bool active =
                                        _statusPilihan == status;
                                    final Color color = _statusColor(status);
                                    return ChoiceChip(
                                      label: Text(_isAdmin
                                          ? status
                                          : '$status (Otomatis)'),
                                      selected: active,
                                      showCheckmark: false,
                                      selectedColor: color.withValues(alpha: 0.12),
                                      backgroundColor: Colors.white,
                                      side: BorderSide(
                                        color: active
                                            ? color.withValues(alpha: 0.42)
                                            : const Color(0xFFE0E6E2),
                                      ),
                                      labelStyle: TextStyle(
                                        color: active
                                            ? color
                                            : Colors.grey.shade700,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      onSelected: _isAdmin
                                          ? (_) {
                                              setState(() {
                                                _statusPilihan = status;
                                              });
                                            }
                                          : null,
                                    );
                                  }).toList(),
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _jumlahController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          maxLength: 5,
                          decoration: const InputDecoration(
                            labelText: 'Jumlah',
                            hintText: 'Masukkan angka',
                            prefixIcon: Icon(Icons.numbers_rounded),
                            suffixText: 'unit',
                            counterText: '',
                          ),
                          validator: (value) {
                            final String raw = (value ?? '').trim();
                            if (raw.isEmpty) {
                              return 'Jumlah wajib diisi.';
                            }
                            final int? jumlah = int.tryParse(raw);

                            if (jumlah == null) {
                              return 'Jumlah harus berupa angka.';
                            }
                            if (jumlah < 0) {
                              return 'Jumlah tidak boleh negatif.';
                            }
                            if (_kategoriPilihan == 'Barang' && jumlah == 0) {
                              return 'Jumlah Barang harus lebih dari 0.';
                            }
                            if (jumlah > 99999) {
                              return 'Jumlah terlalu besar.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _keteranganController,
                          maxLines: 4,
                          maxLength: 250,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            labelText: 'Keterangan',
                            hintText:
                                'Tambahkan kondisi, tujuan, lokasi, atau catatan lainnya (opsional).',
                            prefixIcon: Icon(Icons.notes_rounded),
                            alignLabelWithHint: true,
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAF9),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: const Color(0xFFE1E7E3),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.lightbulb_outline_rounded,
                                color: Colors.amber.shade800,
                                size: 19,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  !_isAdmin
                                      ? 'Semua pengajuan Barang maupun Tugas dimulai dengan status Pending. Admin akan meninjau dan mengubah statusnya.'
                                      : (_kategoriPilihan == 'Barang'
                                          ? 'Status barang ditentukan Admin setelah pengajuan Pending.'
                                          : 'Status tugas: Pending → Proses → Selesai.'),
                                  style: TextStyle(
                                    color: Colors.grey.shade700,
                                    fontSize: 11.5,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 54,
                          child: ElevatedButton.icon(
                            onPressed: _simpanData,
                            icon: Icon(
                              _isEdit
                                  ? Icons.save_rounded
                                  : Icons.check_rounded,
                            ),
                            label: Text(
                              _isEdit ? 'SIMPAN PERUBAHAN' : 'SIMPAN DATA',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
