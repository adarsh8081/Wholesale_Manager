import 'package:material_ui/material_ui.dart';

/// Domain-level user-facing exception with an error code and plain-language message.
class AppException implements Exception {
  const AppException(this.code, this.userMessage);

  final String code;
  final String userMessage;

  @override
  String toString() => 'AppException($code): $userMessage';
}

/// Shows a plain-language error message in a SnackBar.
void showErrorSnackBar(BuildContext context, Object error) {
  final message = error is AppException
      ? error.userMessage
      : error is FormatException
      ? error.message
      : 'Something went wrong. Please try again.';
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
}
