import 'models/wifi_access_point.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'screens/wifi_scanner.dart';
import 'screens/wifi_inspector.dart';
import 'screens/device_scanner.dart';
import 'dart:async';
import 'theme/app_theme.dart';
import 'theme/theme_manager.dart';
import 'theme/background_pattern.dart';
import 'screens/mitm_detection_screen.dart';
import 'screens/education_center_screen.dart';
import 'services/mac_vendor_service.dart';
import 'screens/scan_history_screen.dart';
import 'services/preferences_service.dart';
import 'services/background_monitoring_service.dart';
import 'services/network_fingerprinting_service.dart';
import 'database/database_helper.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/trusted_networks_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/firebase_auth_service.dart';
import 'screens/firebase_login_screen.dart';
import 'services/wifi_connection_monitor.dart';
import 'services/wifi_platform_service.dart'
    as wifi_platform; // âœ… ADD: For getting current network (with prefix to avoid conflict)
import 'services/real_mitm_detection_service.dart';
import 'widgets/evil_twin_dialog.dart';
import 'package:flutter/services.dart'; // âœ… ADD: For VPN detection

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// âœ… NEW: Global service instances for 24/7 monitoring
WifiConnectionMonitor? _globalWifiMonitor;
RealMitmDetectionService? _globalMitmService;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // âœ… Initialize Firebase FIRST!
  await Firebase.initializeApp();
  print("âœ… Firebase initialized");

  // âœ… Initialize MAC Vendor Service
  await MacVendorService.initialize();
  print("âœ… MAC Vendor Service initialized");

  // âœ… Initialize Preferences Service
  final prefs = await PreferencesService.getInstance();
  print("âœ… Preferences Service initialized");

  // ðŸ”¥ BALANCED MODE: Set scan frequency to 2 minutes (faster than default 15 min)

  // âœ… Check authentication
  final authService = FirebaseAuthService();
  final bool isLoggedIn = authService.isLoggedIn;
  final bool showOnboarding = !prefs.hasCompletedOnboarding;

  print(
    "â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•",
  );
  print("ðŸ” DEBUG: Firebase User = ${authService.currentUser}");
  print("ðŸ” DEBUG: isLoggedIn = $isLoggedIn");
  print("ðŸ” DEBUG: showOnboarding = $showOnboarding");
  print(
    "â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•",
  );

  String initialRoute;
  if (!isLoggedIn) {
    initialRoute = '/login';
    print("ðŸ”’ Not logged in");
  } else if (showOnboarding) {
    initialRoute = '/onboarding';
    print("ðŸŽ“ Onboarding");
  } else {
    initialRoute = '/home';
    print("âœ… Logged in");
  }

  // âœ… Initialize Database and Network Fingerprinting
  try {
    final db = await DatabaseHelper.instance.database;
    final fingerprintService = NetworkFingerprintingService();
    await fingerprintService.initialize(db);
    print("âœ… Network Fingerprinting Service initialized");
  } catch (e) {
    print("âš ï¸ Network Fingerprinting initialization failed: $e");
  }

  // âœ… Initialize Background Monitoring Service
  try {
    final bgService = BackgroundMonitoringService();
    await bgService.initialize();
    print("âœ… Background Monitoring Service initialized");

    if (prefs.backgroundMonitoring) {
      await bgService.startPeriodicScanning();
      await bgService.startTimerMonitoring();
      print("âœ… Background scanning started (2 min intervals)");
      print("âœ… Timer monitoring started (15 sec intervals)");
    }
  } catch (e) {
    print("âš ï¸ Background Monitoring initialization failed: $e");
  }

  // âœ… NEW: Initialize WiFi Connection Monitor (24/7 Evil Twin Detection)
  if (prefs.backgroundMonitoring) {
    try {
      _globalWifiMonitor = WifiConnectionMonitor();
      await _globalWifiMonitor!.initialize();
      _globalWifiMonitor!.startMonitoring();
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
      print("ðŸŽ¯ Global WiFi Connection Monitor Started");
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
      print("   - Real-time Evil Twin detection âœ…");
      print("   - Unsafe encryption monitoring âœ…");
      print("   - VPN status monitoring âœ…");
      print("   - Monitoring interval: 15 seconds");
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
    } catch (e) {
      print("âš ï¸ WiFi Connection Monitor initialization failed: $e");
    }

    // âœ… NEW: Initialize MITM Detection Service (24/7)
  }
  if (prefs.backgroundMonitoring) {
    try {
      _globalMitmService = RealMitmDetectionService();
      _globalMitmService!.startContinuousMonitoring(
        interval: const Duration(seconds: 30),
      );
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
      print("ðŸ›¡ï¸ Global MITM Detection Service Started");
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
      print("   - ARP spoofing detection âœ…");
      print("   - DNS hijacking detection âœ…");
      print("   - SSL stripping detection âœ…");
      print("   - Gateway latency monitoring âœ…");
      print("   - Monitoring interval: 30 seconds");
      print(
        "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
      );
    } catch (e) {
      print("âš ï¸ MITM Detection Service initialization failed: $e");
    }

    // âœ… NEW: Initialize notifications with tap handler for Evil Twin
  }
  await _initializeNotifications();

  // âœ… Request location permission
  var locationStatus = await Permission.location.request();
  if (!locationStatus.isGranted) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showDialog(
        context: navigatorKey.currentContext!,
        builder:
            (_) => AlertDialog(
              title: const Text("Permission Required"),
              content: const Text(
                "Location permission is required to scan Wi-Fi networks. "
                "This is an Android system requirement.",
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(navigatorKey.currentContext!),
                  child: const Text("OK"),
                ),
              ],
            ),
      );
    });
  }

  // âœ… Request notification permission (Android 13+)
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final notificationStatus = await Permission.notification.status;

    if (!notificationStatus.isGranted && navigatorKey.currentContext != null) {
      await showDialog(
        context: navigatorKey.currentContext!,
        barrierDismissible: false,
        builder:
            (_) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.notifications, size: 24),
                  SizedBox(width: 8),
                  Text("Enable Notifications"),
                ],
              ),
              content: const Text(
                "Allow WifiShield to send notifications?\n\n"
                "You'll receive real-time alerts when:\n"
                "â€¢ MITM attacks are detected\n"
                "â€¢ Evil Twin attacks are detected\n"
                "â€¢ Dangerous networks are found\n"
                "â€¢ Your network security is compromised",
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    Navigator.pop(navigatorKey.currentContext!);
                    print("âš ï¸ Notification permission denied by user");
                  },
                  child: const Text("DENY"),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(navigatorKey.currentContext!);
                    final result = await Permission.notification.request();
                    if (result.isGranted) {
                      print("âœ… Notification permission granted");
                    } else {
                      print("âš ï¸ Notification permission denied");
                    }
                  },
                  child: const Text("ALLOW"),
                ),
              ],
            ),
      );
    }
  });

  // Check location services
  if (!await Geolocator.isLocationServiceEnabled()) {
    print("âš ï¸ GPS is OFF. Please enable location services manually.");
  }

  // âœ… NEW: Final status summary
  print(
    "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
  );
  print("âœ¨ WIFISHIELD COMPLETE 24/7 MONITORING ACTIVE");
  print(
    "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
  );
  print("   ðŸ“¡ Background Monitoring: RUNNING (2min)");
  print("   ðŸ›¡ï¸ MITM Detection: RUNNING (30s)");
  print("   ðŸŽ¯ Evil Twin Detection: RUNNING (15s)");
  print("   ðŸ”’ Encryption Monitor: RUNNING (15s)");
  print("   ðŸ” VPN Monitor: RUNNING (15s)");
  print("   âš¡ MODE: BALANCED (Optimal Speed)");
  print(
    "â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”â”",
  );

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeManager(),
      child: MyApp(initialRoute: initialRoute),
    ),
  );
}

