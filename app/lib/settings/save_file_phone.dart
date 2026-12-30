import 'package:flutter/services.dart';

const _channel = MethodChannel('app.sumbeam/save-file');

/// Asks where to save the file: the Files sheet on the iPhone, the save panel on the Mac (`SaveFile` in
/// ios/Runner/AppDelegate.swift and macos/Runner/MainFlutterWindow.swift). False when the person cancels.
Future<bool> saveFile(String name, String text) async =>
    // The mark at the start tells spreadsheets that Bangla letters are inside.
    await _channel.invokeMethod<bool>('save', {'name': name, 'text': '\uFEFF$text'}) ?? false;
