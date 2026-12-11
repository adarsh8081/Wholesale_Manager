import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/theme/app_theme.dart';
import '../data/settings_repository.dart';

/// Gates the app with the configured 4-digit PIN (and optional biometric unlock) on launch
/// or after 1 minute in the background.
class PinLockGate extends ConsumerStatefulWidget {
  const PinLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PinLockGate> createState() => _PinLockGateState();
}

class _PinLockGateState extends ConsumerState<PinLockGate>
    with WidgetsBindingObserver {
  final _pinCtrl = TextEditingController();
  bool _unlocked = false;
  DateTime? _pausedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && _pausedAt != null) {
      if (DateTime.now().difference(_pausedAt!) >= const Duration(minutes: 1)) {
        setState(() {
          _unlocked = false;
          _pinCtrl.clear();
          _error = null;
        });
      }
      _pausedAt = null;
    }
  }

  Future<void> _tryBiometric() async {
    try {
      final auth = LocalAuthentication();
      final canAuth =
          await auth.canCheckBiometrics || await auth.isDeviceSupported();
      if (!canAuth) return;
      final ok = await auth.authenticate(
        localizedReason: 'Unlock Wholesale Manager',
      );
      if (ok && mounted) {
        setState(() => _unlocked = true);
      }
    } catch (_) {
      // Fall back to PIN entry silently if biometric is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(businessSettingsProvider).asData?.value;
    if (settings == null || !settings.hasPin || _unlocked) {
      return widget.child;
    }

    return Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (_) => Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.space24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        size: 48,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(height: AppTheme.space12),
                      Text(
                        'Enter PIN',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppTheme.space16),
                      TextField(
                        controller: _pinCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: true,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          labelText: '4-digit PIN',
                          errorText: _error,
                        ),
                      ),
                      const SizedBox(height: AppTheme.space12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () {
                            final ok = ref
                                .read(settingsRepositoryProvider)
                                .verifyPin(settings, _pinCtrl.text.trim());
                            if (ok) {
                              setState(() {
                                _unlocked = true;
                                _error = null;
                              });
                            } else {
                              setState(() => _error = 'Incorrect PIN');
                            }
                          },
                          child: const Text('Unlock'),
                        ),
                      ),
                      const SizedBox(height: AppTheme.space8),
                      TextButton.icon(
                        onPressed: _tryBiometric,
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Use Biometrics'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
