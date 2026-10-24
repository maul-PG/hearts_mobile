import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/time_converter.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../profile/public_profile_screen.dart';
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
  String _escrowType = 'ALL';
  DateTime? _escrowFrom;
  DateTime? _escrowTo;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 6, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final admin = context.read<AdminProvider>();
      admin.loadDashboard(status: _auctionFilter);
      admin.loadUsers();
      admin.loadDisputes();
      admin.loadEscrow();
      _loadSafeCodSpots();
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
      admin.loadEscrow(),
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
            Tab(text: 'Escrow'),
            Tab(text: 'Safe COD'),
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
          _buildEscrowTab(),
          _buildSafeCodTab(),
          _buildUserTab(),
          _buildDisputeTab(),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _safeCodSpots = [];

  Future<void> _loadSafeCodSpots() async {
    try {
      final spots = await context.read<AdminProvider>().loadSafeCodSpots();
      if (mounted) setState(() => _safeCodSpots = spots);
    } catch (_) {}
  }

  Widget _buildSafeCodTab() => RefreshIndicator(
        onRefresh: _loadSafeCodSpots,
        child: ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [
          Align(alignment: Alignment.centerRight, child: IconButton(tooltip: 'Tambah Safe COD Spot', onPressed: () => _showSafeCodSpotForm(), icon: const Icon(Icons.add_location_alt_outlined))),
          for (final spot in _safeCodSpots)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(spot['name']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w700))),
                    IconButton(tooltip: 'Edit lokasi', onPressed: () => _showSafeCodSpotForm(spot: spot), icon: const Icon(Icons.edit_outlined, size: 18)),
                    IconButton(tooltip: 'Riwayat perubahan', onPressed: () => _showSafeCodAudits(spot), icon: const Icon(Icons.history, size: 18)),
                  ]),
                  Text('${spot['city']} · ${spot['address']}'),
                  if (spot['openingHours'] != null) Text('Jam: ${spot['openingHours']}', style: const TextStyle(fontSize: 12)),
                  if (spot['notes'] != null && spot['notes'].toString().isNotEmpty) Text('Catatan: ${spot['notes']}', style: const TextStyle(fontSize: 12, color: AppColors.secondary)),
                  SelectableText(spot['mapsUrl']?.toString() ?? '', style: const TextStyle(fontSize: 11)),
                  Text('Pin ${spot['latitude']}, ${spot['longitude']}'),
                  const SizedBox(height: 6),
                  SizedBox(height: 140, child: _spotMapPreview(spot)),
                  SwitchListTile(title: const Text('Aktif'), contentPadding: EdgeInsets.zero, value: spot['isActive'] == true, onChanged: (active) async {
                    await context.read<AdminProvider>().updateSafeCodSpot(spot['id'].toString(), {'isActive': active});
                    await _loadSafeCodSpots();
                  }),
                ]),
              ),
            ),
        ]),
      );

  Widget _spotMapPreview(Map<String, dynamic> spot) {
    final lat = _asDouble(spot['latitude']);
    final lng = _asDouble(spot['longitude']);
    if (lat == 0 && lng == 0) return const Center(child: Text('Koordinat belum diisi.', style: TextStyle(fontSize: 12)));
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: FlutterMap(
        options: MapOptions(
          initialCenter: LatLng(lat, lng),
          initialZoom: 15,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'id.heartscollective.app',
          ),
          MarkerLayer(markers: [
            Marker(
              point: LatLng(lat, lng),
              width: 40,
              height: 40,
              child: const Icon(Icons.location_on, color: AppColors.error, size: 36),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _showSafeCodSpotForm({Map<String, dynamic>? spot}) async {
    final isEdit = spot != null;
    final name = TextEditingController(text: spot?['name']?.toString() ?? '');
    final address = TextEditingController(text: spot?['address']?.toString() ?? '');
    final mapsUrl = TextEditingController(text: spot?['mapsUrl']?.toString() ?? '');
    final city = TextEditingController(text: spot?['city']?.toString() ?? 'Yogyakarta');
    final lat = TextEditingController(text: spot?['latitude']?.toString() ?? '');
    final lng = TextEditingController(text: spot?['longitude']?.toString() ?? '');
    final hours = TextEditingController(text: spot?['openingHours']?.toString() ?? 'Setiap hari 08:00-21:00');
    final notes = TextEditingController(text: spot?['notes']?.toString() ?? '');
    final result = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) => SafeArea(child: Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(isEdit ? 'Edit Safe COD Spot' : 'Safe COD Spot Baru', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama tempat')),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Alamat')),
        TextField(controller: mapsUrl, decoration: const InputDecoration(labelText: 'Link Google Maps')),
        TextField(controller: city, decoration: const InputDecoration(labelText: 'Kota')),
        Row(children: [Expanded(child: TextField(controller: lat, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Latitude'))), const SizedBox(width: 8), Expanded(child: TextField(controller: lng, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Longitude')))]),
        TextField(controller: hours, decoration: const InputDecoration(labelText: 'Jam operasional', hintText: 'Setiap hari 08:00-21:00')),
        TextField(controller: notes, decoration: const InputDecoration(labelText: 'Catatan (opsional)')),
        const SizedBox(height: 10),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isEdit ? 'Simpan perubahan' : 'Simpan lokasi')),
      ])),
    )));
    if (result != true || !mounted) return;

    final latValue = double.tryParse(lat.text.trim());
    final lngValue = double.tryParse(lng.text.trim());
    if (latValue == null || lngValue == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Latitude dan longitude harus berupa angka.')));
      return;
    }

    final payload = <String, dynamic>{
      'name': name.text.trim(),
      'address': address.text.trim(),
      'mapsUrl': mapsUrl.text.trim(),
      'city': city.text.trim(),
      'latitude': latValue,
      'longitude': lngValue,
      if (hours.text.trim().isNotEmpty) 'openingHours': hours.text.trim(),
      if (notes.text.trim().isNotEmpty) 'notes': notes.text.trim(),
    };

    try {
      if (isEdit) {
        await context.read<AdminProvider>().updateSafeCodSpot(spot['id'].toString(), payload);
      } else {
        await context.read<AdminProvider>().addSafeCodSpot(payload);
      }
      await _loadSafeCodSpots();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _showSafeCodAudits(Map<String, dynamic> spot) async {
    try {
      final audits = await context.read<AdminProvider>().loadSafeCodAudits(spot['id'].toString());
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: ListView(shrinkWrap: true, children: [
              Text('Riwayat ${spot['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              if (audits.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Belum ada riwayat perubahan.')),
              for (final audit in audits)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${audit['action']} · ${audit['actor']?['username'] ?? '-'}'),
                  subtitle: Text('${audit['createdAt']}\n${audit['changes']}'),
                ),
            ]),
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Widget _buildEscrowTab() {
    final admin = context.watch<AdminProvider>();
    final held = admin.escrowOrders.fold<double>(0, (sum, order) => sum + ((order['netPaidIdr'] as num?)?.toDouble() ?? 0));
    return RefreshIndicator(
      onRefresh: () => admin.loadEscrow(type: _escrowType, from: _escrowFromParam, to: _escrowToParam),
      child: ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [
        Row(children: [
          Expanded(child: Text('Dana tertahan: ${CurrencyConverter.format(held)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          IconButton(tooltip: 'Unduh CSV', onPressed: _downloadEscrowCsv, icon: const Icon(Icons.download_outlined)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, children: ['ALL', 'DELIVERY', 'COD'].map((type) => ChoiceChip(label: Text(type), selected: _escrowType == type, onSelected: (_) {
          setState(() => _escrowType = type);
          admin.loadEscrow(type: type, from: _escrowFromParam, to: _escrowToParam);
        })).toList()),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _pickEscrowDate(isFrom: true),
            icon: const Icon(Icons.calendar_today_outlined, size: 14),
            label: Text(_escrowFrom == null ? 'Dari tanggal' : _formatDate(_escrowFrom!), style: const TextStyle(fontSize: 11)),
          )),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(
            onPressed: () => _pickEscrowDate(isFrom: false),
            icon: const Icon(Icons.calendar_today_outlined, size: 14),
            label: Text(_escrowTo == null ? 'Sampai tanggal' : _formatDate(_escrowTo!), style: const TextStyle(fontSize: 11)),
          )),
          if (_escrowFrom != null || _escrowTo != null)
            IconButton(
              tooltip: 'Reset tanggal',
              onPressed: () {
                setState(() {
                  _escrowFrom = null;
                  _escrowTo = null;
                });
                admin.loadEscrow(type: _escrowType);
              },
              icon: const Icon(Icons.clear, size: 18),
            ),
        ]),
        const SizedBox(height: 10),
        for (final order in admin.escrowOrders)
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => _showEscrowDetail(order),
            title: Text('${order['product']?['title'] ?? '-'} · ${order['status']}', maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('${order['fulfillmentMethod']} · ${order['buyer']?['username']} → ${order['seller']?['username']} · ${order['createdAt']}'),
            trailing: Text(CurrencyConverter.format((order['netPaidIdr'] as num?)?.toDouble() ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11)),
          ),
      ]),
    );
  }

  String? get _escrowFromParam => _escrowFrom == null ? null : _escrowFrom!.toIso8601String().split('T').first;

  String? get _escrowToParam => _escrowTo == null ? null : '${_escrowTo!.toIso8601String().split('T').first}T23:59:59';

  String _formatDate(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _pickEscrowDate({required bool isFrom}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _escrowFrom : _escrowTo) ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _escrowFrom = picked;
      } else {
        _escrowTo = picked;
      }
    });
    await context.read<AdminProvider>().loadEscrow(type: _escrowType, from: _escrowFromParam, to: _escrowToParam);
  }

  Future<void> _downloadEscrowCsv() async {
    try {
      final admin = context.read<AdminProvider>();
      final csv = await admin.exportEscrowCsv(type: _escrowType, from: _escrowFromParam, to: _escrowToParam);
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/hearts-escrow-${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csv);
      await Clipboard.setData(ClipboardData(text: csv));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('CSV disimpan: ${file.path}')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ekspor gagal: $e')));
    }
  }

  void _showEscrowDetail(Map<String, dynamic> order) {
    final transactions = context
        .read<AdminProvider>()
        .escrowTransactions
        .where((trx) => trx['orderId']?.toString() == order['id']?.toString())
        .toList();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ListView(shrinkWrap: true, children: [
            Text(order['product']?['title']?.toString() ?? 'Detail Escrow', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _detailRow('Order', order['id']?.toString() ?? '-'),
            _detailRow('Status', order['status']?.toString() ?? '-'),
            _detailRow('Metode', order['fulfillmentMethod']?.toString() ?? '-'),
            _detailRow('Buyer', order['buyer']?['username']?.toString() ?? '-'),
            _detailRow('Seller', order['seller']?['username']?.toString() ?? '-'),
            if (order['codSpot'] != null) _detailRow('Safe COD Spot', order['codSpot']?['name']?.toString() ?? '-'),
            const Divider(height: 20),
            _detailRow('Harga', CurrencyConverter.format(_asDouble(order['amountIdr']))),
            _detailRow('Diskon', CurrencyConverter.format(_asDouble(order['discountIdr']))),
            _detailRow('Ongkir', CurrencyConverter.format(_asDouble(order['shippingCostIdr']))),
            _detailRow('Biaya layanan', CurrencyConverter.format(_asDouble(order['serviceFeeIdr']))),
            _detailRow('Net ditahan', CurrencyConverter.format(_asDouble(order['netPaidIdr']))),
            const Divider(height: 20),
            const Text('Ledger dompet', style: TextStyle(fontWeight: FontWeight.w700)),
            if (transactions.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 6), child: Text('Belum ada transaksi dompet.', style: TextStyle(fontSize: 12, color: AppColors.secondary))),
            for (final trx in transactions)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${trx['type']} · ${CurrencyConverter.format(_asDouble(trx['amountIdr']))}'),
                subtitle: Text('${trx['description'] ?? ''}\nSaldo setelah: ${CurrencyConverter.format(_asDouble(trx['balanceAfter']))}'),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.secondary))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
      ]),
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
    final risk = user['buyerRisk'];
    final riskNoShowCount = risk is Map ? (risk['noShowCount'] as num?)?.toInt() ?? 0 : 0;
    final hasBuyerRisk = user['buyerRiskFlag'] == true || (risk is Map && risk['active'] == true);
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
                    if (isBlacklisted || hasBuyerRisk) ...[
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
                        child: Text(
                          hasBuyerRisk && !isBlacklisted
                              ? (riskNoShowCount > 0 ? 'COD RISK ($riskNoShowCount)' : 'COD RISK')
                              : 'BLACKLIST',
                          style: const TextStyle(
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
              if (value == 'TOGGLE_BUYER_RISK') {
                await context.read<AdminProvider>().updateUser(
                  user['id'].toString(),
                  buyerRiskFlag: !hasBuyerRisk,
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      hasBuyerRisk
                          ? 'Flag risiko buyer dihapus.'
                          : 'Buyer ditandai berisiko COD.',
                    ),
                  ),
                );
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
              PopupMenuItem(
                value: 'TOGGLE_BUYER_RISK',
                child: Text(
                  hasBuyerRisk
                      ? 'Hapus Flag Risiko COD'
                      : 'Tandai Risiko COD',
                  style: TextStyle(
                    color: hasBuyerRisk ? AppColors.primary : AppColors.error,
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
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.person_outline, size: 14),
                        label: Text('Buyer: ${dispute['buyer']?['username'] ?? '-'}', style: const TextStyle(fontSize: 10)),
                        onPressed: dispute['buyer']?['id'] == null
                            ? null
                            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: dispute['buyer']['id'].toString()))),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.storefront_outlined, size: 14),
                        label: Text('Seller: ${dispute['seller']?['username'] ?? '-'}', style: const TextStyle(fontSize: 10)),
                        onPressed: dispute['seller']?['id'] == null
                            ? null
                            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PublicProfileScreen(userId: dispute['seller']['id'].toString()))),
                      ),
                    ]),
                    if (dispute['buyerNoShow'] == true || dispute['fulfillmentMethod'] == 'COD') ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () => _resolveDispute(dispute, refund: true), child: const Text('Refund buyer'))),
                        if (dispute['buyerNoShow'] == true) ...[
                          const SizedBox(width: 8),
                          Expanded(child: ElevatedButton(onPressed: () => _resolveDispute(dispute, refund: false), child: const Text('Kompensasi seller'))),
                        ],
                      ]),
                    ],
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _resolveDispute(Map<String, dynamic> dispute, {required bool refund}) async {
    double compensation = 0;
    if (!refund) {
      final amount = (dispute['netPaidIdr'] as num?)?.toDouble() ?? 0;
      final controller = TextEditingController(text: amount.toStringAsFixed(0));
      final value = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Kompensasi seller'),
        content: TextField(controller: controller, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nominal dari dana tertahan')),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')), TextButton(onPressed: () => Navigator.pop(ctx, double.tryParse(controller.text)), child: const Text('Lanjut'))],
      ));
      if (value == null) return;
      compensation = value.clamp(0, amount);
    }
    try {
      await context.read<AdminProvider>().resolveDispute(dispute['id'].toString(), resolution: refund ? 'REFUND_BUYER' : 'RELEASE_SELLER', compensationIdr: compensation);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dispute diselesaikan.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}
