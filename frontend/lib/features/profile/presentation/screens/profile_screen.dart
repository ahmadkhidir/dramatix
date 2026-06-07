/// Profile screen — user account overview.
///
/// Displays avatar, display name (editable inline), email, subscription
/// tier, credit balance, connected accounts, and account actions.
///
/// See docs/Dramatix/screens.md#18-profile for full specification.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:dramatix/features/auth/presentation/bloc/auth_event.dart';
import 'package:dramatix/core/domain/entities/user.dart' as user_model;
import 'package:dramatix/core/network/api_client.dart';
import 'package:dramatix/core/theme/app_colors.dart';
import 'package:dramatix/features/profile/data/repositories/user_repository.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loadingProfile = false;
  user_model.User? _profile;
  String? _profileError;

  // Inline edit state
  bool _editingName = false;
  late final TextEditingController _nameController;
  bool _savingName = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _fetchProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _fetchProfile() async {
    setState(() {
      _loadingProfile = true;
      _profileError = null;
    });

    try {
            final profile = await context.read<UserRepository>().getProfile();
      if (mounted) {
        setState(() {
          _profile = profile;
          _nameController.text = profile.displayName;
          _loadingProfile = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingProfile = false;
          _profileError = 'Could not load profile. Pull to refresh.';
        });
      }
    }
  }

  Future<void> _saveDisplayName() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) return;

    setState(() => _savingName = true);

    try {
            final updated = await context.read<UserRepository>().updateProfile(
        displayName: newName,
      );
      if (mounted) {
        setState(() {
          _profile = updated;
          _savingName = false;
          _editingName = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _savingName = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save display name')),
        );
      }
    }
  }

  void _cancelEditName() {
    setState(() {
      _editingName = false;
      _nameController.text = _profile?.displayName ?? '';
    });
  }

  void _confirmSignOut(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.read<AuthBloc>().add(const AuthSignOut());
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.errorRed),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch auth state for Firebase user info (avatar, email, connected accounts).
    final authState = context.select((AuthBloc bloc) => bloc.state);
    final firebaseUser = authState.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: _fetchProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Avatar + Name section
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor:
                        AppColors.dramaticCrimson.withValues(alpha: 0.15),
                    backgroundImage: firebaseUser?.photoURL != null
                        ? NetworkImage(firebaseUser!.photoURL!)
                        : null,
                    child: firebaseUser?.photoURL == null
                        ? Text(
                            (_profile?.displayName ??
                                    firebaseUser?.displayName ??
                                    firebaseUser?.email ??
                                    'D')[0]
                                .toUpperCase(),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppColors.dramaticCrimson,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),

                  // Display name — inline editable
                  if (_editingName) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: _nameController,
                            autofocus: true,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                            decoration: const InputDecoration(
                              hintText: 'Display Name',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                            ),
                            onSubmitted: (_) => _saveDisplayName(),
                          ),
                        ),
                        if (_savingName)
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else ...[
                          IconButton(
                            icon: const Icon(Icons.check, size: 20),
                            onPressed: _saveDisplayName,
                            tooltip: 'Save',
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: _cancelEditName,
                            tooltip: 'Cancel',
                          ),
                        ],
                      ],
                    ),
                  ] else ...[
                    GestureDetector(
                      onTap: () => setState(() => _editingName = true),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _profile?.displayName ??
                                  firebaseUser?.displayName ??
                                  'Director',
                              style: Theme.of(context).textTheme.titleLarge,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.sceneGray,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    firebaseUser?.email ?? _profile?.email ?? '',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppColors.sceneGray),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Credit balance card
            Card(
              child: InkWell(
                onTap: () => context.push('/credits'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.stageGold.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.star,
                          color: AppColors.stageGold,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Credits',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${_profile != null ? 3 : "—"} credits remaining',
                              style:
                                  const TextStyle(color: AppColors.stageGold),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.sceneGray,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Subscription tier
            Card(
              child: InkWell(
                onTap: () => context.push('/credits'),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.sceneGray.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_outlined,
                          color: AppColors.sceneGray,
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Free — Preview Plan',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Upgrade for more features',
                              style: TextStyle(
                                color: AppColors.dramaticCrimson,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: AppColors.sceneGray,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Connected accounts section
            _SectionHeader(title: 'Connected Accounts'),
            const SizedBox(height: 8),
            _ConnectedAccountTile(
              platform: 'Apple',
              icon: Icons.apple,
              isConnected: firebaseUser?.providerData
                      .any((p) => p.providerId == 'apple.com') ??
                  false,
            ),
            _ConnectedAccountTile(
              platform: 'Google',
              icon: Icons.g_mobiledata_outlined,
              isConnected: firebaseUser?.providerData
                      .any((p) => p.providerId == 'google.com') ??
                  false,
            ),
            _ConnectedAccountTile(
              platform: 'Email',
              icon: Icons.email_outlined,
              isConnected: firebaseUser?.providerData
                      .any((p) => p.providerId == 'password') ??
                  false,
            ),
            _ConnectedAccountTile(
              platform: 'TikTok',
              icon: Icons.music_note_outlined,
              isConnected: false,
              subtitle: 'Coming soon',
            ),
            _ConnectedAccountTile(
              platform: 'Instagram',
              icon: Icons.camera_alt_outlined,
              isConnected: false,
              subtitle: 'Coming soon',
            ),
            _ConnectedAccountTile(
              platform: 'YouTube',
              icon: Icons.play_circle_outline,
              isConnected: false,
              subtitle: 'Coming soon',
            ),

            const SizedBox(height: 24),

            // Quick links
            _LinkTile(
              icon: Icons.movie_outlined,
              label: 'My Stories',
              onTap: () => context.go('/stories'),
            ),
            _LinkTile(
              icon: Icons.people_outline,
              label: 'Cast Library',
              onTap: () => context.go('/cast-library'),
            ),
            _LinkTile(
              icon: Icons.settings_outlined,
              label: 'Settings',
              onTap: () => context.push('/settings'),
            ),

            const SizedBox(height: 24),

            // Sign out
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _confirmSignOut(context),
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.errorRed,
                  side: const BorderSide(color: AppColors.errorRed),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),

            // Loading / error state at bottom
            if (_loadingProfile)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_profileError != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _profileError!,
                  style: const TextStyle(color: AppColors.errorRed),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Private sub-widgets
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

class _ConnectedAccountTile extends StatelessWidget {
  final String platform;
  final IconData icon;
  final bool isConnected;
  final String? subtitle;

  const _ConnectedAccountTile({
    required this.platform,
    required this.icon,
    required this.isConnected,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: isConnected ? AppColors.successGreen : AppColors.sceneGray,
      ),
      title: Text(platform),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: isConnected
          ? const Icon(Icons.check_circle, color: AppColors.successGreen, size: 20)
          : const Icon(Icons.add_circle_outline,
              color: AppColors.sceneGray, size: 20),
      enabled: isConnected,
    );
  }
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LinkTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.sceneGray),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right, color: AppColors.sceneGray),
      onTap: onTap,
    );
  }
}
