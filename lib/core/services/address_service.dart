import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import 'api_service.dart';

class IndonesianRegion {
  final String id;
  final String name;

  const IndonesianRegion({required this.id, required this.name});

  factory IndonesianRegion.fromJson(Map<String, dynamic> json) {
    return IndonesianRegion(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
    );
  }
}

class AddressService {
  // In-memory cache for provinces, regencies, and districts
  static List<IndonesianRegion>? _cachedProvinces;
  static final Map<String, List<IndonesianRegion>> _cachedRegencies = {};
  static final Map<String, List<IndonesianRegion>> _cachedDistricts = {};

  /// 1. Fetch Provinces from Emsifa Public API
  static Future<List<IndonesianRegion>> getProvinces() async {
    if (_cachedProvinces != null && _cachedProvinces!.isNotEmpty) {
      return _cachedProvinces!;
    }

    try {
      final response = await http
          .get(Uri.parse(ApiConstants.emsifaProvinces))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List;
        _cachedProvinces = list
            .map((e) => IndonesianRegion.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        return _cachedProvinces!;
      }
    } catch (_) {
      // Fallback curated provinces if network drops or offline
    }

    return _fallbackProvinces;
  }

  /// 2. Fetch Regencies/Cities by Province ID
  static Future<List<IndonesianRegion>> getRegencies(String provinceId) async {
    if (_cachedRegencies.containsKey(provinceId)) {
      return _cachedRegencies[provinceId]!;
    }

    try {
      final url = ApiConstants.emsifaRegencies(provinceId);
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List;
        final regencies = list
            .map((e) => IndonesianRegion.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _cachedRegencies[provinceId] = regencies;
        return regencies;
      }
    } catch (_) {
      // Fallback
    }

    return _fallbackRegencies(provinceId);
  }

  /// 3. Fetch Districts by Regency ID
  static Future<List<IndonesianRegion>> getDistricts(String regencyId) async {
    if (_cachedDistricts.containsKey(regencyId)) {
      return _cachedDistricts[regencyId]!;
    }

    try {
      final url = ApiConstants.emsifaDistricts(regencyId);
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List;
        final districts = list
            .map((e) => IndonesianRegion.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _cachedDistricts[regencyId] = districts;
        return districts;
      }
    } catch (_) {
      // Fallback
    }

    return _fallbackDistricts(regencyId);
  }

  /// 4. Fetch User Addresses from Backend
  static Future<List<Map<String, dynamic>>> getUserAddresses() async {
    final res = await ApiService.get(ApiConstants.userAddresses) as Map<String, dynamic>?;
    if (res != null && res['addresses'] != null) {
      return (res['addresses'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  /// 5. Save New Address to Backend
  static Future<Map<String, dynamic>> addAddress({
    required String recipientName,
    required String phone,
    required String provinceId,
    required String provinceName,
    required String regencyId,
    required String regencyName,
    required String districtId,
    required String districtName,
    required String streetAddress,
    required String postalCode,
    bool isPrimary = false,
  }) async {
    final body = {
      'recipientName': recipientName.trim(),
      'phone': phone.trim(),
      'provinceId': provinceId,
      'provinceName': provinceName,
      'regencyId': regencyId,
      'regencyName': regencyName,
      'districtId': districtId,
      'districtName': districtName,
      'streetAddress': streetAddress.trim(),
      'postalCode': postalCode.trim(),
      'isPrimary': isPrimary,
    };

    final res = await ApiService.post(ApiConstants.userAddresses, body: body)
        as Map<String, dynamic>;
    return Map<String, dynamic>.from(res['address'] as Map);
  }

  /// 5b. Update Existing Address (FR-64)
  static Future<Map<String, dynamic>> updateAddress({
    required String addressId,
    required String recipientName,
    required String phone,
    required String provinceId,
    required String provinceName,
    required String regencyId,
    required String regencyName,
    required String districtId,
    required String districtName,
    required String streetAddress,
    required String postalCode,
    bool isPrimary = false,
  }) async {
    final body = {
      'recipientName': recipientName.trim(),
      'phone': phone.trim(),
      'provinceId': provinceId,
      'provinceName': provinceName,
      'regencyId': regencyId,
      'regencyName': regencyName,
      'districtId': districtId,
      'districtName': districtName,
      'streetAddress': streetAddress.trim(),
      'postalCode': postalCode.trim(),
      'isPrimary': isPrimary,
    };

    final res = await ApiService.put('${ApiConstants.userAddresses}/$addressId', body: body)
        as Map<String, dynamic>;
    return Map<String, dynamic>.from(res['address'] as Map);
  }

  /// 6. Set Primary Address
  static Future<void> setPrimaryAddress(String addressId) async {
    await ApiService.put('${ApiConstants.userAddresses}/$addressId/primary');
  }

  /// 7. Delete Address
  static Future<void> deleteAddress(String addressId) async {
    await ApiService.delete('${ApiConstants.userAddresses}/$addressId');
  }

  // --- Curated Fallbacks if remote offline ---
  static final List<IndonesianRegion> _fallbackProvinces = [
    const IndonesianRegion(id: '31', name: 'DKI JAKARTA'),
    const IndonesianRegion(id: '32', name: 'JAWA BARAT'),
    const IndonesianRegion(id: '33', name: 'JAWA TENGAH'),
    const IndonesianRegion(id: '34', name: 'DAERAH ISTIMEWA YOGYAKARTA'),
    const IndonesianRegion(id: '35', name: 'JAWA TIMUR'),
    const IndonesianRegion(id: '36', name: 'BANTEN'),
    const IndonesianRegion(id: '51', name: 'BALI'),
    const IndonesianRegion(id: '12', name: 'SUMATERA UTARA'),
  ];

  static List<IndonesianRegion> _fallbackRegencies(String provinceId) {
    if (provinceId == '31') {
      return [
        const IndonesianRegion(id: '3171', name: 'KOTA ADM. JAKARTA PUSAT'),
        const IndonesianRegion(id: '3172', name: 'KOTA ADM. JAKARTA UTARA'),
        const IndonesianRegion(id: '3173', name: 'KOTA ADM. JAKARTA BARAT'),
        const IndonesianRegion(id: '3174', name: 'KOTA ADM. JAKARTA SELATAN'),
        const IndonesianRegion(id: '3175', name: 'KOTA ADM. JAKARTA TIMUR'),
      ];
    }
    return [
      IndonesianRegion(id: '${provinceId}01', name: 'KOTA PUSAT'),
      IndonesianRegion(id: '${provinceId}02', name: 'KABUPATEN UTARA'),
    ];
  }

  static List<IndonesianRegion> _fallbackDistricts(String regencyId) {
    if (regencyId == '3174') {
      return [
        const IndonesianRegion(id: '317401', name: 'TEBET'),
        const IndonesianRegion(id: '317402', name: 'SETIABUDI'),
        const IndonesianRegion(id: '317403', name: 'MAMPANG PRAPATAN'),
        const IndonesianRegion(id: '317404', name: 'PASAR MINGGU'),
        const IndonesianRegion(id: '317405', name: 'KEBAYORAN LAMA'),
        const IndonesianRegion(id: '317406', name: 'KEBAYORAN BARU'),
        const IndonesianRegion(id: '317407', name: 'CILANDAK'),
      ];
    }
    return [
      IndonesianRegion(id: '${regencyId}01', name: 'KECAMATAN PUSAT'),
      IndonesianRegion(id: '${regencyId}02', name: 'KECAMATAN SELATAN'),
    ];
  }
}
