// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/qr_parser.dart';
import 'player_screen.dart';

/// Full-screen camera view that scans for a Hitster QR code.
///
/// Uses [flutter_zxing] (a wrapper around the FOSS zxing-cpp library) so the
/// app carries no proprietary barcode backend — a requirement for the main
/// F-Droid repository.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

enum _CameraPermission { requesting, granted, denied }

class _ScannerScreenState extends State<ScannerScreen> {
  /// How long the cheap decode profile gets before we switch to the exhaustive
  /// one. Long enough that a well-framed card is read on the fast path, short
  /// enough that a struggling user doesn't notice the handover.
  static const _escalateAfter = Duration(milliseconds: 1500);

  _CameraPermission _permission = _CameraPermission.requesting;
  bool _handled = false;
  bool _thorough = false;
  String? _lastRejected;
  Timer? _escalateTimer;

  @override
  void initState() {
    super.initState();
    _requestCameraPermission();
  }

  @override
  void dispose() {
    _escalateTimer?.cancel();
    super.dispose();
  }

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() {
      _permission = status.isGranted
          ? _CameraPermission.granted
          : _CameraPermission.denied;
    });
    if (status.isGranted) {
      // ReaderWidget re-reads these flags per frame and has no didUpdateWidget,
      // so flipping them mid-stream re-tunes the decoder without tearing down
      // the camera. (Camera-init params like `resolution` can't be tiered.)
      _escalateTimer = Timer(_escalateAfter, () {
        if (mounted) setState(() => _thorough = true);
      });
    }
  }

  void _onScan(Code code) {
    if (_handled) return;

    final raw = code.text;
    if (raw == null || raw.isEmpty) return;

    final card = QrParser.parse(raw);
    if (card == null) {
      // A QR decoded fine, but it isn't a recognisable Hitster card URL.
      // Surface it once (not on every frame) so it's clear the camera works
      // and exactly what the code contains — useful if a card uses a URL shape
      // QrParser doesn't handle yet.
      if (raw != _lastRejected && mounted) {
        _lastRejected = raw;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Not a Hitster card QR: $raw')),
        );
      }
      return;
    }

    _handled = true;
    _escalateTimer?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => PlayerScreen(card: card)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan a Hitster card')),
      body: switch (_permission) {
        _CameraPermission.requesting =>
          const Center(child: CircularProgressIndicator()),
        _CameraPermission.denied => _PermissionDenied(
            onRetry: _requestCameraPermission,
          ),
        _CameraPermission.granted => Stack(
            alignment: Alignment.center,
            children: [
              ReaderWidget(
                onScan: _onScan,
                codeFormat: Format.qrCode,
                maxNumberOfSymbols: 1,
                // Two detection profiles. Everything below starts cheap so a
                // well-framed card is read within a frame or two, and widens
                // out once `_escalateAfter` elapses without a hit — the old
                // always-exhaustive settings, which scan small / tilted /
                // low-contrast codes reliably but cost far more per frame.
                tryHarder: _thorough,
                // Hitster codes are dark-on-light, so the inverted pass only
                // ever pays off for a code this app doesn't need to read.
                tryInverted: _thorough,
                // No-op for QR either way: zxing-cpp finds QR by its finder
                // patterns, so rotation is already free. It only buys anything
                // for the linear formats we don't scan.
                tryRotate: false,
                cropPercent: _thorough ? 0.8 : 0.6,
                // NOT a success debounce — ReaderWidget sleeps this long after
                // every frame, failures included, so anything above zero is a
                // direct cap on attempts per second. The camera frame rate and
                // the in-flight guard already throttle us.
                scanDelay: Duration.zero,
                scanDelaySuccess: const Duration(seconds: 1),
                showGallery: false,
              ),
              Positioned(
                bottom: 40,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Point the camera at the QR code on the card',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
      },
    );
  }
}

class _PermissionDenied extends StatelessWidget {
  const _PermissionDenied({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Camera permission is required to scan cards.\n'
              'Enable it for this app, then try again.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
                OutlinedButton.icon(
                  onPressed: openAppSettings,
                  icon: const Icon(Icons.settings),
                  label: const Text('Open settings'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
