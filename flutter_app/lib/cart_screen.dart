import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_barcode_scanner/flutter_barcode_scanner.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'dart:convert';

class CartScreen extends StatefulWidget {
  const CartScreen({Key? key}) : super(key: key);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? cartData;
  bool isLoading = true;
  late Razorpay _razorpay;
  String? scannedQrCode;
  String? razorpayOrderId;
  String? purchaseType;
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    fetchCartItems();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    // Setup animations
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _razorpay.clear();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> fetchCartItems() async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (url == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Session expired. Please login again.")),
      );
      return;
    }

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final fetchUrl = '$url/get_current_cart?user_id=$userId';
    print('Fetching cart: $fetchUrl');

    try {
      final response = await http.get(Uri.parse(fetchUrl));
      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        setState(() {
          if (data['exists']) {
            cartData = data;
          } else {
            cartData = null;
          }
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to load cart: ${response.statusCode}")),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error fetching cart: $e")),
      );
    }
  }

  Future<void> updateQuantity(int detailId, int newQuantity) async {
    if (newQuantity < 1) return;

    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Session expired. Please login again.")),
      );
      return;
    }

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final updateUrl = '$url/update_quantity';
    final requestBody = json.encode({"detail_id": detailId, "quantity": newQuantity});
    print('Updating quantity: $updateUrl, Body: $requestBody');

    try {
      final response = await http.post(
        Uri.parse(updateUrl),
        headers: {'Content-Type': 'application/json'},
        body: requestBody,
      );

      if (response.statusCode == 200) {
        await fetchCartItems();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to update quantity"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error updating quantity: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> deleteCartItem(int detailId, String productName) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Session expired. Please login again.")),
      );
      return;
    }

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final deleteUrl = '$url/delete_cart_item';
    final requestBody = json.encode({"detail_id": detailId});
    print('Deleting item: $deleteUrl, Body: $requestBody');

    try {
      final response = await http.post(
        Uri.parse(deleteUrl),
        headers: {'Content-Type': 'application/json'},
        body: requestBody,
      );

      if (response.statusCode == 200) {
        await fetchCartItems();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("$productName removed from cart"),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      } else {
        final errorData = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to remove item: ${errorData['error'] ?? 'Unknown error'}"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error removing item: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Future<void> showPurchaseTypeDialog() async {
    if (cartData == null) return;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Select Purchase Type",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),
              const Text(
                "Please select how you wish to receive your purchase:",
                style: TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: _buildPurchaseOption(
                      icon: Icons.storefront,
                      title: "Shop Purchase",
                      color: Theme.of(context).primaryColor,
                      onTap: () {
                        Navigator.pop(context);
                        setState(() {
                          purchaseType = "shop";
                        });
                        initiatePayment("shop");
                      },
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildPurchaseOption(
                      icon: Icons.delivery_dining,
                      title: "Online Purchase",
                      color: Colors.green,
                      onTap: () {
                        Navigator.pop(context);
                        setState(() {
                          purchaseType = "online";
                        });
                        initiatePayment("online");
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPurchaseOption({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 36, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> initiatePayment(String purchaseType) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null || cartData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Session expired or no cart data"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final placeOrderUrl = '$url/place_order';
    final requestBody = json.encode({
      'order_id': cartData?['order_id'],
      'purchase_type': purchaseType
    });
    print('Initiating payment: $placeOrderUrl, Body: $requestBody');

    try {
      final response = await http.post(
        Uri.parse(placeOrderUrl),
        headers: {'Content-Type': 'application/json'},
        body: requestBody,
      );

      setState(() {
        isLoading = false;
      });

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        razorpayOrderId = data['razorpay_order_id'];

        if (purchaseType == "shop") {
          // Show QR scanner
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => QRScannerScreen(
                onQrScanned: (qrCode) => verifyQrCode(qrCode, data),
              ),
            ),
          );
        } else {
          // Proceed with Razorpay payment directly
          openRazorpayCheckout(data);
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to initiate payment: ${response.statusCode}"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error initiating payment: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Future<void> verifyQrCode(String qrCode, Map<String, dynamic> paymentData) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (url == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Session expired. Please login again."),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final verifyQrUrl = '$url/verify_qr_code';
    final requestBody = json.encode({
      'order_id': cartData?['order_id'],
      'scanned_qr': qrCode,
      'user_id': userId // Added for optional authentication
    });

    try {
      final response = await http.post(
        Uri.parse(verifyQrUrl),
        headers: {'Content-Type': 'application/json'},
        body: requestBody,
      );

      setState(() {
        isLoading = false;
      });

      if (response.statusCode == 200) {
        // QR code verified, proceed with Razorpay payment
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("QR Code verified successfully!"),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        openRazorpayCheckout(paymentData);
      } else {
        final errorData = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("QR verification failed: ${errorData['error'] ?? 'Unknown error'}"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error verifying QR code: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void openRazorpayCheckout(Map<String, dynamic> data) {
    // Parse amount safely
    double amount;
    if (data['amount'] is String) {
      amount = double.parse(data['amount']);
    } else if (data['amount'] is num) {
      amount = (data['amount'] as num).toDouble();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Invalid amount format"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    var options = {
      'key': data['key'],
      'amount': (amount * 100).toInt(), // Convert to paise
      'currency': data['currency'],
      'order_id': data['razorpay_order_id'],
      'name': data['shop_name'],
      'description': 'Payment for order ${cartData?['order_id'].toString()}',
      'prefill': {
        'contact': '1234567890', // Replace with actual user phone if available
        'email': 'user@example.com' // Replace with actual user email if available
      },
      'notes': {
        'order_id': cartData?['order_id'].toString(),
        'purchase_type': purchaseType
      }
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error opening Razorpay: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Session expired. Please login again."),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    url = url.replaceAll(RegExp(r'[/\\]+$'), '');
    final verifyPaymentUrl = '$url/verify_payment';
    final requestBody = json.encode({
      'order_id': cartData?['order_id'],
      'razorpay_payment_id': response.paymentId,
      'razorpay_order_id': response.orderId,
      'razorpay_signature': response.signature
    });

    try {
      final response = await http.post(
        Uri.parse(verifyPaymentUrl),
        headers: {'Content-Type': 'application/json'},
        body: requestBody,
      );

      setState(() {
        isLoading = false;
      });

      if (response.statusCode == 200) {
        await fetchCartItems();

        // Show success dialog instead of a simple snackbar
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Column(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: Colors.green,
                  size: 60,
                ),
                const SizedBox(height: 15),
                const Text(
                  "Order Placed Successfully",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            content: const Text(
              "Thank you for your purchase! Your order has been placed successfully.",
              style: TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  "Done",
                  style: TextStyle(fontSize: 16),
                ),
              ),
            ],
            actionsAlignment: MainAxisAlignment.center,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Payment verification failed: ${response.statusCode}"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error verifying payment: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Payment failed: ${response.message}"),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("External Wallet: ${response.walletName}"),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<bool?> _confirmRemoveItem(String productName) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "Remove Item",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Text(
          "Are you sure you want to remove $productName from the cart?",
          style: const TextStyle(fontSize: 16),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel", style: TextStyle(fontSize: 16)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Remove", style: TextStyle(fontSize: 16, color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final baseFontSize = screenWidth * 0.045;
    final basePadding = screenWidth * 0.03;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scaffold(
          appBar: AppBar(
            title: Text(
              cartData?['shop_name'] ?? "Cart",
              style: TextStyle(
                fontSize: baseFontSize * 1.2,
                fontWeight: FontWeight.w600,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(15)),
            ),
          ),
          body: Stack(
            children: [
              SafeArea(
                child: isLoading
                    ? const Center(
                  child: CircularProgressIndicator(),
                )
                    : cartData == null || cartData!['cart_items'].isEmpty
                    ? FadeTransition(
                  opacity: _animation,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.shopping_cart_outlined,
                          size: baseFontSize * 4,
                          color: Colors.grey[400],
                        ),
                        SizedBox(height: basePadding),
                        Text(
                          "Your cart is empty",
                          style: TextStyle(
                            fontSize: baseFontSize * 1.3,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: basePadding * 2),
                        // ElevatedButton.icon(
                        //   onPressed: () {
                        //     Navigator.pop(context);
                        //   },
                        //   icon: const Icon(Icons.shopping_bag),
                        //   label: const Text("Continue Shopping"),
                        //   style: ElevatedButton.styleFrom(
                        //     backgroundColor: Theme.of(context).primaryColor,
                        //     foregroundColor: Colors.white,
                        //     padding: EdgeInsets.symmetric(
                        //       horizontal: basePadding * 2,
                        //       vertical: basePadding,
                        //     ),
                        //     shape: RoundedRectangleBorder(
                        //       borderRadius: BorderRadius.circular(basePadding),
                        //     ),
                        //   ),
                        // ),
                      ],
                    ),
                  ),
                )
                    : Column(
                  children: [
                    // Order Summary Card
                    Padding(
                      padding: EdgeInsets.all(basePadding),
                      child: Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        elevation: 3,
                        child: Padding(
                          padding: EdgeInsets.all(basePadding * 1.2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Order Summary",
                                    style: TextStyle(
                                      fontSize: baseFontSize * 1.2,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                  Text(
                                    "#${cartData?['order_id'] ?? ''}",
                                    style: TextStyle(
                                      fontSize: baseFontSize * 0.9,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                              Divider(height: basePadding * 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Total Items:",
                                    style: TextStyle(
                                      fontSize: baseFontSize,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                  Text(
                                    "${cartData?['cart_items'].length ?? 0}",
                                    style: TextStyle(
                                      fontSize: baseFontSize,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: basePadding * 0.5),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Total Amount:",
                                    style: TextStyle(
                                      fontSize: baseFontSize * 1.1,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                  Text(
                                    "₹${cartData?['total'] ?? 0}",
                                    style: TextStyle(
                                      fontSize: baseFontSize * 1.2,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Cart Items List
                    Expanded(
                      child: FadeTransition(
                        opacity: _animation,
                        child: ListView.builder(
                          padding: EdgeInsets.all(basePadding),
                          itemCount: cartData!['cart_items'].length,
                          itemBuilder: (context, index) {
                            var item = cartData!['cart_items'][index];
                            int quantity = item['quantity'];
                            int detailId = item['detail_id'];
                            String productName = item['product_name'];

                            return Card(
                              margin: EdgeInsets.only(bottom: basePadding),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Padding(
                                padding: EdgeInsets.all(basePadding * 1.2),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Product image placeholder
                                        Container(
                                          width: 60,
                                          height: 60,
                                          decoration: BoxDecoration(
                                            color: Colors.grey[200],
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Center(
                                            child: Icon(
                                              Icons.shopping_bag,
                                              color: Theme.of(context).primaryColor.withOpacity(0.7),
                                              size: 30,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: basePadding),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                productName,
                                                style: TextStyle(
                                                  fontSize: baseFontSize * 1.1,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              SizedBox(height: basePadding * 0.5),
                                              Text(
                                                "₹${item['price']} per item",
                                                style: TextStyle(
                                                  fontSize: baseFontSize * 0.9,
                                                  color: Colors.grey[600],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline,
                                            size: baseFontSize * 1.5,
                                            color: Colors.red[400],
                                          ),
                                          onPressed: () {
                                            _confirmRemoveItem(productName).then((confirmed) {
                                              if (confirmed == true) {
                                                deleteCartItem(detailId, productName);
                                              }
                                            });
                                          },
                                          tooltip: 'Remove item',
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: basePadding),
                                    Divider(height: 1),
                                    SizedBox(height: basePadding),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            border: Border.all(color: Colors.grey[300]!),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: quantity > 1
                                                    ? () => updateQuantity(detailId, quantity - 1)
                                                    : null,
                                                child: Container(
                                                  padding: EdgeInsets.all(basePadding * 0.5),
                                                  decoration: BoxDecoration(
                                                    color: quantity > 1 ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.grey[200],
                                                    borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
                                                  ),
                                                  child: Icon(
                                                    Icons.remove,
                                                    size: baseFontSize,
                                                    color: quantity > 1 ? Theme.of(context).primaryColor : Colors.grey[400],
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                constraints: BoxConstraints(minWidth: baseFontSize * 2),
                                                padding: EdgeInsets.symmetric(horizontal: basePadding * 0.8),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  '$quantity',
                                                  style: TextStyle(
                                                    fontSize: baseFontSize,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () => updateQuantity(detailId, quantity + 1),
                                                child: Container(
                                                  padding: EdgeInsets.all(basePadding * 0.5),
                                                  decoration: BoxDecoration(
                                                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                                                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
                                                  ),
                                                  child: Icon(
                                                    Icons.add,
                                                    size: baseFontSize,
                                                    color: Theme.of(context).primaryColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          "₹${item['amount']}",
                                          style: TextStyle(
                                            fontSize: baseFontSize * 1.2,
                                            fontWeight: FontWeight.w600,
                                            color: Theme.of(context).primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    // Checkout Button
                    Padding(
                      padding: EdgeInsets.all(basePadding * 1.5),
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          disabledBackgroundColor: Colors.grey[400],
                          padding: EdgeInsets.symmetric(
                            vertical: basePadding * 1.5,
                          ),
                          minimumSize: Size(double.infinity, baseFontSize * 3),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          elevation: 5,
                          shadowColor: Theme.of(context).primaryColor.withOpacity(0.5),
                        ),
                        onPressed: (cartData == null || cartData!['cart_items'].isEmpty)
                            ? null
                            : showPurchaseTypeDialog,
                        icon: Icon(
                          Icons.shopping_cart_checkout,
                          size: baseFontSize * 1.5,
                        ),
                        label: Text(
                          "Place Order - ₹${cartData?['total'] ?? 0}",
                          style: TextStyle(
                            fontSize: baseFontSize * 1.2,
                            fontWeight: FontWeight.bold,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Loading overlay
              if (isLoading)
                Container(
                  color: Colors.black.withOpacity(0.3),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 15),
                          Text(
                            "Processing...",
                            style: TextStyle(
                              fontSize: baseFontSize,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// Enhanced QR Scanner Screen with improved UI
class QRScannerScreen extends StatefulWidget {
  final Function(String) onQrScanned;

  const QRScannerScreen({Key? key, required this.onQrScanned}) : super(key: key);

  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> with SingleTickerProviderStateMixin {
  bool isScanning = false;
  String scanStatus = "Ready to scan";
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    // Initialize animation for scanner effect
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> startQrScan() async {
    setState(() {
      isScanning = true;
      scanStatus = "Scanning...";
    });

    try {
      // Scan QR code using flutter_barcode_scanner
      final qrCode = await FlutterBarcodeScanner.scanBarcode(
        '#FF6666', // Line color
        'Cancel', // Cancel button text
        true, // Show flash icon
        ScanMode.QR, // Scan QR codes only
      );

      setState(() {
        isScanning = false;
      });

      if (qrCode != '-1' && qrCode.isNotEmpty) {
        // QR code scanned successfully
        setState(() {
          scanStatus = "QR Code detected!";
        });

        // Add a slight delay to show success message
        await Future.delayed(const Duration(milliseconds: 500));

        widget.onQrScanned(qrCode);
        Navigator.pop(context);
      } else {
        setState(() {
          scanStatus = "Scanning cancelled";
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("QR code scanning cancelled"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      setState(() {
        isScanning = false;
        scanStatus = "Error occurred";
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error scanning QR code: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final baseFontSize = screenWidth * 0.045;
    final basePadding = screenWidth * 0.03;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Scan Shop QR Code"),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(15)),
        ),
      ),
      body: Stack(
        children: [
          // Background
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Theme.of(context).primaryColor.withOpacity(0.1),
                  Colors.white,
                ],
              ),
            ),
          ),

          // Content
          SafeArea(
            child: Column(
              children: [
                // QR Scanner area visualization
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Instruction text
                        Text(
                          "Scan the QR code at the shop",
                          style: TextStyle(
                            fontSize: baseFontSize * 1.2,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).primaryColor,
                          ),
                        ),
                        SizedBox(height: basePadding * 2),

                        // QR Frame
                        Container(
                          width: screenWidth * 0.7,
                          height: screenWidth * 0.7,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Theme.of(context).primaryColor,
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Stack(
                            children: [
                              // Scanner Effect
                              AnimatedBuilder(
                                animation: _animationController,
                                builder: (context, child) {
                                  return Positioned(
                                    left: 0,
                                    right: 0,
                                    top: _animation.value * (screenWidth * 0.7 - 2),
                                    child: Container(
                                      height: 2,
                                      color: Colors.red.withOpacity(0.8),
                                    ),
                                  );
                                },
                              ),

                              // Corner decorations
                              Positioned(
                                top: 0,
                                left: 0,
                                child: _buildCorner(basePadding),
                              ),
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Transform.rotate(
                                  angle: 90 * 3.14159 / 180,
                                  child: _buildCorner(basePadding),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Transform.rotate(
                                  angle: 180 * 3.14159 / 180,
                                  child: _buildCorner(basePadding),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                child: Transform.rotate(
                                  angle: 270 * 3.14159 / 180,
                                  child: _buildCorner(basePadding),
                                ),
                              ),

                              // QR icon in center when not scanning
                              if (!isScanning)
                                Center(
                                  child: Icon(
                                    Icons.qr_code_scanner,
                                    size: screenWidth * 0.2,
                                    color: Theme.of(context).primaryColor.withOpacity(0.3),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        SizedBox(height: basePadding * 2),

                        // Status text
                        Text(
                          scanStatus,
                          style: TextStyle(
                            fontSize: baseFontSize,
                            color: isScanning ? Colors.green : Colors.grey[600],
                            fontWeight: isScanning ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Scan Button
                Padding(
                  padding: EdgeInsets.all(basePadding * 2),
                  child: ElevatedButton.icon(
                    onPressed: isScanning ? null : startQrScan,
                    icon: Icon(
                      isScanning ? Icons.hourglass_top : Icons.qr_code_scanner,
                      size: baseFontSize * 1.5,
                    ),
                    label: Text(
                      isScanning ? "Scanning..." : "Start QR Scan",
                      style: TextStyle(
                        fontSize: baseFontSize * 1.2,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).primaryColor,
                      disabledBackgroundColor: Colors.grey[400],
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        vertical: basePadding * 1.5,
                      ),
                      minimumSize: Size(double.infinity, baseFontSize * 3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      elevation: 5,
                      shadowColor: Theme.of(context).primaryColor.withOpacity(0.5),
                    ),
                  ),
                ),

                // Help text
                Padding(
                  padding: EdgeInsets.only(
                    left: basePadding * 2,
                    right: basePadding * 2,
                    bottom: basePadding * 2,
                  ),
                  child: Text(
                    "Please scan the shop's QR code to verify your in-store purchase",
                    style: TextStyle(
                      fontSize: baseFontSize * 0.9,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCorner(double size) {
    return Container(
      width: size * 3,
      height: size * 3,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).primaryColor, width: 4),
          left: BorderSide(color: Theme.of(context).primaryColor, width: 4),
        ),
      ),
    );
  }
}