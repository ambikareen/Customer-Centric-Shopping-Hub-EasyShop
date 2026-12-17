import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'package:flutter_barcode_scanner/flutter_barcode_scanner.dart';
import 'dart:async'; // Import for Timer

import 'all_shops_screen.dart';
import 'all_products.dart';
import 'cart_screen.dart';
import 'login.dart';
import 'models/notification.dart';
import 'order_history_screen.dart';
import 'complaint_screen.dart';
import 'notification_screen.dart';
import 'profile_screen.dart';
import 'product_detail_screen.dart';
import 'offer_products_screen.dart'; // Import for the offer products screen



class UserHome extends StatefulWidget {
  static const routeName = '/user-home';
  final List<NotificationModel> notifications; // Added notifications parameter

  const UserHome({Key? key, required this.notifications}) : super(key: key); // Updated constructor

  @override
  State<UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<UserHome> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  String _pageTitle = "Shops";
  late AnimationController _animationController;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showFab = true;
  bool _isScanning = false;

  // Banner controller for automatic scrolling
  late PageController _bannerController;
  int _currentBannerPage = 0;
  Timer? _bannerTimer;

  // Custom banners created in Canva
  final List<Map<String, dynamic>> _banners = [
    {
      'image': 'assets/images/banner12.png',
      'title': 'Exclusive Deals',
      'subtitle': 'Save big on your favorite products!',
    },
    {
      'image': 'assets/images/banner22.png',
      'title': 'Seasonal Offers',
      'subtitle': 'Shop now for limited-time discounts',
    },
    {
      'image': 'assets/images/banner32.png',
      'title': 'Top Picks',
      'subtitle': 'Discover trending items today',
    },
  ];

  final List<Widget> _widgetOptions = <Widget>[
    AllShopsScreen(),
    AllProductsScreen(),
    ProfileScreen(),
    CartScreen(),
    OrderHistoryScreen(),
    ComplaintScreen(),
    NotificationScreen(),
  ];

  final List<String> _pageTitles = [
    "Shops",
    "Products",
    "My Profile",
    "Shopping Cart",
    "Order History",
    "Complaints",
    "Notifications",
  ];

  final List<IconData> _pageIcons = [
    Icons.storefront,
    Icons.shopping_bag,
    Icons.person,
    Icons.shopping_cart,
    Icons.history,
    Icons.message,
    Icons.notifications,
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );

    // Initialize banner page controller
    _bannerController = PageController(initialPage: 0);
    _startBannerTimer();

    // Hide FAB on certain screens
    _updateFabVisibility();

