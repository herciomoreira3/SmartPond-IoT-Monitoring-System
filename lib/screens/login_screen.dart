// screens/login_screen.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../services/firebase_services.dart';
import 'home_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Helper: Cek apakah user adalah admin
  Future<bool> _isAdmin(String uid) async {
    try {
      final userDoc = await FirebaseServices.usersCollection.doc(uid).get();
      if (!userDoc.exists) return false;
      final data = userDoc.data() as Map<String, dynamic>;
      return data['role'] == 'admin';
    } catch (e) {
      debugPrint('Error checking admin role: $e');
      return false;
    }
  }

  // Helper: Cek apakah user punya akses ke minimal 1 device
  Future<bool> _hasAtLeastOneDevice(String uid) async {
    try {
      final query = await FirebaseServices.devicesCollection
          .where('allowedUsers', arrayContains: uid)
          .limit(1)
          .get();

      return query.docs.isNotEmpty;
    } catch (e) {
      debugPrint('Error checking device access: $e');
      return false;
    }
  }

  // Set OneSignal external user ID dengan logging detail
  Future<void> _setOneSignalUserId(String uid) async {
    try {
      debugPrint('=== DEBUG ONESIGNAL LOGIN ===');
      debugPrint('Mencoba login external ID: $uid');

      // Cek status sebelumnya
      final before = await OneSignal.User.getExternalId();
      debugPrint('External ID sebelum login: ${before ?? "null"}');

      // Login ke OneSignal (cara recommended v5+)
      await OneSignal.login(uid);

      // Cek setelah login
      final after = await OneSignal.User.getExternalId();
      debugPrint('External ID setelah login: ${after ?? "null"}');

      // Cek subscription status
      final subscribed = await OneSignal.User.pushSubscription.optedIn;
      debugPrint('Push subscription optedIn: $subscribed');
      debugPrint(
        'Push subscription ID: ${OneSignal.User.pushSubscription.id ?? "null"}',
      );

      debugPrint('=== END DEBUG ONESIGNAL ===');
    } catch (e) {
      debugPrint('GAGAL set OneSignal external ID: $e');
    }
  }

  // Login dengan email & password
  Future<void> _signInWithEmailAndPassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userCredential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      final user = userCredential.user;
      if (user == null) return;

      if (!user.emailVerified) {
        await FirebaseAuth.instance.signOut();
        setState(() {
          _errorMessage =
              'Please verify your email first. Check your inbox and spam folder.';
        });
        return;
      }

      // Tunggu sedikit agar subscription stabil, lalu set external ID
      await Future.delayed(const Duration(milliseconds: 800));
      await _setOneSignalUserId(user.uid);

      final isAdmin = await _isAdmin(user.uid);
      if (isAdmin) {
        _navigateToHome(isAdmin: true);
        return;
      }

      final hasDevice = await _hasAtLeastOneDevice(user.uid);
      if (!hasDevice) {
        await FirebaseAuth.instance.signOut();
        await OneSignal.logout(); // Hapus external ID jika gagal
        setState(() {
          _errorMessage =
              'Your account has not been assigned to any device yet. '
              'Please contact the admin to grant you access.';
        });
      } else {
        _navigateToHome(isAdmin: false);
      }
    } on FirebaseAuthException catch (e) {
      _handleAuthError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Login dengan Google
  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await GoogleSignIn().signOut();

      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final accepted = await _showTermsAgreementPopup(
        googleUser.email ?? 'your email',
      );
      if (!accepted) {
        await GoogleSignIn().signOut();
        return;
      }

      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final user = userCredential.user;
      if (user == null) return;

      // Buat document user jika baru
      final userDocSnap = await FirebaseServices.usersCollection
          .doc(user.uid)
          .get();
      if (!userDocSnap.exists) {
        await FirebaseServices.usersCollection.doc(user.uid).set({
          'email': user.email,
          'name': user.displayName ?? '',
          'photoUrl': user.photoURL,
          'role': 'user',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Tunggu sedikit lalu set external ID
      await Future.delayed(const Duration(milliseconds: 800));
      await _setOneSignalUserId(user.uid);

      final isAdmin = await _isAdmin(user.uid);
      if (isAdmin) {
        _navigateToHome(isAdmin: true);
      } else {
        final hasDevice = await _hasAtLeastOneDevice(user.uid);
        if (!hasDevice) {
          await FirebaseAuth.instance.signOut();
          await OneSignal.logout();
          setState(() {
            _errorMessage =
                'Your account has not been assigned to any device yet. '
                'Please contact the admin to grant you access.';
          });
        } else {
          _navigateToHome(isAdmin: false);
        }
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'Failed to sign in with Google.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'An unexpected error occurred.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _navigateToHome({required bool isAdmin}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Signed in successfully! ${isAdmin ? '(Admin)' : ''}'),
      ),
    );

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  void _handleAuthError(FirebaseAuthException e) {
    String message;
    switch (e.code) {
      case 'user-not-found':
        message = 'No account found with this email. Please sign up first.';
        break;
      case 'wrong-password':
        message = 'Incorrect password. Please try again.';
        break;
      case 'invalid-email':
        message = 'The email address is badly formatted.';
        break;
      case 'user-disabled':
        message = 'This account has been disabled.';
        break;
      case 'too-many-requests':
        message = 'Too many failed attempts. Please try again later.';
        break;
      default:
        message = 'An error occurred during login. Please try again.';
    }
    setState(() => _errorMessage = message);
  }

  Future<bool> _showTermsAgreementPopup(String email) async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              contentPadding: EdgeInsets.zero,
              titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              title: Column(
                children: [
                  Image.asset('assets/1.png', width: 80, height: 80),
                  const SizedBox(height: 16),
                  const Text(
                    'Terms & Agreement',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              content: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('You are signing in with:'),
                      const SizedBox(height: 8),
                      Text(
                        email,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'By continuing, you agree to the following:\n\n'
                        '• Terms of Service\n'
                        '• Privacy Policy\n'
                        '• Collection and use of your data for app features and improvements\n\n'
                        'Your account will be created and securely linked to this Google account.',
                        style: TextStyle(height: 1.6, fontSize: 14.5),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Accept',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Login'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),
                  Icon(Icons.lock_outline, size: 100, color: Colors.blue[700]),
                  const SizedBox(height: 40),

                  if (_errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        border: Border.all(color: Colors.red.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  EmailPasswordForm(
                    emailController: _emailController,
                    passwordController: _passwordController,
                    onSubmit: _signInWithEmailAndPassword,
                    isLoading: _isLoading,
                  ),

                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Don't have an account? "),
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => Dialog(
                              backgroundColor: Colors.transparent,
                              insetPadding: const EdgeInsets.all(20),
                              child: Container(
                                height:
                                    MediaQuery.of(context).size.height * 0.85,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: const RegisterScreen(),
                                ),
                              ),
                            ),
                          );
                        },
                        child: Text(
                          'Sign Up',
                          style: TextStyle(
                            color: Colors.blue[700],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text('OR', style: TextStyle(color: Colors.grey)),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),

                  const SizedBox(height: 20),

                  GoogleSignInButton(
                    onPressed: _isLoading ? null : _signInWithGoogle,
                    isLoading: _isLoading,
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Widget EmailPasswordForm (tidak berubah)
class EmailPasswordForm extends StatelessWidget {
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final VoidCallback onSubmit;
  final bool isLoading;

  const EmailPasswordForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.onSubmit,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextFormField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Please enter your email address';
            }
            return null;
          },
          decoration: InputDecoration(
            labelText: 'Email',
            hintText: 'example@email.com',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            prefixIcon: const Icon(Icons.email),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: passwordController,
          obscureText: true,
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your password';
            }
            return null;
          },
          decoration: InputDecoration(
            labelText: 'Password',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            prefixIcon: const Icon(Icons.lock),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: isLoading ? null : onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text(
                    'Sign In',
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
          ),
        ),
      ],
    );
  }
}

// Widget GoogleSignInButton (tidak berubah)
class GoogleSignInButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isLoading;

  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Image.asset(
                'assets/google_logo.png',
                height: 24,
                width: 24,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.g_mobiledata, size: 24),
              ),
        label: const Text(
          'Continue with Google',
          style: TextStyle(fontSize: 16, color: Colors.black87),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Colors.grey),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
