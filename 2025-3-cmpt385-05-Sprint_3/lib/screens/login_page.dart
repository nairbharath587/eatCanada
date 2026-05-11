import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Login Page
///
/// Handles:
///  • Email + password login ONLY (ID login removed)
///  • Firebase Authentication
///  • Fetching user role from Firestore
///  • Routing based on role
///  • Forgot-password email reset
///
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // ---------------------------------------------------------------------------
  // FORM STATE + TEXT CONTROLLERS
  // ---------------------------------------------------------------------------

  /// Form key used to validate fields before login.
  final _formKey = GlobalKey<FormState>();

  /// Controller for the email input field.
  final TextEditingController _emailController = TextEditingController();

  /// Controller for the password input field.
  final TextEditingController _passwordController = TextEditingController();

  // ---------------------------------------------------------------------------
  // FIREBASE INSTANCES
  // ---------------------------------------------------------------------------

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Tracks when a login operation is running.
  bool _isLoading = false;

  @override
  void dispose() {
    // Clean up controllers to prevent memory leaks.
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // LOGIN LOGIC (EMAIL ONLY)
  // ---------------------------------------------------------------------------

  /// Logs the user in using email + password.
  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    try {
      // -------------------------------
      // STEP 1: Firebase Auth login
      // -------------------------------
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;

      // -------------------------------
      // STEP 2: Fetch user Firestore profile
      // -------------------------------
      final doc = await _firestore.collection("users").doc(uid).get();

      if (!doc.exists) {
        await _auth.signOut();
        _showError("User profile not found.");
        return;
      }

      final data = doc.data()!;

      // -------------------------------
      // STEP 3: Check account activity
      // -------------------------------
      // If the field does not exist → default to TRUE (user allowed)
      final isActive = (data["isActive"] is bool) ? data["isActive"] : true;

      if (!isActive) {
        // Disabled account → block login
        await _auth.signOut();
        _showError("This account has been disabled. Contact an administrator.");
        return;
      }

      // -------------------------------
      // STEP 4: Check user role
      // -------------------------------
      final role = (data["role"] ?? "").toString();

      if (role.isEmpty) {
        await _auth.signOut();
        _showError("Account not approved by admin.");
        return;
      }

      // -------------------------------
      // STEP 5: Navigate to home
      // -------------------------------
      _navigateByRole(role);
    } on FirebaseAuthException catch (e) {
      _showError(e.message ?? "Login failed.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------------------------------------------------------------------------
  // FORGOT PASSWORD (EMAIL ONLY)
  // ---------------------------------------------------------------------------

  /// Sends a Firebase password-reset email.
  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      _showError("Enter your email to reset password.");
      return;
    }

    try {
      await _auth.sendPasswordResetEmail(email: email);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Reset email sent to $email"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _showError("Failed to send password reset email.");
    }
  }

  // ---------------------------------------------------------------------------
  // ROLE-BASED NAVIGATION
  // ---------------------------------------------------------------------------

  /// Sends users to the correct home page depending on their role.
  void _navigateByRole(String role) {
    final routes = {
      "admin": "/adminHome",
      "staff": "/staffHome",
      "volunteer": "/volunteerHome",
      "client": "/clientHome",
    };

    if (!routes.containsKey(role)) {
      _showError("Unknown role: $role");
      return;
    }

    Navigator.pushNamedAndRemoveUntil(context, routes[role]!, (_) => false);
  }

  // ---------------------------------------------------------------------------
  // ERROR HANDLING
  // ---------------------------------------------------------------------------

  /// Shows an error message using a red SnackBar.
  void _showError(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  //----------------------------------------------------------------
                  // HEADER TITLE
                  //----------------------------------------------------------------
                  const Text(
                    'Welcome to eatCanada!',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),

                  const SizedBox(height: 30),

                  //----------------------------------------------------------------
                  // EMAIL INPUT FIELD
                  //----------------------------------------------------------------
                  TextFormField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.email),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? "Enter email" : null,
                  ),

                  const SizedBox(height: 20),

                  //----------------------------------------------------------------
                  // PASSWORD FIELD
                  //----------------------------------------------------------------
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.lock),
                    ),
                    validator: (v) =>
                        v == null || v.isEmpty ? "Enter password" : null,
                  ),

                  const SizedBox(height: 30),

                  //----------------------------------------------------------------
                  // LOGIN BUTTON
                  //----------------------------------------------------------------
                  _isLoading
                      ? const CircularProgressIndicator()
                      : ElevatedButton(
                          onPressed: _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            minimumSize: const Size(double.infinity, 48),
                          ),
                          child: const Text(
                            "Login",
                            style: TextStyle(color: Colors.white, fontSize: 18),
                          ),
                        ),

                  const SizedBox(height: 16),

                  //----------------------------------------------------------------
                  // FORGOT PASSWORD BUTTON
                  //----------------------------------------------------------------
                  TextButton(
                    onPressed: _forgotPassword,
                    child: const Text(
                      "Forgot your password?",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  //----------------------------------------------------------------
                  // SIGN UP LINK
                  //----------------------------------------------------------------
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/signup'),
                    child: const Text(
                      "Don't have an account? Sign up",
                      style: TextStyle(fontSize: 16, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
