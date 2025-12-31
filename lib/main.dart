import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
// ✅ ADD THESE IMPORTS:
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'dart:async';

import 'providers/auth_provider.dart';
import 'providers/chat_settings_provider.dart';
import 'providers/reels_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/page_provider.dart';
import 'services/api_service.dart';
import 'services/audio_story_service.dart';
import 'services/feed_algorithm_service.dart';
import 'services/hashtag_mention_service.dart';
import 'services/interaction_service.dart';
import 'services/likes_service.dart';
import 'services/comments_service.dart';
import 'services/online_status_service.dart';
import 'services/reels_preloader_service.dart';
import 'services/reels_service.dart';
import 'services/search_service.dart';
import 'services/sports_service.dart';
import 'services/story_reactions_service.dart';
import 'services/story_service.dart';
import 'services/app_update_service.dart';
import 'services/password_reset_service.dart';
import 'services/notification_service.dart';
import 'services/verification_service.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/post_detail_screen.dart';
import 'services/firebase_service.dart';
import 'services/user_search_service.dart';
import 'services/video_processing_service.dart';
import 'services/voice_recording_service.dart';
import 'services/welcome_message_service.dart';
import 'package:app_links/app_links.dart';
import 'services/in_app_update_service.dart';

void main() async {
  // ✅ FIXED: Proper Crashlytics initialization
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase FIRST
  await Firebase.initializeApp();
  print('✅ Firebase initialized successfully');

  // ✅ Initialize FFmpeg Kit
  try {
    FFmpegKitConfig.enableLogCallback((log) {
      final message = log.getMessage();
      if (message.contains('error') || message.contains('Error')) {
        print('FFmpeg Error: $message');
      }
    });
    
    FFmpegKitConfig.enableStatisticsCallback(null); // Disable by default
    print('✅ FFmpeg Kit initialized successfully');
  } catch (e, stack) {
    print('⚠️ FFmpeg initialization failed: $e');
    FirebaseCrashlytics.instance.recordError(e, stack);
  }
  
  // ✅ CRITICAL: Setup Crashlytics BEFORE runZonedGuarded
  FlutterError.onError = (errorDetails) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
  };
  
  // Pass all uncaught asynchronous errors to Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };
  
  print('✅ Crashlytics initialized successfully');


  
  // Now wrap everything in error handler
  runZonedGuarded(() async {
    // Initialize Firebase Service (for messaging)
    try {
      await FirebaseService.initialize();
      print('✅ Firebase Service initialized successfully');
    } catch (e, stack) {
      print('⚠️ Firebase Service initialization failed: $e');
      FirebaseCrashlytics.instance.recordError(e, stack);
    }

    // Verify outro asset with error handling
    try {
      final hasOutro = await VideoProcessingService.verifyOutroAsset();
      if (!hasOutro) {
        print('⚠️ Outro asset not found. Video downloads may be limited.');
      }
    } catch (e, stack) {
      print('⚠️ Video processing check failed: $e');
      FirebaseCrashlytics.instance.recordError(e, stack);
    }

    runApp(const MyApp());
  }, (error, stack) {
    // ✅ Catch all errors and send to Crashlytics
    print('❌ FATAL ERROR: $error');
    print('Stack trace: $stack');
    
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    
    // Show basic error app
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 20),
                  const Text(
                    'App Failed to Start',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      // Restart app
                      runApp(const MyApp());
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
    
    // ✅ Set user identifier for Crashlytics (optional)
    _initializeCrashlyticsUser();
    _checkForInAppUpdates();
  }

  // ✅ ADD THIS METHOD:
  Future<void> _initializeCrashlyticsUser() async {
    try {
      // Wait for auth to initialize
      await Future.delayed(const Duration(seconds: 2));
      
      // You can set user ID once authenticated
      // This will be called in _initializeServicesWithToken
    } catch (e) {
      print('Error initializing Crashlytics user: $e');
    }
  }

  Future<void> _checkForInAppUpdates() async {
    // Wait for the app to fully initialize
    await Future.delayed(const Duration(seconds: 2));
    
    if (!mounted) return;
    
    try {
      await InAppUpdateService.checkForUpdateOnLaunch(context);
    } catch (e) {
      print('❌ In-app update check failed: $e');
      // Don't block app launch if update check fails
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        print('📱 Initial deep link: $initialUri');
        _handleDeepLink(initialUri);
      }
    } catch (e, stack) {
      print('❌ Error getting initial URI: $e');
      // ✅ Log to Crashlytics
      FirebaseCrashlytics.instance.recordError(e, stack);
    }

    _linkSubscription = _appLinks.uriLinkStream.listen((Uri uri) {
      print('📱 Deep link received: $uri');
      _handleDeepLink(uri);
    }, onError: (err, stack) {
      print('❌ Deep link error: $err');
      // ✅ Log to Crashlytics
      FirebaseCrashlytics.instance.recordError(err, stack);
    });
  }

  void _handleDeepLink(Uri uri) {
    print('🔗 Processing deep link: ${uri.toString()}');
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = navigatorKey.currentContext;
      if (context == null) {
        print('❌ Navigator context not available');
        return;
      }

      final segments = uri.pathSegments;
      
      if (segments.isNotEmpty) {
        final type = segments[0];
        
        switch (type) {
          case 'post':
            if (segments.length > 1) {
              final postId = segments[1];
              print('📱 Navigating to post: $postId');
              _navigateToPost(context, postId);
            }
            break;
          case 'share':
            if (segments.length > 2 && segments[1] == 'post') {
              final postId = segments[2];
              print('📱 Navigating to shared post: $postId');
              _navigateToPost(context, postId);
            }
            break;
          default:
            print('⚠️ Unknown deep link type: $type');
        }
      }
    });
  }

  void _navigateToPost(BuildContext context, String postId) {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      
      if (!auth.isAuthenticated) {
        print('⚠️ User not authenticated, showing login');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please login to view this post'),
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => PostDetailScreen(postId: postId),
        ),
      );
    } catch (e, stack) {
      print('❌ Error navigating to post: $e');
      // ✅ Log to Crashlytics
      FirebaseCrashlytics.instance.recordError(e, stack);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error opening post: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    FirebaseService.onNotificationTap = (data) {
      _handleNotificationNavigation(navigatorKey.currentContext!, data);
    };

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
        ChangeNotifierProvider<ApiService>(create: (_) => ApiService()),
        ChangeNotifierProvider<LikesService>(create: (_) => LikesService()),
        ChangeNotifierProvider<CommentsService>(create: (_) => CommentsService()),
        ChangeNotifierProvider<StoryService>(create: (_) => StoryService()),
        ChangeNotifierProvider<ChatProvider>(create: (_) => ChatProvider()),
        ChangeNotifierProvider<PageProvider>(create: (_) => PageProvider()),
        ChangeNotifierProvider(create: (_) => VoiceRecordingService()),
        ChangeNotifierProvider<ReelsProvider>(create: (_) => ReelsProvider()),
        ChangeNotifierProvider<SportsService>(create: (_) => SportsService()),
        ChangeNotifierProvider<UserSearchService>(create: (_) => UserSearchService()),
        ChangeNotifierProvider<PasswordResetService>(create: (_) => PasswordResetService()),
        ChangeNotifierProvider<ChatSettingsProvider>(create: (_) => ChatSettingsProvider()),
        ChangeNotifierProvider<NotificationService>(create: (_) => NotificationService()),
        ChangeNotifierProvider<StoryReactionsService>(create: (_) => StoryReactionsService()),
        ChangeNotifierProvider<OnlineStatusService>(create: (_) => OnlineStatusService()),
        ChangeNotifierProvider<VerificationService>(create: (_) => VerificationService()),
        ChangeNotifierProvider<ReelService>(create: (_) => ReelService()),
        Provider<InteractionService>(create: (_) => InteractionService()),
        
        ChangeNotifierProvider<HashtagMentionService>(
          create: (_) => HashtagMentionService(),
        ),

        ChangeNotifierProvider<WelcomeMessageService>(
          create: (_) => WelcomeMessageService(),
        ),

        Provider<FeedAlgorithmService>(
          create: (_) => FeedAlgorithmService(),
          dispose: (_, service) => service.dispose(),
        ),

        ChangeNotifierProvider<SearchService>(
          create: (_) => SearchService(),
        ),
      ],
      child: Consumer2<AuthProvider, ThemeProvider>(
        builder: (ctx, auth, themeProvider, _) {
          if (!themeProvider.isInitialized || (auth.isLoading && !auth.hasInitialized)) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: themeProvider.currentTheme,
              home: const Scaffold(
                body: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            );
          }

          if (auth.isAuthenticated) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _initializeServicesWithToken(ctx, auth);
            });
          }

          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Mash Chat',
            theme: themeProvider.currentTheme,
            navigatorKey: navigatorKey,
            home: auth.isAuthenticated
                ? const HomeScreen()
                : const LoginRegisterWrapper(),
          );
        },
      ),
    );
  }

  void _initializeServicesWithToken(BuildContext context, AuthProvider auth) {
    try {
      final token = auth.getToken();
      if (token != null && token.isNotEmpty) {
        // ✅ Set user ID for Crashlytics
        final userId = auth.user?['id']?.toString();
        if (userId != null) {
          FirebaseCrashlytics.instance.setUserIdentifier(userId);
          
          // ✅ Set custom keys for debugging
          FirebaseCrashlytics.instance.setCustomKey('user_email', 
            auth.user?['email']?.toString() ?? 'unknown');
          FirebaseCrashlytics.instance.setCustomKey('user_name', 
            auth.user?['name']?.toString() ?? 'unknown');
          
          print('✅ Crashlytics user set: $userId');
        }
        
        final apiService = Provider.of<ApiService>(context, listen: false);
        final likesService = Provider.of<LikesService>(context, listen: false);
        final commentsService = Provider.of<CommentsService>(context, listen: false);
        final storyService = Provider.of<StoryService>(context, listen: false);
        final sportsService = Provider.of<SportsService>(context, listen: false);
        final notificationService = Provider.of<NotificationService>(context, listen: false);
        final storyReactionsService = Provider.of<StoryReactionsService>(context, listen: false);
        final interactionService = Provider.of<InteractionService>(context, listen: false);
        final hashtagMentionService = Provider.of<HashtagMentionService>(context, listen: false);
        final userSearchService = Provider.of<UserSearchService>(context, listen: false);
        final welcomeMessageService = Provider.of<WelcomeMessageService>(context, listen: false);
        final onlineStatusService = Provider.of<OnlineStatusService>(context, listen: false);
        final verificationService = Provider.of<VerificationService>(context, listen: false);
        final reelService = Provider.of<ReelService>(context, listen: false);
        
        reelService.setToken(token);
        welcomeMessageService.setToken(token);
        apiService.setToken(token);
        likesService.setToken(token);
        commentsService.setToken(token);
        storyService.setToken(token);
        sportsService.setToken(token);
        notificationService.setToken(token);
        interactionService.setToken(token);
        hashtagMentionService.setToken(token);
        userSearchService.setToken(token);
        onlineStatusService.setToken(token);
        onlineStatusService.initialize();
        verificationService.setToken(token);
        
        print('✅ All services initialized with token');
      }
      
      if (context.mounted) {
        AppUpdateService.checkForUpdate(context);
      }
    } catch (e, stack) {
      print('❌ Error initializing services: $e');
      // ✅ Log to Crashlytics
      FirebaseCrashlytics.instance.recordError(e, stack);
    }
  }

  void _handleNotificationNavigation(BuildContext context, Map<String, dynamic> data) {
    final type = data['type'];
    
    switch (type) {
      case 'message':
        final conversationId = data['conversation_id'];
        break;
      case 'comment':
        final postId = data['post_id'];
        if (postId != null) {
          _navigateToPost(context, postId.toString());
        }
        break;
      case 'mention':
        final postId = data['post_id'];
        if (postId != null) {
          _navigateToPost(context, postId.toString());
        }
        break;
    }
  }
}

class LoginRegisterWrapper extends StatefulWidget {
  const LoginRegisterWrapper({super.key});

  @override
  State<LoginRegisterWrapper> createState() => _LoginRegisterWrapperState();
}

class _LoginRegisterWrapperState extends State<LoginRegisterWrapper> {
  bool showLogin = true;

  void toggleScreen() {
    setState(() {
      showLogin = !showLogin;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: showLogin
              ? LoginScreen(
                  key: const ValueKey(1),
                  onSwitchToRegister: toggleScreen,
                )
              : RegisterScreen(
                  key: const ValueKey(2),
                  onSwitchToLogin: toggleScreen,
                ),
        ),
      ),
    );
  }
}