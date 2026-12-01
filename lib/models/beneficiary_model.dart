class BeneficiaryModel {
  final int? id;
  final String phone;
  final String? name;
  final String? network;
  final String? serviceType;
  final bool isSaved;
  final String? lastUsed;

  BeneficiaryModel({
    this.id,
    required this.phone,
    this.name,
    this.network,
    this.serviceType,
    this.isSaved = true,
    this.lastUsed,
  });

  factory BeneficiaryModel.fromJson(Map<String, dynamic> json) {
    return BeneficiaryModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? ''),
      phone: json['phone']?.toString() ?? json['recipient']?.toString() ?? '',
      name: json['name']?.toString(),
      network: json['network']?.toString() ?? json['provider']?.toString(),
      serviceType: json['service_type']?.toString(),
      isSaved: json['is_saved'] == true || json['is_saved'] == 1,
      lastUsed: json['last_used']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'phone': phone,
      if (name != null) 'name': name,
      if (network != null) 'network': network,
      if (serviceType != null) 'service_type': serviceType,
      'is_saved': isSaved,
      if (lastUsed != null) 'last_used': lastUsed,
    };
  }
}
