import 'package:file_selector/file_selector.dart';

/// Opens the phone's or the Mac's own page for picking a file, and gives its text. Null when the person picks none.
Future<String?> pickWithDevice() async => (await openFile())?.readAsString();
