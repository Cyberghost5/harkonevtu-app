import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../providers/app_config_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../navigation/main_navigation_shell.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import 'otp_verification_screen.dart';
import 'complete_profile_screen.dart';

import '../widgets/clay_container.dart';
import '../widgets/clay_button.dart';
import '../widgets/clay_text_field.dart';
import '../widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  final Function(Widget) onNavigate;
  final VoidCallback? onLoginSuccess;
  final String? initialEmail;
  final bool isSessionLocked;

  const LoginScreen({
    super.key,
    required this.onNavigate,
    this.onLoginSuccess,
    this.initialEmail,
    this.isSessionLocked = false,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.trim().isNotEmpty) {
      _loginController.text = widget.initialEmail!.trim();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_loginController.text.isEmpty && mounted) {
          final authProvider = Provider.of<AuthProvider>(context, listen: false);
          final cachedEmail = authProvider.user?.email;
          if (cachedEmail != null && cachedEmail.isNotEmpty) {
            setState(() {
              _loginController.text = cachedEmail;
            });
          }
        }
      });
    }

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final result = await authProvider.loginDetailed(
      _loginController.text.trim(),
      _passwordController.text,
    );

    if (!mounted) return;

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Login successful! Welcome back.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
      if (result.isNewUser && !authProvider.isProfileComplete) {
        widget.onNavigate(
          CompleteProfileScreen(
            onNavigate: widget.onNavigate,
            onCompleteSuccess: widget.onLoginSuccess,
          ),
        );
      } else {
        _navigatePostAuth();
      }
    } else if (result.requiresVerification) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message.isNotEmpty
                ? result.message
                : 'Account unverified. A new OTP verification code has been sent to your email.',
          ),
          backgroundColor: Colors.amber.shade800,
          duration: const Duration(seconds: 4),
        ),
      );
      widget.onNavigate(
        OtpVerificationScreen(
          email: result.email ?? _loginController.text.trim(),
          onNavigate: widget.onNavigate,
          onVerificationSuccess: () {
            if (widget.onLoginSuccess != null) {
              widget.onLoginSuccess!();
            }
          },
        ),
      );
    } else {
      final errorMsg = authProvider.errorMessage ?? 'Login failed. Please check credentials.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  void _navigatePostAuth() async {
    final dashboardProvider = Provider.of<DashboardProvider>(context, listen: false);

    await dashboardProvider.fetchDashboardData();
    if (!mounted) return;

    widget.onNavigate(MainNavigationShell(onNavigate: widget.onNavigate));
    if (widget.onLoginSuccess != null) {
      widget.onLoginSuccess!();
    }
  }

  void _handleBiometricsLogin() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    final authenticated = await authProvider.authenticateWithBiometrics();
    if (!mounted) return;

    if (authenticated) {
      if (authProvider.isAuthenticated) {
        _navigatePostAuth();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Biometric verified! Please login with your password once to refresh token.'),
            backgroundColor: Colors.amber,
          ),
        );
      }
    }
  }

  void _handleGoogleSignIn() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final configProvider = Provider.of<AppConfigProvider>(context, listen: false);

    final result = await authProvider.signInWithGoogle(
      serverClientId: configProvider.googleClientId,
    );
    if (!mounted) return;

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Login successful! Welcome back.'),
          backgroundColor: Color(0xFF10B981),
        ),
      );
      if (result.isNewUser && !authProvider.isProfileComplete) {
        widget.onNavigate(
          CompleteProfileScreen(
            onNavigate: widget.onNavigate,
            onCompleteSuccess: widget.onLoginSuccess,
          ),
        );
      } else {
        _navigatePostAuth();
      }
    } else if (result.message != 'Google Sign-In cancelled.') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Widget _buildInitialsAvatar(String displayName, Color primaryColor) {
    final initials = _getInitials(displayName);
    return Container(
      height: 84,
      width: 84,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            primaryColor,
            primaryColor.withValues(alpha: 0.75),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: initials.isNotEmpty
          ? Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            )
          : const Icon(Icons.person_rounded, size: 42, color: Colors.white),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final configProvider = Provider.of<AppConfigProvider>(context);
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cachedUser = authProvider.user;
    final showUserAvatar = widget.isSessionLocked || cachedUser != null;
    final rawName = cachedUser?.name.trim() ?? '';
    final rawUsername = cachedUser?.username.trim() ?? '';
    final displayName = rawName.isNotEmpty ? rawName : rawUsername;
    final avatarUrl = cachedUser?.avatar;
    final hasAvatarUrl = avatarUrl != null &&
        avatarUrl.isNotEmpty &&
        (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28.0),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Animated 3D Floating User Avatar (when locked/cached) or App Logo
                  Center(
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: showUserAvatar
                          ? Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClayContainer(
                                  borderRadius: 60,
                                  depth: 16,
                                  spread: 3,
                                  padding: const EdgeInsets.all(6),
                                  color: isDark ? const Color(0xFF1B2436) : Colors.white,
                                  child: ClipOval(
                                    child: hasAvatarUrl
                                        ? CachedNetworkImage(
                                            imageUrl: avatarUrl,
                                            height: 84,
                                            width: 84,
                                            fit: BoxFit.cover,
                                            placeholder: (_, _) => _buildInitialsAvatar(displayName, primaryColor),
                                            errorWidget: (_, _, _) => _buildInitialsAvatar(displayName, primaryColor),
                                          )
                                        : _buildInitialsAvatar(displayName, primaryColor),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    height: 28,
                                    width: 28,
                                    decoration: BoxDecoration(
                                      color: primaryColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isDark ? const Color(0xFF0F172A) : Colors.white,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.lock_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ClayContainer(
                              borderRadius: 60,
                              depth: 16,
                              spread: 3,
                              padding: const EdgeInsets.all(18),
                              color: isDark ? const Color(0xFF1B2436) : Colors.white,
                              child: configProvider.config?.logo1Url != null &&
                                      configProvider.config!.logo1Url!.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(50),
                                      child: CachedNetworkImage(
                                        imageUrl: configProvider.config!.logo1Url!,
                                        height: 60,
                                        width: 60,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => Icon(Icons.bolt_rounded, size: 60, color: primaryColor),
                                      ),
                                    )
                                  : Icon(Icons.bolt_rounded, size: 60, color: primaryColor),
                            ),
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(
                    showUserAvatar && displayName.isNotEmpty ? displayName : 'Welcome Back',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isSessionLocked
                        ? 'Session locked due to inactivity. Enter your password or use biometrics to unlock.'
                        : (showUserAvatar
                            ? 'Welcome back! Enter your password or use biometrics to access ${configProvider.appName}'
                            : 'Sign in to access your ${configProvider.appName} account'),
                    style: TextStyle(
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 36),

                  // Login Input (Email or Phone) in 3D Recessed ClayTextField
                  ClayTextField(
                    controller: _loginController,
                    keyboardType: TextInputType.emailAddress,
                    labelText: 'Email or Phone Number',
                    prefixIcon: const Icon(Icons.person_outline_rounded, color: Color(0xFF94A3B8)),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your email or phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // Password Input in 3D Recessed ClayTextField
                  ClayTextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF94A3B8)),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: const Color(0xFF94A3B8),
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password';
                      }
                      return null;
                    },
                  ),

                  // Forgot Password Link
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        widget.onNavigate(
                          ForgotPasswordScreen(onNavigate: widget.onNavigate),
                        );
                      },
                      child: Text(
                        'Forgot Password?',
                        style: TextStyle(color: primaryColor, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Submit Button in 3D ClayButton
                  ClayButton(
                    text: 'Sign In',
                    icon: Icons.login_rounded,
                    isLoading: authProvider.isLoading,
                    onPressed: authProvider.isLoading ? null : _handleLogin,
                  ),

                  // Biometrics Login Button in 3D ClayButton (Only visible when activated in Settings)
                  if (authProvider.isBiometricAvailable && authProvider.isBiometricEnabled) ...[
                    const SizedBox(height: 16),
                    ClayButton(
                      text: 'Quick Biometric Login',
                      icon: Icons.fingerprint_rounded,
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                      textColor: primaryColor,
                      onPressed: _handleBiometricsLogin,
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Divider with "or continue with"
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          thickness: 1,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'or continue with',
                          style: TextStyle(
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          thickness: 1,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Google Sign-In Button
                  GoogleSignInButton(
                    isLoading: authProvider.isLoading,
                    onPressed: authProvider.isLoading ? null : _handleGoogleSignIn,
                  ),

                  const SizedBox(height: 32),

                  // Register Footer Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Color(0xFF94A3B8)),
                      ),
                      GestureDetector(
                        onTap: () {
                          widget.onNavigate(
                            RegisterScreen(
                              onNavigate: widget.onNavigate,
                              onLoginSuccess: widget.onLoginSuccess,
                            ),
                          );
                        },
                        child: Text(
                          'Register',
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.bold,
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
    );
  }
}
