import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/local_vault_service.dart';

class LocalVaultScreen extends ConsumerStatefulWidget {
  const LocalVaultScreen({super.key});

  @override
  ConsumerState<LocalVaultScreen> createState() => _LocalVaultScreenState();
}

class _LocalVaultScreenState extends ConsumerState<LocalVaultScreen> {
  String _filter = 'all';
  bool _backingUp = false;

  @override
  Widget build(BuildContext context) {
    final vault = ref.watch(localVaultServiceProvider);
    final mediaAsync = ref.watch(mediaVaultStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Local Storage Vault'),
        actions: [
          IconButton(
            icon: _backingUp
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_alt),
            tooltip: 'Save local DB snapshot',
            onPressed: _backingUp
                ? null
                : () async {
                    setState(() => _backingUp = true);
                    await vault.saveInternalBackup();
                    if (mounted) {
                      setState(() => _backingUp = false);
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        const SnackBar(
                          content: Text('Snapshot saved inside app storage'),
                        ),
                      );
                    }
                  },
          ),
        ],
      ),
      body: FutureBuilder<StorageStats>(
        future: vault.computeStats(),
        builder: (context, statSnap) {
          final stats = statSnap.data;
          return Column(
            children: [
              if (stats != null)
                Padding(
                  padding: const EdgeInsets.all(AppTheme.space12),
                  child: Container(
                    padding: const EdgeInsets.all(AppTheme.space16),
                    decoration: BoxDecoration(
                      gradient: AppTheme.heroGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'App-Private Local Storage (Offline)',
                          style: TextStyle(
                            color: Color(0xFFD1FAE5),
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${StorageStats.formatBytes(stats.totalBytes)} · ${stats.itemCount} files',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _StatBadge('Bills/PDFs', stats.billBytes),
                            _StatBadge('Products', stats.productBytes),
                            _StatBadge('Profiles', stats.profileBytes),
                            _StatBadge('Backups', stats.backupBytes),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.space12,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in const [
                        ('all', 'All'),
                        ('bill', 'Bills'),
                        ('purchase', 'Purchases'),
                        ('product', 'Products'),
                        ('backup', 'Backups'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.$2),
                            selected: _filter == f.$1,
                            onSelected: (_) => setState(() => _filter = f.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              Expanded(
                child: mediaAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text(e.toString())),
                  data: (all) {
                    final rows = _filter == 'all'
                        ? all
                        : all.where((m) => m.entityType == _filter).toList();
                    if (rows.isEmpty) {
                      return const EmptyStateWidget(
                        icon: Icons.folder_special_outlined,
                        title: 'No stored media yet',
                        subtitle: 'Captured bill photos, product images, PDFs, and local snapshots live safely here.',
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(AppTheme.space12),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppTheme.space8),
                      itemBuilder: (context, index) {
                        final item = rows[index];
                        final file = File(item.filePath);
                        final isPhoto =
                            item.kind == 'photo' && file.existsSync();
                        return Card(
                          child: ListTile(
                            leading: isPhoto
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      file,
                                      width: 48,
                                      height: 48,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Icon(
                                    item.kind == 'pdf'
                                        ? Icons.picture_as_pdf_outlined
                                        : Icons.storage_outlined,
                                    color: AppTheme.primary,
                                    size: 32,
                                  ),
                            title: Text(
                              item.title?.isNotEmpty == true
                                  ? item.title!
                                  : '${item.entityType.toUpperCase()} · ${item.kind}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${AppDates.formatDisplayEpoch(item.createdAt)} · '
                              '${StorageStats.formatBytes(item.sizeBytes)}'
                              '${item.extractedText?.isNotEmpty == true ? '\nOCR: ${item.extractedText!.replaceAll('\n', ' ').trim()}' : ''}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              if (isPhoto) {
                                showPhotoViewer(
                                  context,
                                  file,
                                  title: item.title ?? 'Stored Photo',
                                );
                              }
                            },
                            trailing: PopupMenuButton<String>(
                              onSelected: (action) async {
                                if (action == 'share' && file.existsSync()) {
                                  await SharePlus.instance.share(
                                    ShareParams(files: [XFile(file.path)]),
                                  );
                                } else if (action == 'delete') {
                                  await vault.deleteAttachment(item);
                                  if (mounted) setState(() {});
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'share',
                                  child: Text('Share'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge(this.label, this.bytes);

  final String label;
  final int bytes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label: ${StorageStats.formatBytes(bytes)}',
        style: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}
