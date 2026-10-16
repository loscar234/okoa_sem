import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const RestrictionPOCApp());
}

class RestrictionPOCApp extends StatelessWidget {
  const RestrictionPOCApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF080809),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF1493),
          surface: Color(0xFF141416),
        ),
      ),
      home: const RestrictionTestBenchScreen(),
    );
  }
}

class RestrictionTestBenchScreen extends StatefulWidget {
  const RestrictionTestBenchScreen({super.key});

  @override
  State<RestrictionTestBenchScreen> createState() =>
      _RestrictionTestBenchScreenState();
}

class _RestrictionTestBenchScreenState extends State<RestrictionTestBenchScreen>
    with WidgetsBindingObserver {
  static const enforcementChannel = MethodChannel(
    'com.okoasem/enforcement_channel',
  );

  bool _isAccessibilityEnabled = false;
  bool _isEnforcementActive = false;
  final String _targetPackage = 'com.android.chrome';
  final List<String> _interceptionLogs = [];
  Timer? _statusPollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupMethodCallHandler();
    _checkStatus();
    _statusPollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkStatus(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _statusPollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkStatus();
    }
  }

  void _setupMethodCallHandler() {
    enforcementChannel.setMethodCallHandler((call) async {
      if (call.method == 'onAppBlocked') {
        final Map<dynamic, dynamic> data =
            call.arguments as Map<dynamic, dynamic>;
        final String pkg = data['package'].toString();
        final now = DateTime.now();
        final timeStr =
            '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
        setState(() {
          _interceptionLogs.insert(
            0,
            '[$timeStr] BLOCKED: $pkg -> Redirected to Home & OKOA SEM',
          );
        });
      }
    });
  }

  Future<void> _checkStatus() async {
    try {
      final Map<dynamic, dynamic>? status = await enforcementChannel
          .invokeMapMethod('getEnforcementStatus');
      if (status != null && mounted) {
        setState(() {
          _isAccessibilityEnabled = status['serviceRunning'] as bool? ?? false;
          _isEnforcementActive = status['enforcementActive'] as bool? ?? false;
        });
      }
    } on PlatformException catch (e) {
      debugPrint('Status check error: ${e.message}');
    }
  }

  Future<void> _toggleEnforcement(bool value) async {
    try {
      final bool active =
          await enforcementChannel.invokeMethod<bool>('setEnforcementActive', {
            'active': value,
          }) ??
          false;
      setState(() {
        _isEnforcementActive = active;
      });
    } on PlatformException catch (e) {
      debugPrint('Enforcement toggle error: ${e.message}');
    }
  }

  Future<void> _openAccessibilitySettings() async {
    try {
      await enforcementChannel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      debugPrint('Settings navigation error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('POC 2.3: App Restriction Gate'),
        backgroundColor: const Color(0xFF141416),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF141416),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isAccessibilityEnabled ? Colors.green : Colors.red,
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _isAccessibilityEnabled
                            ? 'ACCESSIBILITY SERVICE: ACTIVE'
                            : 'ACCESSIBILITY SERVICE: OFF',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _isAccessibilityEnabled
                              ? Colors.green
                              : Colors.red,
                        ),
                      ),
                      Icon(
                        _isAccessibilityEnabled
                            ? Icons.check_circle
                            : Icons.warning_amber_rounded,
                        color: _isAccessibilityEnabled
                            ? Colors.green
                            : Colors.red,
                      ),
                    ],
                  ),
                  if (!_isAccessibilityEnabled) ...[
                    const SizedBox(height: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF1493),
                      ),
                      onPressed: _openAccessibilitySettings,
                      child: const Text('Open Accessibility Settings'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF141416),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active Enforcement Session',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Target Locked App: $_targetPackage',
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enforcement Gate Active'),
                    subtitle: Text(
                      _isEnforcementActive
                          ? 'Interception engaged. Chrome is locked.'
                          : 'Idle. Target apps open freely.',
                      style: TextStyle(
                        color: _isEnforcementActive
                            ? const Color(0xFFFF1493)
                            : Colors.grey,
                      ),
                    ),
                    value: _isEnforcementActive,
                    activeThumbColor: const Color(0xFFFF1493),
                    onChanged: _isAccessibilityEnabled
                        ? _toggleEnforcement
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Real-Time Interception Log',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (_interceptionLogs.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _interceptionLogs.clear()),
                    child: const Text(
                      'Clear',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF141416),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _interceptionLogs.isEmpty
                    ? const Center(
                        child: Text(
                          'No interception events yet. Turn enforcement ON and attempt to open Chrome.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _interceptionLogs.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Text(
                              _interceptionLogs[index],
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFFFF1493),
                                fontFamily: 'monospace',
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
