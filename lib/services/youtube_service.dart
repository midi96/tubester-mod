// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Resolves a song to a YouTube watch URL (for handing off to an external app
/// like NewPipe or YouTube). Uses `youtube_explode_dart` only for the search
/// fallback — cards that already carry a URL in the mapping CSV don't need it.
class YoutubeService {
  final YoutubeExplode _yt = YoutubeExplode();

  /// Returns a canonical youtube.com watch URL for the top search result of
  /// [query] (used when a card has no URL in the mapping data).
  Future<String> searchWatchUrl(String query) async {
    final results = await _yt.search.search(query.trim());
    if (results.isEmpty) {
      throw StateError('No YouTube results for "$query".');
    }
    return 'https://www.youtube.com/watch?v=${results.first.id.value}';
  }

  void dispose() => _yt.close();
}
