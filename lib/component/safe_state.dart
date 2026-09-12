import 'package:flutter/widgets.dart';

/// Guards a state change that may land after the screen is gone.
///
/// Every network fetch in this app follows the shape
///
///     setState(() { Globals.busy = true; });
///     final response = await httpClient.postPage(...);
///     setState(() { ...parse... });
///
/// and the calls after the `await` throw
/// "setState() called after dispose()" whenever the user leaves the screen
/// before the response arrives. That is easy to hit: the fetches are kicked
/// off from `.then()` callbacks when a detail page pops, and a slow connection
/// widens the window considerably.
///
/// [applyState] performs the mutation either way - the lists and `Globals.busy`
/// are module-level and other screens read them, so skipping the assignment
/// would leave stale data behind - but only asks for a rebuild while the state
/// is still in the tree.
mixin SafeStateMixin<T extends StatefulWidget> on State<T> {
  void applyState(VoidCallback change) {
    if (mounted) {
      setState(change);
    } else {
      change();
    }
  }
}
