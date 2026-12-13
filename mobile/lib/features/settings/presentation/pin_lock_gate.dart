import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../settings/data/settings_repository.dart';

/// App-level security gate: supports 4-digit tactile PIN keypad and/or device biometrics
/// on launch and after resuming from background.
class PinLockGate extends ConsumerStatefulWidget {
  const PinLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PinLockGate> createState() => _PinLockGateState();
}

class _PinLockGateState extends ConsumerState<PinLockGate>
    with WidgetsBindingObserver {
  String _entered = '';
  bool _unlocked = false;
  bool _promptedBio = false;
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
          _entered = '';
          _error = null;
          _promptedBio = false;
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
        setState(() {
          _unlocked = true;
          _error = null;
          _entered = '';
        });
      }
    } catch (_) {
      // Fall back to PIN entry silently if biometric prompt is cancelled/unavailable.
    }
  }

  void _onDigit(String d, String expectedHash, String salt) {
    if (_entered.length >= 4) return;
    final next = '$_entered$d';
    setState(() {
      _entered = next;
      _error = null;
    });
    if (next.length == 4) {
      final ok = SettingsRepository.hashPin(next, salt) == expectedHash;
      if (ok) {
        setState(() {
          _unlocked = true;
          _entered = '';
          _error = null;
        });
      } else {
        setState(() {
          _entered = '';
          _error = 'Incorrect PIN';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(businessSettingsProvider).asData?.value;
    if (settings == null ||
        (!settings.hasPin && !settings.biometricsEnabled) ||
        _unlocked) {
      return widget.child;
    }

    if (settings.biometricsEnabled && !_promptedBio) {
      _promptedBio = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_tryBiometric());
      });
    }

    return Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (_) => Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.space24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: AppTheme.heroGradient,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.lock_rounded,
                            size: 36,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppTheme.space16),
                        Text(
                          settings.hasPin
                              ? 'Enter Security PIN'
                              : 'Biometric Protection',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          settings.businessName,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        if (settings.hasPin) ...[
                          const SizedBox(height: AppTheme.space24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(4, (i) {
                              final filled = i < _entered.length;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: filled
                                      ? AppTheme.primary
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: _error != null
                                        ? AppTheme.danger
                                        : AppTheme.primary,
                                    width: 2,
                                  ),
                                ),
                              );
                            }),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _error!,
                              style: const TextStyle(
                                color: AppTheme.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppTheme.space24),
                          _PinKeypad(
                            onDigit: (d) =>
                                _onDigit(d, settings.pinHash, settings.pinSalt),
                            onBackspace: () {
                              if (_entered.isEmpty) return;
                              setState(() {
                                _entered = _entered.substring(
                                  0,
                                  _entered.length - 1,
                                );
                              });
                            },
                            onBiometric: _tryBiometric,
                          ),
                        ] else ...[
                          const SizedBox(height: AppTheme.space24),
                          FilledButton.icon(
                            onPressed: _tryBiometric,
                            icon: const Icon(Icons.fingerprint),
                            label: const Text('Unlock with Biometrics'),
                          ),
                        ],
                      ],
                    ),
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

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onBiometric,
  });

  final void Function(String) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['BIO', '0', 'DEL'],
    ];

    return Column(
      children: rows
          .map(
            (row) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: row.map((key) {
                  if (key == 'BIO') {
                    return IconButton(
                      onPressed: onBiometric,
                      icon: const Icon(Icons.fingerprint, size: 28),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(68, 58),
                      ),
                    );
                  }
                  if (key == 'DEL') {
                    return IconButton(
                      onPressed: onBackspace,
                      icon: const Icon(Icons.backspace_outlined, size: 24),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(68, 58),
                      ),
                    );
                  }
                  return OutlinedButton(
                    onPressed: () => onDigit(key),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(68, 58),
                      shape: const CircleBorder(),
                    ),
                    child: Text(
                      key,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          )
          .toList(),
    );
  }
}
