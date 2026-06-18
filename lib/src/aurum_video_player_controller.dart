import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'aurum_video_type.dart';

class AurumVideoPlayerController extends ChangeNotifier {
  final String? url;
  final String? filePath;
  final AurumVideoType type;

  // Video Analytics Metadata and Callbacks
  final String? videoTitle;
  final List<String>? keywords;
  final void Function(Map<String, dynamic> eventBody)? onTrackEvent;

  // Under the hood controllers
  VideoPlayerController? videoPlayerController;
  YoutubePlayerController? youtubePlayerController;

  // Stream Subscriptions & Timers
  StreamSubscription<YoutubePlayerValue>? _youtubeSubscription;
  StreamSubscription<YoutubeVideoState>? _youtubeVideoStateSubscription;
  Timer? _progressTimer;
  Timer? _controlsTimer;
  Timer? _liveCheckTimer;

  // Watch session duration metrics
  final DateTime _playerInitTime = DateTime.now();
  DateTime? _playStartDateTime;
  double _accumulatedPlayTime = 0.0;

  // Common UI States
  bool _isLoading = false;
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _showControls = true;
  bool _isLiveStream = false;
  bool _isFullScreen = false;
  String? _errorMessage;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 1.0;
  double _playbackSpeed = 1.0;
  String? _currentVideoId;

  // Event State Cache
  bool? _lastTrackedPlaying;
  bool _hasTrackedComplete = false;

  // Getters
  bool get isLoading => _isLoading;
  bool get isPlaying => _isPlaying;
  bool get isMuted => _isMuted;
  bool get showControls => _showControls;
  bool get isLiveStream => _isLiveStream;
  bool get isFullScreen => _isFullScreen;
  String? get errorMessage => _errorMessage;
  Duration get position => _position;
  Duration get duration => _duration;
  double get volume => _volume;
  double get playbackSpeed => _playbackSpeed;
  String? get currentVideoId => _currentVideoId;

  AurumVideoPlayerController({
    this.url,
    this.filePath,
    required this.type,
    this.videoTitle,
    this.keywords,
    this.onTrackEvent,
  });

  void _setLoading(bool val) {
    if (_isLoading != val) {
      _isLoading = val;
      notifyListeners();
    }
  }

  void _setPlaying(bool val) {
    if (_isPlaying != val) {
      _isPlaying = val;
      notifyListeners();
    }
  }

  void _setMuted(bool val) {
    if (_isMuted != val) {
      _isMuted = val;
      notifyListeners();
    }
  }

  void _setShowControls(bool val) {
    if (_showControls != val) {
      _showControls = val;
      notifyListeners();
    }
  }

  void _setLiveStream(bool val) {
    if (_isLiveStream != val) {
      _isLiveStream = val;
      notifyListeners();
    }
  }

  void _setFullScreen(bool val) {
    if (_isFullScreen != val) {
      _isFullScreen = val;
      notifyListeners();
    }
  }

  void _setErrorMessage(String? val) {
    if (_errorMessage != val) {
      _errorMessage = val;
      notifyListeners();
    }
  }

  void _setPosition(Duration val) {
    if (_position != val) {
      _position = val;
      notifyListeners();
    }
  }

  void _setDuration(Duration val) {
    if (_duration != val) {
      _duration = val;
      notifyListeners();
    }
  }

  void _setVolume(double val) {
    if (_volume != val) {
      _volume = val;
      notifyListeners();
    }
  }

  void _setPlaybackSpeed(double val) {
    if (_playbackSpeed != val) {
      _playbackSpeed = val;
      notifyListeners();
    }
  }

