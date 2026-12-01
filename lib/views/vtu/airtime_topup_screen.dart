import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import '../../providers/vtu_provider.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_config_provider.dart';
import '../widgets/transaction_pin_modal.dart';

import '../widgets/clay_container.dart';
import '../widgets/clay_button.dart';
import '../widgets/clay_text_field.dart';
import '../transaction_status_screen.dart';

class AirtimeTopupScreen extends StatefulWidget {
  const AirtimeTopupScreen({super.key});

  @override
  State<AirtimeTopupScreen> createState() => _AirtimeTopupScreenState();
}

class _AirtimeTopupScreenState extends State<AirtimeTopupScreen> {
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController();
  final _beneficiaryNameController = TextEditingController();
  final _contactPicker = FlutterNativeContactPicker();
  String _selectedNetwork = 'mtn';
  bool _saveBeneficiary = false;

  final List<Map<String, dynamic>> _networks = [
    {'key': 'mtn', 'name': 'MTN', 'color': const Color(0xFFFACC15)},
    {'key': 'airtel', 'name': 'Airtel', 'color': const Color(0xFFEF4444)},
    {'key': 'glo', 'name': 'Glo', 'color': const Color(0xFF10B981)},
    {'key': 'etisalat', 'name': '9mobile', 'color': const Color(0xFF84CC16)},
  ];

