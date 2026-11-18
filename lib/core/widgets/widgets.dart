/// Shared widgets — the building blocks every feature composes screens from.
///
/// Import this single file to reach them all:
///
/// ```dart
/// import 'package:bookslane_app/core/widgets/widgets.dart';
/// ```
///
/// What belongs here: a widget with no feature knowledge that two or more
/// screens could use. Anything that knows about auth, books or orders belongs
/// in that feature's own `presentation/widgets/` folder instead.
library;

export 'add_pill_button.dart';
export 'anchored_panel.dart';
export 'app_dropdown_field.dart';
export 'app_search_field.dart';
export 'app_text_field.dart';
export 'app_toast.dart';
export 'book_cover.dart';
export 'choice_chip_button.dart';
export 'pagination_bar.dart';
export 'cta_button.dart';
export 'dynamic_filter_panel.dart';
export 'field_label.dart';
export 'html_editor_field.dart';
export 'image_picker_field.dart';
export 'inner_page_app_bar.dart';
export 'list_toolbar.dart';
export 'status_pill.dart';
