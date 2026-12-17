import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:location/location.dart' as loc;
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'product_list_screen.dart';
import 'dart:math' show cos, sqrt, asin;

class AllShopsScreen extends StatefulWidget {
  const AllShopsScreen({Key? key}) : super(key: key);

  @override
  State<AllShopsScreen> createState() => _AllShopsScreenState();
}

class _AllShopsScreenState extends State<AllShopsScreen> {
  List<dynamic> allShops = [];
  List<dynamic> filteredShops = [];
  bool isLoading = true;
  loc.LocationData? currentPosition;
  bool isNearbyFilterActive = false;
  TextEditingController searchController = TextEditingController();
  double maxDistance = 5.0; // Default max distance in kilometers
  final loc.Location _location = loc.Location();

  @override
  void initState() {
    super.initState();
    fetchShops();
    _getCurrentLocation();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // Calculate distance between two coordinates using Haversine formula
  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    if (lat1 == null || lon1 == null || lat2 == null || lon2 == null) {
      return double.infinity;
    }
    const p = 0.017453292519943295; // Pi/180
    final a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * R * asin, R = 6371 km
  }

  // Request location permission and get current position
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await _location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await _location.requestService();
      if (!serviceEnabled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location services are disabled')),
        );
        return;
      }
    }

    final permission = await Permission.location.request();
    if (permission.isGranted) {
      try {
        loc.LocationData position = await _location.getLocation();
        setState(() {
          currentPosition = position;
        });

        if (isNearbyFilterActive) {
          _filterNearbyShops();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get current location: $e')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission denied')),
      );
    }
  }

  void _filterNearbyShops() {
    if (currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location not available yet')),
      );
      return;
    }

    setState(() {
      filteredShops = allShops.where((shop) {
        if (shop['latitude'] == null || shop['longitude'] == null) {
          return false;
        }
        double distance = calculateDistance(
          currentPosition!.latitude!,
          currentPosition!.longitude!,
          shop['latitude'],
          shop['longitude'],
        );
        return distance <= maxDistance;
      }).toList();

      // Sort by distance
      filteredShops.sort((a, b) {
        double distA = calculateDistance(
          currentPosition!.latitude!,
          currentPosition!.longitude!,
          a['latitude'],
          a['longitude'],
        );
        double distB = calculateDistance(
          currentPosition!.latitude!,
          currentPosition!.longitude!,
          b['latitude'],
          b['longitude'],
        );
        return distA.compareTo(distB);
      });
    });
  }

  void _searchShops(String query) {
    if (query.isEmpty) {
      setState(() {
        filteredShops = allShops;
      });
      if (isNearbyFilterActive) {
        _filterNearbyShops();
      }
      return;
    }

    setState(() {
      List<dynamic> searchResults = allShops.where((shop) {
        return shop['shop_name'].toString().toLowerCase().contains(query.toLowerCase()) ||
            shop['place'].toString().toLowerCase().contains(query.toLowerCase()) ||
            shop['landmark'].toString().toLowerCase().contains(query.toLowerCase());
      }).toList();

      if (isNearbyFilterActive && currentPosition != null) {
        searchResults = searchResults.where((shop) {
          if (shop['latitude'] == null || shop['longitude'] == null) {
            return false;
          }
          double distance = calculateDistance(
            currentPosition!.latitude!,
            currentPosition!.longitude!,
            shop['latitude'],
            shop['longitude'],
          );
          return distance <= maxDistance;
        }).toList();
      }

      filteredShops = searchResults;
    });
  }

  void _openMapForShop(dynamic shop) {
    if (shop['latitude'] == null || shop['longitude'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location information not available for this shop')),
      );
      return;
    }

    String googleMapUrl = 'https://www.google.com/maps/search/?api=1&query=${shop['latitude']},${shop['longitude']}';
    _launchURL(googleMapUrl);
  }

  Future<void> _launchURL(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch $url')),
      );
    }
  }

  Future<void> fetchShops() async {
    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      String? url = prefs.getString('url');

      if (url == null) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('API URL not configured')),
        );
        return;
      }

      final response = await http.get(Uri.parse("$url/all_shop"));

      if (response.statusCode == 200) {
        var data = json.decode(response.body)['data'];
        setState(() {
          allShops = data;
          filteredShops = data;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${response.statusCode}')),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching shops: $e')),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'Nearby Shops',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Search bar with enhanced styling
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search by name, place or landmark',
                hintStyle: TextStyle(color: Colors.grey[500], fontSize: 14),
                prefixIcon: Icon(Icons.search, color: Colors.grey[600]),
                suffixIcon: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isNearbyFilterActive ? Theme.of(context).primaryColor : Colors.grey[300],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: IconButton(
                    icon: Icon(
                      isNearbyFilterActive ? Icons.location_on : Icons.location_off,
                      color: isNearbyFilterActive ? Colors.white : Colors.grey[700],
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() {
                        isNearbyFilterActive = !isNearbyFilterActive;
                        if (isNearbyFilterActive) {
                          if (currentPosition == null) {
                            _getCurrentLocation();
                          } else {
                            _filterNearbyShops();
                          }
                        } else {
                          _searchShops(searchController.text);
                        }
                      });
                    },
                    tooltip: isNearbyFilterActive ? 'Disable nearby filter' : 'Show nearby shops',
                  ),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: _searchShops,
            ),
          ),

          // Distance slider with improved styling
          if (isNearbyFilterActive)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Max Distance: ${maxDistance.toStringAsFixed(1)} km',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      ElevatedButton(
                        onPressed: currentPosition != null ? _filterNearbyShops : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                          minimumSize: const Size(80, 30),
                        ),
                        child: const Text('Apply', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Theme.of(context).primaryColor,
                      inactiveTrackColor: Colors.grey[300],
                      thumbColor: Theme.of(context).primaryColor,
                      overlayColor: Theme.of(context).primaryColor.withOpacity(0.2),
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                    ),
                    child: Slider(
                      value: maxDistance,
                      min: 1.0,
                      max: 20.0,
                      divisions: 19,
                      onChanged: (value) {
                        setState(() {
                          maxDistance = value;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),

          // Shops list header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isNearbyFilterActive ? 'Nearby Shops' : 'All Shops',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  '${filteredShops.length} found',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),

          // Shop list with enhanced cards
          Expanded(
            child: isLoading
                ? Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).primaryColor,
              ),
            )
                : filteredShops.isEmpty
                ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.storefront,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No shops found',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Try adjusting your search criteria',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: filteredShops.length,
              itemBuilder: (context, index) {
                var shop = filteredShops[index];
                String distanceText = '';

                if (currentPosition != null &&
                    shop['latitude'] != null &&
                    shop['longitude'] != null) {
                  double distance = calculateDistance(
                    currentPosition!.latitude!,
                    currentPosition!.longitude!,
                    shop['latitude'],
                    shop['longitude'],
                  );
                  distanceText = '${distance.toStringAsFixed(1)} km';
                }

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProductListScreen(
                            shopId: shop['shop_id'],
                            shopName: shop['shop_name'],
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Shop Name
                          Text(
                            shop['shop_name'],
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Distance badge if available
                          if (distanceText.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context).primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.directions_walk,
                                    size: 14,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    distanceText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Theme.of(context).primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Address
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.place,
                                size: 16,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  "${shop['place']}, ${shop['landmark']}",
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Phone
                          if (shop['phone'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.phone,
                                    size: 16,
                                    color: Colors.grey[600],
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      shop['phone'],
                                      style: TextStyle(
                                        color: Colors.grey[700],
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 16),

                          // Action buttons
                          Row(
                            children: [
                              Expanded(
                                flex: 1,
                                child: OutlinedButton.icon(
                                  onPressed: shop['latitude'] != null && shop['longitude'] != null
                                      ? () => _openMapForShop(shop)
                                      : null,
                                  icon: Icon(
                                    Icons.map,
                                    size: 16,
                                    color: Theme.of(context).primaryColor,
                                  ),
                                  label: const Text(
                                    'Map',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: Theme.of(context).primaryColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ProductListScreen(
                                          shopId: shop['shop_id'],
                                          shopName: shop['shop_name'],
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.shopping_bag, size: 16),
                                  label: const Text(
                                    'View Products',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(context).primaryColor,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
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