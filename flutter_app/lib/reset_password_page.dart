import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'login.dart';

class ResetPasswordPage extends StatefulWidget {
  final String lid;

  const ResetPasswordPage({Key? key, required this.lid}) : super(key: key);

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final TextEditingController otpController = TextEditingController();
  final TextEditingController newPasswordController = TextEditingController();
  final TextEditingController confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;

  Future<void> _handleResetPassword() async {
    if (!_formKey.currentState!.validate()) return;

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
        Uri.parse("$url/reset_password"),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'lid': widget.lid,
          'otp': otpController.text.trim(),
          'new_password': newPasswordController.text,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        var jsonData = json.decode(response.body);
        if (jsonData['status'] == 'success') {
          _showSuccessMessage('Password reset successfully');
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => LoginPage()),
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

  void _showSuccessMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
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
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Form(
                      key: _formKey,
                      child: Container(
                        width: screenWidth > 600 ? 500 : double.infinity,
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
                        child: Padding(
                          padding: EdgeInsets.all(formPadding),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'Reset Password',
                                style: GoogleFonts.poppins(
                                  fontSize: isVerySmallScreen ? 20 : isSmallScreen ? 22 : 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: verticalPadding),
                              Text(
                                'Enter the OTP sent to your email and your new password',
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: isVerySmallScreen ? 12 : isSmallScreen ? 13 : 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: contentSpacing),
                              _buildInputField(
                                controller: otpController,
                                hintText: 'OTP',
                                prefixIcon: Icons.vpn_key_outlined,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter the OTP';
                                  }
                                  if (!RegExp(r'^\d{6}$').hasMatch(value)) {
                                    return 'Please enter a valid 6-digit OTP';
                                  }
                                  return null;
                                },
                                scaleFactor: scaleFactor,
                              ),
                              SizedBox(height: contentSpacing / 2),
                              _buildInputField(
                                controller: newPasswordController,
                                hintText: 'New Password',
                                prefixIcon: Icons.lock_outline,
                                isPassword: true,
                                isPasswordVisible: _isPasswordVisible,
                                togglePasswordVisibility: () {
                                  setState(() {
                                    _isPasswordVisible = !_isPasswordVisible;
                                  });
                                },
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter a new password';
                                  }
                                  if (value.length < 6) {
                                    return 'Password must be at least 6 characters';
                                  }
                                  return null;
                                },
                                scaleFactor: scaleFactor,
                              ),
                              SizedBox(height: contentSpacing / 2),
                              _buildInputField(
                                controller: confirmPasswordController,
                                hintText: 'Confirm Password',
                                prefixIcon: Icons.lock_outline,
                                isPassword: true,
                                isPasswordVisible: _isConfirmPasswordVisible,
                                togglePasswordVisibility: () {
                                  setState(() {
                                    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                                  });
                                },
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please confirm your password';
                                  }
                                  if (value != newPasswordController.text) {
                                    return 'Passwords do not match';
                                  }
                                  return null;
                                },
                                scaleFactor: scaleFactor,
                              ),
                              SizedBox(height: contentSpacing),
                              SizedBox(
                                width: double.infinity,
                                height: isVerySmallScreen ? 40 : isSmallScreen ? 48 : 52,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _handleResetPassword,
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
                                    'Reset Password',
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

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    bool isPassword = false,
    bool isPasswordVisible = false,
    VoidCallback? togglePasswordVisibility,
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
        obscureText: isPassword && !isPasswordVisible,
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
              isPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: Colors.grey[600],
              size: 20 * scaleFactor,
            ),
            onPressed: togglePasswordVisibility,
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