// SPDX-License-Identifier: GPL-3.0-or-later
import '../models/hitster_card.dart';

/// Parses the raw text of a scanned QR code into a [HitsterCard].
///
/// Handles the known Hitster URL shapes and is lenient about a missing scheme:
///
///   https://www.hitstergame.com/de/00268
///   http://www.hitstergame.com/de/00268
///   www.hitstergame.com/de/aaaa0007/00123
class QrParser {
  static HitsterCard? parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;

    Uri? uri = Uri.tryParse(text);
    // If there's no scheme, `host` is empty and the value ends up in `path`.
    // Prefix a scheme so the host/path split works.
    if (uri == null || uri.host.isEmpty) {
      uri = Uri.tryParse('http://$text');
    }
    if (uri == null) return null;

    if (!uri.host.toLowerCase().contains('hitstergame.com')) return null;

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length < 2) return null;

    final language = segments.first.toLowerCase();

    // The card number is always the last path segment.
    final cardNumber = int.tryParse(segments.last);
    if (cardNumber == null) return null;

    // A set/expansion prefix (if any) sits between language and card number.
    final prefix = segments.length >= 3
        ? segments[segments.length - 2].toLowerCase()
        : null;

    return HitsterCard(
      language: language,
      prefix: prefix,
      cardNumber: cardNumber,
    );
  }
}
