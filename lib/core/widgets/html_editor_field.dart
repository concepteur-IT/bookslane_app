import 'dart:convert';

import 'package:dart_quill_delta/dart_quill_delta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';
import 'package:vsc_quill_delta_to_html/vsc_quill_delta_to_html.dart';

import 'package:bookslane_app/core/theme/theme.dart';

/// A basic rich-text editor whose value is HTML: bold, italic, underline,
/// bullet and numbered lists, and undo/redo. That is what thinkerslane stores
/// for a book's descriptions, so what is written here shows the same on its
/// website.
///
/// [initialHtml] may also be plain text from before descriptions were HTML;
/// line breaks in it are kept.
class HtmlEditorField extends StatefulWidget {
  const HtmlEditorField({
    super.key,
    required this.onChanged,
    this.initialHtml = '',
    this.hintText = '',
    this.minHeight = 120,
    this.enabled = true,
  });

  final String initialHtml;
  final ValueChanged<String> onChanged;
  final String hintText;
  final double minHeight;
  final bool enabled;

  @override
  State<HtmlEditorField> createState() => _HtmlEditorFieldState();
}

class _HtmlEditorFieldState extends State<HtmlEditorField> {
  late final QuillController _controller;
  final _focusNode = FocusNode();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller = QuillController(
      document: Document.fromDelta(htmlToDelta(widget.initialHtml)),
      selection: const TextSelection.collapsed(offset: 0),
    )..readOnly = !widget.enabled;
    _controller.document.changes.listen((_) {
      widget.onChanged(deltaToHtml(_controller.document));
    });
  }

  @override
  void didUpdateWidget(HtmlEditorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.readOnly = !widget.enabled;
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: AppColors.inputBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuillSimpleToolbar(
            controller: _controller,
            config: const QuillSimpleToolbarConfig(
              multiRowsDisplay: false,
              showDividers: false,
              showFontFamily: false,
              showFontSize: false,
              showStrikeThrough: false,
              showInlineCode: false,
              showColorButton: false,
              showBackgroundColorButton: false,
              showClearFormat: false,
              showAlignmentButtons: false,
              showDirection: false,
              showHeaderStyle: false,
              showListCheck: false,
              showCodeBlock: false,
              showQuote: false,
              showIndent: false,
              showLink: false,
              showSearchButton: false,
              showSubscript: false,
              showSuperscript: false,
              showSmallButton: false,
              showLineHeightButton: false,
            ),
          ),
          const Divider(height: 1),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.minHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: QuillEditor(
                controller: _controller,
                focusNode: _focusNode,
                scrollController: _scroll,
                config: QuillEditorConfig(
                  placeholder: widget.hintText,
                  minHeight: widget.minHeight,
                  maxHeight: 280,
                  expands: false,
                  scrollable: true,
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prepares a stored description for the HTML parser.
///
/// * Plain text from before descriptions were HTML gets `<br>` for its line
///   breaks (and its `<`/`&` escaped).
/// * The parser runs neighbouring paragraphs together ("one" + "two" becomes
///   "onetwo"), so a boundary between two paragraphs or divs becomes `<br>`.
String _asHtml(String text) {
  final value = text.trim();
  if (value.isEmpty) return value;

  if (!RegExp(r'<[a-zA-Z/][^>]*>').hasMatch(value)) {
    const escape = HtmlEscape(HtmlEscapeMode.element);
    return escape.convert(value).split(RegExp(r'\r?\n')).join('<br>');
  }

  return value.replaceAllMapped(
    RegExp(r'</(p|div)>\s*<(?:p|div)\b[^>]*>', caseSensitive: false),
    (_) => '<br>',
  );
}

/// HTML (or plain text) as an editor document.
Delta htmlToDelta(String html) {
  final source = _asHtml(html);
  if (source.isEmpty) return Delta()..insert('\n');
  final delta = HtmlToDelta().convert(source);
  // A Quill document must end in a newline.
  if (delta.isEmpty ||
      !(delta.last.data is String &&
          (delta.last.data as String).endsWith('\n'))) {
    delta.insert('\n');
  }
  return delta;
}

/// The editor document as HTML — empty when nothing but blanks was typed, so
/// an untouched field stays "no description" instead of `<p></p>`.
String deltaToHtml(Document document) {
  if (document.toPlainText().trim().isEmpty) return '';
  final converter = QuillDeltaToHtmlConverter(
    document.toDelta().toJson().cast<Map<String, dynamic>>(),
    ConverterOptions.forEmail(),
  );
  return converter.convert().trim();
}
