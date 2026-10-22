import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import 'admin_auction_form_sheet.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _auctionFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final admin = context.read<AdminProvider>();
      admin.loadDashboard(status: _auctionFilter);
      admin.loadUsers();
      admin.loadDisputes();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final admin = context.read<AdminProvider>();
    await Future.wait([
      admin.loadDashboard(status: _auctionFilter),
      admin.loadUsers(search: _searchController.text),
      admin.loadDisputes(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text(
          'ADMIN PANEL',
          style: TextStyle(fontSize: 13, letterSpacing: 2),
        ),
        actions: [
          IconButton(
            tooltip: 'Logout admin',
            onPressed: () => context.read<AuthProvider>().logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Lelang'),
            Tab(text: 'Pengguna'),
            Tab(text: 'Sengketa'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildAuctionTab(),
          _buildUserTab(),
          _buildDisputeTab(),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    final admin = context.watch<AdminProvider>();
    final stats = admin.stats;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _statCard('Pengajuan Pending', stats['pendingAuctions'] ?? 0),
              _statCard('Lelang Aktif', stats['activeAuctions'] ?? 0),
              _statCard('Terjadwal', stats['scheduledAuctions'] ?? 0),
              _statCard('Menunggu Bayar', stats['pendingPaymentAuctions'] ?? 0),
              _statCard('Blacklist Lelang', stats['blacklistedUsers'] ?? 0),
              _statCard('Total Bid', stats['totalBids'] ?? 0),
              _statCard(
                'GMV Lelang',
                CurrencyConverter.format(
                  (stats['gmvIdr'] as num?)?.toDouble() ?? 0,
                ),
              ),
              _statCard('Total Pengguna', stats['totalUsers'] ?? 0),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pengajuan Menunggu',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              TextButton(
                onPressed: () => _tabController.animateTo(1),
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
          if (admin.pendingAuctions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Tidak ada pengajuan lelang.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            )
          else
            for (final auction in admin.pendingAuctions)
              _auctionTile(auction, allowReview: true),
        ],
      ),
    );
  }

  Widget _statCard(String label, dynamic value) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppColors.secondary),
          ),
          const SizedBox(height: 4),
          Text(
            value.toString(),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildAuctionTab() {
    final admin = context.watch<AdminProvider>();
    const filters = [
      'ALL',
      'PENDING',
      'SCHEDULED',
      'ACTIVE',
      'PENDING_PAYMENT',
      'SETTLED',
      'EXPIRED',
      'REJECTED',
      'CANCELLED',
    ];

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final filter = filters[index];
                final selected = _auctionFilter == filter;
                return ChoiceChip(
                  label: Text(
                    filter,
                    style: TextStyle(
                      fontSize: 10,
                      color: selected ? AppColors.neutral : AppColors.primary,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.neutral,
                  onSelected: (_) {
                    setState(() => _auctionFilter = filter);
                    admin.loadDashboard(status: filter);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (admin.auctions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Belum ada data lelang.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            )
          else
            for (final auction in admin.auctions)
              _auctionTile(
                auction,
                allowReview: auction['status'] == 'PENDING',
              ),
        ],
      ),
    );
  }

  Widget _auctionTile(
    Map<String, dynamic> auction, {
    bool allowReview = false,
  }) {
    final product = auction['product'] as Map<String, dynamic>?;
    final seller = product?['seller'] as Map<String, dynamic>?;
    final rawStatus = auction['status']?.toString() ?? '-';
    final rejectionCode = auction['rejectionCode']?.toString();
    final status = rawStatus == 'CANCELLED' && rejectionCode != null
        ? 'REJECTED'
        : rawStatus;
    final startingPrice =
        (auction['startingPriceIdr'] as num?)?.toDouble() ??
        (auction['proposedStartPrice'] as num?)?.toDouble() ??
        0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  product?['title']?.toString() ?? '-',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _statusChip(status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Penjual: ${seller?['username'] ?? '-'} · ${CurrencyConverter.format(startingPrice)}',
            style: const TextStyle(fontSize: 11, color: AppColors.secondary),
          ),
          if (rejectionCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                'Ditolak: ${_rejectionLabel(rejectionCode)}'
                '${auction['reviewNote'] != null ? ' · ${auction['reviewNote']}' : ''}',
                style: const TextStyle(fontSize: 10, color: AppColors.error),
              ),
            ),
          if (auction['startsAtUtc'] != null && auction['endsAtUtc'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '${_formatWindow(auction['startsAtUtc'])} → ${_formatWindow(auction['endsAtUtc'])}',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.secondary,
                ),
              ),
            ),
          if (allowReview) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                    ),
                    onPressed: () => _openReview(auction),
                    child: const Text(
                      'Review & Jadwalkan',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (status == 'ACTIVE' || status == 'SCHEDULED') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      foregroundColor: AppColors.primary,
                    ),
                    onPressed: () => _confirmClose(auction),
                    child: const Text(
                      'Tutup Sekarang',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      foregroundColor: AppColors.error,
                    ),
                    onPressed: () => _confirmCancel(auction),
                    child: const Text(
                      'Batalkan',
                      style: TextStyle(fontSize: 11),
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

  String _formatWindow(dynamic value) {
    final utc = DateTime.tryParse(value.toString());
    if (utc == null) return '-';
    return TimeConverter.formatIn4Timezones(utc)['WIB'] ?? '-';
  }

  String _rejectionLabel(String code) {
    return switch (code) {
      'PRICE_NOT_SUITABLE' => 'harga belum sesuai',
      'NOT_RARE' => 'produk bukan rare',
      _ => 'alasan lain',
    };
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'ACTIVE' => AppColors.tertiary,
      'PENDING' => AppColors.statusWarning,
      'PENDING_PAYMENT' => AppColors.statusWarning,
      'SETTLED' => AppColors.statusSuccess,
      'REJECTED' => AppColors.error,
      'EXPIRED' => AppColors.secondary,
      'CANCELLED' => AppColors.secondary,
      _ => AppColors.primary,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Future<void> _openReview(Map<String, dynamic> auction) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdminAuctionFormSheet(auction: auction),
    );
    if (result == true) await _refresh();
  }

  Future<void> _confirmClose(Map<String, dynamic> auction) async {
    final confirmed = await _confirm(
      'Tutup lelang sekarang?',
      'Pemenang akan dipilih dari bid tertinggi dan diberi waktu 24 jam untuk membayar.',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AdminProvider>().closeAuction(
        auction['id'].toString(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Lelang ditutup.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _confirmCancel(Map<String, dynamic> auction) async {
    final confirmed = await _confirm(
      'Batalkan lelang?',
      'Semua bid akan dihentikan dan produk kembali tersedia.',
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AdminProvider>().cancelAuction(
        auction['id'].toString(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Lelang dibatalkan.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<bool> _confirm(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: Text(message, style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, lanjutkan'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _buildUserTab() {
    final admin = context.watch<AdminProvider>();

    return RefreshIndicator(
      onRefresh: () => admin.loadUsers(search: _searchController.text),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari username, email, atau nama',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              suffixIcon: IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 18),
                onPressed: () =>
                    admin.loadUsers(search: _searchController.text),
              ),
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (value) => admin.loadUsers(search: value),
          ),
          const SizedBox(height: 12),
          if (admin.users.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Tidak ada pengguna.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            )
          else
            for (final user in admin.users) _userTile(user),
        ],
      ),
    );
  }

  Widget _userTile(Map<String, dynamic> user) {
    final role = user['role']?.toString() ?? 'USER';
    final isKyc = user['isKycVerified'] == true;
    final isBlacklisted = user['isAuctionBlacklisted'] == true;
    final defaultCount = (user['auctionDefaultCount'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isBlacklisted
              ? AppColors.error.withValues(alpha: 0.5)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        user['username']?.toString() ?? '-',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isBlacklisted) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Text(
                          'BLACKLIST',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  '${user['email'] ?? '-'} · $role · default $defaultCount',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.secondary,
                  ),
                ),
                if (isBlacklisted && user['auctionBlacklistReason'] != null)
                  Text(
                    user['auctionBlacklistReason'].toString(),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.error,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (!isKyc)
            TextButton(
              onPressed: () async {
                await context.read<AdminProvider>().updateUser(
                  user['id'].toString(),
                  isKycVerified: true,
                );
              },
              child: const Text(
                'Verifikasi KYC',
                style: TextStyle(fontSize: 10),
              ),
            ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'TOGGLE_BLACKLIST') {
                await _toggleBlacklist(user, isBlacklisted);
                return;
              }
              await context.read<AdminProvider>().updateUser(
                user['id'].toString(),
                role: value,
              );
            },
            itemBuilder: (_) => [
              if (role != 'ADMIN')
                const PopupMenuItem(
                  value: 'ADMIN',
                  child: Text('Jadikan Admin'),
                ),
              if (role != 'USER')
                const PopupMenuItem(value: 'USER', child: Text('Jadikan User')),
              PopupMenuItem(
                value: 'TOGGLE_BLACKLIST',
                child: Text(
                  isBlacklisted
                      ? 'Hapus Blacklist Lelang'
                      : 'Blacklist dari Lelang',
                  style: TextStyle(
                    color: isBlacklisted ? AppColors.primary : AppColors.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggleBlacklist(
    Map<String, dynamic> user,
    bool isBlacklisted,
  ) async {
    String? reason;
    if (!isBlacklisted) {
      final controller = TextEditingController();
      final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.neutral,
          title: const Text(
            'Blacklist dari Lelang',
            style: TextStyle(fontSize: 16),
          ),
          content: TextField(
            controller: controller,
            maxLength: 255,
            decoration: const InputDecoration(
              labelText: 'Alasan blacklist',
              hintText: 'Contoh: gagal bayar lelang berulang',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Blacklist'),
            ),
          ],
        ),
      );
      if (result != true || !mounted) return;
      reason = controller.text.trim();
    }

    try {
      await context.read<AdminProvider>().setAuctionBlacklist(
        user['id'].toString(),
        blacklisted: !isBlacklisted,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isBlacklisted
                ? 'Blacklist lelang pengguna dihapus.'
                : 'Pengguna diblacklist dari lelang.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Widget _buildDisputeTab() {
    final admin = context.watch<AdminProvider>();

    return RefreshIndicator(
      onRefresh: admin.loadDisputes,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (admin.disputes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Tidak ada sengketa aktif.',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ),
            )
          else
            for (final dispute in admin.disputes)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.neutral,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order ${dispute['id'].toString().substring(0, 8)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dispute['disputeReason']?.toString() ?? 'Tanpa alasan',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
