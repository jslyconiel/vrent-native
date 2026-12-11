import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/glass_panel.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  final _auth = AuthService();

  bool _isLogin = true;
  bool _loading = false;
  bool _hidePassword = true;
  bool _hideConfirmation = true;

  UserRole _role = UserRole.renter;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _validEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
  }

  String _authError(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Incorrect email address or password.',

      'email-already-in-use' => 'An account already exists with this email.',

      'invalid-email' => 'Please enter a valid email address.',

      'weak-password' => 'Please choose a stronger password.',

      'too-many-requests' => 'Too many attempts. Please try again later.',

      'network-request-failed' =>
        'Check your internet connection and try again.',

      'user-disabled' => 'This account is currently unavailable.',

      _ => 'Unable to complete authentication. Please try again.',
    };
  }

  Future<void> _submit() async {
    if (_loading) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => _loading = true);

    try {
      if (_isLogin) {
        await _auth.login(email: _email.text.trim(), password: _password.text);
      } else {
        await _auth.register(
          fullName: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
          role: _role,
        );
      }
    } on FirebaseAuthException catch (error) {
      _message(_authError(error));
    } catch (_) {
      _message('Unable to complete the request.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    if (_loading) return;

    final email = _email.text.trim();

    if (!_validEmail(email)) {
      _message('Enter your email address first.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          icon: const Icon(
            Icons.lock_reset_rounded,
            color: AppColors.gold,
            size: 44,
          ),
          title: Text(
            'Reset your password',
            style: AppTheme.editorial(fontSize: 26),
          ),
          content: Text(
            'Request a password reset link for:\n\n$email',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.sage, height: 1.6),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Send link'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    setState(() => _loading = true);

    try {
      await _auth.resetPassword(email);

      _message('If the account exists, a reset email will be sent.');
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') {
        _message('If the account exists, a reset email will be sent.');
      } else {
        _message('Unable to request password reset.');
      }
    } catch (_) {
      _message('Unable to request password reset.');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _switchMode(bool login) {
    if (_loading || _isLogin == login) return;

    FocusScope.of(context).unfocus();

    _formKey.currentState?.reset();

    setState(() {
      _isLogin = login;
      _password.clear();
      _confirmPassword.clear();
      _hidePassword = true;
      _hideConfirmation = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 1000;

              if (desktop) {
                return Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _heroPanel(),
                      ),
                    ),
                    Expanded(flex: 5, child: _formArea(true)),
                  ],
                );
              }

              return _formArea(false);
            },
          ),
        ),
      ),
    );
  }

  Widget _formArea(bool desktop) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 40 : 22,
          vertical: 28,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 510),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!desktop) ...[_mobileHero(), const SizedBox(height: 28)],

              _brand(),

              const SizedBox(height: 32),

              _modeSelector(),

              const SizedBox(height: 28),

              GlassPanel(
                padding: EdgeInsets.all(desktop ? 30 : 20),
                radius: 28,
                child: Form(
                  key: _formKey,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isLogin ? 'Welcome back.' : 'Begin your journey.',
                          style: AppTheme.editorial(
                            fontSize: desktop ? 38 : 32,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          _isLogin
                              ? 'Sign in to continue your VRent experience.'
                              : 'Find your place in the VRent community.',
                          style: const TextStyle(
                            color: AppColors.sage,
                            height: 1.6,
                            fontSize: 14,
                          ),
                        ),

                        const SizedBox(height: 28),

                        if (!_isLogin) ...[
                          _registrationRoles(),
                          const SizedBox(height: 24),
                          _nameField(),
                          const SizedBox(height: 18),
                        ],

                        _emailField(),

                        const SizedBox(height: 18),

                        _passwordField(),

                        if (!_isLogin) ...[
                          const SizedBox(height: 18),
                          _confirmationField(),
                        ],

                        if (_isLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _loading ? null : _resetPassword,
                              child: const Text('Forgot password?'),
                            ),
                          ),

                        const SizedBox(height: 22),

                        PremiumButton(
                          label: _isLogin
                              ? 'Sign In'
                              : _role == UserRole.owner
                              ? 'Create Owner Account'
                              : 'Create Renter Account',
                          icon: Icons.arrow_outward_rounded,
                          loading: _loading,
                          onPressed: _loading ? null : _submit,
                        ),

                        const SizedBox(height: 24),

                        const Divider(),

                        const SizedBox(height: 12),

                        Text(
                          _isLogin ? 'New to VRent?' : 'Already a member?',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.sage,
                            fontSize: 13,
                          ),
                        ),

                        TextButton(
                          onPressed: _loading
                              ? null
                              : () => _switchMode(!_isLogin),
                          child: Text(
                            _isLogin
                                ? 'Create an account'
                                : 'Return to sign in',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 17, color: AppColors.gold),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Protected by Firebase Authentication',
                      style: TextStyle(color: AppColors.sage, fontSize: 11),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              Text(
                'DISCOVER · CONNECT · BELONG',
                textAlign: TextAlign.center,
                style: AppTheme.eyebrow(color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _brand() {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: AppColors.emeraldGradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold),
          ),
          child: const Icon(
            Icons.home_work_outlined,
            color: AppColors.gold,
            size: 30,
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'VRent.',
                style: AppTheme.editorial(
                  fontSize: 38,
                  color: AppColors.champagne,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 4),

              Text('THE LIVING COLLECTION', style: AppTheme.eyebrow()),
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 450.ms);
  }

  Widget _modeSelector() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: Row(
          children: [
            Expanded(child: _modeButton(label: 'Sign In', login: true)),
            Expanded(child: _modeButton(label: 'Register', login: false)),
          ],
        ),
      ),
    );
  }

  Widget _modeButton({required String label, required bool login}) {
    final selected = _isLogin == login;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: _loading ? null : () => _switchMode(login),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            color: selected ? AppColors.elevated : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected
                  ? AppColors.gold.withValues(alpha: 0.4)
                  : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? AppColors.gold : AppColors.sage,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _registrationRoles() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('CHOOSE YOUR MEMBERSHIP', style: AppTheme.eyebrow()),

        const SizedBox(height: 14),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _roleCard(
                role: UserRole.renter,
                icon: Icons.key_outlined,
                title: 'Renter',
                subtitle: 'Find your next home.',
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _roleCard(
                role: UserRole.owner,
                icon: Icons.apartment_outlined,
                title: 'Owner',
                subtitle: 'Manage your spaces.',
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _role == UserRole.owner
                    ? Icons.verified_user_outlined
                    : Icons.explore_outlined,
                color: AppColors.gold,
                size: 21,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  _role == UserRole.owner
                      ? 'Owner verification is required before publishing properties.'
                      : 'Discover properties and save your favorite living spaces.',
                  style: const TextStyle(
                    color: AppColors.sage,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _roleCard({
    required UserRole role,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _role == role;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _loading ? null : () => setState(() => _role = role),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.emeraldGradient : null,
              color: selected ? null : AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.gold : AppColors.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: AppColors.gold, size: 28),

                    const Spacer(),

                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      color: selected ? AppColors.gold : AppColors.muted,
                      size: 19,
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.sage,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _nameField() {
    return TextFormField(
      controller: _name,
      enabled: !_loading,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.name],
      decoration: const InputDecoration(
        labelText: 'Full name',
        hintText: 'Enter your full name',
        prefixIcon: Icon(Icons.person_outline),
      ),
      validator: (value) {
        final name = value?.trim() ?? '';

        if (name.length < 2 || name.length > 100) {
          return 'Enter a valid full name';
        }

        return null;
      },
    );
  }

  Widget _emailField() {
    return TextFormField(
      controller: _email,
      enabled: !_loading,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autocorrect: false,
      autofillHints: const [AutofillHints.email],
      decoration: const InputDecoration(
        labelText: 'Email address',
        hintText: 'you@example.com',
        prefixIcon: Icon(Icons.mail_outline),
      ),
      validator: (value) {
        if (!_validEmail(value ?? '')) {
          return 'Enter a valid email address';
        }

        return null;
      },
    );
  }

  Widget _passwordField() {
    return TextFormField(
      controller: _password,
      enabled: !_loading,
      obscureText: _hidePassword,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: _isLogin ? TextInputAction.done : TextInputAction.next,
      autofillHints: [
        _isLogin ? AutofillHints.password : AutofillHints.newPassword,
      ],
      onFieldSubmitted: (_) {
        if (_isLogin) {
          _submit();
        }
      },
      decoration: InputDecoration(
        labelText: 'Password',
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hidePassword ? 'Show password' : 'Hide password',
          onPressed: _loading
              ? null
              : () {
                  setState(() {
                    _hidePassword = !_hidePassword;
                  });
                },
          icon: Icon(
            _hidePassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Enter your password';
        }

        if (!_isLogin && value.length < 8) {
          return 'Use at least 8 characters';
        }

        return null;
      },
    );
  }

  Widget _confirmationField() {
    return TextFormField(
      controller: _confirmPassword,
      enabled: !_loading,
      obscureText: _hideConfirmation,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      onFieldSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'Confirm password',
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hideConfirmation
              ? 'Show confirmation'
              : 'Hide confirmation',
          onPressed: _loading
              ? null
              : () {
                  setState(() {
                    _hideConfirmation = !_hideConfirmation;
                  });
                },
          icon: Icon(
            _hideConfirmation
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
          ),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Confirm your password';
        }

        if (value != _password.text) {
          return 'Passwords do not match';
        }

        return null;
      },
    );
  }

  Widget _heroImage() {
    return Image.asset(
      'assets/images/hero.jpg',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
          child: const Center(
            child: Icon(
              Icons.apartment_rounded,
              color: AppColors.gold,
              size: 100,
            ),
          ),
        );
      },
    );
  }

  Widget _mobileHero() {
    return SizedBox(
      height: 180,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _heroImage(),

            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xDD04130F)],
                ),
              ),
            ),

            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('A PLACE TO BELONG', style: AppTheme.eyebrow()),

                  const SizedBox(height: 8),

                  Text(
                    'Better spaces.\nBetter living.',
                    style: AppTheme.editorial(fontSize: 27),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 650.ms);
  }

  Widget _heroPanel() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(34),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _heroImage(),

          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x5504130F),
                  Color(0x2204130F),
                  Color(0xF204130F),
                ],
                stops: [0, 0.35, 1],
              ),
            ),
          ),

          Positioned(
            top: 30,
            left: 30,
            right: 30,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    'THE LIVING COLLECTION',
                    style: AppTheme.eyebrow(),
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            bottom: 38,
            left: 38,
            right: 38,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 48, height: 2, color: AppColors.gold),

                const SizedBox(height: 20),

                Text(
                  'Your next chapter\nbegins here.',
                  style: AppTheme.editorial(fontSize: 48),
                ),

                const SizedBox(height: 16),

                Text(
                  'A place to call home.',
                  style: AppTheme.editorial(
                    fontSize: 30,
                    color: AppColors.champagne,
                  ).copyWith(fontStyle: FontStyle.italic),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Discover comfortable living spaces '
                  'and connect with property owners '
                  'through one thoughtfully designed platform.',
                  style: TextStyle(
                    color: AppColors.sage,
                    fontSize: 14,
                    height: 1.8,
                  ),
                ),

                const SizedBox(height: 28),

                const Divider(),

                const SizedBox(height: 18),

                const Wrap(
                  spacing: 22,
                  runSpacing: 12,
                  children: [
                    _HeroLabel(
                      icon: Icons.location_on_outlined,
                      text: 'Local properties',
                    ),
                    _HeroLabel(
                      icon: Icons.verified_user_outlined,
                      text: 'Owner verification',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 750.ms);
  }
}

class _HeroLabel extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroLabel({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.gold, size: 19),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(color: AppColors.champagne, fontSize: 12),
        ),
      ],
    );
  }
}
