import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';

/// Many tests show one widget without the app around it. In the app, the localization
/// delegates load the names of days and months; here they are loaded once for all tests.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await initializeDateFormatting();
  await testMain();
}
