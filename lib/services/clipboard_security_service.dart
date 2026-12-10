import 'dart:async';
import 'package:flutter/services.dart';

class ClipboardSecurityService {
  Timer? _clearTimer;

  Future<void> copySensitiveText(
    String secret, {
    Duration clearAfter = const Duration(seconds: 30),
  }) async {
    _clearTimer?.cancel();
    await Clipboard.setData(ClipboardData(text: secret));

    _clearTimer = Timer(clearAfter, () async {
      final currentData = await Clipboard.getData(Clipboard.kTextPlain);
      if (currentData?.text == secret) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }

  void dispose() {
    _clearTimer?.cancel();
  }
}