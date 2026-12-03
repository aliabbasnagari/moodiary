import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:share_plus/share_plus.dart';

/// The outcome of a share attempt, so callers can show the right feedback.
enum ShareOutcome { shared, copied, failed }

/// Opens the platform share sheet for [text].
///
/// If the user dismisses the sheet (or the platform can't identify the
/// result), the text is copied to the clipboard as a graceful fallback so
/// nothing is ever lost.
abstract final class ShareService {
  static Future<ShareOutcome> share(String text, {String? title}) async {
    if (text.trim().isEmpty) return ShareOutcome.failed;
    try {
      final result =
          await SharePlus.instance.share(ShareParams(text: text, title: title));
      if (result.status == ShareResultStatus.success) {
        return ShareOutcome.shared;
      }
      // Dismissed / unavailable — fall through to the clipboard fallback.
    } catch (_) {
      // Plugin unavailable on this platform — fall through to clipboard.
    }
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return ShareOutcome.copied;
    } catch (_) {
      return ShareOutcome.failed;
    }
  }
}
