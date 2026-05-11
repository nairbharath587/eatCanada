import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  // Key used to validate the sign-up form.
  final _formKey = GlobalKey<FormState>();

  // Text controllers for capturing user input.
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // Firebase instances used for authentication and Firestore access.
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // When true, shows a loading spinner instead of the Sign Up button.
  bool _isLoading = false;

  @override
  void dispose() {
    // Dispose controllers to prevent memory leaks.
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    // Abort if form validation fails.
    if (!_formKey.currentState!.validate()) return;

    // Read and sanitize form values.
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final fullName = "$firstName $lastName";
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    // Show loading spinner.
    setState(() => _isLoading = true);

    try {
      // STEP 1: Create the user account in Firebase Authentication.
      // This creates an Auth user and returns its UID.
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = credential.user!.uid;

      // STEP 2: Check the "clients" collection to determine whether this new
      // user is an existing client. If so, retrieve their client number.
      final clientQuery = await _firestore
          .collection("clients")
          .where("EMAIL", isEqualTo: email) // Match on the EMAIL field
          .limit(1)
          .get();

      int? clientNumber;

      if (clientQuery.docs.isNotEmpty) {
        // If an existing client document matches, extract the CLIENT_NUMBER.
        final clientData = clientQuery.docs.first.data();
        if (clientData.containsKey("CLIENT_NUMBER")) {
          clientNumber = clientData["CLIENT_NUMBER"];
        }
      }

      // STEP 3: Create the new user document in Firestore.
      // If the email matched a client record, attach the same CLIENT_NUMBER
      // and mark them as 'client'. Otherwise, default to 'staff'.
      await _firestore.collection("users").doc(uid).set({
        "firstName": firstName,
        "lastName": lastName,
        "name": fullName,
        "email": email,

        // Assign role based on if they matched the client list.
        "role": clientNumber != null ? "client" : "staff",

        // Store the existing client number if matched.
        "CLIENT_NUMBER": clientNumber,

        "createdAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      // Show success message.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Account created successfully!"),
          backgroundColor: Colors.green,
        ),
      );

      // Return to the previous screen (likely the login page).
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      // If any Firebase Auth errors occur, show them to the user.
      _showError(e.message ?? "Sign-up failed.");
    } finally {
      // Hide loading spinner.
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Shows an error message in a Snackbar.
  void _showError(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Use the app's primary container color as background.
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          // Card containing the form.
          child: Card(
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(28),

              // Sign-up form.
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Title text
                    const Text(
                      'Create an Account',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 30),

                    // FIRST NAME FIELD
                    TextFormField(
                      controller: _firstNameController,
                      decoration: const InputDecoration(
                        labelText: "First Name",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? "Enter first name"
                          : null,
                    ),
                    const SizedBox(height: 20),

                    // LAST NAME FIELD
                    TextFormField(
                      controller: _lastNameController,
                      decoration: const InputDecoration(
                        labelText: "Last Name",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? "Enter last name"
                          : null,
                    ),
                    const SizedBox(height: 20),

                    // EMAIL FIELD
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: "Email",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.email),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Enter email";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // PASSWORD FIELD
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: "Password",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock),
                      ),
                      validator: (value) => value != null && value.length >= 6
                          ? null
                          : "Minimum 6 characters",
                    ),
                    const SizedBox(height: 20),

                    // CONFIRM PASSWORD FIELD
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: "Confirm Password",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.lock),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return "Passwords do not match";
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 30),

                    // SIGN UP BUTTON OR LOADING INDICATOR
                    _isLoading
                        ? const CircularProgressIndicator()
                        : SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _signUp,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                "Sign Up",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),

                    const SizedBox(height: 14),

                    // Back to Login link
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        "Already have an account? Login",
                        style: TextStyle(fontSize: 16, color: Colors.blue),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
