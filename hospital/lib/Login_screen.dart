import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:hospital/bottombar.dart';
import 'package:hospital/services/healthnova_api.dart';
import 'package:hospital/singup_Screen.dart';
import 'package:hospital/widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formkey = GlobalKey<FormState>();
  final emailcontroller = TextEditingController();
  final passwordcontroller = TextEditingController();
  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    emailcontroller.dispose();
    passwordcontroller.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formkey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await HealthNovaApi.login(emailcontroller.text, passwordcontroller.text);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => bottom_screen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      showMessage(context, errorText(error), error: true);
      setState(() => _loading = false);
    }
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      suffixIcon: suffix,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formkey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: BrandWordmark(),
                    ),
                    const SizedBox(height: 48),
                    const Text('Sign in', style: AppText.pageTitle),
                    const SizedBox(height: 8),
                    const Text(
                      'See your appointments, book a doctor and check your health risk',
                      style: AppText.secondary,
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      controller: emailcontroller,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return "Please enter email";
                        }

                        if (!RegExp(
                          r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,}$',
                        ).hasMatch(value.trim())) {
                          return "Enter a valid email";
                        }

                        return null;
                      },
                      decoration: _decoration("Email", Icons.mail_outline),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                    ),

                    const SizedBox(height: 16),

                    // Only "is it filled in" is checked here. The strength rules
                    // belong to sign-up; the backend decides whether it is right.
                    TextFormField(
                      controller: passwordcontroller,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Please enter password";
                        }
                        return null;
                      },
                      decoration: _decoration(
                        "Password",
                        Icons.lock_outline,
                        suffix: IconButton(
                          tooltip: _hidePassword ? 'Show password' : 'Hide password',
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                      obscureText: _hidePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _loading ? null : _login(),
                      autofillHints: const [AutofillHints.password],
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _loading ? null : _login,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text("Login"),
                    ),
                    const SizedBox(height: 24),
                    Text.rich(
                      textAlign: TextAlign.center,
                      TextSpan(
                        style: AppText.secondary,
                        children: <TextSpan>[
                          const TextSpan(text: "New to HealthNova? "),
                          TextSpan(
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SingupScreen(),
                                  ),
                                );
                              },
                            text: "Create an account",
                            style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w500,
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
    );
  }
}
