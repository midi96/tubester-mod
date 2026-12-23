// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';

import '../models/hitster_card.dart';
import '../models/song.dart';
import '../services/app_settings.dart';
import '../services/card_repository.dart';
import '../services/youtube_service.dart';
import 'scanner_screen.dart';

/// Resolves a scanned [HitsterCard] to a song and hands playback off to an
/// external app (NewPipe / YouTube), automatically, on open.
///
/// In-app extraction playback proved unreliable, so the app relies on the
/// external player. The song's identity stays hidden behind a "Reveal" button —
/// and, since the external player shows the video title, a prominent hint tells
/// players to turn the phone over.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.card});

  final HitsterCard card;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final CardRepository _repo = CardRepository();
  final YoutubeService _yt = YoutubeService();

  Song? _song;
  String? _watchUrl;
  String? _error;
  bool _loading = true;
  bool _revealed = false;
  int? _countdown; // seconds left before auto-launch (null once launched)
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _yt.dispose();
    _repo.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
      _revealed = false;
      _countdown = null;
    });

    try {
      final song = await _repo.lookup(widget.card);
      if (song == null) {
        throw StateError(
          'Card ${widget.card.cardNumber} was not found in ${widget.card.csvFileName}. '
          'This set might not be covered by the mapping data yet.',
        );
      }

      final url = song.hasYoutubeUrl
          ? song.youtubeUrl
          : await _yt
              .searchWatchUrl(song.searchQuery)
              .timeout(const Duration(seconds: 20));

      if (!mounted) return;
      setState(() {
        _song = song;
        _watchUrl = url;
        _loading = false;
        _countdown = 3;
      });

      // Give players a few seconds to flip the phone before the external
      // player opens and shows the title, then hand off automatically.
      _startCountdown();
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _error =
            'Timed out searching YouTube. Check your connection and retry.';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final current = _countdown ?? 0;
      if (current <= 1) {
        _launchNow();
      } else {
        setState(() => _countdown = current - 1);
      }
    });
  }

  /// Cancels the countdown and hands off to the external player immediately.
  void _launchNow() {
    _timer?.cancel();
    setState(() => _countdown = null);
    _launch();
  }

  Future<void> _launch() async {
    final url = _watchUrl;
    if (url == null) return;

    // A non-empty preferred player package (e.g. NewPipe) pins the link to
    // that app; an empty value means "no preference" and uses the system
    // default (which may be the YouTube app, even if NewPipe is installed).
    final preferred = (await AppSettings.load()).preferredPlayerPackage;
    // The plugin pre-checks the intent with resolveActivity(MATCH_DEFAULT_ONLY),
    // which fails unless CATEGORY_DEFAULT is set explicitly so the plugin
    // silently drops the package and falls back to the system default.
    const category = 'android.intent.category.DEFAULT';
    if (preferred.isNotEmpty) {
      try {
        await AndroidIntent(
          action: 'action_view',
          category: category,
          data: url,
          package: preferred,
        ).launch();
        return;
      } catch (_) {
        // The preferred app is not installed (or could not handle the link) —
        // fall through to the system default below.
      }
    }

    try {
      await AndroidIntent(
        action: 'action_view',
        category: category,
        data: url,
      ).launch();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'No app found to open the link. Install NewPipe or YouTube.'),
          ),
        );
      }
    }
  }

  void _scanNext() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ScannerScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Card ${widget.card.label}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: _body()),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FlipHint(),
          SizedBox(height: 32),
          CircularProgressIndicator(),
          SizedBox(height: 24),
          Text('Opening the song…'),
        ],
      );
    }

    if (_error != null) {
      return _ErrorView(
          message: _error!, onRetry: _load, onScanAgain: _scanNext);
    }

    if (_countdown != null) {
      return _CountdownView(seconds: _countdown!, onPlayNow: _launchNow);
    }

    return _LaunchedView(
      song: _song!,
      revealed: _revealed,
      onReveal: () => setState(() => _revealed = true),
      onPlayAgain: _launch,
      onScanAgain: _scanNext,
    );
  }
}

/// Prominent reminder to flip the phone so the external player's title (artist +
/// song) can't be read and spoil the round.
class _FlipHint extends StatelessWidget {
  const _FlipHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.screen_rotation,
              color: theme.colorScheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Turn the phone upside down! YouTube / NewPipe shows the artist and '
              'song title — flip it so nobody sees the answer.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows the flip-phone hint with a countdown before the external player opens.
class _CountdownView extends StatelessWidget {
  const _CountdownView({required this.seconds, required this.onPlayNow});

  final int seconds;
  final VoidCallback onPlayNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FlipHint(),
        const SizedBox(height: 40),
        Container(
          width: 104,
          height: 104,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.colorScheme.primaryContainer,
          ),
          child: Text(
            '$seconds',
            style: theme.textTheme.displayMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('Opening in NewPipe / YouTube…', style: theme.textTheme.bodyLarge),
        const SizedBox(height: 24),
        TextButton.icon(
          onPressed: onPlayNow,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Play now'),
        ),
      ],
    );
  }
}

class _LaunchedView extends StatelessWidget {
  const _LaunchedView({
    required this.song,
    required this.revealed,
    required this.onReveal,
    required this.onPlayAgain,
    required this.onScanAgain,
  });

  final Song song;
  final bool revealed;
  final VoidCallback onReveal;
  final VoidCallback onPlayAgain;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FlipHint(),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: revealed ? _answer(theme) : _mystery(theme),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.headphones,
                  size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                'Playing in NewPipe / YouTube',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onPlayAgain,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play again'),
          ),
          const SizedBox(height: 8),
          if (!revealed) ...[
            FilledButton.tonalIcon(
              onPressed: onReveal,
              icon: const Icon(Icons.visibility),
              label: const Text('Reveal answer'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: onScanAgain,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan next card'),
          ),
        ],
      ),
    );
  }

  Widget _mystery(ThemeData theme) {
    return Column(
      children: [
        Icon(Icons.help_outline, size: 56, color: theme.colorScheme.primary),
        const SizedBox(height: 12),
        Text('Guess the year!', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Listen, then tap "Reveal answer".',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _answer(ThemeData theme) {
    return Column(
      children: [
        if (song.year != null) ...[
          Text(
            '${song.year}',
            style: theme.textTheme.displayMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          song.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(
          song.artist,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.onScanAgain,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          Text(
            'Could not open this card',
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onScanAgain,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan another card'),
          ),
        ],
      ),
    );
  }
}
