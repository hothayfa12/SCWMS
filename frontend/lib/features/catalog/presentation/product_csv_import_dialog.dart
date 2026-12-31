import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/scwms_theme.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/utils/file_download_stub.dart'
    if (dart.library.js_interop) '../../../core/utils/file_download_web.dart';
import '../../../core/utils/file_picker_stub.dart'
    if (dart.library.js_interop) '../../../core/utils/file_picker_web.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/status_badge.dart';
import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';

/// Bulk Product CSV Import Dialog (PO only):
/// 1. Download CSV Template (`GET /api/v1/products/import/template`)
/// 2. Pick UTF-8 `.csv` file & preview (`POST /api/v1/products/import/preview`)
/// 3. Inspect valid/rejected rows & errors
/// 4. Confirm import (`POST /api/v1/products/import`) — disabled when `validCount == 0`
class ProductCsvImportDialog extends ConsumerStatefulWidget {
  const ProductCsvImportDialog({super.key, this.filePickerOverride});

  final Future<PickedCsvFile?> Function()? filePickerOverride;

  static Future<bool> show(
    BuildContext context, {
    Future<PickedCsvFile?> Function()? filePickerOverride,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => ProductCsvImportDialog(
            filePickerOverride: filePickerOverride,
          ),
    );
    return res == true;
  }

  @override
  ConsumerState<ProductCsvImportDialog> createState() =>
      _ProductCsvImportDialogState();
}

