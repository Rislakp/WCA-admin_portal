import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

const Color unaniStructuredPrimaryColor = Color(0xFF5F0515);
const Color unaniStructuredLightBg = Color(0xFFF9EAEB);

const List<String> unaniCanonicalQuestionTypes = <String>[
  'standard_mcq',
  'two_statement',
  'assertion_reason',
  'multiple_statement',
  'statement_assumption',
  'statement_conclusion',
  'statement_argument',
  'clinical_case',
  'image_based',
];

const Map<String, String> unaniQuestionTypeLabels = <String, String>{
  'standard_mcq': 'Standard MCQ',
  'two_statement': 'Two Statement',
  'assertion_reason': 'Assertion & Reason',
  'multiple_statement': 'Multiple Statement',
  'statement_assumption': 'Statement & Assumption',
  'statement_conclusion': 'Statement & Conclusion',
  'statement_argument': 'Statement & Argument',
  'clinical_case': 'Clinical Case',
  'image_based': 'Image Based',
};

const Map<String, String> _unaniTypeAliases = <String, String>{
  'standard_mcq': 'standard_mcq',
  'standard': 'standard_mcq',
  'mcq': 'standard_mcq',
  'single_choice': 'standard_mcq',
  'two_statement': 'two_statement',
  'two_statements': 'two_statement',
  'statement_i_ii': 'two_statement',
  'two_statement_evaluation': 'two_statement',
  'assertion_reason': 'assertion_reason',
  'assertion_and_reason': 'assertion_reason',
  'multiple_statement': 'multiple_statement',
  'multiple_statements': 'multiple_statement',
  'multiple_statement_selection': 'multiple_statement',
  'statement_assumption': 'statement_assumption',
  'statement_and_assumption': 'statement_assumption',
  'statement_assumptions': 'statement_assumption',
  'statement_conclusion': 'statement_conclusion',
  'statement_and_conclusion': 'statement_conclusion',
  'statement_conclusions': 'statement_conclusion',
  'statement_argument': 'statement_argument',
  'statement_and_argument': 'statement_argument',
  'statement_arguments': 'statement_argument',
  'clinical_case': 'clinical_case',
  'clinical_case_based': 'clinical_case',
  'case_based': 'clinical_case',
  'image_based': 'image_based',
  'image': 'image_based',
  'image_mcq': 'image_based',
};

String normalizeUnaniQuestionType(String? rawType) {
  if (rawType == null || rawType.trim().isEmpty) {
    return 'standard_mcq';
  }
  final key = rawType
      .trim()
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[\s-]+'), '_')
      .replaceAll(RegExp(r'[^a-z0-9_]'), '');
  return _unaniTypeAliases[key] ?? 'standard_mcq';
}

String unaniQuestionTypeDisplayLabel(String? rawType) {
  final normalized = normalizeUnaniQuestionType(rawType);
  return unaniQuestionTypeLabels[normalized] ?? 'Standard MCQ';
}

bool isUnaniDataImageUri(String? url) {
  if (url == null) return false;
  return url.trim().toLowerCase().startsWith('data:image/');
}

Uint8List? decodeUnaniDataImageBytes(String? rawUrl) {
  if (rawUrl == null) return null;
  final trimmed = rawUrl.trim();
  if (!trimmed.toLowerCase().startsWith('data:image/')) return null;
  final commaIndex = trimmed.indexOf(',');
  if (commaIndex == -1 || commaIndex + 1 >= trimmed.length) return null;
  try {
    final encoded = trimmed.substring(commaIndex + 1).replaceAll(RegExp(r'\s+'), '');
    return base64Decode(encoded);
  } catch (_) {
    return null;
  }
}

class UnaniQuestionImageView extends StatelessWidget {
  final Uint8List? bytes;
  final String? url;
  final double? maxWidth;
  final double? maxHeight;
  final BoxFit fit;
  final bool enableZoom;

  const UnaniQuestionImageView({
    super.key,
    this.bytes,
    this.url,
    this.maxWidth = 520,
    this.maxHeight,
    this.fit = BoxFit.contain,
    this.enableZoom = true,
  });

