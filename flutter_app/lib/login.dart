import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'dart:math';

// Import your other pages
import 'register.dart';
import 'user_home.dart';
import 'reset_password_page.dart'; // New page for OTP and password reset
import 'models/notification.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _forgotPasswordFormKey = GlobalKey<FormState>();
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _rememberMe = false;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _loadSavedUsername();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..forward();

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Interval(0.0, 0.8, curve: Curves.easeOut),
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: const Offset(0, 0),
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Interval(0.2, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    usernameController.dispose();
    passwordController.dispose();
    emailController.dispose();
    phoneController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedUsername() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUsername = prefs.getString('saved_username');
      final wasRemembered = prefs.getBool('remember_me') ?? false;

      if (savedUsername != null && wasRemembered) {
        setState(() {
          usernameController.text = savedUsername;
          _rememberMe = true;
        });
      }
    } catch (e) {
      print('Error loading saved username: $e');
    }
  }

  Future<void> _saveUsername() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberMe) {
        await prefs.setString('saved_username', usernameController.text);
        await prefs.setBool('remember_me', true);
      } else {
        await prefs.remove('saved_username');
        await prefs.setBool('remember_me', false);
      }
    } catch (e) {
      print('Error saving username: $e');
    }
  }

  Future<List<NotificationModel>> _fetchNotifications(String url, String lid) async {
    try {
      final response = await http.get(Uri.parse("$url/api/notifications/?lid=$lid"));
      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        final List<dynamic> notifications = jsonData['notifications'];
        return notifications.map((json) => NotificationModel.fromJson(json)).toList();
      } else {
        _showErrorMessage('Failed to fetch notifications: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      _showErrorMessage('Error fetching notifications: $e');
      return [];
    }
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _saveUsername();
      final sh = await SharedPreferences.getInstance();
      String username = usernameController.text.trim();
      String password = passwordController.text;
      String url = sh.getString("url") ?? "";

      if (url.isEmpty) {
        _showErrorMessage('Server URL is not configured. Please set it up first.');
        setState(() => _isLoading = false);
        return;
      }

      try {
        var response = await http.post(
          Uri.parse("$url/and_login"),
          body: {'username': username, 'password': password},
        );

        if (!mounted) return;

        if (response.statusCode == 200) {
          try {
            var jsonData = json.decode(response.body);
            String status = jsonData['status'].toString();

            if (status == "user") {
              String lid = jsonData['lid'].toString();
              await sh.setString("lid", lid);

              List<NotificationModel> notifications = await _fetchNotifications(url, lid);

              Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (_, __, ___) => UserHome(notifications: notifications),
                  transitionDuration: const Duration(milliseconds: 600),
                  transitionsBuilder: (_, animation, __, child) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(1.0, 0.0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                        child: child,
                      ),
                    );
                  },
                ),
              );
            } else {
              _showErrorMessage('Invalid username or password');
            }
          } catch (e) {
            _showErrorMessage('Error parsing server response: ${e.toString()}');
          }
        } else {
          _showErrorMessage('Server error (${response.statusCode}). Please try again later.');
        }
      } catch (e) {
        _showErrorMessage('Network error: ${e.toString()}');
      }
    } catch (e) {
      _showErrorMessage('Error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleForgotPassword() async {
    if (!_forgotPasswordFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final sh = await SharedPreferences.getInstance();
      String url = sh.getString("url") ?? "";

      if (url.isEmpty) {
        _showErrorMessage('Server URL is not configured. Please set it up first.');
        setState(() => _isLoading = false);
        return;
      }

      var response = await http.post(
        Uri.parse("$url/forgot_password"),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': emailController.text.trim(),
          'phone': phoneController.text.trim(),
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        var jsonData = json.decode(response.body);
        if (jsonData['status'] == 'success') {
          Navigator.of(context).pop(); // Close the dialog
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ResetPasswordPage(lid: jsonData['lid']),
            ),
          );
        } else {
          _showErrorMessage(jsonData['message']);
        }
      } else {
        _showErrorMessage('Server error (${response.statusCode}). Please try again later.');
      }
    } catch (e) {
      _showErrorMessage('Network error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showForgotPasswordDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final isVerySmallScreen = mediaQuery.size.height < 550;
        final isSmallScreen = mediaQuery.size.height < 700 && !isVerySmallScreen;
        final scaleFactor = isVerySmallScreen ? 0.7 : isSmallScreen ? 0.85 : 1.0;

        return AlertDialog(
          backgroundColor: Colors.white.withOpacity(0.9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: EdgeInsets.all(isVerySmallScreen ? 16 : 24),
          content: SingleChildScrollView(
            child: Form(
              key: _forgotPasswordFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Forgot Password',
                    style: GoogleFonts.poppins(
                      fontSize: isVerySmallScreen ? 18 : isSmallScreen ? 20 : 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: isVerySmallScreen ? 10 : 16),
                  _buildInputField(
                    controller: emailController,
                    hintText: 'Email',
                    prefixIcon: Icons.email_outlined,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your email';
                      }
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                    scaleFactor: scaleFactor,
                  ),
                  SizedBox(height: isVerySmallScreen ? 10 : 16),
                  _buildInputField(
                    controller: phoneController,
                    hintText: 'Phone Number',
                    prefixIcon: Icons.phone_outlined,
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your phone number';
                      }
                      if (!RegExp(r'^\+?[\d\s-]{10,15}$').hasMatch(value)) {
                        return 'Please enter a valid phone number';
                      }
                      return null;
                    },
                    scaleFactor: scaleFactor,
                  ),
                  SizedBox(height: isVerySmallScreen ? 10 : 16),
                  SizedBox(
                    width: double.infinity,
                    height: isVerySmallScreen ? 40 : isSmallScreen ? 48 : 52,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _handleForgotPassword,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        disabledBackgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isLoading
                          ? SizedBox(
                        width: 20 * scaleFactor,
                        height: 20 * scaleFactor,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      )
                          : Text(
                        'Send OTP',
                        style: GoogleFonts.poppins(
                          fontSize: isVerySmallScreen ? 14 : isSmallScreen ? 16 : 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showErrorMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        duration: Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenHeight = mediaQuery.size.height;
    final screenWidth = mediaQuery.size.width;
    final viewPadding = mediaQuery.viewPadding;

    final isVerySmallScreen = screenHeight < 550;
    final isSmallScreen = screenHeight < 700 && !isVerySmallScreen;

    final scaleFactor = isVerySmallScreen ? 0.7 : isSmallScreen ? 0.85 : 1.0;
    final verticalPadding = isVerySmallScreen ? 8.0 : isSmallScreen ? 12.0 : 16.0;
    final horizontalPadding = isVerySmallScreen ? 16.0 : 24.0;
    final contentSpacing = isVerySmallScreen ? 10.0 : isSmallScreen ? 16.0 : 24.0;
    final formPadding = isVerySmallScreen ? 16.0 : isSmallScreen ? 20.0 : 32.0;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF6200EE).withOpacity(0.8),
                    const Color(0xFF9D4EDD),
                    const Color(0xFFC77DFF),
                  ],
                ),
              ),
            ),
            Positioned(
              top: -100,
              right: -100,
              child: Opacity(
                opacity: 0.1,
                child: Image.asset(
                  'assets/pattern.png',
                  width: isVerySmallScreen ? 200 : isSmallScreen ? 250 : 300,
                  height: isVerySmallScreen ? 200 : isSmallScreen ? 250 : 300,
                ),
              ),
            ),
            Positioned(
              bottom: -50,
              left: -50,
              child: Opacity(
                opacity: 0.1,
                child: Image.asset(
                  'assets/pattern.png',
                  width: isVerySmallScreen ? 150 : isSmallScreen ? 180 : 250,
                  height: isVerySmallScreen ? 150 : isSmallScreen ? 180 : 250,
                ),
              ),
            ),
            ..._buildBubbles(count: isVerySmallScreen ? 5 : isSmallScreen ? 8 : 15),
            SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: mediaQuery.size.height - viewPadding.top - viewPadding.bottom,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: EdgeInsets.only(top: verticalPadding),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20 * scaleFactor),
                            padding: EdgeInsets.all(8 * scaleFactor),
                            onPressed: () {
                              Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (context) => Registration())
                              );
                            },
                          ),
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.shopping_cart_outlined,
                                  color: Colors.white,
                                  size: 24 * scaleFactor,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  "Easy Shop",
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 20 * scaleFactor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Opacity(opacity: 0, child: IconButton(
                            icon: Icon(Icons.arrow_back_ios_new, size: 20 * scaleFactor),
                            padding: EdgeInsets.all(8 * scaleFactor),
                            onPressed: () {},
                          )),
                        ],
                      ),
                    ),
                    SizedBox(height: contentSpacing),
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: SlideTransition(
                        position: _slideAnimation,
                        child: Form(
                          key: _formKey,
                          child: Container(
                            width: screenWidth > 600 ? 500 : double.infinity,
                            margin: EdgeInsets.only(bottom: contentSpacing),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 30,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Padding(
                                  padding: EdgeInsets.all(formPadding),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      TweenAnimationBuilder<double>(
                                        tween: Tween<double>(begin: 0, end: 1),
                                        duration: const Duration(milliseconds: 800),
                                        builder: (context, value, child) {
                                          return Transform.scale(
                                            scale: value,
                                            child: child,
                                          );
                                        },
                                        child: Container(
                                          width: 80 * scaleFactor,
                                          height: 80 * scaleFactor,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF0E6FF),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.lock_outline_rounded,
                                            size: 40 * scaleFactor,
                                            color: Theme.of(context).colorScheme.primary,
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: verticalPadding),
                                      ShaderMask(
                                        shaderCallback: (bounds) => LinearGradient(
                                          colors: [
                                            const Color(0xFF6200EE),
                                            const Color(0xFFC77DFF),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ).createShader(bounds),
                                        child: Text(
                                          "Welcome Back",
                                          style: GoogleFonts.poppins(
                                            fontSize: isVerySmallScreen ? 20 : isSmallScreen ? 22 : 24,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: verticalPadding / 2),
                                      Text(
                                        "Sign in to your account",
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: isVerySmallScreen ? 12 : isSmallScreen ? 13 : 14,
                                        ),
                                      ),
                                      SizedBox(height: contentSpacing),
                                      _buildInputField(
                                        controller: usernameController,
                                        hintText: "Username",
                                        prefixIcon: Icons.person_outline,
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return 'Please enter your username';
                                          }
                                          return null;
                                        },
                                        scaleFactor: scaleFactor,
                                      ),
                                      SizedBox(height: contentSpacing / 2),
                                      _buildInputField(
                                        controller: passwordController,
                                        hintText: "Password",
                                        prefixIcon: Icons.lock_outline,
                                        isPassword: true,
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return 'Please enter your password';
                                          }
                                          return null;
                                        },
                                        scaleFactor: scaleFactor,
                                      ),
                                      SizedBox(height: verticalPadding / 1.5),
                                      isVerySmallScreen
                                          ? Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              SizedBox(
                                                height: 20 * scaleFactor,
                                                width: 20 * scaleFactor,
                                                child: Checkbox(
                                                  value: _rememberMe,
                                                  onChanged: (value) {
                                                    setState(() {
                                                      _rememberMe = value ?? false;
                                                    });
                                                  },
                                                  activeColor: Theme.of(context).colorScheme.primary,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Remember me",
                                                style: TextStyle(
                                                  color: Colors.grey[700],
                                                  fontSize: 12 * scaleFactor,
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(height: 8),
                                          TextButton(
                                            onPressed: _showForgotPasswordDialog,
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            ),
                                            child: Text(
                                              "Forgot Password?",
                                              style: TextStyle(
                                                color: Theme.of(context).colorScheme.primary,
                                                fontWeight: FontWeight.w500,
                                                fontSize: 12 * scaleFactor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                          : Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              SizedBox(
                                                height: 24 * scaleFactor,
                                                width: 24 * scaleFactor,
                                                child: Checkbox(
                                                  value: _rememberMe,
                                                  onChanged: (value) {
                                                    setState(() {
                                                      _rememberMe = value ?? false;
                                                    });
                                                  },
                                                  activeColor: Theme.of(context).colorScheme.primary,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Remember me",
                                                style: TextStyle(
                                                  color: Colors.grey[700],
                                                  fontSize: isSmallScreen ? 12 : 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                          TextButton(
                                            onPressed: _showForgotPasswordDialog,
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            ),
                                            child: Text(
                                              "Forgot Password?",
                                              style: TextStyle(
                                                color: Theme.of(context).colorScheme.primary,
                                                fontWeight: FontWeight.w500,
                                                fontSize: isSmallScreen ? 12 : 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(height: contentSpacing),
                                      SizedBox(
                                        width: double.infinity,
                                        height: isVerySmallScreen ? 40 : isSmallScreen ? 48 : 52,
                                        child: ElevatedButton(
                                          onPressed: _isLoading ? null : _handleLogin,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Theme.of(context).colorScheme.primary,
                                            disabledBackgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.6),
                                            elevation: 8,
                                            shadowColor: Theme.of(context).colorScheme.primary.withOpacity(0.4),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(16),
                                            ),
                                          ),
                                          child: _isLoading
                                              ? SizedBox(
                                            width: 20 * scaleFactor,
                                            height: 20 * scaleFactor,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 3,
                                            ),
                                          )
                                              : Text(
                                            "Sign In",
                                            style: GoogleFonts.poppins(
                                              fontSize: isVerySmallScreen ? 11 : isSmallScreen ? 13 : 15,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                      SizedBox(height: contentSpacing),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            "Don't have an account? ",
                                            style: TextStyle(
                                              color: Colors.black,
                                              fontSize: isVerySmallScreen ? 11 : isSmallScreen ? 12 : 14,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              Navigator.pushReplacement(
                                                context,
                                                PageRouteBuilder(
                                                  pageBuilder: (_, __, ___) => Registration(),
                                                  transitionDuration: const Duration(milliseconds: 600),
                                                  transitionsBuilder: (_, animation, __, child) {
                                                    return FadeTransition(
                                                      opacity: animation,
                                                      child: SlideTransition(
                                                        position: Tween<Offset>(
                                                          begin: const Offset(1.0, 0.0),
                                                          end: Offset.zero,
                                                        ).animate(
                                                          CurvedAnimation(
                                                            parent: animation,
                                                            curve: Curves.easeOutCubic,
                                                          ),
                                                        ),
                                                        child: child,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              );
                                            },
                                            style: TextButton.styleFrom(
                                              padding: EdgeInsets.zero,
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                            ),
                                            child: Text(
                                              "Sign Up",
                                              style: TextStyle(
                                                color: Theme.of(context).colorScheme.primary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: isVerySmallScreen ? 11 : isSmallScreen ? 12 : 14,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(bottom: verticalPadding),
                      child: Text(
                        "Easy Shop v1.0.2",
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12 * scaleFactor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBubbles({int count = 20}) {
    final List<Widget> bubbles = [];
    final random = Random();
    final screenHeight = MediaQuery.of(context).size.height;
    final isVerySmallScreen = screenHeight < 550;
    final isSmallScreen = screenHeight < 700 && !isVerySmallScreen;

    for (int i = 0; i < count; i++) {
      final size = random.nextDouble() * (isVerySmallScreen ? 15 : isSmallScreen ? 20 : 30) + (isVerySmallScreen ? 8 : 10);

      final position = Offset(
        random.nextDouble() * MediaQuery.of(context).size.width,
        random.nextDouble() * MediaQuery.of(context).size.height,
      );

      bubbles.add(
        Positioned(
          left: position.dx,
          top: position.dy,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: Duration(milliseconds: 1000 + random.nextInt(2000)),
            builder: (context, value, child) {
              return Opacity(
                opacity: 0.1 * value,
                child: child,
              );
            },
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return bubbles;
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool isPassword = false,
    String? Function(String?)? validator,
    double scaleFactor = 1.0,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword && !_isPasswordVisible,
        style: TextStyle(
          fontSize: 14 * scaleFactor,
          color: Colors.black87,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: Colors.grey[400],
            fontSize: 14 * scaleFactor,
          ),
          filled: true,
          fillColor: Colors.white,
          prefixIcon: Container(
            margin: EdgeInsets.all(12 * scaleFactor),
            decoration: BoxDecoration(
              color: const Color(0xFFF0E6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              prefixIcon,
              color: const Color(0xFF6200EE),
              size: 20 * scaleFactor,
            ),
          ),
          suffixIcon: isPassword
              ? IconButton(
            icon: Icon(
              _isPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: Colors.grey[600],
              size: 20 * scaleFactor,
            ),
            onPressed: () {
              setState(() {
                _isPasswordVisible = !_isPasswordVisible;
              });
            },
          )
              : (controller.text.isNotEmpty
              ? IconButton(
            icon: Icon(
              Icons.clear,
              color: Colors.grey[600],
              size: 18 * scaleFactor,
            ),
            onPressed: () {
              controller.clear();
              setState(() {});
            },
          )
              : null),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          contentPadding: EdgeInsets.all(16 * scaleFactor),
        ),
        onChanged: (value) {
          setState(() {});
        },
        validator: validator,
      ),
    );
  }
}