    // Show notifications after the first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showNotifications();
    });
  }

  void _startBannerTimer() {
    // Auto-scroll banner every 3 seconds
    _bannerTimer = Timer.periodic(Duration(seconds: 3), (timer) {
      if (_currentBannerPage < _banners.length - 1) {
        _currentBannerPage++;
      } else {
        _currentBannerPage = 0;
      }

      if (_bannerController.hasClients) {
        _bannerController.animateToPage(
          _currentBannerPage,
          duration: Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _showNotifications() {
    if (widget.notifications.isNotEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Stock Updates',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 200,
            child: ListView.builder(
              itemCount: widget.notifications.length,
              itemBuilder: (context, index) {
                final notification = widget.notifications[index];
                return ListTile(
                  title: Text(
                    notification.message,
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    'Shop: ${notification.shopName} | Product: ${notification.productName}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ],
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _bannerController.dispose();
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      _pageTitle = _pageTitles[index];
      _updateFabVisibility();
    });
  }

  void _updateFabVisibility() {
    // Hide FAB on profile and notification screens
    setState(() {
      _showFab = ![2, 6].contains(_selectedIndex);
    });
  }

  void _navigateToOfferProducts() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OfferProductsScreen(),
      ),
    );
  }

  Future<void> _scanQRCode() async {
    setState(() {
      _isScanning = true;
    });

    try {
      String barcodeScanRes = await FlutterBarcodeScanner.scanBarcode(
          '#FF6666', // scanning line color
          'Cancel', // cancel button text
          true, // show flash icon
          ScanMode.QR // scan mode (QR code)
      );

      // Handle the scan result
      if (barcodeScanRes != '-1') {
        // Try to parse the scanned result as product ID
        try {
          int productId = int.parse(barcodeScanRes);

          // Navigate to the product detail screen with the scanned product ID
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProductDetailScreen(productId: productId),
            ),
          );
        } catch (e) {
          // If the QR code doesn't contain a valid product ID
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Invalid product QR code'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error scanning QR code: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  Future<void> _showLogoutDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: Row(
            children: [
              Icon(Icons.logout, color: Colors.red),
              SizedBox(width: 10),
              Text('Confirm Logout'),
            ],
          ),
          content: const Text('Are you sure you want to logout from EasyShop?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Logout'),
              onPressed: () {
                Navigator.of(context).pop();
                logout();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> logout() async {
    try {
      // Clear session data
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('lid'); // Remove login ID

      // Navigate to LoginPage
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Logout error: $e')),
        );
      }
    }
  }
  Future<void> _performLogout() async {
    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 20),
                Text("Logging out..."),
              ],
            ),
          ),
        );
      },
    );

    // Perform logout
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('lid'); // Clear login ID

    // Slight delay for better UX
    await Future.delayed(Duration(milliseconds: 500));

    // Close loading dialog and navigate to login
    Navigator.of(context).pop();
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return WillPopScope(
      onWillPop: () async {
        if (_selectedIndex != 0) {
          setState(() {
            _selectedIndex = 0;
            _pageTitle = _pageTitles[0];
            _updateFabVisibility();
          });
          return false;
        }

        // Show exit app confirmation
        return await _showExitConfirmationDialog() ?? false;
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: colorScheme.primary,
          title: Row(
            children: [
              Hero(
                tag: 'appLogo',
                child: Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.shopping_basket,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              SizedBox(width: 12),
              Text(
                _pageTitle,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          leading: IconButton(
            icon: AnimatedIcon(
              icon: AnimatedIcons.menu_arrow,
              progress: _animationController,
            ),
            onPressed: () {
              if (_scaffoldKey.currentState!.isDrawerOpen) {
                _scaffoldKey.currentState!.closeDrawer();
                _animationController.reverse();
              } else {
                _scaffoldKey.currentState!.openDrawer();
                _animationController.forward();
              }
            },
          ),
          actions: [
            // QR Scanner Icon Button in AppBar
            IconButton(
              icon: Icon(Icons.qr_code_scanner),
              onPressed: _isScanning ? null : _scanQRCode,
              tooltip: 'Scan Product QR',
            ),
          ],
          systemOverlayStyle: SystemUiOverlayStyle.light,
          centerTitle: false,
        ),
        drawer: _buildAnimatedDrawer(colorScheme),
        body: _selectedIndex == 0
            ? Column(
          children: [
            // Banner for Offers (only show on the Shops screen)
            _buildOfferBanner(),
            // Rest of the content
            Expanded(
              child: _widgetOptions.elementAt(_selectedIndex),
            ),
          ],
        )
            : AnimatedSwitcher(
          duration: Duration(milliseconds: 300),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
          child: _widgetOptions.elementAt(_selectedIndex),
        ),
        // floatingActionButton: _showFab ? _buildFloatingActionButton() : null,
      ),
    );
  }

  Widget _buildOfferBanner() {
    return Container(
      height: 200, // Increased height for better visibility
      width: double.infinity,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _bannerController,
              itemCount: _banners.length,
              onPageChanged: (int page) {
                setState(() {
                  _currentBannerPage = page;
                });
              },
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: _navigateToOfferProducts,
                  child: Container(
                    margin: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          offset: Offset(0, 3),
                          blurRadius: 8.0,
                          spreadRadius: 1.0,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Banner Image with shimmer loading effect
                          ShaderMask(
                            shaderCallback: (rect) {
                              return LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Theme.of(context).colorScheme.primary.withOpacity(0.8),
                                  Colors.transparent,
                                ],
                              ).createShader(rect);
                            },
                            blendMode: BlendMode.srcATop,
                            child: Image.asset(
                              _banners[index]['image'],
                              fit: BoxFit.cover,
                              width: double.infinity,
                              errorBuilder: (context, error, stackTrace) {
                                // Improved fallback if image doesn't exist
                                return Container(
                                  color: Colors.grey[300],
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.image_not_supported,
                                        size: 50,
                                        color: Colors.grey[600],
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        "Image not available",
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          // Enhanced gradient overlay
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.4),
                                  Colors.black.withOpacity(0.7),
                                ],
                                stops: [0.5, 0.8, 1.0],
                              ),
                            ),
                          ),
                          // Content overlay with offer text
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: Container(
                              padding: EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Offer title
                                  Text(
                                    _banners[index]['title'] ?? "Special Offer",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      shadows: [
                                        Shadow(
                                          offset: Offset(0, 1),
                                          blurRadius: 3.0,
                                          color: Colors.black.withOpacity(0.5),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  // Offer description
                                  Text(
                                    _banners[index]['description'] ?? "Tap to view more details",
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.9),
                                      fontSize: 14,
                                      shadows: [
                                        Shadow(
                                          offset: Offset(0, 1),
                                          blurRadius: 2.0,
                                          color: Colors.black.withOpacity(0.5),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Top-right "OFFER" tag

                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          // Animated indicator dots
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _banners.length,
                    (index) => AnimatedContainer(
                  duration: Duration(milliseconds: 300),
                  width: _currentBannerPage == index ? 18 : 8,
                  height: 8,
                  margin: EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: _currentBannerPage == index
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.withOpacity(0.5),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

// Add this helper method to automatically scroll through banners
  void _setupBannerAutoScroll() {
    // Auto-scroll banner every 5 seconds
    Timer.periodic(Duration(seconds: 5), (Timer timer) {
      if (_banners.length < 2) return;

      if (_currentBannerPage < _banners.length - 1) {
        _currentBannerPage++;
      } else {
        _currentBannerPage = 0;
      }

      if (_bannerController.hasClients) {
        _bannerController.animateToPage(
          _currentBannerPage,
          duration: Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

// Don't forget to call this in initState:
// @override
// void initState() {
//   super.initState();
//   _setupBannerAutoScroll();
// }

// And dispose the timer in dispose():
// @override
// void dispose() {
//   _bannerController.dispose();
//   super.dispose();

  Widget _buildAnimatedDrawer(ColorScheme colorScheme) {
    return Drawer(
      elevation: 16.0,
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: colorScheme.primary,
              image: DecorationImage(
                image: AssetImage('assets/images/drawer_header_bg.jpg'),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  colorScheme.primary.withOpacity(0.8),
                  BlendMode.srcOver,
                ),
              ),
            ),
            child: Container(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white,
                    radius: 32,
                    child: Icon(
                      Icons.person,
                      size: 32,
                      color: colorScheme.primary,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'EasyShop',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Welcome back!',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _pageTitles.length,
              itemBuilder: (context, index) {
                return _buildDrawerItem(
                  icon: _pageIcons[index],
                  title: _pageTitles[index],
                  isSelected: _selectedIndex == index,
                  onTap: () {
                    _animationController.reverse();
                    _scaffoldKey.currentState!.closeDrawer();
                    _onItemTapped(index);
                  },
                );
              },
            ),
          ),
          // Special Offers option in drawer
          _buildDrawerItem(
            icon: Icons.local_offer,
            title: "Special Offers",
            isSelected: false,
            onTap: () {
              _animationController.reverse();
              _scaffoldKey.currentState!.closeDrawer();
              _navigateToOfferProducts();
            },
          ),
          // QR Scanner option in drawer
          _buildDrawerItem(
            icon: Icons.qr_code_scanner,
            title: "Scan Product QR",
            isSelected: false,
            onTap: () {
              _animationController.reverse();
              _scaffoldKey.currentState!.closeDrawer();
              _scanQRCode();
            },
          ),
          Divider(),
          ListTile(
            leading: Icon(Icons.settings),
            title: Text('Settings'),
            onTap: () {
              _animationController.reverse();
              _scaffoldKey.currentState!.closeDrawer();
              // TODO: Navigate to settings screen
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Settings coming soon')),
              );
            },
          ),
          ListTile(
            leading: Icon(Icons.help_outline),
            title: Text('Help & Support'),
            onTap: () {
              _animationController.reverse();
              _scaffoldKey.currentState!.closeDrawer();
              // TODO: Navigate to help screen
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Help & Support coming soon')),
              );
            },
          ),
          Container(
            padding: EdgeInsets.symmetric(vertical: 15, horizontal: 20),
            child: ElevatedButton.icon(
              icon: Icon(Icons.logout),
              label: Text('Logout'),
              onPressed: () {
                _animationController.reverse();
                _scaffoldKey.currentState!.closeDrawer();
                _showLogoutDialog();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                minimumSize: Size(double.infinity, 45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 200),
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isSelected ? Theme.of(context).colorScheme.primary.withOpacity(0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey[600],
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.black87,
          ),
        ),
        onTap: onTap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        dense: true,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
    );
  }

  Widget _buildFloatingActionButton() {
    Widget fab;

    // Different FAB for different screens
    switch (_selectedIndex) {
      case 0: // Shops
        fab = FloatingActionButton.extended(
          onPressed: _scanQRCode,
          icon: Icon(Icons.qr_code_scanner),
          label: Text('Scan QR'),
          tooltip: 'Scan product QR code',
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
        break;
      case 1: // Products
        fab = FloatingActionButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Filter products')),
            );
          },
          child: Icon(Icons.filter_alt),
          tooltip: 'Filter products',
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
        break;
      case 3: // Cart
        fab = FloatingActionButton.extended(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Proceed to checkout')),
            );
          },
          icon: Icon(Icons.payment),
          label: Text('Checkout'),
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
        break;
      case 4: // Orders
        fab = FloatingActionButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Track your orders')),
            );
          },
          child: Icon(Icons.local_shipping),
          tooltip: 'Track orders',
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
        break;
      case 5: // Complaints
        fab = FloatingActionButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Add new complaint')),
            );
          },
          child: Icon(Icons.add),
          tooltip: 'New complaint',
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
        break;
      default:
        fab = FloatingActionButton(
          onPressed: _scanQRCode,
          child: Icon(Icons.qr_code_scanner),
          tooltip: 'Scan QR code',
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
    }

    return AnimatedSwitcher(
      duration: Duration(milliseconds: 300),
      transitionBuilder: (Widget child, Animation<double> animation) {
        return ScaleTransition(
          scale: animation,
          child: child,
        );
      },
      child: fab,
    );
  }

  Future<bool?> _showExitConfirmationDialog() async {
    bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Row(
          children: [
            Icon(Icons.exit_to_app, color: Colors.red),
            SizedBox(width: 10),
            Text('Exit App'),
          ],
        ),
        content: Text('Are you sure you want to exit EasyShop?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Exit'),
          ),
        ],
      ),
    );

    // If the user confirms (result is true), navigate to LoginPage
    if (result == true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => LoginPage()),
      );
    }

    return result;
  }
}