class _ProductCsvImportDialogState
    extends ConsumerState<ProductCsvImportDialog> {
  static const int _maxBytes = 2 * 1024 * 1024; // 2 MB backend limit

  PickedCsvFile? _selectedFile;
  CsvImportPreviewResult? _preview;
  CsvImportCommitResult? _result;
  bool _downloadingTemplate = false;
  bool _previewing = false;
  bool _importing = false;
  String? _error;

  Future<void> _downloadTemplate() async {
    setState(() {
      _downloadingTemplate = true;
      _error = null;
    });
    try {
      final csv =
          await ref
              .read(catalogRepositoryProvider)
              .downloadProductsCsvTemplate();
      downloadCsvFile('products-import-template.csv', csv);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Downloaded products-import-template.csv'),
          ),
        );
      }
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _downloadingTemplate = false);
    }
  }

  Future<void> _chooseAndPreviewFile() async {
    if (_previewing || _importing) return;
    final picker = widget.filePickerOverride ?? pickCsvFile;
    final picked = await picker();
    if (picked == null || !mounted) return;

    // Selecting a new file immediately invalidates any prior preview or result.
    setState(() {
      _selectedFile = picked;
      _preview = null;
      _result = null;
      _error = null;
    });

    if (picked.bytes.isEmpty) {
      setState(() => _error = 'Selected CSV file is empty.');
      return;
    }
    if (picked.bytes.length > _maxBytes) {
      setState(
        () => _error = 'File exceeds the 2 MB upload limit. Please split it.',
      );
      return;
    }

    setState(() => _previewing = true);
    try {
      final preview = await ref
          .read(catalogRepositoryProvider)
          .previewProductsCsv(filename: picked.name, bytes: picked.bytes);
      if (mounted) {
        setState(() {
          _preview = preview;
          _previewing = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _previewing = false;
        });
      }
    }
  }

  Future<void> _confirmImport() async {
    final file = _selectedFile;
    final preview = _preview;
    if (file == null || preview == null || preview.validCount <= 0) return;
    if (_importing) return;

    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final committed = await ref
          .read(catalogRepositoryProvider)
          .importProductsCsv(filename: file.name, bytes: file.bytes);
      if (mounted) {
        setState(() {
          _result = committed;
          _importing = false;
        });
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _importing = false;
        });
      }
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final busy = _previewing || _importing;
    final preview = _preview;
    final result = _result;
    final canConfirm =
        !busy &&
        result == null &&
        _selectedFile != null &&
        preview != null &&
        preview.validCount > 0;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 720),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ScwmsColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: ScwmsColors.borderOf(context)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Import Products from CSV',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: ScwmsColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Upload a UTF-8 CSV file to validate and preview rows before saving (max 1,000 rows, 2 MB).',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: ScwmsColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed:
                        busy
                            ? null
                            : () => Navigator.of(
                              context,
                            ).pop((result?.importedCount ?? 0) > 0),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (result == null) ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: busy ? null : _chooseAndPreviewFile,
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: Text(
                        _selectedFile == null
                            ? 'Choose CSV File'
                            : 'Choose Another CSV',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          busy || _downloadingTemplate
                              ? null
                              : _downloadTemplate,
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: Text(
                        _downloadingTemplate
                            ? 'Downloading...'
                            : 'Download Template',
                      ),
                    ),
                    if (_selectedFile != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: ScwmsColors.tableHeaderOf(context),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: ScwmsColors.borderOf(context),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              size: 16,
                              color: ScwmsColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${_selectedFile!.name} (${_formatSize(_selectedFile!.bytes.length)})',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: ScwmsColors.textPrimaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Required headers: sku, name, categoryId, unitId, salePrice, status  |  Optional: currency, lowStockThreshold, description',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: ScwmsColors.textSecondaryOf(context),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ScwmsColors.errorBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: ScwmsColors.errorFg,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (_previewing)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Validating CSV rows against catalog rules...'),
                    ],
                  ),
                )
              else if (result != null)
                Flexible(child: _buildResultView(result))
              else if (preview != null)
                Flexible(child: _buildPreviewView(preview))
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: ScwmsColors.tableHeaderOf(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ScwmsColors.borderOf(context)),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.table_chart_outlined,
                        size: 36,
                        color: ScwmsColors.textSecondaryOf(context),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Select a CSV file to inspect validation results before importing.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: ScwmsColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (result != null)
                    ElevatedButton(
                      onPressed:
                          () => Navigator.of(
                            context,
                          ).pop(result.importedCount > 0),
                      child: const Text('Done'),
                    )
                  else ...[
                    OutlinedButton(
                      onPressed:
                          busy ? null : () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: canConfirm ? _confirmImport : null,
                      icon:
                          _importing
                              ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.check_circle_outline, size: 17),
                      label: Text(
                        _importing
                            ? 'Importing...'
                            : (preview != null
                                ? 'Confirm Import (${preview.validCount} Valid)'
                                : 'Confirm Import'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewView(CsvImportPreviewResult preview) {
    final errMap = preview.errorsByRow;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _StatChip(
              label: 'Total Rows: ${preview.totalCount}',
              tone: BadgeTone.neutral,
            ),
            _StatChip(
              label: 'Valid: ${preview.validCount}',
              tone: BadgeTone.green,
            ),
            _StatChip(
              label: 'Rejected: ${preview.rejectedCount}',
              tone: preview.rejectedCount > 0 ? BadgeTone.red : BadgeTone.neutral,
            ),
            if (preview.validCount == 0)
              Text(
                'No valid rows to import. Fix the CSV and upload again.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: ScwmsColors.errorTextOf(context),
                ),
              )
            else if (preview.rejectedCount > 0)
              Text(
                'Confirm will import the ${preview.validCount} valid row(s) and skip rejected rows.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: ScwmsColors.textSecondaryOf(context),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Flexible(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ScwmsColors.borderOf(context)),
            ),
            child: SingleChildScrollView(
              child: EnterpriseTableContainer(
                minWidth: 0,
                child: DataTable(
                  headingRowHeight: 40,
                  dataRowMinHeight: 44,
                  dataRowMaxHeight: 56,
                  horizontalMargin: 12,
                  columnSpacing: 14,
                  headingRowColor: WidgetStateProperty.all(
                    ScwmsColors.tableHeaderOf(context),
                  ),
                  columns: const [
                    DataColumn(label: Text('ROW')),
                    DataColumn(label: Text('CHECK')),
                    DataColumn(label: Text('SKU')),
                    DataColumn(label: Text('NAME')),
                    DataColumn(label: Text('CAT / UNIT')),
                    DataColumn(label: Text('PRICE')),
                    DataColumn(label: Text('STATUS')),
                    DataColumn(label: Text('VALIDATION DETAILS')),
                  ],
                  rows: [
                    for (final r in preview.rows)
                      DataRow(
                        cells: [
                          DataCell(Text('${r.row}')),
                          DataCell(
                            StatusBadge(
                              label: r.valid ? 'Valid' : 'Rejected',
                              tone: r.valid ? BadgeTone.green : BadgeTone.red,
                            ),
                          ),
                          DataCell(Text(r.sku ?? '—')),
                          DataCell(Text(r.name ?? '—')),
                          DataCell(
                            Text(
                              '${r.categoryId ?? '—'} / ${r.unitId ?? '—'}',
                            ),
                          ),
                          DataCell(Text(r.salePrice ?? '—')),
                          DataCell(Text(r.status ?? '—')),
                          DataCell(
                            Text(
                              r.valid
                                  ? 'Ready to import'
                                  : (errMap[r.row]?.message ?? 'Invalid row'),
                              style: TextStyle(
                                fontSize: 12.5,
                                color:
                                    r.valid
                                        ? ScwmsColors.textSecondaryOf(context)
                                        : ScwmsColors.errorTextOf(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultView(CsvImportCommitResult result) {
    final hasImported = result.importedCount > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: hasImported ? ScwmsColors.successBg : ScwmsColors.warningBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(
                hasImported
                    ? Icons.check_circle_outline
                    : Icons.warning_amber_rounded,
                color:
                    hasImported
                        ? ScwmsColors.successFg
                        : ScwmsColors.warningFg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Import finished: ${result.importedCount} product(s) created, ${result.rejectedCount} row(s) rejected.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color:
                        hasImported
                            ? ScwmsColors.successFg
                            : ScwmsColors.warningFg,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (result.errors.isNotEmpty) ...[
          const SizedBox(height: 12),
          Flexible(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: ScwmsColors.borderOf(context)),
              ),
              child: SingleChildScrollView(
                child: EnterpriseTableContainer(
                  minWidth: 0,
                  child: DataTable(
                    headingRowHeight: 40,
                    dataRowMinHeight: 44,
                    dataRowMaxHeight: 54,
                    horizontalMargin: 12,
                    columnSpacing: 16,
                    headingRowColor: WidgetStateProperty.all(
                      ScwmsColors.tableHeaderOf(context),
                    ),
                    columns: const [
                      DataColumn(label: Text('ROW')),
                      DataColumn(label: Text('CODE')),
                      DataColumn(label: Text('ERROR MESSAGE')),
                    ],
                    rows: [
                      for (final err in result.errors)
                        DataRow(
                          cells: [
                            DataCell(Text('${err.row}')),
                            DataCell(Text(err.code)),
                            DataCell(
                              Text(
                                err.message,
                                style: TextStyle(
                                  color: ScwmsColors.errorTextOf(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.tone});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return StatusBadge(label: label, tone: tone);
  }
}
