import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/item_model.dart';
import 'add_item_screen.dart';
import 'login_screen.dart';

class AdminDashboard extends StatefulWidget {
  final UserAccount currentUser;

  const AdminDashboard({
    super.key,
    required this.currentUser,
  });

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  List<ItemModel> items = [];
  String searchQuery = '';
  String selectedCategory = 'Semua';
  String selectedStatus = 'Semua';
  bool isLoading = true;
  String? loadError;

  final TextEditingController _searchController = TextEditingController();

  final List<String> categories = const [
    'Semua',
    'Barang',
    'Tugas',
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final List<ItemModel> loadedItems = await loadItems();
      if (!mounted) return;

      setState(() {
        items = loadedItems;
        isLoading = false;
        loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isLoading = false;
        loadError = 'Data tidak dapat dimuat dari penyimpanan perangkat. Coba lagi.';
      });
    }
  }

  List<String> get availableStatuses {
    if (selectedCategory == 'Barang') {
      return const ['Semua', 'Tersedia', 'Dipinjam', 'Rusak', 'Habis'];
    }

    if (selectedCategory == 'Tugas') {
      return const ['Semua', 'Pending', 'Proses', 'Selesai'];
    }

    return const [
      'Semua',
      'Tersedia',
      'Dipinjam',
      'Rusak',
      'Habis',
      'Pending',
      'Proses',
      'Selesai',
    ];
  }

  List<ItemModel> get filteredItems {
    final String query = searchQuery.trim().toLowerCase();

    final List<ItemModel> result = items.where((item) {
      final bool matchesCategory = selectedCategory == 'Semua' ||
          item.kategori == selectedCategory;
      final bool matchesStatus =
          selectedStatus == 'Semua' || item.status == selectedStatus;

      final String searchableText =
          '${item.nama} ${item.kategori} ${item.status} ${item.keterangan} ${item.createdBy}'
              .toLowerCase();

      final bool matchesSearch =
          query.isEmpty || searchableText.contains(query);

      return matchesCategory && matchesStatus && matchesSearch;
    }).toList();

    result.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
    return result;
  }

  int _countCategory(String category) {
    return items.where((item) => item.kategori == category).length;
  }

  // Status proses hanya dihitung dari kategori Tugas; status Barang memiliki
  // arti operasional berbeda (Tersedia, Dipinjam, Rusak, atau Habis).
  int _countTaskStatus(String status) {
    return items
        .where((item) => item.kategori == 'Tugas' && item.status == status)
        .length;
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded,
                  color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: const Color(0xFF1B5E20),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: const Color(0xFFC62828),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _addItem() async {
    final ItemModel? newItem = await Navigator.of(context).push<ItemModel>(
      MaterialPageRoute(
        builder: (_) => AddItemScreen(
          userRole: 'Admin',
          currentUser: widget.currentUser,
        ),
      ),
    );

    if (newItem == null || !mounted) {
      return;
    }

    final List<ItemModel> updated = List<ItemModel>.from(items)..add(newItem);
    final bool saved = await saveItems(updated);

    if (!mounted) {
      return;
    }

    if (!saved) {
      _showErrorSnackBar('Gagal menyimpan data ke penyimpanan lokal.');
      return;
    }

    setState(() {
      items = updated;
    });

    _showSuccessSnackBar('Data "${newItem.nama}" berhasil ditambahkan.');
  }

  Future<void> _editItem(ItemModel item) async {
    final ItemModel? editedItem = await Navigator.of(context).push<ItemModel>(
      MaterialPageRoute(
        builder: (_) => AddItemScreen(
          itemExisting: item,
          userRole: 'Admin',
          currentUser: widget.currentUser,
        ),
      ),
    );

    if (editedItem == null || !mounted) {
      return;
    }

    final int index = items.indexWhere((it) => it.id == editedItem.id);
    if (index == -1) return;

    final List<ItemModel> updated = List<ItemModel>.from(items);
    updated[index] = editedItem;

    final bool saved = await saveItems(updated);

    if (!mounted) {
      return;
    }

    if (!saved) {
      _showErrorSnackBar('Gagal menyimpan perubahan ke penyimpanan lokal.');
      return;
    }

    setState(() {
      items = updated;
    });

    _showSuccessSnackBar('Data "${editedItem.nama}" berhasil diperbarui.');
  }

  Future<void> _changeStatusDialog(ItemModel item) async {
    final List<String> statusChoices = item.kategori == 'Barang'
        ? const ['Tersedia', 'Dipinjam', 'Rusak', 'Habis']
        : const ['Pending', 'Proses', 'Selesai'];

    String selected = item.status;

    final String? newStatus = await showDialog<String>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(
                    item.kategori == 'Barang'
                        ? Icons.inventory_2_outlined
                        : Icons.task_alt_outlined,
                    color: const Color(0xFF1B5E20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Ubah Status Data',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.nama,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kategori: ${item.kategori}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Pilih Status Baru:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: statusChoices.map((st) {
                      final bool active = selected == st;
                      final Color col = _statusColor(st);
                      return ChoiceChip(
                        label: Text(st),
                        selected: active,
                        showCheckmark: false,
                        selectedColor: col.withValues(alpha: 0.15),
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: active ? col : const Color(0xFFE0E6E2),
                        ),
                        labelStyle: TextStyle(
                          color: active ? col : Colors.grey.shade700,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) {
                          setDialogState(() {
                            selected = st;
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('BATAL'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                  ),
                  onPressed: () => Navigator.pop(context, selected),
                  child: const Text('SIMPAN STATUS'),
                ),
              ],
            );
          },
        );
      },
    );

    if (newStatus == null || newStatus == item.status || !mounted) {
      return;
    }

    final int index = items.indexWhere((it) => it.id == item.id);
    if (index == -1) return;

    final ItemModel updatedItem = ItemModel(
      id: item.id,
      nama: item.nama,
      kategori: item.kategori,
      status: newStatus,
      keterangan: item.keterangan,
      jumlah: item.jumlah,
      createdBy: item.createdBy,
    );

    final List<ItemModel> updated = List<ItemModel>.from(items);
    updated[index] = updatedItem;

    final bool saved = await saveItems(updated);

    if (!mounted) {
      return;
    }

    if (!saved) {
      _showErrorSnackBar('Gagal memperbarui status ke penyimpanan.');
      return;
    }

    setState(() {
      items = updated;
    });

    _showSuccessSnackBar(
      'Status "${item.nama}" berhasil diubah menjadi $newStatus.',
    );
  }

  Future<void> _deleteItem(ItemModel item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Hapus Data?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${item.nama}"? Data akan dihapus secara permanen dari penyimpanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('BATAL'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('YA, HAPUS'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final List<ItemModel> updated =
        items.where((it) => it.id != item.id).toList();
    final bool saved = await saveItems(updated);

    if (!mounted) {
      return;
    }

    if (!saved) {
      _showErrorSnackBar('Gagal menghapus data dari penyimpanan.');
      return;
    }

    setState(() {
      items = updated;
    });

    _showSuccessSnackBar('Data "${item.nama}" berhasil dihapus.');
  }

  void _showDetail(ItemModel item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 620),
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.all(Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _buildCategoryIcon(item.kategori, large: true),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.nama,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                _buildSmallPill(
                                  item.kategori,
                                  _categoryColor(item.kategori),
                                ),
                                const SizedBox(width: 7),
                                _buildSmallPill(
                                  item.status,
                                  _statusColor(item.status),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _detailRow(
                    Icons.inventory_2_outlined,
                    'Jumlah',
                    '${item.jumlah} unit',
                  ),
                  _detailRow(
                    Icons.category_outlined,
                    'Kategori',
                    item.kategori,
                  ),
                  _detailRow(
                    Icons.info_outline_rounded,
                    'Status',
                    item.status,
                  ),
                  _detailRow(
                    Icons.notes_outlined,
                    'Keterangan',
                    item.keterangan.trim().isEmpty ? '-' : item.keterangan,
                  ),
                  _detailRow(
                    Icons.person_outline_rounded,
                    'Dibuat Oleh',
                    item.createdBy.trim().isEmpty ? 'Sistem' : item.createdBy,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _changeStatusDialog(item);
                          },
                          icon: const Icon(Icons.published_with_changes_rounded,
                              size: 18),
                          label: const Text('Ubah Status'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            _editItem(item);
                          },
                          icon: const Icon(Icons.edit_rounded, size: 18),
                          label: const Text('Edit Data'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFC62828),
                            side: const BorderSide(color: Color(0xFFEF9A9A)),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            _deleteItem(item);
                          },
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 18),
                          label: const Text('Hapus Data'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Tutup'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(IconData icon, String title, String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAF9),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(0xFF1B5E20),
            size: 19,
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 85,
            child: Text(
              title,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Text(': '),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  int get _pendingRegistrationCount => registeredUsers
      .where((user) =>
          user.isRegistrationRequest &&
          user.approvalStatus == 'Menunggu Konfirmasi')
      .length;

  Future<void> _openRegistrationRequests() async {
    if (!widget.currentUser.isDefaultAdmin) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistrationRequestsScreen(
          currentUser: widget.currentUser,
        ),
      ),
    );

    await loadRegisteredUsers();
    if (mounted) {
      setState(() {});
    }
  }

  Widget _buildRegistrationRequestsBanner() {
    final int pending = _pendingRegistrationCount;
    final bool hasPending = pending > 0;
    final Color accent = hasPending
        ? const Color(0xFF9A6700)
        : const Color(0xFF1B5E20);

    return Container(
      decoration: BoxDecoration(
        color: hasPending ? const Color(0xFFFFFCF3) : const Color(0xFFFAFCFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasPending
              ? const Color(0xFFEAD8A7)
              : const Color(0xFFDDE8DE),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool compact = constraints.maxWidth < 420;
          return Row(
            children: [
              Container(
                width: 4,
                height: 48,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: hasPending
                      ? const Color(0xFFFFF1C9)
                      : const Color(0xFFE8F3EA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.how_to_reg_rounded, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Konfirmasi Pendaftaran',
                      style: TextStyle(
                        color: Color(0xFF1C2B20),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasPending
                          ? 'Ada $pending pendaftar yang perlu ditinjau.'
                          : 'Periksa pendaftaran dan riwayat keputusan.',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasPending && !compact) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0BF),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$pending MENUNGGU',
                    style: const TextStyle(
                      color: Color(0xFF8A5C00),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 5),
              TextButton(
                onPressed: _openRegistrationRequests,
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  backgroundColor: hasPending
                      ? const Color(0xFFFFF0BF)
                      : const Color(0xFFE8F3EA),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 9 : 11,
                    vertical: 9,
                  ),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(compact ? 'BUKA' : 'LIHAT'),
                    const SizedBox(width: 2),
                    const Icon(Icons.chevron_right_rounded, size: 17),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAbout() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF4EB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.asset(
                'assets/logosmk.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.school_rounded),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Tentang Sistem',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          'Task & Inventory SMKN 1 Beringin\n\n'
          'Sistem pencatatan inventaris dan tugas dengan hak akses terpisah.\n'
          'Login sebagai: ${widget.currentUser.email} (${widget.currentUser.role})\n\n'
          'Admin berwenang mengelola data, mengubah status barang/tugas, dan menghapus data.',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('TUTUP'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Keluar dari Sistem?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Kamu akan kembali ke halaman login. Seluruh data tetap tersimpan di penyimpanan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('BATAL'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('YA, KELUAR'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      searchQuery = '';
      selectedCategory = 'Semua';
      selectedStatus = 'Semua';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17351B),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x14000000),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: const Color(0xFFE2E8F0),
          ),
        ),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5EC),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: const Color(0xFFC8E6C9)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1B5E20).withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Image.asset(
                'assets/logosmk.png',
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.school_rounded,
                  color: Color(0xFF1B5E20),
                  size: 24,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Flexible(
                        child: Text(
                          'SMKN 1 BERINGIN',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                            color: Color(0xFF13381B),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFA5D6A7)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 6,
                              color: Color(0xFF2E7D32),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'ADMIN',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF1B5E20),
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.currentUser.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tentang Sistem',
            color: const Color(0xFF2E3D31),
            onPressed: _showAbout,
            icon: const Icon(Icons.info_outline_rounded, size: 21),
          ),
          IconButton(
            tooltip: 'Keluar Akun',
            color: const Color(0xFFC62828),
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded, size: 21),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.storage_rounded,
                          size: 42,
                          color: Color(0xFF9A6700),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          loadError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.4),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _loadData,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
              color: const Color(0xFF1B5E20),
              onRefresh: _loadData,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                children: [
                  _buildWelcomeCard(),
                  const SizedBox(height: 14),
                  if (widget.currentUser.isDefaultAdmin) ...[
                    _buildRegistrationRequestsBanner(),
                    const SizedBox(height: 18),
                  ],
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return _buildStats(constraints.maxWidth);
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildCategoryDistributionChart(),
                  const SizedBox(height: 22),
                  _buildSectionHeader(),
                  const SizedBox(height: 12),
                  _buildFilters(),
                  const SizedBox(height: 18),
                  if (filteredItems.isEmpty)
                    _buildEmptyState()
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final bool isDesktop = constraints.maxWidth >= 780;
                        if (isDesktop) {
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: filteredItems.length,
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              mainAxisExtent: 160,
                            ),
                            itemBuilder: (context, index) {
                              return _buildItemCard(filteredItems[index]);
                            },
                          );
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          itemCount: filteredItems.length,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _buildItemCard(filteredItems[index]),
                            );
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: loadError == null ? _addItem : null,
        backgroundColor: const Color(0xFFFFC107),
        foregroundColor: const Color(0xFF17351B),
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'TAMBAH DATA',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildWelcomeCard() {
    final int currentHour = DateTime.now().hour;
    final String greetingTime = currentHour < 11
        ? 'Selamat Pagi'
        : (currentHour < 15
            ? 'Selamat Siang'
            : (currentHour < 18 ? 'Selamat Sore' : 'Selamat Malam'));

    final Widget leftSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.dashboard_customize_rounded,
                  size: 14, color: Color(0xFFFFD54F)),
              SizedBox(width: 6),
              Text(
                'INVENTARIS & TUGAS SEKOLAH',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.55,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 13),
        Text(
          '$greetingTime, Administrator! 👋',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.45,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(
            'Kelola data inventaris dan pantau tugas sekolah dengan lebih mudah dalam satu tempat.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.84),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 17),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _addItem,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFC107),
                foregroundColor: const Color(0xFF16321A),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text(
                'Tambah Data',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );

    final Widget illustration = SizedBox(
      width: 174,
      height: 158,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 148,
            height: 148,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.055),
            ),
          ),
          Container(
            width: 108,
            height: 116,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_rounded,
                    size: 43, color: Color(0xFFFFD54F)),
                SizedBox(height: 8),
                Text(
                  'INVENTARIS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.65,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 10,
            right: 4,
            child: Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F6E9),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.task_alt_rounded,
                  color: Color(0xFF1B5E20), size: 23),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 1,
            child: Container(
              width: 37,
              height: 37,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1C6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.checklist_rounded,
                  color: Color(0xFF7A5700), size: 22),
            ),
          ),
        ],
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF103F19), Color(0xFF176326), Color(0xFF237D36)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B5E20).withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -45,
            top: -65,
            child: Container(
              width: 205,
              height: 205,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.045),
              ),
            ),
          ),
          Positioned(
            right: 110,
            bottom: -90,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFC107).withValues(alpha: 0.055),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 23),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 700) return leftSection;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: leftSection),
                    const SizedBox(width: 12),
                    illustration,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDistributionChart() {
    final int barang = _countCategory('Barang');
    final int tugas = _countCategory('Tugas');
    final int total = barang + tugas;
    const Color barangColor = Color(0xFFD97706);
    const Color tugasColor = Color(0xFF0284C7);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAE7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Analisis Distribusi Data Sistem',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF18231B),
                  ),
                ),
              ),
              Icon(Icons.pie_chart_outline_rounded, color: const Color(0xFFC2410C)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Proporsi kategori inventaris dan tugas operasional',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 12,
              color: const Color(0xFFE8ECE9),
              child: total == 0
                  ? null
                  : Row(
                      children: [
                        if (barang > 0)
                          Expanded(
                            flex: barang,
                            child: Container(color: barangColor),
                          ),
                        if (tugas > 0)
                          Expanded(
                            flex: tugas,
                            child: Container(color: tugasColor),
                          ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _buildCategoryLegend('Inventaris Barang', barang, barangColor),
              _buildCategoryLegend('Task', tugas, tugasColor),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryLegend(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label ($count)',
          style: const TextStyle(
            fontSize: 11.5,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildStats(double width) {
    final int columns = width >= 860 ? 4 : (width >= 480 ? 2 : 1);

    final List<Map<String, dynamic>> stats = [
      {
        'label': 'Need Action (Tugas)',
        'value': _countTaskStatus('Pending'),
        'tag': 'Menunggu penanganan',
        'icon': Icons.pending_actions_rounded,
        'color': const Color(0xFFDC2626),
        'bgTint': const Color(0xFFFEE2E2),
      },
      {
        'label': 'In Progress (Tugas)',
        'value': _countTaskStatus('Proses'),
        'tag': 'Sedang diproses',
        'icon': Icons.sync_rounded,
        'color': const Color(0xFFF59E0B),
        'bgTint': const Color(0xFFFEF3C7),
      },
      {
        'label': 'Completed (Tugas)',
        'value': _countTaskStatus('Selesai'),
        'tag': 'Tugas selesai',
        'icon': Icons.verified_rounded,
        'color': const Color(0xFF10B981),
        'bgTint': const Color(0xFFD1FAE5),
      },
      {
        'label': 'Total System Data',
        'value': items.length,
        'tag': 'Semua kategori',
        'icon': Icons.storage_rounded,
        'color': const Color(0xFF0284C7),
        'bgTint': const Color(0xFFE0F2FE),
      },
    ];

    return GridView.builder(
      itemCount: stats.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: columns == 4 ? 2.1 : (columns == 2 ? 2.2 : 3.0),
      ),
      itemBuilder: (context, index) {
        final Map<String, dynamic> stat = stats[index];
        return _buildStatCard(
          label: stat['label'] as String,
          value: stat['value'] as int,
          tag: stat['tag'] as String,
          icon: stat['icon'] as IconData,
          color: stat['color'] as Color,
          bgTint: stat['bgTint'] as Color,
        );
      },
    );
  }

  Widget _buildStatCard({
    required String label,
    required int value,
    required String tag,
    required IconData icon,
    required Color color,
    required Color bgTint,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5EAE7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bgTint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$value',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF142416),
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(
            Icons.dns_rounded,
            color: Color(0xFF1B5E20),
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Data Terkelola (Admin)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF142416),
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                'Inventaris barang dan tugas operasional sekolah',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE0E6E2)),
          ),
          child: Text(
            '${filteredItems.length} dari ${items.length} Data',
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF1B5E20),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilters() {
    final bool hasActiveFilter = searchQuery.trim().isNotEmpty ||
        selectedCategory != 'Semua' ||
        selectedStatus != 'Semua';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE5EAE7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                searchQuery = value;
              });
            },
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF18231B),
            ),
            decoration: InputDecoration(
              hintText: 'Cari nama, kategori, status, keterangan, atau pembuat...',
              hintStyle: TextStyle(
                fontSize: 12.5,
                color: Colors.grey.shade400,
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: Color(0xFF1B5E20),
                size: 20,
              ),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          searchQuery = '';
                        });
                      },
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
              filled: true,
              fillColor: const Color(0xFFF7FAF8),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(color: Color(0xFFE2EBE5)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(11),
                borderSide: const BorderSide(
                  color: Color(0xFF1B5E20),
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 660;

              final Widget categoryTabs = _buildCategorySegmentedControl();
              final Widget statusDropdown = _buildStatusDropdown();
              final Widget? resetButton =
                  hasActiveFilter ? _buildResetFilterButton() : null;

              if (isWide) {
                return Row(
                  children: [
                    categoryTabs,
                    const Spacer(),
                    statusDropdown,
                    if (resetButton != null) ...[
                      const SizedBox(width: 8),
                      resetButton,
                    ],
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: categoryTabs,
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: statusDropdown),
                      if (resetButton != null) ...[
                        const SizedBox(width: 8),
                        resetButton,
                      ],
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCategorySegmentedControl() {
    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF3F0),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: categories.map((cat) {
          final bool active = selectedCategory == cat;
          final int count = cat == 'Semua' ? items.length : _countCategory(cat);

          final IconData icon = cat == 'Barang'
              ? Icons.inventory_2_outlined
              : (cat == 'Tugas'
                  ? Icons.task_alt_outlined
                  : Icons.grid_view_rounded);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                setState(() {
                  selectedCategory = cat;
                  if (!availableStatuses.contains(selectedStatus)) {
                    selectedStatus = 'Semua';
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
                decoration: BoxDecoration(
                  color: active ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 1.5),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14.5,
                      color: active
                          ? const Color(0xFF1B5E20)
                          : Colors.grey.shade600,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active
                            ? const Color(0xFF1B5E20)
                            : Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF1B5E20).withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: active
                              ? const Color(0xFF1B5E20)
                              : Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStatusDropdown() {
    final bool isFiltered = selectedStatus != 'Semua';
    final Color activeColor =
        isFiltered ? _statusColor(selectedStatus) : const Color(0xFF18231B);

    return PopupMenuButton<String>(
      tooltip: 'Pilih status',
      onSelected: (String value) {
        setState(() {
          selectedStatus = value;
        });
      },
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.15),
      surfaceTintColor: Colors.transparent,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xFFE5EAE7)),
      ),
      position: PopupMenuPosition.under,
      itemBuilder: (BuildContext context) {
        return availableStatuses.map((String st) {
          final bool isCurrent = st == selectedStatus;
          final Color dotColor =
              st == 'Semua' ? const Color(0xFF1B5E20) : _statusColor(st);

          return PopupMenuItem<String>(
            value: st,
            height: 38,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    st,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: isCurrent ? dotColor : const Color(0xFF2C3E30),
                    ),
                  ),
                ),
                if (isCurrent)
                  Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: dotColor,
                  ),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: isFiltered
              ? activeColor.withValues(alpha: 0.08)
              : const Color(0xFFF7FAF8),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isFiltered
                ? activeColor.withValues(alpha: 0.35)
                : const Color(0xFFE2EBE5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isFiltered) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: activeColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ] else ...[
              Icon(
                Icons.tune_rounded,
                size: 14.5,
                color: Colors.grey.shade700,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              isFiltered ? 'Status: $selectedStatus' : 'Status: Semua',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isFiltered ? FontWeight.w800 : FontWeight.w600,
                color: isFiltered ? activeColor : const Color(0xFF2C3E30),
              ),
            ),
            const SizedBox(width: 5),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: isFiltered ? activeColor : Colors.grey.shade600,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResetFilterButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        _resetFilters();
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFDE8E8),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFFF87171).withValues(alpha: 0.35),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_alt_off_rounded,
              size: 13.5,
              color: Color(0xFFC62828),
            ),
            SizedBox(width: 4),
            Text(
              'Reset',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFFC62828),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final bool filtering =
        searchQuery.isNotEmpty ||
        selectedCategory != 'Semua' ||
        selectedStatus != 'Semua';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5EAE7)),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFFF0F4F1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              filtering
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 34,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            filtering ? 'Data tidak ditemukan' : 'Belum ada data',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            filtering
                ? 'Coba ganti kata kunci atau ubah filter yang dipilih.'
                : 'Belum ada inventaris atau tugas yang tersimpan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 17),
          if (filtering)
            OutlinedButton.icon(
              onPressed: _resetFilters,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reset Filter'),
            )
          else
            Text(
              'Gunakan tombol tambah untuk memasukkan data baru.',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItemCard(ItemModel item) {
    final Color statusColor = _statusColor(item.status);
    final Color catColor = _categoryColor(item.kategori);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5EAE7),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: null,
          borderRadius: BorderRadius.circular(18),
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCategoryIcon(item.kategori),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF142416),
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Oleh: ${item.createdBy.isNotEmpty ? item.createdBy : "Admin"}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Opsi aksi',
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F7F5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.more_vert_rounded,
                          size: 17,
                          color: Color(0xFF374151),
                        ),
                      ),
                      onSelected: (action) {
                        switch (action) {
                          case 'detail':
                            _showDetail(item);
                            break;
                          case 'status':
                            _changeStatusDialog(item);
                            break;
                          case 'edit':
                            _editItem(item);
                            break;
                          case 'delete':
                            _deleteItem(item);
                            break;
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'detail',
                          child: Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('Lihat Detail'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'status',
                          child: Row(
                            children: [
                              Icon(
                                Icons.published_with_changes_rounded,
                                size: 18,
                              ),
                              SizedBox(width: 10),
                              Text('Ubah Status'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('Edit Data'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Color(0xFFC62828),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Hapus Data',
                                style: TextStyle(color: Color(0xFFC62828)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _buildSmallPill(
                      item.kategori,
                      catColor,
                      icon: item.kategori == 'Barang'
                          ? Icons.inventory_2_outlined
                          : Icons.task_alt_outlined,
                    ),
                    _buildSmallPill(
                      item.status,
                      statusColor,
                      isStatus: true,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F3),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xFFE2EBE5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.format_list_numbered_rounded,
                            size: 11,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${item.jumlah} unit',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.keterangan.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9FBFA),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: const Color(0xFFE8ECE9)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notes_rounded,
                          size: 12,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            item.keterangan,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryIcon(String category, {bool large = false}) {
    final Color color = _categoryColor(category);

    return Container(
      width: large ? 52 : 44,
      height: large ? 52 : 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(large ? 15 : 13),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Icon(
        category == 'Barang'
            ? Icons.inventory_2_outlined
            : Icons.task_alt_outlined,
        color: color,
        size: large ? 26 : 22,
      ),
    );
  }

  Widget _buildSmallPill(
    String text,
    Color color, {
    IconData? icon,
    bool isStatus = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: color.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isStatus) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Color _categoryColor(String category) {
    return category == 'Tugas'
        ? const Color(0xFF1976D2)
        : const Color(0xFFC47A00);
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
}

// Fitur tambahan proyek: konfirmasi dan riwayat pendaftaran akun.
class RegistrationRequestsScreen extends StatefulWidget {
  final UserAccount currentUser;

  const RegistrationRequestsScreen({
    super.key,
    required this.currentUser,
  });

  @override
  State<RegistrationRequestsScreen> createState() =>
      _RegistrationRequestsScreenState();
}

class _RegistrationRequestsScreenState extends State<RegistrationRequestsScreen> {
  bool _isLoading = true;
  bool _showHistory = false;
  final Set<String> _processingEmails = <String>{};

  static const Color _green = Color(0xFF1B5E20);
  static const Color _darkGreen = Color(0xFF123A19);
  static const Color _page = Color(0xFFF5F7FA);
  static const Color _border = Color(0xFFE1E8E3);

  bool get _canManageRegistrations => widget.currentUser.isDefaultAdmin;

  int get _pendingCount => registeredUsers
      .where((user) =>
          user.isRegistrationRequest &&
          user.approvalStatus == 'Menunggu Konfirmasi')
      .length;

  int get _historyCount => registeredUsers
      .where((user) =>
          user.isRegistrationRequest &&
          user.approvalStatus != 'Menunggu Konfirmasi')
      .length;

  List<UserAccount> get _visibleAccounts {
    final List<UserAccount> accounts = registeredUsers.where((user) {
      if (!user.isRegistrationRequest) return false;
      if (_showHistory) return user.approvalStatus != 'Menunggu Konfirmasi';
      return user.approvalStatus == 'Menunggu Konfirmasi';
    }).toList();

    accounts.sort((a, b) => a.email.compareTo(b.email));
    return accounts;
  }

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    if (!_canManageRegistrations) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    await loadRegisteredUsers();
    await fetchAccountsFromServer();
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Future<void> _decideAccount(UserAccount account, {required bool accept}) async {
    if (!_canManageRegistrations) return;
    final String nextStatus = accept ? 'Diterima' : 'Ditolak';
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          accept ? Icons.person_add_alt_1_rounded : Icons.person_off_rounded,
          color: accept ? _green : const Color(0xFFC62828),
          size: 32,
        ),
        title: Text(
          accept ? 'Terima Pendaftaran?' : 'Tolak Pendaftaran?',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          accept
              ? 'Akun ${account.email} akan diaktifkan dan dapat digunakan untuk login.'
              : 'Akun ${account.email} tidak akan dapat digunakan untuk login. Pengguna masih bisa mengajukan ulang.',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('BATAL'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor:
                  accept ? _green : const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(accept ? 'YA, TERIMA' : 'YA, TOLAK'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final int index = registeredUsers.indexWhere(
      (user) => user.email.toLowerCase() == account.email.toLowerCase(),
    );
    if (index < 0) return;

    setState(() => _processingEmails.add(account.email));
    final UserAccount previousAccount = registeredUsers[index];
    registeredUsers[index] = previousAccount.copyWithApprovalStatus(nextStatus);
    final bool saved = await saveRegisteredUsers();

    if (!mounted) return;

    if (!saved) {
      registeredUsers[index] = previousAccount;
      setState(() => _processingEmails.remove(account.email));
      _showMessage(
        'Perubahan gagal disimpan. Silakan coba kembali.',
        isError: true,
      );
      return;
    }

    setState(() => _processingEmails.remove(account.email));
    _showMessage(
      accept
          ? 'Pendaftaran ${account.email} berhasil diterima.'
          : 'Pendaftaran ${account.email} ditolak.',
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor:
              isError ? const Color(0xFFC62828) : _green,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!_canManageRegistrations) {
      return Scaffold(
        backgroundColor: _page,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _darkGreen,
          title: const Text('Akses Dibatasi'),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Konfirmasi pendaftaran hanya tersedia untuk akun Admin bawaan.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final List<UserAccount> accounts = _visibleAccounts;

    final String bannerTitle = _showHistory
        ? 'Riwayat Keputusan'
        : 'Pendaftaran Pengguna';

    final String bannerSubtitle = _showHistory
        ? (_historyCount == 0
            ? 'Belum ada keputusan pendaftaran yang dicatat.'
            : '$_historyCount akun pendaftaran tercatat dalam riwayat.')
        : (_pendingCount == 0
            ? 'Semua pendaftaran sudah ditinjau.'
            : '$_pendingCount pendaftaran menunggu keputusan Admin.');

    final int bannerCount = _showHistory ? _historyCount : _pendingCount;

    final String emptyTitle = _showHistory
        ? 'Belum ada riwayat keputusan'
        : 'Belum ada pendaftar baru';

    final String emptySubtitle = _showHistory
        ? 'Pendaftaran yang diterima atau ditolak akan muncul di sini.'
        : 'Pendaftar baru akan muncul di halaman ini setelah mengirim formulir registrasi.';

    final IconData emptyIcon = _showHistory
        ? Icons.history_rounded
        : Icons.mark_email_read_outlined;

    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Konfirmasi Pendaftaran',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _border),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF103D18), Color(0xFF237632)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          _showHistory
                              ? Icons.history_rounded
                              : Icons.how_to_reg_rounded,
                          color: Colors.white,
                          size: 27,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bannerTitle,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bannerSubtitle,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.84),
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFD54F),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$bannerCount',
                          style: const TextStyle(
                            color: _darkGreen,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 9,
                  runSpacing: 8,
                  children: [
                    _filterChip(
                      label: 'Menunggu',
                      selected: !_showHistory,
                      count: _pendingCount,
                      onTap: () => setState(() => _showHistory = false),
                    ),
                    _filterChip(
                      label: 'Riwayat Keputusan',
                      selected: _showHistory,
                      count: _historyCount,
                      onTap: () => setState(() => _showHistory = true),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: _green),
                  )
                : RefreshIndicator(
                    color: _green,
                    onRefresh: _loadRequests,
                    child: accounts.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
                            children: [
                              const SizedBox(height: 24),
                              Icon(
                                emptyIcon,
                                size: 62,
                                color: const Color(0xFF9AA99D),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                emptyTitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF243629),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                emptySubtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF718075),
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            itemCount: accounts.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 11),
                            itemBuilder: (context, index) =>
                                _buildAccountCard(accounts[index]),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required int count,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      backgroundColor: Colors.white,
      selectedColor: const Color(0xFFE4F2E6),
      side: BorderSide(color: selected ? const Color(0xFF9AC9A1) : _border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: selected ? _green : const Color(0xFFF0F3F1),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF536158),
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      labelStyle: TextStyle(
        color: selected ? _green : const Color(0xFF4F5D53),
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _buildAccountCard(UserAccount account) {
    final bool pending = account.approvalStatus == 'Menunggu Konfirmasi';
    final bool accepted = account.approvalStatus == 'Diterima';
    final bool processing = _processingEmails.contains(account.email);

    final Color statusColor = pending
        ? const Color(0xFF9A6700)
        : accepted
            ? _green
            : const Color(0xFFC62828);
    final Color statusBackground = pending
        ? const Color(0xFFFFF5D6)
        : accepted
            ? const Color(0xFFE8F5E9)
            : const Color(0xFFFFEBEE);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x070D2712),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF4EC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: _green,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.email,
                      style: const TextStyle(
                        color: Color(0xFF1C2B20),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                      softWrap: true,
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 7,
                      runSpacing: 6,
                      children: [
                        _detailPill(
                          icon: Icons.badge_outlined,
                          label: 'Role: ${account.role}',
                        ),
                        _detailPill(
                          icon: Icons.verified_user_outlined,
                          label: account.approvalStatus,
                          color: statusColor,
                          background: statusBackground,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (pending) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: processing
                        ? null
                        : () => _decideAccount(account, accept: false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Tolak'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFC62828),
                      side: const BorderSide(color: Color(0xFFE7B5B8)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: processing
                        ? null
                        : () => _decideAccount(account, accept: true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Terima'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailPill({
    required IconData icon,
    required String label,
    Color color = const Color(0xFF536158),
    Color background = const Color(0xFFF0F4F1),
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
