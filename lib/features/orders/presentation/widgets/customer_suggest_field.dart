import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bookslane_app/core/theme/theme.dart';
import 'package:bookslane_app/core/widgets/widgets.dart';
import 'package:bookslane_app/features/orders/domain/entities/order.dart';

/// A text field that suggests the seller's past customers as they type.
///
/// Used for both Name and Mobile on the customer screen: [displayText] says
/// which part of a suggestion goes in this field when it is picked, and
/// [onSelected] lets the screen fill the others. Typing by hand never needs a
/// suggestion — they are only a shortcut.
class CustomerSuggestField extends StatefulWidget {
  const CustomerSuggestField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.search,
    required this.onSelected,
    required this.displayText,
    required this.hintText,
    required this.prefixIcon,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.enabled = true,
    this.validator,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Future<List<CustomerSuggestion>> Function(String query) search;
  final ValueChanged<CustomerSuggestion> onSelected;
  final String Function(CustomerSuggestion suggestion) displayText;
  final String hintText;
  final IconData prefixIcon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final bool enabled;
  final FormFieldValidator<String>? validator;

  @override
  State<CustomerSuggestField> createState() => _CustomerSuggestFieldState();
}

class _CustomerSuggestFieldState extends State<CustomerSuggestField> {
  static const _debounce = Duration(milliseconds: 300);
  static const _minChars = 2;

  /// Only the latest keystroke's search may answer; older ones return nothing.
  int _latest = 0;

  Future<Iterable<CustomerSuggestion>> _options(TextEditingValue value) async {
    final query = value.text.trim();
    final mine = ++_latest;
    if (query.length < _minChars) return const [];

    await Future<void>.delayed(_debounce);
    if (mine != _latest) return const [];

    final found = await widget.search(query);
    return mine == _latest ? found : const [];
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<CustomerSuggestion>(
      textEditingController: widget.controller,
      focusNode: widget.focusNode,
      optionsBuilder: _options,
      displayStringForOption: widget.displayText,
      onSelected: widget.onSelected,
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          AppTextField(
            controller: controller,
            focusNode: focusNode,
            hintText: widget.hintText,
            prefixIcon: widget.prefixIcon,
            keyboardType: widget.keyboardType,
            textCapitalization: widget.textCapitalization,
            textInputAction: widget.textInputAction,
            enabled: widget.enabled,
            validator: widget.validator,
          ),
      optionsViewBuilder: (context, onSelected, options) {
        final list = options.toList();
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: AppRadius.mdAll,
            color: AppColors.surfaceBackground,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: 240,
                maxWidth: MediaQuery.sizeOf(context).width - AppSpacing.md * 2,
              ),
              child: ListView.separated(
                key: const Key('customer-suggestions'),
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final customer = list[i];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.history_rounded, size: 20),
                    title: Text(customer.name, style: AppTypography.bodyLarge),
                    subtitle: Text(
                      customer.mobile,
                      style: AppTypography.caption,
                    ),
                    onTap: () => onSelected(customer),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
