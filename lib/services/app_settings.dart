// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// User-configurable app settings, persisted as JSON in the app support
/// directory (next to the cached mapping CSVs).
///
/// Today this holds the list of mapping sources used to look up card -> song
/// CSVs and the preferred player app for external links; the on-disk format is
/// a plain object so new settings can be added as further keys over time.
class AppSettings {
  /// The built-in mapping source. Always part of [baseUrls] and cannot be
  /// removed, though its priority can be lowered.
  static const String defaultBaseUrl =
      'https://raw.githubusercontent.com/andygruber/songseeker-hitster-playlists/main/';

  static const String _fileName = 'settings.json';

  /// Package name of NewPipe, used to pin external link handling to it.
  static const String newPipePackage = 'org.schabi.newpipe';

  /// Mapping sources in priority order. [CardRepository] tries them top to
  /// bottom until one returns the requested CSV.
  List<String> baseUrls;

  /// Package name of the app that should open YouTube links (e.g. NewPipe);
  /// an empty value means "no preference", falling back to the system default.
  String preferredPlayerPackage;

  AppSettings._(this.baseUrls, this.preferredPlayerPackage);

  /// Reads the persisted settings, falling back to the built-in default for
  /// missing or corrupt entries.
  static Future<AppSettings> load() async {
    var urls = <String>[];
    var playerPackage = '';
    try {
      final file = await _settingsFile();
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          final list = decoded['baseUrls'];
          if (list is List) {
            urls = list
                .map((e) => _normalize(e.toString()))
                .where((e) => e.isNotEmpty)
                .toList();
          }
          final player = decoded['preferredPlayerPackage'];
          if (player is String && player.trim().isNotEmpty) {
            playerPackage = player.trim();
          }
        }
      }
    } catch (_) {
      // Corrupt or unreadable settings fall back to the default source.
    }
    // The default source is non-removable — re-add if a saved file missed it.
    if (!urls.contains(defaultBaseUrl)) urls.add(defaultBaseUrl);
    return AppSettings._(urls, playerPackage);
  }

  /// Persists the settings to the settings file.
  Future<void> save() async {
    final file = await _settingsFile();
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'baseUrls': baseUrls,
        'preferredPlayerPackage': preferredPlayerPackage,
      }),
    );
  }

  static Future<File> _settingsFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// URLs are joined with the CSV file name, so they must end in a slash.
  static String _normalize(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }
}
