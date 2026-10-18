import 'package:flutter/material.dart';

/// Wraps widgets with a gesture detector that dismisses the active virtual
/// keyboard by releasing input focus when tapping outside text fields.
class KeyboardDismissWrapper extends StatelessWidget {
  final Widget child;
  final HitTestBehavior behavior;

  const KeyboardDismissWrapper({
    super.key,
    required this.child,
    this.behavior = HitTestBehavior.translucent,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: behavior,
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: child,
    );
  }
}
