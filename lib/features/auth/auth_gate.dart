import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';

import 'auth_screen.dart';
import '../renter/renter_dashboard.dart';
import '../owner/owner_dashboard.dart';
import '../admin/admin_dashboard.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = AuthService();

  late final Stream<User?> _authStream;

  Stream<AppUser?>? _profileStream;
  String? _profileUid;

  @override
  void initState() {
    super.initState();
    _authStream = _auth.authStateChanges;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _AccessMessage(message: 'Authentication unavailable.');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final firebaseUser = snapshot.data;

        if (firebaseUser == null) {
          _profileStream = null;
          _profileUid = null;

          return const AuthScreen();
        }

        if (!firebaseUser.emailVerified) {
          return const _VerificationScreen();
        }

        if (_profileUid != firebaseUser.uid) {
          _profileUid = firebaseUser.uid;

          _profileStream = _auth.watchProfile(firebaseUser.uid);
        }

        return StreamBuilder<AppUser?>(
          key: ValueKey(firebaseUser.uid),
          stream: _profileStream,
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return _AccessMessage(
                message: 'Profile retrieval failed: ${profileSnapshot.error}',
              );
            }

            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const _LoadingScreen();
            }

            final user = profileSnapshot.data;

            if (user == null) {
              return const _AccessMessage(message: 'User profile not found.');
            }

            if (user.isSuspended) {
              return const _AccessMessage(
                message: 'Your account is suspended.',
              );
            }

            return switch (user.role) {
              UserRole.renter => RenterDashboard(
                key: ValueKey('${user.uid}-renter'),
                user: user,
              ),

              UserRole.owner => OwnerDashboard(
                key: ValueKey('${user.uid}-owner'),
                user: user,
              ),

              UserRole.admin => AdminDashboard(
                key: ValueKey('${user.uid}-admin'),
                user: user,
              ),

              UserRole.superAdmin => AdminDashboard(
                key: ValueKey('${user.uid}-super-admin'),
                user: user,
              ),
            };
          },
        );
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: AppColors.gold)),
    );
  }
}

class _AccessMessage extends StatelessWidget {
  final String message;

  const _AccessMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, color: AppColors.gold, size: 70),

              const SizedBox(height: 20),

              Text(message, textAlign: TextAlign.center),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: () async {
                  try {
                    await AuthService().logout();
                  } catch (_) {
                    if (!context.mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Unable to sign out.')),
                    );
                  }
                },
                child: const Text('Return to Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerificationScreen extends StatefulWidget {
  const _VerificationScreen();

  @override
  State<_VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<_VerificationScreen> {
  final _auth = AuthService();

  bool _loading = false;

  Future<void> _perform(Future<void> Function() action, String message) async {
    setState(() => _loading = true);

    try {
      await action();

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to complete request.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              children: [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  size: 80,
                  color: AppColors.gold,
                ),

                const SizedBox(height: 24),

                const Text(
                  'Verify Your Email',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 16),

                Text(
                  'Check your inbox at\n'
                  '${_auth.currentUser?.email ?? ''}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.sage),
                ),

                const SizedBox(height: 28),

                if (_loading)
                  const CircularProgressIndicator()
                else ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _perform(
                        _auth.refreshUser,
                        'Verification status refreshed.',
                      ),
                      child: const Text('I Have Verified My Email'),
                    ),
                  ),

                  TextButton(
                    onPressed: () => _perform(
                      _auth.sendVerificationEmail,
                      'Verification email requested.',
                    ),
                    child: const Text('Resend Verification Email'),
                  ),

                  TextButton(
                    onPressed: () => _perform(_auth.logout, 'Signed out.'),
                    child: const Text('Logout'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
