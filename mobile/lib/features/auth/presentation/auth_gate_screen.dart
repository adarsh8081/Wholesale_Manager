import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../settings/data/settings_repository.dart';
import '../../storage/data/local_vault_service.dart';
import '../data/auth_service.dart';

class AuthGateScreen extends ConsumerStatefulWidget {
  const AuthGateScreen({super.key});

  @override
  ConsumerState<AuthGateScreen> createState() => _AuthGateScreenState();
}

class _AuthGateScreenState extends ConsumerState<AuthGateScreen> {
  bool _createMode = false;
  bool _obscure = true;
  bool _busy = false;
  bool _enablePinOnCreate = true;
  File? _pickedAvatar;

  final _userIdCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _shopCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      _userIdCtrl,
      _passwordCtrl,
      _nameCtrl,
      _shopCtrl,
      _phoneCtrl,
      _pinCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (xfile != null) {
      setState(() => _pickedAvatar = File(xfile.path));
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final auth = ref.read(authServiceProvider);
      if (_createMode) {
        String? savedAvatar;
        if (_pickedAvatar != null) {
          final stored = await ref
              .read(localVaultServiceProvider)
              .saveFile(
                source: _pickedAvatar!,
                entityType: 'profile',
                kind: 'photo',
                title: 'Profile avatar',
              );
          savedAvatar = stored.filePath;
        }
        await auth.createProfile(
          userId: _userIdCtrl.text,
          displayName: _nameCtrl.text,
          password: _passwordCtrl.text,
          shopName: _shopCtrl.text,
          phone: _phoneCtrl.text,
          avatarPath: savedAvatar,
        );
        if (_enablePinOnCreate &&
            RegExp(r'^\d{4}$').hasMatch(_pinCtrl.text.trim())) {
          await ref
              .read(settingsRepositoryProvider)
              .setPin(_pinCtrl.text.trim());
        }
      } else {
        await auth.login(
          userId: _userIdCtrl.text,
          password: _passwordCtrl.text,
        );
      }
    } catch (e) {
      if (mounted) showErrorSnackBar(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts =
        ref.watch(userAccountsProvider).asData?.value ?? const <UserAccount>[];
    if (!_createMode && accounts.isEmpty) {
      _createMode = true;
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTheme.space24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: FadeSlideIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x280F5132),
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.storefront_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Wholesale Manager',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'Offline-first · Stored safely on your phone',
                                      style: TextStyle(
                                        color: Color(0xFFD1FAE5),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTheme.space16),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Login')),
                        ButtonSegment(
                          value: true,
                          label: Text('Create Profile'),
                        ),
                      ],
                      selected: {_createMode},
                      onSelectionChanged: (sel) =>
                          setState(() => _createMode = sel.first),
                    ),
                    const SizedBox(height: AppTheme.space16),
                    if (!_createMode && accounts.isNotEmpty) ...[
                      Text(
                        'Saved profiles on this device',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: accounts
                            .map(
                              (a) => ActionChip(
                                avatar: CircleAvatar(
                                  backgroundColor: AppTheme.primary,
                                  child: Text(
                                    a.displayName.characters.first
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                label: Text('${a.displayName} (@${a.userId})'),
                                onPressed: () =>
                                    setState(() => _userIdCtrl.text = a.userId),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: AppTheme.space12),
                    ],
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppTheme.space16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_createMode) ...[
                                Center(
                                  child: GestureDetector(
                                    onTap: _pickAvatar,
                                    child: CircleAvatar(
                                      radius: 36,
                                      backgroundColor: const Color(0xFFD1FAE5),
                                      backgroundImage: _pickedAvatar != null
                                          ? FileImage(_pickedAvatar!)
                                          : null,
                                      child: _pickedAvatar == null
                                          ? const Icon(
                                              Icons.add_a_photo_outlined,
                                              color: AppTheme.primary,
                                              size: 26,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Tap to add profile photo (stored locally)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: AppTheme.space12),
                                TextField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Full Name *',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.space8),
                                TextField(
                                  controller: _shopCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Business / Shop Name',
                                    prefixIcon: Icon(Icons.store_outlined),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.space8),
                                TextField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'Phone Number',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.space8),
                              ],
                              TextField(
                                controller: _userIdCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'User ID *',
                                  prefixIcon: Icon(Icons.alternate_email),
                                ),
                              ),
                              const SizedBox(height: AppTheme.space8),
                              TextField(
                                controller: _passwordCtrl,
                                obscureText: _obscure,
                                decoration: InputDecoration(
                                  labelText: 'Password *',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                              ),
                              if (_createMode) ...[
                                const SizedBox(height: AppTheme.space8),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text(
                                    'Protect app with 4-digit PIN',
                                  ),
                                  value: _enablePinOnCreate,
                                  onChanged: (v) =>
                                      setState(() => _enablePinOnCreate = v),
                                ),
                                if (_enablePinOnCreate)
                                  TextField(
                                    controller: _pinCtrl,
                                    keyboardType: TextInputType.number,
                                    maxLength: 4,
                                    obscureText: true,
                                    decoration: const InputDecoration(
                                      labelText: '4-digit App PIN (optional)',
                                      prefixIcon: Icon(Icons.pin_outlined),
                                    ),
                                  ),
                              ],
                              const SizedBox(height: AppTheme.space12),
                              FilledButton(
                                onPressed: _busy ? null : _submit,
                                child: Text(
                                  _busy
                                      ? 'Please wait...'
                                      : _createMode
                                      ? 'Create Profile & Enter'
                                      : 'Login',
                                ),
                              ),
                            ],
                          ),
                        ),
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
