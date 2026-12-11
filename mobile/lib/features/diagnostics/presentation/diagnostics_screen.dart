import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../l10n/app_localizations.dart';
import '../data/integrity_service.dart';

class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  IntegrityReport? _report;
  List<ErrorLogData> _errors = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final svc = ref.read(integrityServiceProvider);
    final report = await svc.runCheck();
    final errors = await svc.recentErrors();
    if (mounted) {
      setState(() {
        _report = report;
        _errors = errors;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.diagnostics),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: _loading || _report == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppTheme.space16),
              children: [
                Card(
                  child: ListTile(
                    leading: Icon(
                      _report!.isHealthy ? Icons.check_circle : Icons.warning,
                      color: _report!.isHealthy
                          ? AppTheme.success
                          : AppTheme.danger,
                    ),
                    title: Text(
                      _report!.isHealthy
                          ? 'All database invariants verified'
                          : '${_report!.issues.length} cache mismatch(es) found',
                    ),
                    subtitle: Text(
                      'Products: ${_report!.productCount} · Customers: ${_report!.customerCount} · '
                      'Bills: ${_report!.billCount} · Payments: ${_report!.paymentCount}',
                    ),
                  ),
                ),
                if (!_report!.isHealthy) ...[
                  const SizedBox(height: AppTheme.space8),
                  FilledButton(
                    onPressed: () async {
                      final fixed = await ref
                          .read(integrityServiceProvider)
                          .fixCachedValues();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Fixed $fixed cached value(s)'),
                          ),
                        );
                      }
                      await _refresh();
                    },
                    child: const Text('Fix Cached Values'),
                  ),
                  ..._report!.issues.map(
                    (i) => Card(
                      margin: const EdgeInsets.only(top: AppTheme.space8),
                      child: ListTile(
                        title: Text(i.description),
                        subtitle: Text(
                          'Cached: ${i.cachedValue} · Computed: ${i.computedValue}',
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppTheme.space24),
                Text(
                  'Recent Error Log (${_errors.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppTheme.space8),
                if (_errors.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppTheme.space16),
                      child: Text('No logged errors'),
                    ),
                  )
                else
                  ..._errors.map(
                    (e) => Card(
                      margin: const EdgeInsets.only(bottom: AppTheme.space8),
                      child: ListTile(
                        title: Text(e.area ?? 'app'),
                        subtitle: Text(
                          '${AppDates.formatDisplayEpoch(e.at)} · ${e.message ?? ''}',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
