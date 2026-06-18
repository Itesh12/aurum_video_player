import 'package:flutter_test/flutter_test.dart';
import 'package:aurum_video_player/aurum_video_player.dart';

void main() {
  group('AurumVideoPlayerController Tests', () {
    test('Initial properties are correct', () {
      final controller = AurumVideoPlayerController(
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        type: AurumVideoType.youtube,
      );

      expect(controller.url, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ');
      expect(controller.type, AurumVideoType.youtube);
      expect(controller.isPlaying, isFalse);
      expect(controller.isLoading, isFalse);
      expect(controller.isMuted, isFalse);
      expect(controller.showControls, isTrue);
      expect(controller.isFullScreen, isFalse);
      expect(controller.position, Duration.zero);
      expect(controller.duration, Duration.zero);
      expect(controller.volume, 1.0);
      expect(controller.playbackSpeed, 1.0);
    });

    test('Youtube ID extraction parses correctly', () {
      expect(
        AurumVideoPlayerController.extractYoutubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        AurumVideoPlayerController.extractYoutubeId('https://youtu.be/dQw4w9WgXcQ?si=abcdef'),
        'dQw4w9WgXcQ',
      );
      expect(
        AurumVideoPlayerController.extractYoutubeId('https://www.youtube.com/live/dQw4w9WgXcQ'),
        'dQw4w9WgXcQ',
      );
      expect(
        AurumVideoPlayerController.extractYoutubeId('https://www.google.com'),
        isNull,
      );
    });

    test('Triggering controls visibility updates showControls', () {
      final controller = AurumVideoPlayerController(
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        type: AurumVideoType.youtube,
      );

      expect(controller.showControls, isTrue);
      controller.triggerControlsVisibility();
      expect(controller.showControls, isFalse);
    });

    test('Fullscreen status update works', () {
      final controller = AurumVideoPlayerController(
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        type: AurumVideoType.youtube,
      );

      expect(controller.isFullScreen, isFalse);
      controller.setFullScreenStatus(true);
      expect(controller.isFullScreen, isTrue);
    });
  });
}