  void _openZoomDialog(BuildContext context, {Uint8List? effectiveBytes, String? trimmedUrl}) {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.black87,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 5.0,
              child: Center(
                child: effectiveBytes != null && effectiveBytes.isNotEmpty
                    ? Image.memory(effectiveBytes, fit: BoxFit.contain)
                    : Image.network(trimmedUrl ?? '', fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                tooltip: 'Close preview',
                onPressed: () => Navigator.of(dialogCtx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wrapFramedZoomable(
    BuildContext context,
    Widget imageWidget, {
    Uint8List? effectiveBytes,
    String? trimmedUrl,
  }) {
    final framed = Container(
      constraints: BoxConstraints(
        maxWidth: maxWidth ?? double.infinity,
        maxHeight: maxHeight ?? double.infinity,
      ),
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      alignment: Alignment.center,
      child: imageWidget,
    );
    final Widget interactive = !enableZoom
        ? framed
        : InkWell(
            onTap: () => _openZoomDialog(
              context,
              effectiveBytes: effectiveBytes,
              trimmedUrl: trimmedUrl,
            ),
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                framed,
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.zoom_in_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
    return Center(child: interactive);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBytes = bytes ?? decodeUnaniDataImageBytes(url);
    if (effectiveBytes != null && effectiveBytes.isNotEmpty) {
      return _wrapFramedZoomable(
        context,
        Image.memory(
          effectiveBytes,
          fit: fit,
          alignment: Alignment.center,
          errorBuilder: (_, _, _) => _buildErrorBox(context),
        ),
        effectiveBytes: effectiveBytes,
      );
    }

    final trimmed = url?.trim() ?? '';
    if (trimmed.isEmpty) {
      return const SizedBox.shrink();
    }

    if (isUnaniDataImageUri(trimmed)) {
      return _buildErrorBox(context, message: 'Invalid embedded image data');
    }

    return _wrapFramedZoomable(
      context,
      Image.network(
        trimmed,
        fit: fit,
        alignment: Alignment.center,
        errorBuilder: (_, _, _) => _buildErrorBox(context),
      ),
      trimmedUrl: trimmed,
    );
  }

  Widget _buildErrorBox(
    BuildContext context, {
    String message = 'Unable to load image preview',
  }) {
    final theme = Theme.of(context);
    return Container(
      height: 84,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class UnaniQuestionTypeBadge extends StatelessWidget {
  final String questionType;

  const UnaniQuestionTypeBadge({super.key, required this.questionType});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? unaniStructuredPrimaryColor.withValues(alpha: 0.35)
            : unaniStructuredLightBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: unaniStructuredPrimaryColor.withValues(alpha: 0.25),
        ),
      ),
      child: Text(
        unaniQuestionTypeDisplayLabel(questionType),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isDark
              ? const Color(0xFFFCA5A5)
              : unaniStructuredPrimaryColor,
        ),
      ),
    );
  }
}

class UnaniStructuredQuestionBody extends StatelessWidget {
  final String questionType;
  final Map<String, dynamic>? questionData;
  final String? passage;
  final dynamic tableData;
  final String? imageCaption;

  const UnaniStructuredQuestionBody({
    super.key,
    required this.questionType,
    this.questionData,
    this.passage,
    this.tableData,
    this.imageCaption,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedType = normalizeUnaniQuestionType(questionType);
    final data = questionData ?? const <String, dynamic>{};
    final widgets = <Widget>[];

    if (passage != null && passage!.trim().isNotEmpty) {
      widgets.add(_buildInfoBlock(context, 'Passage', passage!.trim()));
    }

    switch (normalizedType) {
      case 'two_statement':
        final s1 = (data['statement1'] ?? data['statementI'] ?? '').toString().trim();
        final s2 = (data['statement2'] ?? data['statementII'] ?? '').toString().trim();
        if (s1.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Statement I', s1));
        }
        if (s2.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Statement II', s2));
        }
        break;
      case 'assertion_reason':
        final assertion = (data['assertion'] ?? '').toString().trim();
        final reason = (data['reason'] ?? '').toString().trim();
        if (assertion.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Assertion (A)', assertion));
        }
        if (reason.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Reason (R)', reason));
        }
        break;
      case 'multiple_statement':
        final statements = _extractSubList(data['statements'], defaultPrefix: 'Statement');
        for (final entry in statements) {
          widgets.add(_buildInfoBlock(context, entry.$1, entry.$2));
        }
        break;
      case 'statement_assumption':
      case 'statement_conclusion':
      case 'statement_argument':
        final listKey = normalizedType == 'statement_assumption'
            ? 'assumptions'
            : (normalizedType == 'statement_conclusion'
                  ? 'conclusions'
                  : 'arguments');
        final prefix = normalizedType == 'statement_assumption'
            ? 'Assumption'
            : (normalizedType == 'statement_conclusion'
                  ? 'Conclusion'
                  : 'Argument');
        final rawMain = (data['mainStatement'] ?? data['statement'] ?? '').toString().trim();
        final resolved = _resolveSubStatementBundle(
          data,
          listKey: listKey,
          prefix: prefix,
          rawMain: rawMain,
        );
        if (resolved.mainStatement.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Statement', resolved.mainStatement));
        }
        for (final entry in resolved.items) {
          widgets.add(_buildInfoBlock(context, entry.$1, entry.$2));
        }
        break;
      case 'clinical_case':
        final caseDesc = (data['caseDescription'] ?? '').toString().trim();
        if (caseDesc.isNotEmpty) {
          widgets.add(_buildInfoBlock(context, 'Case Description', caseDesc));
        }
        if (data['patientMeta'] is Map && (data['patientMeta'] as Map).isNotEmpty) {
          final metaText = (data['patientMeta'] as Map).entries
              .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
              .map((e) => '${e.key}: ${e.value}')
              .join(' • ');
          if (metaText.isNotEmpty) {
            widgets.add(_buildInfoBlock(context, 'Patient Metadata', metaText));
          }
        }
        break;
      case 'image_based':
        break;
      case 'standard_mcq':
      default:
        break;
    }

    if (imageCaption != null && imageCaption!.trim().isNotEmpty) {
      widgets.add(_buildInfoBlock(context, 'Image Caption', imageCaption!.trim()));
    }

    if (data['attachments'] is List && (data['attachments'] as List).isNotEmpty) {
      final attachments = (data['attachments'] as List).whereType<Map>().toList();
      for (int i = 0; i < attachments.length; i++) {
        final att = attachments[i];
        final attUrl = (att['url'] ?? att['imageUrl'] ?? '').toString().trim();
        final attCaption = (att['caption'] ?? '').toString().trim();
        if (attUrl.isNotEmpty) {
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: UnaniQuestionImageView(url: attUrl, maxHeight: 160),
                  ),
                  if (attCaption.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      attCaption,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          );
        }
      }
    }

    if (tableData != null) {
      final tableWidget = _buildTablePreview(context, tableData);
      if (tableWidget != null) {
        widgets.add(tableWidget);
      }
    }

    if (widgets.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets
          .map((w) => Padding(padding: const EdgeInsets.only(top: 8), child: w))
          .toList(),
    );
  }

  ({String mainStatement, List<(String, String)> items}) _resolveSubStatementBundle(
    Map<String, dynamic> data, {
    required String listKey,
    required String prefix,
    required String rawMain,
  }) {
    final directRaw = data[listKey] ?? data['subStatements'] ?? data['statements'];
    var items = _extractSubList(directRaw, defaultPrefix: prefix);
    if (items.isEmpty) {
      items = _extractNumberedKeys(data, prefix);
    }
    var cleanMain = rawMain;
    if (items.isEmpty && rawMain.isNotEmpty) {
      final split = _splitBundledMainAndSubItems(rawMain, prefix);
      if (split.items.isNotEmpty) {
        cleanMain = split.mainStatement;
        items = split.items;
      }
    }
    return (mainStatement: cleanMain, items: items);
  }

  List<(String, String)> _extractNumberedKeys(
    Map<String, dynamic> data,
    String prefix,
  ) {
    final lowerPrefix = prefix.toLowerCase();
    final out = <(String, String)>[];
    for (int i = 1; i <= 6; i++) {
      final val = data['$lowerPrefix$i'] ??
          data['${lowerPrefix}_$i'] ??
          data['$prefix$i'];
      if (val != null && val.toString().trim().isNotEmpty) {
        out.add(('$prefix $i', val.toString().trim()));
      }
    }
    return out;
  }

  ({String mainStatement, List<(String, String)> items})
  _splitBundledMainAndSubItems(String rawMain, String prefix) {
    final headingRe = RegExp(
      r'(?:^|\n)\s*(Assumptions?|Conclusions?|Arguments?)\s*[:\-]?\s*\n([\s\S]+)$',
      caseSensitive: false,
    );
    final m = headingRe.firstMatch(rawMain);
    if (m == null) return (mainStatement: rawMain, items: const []);
    final cleanMain = rawMain.substring(0, m.start).trim();
    final tail = (m.group(2) ?? '').trim();
    final itemRe = RegExp(
      r'(?:^|\n)\s*(?:[•\-*]\s*)?(I{1,3}|IV|V|VI{0,3}|[1-6])[\.\)]\s+([^\n]+)',
    );
    final items = <(String, String)>[];
    for (final im in itemRe.allMatches(tail)) {
      final txt = (im.group(2) ?? '').trim();
      if (txt.isNotEmpty) {
        items.add(('$prefix ${items.length + 1}', txt));
      }
    }
    return (mainStatement: cleanMain.isNotEmpty ? cleanMain : rawMain, items: items);
  }

  List<(String, String)> _extractSubList(
    dynamic rawList, {
    required String defaultPrefix,
  }) {
    if (rawList is Map) {
      final out = <(String, String)>[];
      int idx = 0;
      for (final entry in rawList.entries) {
        final txt = entry.value?.toString().trim() ?? '';
        if (txt.isNotEmpty) {
          out.add(('$defaultPrefix ${idx + 1}', txt));
          idx += 1;
        }
      }
      return out;
    }
    if (rawList is! List) return const [];
    final out = <(String, String)>[];
    for (int i = 0; i < rawList.length; i++) {
      final item = rawList[i];
      if (item is Map) {
        final label = (item['label'] ?? '$defaultPrefix ${i + 1}').toString().trim();
        final text = (item['text'] ?? item['value'] ?? item['content'] ?? '').toString().trim();
        if (text.isNotEmpty) {
          out.add((label, text));
        }
      } else if (item != null && item.toString().trim().isNotEmpty) {
        out.add(('$defaultPrefix ${i + 1}', item.toString().trim()));
      }
    }
    return out;
  }

  Widget _buildInfoBlock(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: unaniStructuredPrimaryColor,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget? _buildTablePreview(BuildContext context, dynamic rawTable) {
    List<List<String>> rows = [];
    if (rawTable is Map) {
      final headers = (rawTable['headers'] is List)
          ? (rawTable['headers'] as List).map((e) => e.toString()).toList()
          : <String>[];
      final rawRows = (rawTable['rows'] is List) ? rawTable['rows'] as List : const [];
      if (headers.isNotEmpty) rows.add(headers);
      for (final r in rawRows) {
        if (r is List) {
          rows.add(r.map((e) => e.toString()).toList());
        }
      }
    } else if (rawTable is List) {
      for (final r in rawTable) {
        if (r is List) {
          rows.add(r.map((e) => e.toString()).toList());
        }
      }
    }
    if (rows.isEmpty) return null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: Theme.of(context).dividerColor),
        children: rows
            .map(
              (r) => TableRow(
                children: r
                    .map(
                      (cell) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Text(cell, style: const TextStyle(fontSize: 12.5)),
                      ),
                    )
                    .toList(),
              ),
            )
            .toList(),
      ),
    );
  }
}


