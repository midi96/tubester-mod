// SPDX-License-Identifier: GPL-3.0-or-later

/// A Hitster card as identified by its QR code.
///
/// A Hitster QR code encodes only a card *identity* (a language, an optional
/// set/expansion prefix and a card number) as a URL such as:
///
///   http://www.hitstergame.com/de/00268             -> base "de" set, card 268
///   http://www.hitstergame.com/de/aaaa0007/00123    -> "de" expansion, card 123
///
/// It does NOT contain the song title/artist — that mapping lives in the
/// community CSV files (see [csvFileName]).
class HitsterCard {
  /// Language / region code, e.g. `de`, `fr`, `nl`.
  final String language;

  /// Optional set/expansion prefix (e.g. `aaaa0007`), or `null` for the base set.
  final String? prefix;

  /// The card number printed on the card, e.g. `268`.
  final int cardNumber;

  const HitsterCard({
    required this.language,
    this.prefix,
    required this.cardNumber,
  });

  /// The mapping file name in the `songseeker-hitster-playlists` repository
  /// that contains this card, e.g. `hitster-de.csv` or `hitster-de-aaaa0007.csv`.
  String get csvFileName => prefix == null
      ? 'hitster-$language.csv'
      : 'hitster-$language-$prefix.csv';

  /// A short human-readable label, e.g. `de #268` or `de/aaaa0007 #123`.
  String get label => prefix == null
      ? '$language #$cardNumber'
      : '$language/$prefix #$cardNumber';

  @override
  String toString() => 'HitsterCard($label)';
}
