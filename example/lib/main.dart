// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:aurum_video_player/aurum_video_player.dart';

void main() {
  runApp(const AurumPlayerExampleApp());
}

class AurumPlayerExampleApp extends StatelessWidget {
  const AurumPlayerExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aurum Video Player Example',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A),
          brightness: Brightness.dark,
          primary: const Color(0xFF3B82F6),
          secondary: const Color(0xFFFBBF24),
          surface: const Color(0xFF0F172A),
          surfaceContainer: const Color(0xFF1E293B),
        ),
        scaffoldBackgroundColor: const Color(0xFF0F172A),
      ),
      home: const ExampleHomeScreen(),
    );
  }
}

class ExampleHomeScreen extends StatefulWidget {
  const ExampleHomeScreen({super.key});

  @override
  State<ExampleHomeScreen> createState() => _ExampleHomeScreenState();
}

class _ExampleHomeScreenState extends State<ExampleHomeScreen> {
  AurumVideoPlayerController? _controller;
  final List<String> _eventLogs = [];
  final ScrollController _logScrollController = ScrollController();
  
  // Demo URLs
  final String _youtubeUrl = 'https://www.youtube.com/watch?v=dQw4w9WgXcQ'; // Rick Roll
  final String _networkUrl = 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4';

  bool _isYoutubeMode = true;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  void _initPlayer() {
    _controller?.dispose();
    _controller = AurumVideoPlayerController(
      url: _isYoutubeMode ? _youtubeUrl : _networkUrl,
      type: _isYoutubeMode ? AurumVideoType.youtube : AurumVideoType.network,
      videoTitle: _isYoutubeMode ? 'YouTube Demo Video' : 'Big Buck Bunny Direct MP4',
      keywords: ['education', 'demo', _isYoutubeMode ? 'youtube' : 'mp4'],
      onTrackEvent: (eventBody) {
        setState(() {
          final time = DateTime.now().toLocal().toString().split(' ').last.substring(0, 8);
          _eventLogs.insert(0, '[$time] ${eventBody["eventType"]} => ${eventBody["eventData"] ?? "No details"}');
        });
      },
    );
    _controller!.initialize();
  }

  void _switchMode(bool isYoutube) {
    if (_isYoutubeMode == isYoutube) return;
    setState(() {
      _isYoutubeMode = isYoutube;
      _initPlayer();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    _logScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.movie_creation_outlined, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: 12),
            const Text(
              'Aurum Video Player',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
            ),
          ],
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Segment Selector
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4.0),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchMode(true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: _isYoutubeMode ? theme.colorScheme.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              'YouTube Source',
                              style: TextStyle(
                                fontWeight: _isYoutubeMode ? FontWeight.bold : FontWeight.normal,
                                color: _isYoutubeMode ? Colors.white : Colors.white60,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchMode(false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: !_isYoutubeMode ? theme.colorScheme.primary : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              'Network MP4 Source',
                              style: TextStyle(
                                fontWeight: !_isYoutubeMode ? FontWeight.bold : FontWeight.normal,
                                color: !_isYoutubeMode ? Colors.white : Colors.white60,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Player View
              if (_controller != null)
                ListenableBuilder(
                  listenable: _controller!,
                  builder: (context, child) {
                    if (_controller!.isFullScreen) {
                      return const Center(child: Text('Playing in Fullscreen Mode'));
                    }
                    return AurumVideoPlayer(controller: _controller!);
                  },
                ),
              
              const SizedBox(height: 24),

              // Analytics Log Card Header
              Row(
                children: [
                  Icon(Icons.analytics_outlined, color: theme.colorScheme.secondary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Real-Time Analytics Tracker Log',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  if (_eventLogs.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _eventLogs.clear()),
                      child: const Text('Clear Log'),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Analytics console logs viewer
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                padding: const EdgeInsets.all(16.0),
                child: _eventLogs.isEmpty
                    ? Center(
                        child: Text(
                          'Play the video, pause, seek, or change speeds to see analytics payloads generate instantly.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white38),
                        ),
                      )
                    : ListView.builder(
                        controller: _logScrollController,
                        itemCount: _eventLogs.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Text(
                              _eventLogs[index],
                              style: const TextStyle(
                                fontFamily: 'Courier',
                                fontSize: 12,
                                color: Color(0xFF34D399), // Emerald Green terminal color
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
