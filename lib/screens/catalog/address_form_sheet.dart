import 'package:flutter/material.dart';
import '../../core/services/address_service.dart';
import '../../core/theme/app_theme.dart';

class AddressFormSheet extends StatefulWidget {
  final Map<String, dynamic>? initialAddress;

  const AddressFormSheet({super.key, this.initialAddress});

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    Map<String, dynamic>? initialAddress,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddressFormSheet(initialAddress: initialAddress),
    );
  }

  @override
  State<AddressFormSheet> createState() => _AddressFormSheetState();
}

class _AddressFormSheetState extends State<AddressFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _recipientController = TextEditingController();
  final _phoneController = TextEditingController();
  final _streetController = TextEditingController();
  final _postalCodeController = TextEditingController();

  List<IndonesianRegion> _provinces = [];
  List<IndonesianRegion> _regencies = [];
  List<IndonesianRegion> _districts = [];

  IndonesianRegion? _selectedProvince;
  IndonesianRegion? _selectedRegency;
  IndonesianRegion? _selectedDistrict;

  bool _isLoadingProvinces = true;
  bool _isLoadingRegencies = false;
  bool _isLoadingDistricts = false;
  bool _isSaving = false;
  bool _isPrimary = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialAddress != null) {
      final addr = widget.initialAddress!;
      _recipientController.text = addr['recipientName']?.toString() ?? '';
      _phoneController.text = addr['phone']?.toString() ?? '';
      _streetController.text = addr['streetAddress']?.toString() ?? '';
      _postalCodeController.text = addr['postalCode']?.toString() ?? '';
      _isPrimary = addr['isPrimary'] == true;

      if (addr['provinceId'] != null && addr['provinceName'] != null) {
        _selectedProvince = IndonesianRegion(
          id: addr['provinceId'].toString(),
          name: addr['provinceName'].toString(),
        );
      }
      if (addr['regencyId'] != null && addr['regencyName'] != null) {
        _selectedRegency = IndonesianRegion(
          id: addr['regencyId'].toString(),
          name: addr['regencyName'].toString(),
        );
      }
      if (addr['districtId'] != null && addr['districtName'] != null) {
        _selectedDistrict = IndonesianRegion(
          id: addr['districtId'].toString(),
          name: addr['districtName'].toString(),
        );
      }
    }
    _fetchProvinces();
  }

  @override
  void dispose() {
    _recipientController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _postalCodeController.dispose();
    super.dispose();
  }

  Future<void> _fetchProvinces() async {
    setState(() => _isLoadingProvinces = true);
    try {
      final list = await AddressService.getProvinces();
      if (mounted) {
        setState(() {
          _provinces = list;
          if (_selectedProvince != null) {
            final match = list.where((p) => p.id == _selectedProvince!.id).firstOrNull;
            if (match != null) {
              _selectedProvince = match;
            } else {
              _provinces.insert(0, _selectedProvince!);
            }
          }
          _isLoadingProvinces = false;
        });

        if (_selectedProvince != null) {
          _fetchInitialRegencies(_selectedProvince!.id);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingProvinces = false;
          _errorMessage = 'Gagal memuat daftar provinsi: $e';
        });
      }
    }
  }

  Future<void> _fetchInitialRegencies(String provId) async {
    setState(() => _isLoadingRegencies = true);
    try {
      final list = await AddressService.getRegencies(provId);
      if (mounted) {
        setState(() {
          _regencies = list;
          if (_selectedRegency != null) {
            final match = list.where((r) => r.id == _selectedRegency!.id).firstOrNull;
            if (match != null) {
              _selectedRegency = match;
            } else {
              _regencies.insert(0, _selectedRegency!);
            }
          }
          _isLoadingRegencies = false;
        });

        if (_selectedRegency != null) {
          _fetchInitialDistricts(_selectedRegency!.id);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingRegencies = false);
    }
  }

  Future<void> _fetchInitialDistricts(String regId) async {
    setState(() => _isLoadingDistricts = true);
    try {
      final list = await AddressService.getDistricts(regId);
      if (mounted) {
        setState(() {
          _districts = list;
          if (_selectedDistrict != null) {
            final match = list.where((d) => d.id == _selectedDistrict!.id).firstOrNull;
            if (match != null) {
              _selectedDistrict = match;
            } else {
              _districts.insert(0, _selectedDistrict!);
            }
          }
          _isLoadingDistricts = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingDistricts = false);
    }
  }

  Future<void> _onProvinceChanged(IndonesianRegion? prov) async {
    if (prov == null || prov.id == _selectedProvince?.id) return;

    setState(() {
      _selectedProvince = prov;
      _selectedRegency = null;
      _selectedDistrict = null;
      _regencies = [];
      _districts = [];
      _isLoadingRegencies = true;
    });

    try {
      final list = await AddressService.getRegencies(prov.id);
      if (mounted) {
        setState(() {
          _regencies = list;
          _isLoadingRegencies = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingRegencies = false);
    }
  }

  Future<void> _onRegencyChanged(IndonesianRegion? reg) async {
    if (reg == null || reg.id == _selectedRegency?.id) return;

    setState(() {
      _selectedRegency = reg;
      _selectedDistrict = null;
      _districts = [];
      _isLoadingDistricts = true;
    });

    try {
      final list = await AddressService.getDistricts(reg.id);
      if (mounted) {
        setState(() {
          _districts = list;
          _isLoadingDistricts = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingDistricts = false);
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedProvince == null || _selectedRegency == null || _selectedDistrict == null) {
      setState(() {
        _errorMessage = 'Harap pilih Provinsi, Kota/Kabupaten, dan Kecamatan secara lengkap.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final Map<String, dynamic> address;
      if (widget.initialAddress != null && widget.initialAddress!['id'] != null) {
        address = await AddressService.updateAddress(
          addressId: widget.initialAddress!['id'].toString(),
          recipientName: _recipientController.text,
          phone: _phoneController.text,
          provinceId: _selectedProvince!.id,
          provinceName: _selectedProvince!.name,
          regencyId: _selectedRegency!.id,
          regencyName: _selectedRegency!.name,
          districtId: _selectedDistrict!.id,
          districtName: _selectedDistrict!.name,
          streetAddress: _streetController.text,
          postalCode: _postalCodeController.text,
          isPrimary: _isPrimary,
        );
      } else {
        address = await AddressService.addAddress(
          recipientName: _recipientController.text,
          phone: _phoneController.text,
          provinceId: _selectedProvince!.id,
          provinceName: _selectedProvince!.name,
          regencyId: _selectedRegency!.id,
          regencyName: _selectedRegency!.name,
          districtId: _selectedDistrict!.id,
          districtName: _selectedDistrict!.name,
          streetAddress: _streetController.text,
          postalCode: _postalCodeController.text,
          isPrimary: _isPrimary,
        );
      }

      if (mounted) {
        Navigator.pop(context, address);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.initialAddress != null
                        ? 'UBAH ALAMAT PENGIRIMAN'
                        : 'TAMBAH ALAMAT PENGIRIMAN',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                      fontFamily: 'serif',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Text(
                'Terhubung langsung dengan API Wilayah Indonesia (Provinsi -> Kota -> Kecamatan).',
                style: TextStyle(fontSize: 11, color: AppColors.secondary),
              ),
              const SizedBox(height: 16),

              // Recipient & Phone
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _recipientController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Penerima',
                        prefixIcon: Icon(Icons.person_outline, size: 18),
                      ),
                      validator: (val) =>
                          (val == null || val.trim().length < 2) ? 'Wajib diisi' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'No. Telepon / WA',
                        prefixIcon: Icon(Icons.phone_outlined, size: 18),
                      ),
                      validator: (val) =>
                          (val == null || val.trim().length < 8) ? 'Min 8 digit' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 1. Province Selector
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Provinsi',
                  prefixIcon: const Icon(Icons.map_outlined, size: 18),
                  suffixIcon: _isLoadingProvinces
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<IndonesianRegion>(
                    value: _selectedProvince,
                    isExpanded: true,
                    hint: const Text('Pilih Provinsi', style: TextStyle(fontSize: 13)),
                    items: _provinces.map((prov) {
                      return DropdownMenuItem<IndonesianRegion>(
                        value: prov,
                        child: Text(
                          prov.name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _isLoadingProvinces ? null : _onProvinceChanged,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Regency/City Selector
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Kota / Kabupaten',
                  prefixIcon: const Icon(Icons.location_city_outlined, size: 18),
                  suffixIcon: _isLoadingRegencies
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<IndonesianRegion>(
                    value: _selectedRegency,
                    isExpanded: true,
                    hint: Text(
                      _selectedProvince == null
                          ? 'Pilih provinsi terlebih dahulu'
                          : 'Pilih Kota / Kabupaten',
                      style: const TextStyle(fontSize: 13),
                    ),
                    items: _regencies.map((reg) {
                      return DropdownMenuItem<IndonesianRegion>(
                        value: reg,
                        child: Text(
                          reg.name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _selectedProvince == null || _isLoadingRegencies
                        ? null
                        : _onRegencyChanged,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. District Selector
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Kecamatan',
                  prefixIcon: const Icon(Icons.near_me_outlined, size: 18),
                  suffixIcon: _isLoadingDistricts
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : null,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<IndonesianRegion>(
                    value: _selectedDistrict,
                    isExpanded: true,
                    hint: Text(
                      _selectedRegency == null
                          ? 'Pilih kota/kabupaten terlebih dahulu'
                          : 'Pilih Kecamatan',
                      style: const TextStyle(fontSize: 13),
                    ),
                    items: _districts.map((dist) {
                      return DropdownMenuItem<IndonesianRegion>(
                        value: dist,
                        child: Text(
                          dist.name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: _selectedRegency == null || _isLoadingDistricts
                        ? null
                        : (dist) => setState(() => _selectedDistrict = dist),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Street Address
              TextFormField(
                controller: _streetController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alamat Lengkap (Jalan, RT/RW, No. Rumah)',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 24),
                    child: Icon(Icons.home_outlined, size: 18),
                  ),
                ),
                validator: (val) =>
                    (val == null || val.trim().length < 5) ? 'Alamat jalan minimal 5 karakter' : null,
              ),
              const SizedBox(height: 12),

              // Postal Code
              TextFormField(
                controller: _postalCodeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kode Pos',
                  prefixIcon: Icon(Icons.markunread_mailbox_outlined, size: 18),
                ),
                validator: (val) =>
                    (val == null || val.trim().length < 3) ? 'Kode pos minimal 3 digit' : null,
              ),
              const SizedBox(height: 8),

              // Is Primary Switch
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primary,
                title: const Text('Jadikan Alamat Utama', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: const Text('Otomatis digunakan saat checkout produk', style: TextStyle(fontSize: 11, color: AppColors.secondary)),
                value: _isPrimary,
                onChanged: (val) => setState(() => _isPrimary = val),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.tertiary),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(fontSize: 12, color: AppColors.tertiary),
                  ),
                ),
              ],
              const SizedBox(height: 16),

              ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.neutral),
                      )
                    : Text(widget.initialAddress != null ? 'PERBARUI ALAMAT' : 'SIMPAN ALAMAT'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
