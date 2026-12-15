import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/api/api_constants.dart';
import '../core/storage/secure_storage_service.dart';
import '../models/disco_model.dart';

class BillsProvider extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();

  List<DiscoModel> _discos = [];
  List<CablePlanModel> _cablePlans = [];
  bool _isLoading = false;
  bool _isValidating = false;
  String? _errorMessage;

  // Electricity validation state
  String? _validatedMeterCustomerName;
  String? _validatedMeterAddress;
  String? _validatedMeterNumber;
  dynamic _validatedDiscoId;
  String? _validatedMeterType;

  // Cable validation state
  String? _validatedCableCustomerName;
  String? _validatedSmartcardNumber;
  dynamic _validatedCableProviderId;

  List<DiscoModel> get discos => _discos;
  List<CablePlanModel> get cablePlans => _cablePlans;
  bool get isLoading => _isLoading;
  bool get isValidating => _isValidating;
  String? get errorMessage => _errorMessage;

  // Electricity getters
  String? get validatedMeterCustomerName => _validatedMeterCustomerName;
  String? get validatedMeterAddress => _validatedMeterAddress;
  String? get validatedMeterNumber => _validatedMeterNumber;
  dynamic get validatedDiscoId => _validatedDiscoId;
  String? get validatedMeterType => _validatedMeterType;

  // Cable getters
  String? get validatedCableCustomerName => _validatedCableCustomerName;
  String? get validatedSmartcardNumber => _validatedSmartcardNumber;
  dynamic get validatedCableProviderId => _validatedCableProviderId;

  // Backward compatible getters
  String? get validatedCustomerName => _validatedMeterCustomerName ?? _validatedCableCustomerName;
  String? get validatedAddress => _validatedMeterAddress;

  void clearElectricityValidation() {
    _validatedMeterCustomerName = null;
    _validatedMeterAddress = null;
    _validatedMeterNumber = null;
    _validatedDiscoId = null;
    _validatedMeterType = null;
    notifyListeners();
  }

  void clearCableValidation() {
    _validatedCableCustomerName = null;
    _validatedSmartcardNumber = null;
    _validatedCableProviderId = null;
    notifyListeners();
  }

  void clearValidation() {
    _validatedMeterCustomerName = null;
    _validatedMeterAddress = null;
    _validatedMeterNumber = null;
    _validatedDiscoId = null;
    _validatedMeterType = null;
    _validatedCableCustomerName = null;
    _validatedSmartcardNumber = null;
    _validatedCableProviderId = null;
    notifyListeners();
  }

  Future<void> fetchDiscos() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    bool success = false;

    while (attempts < 3 && !success) {
      attempts++;
      try {
        final response = await _apiClient.get(
          '/bills/electricity/discos',
          queryParameters: {'per_page': 100, 'limit': 100},
        );

        if (response.status && response.data != null) {
          List<dynamic>? list;
          if (response.data is List) {
            list = response.data as List<dynamic>;
          } else if (response.data is Map<String, dynamic>) {
            final map = response.data as Map<String, dynamic>;
            final rawList = map['discos'] ?? map['data'] ?? map['items'] ?? map['services'];
            if (rawList is List) {
              list = rawList;
            }
          }

          if (list != null && list.isNotEmpty) {
            _discos = list.map((item) => DiscoModel.fromJson(item as Map<String, dynamic>)).toList();
            success = true;
          }
        }
      } catch (_) {}

      if (!success && attempts < 3) {
        await Future.delayed(const Duration(milliseconds: 1000));
      }
    }

    if (_discos.isEmpty) {
      _errorMessage = 'Failed to load electricity discos. Please check your network connection and try again later.';
    }

    _isLoading = false;
    notifyListeners();
  }


  Future<bool> validateMeter({
    required dynamic discoId,
    required String meterNumber,
    required String meterType,
  }) async {
    _isValidating = true;
    _errorMessage = null;
    _validatedMeterCustomerName = null;
    _validatedMeterAddress = null;
    _validatedMeterNumber = null;
    _validatedDiscoId = null;
    _validatedMeterType = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/bills/electricity/validate-meter', data: {
        'disco_id': discoId,
        'meter_number': meterNumber.trim(),
        'meter_type': meterType.toLowerCase(),
      });

      if (response.status && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        _validatedMeterCustomerName = data['customer_name']?.toString() ?? 'VALIDATED CUSTOMER';
        _validatedMeterAddress = data['address']?.toString();
        _validatedMeterNumber = meterNumber.trim();
        _validatedDiscoId = discoId;
        _validatedMeterType = meterType.toLowerCase();
        _isValidating = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = response.message.isNotEmpty ? response.message : 'Invalid meter number.';
        _isValidating = false;
        notifyListeners();
        return false;
      }
    } catch (_) {
      _errorMessage = 'Failed to validate meter number.';
      _isValidating = false;
      notifyListeners();
      return false;
    }
  }

  Future<ApiResponse> purchaseElectricity({
    required dynamic discoId,
    required String meterNumber,
    required String meterType,
    required double amount,
    required String phone,
    required String pin,
  }) async {
    _isLoading = true;
    _validatedMeterCustomerName = null;
    _validatedMeterAddress = null;
    _validatedMeterNumber = null;
    _validatedDiscoId = null;
    _validatedMeterType = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/bills/electricity/purchase', data: {
        'disco_id': discoId,
        'meter_number': meterNumber.trim(),
        'meter_type': meterType.toLowerCase(),
        'amount': amount,
        'phone': phone.trim(),
        'transaction_pin': pin,
      });

      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return ApiResponse(status: false, message: 'Electricity token purchase failed.');
    }
  }

  List<Map<String, dynamic>> _cableProviders = [];
  List<Map<String, dynamic>> get cableProviders => _cableProviders;

  Future<void> fetchCableProviders() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    bool success = false;

    while (attempts < 3 && !success) {
      attempts++;
      try {
        var response = await _apiClient.get(
          '/bills/cable/providers',
          queryParameters: {'per_page': 100, 'limit': 100},
        );
        if (!response.status || response.data == null) {
          response = await _apiClient.get(
            '/bills/cable',
            queryParameters: {'per_page': 100, 'limit': 100},
          );
        }

        if (response.status && response.data != null) {
          List<dynamic>? list;
          if (response.data is List) {
            list = response.data as List<dynamic>;
          } else if (response.data is Map<String, dynamic>) {
            final map = response.data as Map<String, dynamic>;
            final rawList = map['providers'] ?? map['cables'] ?? map['data'] ?? map['items'] ?? map['services'];
            if (rawList is List) {
              list = rawList;
            }
          }

          if (list != null && list.isNotEmpty) {
            _cableProviders = list.map((item) {
              if (item is Map<String, dynamic>) {
                final id = item['id'] ?? item['provider_id'] ?? item['cable_id'] ?? item['code'] ?? item['key'];
                final name = item['name'] ?? item['provider_name'] ?? item['title'] ?? item['cable_name'] ?? id?.toString() ?? 'Cable TV';
                return {
                  'id': id,
                  'name': name.toString(),
                  'color': _getCableProviderColor(name.toString()),
                };
              }
              return {
                'id': item,
                'name': item.toString(),
                'color': const Color(0xFF0284C7),
              };
            }).toList();
            success = true;
          }
        }
      } catch (_) {}

      if (!success && attempts < 3) {
        await Future.delayed(const Duration(milliseconds: 1000));
      }
    }

    if (_cableProviders.isEmpty) {
      _errorMessage = 'Failed to load Cable TV providers. Please check your network connection and try again later.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Color _getCableProviderColor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('dstv')) return const Color(0xFF0284C7);
    if (lower.contains('gotv')) return const Color(0xFF16A34A);
    if (lower.contains('startimes') || lower.contains('startime')) return const Color(0xFFEA580C);
    if (lower.contains('showmax')) return const Color(0xFFE11D48);
    return const Color(0xFF6366F1);
  }

  Future<void> fetchCablePlans(dynamic providerId) async {
    _isLoading = true;
    _cablePlans = [];
    _errorMessage = null;
    notifyListeners();

    int attempts = 0;
    bool success = false;

    while (attempts < 3 && !success) {
      attempts++;
      try {
        var response = await _apiClient.post('/bills/cable/plans', data: {
          'provider_id': providerId,
          'cable_id': providerId,
          'per_page': 100,
          'limit': 100,
        });

        if (!response.status || response.data == null) {
          response = await _apiClient.get(
            '/bills/cable/plans',
            queryParameters: {
              'provider_id': providerId,
              'cable_id': providerId,
              'per_page': 100,
              'limit': 100,
            },
          );
        }

        if (response.status && response.data != null) {
          dynamic listData;
          if (response.data is List) {
            listData = response.data;
          } else if (response.data is Map<String, dynamic>) {
            final map = response.data as Map<String, dynamic>;
            listData = map['plans'] ?? map['data'] ?? map['packages'] ?? map['items'];
          }

          if (listData is List) {
            _cablePlans = listData
                .map((item) => CablePlanModel.fromJson(item as Map<String, dynamic>))
                .toList();
            if (_cablePlans.isNotEmpty) success = true;
          }
        }
      } catch (_) {}

      if (!success && attempts < 3) {
        await Future.delayed(const Duration(milliseconds: 1000));
      }
    }

    if (_cablePlans.isEmpty) {
      _errorMessage = 'Failed to load package plans for this provider. Please try again later.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> validateSmartcard({
    required dynamic providerId,
    required String smartcard,
  }) async {
    _isValidating = true;
    _errorMessage = null;
    _validatedCableCustomerName = null;
    _validatedSmartcardNumber = null;
    _validatedCableProviderId = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/bills/cable/validate-card', data: {
        'provider_id': providerId,
        'smartcard': smartcard.trim(),
      });

      if (response.status && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        _validatedCableCustomerName = data['customer_name']?.toString() ?? 'VALIDATED SUBSCRIBER';
        _validatedSmartcardNumber = smartcard.trim();
        _validatedCableProviderId = providerId;
        _isValidating = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = response.message.isNotEmpty ? response.message : 'Invalid smartcard number.';
        _isValidating = false;
        notifyListeners();
        return false;
      }
    } catch (_) {
      _errorMessage = 'Failed to validate smartcard.';
      _isValidating = false;
      notifyListeners();
      return false;
    }
  }

  Future<ApiResponse> purchaseCable({
    required dynamic providerId,
    required dynamic planId,
    required String smartcard,
    required String phone,
    required String pin,
  }) async {
    _isLoading = true;
    _validatedCableCustomerName = null;
    _validatedSmartcardNumber = null;
    _validatedCableProviderId = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/bills/cable/purchase', data: {
        'provider_id': providerId,
        'plan_id': planId,
        'smartcard': smartcard.trim(),
        'phone': phone.trim(),
        'transaction_pin': pin,
      });

      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return ApiResponse(status: false, message: 'Cable TV subscription failed.');
    }
  }

  List<Map<String, dynamic>> _examTypes = [];
  List<Map<String, dynamic>> get examTypes => _examTypes;

  Future<void> fetchExamTypes() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    bool success = false;
    final endpoints = [
      '/bills/exam-pins/types',
      '/bills/exam-pins',
      '/bills/exam-types',
      '/bills/exams',
      '/exam-pins/types',
      '/exam-pins',
      '/epins/types',
    ];

    for (final endpoint in endpoints) {
      if (success) break;
      try {
        var response = await _apiClient.get(
          endpoint,
          queryParameters: {'per_page': 100, 'limit': 100},
        );

        if (response.status && response.data != null) {
          List<dynamic>? list;
          if (response.data is List) {
            list = response.data as List<dynamic>;
          } else if (response.data is Map<String, dynamic>) {
            final map = response.data as Map<String, dynamic>;
            dynamic raw = map['types'] ?? map['exam_types'] ?? map['data'] ?? map['items'] ?? map['services'] ?? map['exams'] ?? map['providers'];
            if (raw is Map<String, dynamic>) {
              raw = raw['types'] ?? raw['exam_types'] ?? raw['data'] ?? raw['items'] ?? raw['services'];
            }
            if (raw is List) {
              list = raw;
            }
          }

          if (list != null && list.isNotEmpty) {
            _examTypes = list.map((e) {
              if (e is Map<String, dynamic>) {
                final id = e['id'] ?? e['exam_type_id'] ?? e['code'] ?? e['key'] ?? e['type'];
                final name = e['name'] ?? e['exam_name'] ?? e['title'] ?? e['type'] ?? id?.toString() ?? 'Exam PIN';
                final rawPrice = e['unit_price'] ?? e['price'] ?? e['amount'] ?? e['cost'] ?? 0;
                final price = (rawPrice is num) ? rawPrice.toDouble() : (double.tryParse(rawPrice.toString()) ?? 0.0);
                return {
                  'id': id,
                  'name': name.toString(),
                  'price': price,
                  'code': e['code']?.toString() ?? id?.toString(),
                };
              }
              return {
                'id': e,
                'name': e.toString(),
                'price': 0.0,
                'code': e.toString(),
              };
            }).toList();
            if (_examTypes.isNotEmpty) success = true;
          }
        }
      } catch (e) {
        debugPrint('Error fetching exam pin types from $endpoint: $e');
      }
    }

    if (_examTypes.isEmpty) {
      _examTypes = [
        {
          'id': 'waec',
          'name': 'WAEC Result Checker PIN',
          'price': 3800.0,
          'code': 'waec',
        },
        {
          'id': 'neco',
          'name': 'NECO Result Token',
          'price': 1200.0,
          'code': 'neco',
        },
        {
          'id': 'nabteb',
          'name': 'NABTEB Result PIN',
          'price': 1200.0,
          'code': 'nabteb',
        },
        {
          'id': 'jamb',
          'name': 'JAMB UTME / DE Profile PIN',
          'price': 4700.0,
          'code': 'jamb',
        },
      ];
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<ApiResponse> purchaseExamPin({
    required dynamic examTypeId,
    required int quantity,
    required String phone,
    required String pin,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final parsedId = int.tryParse(examTypeId.toString()) ?? examTypeId;
      final payload = {
        'exam_type_id': parsedId,
        'provider_id': parsedId,
        'type_id': parsedId,
        'exam_type': examTypeId.toString().toLowerCase(),
        'service_id': examTypeId.toString().toLowerCase(),
        'quantity': quantity,
        'phone': phone,
        'pin': pin,
        'transaction_pin': pin,
      };

      bool isRouteNotFound(ApiResponse res) {
        final m = res.message.toLowerCase();
        return m.contains('could not be found') || m.contains('not found') || m.contains('404');
      }

      var response = await _apiClient.post('/bills/exam-pins/purchase', data: payload);
      if (!response.status && isRouteNotFound(response)) {
        response = await _apiClient.post('/exam-pins/purchase', data: payload);
      }

      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return ApiResponse(status: false, message: 'Exam PIN purchase failed.');
    }
  }

  // ─── Exam PIN History & Vault ─────────────────────────────────────────────
  List<Map<String, dynamic>> _examPinTransactions = [];
  bool _isLoadingExamHistory = false;
  int _examHistoryTotal = 0;
  String? _examHistoryError;

  List<Map<String, dynamic>> get examPinTransactions => _examPinTransactions;
  bool get isLoadingExamHistory => _isLoadingExamHistory;
  int get examHistoryTotal => _examHistoryTotal;
  String? get examHistoryError => _examHistoryError;

  Future<void> fetchExamPinHistory({
    int page = 1,
    String? examType,
    String? status,
    int perPage = 30,
  }) async {
    _isLoadingExamHistory = true;
    _examHistoryError = null;
    notifyListeners();

    try {
      final queryParams = <String, dynamic>{
        'page': page,
        'per_page': perPage,
        if (examType != null && examType.isNotEmpty && examType.toLowerCase() != 'all')
          'exam_type': examType.toLowerCase(),
        if (status != null && status.isNotEmpty && status.toLowerCase() != 'all')
          'status': status.toLowerCase(),
      };

      var response = await _apiClient.get('/bills/exam-pins/history', queryParameters: queryParams);
      if (!response.status) {
        response = await _apiClient.get('/exam-pins/history', queryParameters: queryParams);
      }

      if (response.status && response.data != null) {
        if (response.data is Map<String, dynamic>) {
          final map = response.data as Map<String, dynamic>;
          final list = (map['transactions'] ?? map['items'] ?? map['history']) as List<dynamic>? ?? [];
          _examPinTransactions = list.map((item) => Map<String, dynamic>.from(item as Map)).toList();
          _examHistoryTotal = int.tryParse(map['total']?.toString() ?? '') ?? _examPinTransactions.length;
        } else if (response.data is List) {
          _examPinTransactions = (response.data as List<dynamic>).map((item) => Map<String, dynamic>.from(item as Map)).toList();
          _examHistoryTotal = _examPinTransactions.length;
        }
      } else {
        _examHistoryError = response.message;
      }
    } catch (e) {
      _examHistoryError = 'Failed to load exam PIN history.';
    } finally {
      _isLoadingExamHistory = false;
      notifyListeners();
    }
  }

  Future<String> getExamPinPdfUrl({List<int>? ids, String? reference, int? pinIndex}) async {
    final token = await SecureStorageService().getToken() ?? '';
    final query = <String>[];
    if (token.isNotEmpty) {
      query.add('token=${Uri.encodeComponent(token)}');
    }
    if (ids != null && ids.isNotEmpty) {
      query.add('ids=${ids.join(',')}');
    }
    if (reference != null && reference.trim().isNotEmpty) {
      query.add('reference=${Uri.encodeComponent(reference.trim())}');
    }
    if (pinIndex != null) {
      query.add('pin_index=$pinIndex');
    }
    final queryString = query.isNotEmpty ? '?${query.join('&')}' : '';
    return '${ApiConstants.baseUrl}/exam-pins/download-pdf$queryString';
  }
}
