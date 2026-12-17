import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:developer' as developer;
import 'product_detail_screen.dart';

class ProductListScreen extends StatefulWidget {
  final int shopId;
  final String shopName;

  const ProductListScreen({Key? key, required this.shopId, required this.shopName}) : super(key: key);

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  List<dynamic> products = [];
  List<dynamic> filteredProducts = [];
  List<dynamic> categories = [];
  bool isLoading = true;
  bool isLoadingCategories = true;
  String _searchQuery = '';
  String? selectedCategoryId;
  double? selectedMinRating;

  final TextEditingController _searchController = TextEditingController();

  Future<void> fetchProductsByShop({String? categoryId, double? minRating}) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Base URL not found')),
      );
      return;
    }

    // Clean base URL to avoid double slashes
    url = url.trim().replaceAll(RegExp(r'/*$'), '');

    try {
      // Build query parameters
      final queryParams = <String, String>{
        'shop_id': widget.shopId.toString(),
      };
      if (categoryId != null) {
        queryParams['category_id'] = categoryId;
      }
      if (minRating != null) {
        queryParams['min_rating'] = minRating.toString();
      }
      final uri = Uri.parse("$url/all_products").replace(queryParameters: queryParams);

      // Log the constructed URL
      developer.log('Fetching products from: $uri', name: 'ProductListScreen');

      final response = await http.get(uri);
      developer.log('Response status: ${response.statusCode}, body: ${response.body}', name: 'ProductListScreen');

      if (response.statusCode == 200) {
        var data = json.decode(response.body)['data'];
        setState(() {
          products = data;
          filteredProducts = [...products];
          isLoading = false;
          // Apply search filter if search query exists
          if (_searchQuery.isNotEmpty) {
            filterProducts(_searchQuery);
          }
        });
      } else {
        setState(() => isLoading = false);
        var errorMessage = 'Failed to load products: ${response.statusCode}';
        try {
          var responseData = json.decode(response.body);
          errorMessage = responseData['message'] ?? errorMessage;
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      developer.log('Error fetching products: $e', name: 'ProductListScreen');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching products: $e')),
      );
    }
  }

  Future<void> fetchCategories() async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');

    if (url == null) {
      setState(() => isLoadingCategories = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Base URL not found')),
      );
      return;
    }

    // Clean base URL
    url = url.trim().replaceAll(RegExp(r'/*$'), '');

    try {
      final uri = Uri.parse("$url/get_categories?shop_id=${widget.shopId}");
      developer.log('Fetching categories from: $uri', name: 'ProductListScreen');
      final response = await http.get(uri);
      developer.log('Response status: ${response.statusCode}, body: ${response.body}', name: 'ProductListScreen');

      if (response.statusCode == 200) {
        var data = json.decode(response.body)['data'];
        setState(() {
          categories = [{'category_id': null, 'category_name': 'All Categories'}, ...data];
          isLoadingCategories = false;
        });
      } else {
        setState(() => isLoadingCategories = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load categories: ${response.statusCode}')),
        );
      }
    } catch (e) {
      setState(() => isLoadingCategories = false);
      developer.log('Error fetching categories: $e', name: 'ProductListScreen');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching categories: $e')),
      );
    }
  }

  Future<void> addToCart(int productId, String productName) async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');
    String? userId = prefs.getString('lid');

    if (url == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Session expired. Please login again."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Clean base URL
    url = url.trim().replaceAll(RegExp(r'/*$'), '');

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
          var product = filteredProducts.firstWhere(
                (p) => p['product_id'] == productId,
            orElse: () => null,
          );
          if (product != null) {
            product['stock_quantity'] = responseData['stock_remaining'];
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$productName added to cart'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(responseData['message'] ?? "Failed to add to cart"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error: ${e.toString()}"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void filterProducts(String query) {
    setState(() {
      _searchQuery = query;
      if (query.isEmpty) {
        filteredProducts = [...products];
      } else {
        filteredProducts = products.where((p) =>
            p['product_name'].toLowerCase().contains(query.toLowerCase())).toList();
      }
    });
  }

  Future<String?> getImageUrl(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    String? baseUrl = prefs.getString('url');
    if (baseUrl == null) return null;
    baseUrl = baseUrl.trim().replaceAll(RegExp(r'/*$'), '');
    imagePath = imagePath.replaceAll(RegExp(r'^/*'), '');
    return '$baseUrl/media/$imagePath';
  }

  @override
  void initState() {
    super.initState();
    fetchProductsByShop();
    fetchCategories();
    _searchController.addListener(() {
      filterProducts(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.shopName)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Search products...",
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedCategoryId,
                        decoration: InputDecoration(
                          labelText: 'Category',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: categories.map((category) {
                          return DropdownMenuItem<String>(
                            value: category['category_id']?.toString(),
                            child: Text(category['category_name']),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            selectedCategoryId = value;
                            isLoading = true;
                            fetchProductsByShop(
                              categoryId: selectedCategoryId,
                              minRating: selectedMinRating,
                            );
                          });
                        },
                        isExpanded: true,
                        hint: const Text('Select Category'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: DropdownButtonFormField<double>(
                        value: selectedMinRating,
                        decoration: InputDecoration(
                          labelText: 'Minimum Rating',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem<double>(
                            value: null,
                            child: Text('All Ratings'),
                          ),
                          DropdownMenuItem<double>(
                            value: 1.0,
                            child: Text('1+ Stars'),
                          ),
                          DropdownMenuItem<double>(
                            value: 2.0,
                            child: Text('2+ Stars'),
                          ),
                          DropdownMenuItem<double>(
                            value: 3.0,
                            child: Text('3+ Stars'),
                          ),
                          DropdownMenuItem<double>(
                            value: 4.0,
                            child: Text('4+ Stars'),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() {
                            selectedMinRating = value;
                            isLoading = true;
                            fetchProductsByShop(
                              categoryId: selectedCategoryId,
                              minRating: selectedMinRating,
                            );
                          });
                        },
                        isExpanded: true,
                        hint: const Text('Select Rating'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredProducts.isEmpty
                ? const Center(child: Text("No products found"))
                : ListView.builder(
              itemCount: filteredProducts.length,
              itemBuilder: (context, index) {
                var product = filteredProducts[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  elevation: 2,
                  child: ListTile(
                    leading: FutureBuilder<String?>(
                      future: getImageUrl(product['image']),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const SizedBox(
                            width: 60,
                            height: 60,
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasData && snapshot.data != null) {
                          return Image.network(
                            snapshot.data!,
                            width: 60,
                            height: 60,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => const Icon(
                              Icons.shopping_bag_outlined,
                              size: 40,
                            ),
                          );
                        }
                        return const Icon(Icons.shopping_bag_outlined, size: 40);
                      },
                    ),
                    title: Text(product['product_name']),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              product['offer_price'] != null
                                  ? "₹${product['offer_price'].toStringAsFixed(0)}"
                                  : "₹${product['price'].toStringAsFixed(0)}",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            if (product['offer_price'] != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                "₹${product['price'].toStringAsFixed(0)}",
                                style: const TextStyle(
                                  color: Colors.grey,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "In Stock: ${product['stock_quantity']}",
                          style: TextStyle(
                            color: product['stock_quantity'] > 0 ? Colors.green : Colors.red,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Text(
                              "Rating: ${product['average_rating'].toStringAsFixed(1)}",
                              style: const TextStyle(color: Colors.amber),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.star,
                              color: Colors.amber,
                              size: 16,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text("Category: ${product['category__category_name'] ?? 'Uncategorized'}"),
                        if (product['details'] != null && product['details'].isNotEmpty)
                          Text("Details: ${product['details']}"),
                      ],
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.add_shopping_cart),
                      onPressed: product['stock_quantity'] > 0
                          ? () => addToCart(product['product_id'], product['product_name'])
                          : null,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProductDetailScreen(productId: product['product_id']),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}