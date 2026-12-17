import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ProductDetailScreen extends StatefulWidget {
  final int productId;

  const ProductDetailScreen({Key? key, required this.productId}) : super(key: key);

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Map<String, dynamic>? productData;
  List<dynamic> productRatings = [];
  double averageRating = 0;
  bool isLoading = true;
  bool isAddingToCart = false;
  int stockQuantity = 0;
  dynamic offerPrice;
  String? offerPeriod;
  Map<String, dynamic>? userRating; // Added to store current user's rating

  Future<void> fetchProductDetails() async {
    final prefs = await SharedPreferences.getInstance();
    String? url = prefs.getString('url');
    String? userId = prefs.getString('lid'); // Getting user ID for user-specific rating

    if (url == null) return;

    try {
      // Fetch product details
      final productResponse = await http.get(
          Uri.parse("$url/product_details?product_id=${widget.productId}"));

      if (productResponse.statusCode == 200) {
        var data = json.decode(productResponse.body);
        if (data['status'] == 'success') {
          var product = data['data'];
          // Fetch stock
          var stock = await http.get(
              Uri.parse("$url/get_stock?product_id=${widget.productId}"));
          var stockData = json.decode(stock.body);
          int stockQty = stockData['quantity'] ?? 0;

          // Fetch offer
          var offer = await http.get(
              Uri.parse("$url/get_offer?product_id=${widget.productId}"));
          var offerData = json.decode(offer.body);
          dynamic offerPrice;
          String? offerPeriod;
          if (offerData['status'] == 'success' && offerData['offer'] != null) {
            offerPrice = offerData['offer']['offer_price'];
            offerPeriod =
            "${offerData['offer']['start_date']} to ${offerData['offer']['end_date']}";
          }

          setState(() {
            productData = product;
            stockQuantity = stockQty;
            this.offerPrice = offerPrice;
            this.offerPeriod = offerPeriod;
          });
        }
      }

      // Fetch product ratings
      final ratingsResponse = await http.get(
          Uri.parse("$url/product_ratings?product_id=${widget.productId}"));

      if (ratingsResponse.statusCode == 200) {
        var ratingsData = json.decode(ratingsResponse.body);
        if (ratingsData['status'] == 'success') {
          setState(() {
            productRatings = ratingsData['ratings'] ?? [];
            averageRating = ratingsData['average_rating']?.toDouble() ?? 0.0;
          });
        }
      }

      // Fetch user's own rating if user is logged in
      if (userId != null) {
        final userRatingResponse = await http.get(
            Uri.parse("$url/get_user_rating?user_id=$userId&product_id=${widget.productId}"));

        if (userRatingResponse.statusCode == 200) {
          var userRatingData = json.decode(userRatingResponse.body);
          if (userRatingData['status'] == 'success' && userRatingData['exists'] == true) {
            setState(() {
              userRating = userRatingData;
            });
          }
        }
      }
    } catch (e) {
      print("Error fetching data: $e");
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> addToCart(int productId) async {
    setState(() => isAddingToCart = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      String? url = prefs.getString('url');
      String? userId = prefs.getString('lid');

      if (url == null || userId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Session expired. Please login again."),
              backgroundColor: Colors.red,
            ));
        return;
      }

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
          stockQuantity = responseData['stock_remaining'];
        });
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(responseData['message'] ?? "Added to Cart"),
              backgroundColor: Colors.green,
            ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(responseData['message'] ?? "Failed to add to cart"),
              backgroundColor: Colors.red,
            ));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: ${e.toString()}"),
            backgroundColor: Colors.red,
          ));
    } finally {
      setState(() => isAddingToCart = false);
    }
  }

  Future<String?> getImageUrl(String? imagePath) async {
    if (imagePath == null || imagePath.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    String? baseUrl = prefs.getString('url');
    if (baseUrl == null) return null;
    baseUrl = baseUrl.replaceAll(RegExp(r'[/\\]$'), '');
    imagePath = imagePath.replaceAll(r'\', '/').replaceAll(RegExp(r'^[/\\]'), '');
    return '$baseUrl/media/$imagePath';
  }

  @override
  void initState() {
    super.initState();
    fetchProductDetails();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Product Details"),
        elevation: 0,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : productData == null
          ? const Center(child: Text("Product not found"))
          : SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Product Image - UPDATED for full image visibility
            FutureBuilder<String?>(
              future: getImageUrl(productData!['image']),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Container(
                    height: 300,
                    width: double.infinity,
                    color: Colors.grey[100],
                    child: const Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasData && snapshot.data != null) {
                  return Container(
                    constraints: const BoxConstraints(
                      minHeight: 250,
                      maxHeight: 400,
                    ),
                    width: double.infinity,
                    color: Colors.white,
                    child: InteractiveViewer(
                      minScale: 0.5,
                      maxScale: 3.0,
                      child: Image.network(
                        snapshot.data!,
                        fit: BoxFit.contain, // Changed from cover to contain
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(Icons.error_outline, size: 50, color: Colors.red),
                          );
                        },
                      ),
                    ),
                  );
                }
                return Container(
                  height: 250,
                  width: double.infinity,
                  color: Colors.grey[100],
                  child: const Icon(Icons.image_not_supported, size: 100, color: Colors.grey),
                );
              },
            ),

            // Product Info Card
            Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Name and Rating
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          productData!['product_name'],
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _buildRatingWidget(averageRating),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Price and Offer
                  Row(
                    children: [
                      Text(
                        offerPrice != null ? "₹$offerPrice" : "₹${productData!['price']}",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                      if (offerPrice != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          "₹${productData!['price']}",
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (offerPeriod != null)
                    Text(
                      "Offer valid: $offerPeriod",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.green[700],
                      ),
                    ),

                  const SizedBox(height: 8),

                  // Stock Info
                  Text(
                    "In Stock: $stockQuantity",
                    style: TextStyle(
                      fontSize: 16,
                      color: stockQuantity > 0 ? Colors.green : Colors.red,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Shop Info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.store, color: Colors.grey),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Sold by ${productData!['shop__shop_name']}",
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                "${productData!['shop__place']}, ${productData!['shop__landmark']}",
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // User's own rating section (if exists)
                  if (userRating != null) _buildUserRatingSection(),

                  // Description Section
                  const Text(
                    "Description",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    productData!['description'] ?? 'No description available',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey[800],
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Details Section (New)
                  const Text(
                    "Details",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    productData!['details'] ?? 'No details available',
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey[800],
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Ratings Section
                  _buildRatingsSection(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: productData == null
          ? null
          : Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(0, -1),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: isAddingToCart || stockQuantity == 0
              ? null
              : () => addToCart(productData!['product_id']),
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Theme.of(context).primaryColor,
            padding: const EdgeInsets.symmetric(vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: isAddingToCart
              ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
              : const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shopping_cart),
              SizedBox(width: 8),
              Text(
                "ADD TO CART",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // New method to display user's own rating
  Widget _buildUserRatingSection() {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Your Rating",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ...List.generate(5, (index) {
                return Icon(
                  index < (userRating!['rate'] ?? 0) ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 18,
                );
              }),
              const SizedBox(width: 8),
              Text(
                "Rated on ${userRating!['date']}",
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          if (userRating!['review'] != null && userRating!['review'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                userRating!['review'].toString(),
                style: TextStyle(
                  fontStyle: FontStyle.italic,
                  color: Colors.grey[800],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRatingWidget(double rating) {
    return Row(
      children: [
        ...List.generate(5, (index) {
          return Icon(
            index < rating ? Icons.star : Icons.star_border,
            color: Colors.amber,
            size: 18,
          );
        }),
        const SizedBox(width: 4),
        Text(
          rating.toStringAsFixed(1),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildRatingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Customer Reviews",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),

        // Rating Summary
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  averageRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  "${productRatings.length} ${productRatings.length == 1 ? 'review' : 'reviews'}",
                  style: TextStyle(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                children: [
                  _buildRatingBar(5, _countRatings(5)),
                  _buildRatingBar(4, _countRatings(4)),
                  _buildRatingBar(3, _countRatings(3)),
                  _buildRatingBar(2, _countRatings(2)),
                  _buildRatingBar(1, _countRatings(1)),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Reviews List
        if (productRatings.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 20),
            alignment: Alignment.center,
            child: Text(
              "No reviews yet",
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: productRatings.length > 5 ? 5 : productRatings.length,
            separatorBuilder: (context, index) => const Divider(),
            itemBuilder: (context, index) {
              final review = productRatings[index];
              return _buildReviewItem(review);
            },
          ),

        if (productRatings.length > 5)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: OutlinedButton(
                onPressed: () {
                  // Navigate to all reviews page
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Theme.of(context).primaryColor),
                ),
                child: Text(
                  "See All Reviews",
                  style: TextStyle(color: Theme.of(context).primaryColor),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRatingBar(int stars, int count) {
    final total = productRatings.length;
    final percentage = total > 0 ? count / total : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            "$stars",
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.star,
            size: 14,
            color: Colors.amber,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: percentage,
                backgroundColor: Colors.grey[200],
                valueColor: AlwaysStoppedAnimation<Color>(
                  _getRatingColor(stars),
                ),
                minHeight: 6,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            "$count",
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(Map<String, dynamic> review) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.grey[300],
                child: const Icon(Icons.person, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review['user_name'] ?? "Anonymous",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        ...List.generate(5, (index) {
                          return Icon(
                            index < (review['rate'] ?? 0)
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 16,
                          );
                        }),
                        const SizedBox(width: 8),
                        Text(
                          review['date'] ?? "",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (review['review'] != null && review['review'].toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 48, top: 8),
              child: Text(
                review['review'].toString(),
                style: TextStyle(
                  color: Colors.grey[800],
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _countRatings(int stars) {
    return productRatings.where((r) => r['rate'] == stars).length;
  }

  Color _getRatingColor(int stars) {
    switch (stars) {
      case 5:
        return Colors.green;
      case 4:
        return Colors.lightGreen;
      case 3:
        return Colors.amber;
      case 2:
        return Colors.orange;
      case 1:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}