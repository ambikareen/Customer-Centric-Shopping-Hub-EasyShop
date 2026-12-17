import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:flutter_barcode_scanner/flutter_barcode_scanner.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'order_history_screen.dart';

class PaymentScreen extends StatefulWidget {
  final int orderId;
  final double totalAmount;
  final String purchaseType;

  const PaymentScreen({
    Key? key,
    required this.orderId,
    required this.totalAmount,
    required this.purchaseType,
  }) : super(key: key);

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool isLoading = false;
  String? scannedQrData;
  late Razorpay _razorpay;
  String? razorpayOrderId;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    print('PaymentScreen init: orderId=${widget.orderId}, purchaseType=${widget.purchaseType}, totalAmount=${widget.totalAmount}');

    // Validate orderId
    if (widget.orderId <= 0) {
      _showErrorSnackBar("Invalid order ID. Please try again.");
      return;
    }

    if (widget.purchaseType == 'shop') {
      _initiateQrScan();
    } else {
      _processPayment();
    }
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _initiateQrScan() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');

      if (baseUrl == null) {
        _showErrorSnackBar("Session expired. Please log in again.");
        return;
      }

      baseUrl = baseUrl.replaceAll(RegExp(r'[/\\]+$'), '');
      final qrScanUrl = '$baseUrl/initiate_qr_scan';

      setState(() => isLoading = true);

      final requestBody = {"order_id": widget.orderId};
      print('Initiate QR scan request: $requestBody');

      final response = await http.post(
        Uri.parse(qrScanUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      );

      print('Initiate QR scan response: ${response.body}');

      setState(() => isLoading = false);

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        if (data['status'] == 'success') {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Scan Shop QR Code'),
              content: Text(data['message'] ?? 'Please scan the shop QR code to proceed with payment.'),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _scanQrCode();
                  },
                  child: const Text('Start Scanning'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          );
        } else {
          _showErrorSnackBar(data['message'] ?? 'Failed to initiate QR scan.');
        }
      } else {
        _showErrorSnackBar('Failed to connect to server: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showErrorSnackBar('Error initiating QR scan: $e');
    }
  }

  Future<void> _scanQrCode() async {
    try {
      final qrCode = await FlutterBarcodeScanner.scanBarcode(
        '#FF6666',
        'Cancel',
        true,
        ScanMode.QR,
      );

      if (qrCode == '-1') {
        _showErrorSnackBar('QR scan cancelled.');
        return;
      }

      setState(() {
        scannedQrData = qrCode;
      });

      print('Scanned QR code: $scannedQrData');

      _processPayment();
    } on PlatformException {
      _showErrorSnackBar('Failed to get camera permission or device error.');
    } catch (e) {
      _showErrorSnackBar('Error scanning QR code: $e');
    }
  }

  Future<void> _processPayment() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');

      if (baseUrl == null) {
        _showErrorSnackBar('Session expired. Please log in again.');
        return;
      }

      baseUrl = baseUrl.replaceAll(RegExp(r'[/\\]+$'), '');
      final placeOrderUrl = '$baseUrl/place_order';

      setState(() => isLoading = true);

      final requestBody = {
        'order_id': widget.orderId,
        'purchase_type': widget.purchaseType,
        'qr_data': scannedQrData,
      };
      print('Place order request: $requestBody');

      final response = await http.post(
        Uri.parse(placeOrderUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      );

      print('Place order response: ${response.body}');

      setState(() => isLoading = false);

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        if (data['status'] == 'success') {
          razorpayOrderId = data['razorpay_order_id'];
          _openRazorpayCheckout(
            data['key_id'],
            data['amount'],
            data['razorpay_order_id'],
            widget.orderId.toString(),
          );
        } else if (data['status'] == 'qr_required') {
          setState(() => scannedQrData = null);
          _initiateQrScan();
        } else {
          _showErrorSnackBar(data['message'] ?? 'Failed to process payment.', retryQr: data['message'].contains('QR code'));
        }
      } else {
        _showErrorSnackBar('Failed to connect to server: ${response.statusCode}');
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showErrorSnackBar('Error processing payment: $e');
    }
  }

  void _openRazorpayCheckout(String keyId, double amount, String orderId, String receipt) {
    var options = {
      'key': keyId,
      'amount': (amount * 100).toInt(),
      'name': 'Your Shop',
      'order_id': orderId,
      'description': 'Payment for order #$receipt',
      'timeout': 300,
      'prefill': {
        'contact': '',
        'email': '',
      },
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      _showErrorSnackBar('Error opening payment gateway: $e');
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');

      if (baseUrl == null) {
        _showErrorSnackBar('Session expired. Please log in again.');
        return;
      }

      baseUrl = baseUrl.replaceAll(RegExp(r'[/\\]+$'), '');
      final verifyUrl = '$baseUrl/verify_payment';

      setState(() => isLoading = true);

      final requestBody = {
        'razorpay_payment_id': response.paymentId,
        'razorpay_order_id': response.orderId,
        'razorpay_signature': response.signature,
        'order_id': widget.orderId,
      };
      print('Verify payment request: $requestBody');

      final verifyResponse = await http.post(
        Uri.parse(verifyUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      );

      print('Verify payment response: ${verifyResponse.body}');

      setState(() => isLoading = false);

      if (verifyResponse.statusCode == 200) {
        var data = json.decode(verifyResponse.body);
        if (data['status'] == 'success') {
          _showSuccessDialog();
        } else {
          _showErrorSnackBar(data['message'] ?? 'Payment verification failed.');
        }
      } else {
        _showErrorSnackBar('Failed to verify payment: ${verifyResponse.statusCode}');
      }
    } catch (e) {
      setState(() => isLoading = false);
      _showErrorSnackBar('Error verifying payment: $e');
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _showErrorSnackBar('Payment failed: ${response.message ?? 'Unknown error'}');
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _showErrorSnackBar('External wallet selected: ${response.walletName}');
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Payment Successful'),
        content: const Text('Your payment has been processed successfully.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context, true); // Return to CartScreen with success
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showErrorSnackBar(String message, {bool retryQr = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 5),
        action: retryQr
            ? SnackBarAction(
          label: 'Retry Scan',
          onPressed: _scanQrCode,
        )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #${widget.orderId}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Amount to pay:'),
                          Text(
                            '₹${widget.totalAmount.toStringAsFixed(2)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Payment type:'),
                          Text(
                            widget.purchaseType == 'shop' ? 'In-Shop Purchase' : 'Online Order',
                            style: TextStyle(
                              color: widget.purchaseType == 'shop' ? Colors.green : Colors.blue,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      if (scannedQrData != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.qr_code, color: Colors.green),
                              SizedBox(width: 8),
                              Text(
                                'QR Code Verified',
                                style: TextStyle(color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (widget.purchaseType == 'shop' && scannedQrData == null)
                ElevatedButton.icon(
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan Shop QR Code'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: _scanQrCode,
                ),
              if (widget.purchaseType == 'online' || scannedQrData != null) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.payment),
                  label: const Text('Proceed to Payment'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: _processPayment,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}