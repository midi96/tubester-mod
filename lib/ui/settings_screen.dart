// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';

import '../services/app_settings.dart';

/// User-configurable app settings, laid out as sections so further settings
/// can be added over time without restructuring the screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppSettings? _settings;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final settings = await AppSettings.load();
    if (!mounted) return;
    setState(() => _settings = settings);
  }

  Future<void> _setBaseUrls(List<String> baseUrls) async {
    final settings = _settings;
    if (settings == null) return;
    settings.baseUrls = baseUrls;
    await settings.save();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _setPreferredPlayerPackage(String package) async {
    final settings = _settings;
    if (settings == null) return;
    settings.preferredPlayerPackage = package;
    await settings.save();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _promptAddSource() async {
    final controller = TextEditingController();
    final input = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add mapping source'),
        content: TextField(
          controller: controller,
          autofocus: true,
          autocorrect: false,
          decoration: const InputDecoration(hintText: 'https://…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (input == null) return;

    final url = input.trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      _showSnack('"$url" is not a valid URL.');
      return;
    }
    final normalized = url.endsWith('/') ? url : '$url/';
    final urls = List.of(_settings!.baseUrls);
    if (urls.contains(normalized)) {
      _showSnack('This source is already in the list.');
      return;
    }
    // New sources go to the top so they take effect immediately; the user
    // can always lower their priority afterwards.
    urls.insert(0, normalized);
    await _setBaseUrls(urls);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _move(List<String> urls, int from, int to) {
    final updated = List.of(urls);
    final entry = updated.removeAt(from);
    updated.insert(to, entry);
    _setBaseUrls(updated);
  }

  void _removeAt(List<String> urls, int index) {
    final updated = List.of(urls)..removeAt(index);
    _setBaseUrls(updated);
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: settings == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                const _SectionHeader(
                  'Card mapping sources',
                  'The CSV files mapping card IDs to songs are downloaded from '
                      'these sources, tried from the top down until one returns the '
                      'file for the scanned card.',
                ),
                for (var i = 0; i < settings.baseUrls.length; i++)
                  _SourceTile(
                    url: settings.baseUrls[i],
                    isDefault:
                        settings.baseUrls[i] == AppSettings.defaultBaseUrl,
                    onMoveUp:
                        i > 0 ? () => _move(settings.baseUrls, i, i - 1) : null,
                    onMoveDown: i < settings.baseUrls.length - 1
                        ? () => _move(settings.baseUrls, i, i + 1)
                        : null,
                    onRemove: settings.baseUrls[i] == AppSettings.defaultBaseUrl
                        ? null
                        : () => _removeAt(settings.baseUrls, i),
                  ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: OutlinedButton.icon(
                    onPressed: _promptAddSource,
                    icon: const Icon(Icons.add),
                    label: const Text('Add source'),
                  ),
                ),
                const _SectionHeader(
                  'Playback',
                  'Choose the app that opens YouTube links.',
                ),
                SwitchListTile(
                  title: const Text('Prefer NewPipe'),
                  subtitle: const Text(
                    'Open YouTube links directly in NewPipe when it is '
                    'installed.',
                  ),
                  value: settings.preferredPlayerPackage.isNotEmpty,
                  onChanged: (on) => _setPreferredPlayerPackage(
                    on ? AppSettings.newPipePackage : '',
                  ),
                ),
              ],
            ),
    );
  }
}

/// One entry in the "Card mapping sources" list, with priority controls.
class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.url,
    required this.isDefault,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final String url;

  /// The built-in default source can't be removed (but can be moved down).
  final bool isDefault;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(url, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (isDefault)
                  Text(
                    'Default source (cannot be removed)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_upward),
            tooltip: 'Increase priority',
            onPressed: onMoveUp,
          ),
          IconButton(
            icon: const Icon(Icons.arrow_downward),
            tooltip: 'Decrease priority',
            onPressed: onMoveDown,
          ),
          if (!isDefault)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove',
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

/// A titled group of settings, followed by its content widgets.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