/// Reusable format-specific structured fields editor for Unani questions.
/// Mutates [questionData] safely while preserving unrelated keys across format switches.
class UnaniStructuredFieldsEditor extends StatefulWidget {
  final String questionType;
  final Map<String, dynamic> questionData;
  final TextEditingController? passageController;
  final TextEditingController? imageCaptionController;
  final VoidCallback? onChanged;

  const UnaniStructuredFieldsEditor({
    super.key,
    required this.questionType,
    required this.questionData,
    this.passageController,
    this.imageCaptionController,
    this.onChanged,
  });

  @override
  State<UnaniStructuredFieldsEditor> createState() =>
      _UnaniStructuredFieldsEditorState();
}

class _UnaniStructuredFieldsEditorState
    extends State<UnaniStructuredFieldsEditor> {
  final Map<String, TextEditingController> _controllers = {};

  TextEditingController _ctrlFor(String key, [String initial = '']) {
    return _controllers.putIfAbsent(
      key,
      () => TextEditingController(text: initial),
    );
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _readString(String key, [String? altKey]) {
    final val = widget.questionData[key] ??
        (altKey != null ? widget.questionData[altKey] : null);
    return val?.toString() ?? '';
  }

  List<Map<String, dynamic>> _ensureSubList(
    String key,
    String prefix, {
    int minItems = 2,
  }) {
    dynamic raw = widget.questionData[key];
    if (raw == null && key != 'statements') {
      raw = widget.questionData['subStatements'] ?? widget.questionData['statements'];
    }
    final list = <Map<String, dynamic>>[];
    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        final item = raw[i];
        if (item is Map) {
          list.add({
            'label': (item['label'] ?? '$prefix ${i + 1}').toString(),
            'text': (item['text'] ?? item['value'] ?? item['content'] ?? '').toString(),
          });
        } else if (item != null) {
          list.add({
            'label': '$prefix ${i + 1}',
            'text': item.toString(),
          });
        }
      }
    } else if (raw is Map) {
      int idx = 0;
      for (final entry in raw.entries) {
        final txt = entry.value?.toString() ?? '';
        list.add({
          'label': '$prefix ${idx + 1}',
          'text': txt,
        });
        idx += 1;
      }
    }
    if (list.isEmpty) {
      final lowerPrefix = prefix.toLowerCase();
      for (int i = 1; i <= 6; i++) {
        final val = widget.questionData['$lowerPrefix$i'] ??
            widget.questionData['${lowerPrefix}_$i'] ??
            widget.questionData['$prefix$i'];
        if (val != null && val.toString().trim().isNotEmpty) {
          list.add({'label': '$prefix $i', 'text': val.toString().trim()});
        }
      }
    }
    if (list.isEmpty && key != 'statements') {
      final rawMain = _readString('mainStatement', 'statement');
      final headingRe = RegExp(
        r'(?:^|\n)\s*(Assumptions?|Conclusions?|Arguments?)\s*[:\-]?\s*\n([\s\S]+)$',
        caseSensitive: false,
      );
      final m = headingRe.firstMatch(rawMain);
      if (m != null) {
        final cleanMain = rawMain.substring(0, m.start).trim();
        final tail = (m.group(2) ?? '').trim();
        final itemRe = RegExp(
          r'(?:^|\n)\s*(?:[•\-*]\s*)?(I{1,3}|IV|V|VI{0,3}|[1-6])[\.\)]\s+([^\n]+)',
        );
        for (final im in itemRe.allMatches(tail)) {
          final txt = (im.group(2) ?? '').trim();
          if (txt.isNotEmpty) {
            list.add({'label': '$prefix ${list.length + 1}', 'text': txt});
          }
        }
        if (list.isNotEmpty && cleanMain.isNotEmpty) {
          widget.questionData['mainStatement'] = cleanMain;
        }
      }
    }
    while (list.length < minItems) {
      list.add({
        'label': '$prefix ${list.length + 1}',
        'text': '',
      });
    }
    widget.questionData[key] = list;
    if (key != 'statements') {
      widget.questionData['subStatements'] = list;
    }
    return list;
  }

  Widget _buildTextField({
    required String fieldKey,
    required String label,
    required String hint,
    required String initialValue,
    required ValueChanged<String> onChanged,
    int minLines = 1,
  }) {
    final ctrl = _ctrlFor(fieldKey, initialValue);
    if (ctrl.text != initialValue && !ctrl.selection.isValid) {
      ctrl.text = initialValue;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        minLines: minLines,
        maxLines: null,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          isDense: true,
        ),
        onChanged: (val) {
          onChanged(val);
          widget.onChanged?.call();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = normalizeUnaniQuestionType(widget.questionType);
    final children = <Widget>[];

    if (widget.passageController != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: widget.passageController,
            minLines: 2,
            maxLines: null,
            decoration: const InputDecoration(
              labelText: 'Passage / Context (Optional)',
              hintText: 'Shared passage or context if applicable',
              isDense: true,
            ),
            onChanged: (_) => widget.onChanged?.call(),
          ),
        ),
      );
    }

    switch (type) {
      case 'two_statement':
        children.add(
          _buildTextField(
            fieldKey: 'two_statement_1',
            label: 'Statement I',
            hint: 'Enter Statement I',
            initialValue: _readString('statement1', 'statementI'),
            minLines: 2,
            onChanged: (val) => widget.questionData['statement1'] = val,
          ),
        );
        children.add(
          _buildTextField(
            fieldKey: 'two_statement_2',
            label: 'Statement II',
            hint: 'Enter Statement II',
            initialValue: _readString('statement2', 'statementII'),
            minLines: 2,
            onChanged: (val) => widget.questionData['statement2'] = val,
          ),
        );
        break;

      case 'assertion_reason':
        children.add(
          _buildTextField(
            fieldKey: 'ar_assertion',
            label: 'Assertion (A)',
            hint: 'Enter Assertion (A)',
            initialValue: _readString('assertion'),
            minLines: 2,
            onChanged: (val) => widget.questionData['assertion'] = val,
          ),
        );
        children.add(
          _buildTextField(
            fieldKey: 'ar_reason',
            label: 'Reason (R)',
            hint: 'Enter Reason (R)',
            initialValue: _readString('reason'),
            minLines: 2,
            onChanged: (val) => widget.questionData['reason'] = val,
          ),
        );
        break;

      case 'multiple_statement':
        final list = _ensureSubList('statements', 'Statement');
        children.add(_buildDynamicListSection('Statements', 'statements', 'Statement', list));
        break;

      case 'statement_assumption':
      case 'statement_conclusion':
      case 'statement_argument':
        final listKey = type == 'statement_assumption'
            ? 'assumptions'
            : (type == 'statement_conclusion' ? 'conclusions' : 'arguments');
        final prefix = type == 'statement_assumption'
            ? 'Assumption'
            : (type == 'statement_conclusion' ? 'Conclusion' : 'Argument');
        final list = _ensureSubList(listKey, prefix);
        children.add(
          _buildTextField(
            fieldKey: '${type}_main',
            label: 'Main Statement',
            hint: 'Enter main statement',
            initialValue: _readString('mainStatement', 'statement'),
            minLines: 2,
            onChanged: (val) => widget.questionData['mainStatement'] = val,
          ),
        );
        children.add(_buildDynamicListSection('${prefix}s', listKey, prefix, list));
        break;

      case 'clinical_case':
        children.add(
          _buildTextField(
            fieldKey: 'clinical_case_desc',
            label: 'Case Description',
            hint: 'Enter clinical case details',
            initialValue: _readString('caseDescription'),
            minLines: 3,
            onChanged: (val) => widget.questionData['caseDescription'] = val,
          ),
        );
        final patientMeta = widget.questionData['patientMeta'] is Map
            ? Map<String, dynamic>.from(widget.questionData['patientMeta'] as Map)
            : <String, dynamic>{};
        children.add(
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  fieldKey: 'clinical_age',
                  label: 'Age (Optional)',
                  hint: 'e.g. 42 yrs',
                  initialValue: (patientMeta['age'] ?? '').toString(),
                  onChanged: (val) {
                    patientMeta['age'] = val;
                    widget.questionData['patientMeta'] = patientMeta;
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildTextField(
                  fieldKey: 'clinical_gender',
                  label: 'Gender (Optional)',
                  hint: 'e.g. Female',
                  initialValue: (patientMeta['gender'] ?? '').toString(),
                  onChanged: (val) {
                    patientMeta['gender'] = val;
                    widget.questionData['patientMeta'] = patientMeta;
                  },
                ),
              ),
            ],
          ),
        );
        break;

      case 'image_based':
        if (widget.imageCaptionController != null) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TextField(
                controller: widget.imageCaptionController,
                decoration: const InputDecoration(
                  labelText: 'Image Caption (Optional)',
                  hintText: 'Enter caption or figure label',
                  isDense: true,
                ),
                onChanged: (_) => widget.onChanged?.call(),
              ),
            ),
          );
        }
        break;

      case 'standard_mcq':
      default:
        break;
    }

    if (children.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _buildDynamicListSection(
    String title,
    String listKey,
    String prefix,
    List<Map<String, dynamic>> items,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < items.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTextField(
                  fieldKey: '${listKey}_$i',
                  label: (items[i]['label'] ?? '$prefix ${i + 1}').toString(),
                  hint: 'Enter $prefix ${i + 1}',
                  initialValue: (items[i]['text'] ?? '').toString(),
                  onChanged: (val) {
                    items[i]['text'] = val;
                    widget.questionData[listKey] = items;
                    if (listKey != 'statements') {
                      widget.questionData['subStatements'] = items;
                    }
                  },
                ),
              ),
              if (items.length > 2)
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Remove $prefix',
                  onPressed: () {
                    setState(() {
                      items.removeAt(i);
                      _controllers.remove('${listKey}_$i')?.dispose();
                      widget.questionData[listKey] = items;
                      if (listKey != 'statements') {
                        widget.questionData['subStatements'] = items;
                      }
                    });
                    widget.onChanged?.call();
                  },
                ),
            ],
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              setState(() {
                items.add({
                  'label': '$prefix ${items.length + 1}',
                  'text': '',
                });
                widget.questionData[listKey] = items;
                if (listKey != 'statements') {
                  widget.questionData['subStatements'] = items;
                }
              });
              widget.onChanged?.call();
            },
            icon: const Icon(Icons.add_rounded, size: 16),
            label: Text('Add $prefix'),
          ),
        ),
      ],
    );
  }
}
