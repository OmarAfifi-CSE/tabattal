import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../services/desktop_window_service.dart';

/// Helper utility to reliably display native file pickers on Desktop,
/// with a robust fallback on Windows that avoids COM apartment state
/// conflicts (RPC_E_WRONG_THREAD 0x8001010E).
class DesktopFilePickerHelper {
  const DesktopFilePickerHelper._();

  static const String _windowsDialogScript = r'''
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Filter = $env:TABATTAL_DIALOG_FILTER
$dialog.Title = $env:TABATTAL_DIALOG_TITLE
$dialog.RestoreDirectory = $true
if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  [Console]::Out.Write($dialog.FileName)
}
''';

  static Future<String?> pickFileWindows({
    required String filter,
    required String title,
  }) async {
    if (kIsWeb || !Platform.isWindows) return null;

    try {
      final encodedCommand = base64Encode(
        Uint8List.fromList(
          _windowsDialogScript.codeUnits
              .expand((u) => [u & 0xFF, (u >> 8) & 0xFF])
              .toList(),
        ),
      );

      // stdoutEncoding UTF-8 must match the script's OutputEncoding above,
      // otherwise non-Latin filenames (e.g. Arabic) come back garbled and
      // the existsSync check below would wrongly reject them.
      // Pass filter/title via process environment rather than string
      // interpolation so ASCII or Unicode quote characters cannot inject code.
      final result = await Process.run(
        'powershell',
        [
          '-NoProfile',
          '-Sta',
          '-ExecutionPolicy',
          'Bypass',
          '-EncodedCommand',
          encodedCommand,
        ],
        environment: {
          'TABATTAL_DIALOG_FILTER': filter,
          'TABATTAL_DIALOG_TITLE': title,
        },
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );

      // Restore Windows OS focus to the Flutter window immediately
      DesktopWindowService.focus();

      if (result.exitCode == 0) {
        final path = result.stdout.toString().trim();
        if (path.isNotEmpty && File(path).existsSync()) {
          return p.normalize(path);
        }
      } else {
        debugPrint('DesktopFilePickerHelper error: ${result.stderr}');
      }
    } catch (e) {
      debugPrint('DesktopFilePickerHelper exception: $e');
    }
    return null;
  }
}
