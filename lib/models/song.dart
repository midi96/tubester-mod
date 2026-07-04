// SPDX-License-Identifier: GPL-3.0-or-later

/// The song a Hitster card maps to, as read from a mapping CSV row.
class Song {
  final int cardNumber;
  final String artist;
  final String title;

  /// Full YouTube watch URL from the CSV, e.g.
  /// `https://www.youtube.com/watch?v=KzEOvyDcVas`. May be empty for some rows.
  final String youtubeUrl;

  /// Release year (used as the answer in the game). May be `null`.
  final int? year;

  /// The original YouTube video title, if present in the CSV.
  final String? youtubeTitle;

  const Song({
    required this.cardNumber,
    required this.artist,
    required this.title,
    required this.youtubeUrl,
    this.year,
    this.youtubeTitle,
  });

  /// Query used to search YouTube when [youtubeUrl] is missing/unusable.
  String get searchQuery => '$artist $title'.trim();

  bool get hasYoutubeUrl => youtubeUrl.trim().isNotEmpty;
}
