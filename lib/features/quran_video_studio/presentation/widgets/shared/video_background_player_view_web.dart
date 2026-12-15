import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../../../../../core/theme/app_colors.dart';

/// High-performance Web video background player that renders a native HTML5 `<video>`
/// element within a Flutter Web platform view for seamless 60/120 FPS playback.
class VideoBackgroundPlayerViewWeb extends StatefulWidget {
  final String videoPath;
  final bool isPlaying;
  final double dimming;
  final int resetSignal;
  final Duration? currentPosition;
  final int seekSignal;
  final Duration? seekPosition;

  const VideoBackgroundPlayerViewWeb({
    super.key,
    required this.videoPath,
    required this.isPlaying,
    this.dimming = 0.35,
    this.resetSignal = 0,
    this.currentPosition,
    this.seekSignal = 0,
    this.seekPosition,
  });

  @override
  State<VideoBackgroundPlayerViewWeb> createState() =>
      _VideoBackgroundPlayerViewWebState();
}

class _VideoBackgroundPlayerViewWebState
    extends State<VideoBackgroundPlayerViewWeb> {
  web.HTMLVideoElement? _videoElement;
  bool _isVideoReady = false;
  bool _hasError = false;
  // Tracks whether the mount-time timeline position was applied. A freshly
  // mounted player must start AT the current position (e.g. fullscreen opened
  // mid-preview); seekSignal only fires on *changes* after mount.
  bool _initialSeekApplied = false;

  void _applyInitialSeekIfNeeded() {
    if (_initialSeekApplied) return;
    final target = widget.seekPosition ?? widget.currentPosition;
    if (target == null || target <= Duration.zero) return;
    final video = _videoElement;
    if (video == null) return;
    final videoDuration = video.duration;
    if (videoDuration.isNaN || videoDuration <= 0) return;
    _initialSeekApplied = true;
    try {
      video.currentTime = (target.inMilliseconds / 1000.0) % videoDuration;
    } catch (_) {}
  }

  static String _sanitizeUrl(String rawPath) {
    String cleanUrl = rawPath.trim();
    if (cleanUrl.contains(r'\')) {
      cleanUrl = cleanUrl.replaceAll(r'\', '/');
    }
    if (cleanUrl.startsWith('blob:https:/') &&
        !cleanUrl.startsWith('blob:https://')) {
      cleanUrl = cleanUrl.replaceFirst('blob:https:/', 'blob:https://');
    } else if (cleanUrl.startsWith('blob:http:/') &&
        !cleanUrl.startsWith('blob:http://')) {
      cleanUrl = cleanUrl.replaceFirst('blob:http:/', 'blob:http://');
    }
    return cleanUrl;
  }

  void _configureVideo(web.HTMLVideoElement video) {
    _videoElement = video;
    _initialSeekApplied = false;
    _hasError = false;
    final sanitizedSrc = _sanitizeUrl(widget.videoPath);
    video
      ..muted = true
      ..defaultMuted = true
      ..loop = true
      ..volume = 0
      ..controls = false
      ..preload = 'auto'
      ..setAttribute('playsinline', 'true')
      ..setAttribute('webkit-playsinline', 'true')
      ..setAttribute('muted', 'true')
      ..setAttribute('loop', 'true')
      ..src = sanitizedSrc
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.display = 'block'
      ..style.position = 'absolute'
      ..style.top = '0'
      ..style.left = '0'
      ..style.border = 'none'
      ..style.outline = 'none'
      ..style.backgroundColor = 'transparent'
      ..style.direction = 'ltr';

    // Prevent Flutter Web RTL platform-view positioning bug by ensuring LTR on parents and slots
    void alignSlots() {
      try {
        web.Element? curr = video.parentElement;
        while (curr != null) {
          if (curr.isA<web.HTMLElement>()) {
            (curr as web.HTMLElement).style.direction = 'ltr';
          }
          curr = curr.parentElement;
        }

        final glassPane = web.document.querySelector('flt-glass-pane');
        if (glassPane != null) {
          final shadow = glassPane.shadowRoot;
          if (shadow != null) {
            final slots = shadow.querySelectorAll('flt-platform-view-slot');
            for (var i = 0; i < slots.length; i++) {
              final slot = slots.item(i);
              if (slot != null && slot.isA<web.HTMLElement>()) {
                final htmlSlot = slot as web.HTMLElement;
                htmlSlot.style.left = '0px';
                htmlSlot.style.direction = 'ltr';
              }
            }
          }
        }
      } catch (_) {}
    }

    alignSlots();

    void syncPlayback() {
      alignSlots();
      if (widget.isPlaying) {
        try {
          video.play();
        } catch (_) {}
      } else {
        try {
          video.pause();
        } catch (_) {}
      }
    }

    video.onloadedmetadata = ((web.Event _) {
      try {
        if (video.currentTime == 0) {
          video.currentTime = 0.001;
        }
      } catch (_) {}
      if (mounted && !_isVideoReady) {
        setState(() => _isVideoReady = true);
      }
      _applyInitialSeekIfNeeded();
      syncPlayback();
    }).toJS;

    video.onloadeddata = ((web.Event _) {
      if (mounted && !_isVideoReady) {
        setState(() => _isVideoReady = true);
      }
      syncPlayback();
    }).toJS;

    video.oncanplay = ((web.Event _) {
      if (mounted && !_isVideoReady) {
        setState(() => _isVideoReady = true);
      }
      syncPlayback();
    }).toJS;

    video.onerror = ((web.Event _) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _isVideoReady = false;
        });
      }
    }).toJS;

    try {
      video.load();
      syncPlayback();
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant VideoBackgroundPlayerViewWeb oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_videoElement != null) {
      if (oldWidget.videoPath != widget.videoPath) {
        setState(() {
          _isVideoReady = false;
          _initialSeekApplied = false;
          _hasError = false;
        });
        final sanitizedSrc = _sanitizeUrl(widget.videoPath);
        _videoElement!.src = sanitizedSrc;
        _videoElement!.load();
        if (widget.isPlaying) {
          _videoElement!.play();
        } else {
          _videoElement!.currentTime = 0.001;
          _videoElement!.pause();
        }
      }

      if (oldWidget.isPlaying != widget.isPlaying) {
        if (widget.isPlaying) {
          try {
            _videoElement!.play();
          } catch (_) {}
        } else {
          try {
            _videoElement!.pause();
          } catch (_) {}
        }
      }

      if (oldWidget.resetSignal != widget.resetSignal) {
        _videoElement!.currentTime = 0.001;
        if (widget.isPlaying) {
          try {
            _videoElement!.play();
          } catch (_) {}
        } else {
          try {
            _videoElement!.pause();
          } catch (_) {}
        }
      } else if (oldWidget.seekSignal != widget.seekSignal &&
          widget.seekPosition != null) {
        final videoDuration = _videoElement!.duration;
        if (!videoDuration.isNaN && videoDuration > 0) {
          final targetSec =
              (widget.seekPosition!.inMilliseconds / 1000.0) % videoDuration;
          _videoElement!.currentTime = targetSec;
          if (widget.isPlaying) {
            try {
              _videoElement!.play();
            } catch (_) {}
          } else {
            try {
              _videoElement!.pause();
            } catch (_) {}
          }
        }
      } else if (!widget.isPlaying &&
          widget.currentPosition != null &&
          oldWidget.currentPosition != widget.currentPosition) {
        final videoDuration = _videoElement!.duration;
        if (!videoDuration.isNaN && videoDuration > 0) {
          final targetSec =
              (widget.currentPosition!.inMilliseconds / 1000.0) % videoDuration;
          final diffSec = (_videoElement!.currentTime - targetSec).abs();
          if (diffSec > 1.0) {
            _videoElement!.currentTime = targetSec;
          }
        }
      }
      // Late-arriving initial position (e.g. parent rebuilt after metadata):
      // cheap no-op once applied.
      _applyInitialSeekIfNeeded();
    }
  }

  @override
  void dispose() {
    try {
      _videoElement?.pause();
      _videoElement?.removeAttribute('src');
      _videoElement?.load();
    } catch (_) {}
    _videoElement = null;
    super.dispose();
  }

  String _localizedVideoError(BuildContext context) {
    final lang = Localizations.maybeLocaleOf(context)?.languageCode ?? 'ar';
    final isBlob = widget.videoPath.trim().startsWith('blob:');
    if (lang == 'id') {
      return isBlob
          ? 'Gagal memutar file video. Pastikan formatnya didukung (MP4 atau WebM).'
          : 'Gagal memutar video dari tautan ini. Pastikan tautan mengarah langsung ke file MP4.';
    }
    if (lang == 'en') {
      return isBlob
          ? 'Unable to play the video file. Please select a supported format (MP4 or WebM).'
          : 'Unable to play video from this URL. Please ensure it is a direct MP4 link.';
    }
    return isBlob
        ? 'تعذر تشغيل ملف الفيديو، يرجى التأكد من اختيار صيغة مدعومة (مثل MP4 أو WebM).'
        : 'تعذر تشغيل الفيديو من هذا الرابط، يرجى التأكد من أنه رابط مباشر (MP4).';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedOpacity(
            opacity: _isVideoReady ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            child: Stack(
              fit: StackFit.expand,
              children: [
                HtmlElementView.fromTagName(
                  tagName: 'video',
                  onElementCreated: (Object element) {
                    if (element.isA<web.HTMLVideoElement>()) {
                      _configureVideo(element as web.HTMLVideoElement);
                    }
                  },
                ),
                // Dimming overlay directly over the video stream
                if (widget.dimming > 0.0)
                  IgnorePointer(
                    child: Container(
                      color: Colors.black.withValues(
                        alpha: widget.dimming.clamp(0.0, 0.95),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!_isVideoReady && !_hasError)
            Center(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.35),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accentGold.withValues(alpha: 0.20),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.accentGold,
                  ),
                ),
              ),
            ),
          if (_hasError)
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      color: Colors.amber,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _localizedVideoError(context),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