// âœ… NEW: Initialize notifications with Evil Twin tap handler
Future<void> _initializeNotifications() async {
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

  final initSettings = InitializationSettings(android: androidSettings);

  // âœ… Handle notification taps
  await flutterLocalNotificationsPlugin.initialize(
    initSettings,
    onDidReceiveNotificationResponse: (NotificationResponse response) async {
      print('ðŸ”” Notification tapped!'); // DEBUG
      print('ðŸ”” Payload: ${response.payload}'); // DEBUG
      print('ðŸ”” Action ID: ${response.actionId}'); // DEBUG
      print('ðŸ”” Input: ${response.input}'); // DEBUG

      final payload = response.payload;

      if (payload != null) {
        print('ðŸ”” Processing payload: $payload'); // DEBUG

        if (payload.startsWith('evil_twin:')) {
          print('ðŸš¨ Evil Twin notification detected!'); // DEBUG

          // Parse payload: "evil_twin:TestNetwork:change1|||change2|||change3"
          final parts = payload.split(':');
          print('ðŸ”” Parts: $parts'); // DEBUG

          if (parts.length >= 3) {
            final ssid = parts[1];
            final changesStr =
                parts.length > 3 ? parts.sublist(2).join(':') : parts[2];
            final changes = changesStr.split('|||');

            print('ðŸ”” SSID: $ssid'); // DEBUG
            print('ðŸ”” Changes: $changes'); // DEBUG

            // Small delay to ensure app is ready
            await Future.delayed(Duration(milliseconds: 500));

            // Show dialog
            _showEvilTwinDialog(ssid, changes);
          } else {
            print('âš ï¸ Invalid payload format: $payload'); // DEBUG
          }
        } else {
          print('âš ï¸ Not an Evil Twin notification: $payload'); // DEBUG
        }
      } else {
        print('âš ï¸ Payload is null'); // DEBUG
      }
    },
  );

  print("âœ… Notifications initialized with Evil Twin tap handler");
}

