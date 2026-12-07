import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/custom_button.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool isLoading = false;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final notificationProvider =
          Provider.of<NotificationProvider>(context, listen: false);

      await auth.signUp(
        emailController.text.trim(),
        passwordController.text.trim(),
        nameController.text.trim(),
      );

      final user = auth.user;
      if (user != null) {
        try {
          await auth.updateUserProfile(
            name: nameController.text.trim(),
            phone: phoneController.text.trim(),
          );
        } catch (e) {
          debugPrint('Post-signup profile update failed: $e');
        }

        try {
          await notificationProvider.sendNotificationToAdmin(
            title: 'New User Signup',
            body: 'New user ${nameController.text.trim()} '
                '(${emailController.text.trim()}) registered.',
          );
        } catch (e) {
          debugPrint('Signup admin notification failed: $e');
        }
      }

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      String errorMessage = 'Registration failed: ${e.toString()}';
      if (e.toString().contains('email-already-in-use')) {
        errorMessage = 'This email is already registered - try logging in instead.';
      } else if (e.toString().contains('weak-password')) {
        errorMessage = 'Password is too weak.';
      } else if (e.toString().contains('network-request-failed')) {
        errorMessage = 'Network error. Please check your connection.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text("Create Account")),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWideScreen = constraints.maxWidth > 600;
          final formWidth =
              isWideScreen ? constraints.maxWidth * 0.5 : constraints.maxWidth * 0.9;

          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isWideScreen ? 32 : 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: formWidth),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.hotel, size: 60, color: Colors.indigo),
                      const SizedBox(height: 20),
                      Text(
                        "Join Us!",
                        style: theme.textTheme.titleLarge
                            ?.copyWith(color: Colors.indigo),
                      ),
                      const SizedBox(height: 30),
                      CustomTextField(
                        controller: nameController,
                        label: "Full Name",
                        icon: Icons.person,
                        validator: (v) =>
                            v == null || v.isEmpty ? "Enter your name" : null,
                      ),
                      const SizedBox(height: 15),
                      CustomTextField(
                        controller: emailController,
                        label: "Email",
                        icon: Icons.email,
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) =>
                            v == null || !v.contains('@') ? "Enter valid email" : null,
                      ),
                      const SizedBox(height: 15),
                      CustomTextField(
                        controller: phoneController,
                        label: "Phone",
                        icon: Icons.phone,
                        keyboardType: TextInputType.phone,
                        validator: (v) =>
                            v == null || v.length < 10 ? "Enter valid phone number" : null,
                      ),
                      const SizedBox(height: 15),
                      CustomTextField(
                        controller: passwordController,
                        label: "Password",
                        icon: Icons.lock,
                        obscureText: true,
                        validator: (v) =>
                            v == null || v.length < 6 ? "Minimum 6 characters" : null,
                      ),
                      const SizedBox(height: 15),
                      CustomTextField(
                        controller: confirmPasswordController,
                        label: "Confirm Password",
                        icon: Icons.lock_outline,
                        obscureText: true,
                        validator: (v) {
                          if (v != passwordController.text) {
                            return "Passwords don't match";
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 30),
                      CustomButton(
                        label: "Sign Up",
                        onPressed: isLoading ? null : _register,
                        isLoading: isLoading,
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () =>
                            Navigator.pushReplacementNamed(context, '/login'),
                        child: const Text("Already have an account? Login"),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}