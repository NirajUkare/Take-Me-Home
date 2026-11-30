import 'package:flutter/material.dart';
import 'package:manymore/screens/QRCheckinScreen.dart';

class PaymentScreen extends StatefulWidget {
  final double amount;
  final String cycleId;
  final String cycleNumber;

  const PaymentScreen({
    super.key,
    required this.amount,
    required this.cycleId,
    required this.cycleNumber,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String? selectedMethod;

  final List<Map<String, dynamic>> paymentMethods = [
    {"title": "Google Pay", "icon": Icons.account_balance_wallet},
    {"title": "PhonePe", "icon": Icons.phone_android},
    {"title": "Paytm", "icon": Icons.payment},
    {"title": "Credit / Debit Card", "icon": Icons.credit_card},
    {"title": "UPI ID", "icon": Icons.qr_code},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: const Text("Payment"),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Total Amount"),
                  const SizedBox(height: 5),
                  Text(
                    "₹ ${widget.amount.toStringAsFixed(2)}",
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2563EB)),
                  ),
                ],
              ),
            ),

            const Text(
              "Choose Payment Method",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),

            Expanded(
              child: ListView(
                children: paymentMethods
                    .map((method) =>
                        _paymentTile(method["title"], method["icon"]))
                    .toList(),
              ),
            ),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: selectedMethod == null ? null : _handlePayment,
                child: Text(
                  selectedMethod == null
                      ? "Select a Method"
                      : "Pay ₹${widget.amount.toStringAsFixed(2)}",
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _paymentTile(String title, IconData icon) {
    return Card(
      child: RadioListTile(
        value: title,
        groupValue: selectedMethod,
        onChanged: (value) {
          setState(() {
            selectedMethod = value.toString();
          });
        },
        title: Text(title),
        secondary: Icon(icon),
      ),
    );
  }

  void _handlePayment() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SuccessScreen(
          method: selectedMethod!,
          amount: widget.amount,
          cycleId: widget.cycleId,
          cycleNumber: widget.cycleNumber,
        ),
      ),
    );
  }
}

////////////////////////////////////////////////////////////
/// SUCCESS SCREEN
////////////////////////////////////////////////////////////

class SuccessScreen extends StatefulWidget {
  final String method;
  final double amount;
  final String cycleId;
  final String cycleNumber;

  const SuccessScreen({
    super.key,
    required this.method,
    required this.amount,
    required this.cycleId,
    required this.cycleNumber,
  });

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen> {
  @override
  void initState() {
    super.initState();

    Future.delayed(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => QRCodeScreen(
            cycleId: widget.cycleId,
            cycleNumber: widget.cycleNumber,
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.green,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, size: 110, color: Colors.white),
            const SizedBox(height: 20),
            const Text(
              "Payment Successful",
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text("Paid via ${widget.method}",
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 5),
            Text("Amount Paid: ₹${widget.amount}",
                style: const TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}