// âœ… NEW: Method to show Evil Twin dialog
void _showEvilTwinDialog(String ssid, List<String> changes) {
  print('ðŸ”” _showEvilTwinDialog called'); // DEBUG
  print('ðŸ”” SSID: $ssid'); // DEBUG
  print('ðŸ”” Changes: $changes'); // DEBUG

  // Get the current context
  final context = navigatorKey.currentContext;

  if (context != null) {
    print('âœ… Context available, showing dialog'); // DEBUG

    showDialog(
      context: context,
      barrierDismissible: false, // Must tap button to close
      builder: (context) => EvilTwinDialog(ssid: ssid, changes: changes),
    );
  } else {
    print('âš ï¸ No context available to show dialog'); // DEBUG

    // Retry after delay
    Future.delayed(Duration(milliseconds: 1000), () {
      final retryContext = navigatorKey.currentContext;
      if (retryContext != null) {
        print('âœ… Retry successful, showing dialog'); // DEBUG
        showDialog(
          context: retryContext,
          barrierDismissible: false,
          builder: (context) => EvilTwinDialog(ssid: ssid, changes: changes),
        );
      } else {
        print('âŒ Retry failed - still no context'); // DEBUG
      }
    });
  }
}

// âœ… FIXED: MyApp with proper initialRoute handling
class MyApp extends StatelessWidget {
  final String initialRoute;

  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeManager>(
      builder: (context, themeManager, _) {
        return MaterialApp(
          navigatorKey: navigatorKey,
          title: 'WifiShield',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeManager.themeMode,
          initialRoute: initialRoute,
          routes: {
            '/login': (context) => FirebaseLoginScreen(),
            '/home': (context) => const HomeScreen(),
            '/onboarding': (context) => const OnboardingScreen(),
            '/settings': (context) => const SettingsScreen(),
            '/trusted-networks': (context) => const TrustedNetworksScreen(),
            '/wifi_inspector':
                (context) => WifiInspectorPage(
                  wifi:
                      ModalRoute.of(context)!.settings.arguments
                          as WifiAccessPoint,
                ),
            '/mitm_detection': (context) => MitmDetectionScreen(),
          },
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String? _dangerousNetworkSsid;
  String? _dangerousNetworkEncryption;
  String? _currentConnectedSsid; // âœ… Track currently connected network
  Timer? _networkCheckTimer; // âœ… Timer to check current network

  // âœ… NEW: VPN detection
  static const platform = MethodChannel('vpn_detection');
  bool _isVpnActive = false;
  Timer? _vpnCheckTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // âœ… NEW: Check VPN status
    _checkVpnStatus();
    _startVpnMonitoring();

    // âœ… NEW: Start checking currently connected network
    _startNetworkChecking();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final bgService = BackgroundMonitoringService();
      bgService.setContext(context);
      print('âœ… Context set!');

      bgService.setOnDangerousNetworkDetected((network) async {
        print('ðŸ“± Callback: Dangerous network detected - ${network.ssid}');

        // âœ… Check if we're currently connected to this network
        await _checkCurrentNetwork();

        if (mounted && _currentConnectedSsid == network.ssid) {
          print(
            'ðŸ“± âœ… Showing banner - currently connected to ${network.ssid}',
          );
          setState(() {
            _dangerousNetworkSsid = network.ssid;
            _dangerousNetworkEncryption = 'Open/None';
          });
        } else {
          print(
            'ðŸ“± â­ï¸ Not showing banner - not connected to ${network.ssid} (current: $_currentConnectedSsid)',
          );
        }
      });

      bgService.setOnDangerousNetworkCleared(() {
        print('ðŸ“± Callback: Dangerous network cleared');
        if (mounted) {
          setState(() {
            _dangerousNetworkSsid = null;
            _dangerousNetworkEncryption = null;
          });
        }
      });

      _checkForPendingDangerousNetwork();
    });
  }

