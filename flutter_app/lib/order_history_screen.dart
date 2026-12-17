import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dio/dio.dart';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({Key? key}) : super(key: key);

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<dynamic> orders = [];
  bool isLoading = true;

  Future<void> fetchOrderHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');
      String? userId = prefs.getString('lid');

      if (baseUrl == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Session expired. Please log in again."),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => isLoading = false);
        return;
      }

      // Remove trailing slash from baseUrl
      baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

      final response = await http.get(Uri.parse("$baseUrl/order_history?user_id=$userId"));

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        setState(() {
          orders = data['orders'] ?? [];
          isLoading = false;
        });
      } else {
        var errorData = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorData['message'] ?? "Failed to fetch order history."),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => isLoading = false);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error fetching order history: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => isLoading = false);
    }
  }

  Future<void> _viewBill(int orderId) async {
    final prefs = await SharedPreferences.getInstance();
    String? baseUrl = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (baseUrl == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Session expired. Please log in again."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Remove trailing slash from baseUrl
    baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

    try {
      final tempDir = await getTemporaryDirectory();
      final filePath = '${tempDir.path}/bill_$orderId.pdf';
      final dio = Dio();
      await dio.download(
        "$baseUrl/generate_bill?order_id=$orderId&user_id=$userId",
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            print("${(received / total * 100).toStringAsFixed(0)}%");
          }
        },
      );

      if (await File(filePath).exists()) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PDFViewerScreen(filePath: filePath, orderId: orderId),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to load bill. File not found."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error viewing bill: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _downloadBill(int orderId) async {
    final prefs = await SharedPreferences.getInstance();
    String? baseUrl = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (baseUrl == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Session expired. Please log in again."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Remove trailing slash from baseUrl
    baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

    try {
      // Request storage permission
      PermissionStatus status;
      if (Platform.isAndroid && (await _isAndroid13OrAbove())) {
        status = await Permission.manageExternalStorage.request();
      } else {
        status = await Permission.storage.request();
      }

      if (status.isGranted) {
        final downloadsDir = await getExternalStorageDirectory();
        final filePath = '${downloadsDir!.path}/bill_$orderId.pdf';
        final dio = Dio();
        await dio.download(
          "$baseUrl/generate_bill?order_id=$orderId&user_id=$userId",
          filePath,
          onReceiveProgress: (received, total) {
            if (total != -1) {
              print("${(received / total * 100).toStringAsFixed(0)}%");
            }
          },
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Bill downloaded to $filePath")),
        );
      } else if (status.isPermanentlyDenied) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text("Storage permission permanently denied. Please enable it in settings."),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Settings',
              onPressed: () => openAppSettings(),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Storage permission denied. Cannot download bill."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error downloading bill: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<bool> _isAndroid13OrAbove() async {
    if (Platform.isAndroid) {
      var androidInfo = await DeviceInfoPlugin().androidInfo;
      return androidInfo.version.sdkInt >= 33; // Android 13 is API 33
    }
    return false;
  }

  void _showRatingDialog(BuildContext context, int productId, String productName) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return RatingDialogWidget(
          productId: productId,
          productName: productName,
          onSubmitRating: _submitRating,
        );
      },
    );
  }

  Future<void> _submitRating(int productId, int rating, String review) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');
      String? userId = prefs.getString('lid');

      if (baseUrl == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Session expired. Please log in again."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Remove trailing slash from baseUrl
      baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Submitting your rating...")),
      );

      final response = await http.post(
        Uri.parse("$baseUrl/submit_rating"),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          "user_id": userId,
          "product_id": productId,
          "rating": rating,
          "review": review,
        }),
      );

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? "Rating submitted successfully")),
        );
      } else {
        var data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? "Failed to submit rating"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error submitting rating: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateOrderStatus(int orderId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? baseUrl = prefs.getString('url');
      String? userId = prefs.getString('lid');

      if (baseUrl == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Session expired. Please log in again."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // Remove trailing slash from baseUrl
      baseUrl = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

      // Show confirmation dialog
      bool confirm = await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text("Confirm Pickup"),
            content: const Text("Confirm that you have picked up this order?"),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Confirm"),
              ),
            ],
          );
        },
      ) ?? false;

      if (!confirm) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Updating order status...")),
      );

      final response = await http.post(
        Uri.parse("$baseUrl/update_o_status"),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          "user_id": userId,
          "order_id": orderId,
        }),
      );

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (response.statusCode == 200) {
        var data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? "Order status updated")),
        );
        // Refresh order history
        await fetchOrderHistory();
      } else {
        var data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? "Failed to update order status"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error updating order status: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Helper method to get appropriate status badge color
  Color _getStatusColor(String status) {
    switch (status) {
      case 'paid':
        return Colors.green;
      case 'ready_for_pickup':
        return Colors.blue;
      case 'picked_up':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  // Helper method to format status display text
  String _formatStatus(String status) {
    switch (status) {
      case 'ready_for_pickup':
        return 'Ready for Pickup';
      case 'picked_up':
        return 'Picked Up';
      default:
        return status.isNotEmpty
            ? status.substring(0, 1).toUpperCase() + status.substring(1)
            : 'Unknown';
    }
  }

  @override
  void initState() {
    super.initState();
    fetchOrderHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Order History"),
        elevation: 2,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : orders.isEmpty
          ? const Center(child: Text("No order history found"))
          : ListView.builder(
        itemCount: orders.length,
        itemBuilder: (context, index) {
          var order = orders[index];
          bool canUpdateStatus = order['can_update_status'] ?? false;

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ExpansionTile(
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      "Order #${order['order_id']} - ₹${order['total']}",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(order['status'] ?? ''),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _formatStatus(order['status'] ?? ''),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order['shop_name'] ?? 'Unknown Shop',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Type: ${order['type'] == 'online' ? 'Online Order' : 'In-Shop Purchase'}",
                    style: TextStyle(
                      color: order['type'] == 'online' ? Colors.blue : Colors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              children: [
                ...(order['items'] ?? []).map<Widget>((item) {
                  return ListTile(
                    title: Text(item['product'] ?? 'Unknown Product'),
                    subtitle: Text("${item['quantity']} x ₹${item['price']}"),
                    trailing: ElevatedButton.icon(
                      icon: const Icon(Icons.star),
                      label: const Text("Rate"),
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: Theme.of(context).primaryColor,
                      ),
                      onPressed: () => _showRatingDialog(
                        context,
                        item['product_id'] ?? 0,
                        item['product'] ?? 'Unknown Product',
                      ),
                    ),
                  );
                }).toList(),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    children: [
                      if (canUpdateStatus)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.check_circle_outline),
                              label: const Text("Confirm Pickup"),
                              style: ElevatedButton.styleFrom(
                                foregroundColor: Colors.white,
                                backgroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onPressed: () => _updateOrderStatus(order['order_id']),
                            ),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.visibility, size: 20),
                            label: const Text("View Bill"),
                            onPressed: () => _viewBill(order['order_id']),
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).primaryColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            icon: const Icon(Icons.download, size: 20),
                            label: const Text("Download Bill"),
                            onPressed: () => _downloadBill(order['order_id']),
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class RatingDialogWidget extends StatefulWidget {
  final int productId;
  final String productName;
  final Function(int, int, String) onSubmitRating;

  const RatingDialogWidget({
    Key? key,
    required this.productId,
    required this.productName,
    required this.onSubmitRating,
  }) : super(key: key);

  @override
  State<RatingDialogWidget> createState() => _RatingDialogWidgetState();
}

class _RatingDialogWidgetState extends State<RatingDialogWidget> {
  int _rating = 3;
  final TextEditingController _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: contentBox(context),
    );
  }

  Widget contentBox(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        shape: BoxShape.rectangle,
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10.0,
            offset: Offset(0.0, 10.0),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            "Rate This Product",
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 5),
          Text(
            widget.productName,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return IconButton(
                icon: Icon(
                  index < _rating ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 36,
                ),
                onPressed: () {
                  setState(() {
                    _rating = index + 1;
                  });
                },
              );
            }),
          ),
          const SizedBox(height: 10),
          Text(
            _getRatingDescription(),
            style: TextStyle(
              color: _getRatingColor(),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: _reviewController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: "Write your review (optional)",
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              fillColor: Colors.grey[50],
              filled: true,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  "Cancel",
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Theme.of(context).primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onPressed: () {
                  widget.onSubmitRating(
                    widget.productId,
                    _rating,
                    _reviewController.text,
                  );
                },
                child: const Text("Submit Rating"),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getRatingDescription() {
    switch (_rating) {
      case 1:
        return "Poor";
      case 2:
        return "Fair";
      case 3:
        return "Good";
      case 4:
        return "Very Good";
      case 5:
        return "Excellent";
      default:
        return "";
    }
  }

  Color _getRatingColor() {
    switch (_rating) {
      case 1:
        return Colors.red;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.amber;
      case 4:
        return Colors.lightGreen;
      case 5:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

class PDFViewerScreen extends StatelessWidget {
  final String filePath;
  final int orderId;

  const PDFViewerScreen({Key? key, required this.filePath, required this.orderId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Bill for Order #$orderId"),
      ),
      body: File(filePath).existsSync()
          ? PDFView(
        filePath: filePath,
        enableSwipe: true,
        swipeHorizontal: false,
        autoSpacing: true,
        pageFling: true,
        onError: (error) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Error loading PDF: $error"),
              backgroundColor: Colors.red,
            ),
          );
        },
      )
          : const Center(child: Text("PDF file not found.")),
    );
  }
}