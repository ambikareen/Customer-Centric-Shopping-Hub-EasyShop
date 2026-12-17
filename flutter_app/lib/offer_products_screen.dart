import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'product_detail_screen.dart';

class OfferProductsScreen extends StatefulWidget {
  const OfferProductsScreen({Key? key}) : super(key: key);

  @override
  State<OfferProductsScreen> createState() => _OfferProductsScreenState();
}

class _OfferProductsScreenState extends State<OfferProductsScreen> {
  List<dynamic> offerProducts = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchOfferProducts();
  }

  Future<void> fetchOfferProducts() async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Base URL not found')),
        );
      }
      return;
    }

    try {
      final response = await http.get(Uri.parse("$url/offer_products"));
      if (response.statusCode == 200) {
        var data = json.decode(response.body)['data'];

        // Fetch stock for each product
        for (var product in data) {
          var stockResponse = await http.get(
              Uri.parse("$url/get_stock?product_id=${product['product_id']}"));
          var stockData = json.decode(stockResponse.body);
          product['stock_quantity'] = stockData['quantity'] ?? 0;
        }

        if (mounted) {
          setState(() {
            offerProducts = data;
            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => isLoading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed to load offer products: ${response.statusCode}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching offer products: $e')),
        );
      }
    }
  }

  Future<void> addToCart(int productId, String productName) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (url == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Session expired. Please login again.")));
      return;
    }

    try {
      final response = await http.post(
        Uri.parse("$url/add_to_cart"),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': userId,
          'product_id': productId,
          'quantity': 1,
        }),
      );

      var responseData = json.decode(response.body);

      if (response.statusCode == 200 && responseData['status'] == 'success') {
        setState(() {
          var product = offerProducts.firstWhere(
                  (p) => p['product_id'] == productId,
              orElse: () => null);
          if (product != null) {
            product['stock_quantity'] = responseData['stock_remaining'];
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$productName added to cart')));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    responseData['message'] ?? "Failed to add to cart")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error adding to cart: $e")));
    }
  }

  Future<String?> getImageUrl(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    String? baseUrl = prefs.getString('url');
    if (baseUrl == null) return null;

    // Clean up URL path components
    baseUrl = baseUrl.replaceAll(RegExp(r'[/\\]$'), '');
    imagePath = imagePath.replaceAll(RegExp(r'^[/\\]'), '');
    return '$baseUrl/media/$imagePath';
  }

  // Format date range for offers display
  String formatDateRange(Map<String, dynamic> product) {
    try {
      if (product['start_date'] != null && product['end_date'] != null) {
        final startDate =
        DateFormat('MMM dd').format(DateTime.parse(product['start_date']));
        final endDate =
        DateFormat('MMM dd').format(DateTime.parse(product['end_date']));
        return '$startDate - $endDate';
      }
    } catch (e) {
      // Handle parsing errors silently
    }
    return 'Limited time offer';
  }

  // Calculate discount percentage
  int calculateDiscountPercentage(Map<String, dynamic> product) {
    try {
      return ((product['price'] - product['offer_price']) / product['price'] * 100).round();
    } catch (e) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = screenWidth > 600 ? 3 : 2;
    // Adjust aspect ratio to make cards taller (prevent overflow)
    final childAspectRatio = screenWidth > 600 ? 0.7 : 0.6;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Special Offers',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 20),
        ),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list, size: 24),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Filter options coming soon')),
              );
            },
          ),
        ],
      ),
      // Remove any padding at bottom of scaffold
      body: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: RefreshIndicator(
          onRefresh: fetchOfferProducts,
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildBodyContent(crossAxisCount, childAspectRatio),
        ),
      ),
    );
  }

  // Separate method for body content to improve readability
  Widget _buildBodyContent(int crossAxisCount, double childAspectRatio) {
    return SafeArea(
      bottom: false, // Don't pad the bottom - let content use full height
      child: Column(
        children: [
          _buildOfferHeader(),
          Expanded(
            child: offerProducts.isEmpty
                ? _buildEmptyView()
                : _buildProductGrid(crossAxisCount, childAspectRatio),
          ),
        ],
      ),
    );
  }

  Widget _buildOfferHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_offer,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Limited Time Offers - Grab these deals!',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.local_offer_outlined,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No offer products available',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductGrid(int crossAxisCount, double childAspectRatio) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 0),  // Remove bottom padding
      child: GridView.builder(
        // Add padding only to top, left, right and reduce bottom
        padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 2.0),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          childAspectRatio: childAspectRatio,
          crossAxisSpacing: 8,  // Reduced spacing
          mainAxisSpacing: 8,   // Reduced spacing
        ),
        itemCount: offerProducts.length,
        itemBuilder: (context, index) {
          return _buildProductCard(offerProducts[index]);
        },
      ),
    );
  }

  Widget _buildProductCard(Map<String, dynamic> product) {
    final discountPercentage = calculateDiscountPercentage(product);
    final dateRange = formatDateRange(product);
    final bool inStock = (product['stock_quantity'] ?? 0) > 0;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(productId: product['product_id']),
          ),
        );
      },
      child: Card(
        elevation: 3,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Section
            Expanded(
              flex: 5,
              child: _buildProductImageSection(product, discountPercentage),
            ),
            // Product Details Section - Reduced padding to save space
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: _buildProductDetailsSection(product, dateRange, inStock),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImageSection(Map<String, dynamic> product, int discountPercentage) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Product Image
        FutureBuilder<String?>(
          future: getImageUrl(product['image']),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              );
            }
            if (snapshot.hasData && snapshot.data != null) {
              return Image.network(
                snapshot.data!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey[200],
                  child: const Icon(Icons.image_not_supported,
                      size: 40, color: Colors.grey),
                ),
                loadingBuilder: (_, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: Colors.grey[100],
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
              );
            }
            return Container(
              color: Colors.grey[200],
              child: const Icon(Icons.image_not_supported,
                  size: 40, color: Colors.grey),
            );
          },
        ),
        // Discount Badge
        if (discountPercentage > 0)
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: const BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: Text(
                '$discountPercentage% OFF',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildProductDetailsSection(Map<String, dynamic> product, String dateRange, bool inStock) {
    return LayoutBuilder(
        builder: (context, constraints) {
          // Use LayoutBuilder to ensure we adjust to available space
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product Name - Reduced size and made compact
              Text(
                product['product_name'] ?? 'No name',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),

              // Product Description - Reduced size and made more compact
              Text(
                product['description'] ?? 'No description available',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              // Combined Date and Stock Info into one smaller row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Offer Date Range - More compact
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 12,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(
                            dateRange,
                            style: TextStyle(
                              fontSize: 10,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Stock Quantity - Made more compact
                  Text(
                    "Stock: ${product['stock_quantity'] ?? 0}",
                    style: TextStyle(
                      fontSize: 10,
                      color: inStock ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),

              const Spacer(), // Add flexible space to push price and button to bottom

              // Price and Add to Cart - Made more compact
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Price Info - Made more compact
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '₹${product['offer_price']?.toStringAsFixed(0) ?? '0'}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      Text(
                        '₹${product['price']?.toStringAsFixed(0) ?? '0'}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ),
                  // Add to Cart Button - Using smaller button
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: FloatingActionButton(
                      heroTag: "btn_${product['product_id'] ?? DateTime.now().millisecondsSinceEpoch}",
                      mini: true,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      onPressed: inStock ? () => addToCart(product['product_id'], product['product_name']) : null,
                      disabledElevation: 0,
                      child: const Icon(Icons.add, size: 16),
                    ),
                  ),
                ],
              ),
            ],
          );
        }
    );
  }
}