  final List<double> _quickAmounts = [100, 200, 500, 1000, 2000, 5000];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final vtu = Provider.of<VtuProvider>(context, listen: false);
        vtu.clearNetworkLookup();
        vtu.fetchBeneficiaries(service: 'airtime');
      }
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _amountController.dispose();
    _beneficiaryNameController.dispose();
    super.dispose();
  }

  void _onPhoneChanged(String phone) async {
    final vtuProvider = Provider.of<VtuProvider>(context, listen: false);
    final sanitized = AppFormatters.sanitizePhoneNumber(phone);
    if (sanitized != phone && sanitized.length == 11) {
      _phoneController.value = TextEditingValue(
        text: sanitized,
        selection: TextSelection.collapsed(offset: sanitized.length),
      );
    }
    final clean = sanitized.isEmpty ? phone.trim() : sanitized;

    if (clean.length == 11) {
      final detected = await vtuProvider.lookupNetwork(clean);
      if (detected != null && mounted) {
        setState(() {
          _selectedNetwork = detected;
        });
      }
    } else {
      if (vtuProvider.detectedNetwork != null) {
        vtuProvider.clearNetworkLookup();
      }
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _pickContact() async {
    try {
      final contact = await _contactPicker.selectPhoneNumber();
      if (contact == null) return;

      final rawNumber = contact.selectedPhoneNumber ??
          (contact.phoneNumbers?.isNotEmpty == true ? contact.phoneNumbers!.first : null);

      if (rawNumber != null && rawNumber.isNotEmpty) {
        final sanitized = AppFormatters.sanitizePhoneNumber(rawNumber);
        _phoneController.text = sanitized;
        _onPhoneChanged(sanitized);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not access contacts: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _submitOrder() {
    final phone = _phoneController.text.trim();
    final amountText = _amountController.text.trim();
    final amount = double.tryParse(amountText) ?? 0.0;

    if (phone.length != 11) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 11-digit recipient phone number.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }


    if (amount < 50) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimum airtime top-up amount is ₦50.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    final currencySymbol = Provider.of<AppConfigProvider>(context, listen: false).currencySymbol;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TransactionPinModal(
        title: 'Airtime Top Up (${_selectedNetwork.toUpperCase()})',
        amountText: '$currencySymbol${amount.toStringAsFixed(2)} to $phone',
        onPinConfirmed: (pin) => _executeAirtimePurchase(phone, amount, pin),
      ),
    );
  }

  void _executeAirtimePurchase(String phone, double amount, String pin) {
    final saveBeneficiary = _saveBeneficiary;
    final beneficiaryName = _beneficiaryNameController.text.trim();

    _phoneController.clear();
    _amountController.clear();
    _beneficiaryNameController.clear();
    setState(() {
      _saveBeneficiary = false;
    });
    Provider.of<VtuProvider>(context, listen: false).clearNetworkLookup();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionStatusScreen(
          title: '${_selectedNetwork.toUpperCase()} Airtime',
          serviceType: 'Airtime',
          recipient: phone,
          amount: amount,
          action: () => Provider.of<VtuProvider>(context, listen: false).purchaseAirtime(
            network: _selectedNetwork,
            phone: phone,
            amount: amount,
            pin: pin,
            saveBeneficiary: saveBeneficiary,
            beneficiaryName: beneficiaryName,
          ),
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final vtuProvider = Provider.of<VtuProvider>(context);
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleCol = Theme.of(context).colorScheme.onSurface;
    final subCol = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Airtime Top-Up'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select Mobile Network',
                style: TextStyle(color: titleCol, fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),

              // Network Selector 3D Cards Row
              Row(
                children: _networks.map((net) {
                  final isSelected = _selectedNetwork == net['key'];
                  final netColor = net['color'] as Color;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ClayContainer(
                        borderRadius: 16,
                        depth: isSelected ? 12 : 6,
                        isRecessed: isSelected,
                        color: isSelected
                            ? netColor.withValues(alpha: isDark ? 0.25 : 0.15)
                            : (isDark ? const Color(0xFF192234) : Colors.white),
                        borderColor: isSelected ? netColor : null,
                        borderWidth: isSelected ? 2.0 : 0.0,
                        onTap: () {
                          setState(() {
                            _selectedNetwork = net['key'] as String;
                          });
                        },
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: netColor.withValues(alpha: 0.3),
                              child: Text(
                                (net['name'] as String)[0],
                                style: TextStyle(color: netColor, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              net['name'] as String,
                              style: TextStyle(
                                color: isSelected ? netColor : subCol,
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // Phone Number 3D Recessed Input
              Text(
                'Phone Number',
                style: TextStyle(color: titleCol, fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              ClayTextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                maxLength: 14,
                hintText: 'e.g. 08012345678',
                prefixIcon: Icon(Icons.phone_android_rounded, color: subCol),
                onChanged: _onPhoneChanged,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_phoneController.text.trim().length == 11 && vtuProvider.detectedNetwork != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            vtuProvider.detectedNetwork!.toUpperCase(),
                            style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                      ),
                    IconButton(
                      icon: Icon(Icons.contacts_rounded, color: primaryColor, size: 22),
                      tooltip: 'Select from contacts',
                      onPressed: _pickContact,
                    ),
                  ],
                ),
              ),

              // OPay-style Suggestions / Beneficiaries
              Builder(
                builder: (context) {
                  final allBeneficiaries = vtuProvider.getAirtimeBeneficiaries();
                  final query = _phoneController.text.trim();
                  final suggestions = allBeneficiaries.where((b) {
                    if (query.isEmpty) return true;
                    return b.phone.contains(query) ||
                        (b.name != null && b.name!.toLowerCase().contains(query.toLowerCase()));
                  }).take(8).toList();

                  if (suggestions.isEmpty) return const SizedBox.shrink();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 10),
                      Text(
                        'RECENT / BENEFICIARIES',
                        style: TextStyle(
                          color: subCol,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: suggestions.map((b) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () {
                                  _phoneController.text = b.phone;
                                  _onPhoneChanged(b.phone);
                                  if (b.network != null && b.network!.isNotEmpty) {
                                    final netKey = b.network!.toLowerCase();
                                    if (_networks.any((n) => n['key'] == netKey)) {
                                      setState(() {
                                        _selectedNetwork = netKey;
                                      });
                                    }
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF192234) : Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isDark ? const Color(0xFF2E3A52) : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: b.isSaved ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        b.name != null && b.name!.isNotEmpty
                                            ? '${b.name} (${b.phone.length >= 4 ? b.phone.substring(b.phone.length - 4) : b.phone})'
                                            : b.phone,
                                        style: TextStyle(
                                          color: titleCol,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 12),

              // Add to Beneficiary Checkbox
              Row(
                children: [
                  SizedBox(
                    height: 24,
                    width: 24,
                    child: Checkbox(
                      value: _saveBeneficiary,
                      activeColor: primaryColor,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                      onChanged: (val) {
                        setState(() {
                          _saveBeneficiary = val ?? false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _saveBeneficiary = !_saveBeneficiary;
                      });
                    },
                    child: Text(
                      'Add to beneficiary',
                      style: TextStyle(
                        color: isDark ? Colors.white70 : const Color(0xFF334155),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (_saveBeneficiary) ...[
                const SizedBox(height: 8),
                ClayTextField(
                  controller: _beneficiaryNameController,
                  hintText: 'Beneficiary nickname (optional, e.g. Dad, Mom)',
                  prefixIcon: Icon(Icons.bookmark_border_rounded, color: subCol, size: 20),
                ),
              ],
              const SizedBox(height: 24),

              // Amount Chips & Custom Input
              Text(
                'Amount',
                style: TextStyle(color: titleCol, fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _quickAmounts.map((amt) {
                  final amtStr = amt.toInt().toString();
                  final isSelected = _amountController.text == amtStr;

                  return ClayContainer(
                    borderRadius: 14,
                    depth: isSelected ? 8 : 4,
                    isRecessed: isSelected,
                    color: isSelected
                        ? primaryColor
                        : (isDark ? const Color(0xFF192234) : Colors.white),
                    onTap: () {
                      setState(() {
                        _amountController.text = amtStr;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      '₦${AppFormatters.formatInteger(amt)}',
                      style: TextStyle(
                        color: isSelected ? Colors.white : subCol,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              ClayTextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                hintText: 'Or enter custom amount (₦)',
                prefixIcon: const Icon(Icons.payments_outlined, color: Color(0xFF94A3B8)),
              ),
              const SizedBox(height: 36),

              // Submit Button
              ClayButton(
                text: 'Proceed to Top Up',
                icon: Icons.flash_on_rounded,
                isLoading: vtuProvider.isLoading,
                onPressed: vtuProvider.isLoading ? null : _submitOrder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
