// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/hitster_card.dart';
import '../models/song.dart';
import 'app_settings.dart';

/// Looks up the [Song] for a [HitsterCard] using the community mapping CSVs
/// (see [AppSettings] for the configurable download sources).
///
/// CSVs are downloaded on demand and cached on disk (re-downloaded after
/// [_maxCacheAge]) so the app works quickly on repeat scans and survives brief
/// offline moments if a set was fetched before.
class CardRepository {
  CardRepository({http.Client? client}) : _client = client ?? http.Client();

  static const Duration _maxCacheAge = Duration(days: 7);

  final http.Client _client;

  /// Parsed tables keyed by CSV file name, cached for the app's lifetime.
  final Map<String, Map<int, Song>> _memoryCache = {};

  /// Returns the [Song] for [card], or `null` if the card number is not present
  /// in its mapping file. Throws if the mapping file cannot be obtained.
  Future<Song?> lookup(HitsterCard card) async {
    final table = await _loadTable(card.csvFileName);
    return table[card.cardNumber];
  }

  Future<Map<int, Song>> _loadTable(String fileName) async {
    final cached = _memoryCache[fileName];
    if (cached != null) return cached;

    final csvText = await _csvText(fileName);
    final table = _parse(csvText);
    _memoryCache[fileName] = table;
    return table;
  }

  /// Returns the raw mapping CSV for [fileName]: the on-disk cache while it is
  /// fresh, otherwise a download from the configured sources, tried in priority
  /// order until one of them returns the file.
  Future<String> _csvText(String fileName) async {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/$fileName');

    final fresh = await file.exists() &&
        DateTime.now().difference(await file.lastModified()) < _maxCacheAge;
    if (fresh) {
      return file.readAsString();
    }

    final sources = (await AppSettings.load()).baseUrls;
    for (final base in sources) {
      try {
        final resp = await _client.get(Uri.parse('$base$fileName'));
        if (resp.statusCode == 200) {
          await file.writeAsString(resp.body);
          return resp.body;
        }
      } catch (_) {
        // This source failed (network or unexpected status) — try the next.
      }
    }

    // Fall back to a stale cached copy if we have one.
    if (await file.exists()) return file.readAsString();
    throw HttpException(
      'Could not download $fileName from any configured mapping source. '
      'This set may not exist in the mapping data yet.',
    );
  }

  Map<int, Song> _parse(String csvText) {
    // Strip a UTF-8 BOM and normalise line endings so parsing is deterministic.
    var text = csvText;
    if (text.isNotEmpty && text.codeUnitAt(0) == 0xFEFF) {
      text = text.substring(1);
    }
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    final rows = const CsvToListConverter(eol: '\n', shouldParseNumbers: false)
        .convert(text);
    if (rows.isEmpty) return {};

    // Expected header: Card#,Artist,Title,URL,Hashed Info,Youtube-Title,Year
    final header =
        rows.first.map((e) => e.toString().trim().toLowerCase()).toList();
    int col(String name, int fallback) {
      final i = header.indexOf(name);
      return i >= 0 ? i : fallback;
    }

    final cCard = col('card#', 0);
    final cArtist = col('artist', 1);
    final cTitle = col('title', 2);
    final cUrl = col('url', 3);
    final cYtTitle = col('youtube-title', 5);
    final cYear = col('year', 6);

    String cell(List<dynamic> row, int index) =>
        index >= 0 && index < row.length ? row[index].toString().trim() : '';

    final map = <int, Song>{};
    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      final number = int.tryParse(cell(row, cCard));
      if (number == null) continue;
      map[number] = Song(
        cardNumber: number,
        artist: cell(row, cArtist),
        title: cell(row, cTitle),
        youtubeUrl: cell(row, cUrl),
        youtubeTitle: cell(row, cYtTitle).isEmpty ? null : cell(row, cYtTitle),
        year: int.tryParse(cell(row, cYear)),
      );
    }
    return map;
  }

  void dispose() => _client.close();
}
