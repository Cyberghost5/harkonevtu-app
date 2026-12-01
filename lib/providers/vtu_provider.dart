import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../models/data_plan_model.dart';
import '../models/data_network_model.dart';
import '../models/beneficiary_model.dart';

class VtuProvider extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();

  bool _isLoading = false;
  String? _detectedNetwork;
  List<DataPlanModel> _dataPlans = [];
  List<DataNetworkModel> _dataNetworks = [];
  List<BeneficiaryModel> _beneficiaries = [];
  String? _errorMessage;

  bool get isLoading => _isLoading;
  String? get detectedNetwork => _detectedNetwork;
  List<DataPlanModel> get dataPlans => _dataPlans;
  List<DataNetworkModel> get dataNetworks => _dataNetworks;
  List<BeneficiaryModel> get beneficiaries => _beneficiaries;
  String? get errorMessage => _errorMessage;

  List<BeneficiaryModel> getAirtimeBeneficiaries() {
    return _beneficiaries
        .where((b) => b.serviceType == 'airtime' || b.serviceType == 'all' || b.serviceType == null)
        .toList();
  }

  List<BeneficiaryModel> getDataBeneficiaries() {
    return _beneficiaries
        .where((b) => b.serviceType == 'data' || b.serviceType == 'all' || b.serviceType == null)
        .toList();
  }

  Future<void> fetchBeneficiaries({String? service}) async {
    try {
      final response = await _apiClient.get(
        '/beneficiaries',
        queryParameters: service != null ? {'service': service} : null,
      );
      if (response.status && response.data != null) {
        dynamic rawList;
        if (response.data is Map<String, dynamic>) {
          final map = response.data as Map<String, dynamic>;
          rawList = map['data'];
        } else if (response.data is List) {
          rawList = response.data;
        }

        if (rawList is List) {
          _beneficiaries = rawList
              .map((item) => BeneficiaryModel.fromJson(item as Map<String, dynamic>))
              .toList();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  Future<void> fetchDataNetworks() async {
    try {
      final response = await _apiClient.get('/data/networks');
      if (response.status && response.data != null) {
        dynamic networksRaw;
        if (response.data is Map<String, dynamic>) {
          final map = response.data as Map<String, dynamic>;
          if (map['data'] != null && map['data'] is Map<String, dynamic>) {
            networksRaw = (map['data'] as Map<String, dynamic>)['networks'];
          } else {
            networksRaw = map['networks'];
          }
        } else if (response.data is List) {
          networksRaw = response.data;
        }

        if (networksRaw is List) {
          _dataNetworks = networksRaw
              .map((item) => DataNetworkModel.fromJson(item as Map<String, dynamic>))
              .toList();
          notifyListeners();
        }
      }
    } catch (_) {}
  }

  List<DataTypeModel> getDataTypesForNetwork(String networkKey) {
    final net = _dataNetworks.firstWhere(
      (n) => n.networkKey.toLowerCase() == networkKey.toLowerCase(),
      orElse: () => DataNetworkModel(id: 0, name: '', networkKey: '', availableDataTypes: []),
    );
    return net.availableDataTypes;
  }


  void clearNetworkLookup() {
    _detectedNetwork = null;
    notifyListeners();
  }

  Future<String?> lookupNetwork(String phone) async {
    final clean = phone.trim();
    if (clean.length != 11) {
      _detectedNetwork = null;
      notifyListeners();
      return null;
    }

    try {
      final response = await _apiClient.post('/airtime/network-lookup', data: {'phone': clean});
      if (response.status && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        _detectedNetwork = data['network_key']?.toString();
        notifyListeners();
        return _detectedNetwork;
      }
    } catch (_) {}
    _detectedNetwork = null;
    notifyListeners();
    return null;
  }

  Future<ApiResponse> purchaseAirtime({
    required String network,
    required String phone,
    required double amount,
    required String pin,
    bool saveBeneficiary = false,
    String? beneficiaryName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/airtime/purchase', data: {
        'network': network.toLowerCase(),
        'phone': phone,
        'amount': amount,
        'airtime_type': 'VTU',
        'transaction_pin': pin,
        if (saveBeneficiary) 'save_beneficiary': true,
        if (beneficiaryName != null && beneficiaryName.trim().isNotEmpty)
          'beneficiary_name': beneficiaryName.trim(),
      });

      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return ApiResponse(status: false, message: 'Airtime purchase failed.');
    }
  }

  Future<void> fetchDataPlans(String networkKey) async {
    _isLoading = true;
    _errorMessage = null;
    _dataPlans = [];
    notifyListeners();

    try {
      var response = await _apiClient.post('/data/plans', data: {
        'network': networkKey.toLowerCase(),
        'per_page': 100,
        'limit': 100,
      });
      if (!response.status || response.data == null) {
        response = await _apiClient.get('/data/plans', queryParameters: {
          'network': networkKey.toLowerCase(),
          'per_page': 100,
          'limit': 100,
        });
      }

      if (response.status && response.data != null) {
        dynamic listData;
        if (response.data is List) {
          listData = response.data;
        } else if (response.data is Map<String, dynamic>) {
          final map = response.data as Map<String, dynamic>;
          listData = map['plans'] ?? map['data'] ?? map['data_plans'] ?? map['items'];
        }

        if (listData is List) {
          _dataPlans = listData
              .map((item) => DataPlanModel.fromJson(item as Map<String, dynamic>))
              .toList();
        }
      }
    } catch (e) {
      _errorMessage = 'Failed to fetch data plans.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ApiResponse> purchaseData({
    required int planId,
    required String phone,
    required String pin,
    bool saveBeneficiary = false,
    String? beneficiaryName,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _apiClient.post('/data/purchase', data: {
        'plan_id': planId,
        'phone': phone,
        'transaction_pin': pin,
        if (saveBeneficiary) 'save_beneficiary': true,
        if (beneficiaryName != null && beneficiaryName.trim().isNotEmpty)
          'beneficiary_name': beneficiaryName.trim(),
      });

      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      return ApiResponse(status: false, message: 'Data purchase failed.');
    }
  }
}
