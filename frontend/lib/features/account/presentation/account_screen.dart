import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/user_profile.dart';
import '../../../core/config/ui_preferences.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/formatters/scwms_formatters.dart';
import 'change_password_dialog.dart';

/// S25 — My Account Screen (Profile + Security & Preferences).
class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  int _selectedTab = 0; // 0 = Profile, 1 = Security
  bool _savingProfile = false;
  bool _savingPrefs = false;
  bool _loadingPrefs = false;
  bool _prefsLoaded = false;
  String? _prefsLoadError;
  String? _statusMessage;
  bool _statusIsError = false;
  String _selectedTheme = 'LIGHT';
  int _selectedPageSize = 20;
  bool _emailNotifications = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authControllerProvider);
    _nameCtrl = TextEditingController(text: auth.user?.fullName ?? '');
    _emailCtrl = TextEditingController(text: auth.user?.email ?? '');
    if (auth.preferences != null) {
      _applyPreferences(auth.preferences!);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadPreferences();
      }
    });
  }

  void _applyPreferences(UserPreferences prefs) {
    _selectedTheme = prefs.theme;
    _selectedPageSize = prefs.pageSize;
    _emailNotifications = prefs.emailNotifications;
    _prefsLoaded = true;
    _prefsLoadError = null;
  }

  Future<void> _loadPreferences() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null || user.mustChangePassword) return;
    setState(() {
      _loadingPrefs = true;
      _prefsLoadError = null;
    });
    try {
      final prefs =
          await ref.read(authControllerProvider.notifier).refreshPreferences();
      if (mounted) {
        setState(() {
          _applyPreferences(prefs);
          _loadingPrefs = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _loadingPrefs = false;
          _prefsLoadError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingPrefs = false;
          _prefsLoadError = 'Unable to load saved preferences.';
        });
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;
    setState(() {
      _savingProfile = true;
      _statusMessage = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            fullName: _nameCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
          );
      if (mounted) {
        setState(() {
          _savingProfile = false;
          _statusMessage = 'Profile updated successfully.';
          _statusIsError = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _savingProfile = false;
          _statusMessage = e.message;
          _statusIsError = true;
        });
      }
    }
  }

  Future<void> _savePreferences() async {
    if (!_prefsLoaded) {
      setState(() {
        _statusMessage =
            'Preferences have not finished loading. Retry before saving so existing settings are not overwritten.';
        _statusIsError = true;
      });
      return;
    }
    setState(() {
      _savingPrefs = true;
      _statusMessage = null;
    });
    try {
      final saved = await ref
          .read(authControllerProvider.notifier)
          .savePreferences(
            UserPreferences(
              theme: _selectedTheme,
              pageSize: _selectedPageSize,
              emailNotifications: _emailNotifications,
            ),
          );
      if (mounted) {
        setState(() {
          _applyPreferences(saved);
          _savingPrefs = false;
          _statusMessage = 'Preferences saved.';
          _statusIsError = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _savingPrefs = false;
          _statusMessage = e.message;
          _statusIsError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'My Account',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: ScwmsColors.textPrimaryOf(context),
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Manage your profile details and account security',
            style: TextStyle(fontSize: 14, color: ScwmsColors.textSecondary),
          ),
          const SizedBox(height: 20),
          // Underline tab bar matching S25.png
          Container(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: ScwmsColors.borderOf(context)),
              ),
            ),
            child: Row(
              children: [
                _TabButton(
                  label: 'Profile',
                  selected: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
                const SizedBox(width: 24),
                _TabButton(
                  label: 'Security',
                  selected: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (_statusMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color:
                    _statusIsError
                        ? ScwmsColors.errorBg
                        : ScwmsColors.successBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color:
                      _statusIsError
                          ? ScwmsColors.errorFg
                          : ScwmsColors.successFg,
                ),
              ),
            ),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final profileCard =
                  _selectedTab == 0
                      ? _buildProfileCard(user)
                      : _buildSecurityPreferencesCard(user);
              final sideCard = _buildSecuritySideCard(user);
              if (constraints.maxWidth < 920) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [profileCard, const SizedBox(height: 24), sideCard],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 65, child: profileCard),
                  const SizedBox(width: 24),
                  Expanded(flex: 35, child: sideCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(UserProfile user) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Form(
        key: _profileFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Profile Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ScwmsColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: ScwmsColors.primaryTint,
                  child: Text(
                    ScwmsFormatters.initials(user.fullName),
                    style: const TextStyle(
                      color: ScwmsColors.primaryDark,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ScwmsColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: ScwmsColors.primaryTint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        user.role.displayLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: ScwmsColors.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Full Name',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _nameCtrl,
              validator:
                  (v) =>
                      (v == null || v.trim().isEmpty)
                          ? 'Full name is required'
                          : null,
            ),
            const SizedBox(height: 16),
            const Text(
              'Email Address',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                final val = (v ?? '').trim();
                if (val.isEmpty || !val.contains('@')) {
                  return 'Enter a valid email address';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'System Role',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        initialValue: user.role.displayLabel,
                        readOnly: true,
                        decoration: InputDecoration(
                          fillColor: ScwmsColors.backgroundOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Assigned Warehouses',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        initialValue: user.assignedWarehousesLabel,
                        readOnly: true,
                        decoration: InputDecoration(
                          fillColor: ScwmsColors.backgroundOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Role and warehouse assignments are managed by an administrator.',
              style: TextStyle(fontSize: 12, color: ScwmsColors.textSecondary),
            ),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: _savingProfile ? null : _saveProfile,
                child:
                    _savingProfile
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityPreferencesCard(UserProfile user) {
    final themeDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Theme Preference',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          key: const Key('preferences_theme_dropdown'),
          value: _selectedTheme,
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 'LIGHT', child: Text('Light')),
            DropdownMenuItem(value: 'DARK', child: Text('Dark')),
            DropdownMenuItem(value: 'SYSTEM', child: Text('System')),
          ],
          onChanged:
              _savingPrefs
                  ? null
                  : (v) => setState(() => _selectedTheme = v ?? 'LIGHT'),
        ),
      ],
    );

    final pageSizeDropdown = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Default Table Page Size',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          key: const Key('preferences_page_size_dropdown'),
          value: _selectedPageSize,
          isExpanded: true,
          items: const [
            DropdownMenuItem(value: 10, child: Text('10 rows')),
            DropdownMenuItem(value: 20, child: Text('20 rows')),
            DropdownMenuItem(value: 25, child: Text('25 rows')),
            DropdownMenuItem(value: 50, child: Text('50 rows')),
            DropdownMenuItem(value: 100, child: Text('100 rows')),
          ],
          onChanged:
              _savingPrefs
                  ? null
                  : (v) => setState(() => _selectedPageSize = v ?? 20),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Display & Notification Preferences',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ScwmsColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Stored per employee in MongoDB (/api/v1/me/preferences).',
                      style: TextStyle(
                        fontSize: 13,
                        color: ScwmsColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (_loadingPrefs)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (_prefsLoadError != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ScwmsColors.errorBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: ScwmsColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 18,
                    color: ScwmsColors.errorFg,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _prefsLoadError!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: ScwmsColors.errorFg,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadingPrefs ? null : _loadPreferences,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 460) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    themeDropdown,
                    const SizedBox(height: 14),
                    pageSizeDropdown,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: themeDropdown),
                  const SizedBox(width: 16),
                  Expanded(child: pageSizeDropdown),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: ScwmsColors.backgroundOf(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: SwitchListTile(
              key: const Key('email_notifications_switch'),
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              secondary: Icon(
                _emailNotifications
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                color:
                    _emailNotifications
                        ? ScwmsColors.primary
                        : ScwmsColors.textSecondaryOf(context),
              ),
              title: Text(
                'Email Notifications',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ScwmsColors.textPrimaryOf(context),
                ),
              ),
              subtitle: Text(
                'Receive operational email alerts for purchase order approvals, low stock thresholds, and overdue deliveries.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: ScwmsColors.textSecondaryOf(context),
                ),
              ),
              value: _emailNotifications,
              activeColor: ScwmsColors.primary,
              onChanged:
                  (_savingPrefs || _loadingPrefs || !_prefsLoaded)
                      ? null
                      : (v) => setState(() => _emailNotifications = v),
            ),
          ),
          const SizedBox(height: 18),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Table Row Density (Local UI Preference)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<TableDensity>(
                value: ref.watch(tableDensityProvider),
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                    value: TableDensity.comfortable,
                    child: Text('Comfortable (Standard spacing)'),
                  ),
                  DropdownMenuItem(
                    value: TableDensity.compact,
                    child: Text('Compact (Dense data rows)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    ref.read(tableDensityProvider.notifier).state = v;
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ElevatedButton(
              key: const Key('save_preferences_button'),
              onPressed:
                  (_savingPrefs || _loadingPrefs || !_prefsLoaded)
                      ? null
                      : _savePreferences,
              child:
                  _savingPrefs
                      ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                      : const Text('Save Preferences'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecuritySideCard(UserProfile user) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: ScwmsColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ScwmsColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Account Security & Session',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ScwmsColors.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Password & Security',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: ScwmsColors.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Last password update: ${ScwmsFormatters.dateOnly(user.lastPasswordChangedAt)}',
            style: const TextStyle(
              fontSize: 13,
              color: ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => ChangePasswordDialog.show(context),
            child: const Text('Change Password'),
          ),
          const SizedBox(height: 22),
          const Divider(height: 1),
          const SizedBox(height: 20),
          Text(
            'Active Session',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: ScwmsColors.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Signed in as ${user.email}',
            style: const TextStyle(
              fontSize: 13,
              color: ScwmsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
            style: OutlinedButton.styleFrom(
              foregroundColor: ScwmsColors.error,
              side: const BorderSide(color: ScwmsColors.error),
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? ScwmsColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? ScwmsColors.primary : ScwmsColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
