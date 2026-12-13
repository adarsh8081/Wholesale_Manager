import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../settings/data/settings_repository.dart';
import '../../settings/domain/app_settings_model.dart';
import '../../storage/data/local_vault_service.dart';
import '../data/auth_service.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _shopCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _shopCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePhoto(int accountId) async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (xfile == null) return;
    final stored = await ref
        .read(localVaultServiceProvider)
        .saveFile(
          source: File(xfile.path),
          entityType: 'profile',
          entityId: accountId,
          kind: 'photo',
          title: 'Profile avatar',
        );
    await ref
        .read(authServiceProvider)
        .updateProfile(
          accountId: accountId,
          displayName: _nameCtrl.text,
          shopName: _shopCtrl.text,
          phone: _phoneCtrl.text,
          avatarPath: stored.filePath,
        );
  }

  Future<void> _setPinDialog() async {
    final pinCtrl = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set 4-digit PIN'),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Enter 4-digit PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final text = pinCtrl.text.trim();
              if (!RegExp(r'^\d{4}$').hasMatch(text)) return;
              Navigator.pop(ctx, text);
            },
            child: const Text('Save PIN'),
          ),
        ],
      ),
    );
    if (pin != null) {
      await ref.read(settingsRepositoryProvider).setPin(pin);
    }
  }

  Future<void> _changePasswordDialog(int accountId) async {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: curCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await ref
                    .read(authServiceProvider)
                    .changePassword(
                      accountId: accountId,
                      currentPassword: curCtrl.text,
                      newPassword: newCtrl.text,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Password updated')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) showErrorSnackBar(ctx, e);
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountAsync = ref.watch(activeAccountProvider);
    final settings =
        ref.watch(businessSettingsProvider).asData?.value ??
        const BusinessSettings();

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile & Security')),
      body: accountAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (account) {
          if (account == null) {
            return const Center(child: Text('No active profile'));
          }
          if (!_loaded) {
            _loaded = true;
            _nameCtrl.text = account.displayName;
            _shopCtrl.text = account.shopName ?? '';
            _phoneCtrl.text = account.phone ?? '';
          }

          final avatarFile = account.avatarPath != null
              ? File(account.avatarPath!)
              : null;
          final hasAvatar = avatarFile != null && avatarFile.existsSync();

          return ListView(
            padding: const EdgeInsets.all(AppTheme.space16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space16),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () => _updatePhoto(account.id),
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: const Color(0xFFD1FAE5),
                          backgroundImage: hasAvatar
                              ? FileImage(avatarFile)
                              : null,
                          child: !hasAvatar
                              ? Text(
                                  account.displayName.characters.first
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primary,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '@${account.userId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppTheme.space12),
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                        ),
                      ),
                      const SizedBox(height: AppTheme.space8),
                      TextField(
                        controller: _shopCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Shop Name',
                        ),
                      ),
                      const SizedBox(height: AppTheme.space8),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                      const SizedBox(height: AppTheme.space12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _saving
                              ? null
                              : () async {
                                  setState(() => _saving = true);
                                  try {
                                    await ref
                                        .read(authServiceProvider)
                                        .updateProfile(
                                          accountId: account.id,
                                          displayName: _nameCtrl.text,
                                          shopName: _shopCtrl.text,
                                          phone: _phoneCtrl.text,
                                        );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text('Profile updated'),
                                            ),
                                          );
                                    }
                                  } catch (e) {
                                    if (context.mounted) {
                                      showErrorSnackBar(context, e);
                                    }
                                  } finally {
                                    if (mounted) {
                                      setState(() => _saving = false);
                                    }
                                  }
                                },
                          child: const Text('Save Profile'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.pin_outlined),
                      title: const Text('4-digit App PIN'),
                      subtitle: Text(
                        settings.hasPin ? 'Enabled' : 'Not configured',
                      ),
                      trailing: settings.hasPin
                          ? TextButton(
                              onPressed: () => ref
                                  .read(settingsRepositoryProvider)
                                  .clearPin(),
                              child: const Text('Disable'),
                            )
                          : FilledButton(
                              onPressed: _setPinDialog,
                              child: const Text('Set PIN'),
                            ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: const Text('Biometric Unlock'),
                      subtitle: const Text(
                        'Use fingerprint / Face ID to unlock',
                      ),
                      value: settings.biometricsEnabled,
                      onChanged: (v) async {
                        if (v) {
                          final auth = LocalAuthentication();
                          final supported =
                              await auth.isDeviceSupported() ||
                              await auth.canCheckBiometrics;
                          if (!supported && context.mounted) {
                            showErrorSnackBar(
                              context,
                              const AppException(
                                'NO_BIOMETRICS',
                                'Biometrics not available on this device',
                              ),
                            );
                            return;
                          }
                        }
                        await ref
                            .read(settingsRepositoryProvider)
                            .updateKey('biometrics_enabled', v ? '1' : '0');
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.password_outlined),
                      title: const Text('Change Login Password'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _changePasswordDialog(account.id),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.danger,
                ),
                onPressed: () async {
                  await ref.read(authServiceProvider).logout();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out / Switch Account'),
              ),
            ],
          );
        },
      ),
    );
  }
}
