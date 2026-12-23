import 'package:flutter/material.dart';

/// Shows a list of actions in a bottom sheet.
///
/// The sheet takes the height its [children] need and scrolls when the screen
/// is too short for them. A plain sheet stops at 9/16 of the screen, which cut
/// off the last actions of a message on short phones.
Future<T?> showActionSheet<T>({
  required BuildContext context,
  required List<Widget> Function(BuildContext sheet) children,
}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: children(sheet)),
    ),
  ),
);
