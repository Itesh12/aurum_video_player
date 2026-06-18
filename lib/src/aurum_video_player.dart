// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import 'aurum_video_player_controller.dart';
import 'aurum_video_type.dart';

class AurumVideoPlayer extends StatefulWidget {
  final AurumVideoPlayerController controller;
  final bool isFullScreenOverride;

  const AurumVideoPlayer({
    super.key,
    required this.controller,
    this.isFullScreenOverride = false,
  });

  @override
  State<AurumVideoPlayer> createState() => _AurumVideoPlayerState();
}

class _AurumVideoPlayerState extends State<AurumVideoPlayer>
    with SingleTickerProviderStateMixin {
  bool _showLeftSeekOverlay = false;
  bool _showRightSeekOverlay = false;
  Timer? _overlayTimer;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _overlayTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerDoubleTapSeek(bool isRightSide) {
    if (widget.controller.isLoading) return;
    if (widget.controller.type == AurumVideoType.youtube && widget.controller.isLiveStream) {
      return; // Cannot seek on YouTube live
    }

    setState(() {
      if (isRightSide) {
        _showRightSeekOverlay = true;
        _showLeftSeekOverlay = false;
        widget.controller.seekForward();
      } else {
        _showLeftSeekOverlay = true;
        _showRightSeekOverlay = false;
        widget.controller.seekBackward();
      }
    });

    _overlayTimer?.cancel();
    _overlayTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _showLeftSeekOverlay = false;
          _showRightSeekOverlay = false;
        });
      }
    });
  }

  String _formatDuration(Duration d) {
    if (d == Duration.zero) return '00:00';
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours.toString().padLeft(2, '0')}:$m:$s';
    }
    return '$m:$s';
  }

  PopupMenuItem<double> _buildSpeedItem(
    BuildContext context,
    double speed,
    double currentSpeed, {
    bool isNormal = false,
  }) {
    final isSelected = speed == currentSpeed;
    final theme = Theme.of(context);
    return PopupMenuItem<double>(
      value: speed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_rounded,
            color: isSelected ? theme.colorScheme.secondary : Colors.transparent,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            isNormal ? 'Normal' : '${speed}x',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: isSelected ? theme.colorScheme.secondary : Colors.white.withOpacity(0.9),
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  void _toggleFullScreen(BuildContext context) {
    final wasPlaying = widget.controller.isPlaying;

    if (!widget.controller.isFullScreen) {
      widget.controller.setFullScreenStatus(true);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      Navigator.of(context).push(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              _FullscreenPlayerPage(controller: widget.controller),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 300),
        ),
      ).then((_) {
        widget.controller.setFullScreenStatus(false);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        if (wasPlaying) {
          if (widget.controller.type == AurumVideoType.youtube) {
            widget.controller.youtubePlayerController?.playVideo();
          } else {
            widget.controller.videoPlayerController?.play();
          }
        }
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFS = widget.controller.isFullScreen || widget.isFullScreenOverride;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, child) {
        if (isFS) {
          return Container(
            color: Colors.black,
            width: double.infinity,
            height: double.infinity,
            child: _buildPlayerStack(context, theme, true),
          );
        } else {
          return ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.1),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildPlayerStack(context, theme, false),
              ),
            ),
          );
        }
      },
    );
  }

  Widget _buildPlayerStack(BuildContext context, ThemeData theme, bool isFullScreen) {
    final isYoutube = widget.controller.type == AurumVideoType.youtube;
    
    Widget basePlayerWidget;
    if (isYoutube && widget.controller.youtubePlayerController != null) {
      basePlayerWidget = IgnorePointer(
        ignoring: true,
        child: YoutubePlayerControllerProvider(
          controller: widget.controller.youtubePlayerController!,
          child: YoutubePlayer(
            key: GlobalObjectKey(widget.controller.youtubePlayerController!),
            controller: widget.controller.youtubePlayerController!,
            aspectRatio: 16 / 9,
          ),
        ),
      );
      if (isFullScreen) {
        basePlayerWidget = Center(
          child: AspectRatio(aspectRatio: 16 / 9, child: basePlayerWidget),
        );
      }
    } else if (!isYoutube && widget.controller.videoPlayerController != null) {
      basePlayerWidget = Positioned.fill(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: widget.controller.videoPlayerController!.value.size.width,
            height: widget.controller.videoPlayerController!.value.size.height,
            child: VideoPlayer(widget.controller.videoPlayerController!),
          ),
        ),
      );
    } else {
      basePlayerWidget = Positioned.fill(
        child: _buildPlaceholder(theme, isFullScreen),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        // Layer 1 - Media Player / Placeholder
        basePlayerWidget,

        // Layer 2 - Gradient Dark Mask
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: widget.controller.showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.65),
                    Colors.transparent,
                    Colors.black.withOpacity(0.65),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),

        // Layer 3 - Seek Overlays
        if (_showLeftSeekOverlay)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: isFullScreen ? 180 : 120,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.black.withOpacity(0.45), Colors.transparent],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fast_rewind_rounded, color: Colors.white, size: 36),
                    const SizedBox(height: 8),
                    Text(
                      '-10s',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        if (_showRightSeekOverlay)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: isFullScreen ? 180 : 120,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.black.withOpacity(0.45)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.fast_forward_rounded, color: Colors.white, size: 36),
                    const SizedBox(height: 8),
                    Text(
                      '+10s',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Layer 4 - Gestures
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.controller.triggerControlsVisibility,
              onDoubleTap: () {},
              onDoubleTapDown: (details) {
                _triggerDoubleTapSeek(details.localPosition.dx > constraints.maxWidth / 2);
              },
            ),
          ),
        ),

        // Layer 5 - Play/Pause Center Overlay
        if (!widget.controller.isLoading &&
            ((isYoutube && widget.controller.youtubePlayerController != null) ||
                (!isYoutube && widget.controller.videoPlayerController != null)))
          Visibility(
            visible: widget.controller.showControls,
            child: GestureDetector(
              onTap: widget.controller.togglePlay,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: isFullScreen ? 76 : 60,
                height: isFullScreen ? 76 : 60,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withOpacity(0.75),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(0.25), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.4),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  widget.controller.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: isFullScreen ? 36 : 28,
                ),
              ),
            ),
          ),

        // Layer 6 - Bottom Glassmorphic Control Bar
        if ((isYoutube && widget.controller.youtubePlayerController != null) ||
            (!isYoutube && widget.controller.videoPlayerController != null))
          Positioned(
            left: isFullScreen ? 24 : 10,
            right: isFullScreen ? 24 : 10,
            bottom: isFullScreen ? 24 : 10,
            child: _buildControlBar(context, theme, isFullScreen),
          ),

        // Layer 7 - Loading Overlay
        if (widget.controller.isLoading)
          Positioned.fill(
            child: Container(
              color: Colors.black.withOpacity(0.7),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: theme.colorScheme.primary, strokeWidth: 3.5),
                    const SizedBox(height: 16),
                    Text(
                      isYoutube ? 'Loading Stream...' : 'Loading Video...',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildControlBar(BuildContext context, ThemeData theme, bool isFullScreen) {
    final isLive = widget.controller.type == AurumVideoType.youtube && widget.controller.isLiveStream;
    final currentSec = widget.controller.position.inSeconds.toDouble();
    final totalSec = widget.controller.duration.inSeconds.toDouble();
    final sliderMax = totalSec > 0 ? totalSec : 1.0;
    final sliderVal = currentSec.clamp(0.0, sliderMax);

    Widget controlCard = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isFullScreen ? 18 : 12,
            vertical: isFullScreen ? 10 : 6,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.45),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.12), width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Live BroadCast or Seek Bar
              if (isLive)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 4.0),
                  child: Row(
                    children: [
                      FadeTransition(
                        opacity: _pulseController,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.red, blurRadius: 8, spreadRadius: 2),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'LIVE BROADCAST',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.redAccent,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 24,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: theme.colorScheme.secondary,
                      inactiveTrackColor: Colors.white.withOpacity(0.24),
                      trackShape: const RoundedRectSliderTrackShape(),
                      trackHeight: 3.5,
                      thumbColor: theme.colorScheme.secondary,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                      overlayColor: theme.colorScheme.secondary.withOpacity(0.2),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12.0),
                    ),
                    child: Slider(
                      value: sliderVal,
                      max: sliderMax,
                      onChanged: widget.controller.seekTo,
                    ),
                  ),
                ),

              // Control Actions Row
              Row(
                children: [
                  if (!isLive) ...[
                    GestureDetector(
                      onTap: widget.controller.seekBackward,
                      child: Icon(Icons.replay_10_rounded, color: Colors.white, size: isFullScreen ? 24 : 20),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${_formatDuration(widget.controller.position)} / ${_formatDuration(widget.controller.duration)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.bold,
                        fontSize: isFullScreen ? 12 : 10,
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: widget.controller.seekForward,
                      child: Icon(Icons.forward_10_rounded, color: Colors.white, size: isFullScreen ? 24 : 20),
                    ),
                  ] else ...[
                    Text(
                      'Live Stream',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.bold,
                        fontSize: isFullScreen ? 12 : 10,
                      ),
                    ),
                  ],

                  const Spacer(),

                  // Volume Controls (Only in Fullscreen & Network/File modes)
                  if (isFullScreen && widget.controller.type != AurumVideoType.youtube) ...[
                    Icon(
                      widget.controller.volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                      color: Colors.white.withOpacity(0.8),
                      size: 18,
                    ),
                    SizedBox(
                      width: 80,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white.withOpacity(0.3),
                          trackHeight: 2.5,
                          thumbColor: Colors.white,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                        ),
                        child: Slider(
                          value: widget.controller.volume,
                          min: 0.0,
                          max: 1.0,
                          onChanged: widget.controller.setVolume,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],

                  // Playback Speed Button (Not available in live broadcasts)
                  if (!isLive) ...[
                    PopupMenuButton<double>(
                      initialValue: widget.controller.playbackSpeed,
                      onSelected: widget.controller.setPlaybackSpeed,
                      offset: const Offset(0, -260),
                      color: Colors.grey[900]?.withOpacity(0.95),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.white.withOpacity(0.15), width: 1),
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: isFullScreen ? 8 : 6,
                          vertical: isFullScreen ? 5 : 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white.withOpacity(0.15), width: 1),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.speed_rounded, color: Colors.white, size: isFullScreen ? 16 : 13),
                            const SizedBox(width: 4),
                            Text(
                              '${widget.controller.playbackSpeed == 1.0 ? "1.0" : widget.controller.playbackSpeed}x',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: isFullScreen ? 11 : 9.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      itemBuilder: (context) => [
                        _buildSpeedItem(context, 0.5, widget.controller.playbackSpeed),
                        _buildSpeedItem(context, 0.75, widget.controller.playbackSpeed),
                        _buildSpeedItem(context, 1.0, widget.controller.playbackSpeed, isNormal: true),
                        _buildSpeedItem(context, 1.25, widget.controller.playbackSpeed),
                        _buildSpeedItem(context, 1.5, widget.controller.playbackSpeed),
                        _buildSpeedItem(context, 1.75, widget.controller.playbackSpeed),
                        _buildSpeedItem(context, 2.0, widget.controller.playbackSpeed),
                      ],
                    ),
                    const SizedBox(width: 12),
                  ],

                  // Mute toggle
                  GestureDetector(
                    onTap: widget.controller.toggleMute,
                    child: Icon(
                      widget.controller.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                      color: Colors.white,
                      size: isFullScreen ? 24 : 20,
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Fullscreen toggle
                  GestureDetector(
                    onTap: () => _toggleFullScreen(context),
                    child: Icon(
                      isFullScreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                      color: Colors.white,
                      size: isFullScreen ? 26 : 22,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (isFullScreen) {
      controlCard = SafeArea(bottom: true, child: controlCard);
    }

    return IgnorePointer(
      ignoring: !widget.controller.showControls,
      child: AnimatedSlide(
        offset: widget.controller.showControls ? Offset.zero : const Offset(0, 0.2),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: widget.controller.showControls ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 300),
          child: controlCard,
        ),
      ),
    );
  }

  Widget _buildPlaceholder(ThemeData theme, bool isFullScreen) {
    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.video_library_outlined,
              color: Colors.white.withOpacity(0.3),
              size: isFullScreen ? 64 : 48,
            ),
            const SizedBox(height: 12),
            Text(
              'No video selected',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white.withOpacity(0.4),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenPlayerPage extends StatelessWidget {
  final AurumVideoPlayerController controller;

  const _FullscreenPlayerPage({required this.controller});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) return;
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        controller.setFullScreenStatus(false);
        if (controller.isPlaying) {
          if (controller.type == AurumVideoType.youtube) {
            controller.youtubePlayerController?.playVideo();
          } else {
            controller.videoPlayerController?.play();
          }
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AurumVideoPlayer(
          controller: controller,
          isFullScreenOverride: true,
        ),
      ),
    );
  }
}
