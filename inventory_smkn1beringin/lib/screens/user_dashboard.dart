import 'package:flutter/material.dart';

import '../models/item_model.dart';
import 'add_item_screen.dart';
import 'login_screen.dart';

class UserDashboardScreen extends StatefulWidget {
  final UserAccount currentUser;

  const UserDashboardScreen({
    super.key,
    required this.currentUser,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  List<ItemModel> items = [];
  String searchQuery = '';
  String selectedCategory = 'Semua';
  String selectedStatus = 'Semua';
  bool _showMyTasksOnly = false;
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
      return const ['Semua', 'Pending', 'Tersedia', 'Dipinjam', 'Rusak', 'Habis'];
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
      final bool matchesOwner = !_showMyTasksOnly ||
          (item.kategori == 'Tugas' &&
              item.createdBy.trim().toLowerCase() ==
                  widget.currentUser.username.trim().toLowerCase());

      return matchesCategory && matchesStatus && matchesSearch && matchesOwner;
    }).toList();

    result.sort((a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));
    return result;
  }

  int _countCategory(String category) {
    return items.where((item) => item.kategori == category).length;
  }

  // LKPU: ringkasan dan grafik penyelesaian difokuskan pada status tugas.
  int _countTaskStatus(String status) {
    return items
        .where((item) => item.kategori == 'Tugas' && item.status == status)
        .length;
  }

  int get _myTaskCount => items
      .where((item) =>
          item.kategori == 'Tugas' &&
          item.createdBy.trim().toLowerCase() ==
              widget.currentUser.username.trim().toLowerCase())
      .length;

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
          userRole: 'User',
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

    _showSuccessSnackBar(
      '${newItem.kategori} "${newItem.nama}" berhasil diajukan dengan status Pending.',
    );
  }

  bool _canDeleteItem(ItemModel item) {
    final String creator = item.createdBy.trim().toLowerCase();
    final String currentUsername =
        widget.currentUser.username.trim().toLowerCase();

    return creator.isNotEmpty && creator == currentUsername;
  }

  Future<void> _deleteItem(ItemModel item) async {
    if (!_canDeleteItem(item)) {
      _showErrorSnackBar('Kamu hanya bisa menghapus data yang kamu buat sendiri.');
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(
          'Hapus Data?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Yakin ingin menghapus "${item.nama}"? Data yang dihapus tidak dapat dipulihkan.',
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

    if (confirmed != true || !mounted) return;

    final List<ItemModel> updated =
        items.where((existing) => existing.id != item.id).toList();
    final bool saved = await saveItems(updated);

    if (!mounted) return;

    if (!saved) {
      _showErrorSnackBar('Gagal menghapus data dari penyimpanan lokal.');
      return;
    }

    setState(() => items = updated);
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
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Tutup'),
                    ),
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
          'Sistem pencatatan inventaris dan tugas sekolah.\n'
          'Login sebagai: ${widget.currentUser.username} (${widget.currentUser.role})\n\n'
          'Sebagai User, Anda dapat memantau data, melakukan pencarian/filter, melihat detail, '
          'dan mengajukan Barang atau Tugas. Semua pengajuan berstatus Pending sampai ditinjau Admin. Data pengajuan hanya sementara selama aplikasi terbuka.',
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
          'Kamu akan kembali ke halaman login. Data Barang dan Tugas tetap ada selama aplikasi terbuka, tetapi akan hilang saat aplikasi ditutup.',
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
      _showMyTasksOnly = false;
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
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBAE6FD)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 6,
                              color: Color(0xFF0284C7),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'USER',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0369A1),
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
                    widget.currentUser.username,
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
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return _buildStats(constraints.maxWidth);
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildTaskProgressChart(),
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
    final String username = widget.currentUser.username;
    final String displayName = username.isNotEmpty
        ? username[0].toUpperCase() + username.substring(1)
        : 'Pengguna';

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
          '$greetingTime, $displayName! 👋',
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
            'Pantau inventaris sekolah dan ajukan Barang atau Tugas operasional dengan cepat dan transparan.',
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
                'Tambah Barang / Tugas',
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

  Widget _buildTaskProgressChart() {
    final int pending = _countTaskStatus('Pending');
    final int inProgress = _countTaskStatus('Proses');
    final int completed = _countTaskStatus('Selesai');
    final int total = pending + inProgress + completed;

    const Color pendingColor = Color(0xFFDC2626);
    const Color progressColor = Color(0xFFF59E0B);
    const Color completedColor = Color(0xFF10B981);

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
                  'Penyelesaian Status Tugas',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF18231B),
                  ),
                ),
              ),
              Icon(Icons.bar_chart_rounded, color: const Color(0xFF1B5E20)),
            ],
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
                        if (pending > 0)
                          Expanded(
                            flex: pending,
                            child: Container(color: pendingColor),
                          ),
                        if (inProgress > 0)
                          Expanded(
                            flex: inProgress,
                            child: Container(color: progressColor),
                          ),
                        if (completed > 0)
                          Expanded(
                            flex: completed,
                            child: Container(color: completedColor),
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
              _buildTaskProgressLegend('Pending', pending, pendingColor),
              _buildTaskProgressLegend('Proses', inProgress, progressColor),
              _buildTaskProgressLegend('Selesai', completed, completedColor),
            ],
          ),
          if (total == 0) ...[
            const SizedBox(height: 8),
            Text(
              'Belum ada tugas yang dapat diringkas.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskProgressLegend(String label, int count, Color color) {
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
          '$label: $count',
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
        'label': 'Total Item',
        'value': items.length,
        'tag': 'Semua Kategori',
        'icon': Icons.layers_rounded,
        'color': const Color(0xFF1B5E20),
        'bgTint': const Color(0xFFE8F5E9),
      },
      {
        'label': 'Total Task',
        'value': _countCategory('Tugas'),
        'tag':
            '${items.isNotEmpty ? (_countCategory('Tugas') / items.length * 100).toStringAsFixed(0) : '0'}% Komposisi',
        'icon': Icons.task_alt_rounded,
        'color': const Color(0xFF2563EB),
        'bgTint': const Color(0xFFDBEAFE),
      },
      {
        'label': 'Inventaris Barang',
        'value': _countCategory('Barang'),
        'tag':
            '${items.isNotEmpty ? (_countCategory('Barang') / items.length * 100).toStringAsFixed(0) : '0'}% Komposisi',
        'icon': Icons.inventory_2_rounded,
        'color': const Color(0xFFD97706),
        'bgTint': const Color(0xFFFEF3C7),
      },
      {
        'label': 'Pending Tugas',
        'value': _countTaskStatus('Pending'),
        'tag': 'Tugas menunggu',
        'icon': Icons.pending_actions_rounded,
        'color': const Color(0xFFDC2626),
        'bgTint': const Color(0xFFFEE2E2),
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
                'Daftar Inventaris & Tugas',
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
        selectedStatus != 'Semua' ||
        _showMyTasksOnly;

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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Tampilan:',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ChoiceChip(
                label: const Text('Semua Data'),
                selected: !_showMyTasksOnly,
                showCheckmark: false,
                selectedColor: const Color(0xFF1B5E20).withValues(alpha: 0.10),
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: !_showMyTasksOnly
                      ? const Color(0xFF1B5E20)
                      : const Color(0xFFE0E6E2),
                ),
                labelStyle: TextStyle(
                  color: !_showMyTasksOnly
                      ? const Color(0xFF1B5E20)
                      : Colors.grey.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => setState(() => _showMyTasksOnly = false),
              ),
              ChoiceChip(
                label: Text('Tugas Saya ($_myTaskCount)'),
                selected: _showMyTasksOnly,
                showCheckmark: false,
                selectedColor: const Color(0xFF1B5E20).withValues(alpha: 0.10),
                backgroundColor: Colors.white,
                side: BorderSide(
                  color: _showMyTasksOnly
                      ? const Color(0xFF1B5E20)
                      : const Color(0xFFE0E6E2),
                ),
                labelStyle: TextStyle(
                  color: _showMyTasksOnly
                      ? const Color(0xFF1B5E20)
                      : Colors.grey.shade700,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) {
                  setState(() {
                    _showMyTasksOnly = true;
                    // Hilangkan kombinasi filter kategori barang yang
                    // bertentangan dengan tampilan tugas milik akun ini.
                    selectedCategory = 'Semua';
                    selectedStatus = 'Semua';
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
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
        selectedStatus != 'Semua' ||
        _showMyTasksOnly;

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
              'Gunakan tombol TAMBAH DATA untuk mengajukan Barang atau Tugas.',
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
                            'Oleh: ${item.createdBy.isNotEmpty ? item.createdBy : "Pengguna"}',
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Lihat detail',
                          onPressed: () => _showDetail(item),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 38,
                            height: 38,
                          ),
                          icon: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F7F5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: Color(0xFF374151),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _canDeleteItem(item)
                              ? 'Hapus data milikmu'
                              : 'Hanya dapat menghapus data milik sendiri',
                          onPressed: _canDeleteItem(item)
                              ? () => _deleteItem(item)
                              : null,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 38,
                            height: 38,
                          ),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: _canDeleteItem(item)
                                ? const Color(0xFFC62828)
                                : Colors.grey.shade400,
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
