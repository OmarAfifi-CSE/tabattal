import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../error/failures.dart';

/// Canonical, language-independent error keys emitted by BLoCs and services so
/// the presentation layer can always resolve them through [AppLocalizations]
/// for Arabic (`ar`), English (`en`), and Indonesian (`id`).
abstract final class AppErrorKeys {
  // Audio errors
  static const String audioFileNotFound = 'audioErrorFileNotFound';
  static const String audioNoInternet = 'audioErrorNoInternet';
  static const String audioPlayback = 'audioErrorPlayback';
  static const String audioPlaylist = 'audioErrorPlaylist';

  // Reader / Tafsir / General data errors
  static const String networkConnection = 'errorNetworkConnection';
  static const String serverFetch = 'errorServerFetch';
  static const String localDataLoad = 'errorLocalDataLoad';
  static const String contentUnavailable = 'errorContentUnavailable';
  static const String unexpected = 'errorUnexpected';

  /// Maps a domain [Failure] to its canonical error key.
  static String fromFailure(Failure failure) {
    if (failure is NetworkFailure) return networkConnection;
    if (failure is ServerFailure) return serverFetch;
    if (failure is CacheFailure) return localDataLoad;
    return unexpected;
  }
}

/// Centralized presentation-layer helper that maps [AppErrorKeys] (and legacy
/// raw failure text) to properly localized user-facing messages across Arabic,
/// English, and Indonesian.
abstract final class AppErrorLocalizer {
  /// Resolves an error key or message into a localized string for [context].
  static String localize(BuildContext context, String messageOrKey) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return messageOrKey;

    switch (messageOrKey) {
      case AppErrorKeys.audioFileNotFound:
        return l10n.audioErrorFileNotFound;
      case AppErrorKeys.audioNoInternet:
        return l10n.audioErrorNoInternet;
      case AppErrorKeys.audioPlayback:
        return l10n.audioErrorPlayback;
      case AppErrorKeys.audioPlaylist:
        return l10n.audioErrorPlaylist;
      case AppErrorKeys.networkConnection:
        return l10n.errorNetworkConnection;
      case AppErrorKeys.serverFetch:
        return l10n.errorServerFetch;
      case AppErrorKeys.localDataLoad:
        return l10n.errorLocalDataLoad;
      case AppErrorKeys.contentUnavailable:
        return l10n.errorContentUnavailable;
      case AppErrorKeys.unexpected:
        return l10n.errorUnexpected;
    }

    final lower = messageOrKey.toLowerCase();
    if (lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('socket')) {
      return l10n.errorNetworkConnection;
    }
    if (lower.contains('temporarily unavailable')) {
      return l10n.errorContentUnavailable;
    }
    if (lower.contains('server')) {
      return l10n.errorServerFetch;
    }
    if (lower.contains('local data') || lower.contains('cache')) {
      return l10n.errorLocalDataLoad;
    }
    return messageOrKey;
  }

  /// Resolves a Tafsir download error key/message specifically to the Tafsir
  /// download internet or server localized message.
  static String localizeTafsirDownloadError(
    BuildContext context,
    String messageOrKey,
  ) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return messageOrKey;

    if (messageOrKey == AppErrorKeys.networkConnection) {
      return l10n.downloadFailedInternet;
    }
    final lower = messageOrKey.toLowerCase();
    if (lower.contains('network') || lower.contains('connection')) {
      return l10n.downloadFailedInternet;
    }
    return l10n.downloadFailedServer;
  }
}
