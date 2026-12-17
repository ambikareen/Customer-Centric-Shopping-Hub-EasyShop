import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'dart:math';

// Import your other pages
import 'login.dart';

class Registration extends StatefulWidget {
  const Registration({Key? key}) : super(key: key);

  @override
  State<Registration> createState() => _RegistrationState();
}

class _RegistrationState extends State<Registration> with SingleTickerProviderStateMixin {
  // Form key
  final _formKey = GlobalKey<FormState>();

  // Text controllers for form fields
  final TextEditingController firstNameController = TextEditingController();
  final TextEditingController lastNameController = TextEditingController();
  final TextEditingController houseNameController = TextEditingController();
  final TextEditingController placeController = TextEditingController();
  final TextEditingController landmarkController = TextEditingController();
  final TextEditingController pincodeController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController = TextEditingController();

  // State variables
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  bool _acceptTerms = false;

  // Animation controllers
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Current step in stepper
  int _currentStep = 0;

  @override
  void initState() {
    super.initState();

    // Initialize animations
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..forward();

    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
      ),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: const Offset(0, 0),
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void dispose() {
    // Dispose controllers
    firstNameController.dispose();
    lastNameController.dispose();
    houseNameController.dispose();
    placeController.dispose();
    landmarkController.dispose();
    pincodeController.dispose();
    phoneController.dispose();
    emailController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  // Register user
  Future<void> _registerUser() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (!_acceptTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please accept the terms and conditions'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final sh = await SharedPreferences.getInstance();
      String url = sh.getString("url") ?? "";

      // Add a slight delay to show loading animation
      await Future.delayed(Duration(milliseconds: 1200));

      var response = await http.post(
        Uri.parse("$url/and_register"),
        body: {
          'first_name': firstNameController.text.trim(),
          'last_name': lastNameController.text.trim(),
          'house_name': houseNameController.text.trim(),
          'place': placeController.text.trim(),
          'landmark': landmarkController.text.trim(),
          'pincode': pincodeController.text.trim(),
          'phone': phoneController.text.trim(),
          'email': emailController.text.trim(),
          'username': usernameController.text.trim(),
          'password': passwordController.text,
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        var jsonData = json.decode(response.body);
        String status = jsonData['status'].toString();

        if (status == "success") {
          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Registration successful! Please log in.'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );

          // Navigate to login page
          await Future.delayed(Duration(seconds: 1));

          Navigator.pushReplacement(
            context,
            PageRouteBuilder(
              pageBuilder: (_, __, ___) => const LoginPage(),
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
        } else if (status == "username_taken") {
          _showErrorMessage('Username already taken. Please choose another.');
        } else if (status == "email_taken") {
          _showErrorMessage('Email already registered. Please use another email or try logging in.');
        } else {
          _showErrorMessage('Registration failed. Please try again.');
        }
      } else {
        _showErrorMessage('Server error. Please try again later.');
      }
    } catch (e) {
      _showErrorMessage('Connection error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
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

  // Build input field widget
  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    TextInputType? keyboardType,
    bool isPassword = false,
    bool isConfirmPassword = false,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: isPassword ? (isConfirmPassword ? !_isConfirmPasswordVisible : !_isPasswordVisible) : false,
      maxLength: maxLength,
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: Icon(
          prefixIcon,
          color: Theme.of(context).colorScheme.primary,
        ),
        suffixIcon: isPassword
            ? IconButton(
          icon: Icon(
            (isConfirmPassword ? _isConfirmPasswordVisible : _isPasswordVisible)
                ? Icons.visibility
                : Icons.visibility_off,
            color: Theme.of(context).colorScheme.primary,
          ),
          onPressed: () {
            setState(() {
              if (isConfirmPassword) {
                _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
              } else {
                _isPasswordVisible = !_isPasswordVisible;
              }
            });
          },
        )
            : null,
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.redAccent,
            width: 2,
          ),
        ),
        contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        hintStyle: TextStyle(
          color: Colors.grey[500],
          fontSize: 14,
        ),
      ),
      style: TextStyle(
        fontSize: 14,
        color: Colors.grey[800],
      ),
    );
  }

  // Build floating bubbles effect
  List<Widget> _buildBubbles() {
    return List.generate(8, (index) {
      final random = Random(index);
      final size = 30.0 + random.nextDouble() * 40;
      return AnimatedPositioned(
        duration: Duration(seconds: 10 + random.nextInt(10)),
        top: random.nextDouble() * MediaQuery.of(context).size.height,
        left: random.nextDouble() * MediaQuery.of(context).size.width,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.1),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withOpacity(0.1),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background gradient with mesh pattern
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

          // Animated background patterns
          Positioned(
            top: -100,
            right: -100,
            child: Opacity(
              opacity: 0.1,
              child: Image.asset(
                'assets/pattern.png',
                width: 400,
                height: 400,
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
                width: 300,
                height: 300,
              ),
            ),
          ),

          // Floating bubbles effect
          ..._buildBubbles(),

          // App bar with logo
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.arrow_back_ios_new, color: Colors.white),
                onPressed: () {
                  Navigator.pop(context);
                },
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    "Easy Shop",
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 24,
                    ),
                  ),
                ],
              ),
              centerTitle: true,
            ),
          ),

          // Main Content with Stepper
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24.0, 80.0, 24.0, 24.0),
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: Form(
                      key: _formKey,
                      child: Container(
                        width: MediaQuery.of(context).size.width > 600
                            ? 600
                            : double.infinity,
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
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  // Header with animated icon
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
                                      width: 100,
                                      height: 100,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0E6FF),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.person_add_alt_1_rounded,
                                        size: 50,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),

                                  // Title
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
                                      "Create Account",
                                      style: GoogleFonts.poppins(
                                        fontSize: 28,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 12),

                                  // Subtitle
                                  Text(
                                    "Complete the form to get started",
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 16,
                                    ),
                                  ),

                                  const SizedBox(height: 24),

                                  // Stepper
                                  Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: ColorScheme.fromSwatch().copyWith(
                                        primary: Theme.of(context).colorScheme.primary,
                                        secondary: Theme.of(context).colorScheme.secondary,
                                      ),
                                    ),
                                    child: Stepper(
                                      type: StepperType.vertical,
                                      currentStep: _currentStep,
                                      onStepContinue: () {
                                        // Validate current step before moving to next
                                        bool isValid = true;

                                        if (_currentStep == 0) {
                                          if (firstNameController.text.isEmpty ||
                                              lastNameController.text.isEmpty ||
                                              emailController.text.isEmpty) {
                                            isValid = false;
                                            _showErrorMessage('Please fill all required fields');
                                          } else if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(emailController.text)) {
                                            isValid = false;
                                            _showErrorMessage('Please enter a valid email address');
                                          }
                                        } else if (_currentStep == 1) {
                                          if (houseNameController.text.isEmpty ||
                                              placeController.text.isEmpty ||
                                              pincodeController.text.isEmpty ||
                                              phoneController.text.isEmpty) {
                                            isValid = false;
                                            _showErrorMessage('Please fill all required fields');
                                          } else if (!RegExp(r'^\d{6}$').hasMatch(pincodeController.text)) {
                                            isValid = false;
                                            _showErrorMessage('Pincode must be 6 digits');
                                          } else if (!RegExp(r'^\d{10}$').hasMatch(phoneController.text)) {
                                            isValid = false;
                                            _showErrorMessage('Phone number must be 10 digits');
                                          }
                                        }

                                        if (isValid) {
                                          setState(() {
                                            if (_currentStep < 2) {
                                              _currentStep += 1;
                                            } else {
                                              // On last step, submit the form
                                              _registerUser();
                                            }
                                          });
                                        }
                                      },
                                      onStepCancel: () {
                                        setState(() {
                                          if (_currentStep > 0) {
                                            _currentStep -= 1;
                                          }
                                        });
                                      },
                                      controlsBuilder: (context, details) {
                                        return Padding(
                                          padding: const EdgeInsets.only(top: 20.0),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: ElevatedButton(
                                                  onPressed: details.onStepContinue,
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                                    padding: EdgeInsets.all(16),
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    _currentStep == 2 ? (_isLoading ? "Processing..." : "Create Account") : "Continue",
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              if (_currentStep > 0) ...[
                                                SizedBox(width: 12),
                                                Expanded(
                                                  child: OutlinedButton(
                                                    onPressed: details.onStepCancel,
                                                    style: OutlinedButton.styleFrom(
                                                      padding: EdgeInsets.all(16),
                                                      side: BorderSide(
                                                        color: Theme.of(context).colorScheme.primary,
                                                      ),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      "Back",
                                                      style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight: FontWeight.w600,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        );
                                      },
                                      steps: [
                                        // Step 1: Personal Information
                                        Step(
                                          title: Text(
                                            "Personal Information",
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          content: Column(
                                            children: [
                                              // First Name
                                              _buildInputField(
                                                controller: firstNameController,
                                                hintText: "First Name",
                                                prefixIcon: Icons.person_outline,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your first name';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Last Name
                                              _buildInputField(
                                                controller: lastNameController,
                                                hintText: "Last Name",
                                                prefixIcon: Icons.person_outline,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your last name';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Email
                                              _buildInputField(
                                                controller: emailController,
                                                hintText: "Email Address",
                                                prefixIcon: Icons.email_outlined,
                                                keyboardType: TextInputType.emailAddress,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your email';
                                                  }
                                                  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
                                                    return 'Please enter a valid email address';
                                                  }
                                                  return null;
                                                },
                                              ),
                                            ],
                                          ),
                                          isActive: _currentStep >= 0,
                                          state: _currentStep > 0 ? StepState.complete : StepState.indexed,
                                        ),

                                        // Step 2: Address and Contact
                                        Step(
                                          title: Text(
                                            "Address & Contact",
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          content: Column(
                                            children: [
                                              // House Name
                                              _buildInputField(
                                                controller: houseNameController,
                                                hintText: "House Name",
                                                prefixIcon: Icons.home_outlined,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your house name';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Place
                                              _buildInputField(
                                                controller: placeController,
                                                hintText: "Place",
                                                prefixIcon: Icons.place_outlined,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your place';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Landmark
                                              _buildInputField(
                                                controller: landmarkController,
                                                hintText: "Landmark (Optional)",
                                                prefixIcon: Icons.location_on_outlined,
                                              ),
                                              SizedBox(height: 16),

                                              // Pincode
                                              _buildInputField(
                                                controller: pincodeController,
                                                hintText: "Pincode",
                                                prefixIcon: Icons.pin_outlined,
                                                keyboardType: TextInputType.number,
                                                maxLength: 6,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your pincode';
                                                  }
                                                  if (!RegExp(r'^\d{6}$').hasMatch(value)) {
                                                    return 'Pincode must be 6 digits';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Phone
                                              _buildInputField(
                                                controller: phoneController,
                                                hintText: "Phone Number",
                                                prefixIcon: Icons.phone_outlined,
                                                keyboardType: TextInputType.phone,
                                                maxLength: 10,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter your phone number';
                                                  }
                                                  if (!RegExp(r'^\d{10}$').hasMatch(value)) {
                                                    return 'Phone number must be 10 digits';
                                                  }
                                                  return null;
                                                },
                                              ),
                                            ],
                                          ),
                                          isActive: _currentStep >= 1,
                                          state: _currentStep > 1 ? StepState.complete : StepState.indexed,
                                        ),

                                        // Step 3: Account Setup
                                        Step(
                                          title: Text(
                                            "Account Setup",
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                          content: Column(
                                            children: [
                                              // Username
                                              _buildInputField(
                                                controller: usernameController,
                                                hintText: "Username",
                                                prefixIcon: Icons.account_circle_outlined,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter a username';
                                                  }
                                                  if (value.length < 4) {
                                                    return 'Username must be at least 4 characters';
                                                  }
                                                  if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(value)) {
                                                    return 'Username can only contain letters, numbers, and underscores';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Password
                                              _buildInputField(
                                                controller: passwordController,
                                                hintText: "Password",
                                                prefixIcon: Icons.lock_outline,
                                                isPassword: true,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please enter a password';
                                                  }
                                                  if (value.length < 6) {
                                                    return 'Password must be at least 6 characters';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 16),

                                              // Confirm Password
                                              _buildInputField(
                                                controller: confirmPasswordController,
                                                hintText: "Confirm Password",
                                                prefixIcon: Icons.lock_outline,
                                                isPassword: true,
                                                isConfirmPassword: true,
                                                validator: (value) {
                                                  if (value == null || value.isEmpty) {
                                                    return 'Please confirm your password';
                                                  }
                                                  if (value != passwordController.text) {
                                                    return 'Passwords do not match';
                                                  }
                                                  return null;
                                                },
                                              ),
                                              SizedBox(height: 24),

                                              // Terms and Conditions
                                              Row(
                                                children: [
                                                  SizedBox(
                                                    height: 24,
                                                    width: 24,
                                                    child: Checkbox(
                                                      value: _acceptTerms,
                                                      onChanged: (value) {
                                                        setState(() {
                                                          _acceptTerms = value ?? false;
                                                        });
                                                      },
                                                      activeColor: Theme.of(context).colorScheme.primary,
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(4),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: RichText(
                                                      text: TextSpan(
                                                        text: 'I agree to the ',
                                                        style: TextStyle(color: Colors.grey[700]),
                                                        children: [
                                                          TextSpan(
                                                            text: 'Terms of Service',
                                                            style: TextStyle(
                                                              color: Theme.of(context).colorScheme.primary,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                          TextSpan(
                                                            text: ' and ',
                                                            style: TextStyle(color: Colors.grey[700]),
                                                          ),
                                                          TextSpan(
                                                            text: 'Privacy Policy',
                                                            style: TextStyle(
                                                              color: Theme.of(context).colorScheme.primary,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),

                                              if (_isLoading)
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 24.0),
                                                  child: Center(
                                                    child: CircularProgressIndicator(),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          isActive: _currentStep >= 2,
                                          state: _currentStep > 2 ? StepState.complete : StepState.indexed,
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Login Link
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "Already have an account? ",
                                          style: TextStyle(
                                            color: Colors.grey[700],
                                            fontSize: 14,
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            Navigator.pushReplacement(
                                              context,
                                              PageRouteBuilder(
                                                pageBuilder: (_, __, ___) => const LoginPage(),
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
                                            "Sign In",
                                            style: TextStyle(
                                              color: Theme.of(context).colorScheme.primary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}