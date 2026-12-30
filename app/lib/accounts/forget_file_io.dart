import 'dart:io';

/// Deletes a file the photo picker left, such as the whole card photo (CC22).
Future<void> forgetFile(String path) async {
  try {
    await File(path).delete();
  } on FileSystemException {
    // Gone already, or the picker's own copy that the app can't delete.
  }
}