  /// Extracts YouTube Video ID
  static String? extractYoutubeId(String url) {
    url = url.trim();
    if (url.isEmpty) return null;
    try {
      final uri = Uri.parse(url);
      if (uri.host.toLowerCase() == 'youtu.be' || uri.host.toLowerCase().endsWith('.youtu.be')) {
        if (uri.pathSegments.isNotEmpty) return uri.pathSegments.first;
      }
      if (uri.host.toLowerCase() == 'youtube.com' || 
          uri.host.toLowerCase() == 'www.youtube.com' ||
          uri.host.toLowerCase().endsWith('.youtube.com')) {
        if (uri.pathSegments.length >= 2 && uri.pathSegments[0].toLowerCase() == 'live') {
          return uri.pathSegments[1];
        }
        if (uri.queryParameters.containsKey('v')) {
          return uri.queryParameters['v'];
        }
        if (uri.pathSegments.length >= 2 && 
            (uri.pathSegments[0].toLowerCase() == 'v' || uri.pathSegments[0].toLowerCase() == 'embed')) {
          return uri.pathSegments[1];
        }
      }
    } catch (_) {}

    final regExps = [
      RegExp(r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})', caseSensitive: false),
      RegExp(r'youtube\.com\/live\/([^"&?\/\s]{11})', caseSensitive: false),
    ];
    for (var regExp in regExps) {
      final match = regExp.firstMatch(url);
      if (match != null && match.groupCount >= 1) return match.group(1);
    }
    return null;
  }

  Future<void> initialize() async {
    _setLoading(true);
    _setErrorMessage(null);
    _setPosition(Duration.zero);
    _setDuration(Duration.zero);
    _setPlaying(false);

    try {
      if (type == AurumVideoType.youtube) {
        await _initializeYoutube();
      } else {
        await _initializeVideoPlayer();
      }
    } catch (e) {
      _setErrorMessage(e.toString());
      _setLoading(false);
    }
  }

  Future<void> _initializeYoutube() async {
    final videoUrl = url;
    if (videoUrl == null || videoUrl.isEmpty) {
      throw 'Please enter a YouTube video or live stream URL.';
    }
    final videoId = extractYoutubeId(videoUrl);
    if (videoId == null) {
      throw 'Invalid YouTube URL. Please verify the URL format and try again.';
    }

    _currentVideoId = videoId;

    youtubePlayerController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: true,
        showVideoAnnotations: false,
        mute: false,
        playsInline: true,
        origin: 'https://www.youtube-nocookie.com',
        userAgent: 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
      ),
      onWebResourceError: (error) {
        debugPrint('YoutubePlayer WebView Resource Error: ${error.description}');
      },
    );

    _youtubeSubscription = youtubePlayerController!.listen((value) {
      final state = value.playerState;

      if (state == PlayerState.playing) {
        _setPlaying(true);
        _setLoading(false);
        _startControlsTimer();
        _startLiveChecking();
      } else if (state == PlayerState.paused) {
        _setPlaying(false);
        _setLoading(false);
      } else if (state == PlayerState.cued) {
        _setLoading(false);
      } else if (state == PlayerState.buffering) {
        _setLoading(true);
      }

      if (value.hasError) {
        _setErrorMessage('Playback error: ${value.error.name}');
        _setLoading(false);
      }

      _handlePlaybackStateAndCompletion(
        isPlayingValue: value.playerState == PlayerState.playing,
        isEndedValue: value.playerState == PlayerState.ended,
      );
    });

    _youtubeVideoStateSubscription = youtubePlayerController!.videoStateStream.listen((state) {
      _setPosition(state.position);
      if (youtubePlayerController != null) {
        _setDuration(youtubePlayerController!.metadata.duration);
      }
    });

    await youtubePlayerController!.loadVideoById(videoId: videoId);
    _setShowControls(true);
    _startControlsTimer();
  }

  Future<void> _initializeVideoPlayer() async {
    if (type == AurumVideoType.file) {
      final path = filePath;
      if (path == null || path.isEmpty) {
        throw 'Invalid file path.';
      }
      videoPlayerController = VideoPlayerController.networkUrl(Uri.file(path));
    } else {
      final networkUrl = url;
      if (networkUrl == null || networkUrl.trim().isEmpty) {
        throw 'Please enter a valid video URL.';
      }
      final String effectiveUrl = networkUrl.startsWith('http://')
          ? networkUrl.replaceFirst('http://', 'https://')
          : networkUrl;
      videoPlayerController = VideoPlayerController.networkUrl(
        Uri.parse(effectiveUrl),
        httpHeaders: const {
          'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)',
        },
      );
    }

    await videoPlayerController!.initialize();
    _setDuration(videoPlayerController!.value.duration);
    _setPlaying(videoPlayerController!.value.isPlaying);
    _setLoading(false);

    videoPlayerController!.addListener(_onVideoPlayerUpdate);

    _progressTimer = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (videoPlayerController == null) return;
      _setPosition(videoPlayerController!.value.position);
      _setDuration(videoPlayerController!.value.duration);
      _setPlaying(videoPlayerController!.value.isPlaying);

      final isEnded = videoPlayerController!.value.position >= videoPlayerController!.value.duration &&
          videoPlayerController!.value.duration > Duration.zero;

      _handlePlaybackStateAndCompletion(
        isPlayingValue: videoPlayerController!.value.isPlaying,
        isEndedValue: isEnded,
      );
    });

    await videoPlayerController!.play();
    _setShowControls(true);
    _startControlsTimer();
  }

  void _onVideoPlayerUpdate() {
    if (videoPlayerController == null) return;
    _setPlaying(videoPlayerController!.value.isPlaying);
    if (videoPlayerController!.value.hasError) {
      _setErrorMessage('Playback error: ${videoPlayerController!.value.errorDescription}');
    }
  }

  Future<void> _checkIfLive() async {
    if (youtubePlayerController == null) return;
    try {
      // ignore: invalid_use_of_internal_member
      await youtubePlayerController!.webViewController.runJavaScript(
        "if (document.body) { document.body.style.pointerEvents = 'none'; document.body.style.webkitUserSelect = 'none'; document.body.style.webkitTouchCallout = 'none'; } "
        "if (document.head && !document.getElementById('custom-clean-player-styles')) { "
        "  var style = document.createElement('style'); "
        "  style.id = 'custom-clean-player-styles'; "
        "  style.innerHTML = '.ytp-large-play-button, .ytp-chrome-top, .ytp-chrome-bottom, .ytp-watermark, .ytp-youtube-button, .ytp-gradient-top, .ytp-gradient-bottom, .ytp-pause-overlay, .ytp-bezel, .ytp-bezel-text, .ytp-play-button, .ytp-play-button-overlay { display: none !important; }'; "
        "  document.head.appendChild(style); "
        "}"
      );

      // ignore: invalid_use_of_internal_member
      final result = await youtubePlayerController!.webViewController.runJavaScriptReturningResult(
        "typeof player !== 'undefined' && typeof player.getVideoData === 'function' && player.getVideoData() && player.getVideoData().isLive ? true : false"
      );
      final isLive = result.toString().trim() == 'true' || result.toString().trim() == '1';
      _setLiveStream(isLive);
    } catch (e) {
      debugPrint('Error checking live status: $e');
    }
  }

  void _startLiveChecking() {
    _liveCheckTimer?.cancel();
    _checkIfLive();
    _liveCheckTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (youtubePlayerController == null || _isPlaying == false) {
        timer.cancel();
        return;
      }
      if (_isLiveStream) {
        timer.cancel();
        return;
      }
      _checkIfLive();
    });
  }

  void togglePlay() {
    if (type == AurumVideoType.youtube) {
      if (youtubePlayerController == null) return;
      if (_isPlaying) {
        youtubePlayerController!.pauseVideo();
      } else {
        youtubePlayerController!.playVideo();
      }
    } else {
      if (videoPlayerController == null) return;
      if (videoPlayerController!.value.isPlaying) {
        videoPlayerController!.pause();
        _setPlaying(false);
      } else {
        videoPlayerController!.play();
        _setPlaying(true);
      }
    }
    _setShowControls(true);
    resetControlsTimer();
  }

  void seekTo(double seconds, {bool isDoubleTap = false, String? doubleTapDirection}) {
    final double fromSec = _position.inSeconds.toDouble();
    final double toSec = seconds;
    final String direction = isDoubleTap
        ? (doubleTapDirection ?? (toSec >= fromSec ? "FORWARD" : "BACKWARD"))
        : (toSec >= fromSec ? "SLIDER_SCRUB_FORWARD" : "SLIDER_SCRUB_BACKWARD");

    _trackVideoEvent("SEEK", seekFrom: fromSec, seekTo: toSec, directionType: direction);

    if (type == AurumVideoType.youtube) {
      if (youtubePlayerController == null) return;
      youtubePlayerController!.seekTo(seconds: seconds, allowSeekAhead: true);
    } else {
      if (videoPlayerController == null) return;
      videoPlayerController!.seekTo(Duration(seconds: seconds.toInt()));
    }
    resetControlsTimer();
  }

  void seekForward() {
    final target = _position + const Duration(seconds: 10);
    final clamped = target > _duration ? _duration : target;
    seekTo(clamped.inSeconds.toDouble(), isDoubleTap: true, doubleTapDirection: "FORWARD");
  }

  void seekBackward() {
    final target = _position - const Duration(seconds: 10);
    final clamped = target < Duration.zero ? Duration.zero : target;
    seekTo(clamped.inSeconds.toDouble(), isDoubleTap: true, doubleTapDirection: "BACKWARD");
  }

  void setVolume(double v) {
    final clamped = v.clamp(0.0, 1.0);
    _setVolume(clamped);
    _setMuted(clamped == 0.0);
    if (type == AurumVideoType.youtube) {
      if (youtubePlayerController != null) {
        youtubePlayerController!.setVolume((clamped * 100).toInt());
      }
    } else {
      if (videoPlayerController != null) {
        videoPlayerController!.setVolume(clamped);
      }
    }
    resetControlsTimer();
  }

  void setPlaybackSpeed(double rate) {
    final double oldSpeed = _playbackSpeed;
    final double newSpeed = rate;

    _setPlaybackSpeed(rate);
    if (type == AurumVideoType.youtube) {
      if (youtubePlayerController != null) {
        youtubePlayerController!.setPlaybackRate(rate);
      }
    } else {
      if (videoPlayerController != null) {
        videoPlayerController!.setPlaybackSpeed(rate);
      }
    }
    resetControlsTimer();

    // Update accumulated watch time before recording speed change
    _updateAccumulatedPlayTime(stillPlaying: _isPlaying);
    _trackVideoEvent("SPEED_CHANGE", oldSpeed: oldSpeed, newSpeed: newSpeed);
  }

  void toggleMute() {
    if (_isMuted) {
      final restore = _volume > 0.0 ? _volume : 1.0;
      setVolume(restore);
    } else {
      setVolume(0.0);
    }
  }

  void triggerControlsVisibility() {
    _setShowControls(!_showControls);
    if (_showControls) {
      _startControlsTimer();
    } else {
      _controlsTimer?.cancel();
    }
  }

  void _startControlsTimer() {
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 5), () {
      _setShowControls(false);
    });
  }

  void resetControlsTimer() {
    if (_showControls) {
      _startControlsTimer();
    }
  }

  void setFullScreenStatus(bool val) {
    _setFullScreen(val);
  }

  // ─── Analytics Helpers ──────────────────────────────────────────────────────

  void _updateAccumulatedPlayTime({required bool stillPlaying}) {
    if (_playStartDateTime != null) {
      final now = DateTime.now();
      _accumulatedPlayTime += now.difference(_playStartDateTime!).inMilliseconds / 1000.0;
      _playStartDateTime = stillPlaying ? now : null;
    } else if (stillPlaying) {
      _playStartDateTime = DateTime.now();
    }
  }

  void _trackVideoEvent(
    String eventType, {
    double? seekFrom,
    double? seekTo,
    String? directionType,
    double? oldSpeed,
    double? newSpeed,
  }) {
    if (onTrackEvent == null) return;
    try {
      final double currentPos = _position.inSeconds.toDouble();

      final Map<String, dynamic> body = {
        "eventType": eventType,
        "date": DateTime.now().toUtc().toIso8601String(),
        "videoTitle": videoTitle ?? filePath?.split("/").last ?? "Video Playback",
        "keywords": keywords ?? const <String>[],
      };

      if (url != null && url!.trim().isNotEmpty) {
        body["videoLink"] = url!.trim();
      }

      if (eventType == "SEEK") {
        body["eventData"] = {
          "position": seekFrom ?? 0.0,
          "directionType": directionType ?? "FORWARD",
          "fromSecond": seekFrom ?? 0.0,
          "toSecond": seekTo ?? 0.0,
        };
      } else if (eventType == "SPEED_CHANGE") {
        final double viewDuration = DateTime.now().difference(_playerInitTime).inMilliseconds / 1000.0;
        double timeSpent = _accumulatedPlayTime;
        if (_playStartDateTime != null) {
          timeSpent += DateTime.now().difference(_playStartDateTime!).inMilliseconds / 1000.0;
        }

        body["eventData"] = {
          "oldSpeed": oldSpeed ?? 1.0,
          "newSpeed": newSpeed ?? 1.0,
          "contentTimeSpent": double.tryParse(timeSpent.toStringAsFixed(2)),
          "contentViewDuration": double.tryParse(viewDuration.toStringAsFixed(2)),
          "position": double.tryParse(currentPos.toStringAsFixed(2)),
        };
      }

      onTrackEvent!(body);
    } catch (e) {
      debugPrint("VideoAnalyst: error in _trackVideoEvent: $e");
    }
  }

  void _handlePlaybackStateAndCompletion({
    required bool isPlayingValue,
    required bool isEndedValue,
  }) {
    // 1. Play/Pause Tracking
    if (_lastTrackedPlaying == null) {
      _lastTrackedPlaying = isPlayingValue;
      if (isPlayingValue) {
        _playStartDateTime = DateTime.now();
        _trackVideoEvent("PLAY");
      }
    } else if (_lastTrackedPlaying != isPlayingValue) {
      _lastTrackedPlaying = isPlayingValue;
      if (isPlayingValue) {
        _playStartDateTime = DateTime.now();
        _trackVideoEvent("PLAY");
      } else {
        _updateAccumulatedPlayTime(stillPlaying: false);
        if (!isEndedValue) {
          _trackVideoEvent("PAUSE");
        }
      }
    }

    // 2. Completion Tracking
    if (isEndedValue) {
      if (!_hasTrackedComplete) {
        _hasTrackedComplete = true;
        _updateAccumulatedPlayTime(stillPlaying: false);
        _trackVideoEvent("ENDED");
      }
    } else {
      if (_position < _duration - const Duration(seconds: 1)) {
        _hasTrackedComplete = false;
      }
    }
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _liveCheckTimer?.cancel();
    _youtubeSubscription?.cancel();
    _youtubeVideoStateSubscription?.cancel();
    _progressTimer?.cancel();

    _updateAccumulatedPlayTime(stillPlaying: false);

    if (videoPlayerController != null) {
      videoPlayerController!.removeListener(_onVideoPlayerUpdate);
      videoPlayerController!.dispose();
      videoPlayerController = null;
    }
    if (youtubePlayerController != null) {
      youtubePlayerController!.close();
      youtubePlayerController = null;
    }
    super.dispose();
  }
}
