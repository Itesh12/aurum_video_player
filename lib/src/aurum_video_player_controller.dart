import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'aurum_video_type.dart';

class AurumVideoPlayerController extends ChangeNotifier {
  final String? url;
  final String? filePath;
  final AurumVideoType type;

  // Under the hood controllers
  VideoPlayerController? videoPlayerController;
  YoutubePlayerController? youtubePlayerController;

  // Stream Subscriptions & Timers
  StreamSubscription<YoutubePlayerValue>? _youtubeSubscription;
  StreamSubscription<YoutubeVideoState>? _youtubeVideoStateSubscription;
  Timer? _progressTimer;
  Timer? _controlsTimer;
  Timer? _liveCheckTimer;

  // UI States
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

    _progressTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (videoPlayerController == null) return;
      _setPosition(videoPlayerController!.value.position);
      _setDuration(videoPlayerController!.value.duration);
      _setPlaying(videoPlayerController!.value.isPlaying);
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

  void seekTo(double seconds) {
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
    seekTo(clamped.inSeconds.toDouble());
  }

  void seekBackward() {
    final target = _position - const Duration(seconds: 10);
    final clamped = target < Duration.zero ? Duration.zero : target;
    seekTo(clamped.inSeconds.toDouble());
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

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _liveCheckTimer?.cancel();
    _youtubeSubscription?.cancel();
    _youtubeVideoStateSubscription?.cancel();
    _progressTimer?.cancel();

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