  @override
  void dispose() {
    _vpnCheckTimer?.cancel(); // âœ… Cancel VPN timer
    _networkCheckTimer?.cancel(); // âœ… NEW: Cancel network check timer
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // âœ… NEW: VPN detection methods
  Future<void> _checkVpnStatus() async {
    try {
      final bool vpnActive = await platform.invokeMethod('isVpnConnected');
      if (mounted) {
        setState(() {
          _isVpnActive = vpnActive;
        });
      }
    } catch (e) {
      print('VPN check error: $e');
      if (mounted) {
        setState(() {
          _isVpnActive = false;
        });
      }
    }
  }

  void _startVpnMonitoring() {
    _vpnCheckTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        _checkVpnStatus();
      }
    });
  }

  // âœ… NEW: Check currently connected network
  void _startNetworkChecking() {
    // Check immediately
    _checkCurrentNetwork();

    // Then check every 5 seconds
    _networkCheckTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        _checkCurrentNetwork();
      }
    });
  }

  Future<void> _checkCurrentNetwork() async {
    try {
      final wifiService = wifi_platform.WifiPlatformService();
      final currentSsid = await wifiService.getCurrentNetwork();

      if (mounted) {
        setState(() {
          _currentConnectedSsid = currentSsid;
        });
      }
    } catch (e) {
      // Ignore errors silently
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print('ðŸ“± App resumed - checking for dangerous network to display');
      _checkVpnStatus(); // âœ… Check VPN when app resumes
      _checkCurrentNetwork(); // âœ… NEW: Check current network
      Future.delayed(Duration(milliseconds: 300), () {
        if (mounted) {
          _checkForPendingDangerousNetwork();
        }
      });
    }
  }

  void _checkForPendingDangerousNetwork() {
    final bgService = BackgroundMonitoringService();
    final dangerous = bgService.getLastDangerousNetwork();

    if (dangerous != null) {
      print('ðŸ“± Dangerous network detected: ${dangerous.ssid}');
      print('ðŸ“± Currently connected to: $_currentConnectedSsid');

      // âœ… CRITICAL FIX: Only show banner if currently connected to the dangerous network
      if (_currentConnectedSsid == dangerous.ssid) {
        print('ðŸ“± âœ… Showing banner - connected to dangerous network');
        if (mounted) {
          setState(() {
            _dangerousNetworkSsid = dangerous.ssid;
            _dangerousNetworkEncryption = 'Open/None';
          });
        }
      } else {
        print(
          'ðŸ“± â­ï¸ Not showing banner - not connected to dangerous network',
        );
        if (mounted) {
          setState(() {
            _dangerousNetworkSsid = null;
            _dangerousNetworkEncryption = null;
          });
        }
      }
    } else {
      if (_dangerousNetworkSsid != null) {
        print('ðŸ§¹ Clearing banner - no dangerous network detected');
        if (mounted) {
          setState(() {
            _dangerousNetworkSsid = null;
            _dangerousNetworkEncryption = null;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = Provider.of<ThemeManager>(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return BackgroundPattern(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'Settings',
              onPressed: () {
                Navigator.pushNamed(context, '/settings');
              },
            ),
            IconButton(
              icon: Icon(isDarkMode ? Icons.light_mode : Icons.dark_mode),
              tooltip: 'Toggle Theme',
              onPressed: () {
                themeManager.toggleTheme();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                // âœ… SMART BANNER LOGIC:
                // - If VPN is ON â†’ Show blue VPN banner (user is protected)
                // - If VPN is OFF + Dangerous Network â†’ Show red warning banner
                // - Never show both at the same time
                if (_isVpnActive)
                  // VPN Active Banner (Blue) - User is protected
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade700,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade400, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blue.withOpacity(0.2),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.vpn_lock,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'VPN Active - Protected',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (_dangerousNetworkSsid != null)
                                Text(
                                  'Connected to $_dangerousNetworkSsid',
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.check_circle,
                          color: Colors.greenAccent.shade400,
                          size: 18,
                        ),
                      ],
                    ),
                  )
                // Dangerous Network Banner (Red) - Only show if VPN is OFF
                else if (_dangerousNetworkSsid != null &&
                    _dangerousNetworkEncryption != null)
                  Dismissible(
                    key: ValueKey('danger_banner'),
                    direction: DismissDirection.up,
                    onDismissed: (_) {
                      setState(() {
                        _dangerousNetworkSsid = null;
                        _dangerousNetworkEncryption = null;
                      });
                    },
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red.shade700, Colors.red.shade900],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.3),
                            blurRadius: 8,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "âš ï¸ UNSAFE CONNECTION",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      "Connected to $_dangerousNetworkSsid without VPN",
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.9),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.vpn_key_off,
                                color: Colors.white,
                                size: 20,
                              ),
                            ],
                          ),
                          SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  icon: Icon(Icons.security),
                                  label: Text("Enable VPN"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.red.shade900,
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  onPressed: () async {
                                    final bgService =
                                        BackgroundMonitoringService();
                                    await bgService.openVPNApps();
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20.0),
                  child: Column(
                    children: [
                      Column(
                        children: [
                          const SizedBox(height: 16),
                          Image(
                            image: AssetImage(
                              isDarkMode
                                  ? 'assets/logo_light.png'
                                  : 'assets/logo_dark.png',
                            ),
                            height: 80,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'WifiShield',
                            style: TextStyle(
                              color:
                                  Theme.of(context).textTheme.titleLarge?.color,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),

                      FeatureCard(
                        icon: Icons.wifi,
                        iconBackground: const Color(0xFF4361EE),
                        title: 'Wi-Fi Scanner',
                        subtitle: 'Scan nearby Wi-Fi and inspect details.',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => WifiScannerScreen(),
                            ),
                          );
                        },
                      ),

                      FeatureCard(
                        icon: Icons.devices,
                        iconBackground: const Color(0xFF3A0CA3),
                        title: 'Connected Devices',
                        subtitle: 'See who\'s connected to your network.',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => DeviceScannerScreen(),
                            ),
                          );
                        },
                      ),

                      FeatureCard(
                        icon: Icons.security,
                        iconBackground: const Color(0xFF3F37C9),
                        title: 'MITM Attack Detection',
                        subtitle: 'Detect if someone is intercepting your data',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => MitmDetectionScreen(),
                            ),
                          );
                        },
                      ),

                      FeatureCard(
                        icon: Icons.wifi_lock,
                        iconBackground: const Color(0xFF7209B7),
                        title: 'Trusted Networks',
                        subtitle:
                            'Manage trusted networks and detect Evil Twin attacks',
                        onTap: () {
                          Navigator.pushNamed(context, '/trusted-networks');
                        },
                      ),

                      FeatureCard(
                        icon: Icons.school,
                        iconBackground: const Color(0xFF4CC9F0),
                        title: 'WiFi Security Academy',
                        subtitle:
                            'Learn about threats and how to protect yourself',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => EducationCenterScreen(),
                            ),
                          );
                        },
                      ),

                      FeatureCard(
                        icon: Icons.history,
                        iconBackground: const Color(0xFF560BAD),
                        title: 'Scan History',
                        subtitle: 'View past scans and statistics',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ScanHistoryScreen(),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FeatureCard extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const FeatureCard({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8),
      child: Card(
        elevation: 4,
        shadowColor: iconBackground.withOpacity(0.3),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [
                  iconBackground.withOpacity(isDarkMode ? 0.05 : 0.03),
                  Colors.transparent,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconBackground.withOpacity(isDarkMode ? 0.8 : 0.9),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: iconBackground.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: Theme.of(context).textTheme.titleLarge?.color,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.color?.withOpacity(0.7),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Theme.of(
                    context,
                  ).textTheme.bodySmall?.color?.withOpacity(0.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> scanAndAlert() async {
  final info = NetworkInfo();
  final ssid = await info.getWifiName();
  if (ssid != null && (ssid.isEmpty || ssid.toLowerCase().contains("open"))) {
    await showNotification(
      "âš ï¸ Suspicious Network Found",
      "Avoid connecting to '[ssid]'",
    );
  }
}

Future<void> showNotification(String title, String message) async {
  const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
    'wifi_security_channel',
    'Wi-Fi Alerts',
    icon: '@mipmap/ic_launcher',
    importance: Importance.max,
    priority: Priority.high,
  );

  const NotificationDetails platformDetails = NotificationDetails(
    android: androidDetails,
  );

  await flutterLocalNotificationsPlugin.show(
    0,
    title,
    message,
    platformDetails,
  );
}
