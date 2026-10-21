import 'package:flutter/material.dart';
import '../../core/services/address_service.dart';
import '../../core/theme/app_theme.dart';
import '../catalog/address_form_sheet.dart';

class AddressManagementScreen extends StatefulWidget {
  const AddressManagementScreen({super.key});

  @override
  State<AddressManagementScreen> createState() => _AddressManagementScreenState();
}

class _AddressManagementScreenState extends State<AddressManagementScreen> {
  List<Map<String, dynamic>> _addresses = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await AddressService.getUserAddresses();
      if (mounted) {
        setState(() {
          _addresses = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal memuat buku alamat: $e';
        });
      }
    }
  }

  Future<void> _openAddAddress() async {
    final result = await AddressFormSheet.show(context);
    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text('Alamat pengiriman baru berhasil ditambahkan!'),
        ),
      );
      _loadAddresses();
    }
  }

  Future<void> _openEditAddress(Map<String, dynamic> addr) async {
    final result = await AddressFormSheet.show(context, initialAddress: addr);
    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.statusSuccess,
          content: Text('Alamat pengiriman berhasil diperbarui!'),
        ),
      );
      _loadAddresses();
    }
  }

  Future<void> _setAsPrimary(String addressId) async {
    try {
      await AddressService.setPrimaryAddress(addressId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.statusSuccess,
            content: Text('Alamat utama berhasil diperbarui.'),
          ),
        );
        _loadAddresses();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.tertiary,
            content: Text('Gagal menetapkan alamat utama: $e'),
          ),
        );
      }
    }
  }

  Future<void> _deleteAddress(String addressId, String recipient) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.neutral,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: const Text('Hapus Alamat', style: TextStyle(fontWeight: FontWeight.w700, fontFamily: 'PlayfairDisplay')),
        content: Text('Apakah Anda yakin ingin menghapus alamat atas nama "$recipient"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal', style: TextStyle(color: AppColors.secondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.tertiary,
              foregroundColor: AppColors.neutral,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await AddressService.deleteAddress(addressId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppColors.statusSuccess,
              content: Text('Alamat berhasil dihapus.'),
            ),
          );
          _loadAddresses();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.tertiary,
              content: Text('Gagal menghapus alamat: $e'),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Alamat Pengiriman'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_location_alt_outlined),
            tooltip: 'Tambah Alamat',
            onPressed: _openAddAddress,
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.neutral,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            ),
            onPressed: _openAddAddress,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text(
              'Tambah Alamat',
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.tertiary),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.secondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: _loadAddresses,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_addresses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: AppColors.neutral,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.location_off_outlined, size: 48, color: AppColors.secondary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Belum Ada Alamat Tersimpan',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, fontFamily: 'PlayfairDisplay'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tambahkan alamat pengiriman Anda untuk memudahkan transaksi checkout dan estimasi ongkir COD.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.secondary, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAddresses,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        itemCount: _addresses.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final addr = _addresses[index];
          final String id = addr['id']?.toString() ?? '';
          final String recipient = addr['recipientName'] ?? 'Penerima';
          final String phone = addr['phone'] ?? '-';
          final String street = addr['streetAddress'] ?? '';
          final String district = addr['districtName'] ?? '';
          final String regency = addr['regencyName'] ?? '';
          final String province = addr['provinceName'] ?? '';
          final String postalCode = addr['postalCode'] ?? '';
          final bool isPrimary = addr['isPrimary'] == true;

          final fullAddress = '$street, $district, $regency, $province $postalCode';

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isPrimary ? AppColors.primary : AppColors.border,
                width: isPrimary ? 1.5 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          recipient,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        if (isPrimary) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: const Text(
                              'UTAMA',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.neutral,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppColors.secondary),
                      onSelected: (value) {
                        if (value == 'primary') {
                          _setAsPrimary(id);
                        } else if (value == 'edit') {
                          _openEditAddress(addr);
                        } else if (value == 'delete') {
                          _deleteAddress(id, recipient);
                        }
                      },
                      itemBuilder: (ctx) => [
                        if (!isPrimary)
                          const PopupMenuItem(
                            value: 'primary',
                            child: Row(
                              children: [
                                Icon(Icons.check_circle_outline, size: 18),
                                SizedBox(width: 8),
                                Text('Jadikan Alamat Utama', style: TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18),
                              SizedBox(width: 8),
                              Text('Ubah Alamat', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 18, color: AppColors.tertiary),
                              SizedBox(width: 8),
                              Text('Hapus', style: TextStyle(fontSize: 13, color: AppColors.tertiary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  phone,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.secondary),
                ),
                const SizedBox(height: 8),
                Text(
                  fullAddress,
                  style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.primary),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openEditAddress(addr),
                      icon: const Icon(Icons.edit_outlined, size: 15, color: AppColors.primary),
                      label: const Text('Ubah', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                    ),
                    if (!isPrimary) ...[
                      const SizedBox(width: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: const BorderSide(color: AppColors.border),
                        ),
                        onPressed: () => _setAsPrimary(id),
                        child: const Text('Atur Utama', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
