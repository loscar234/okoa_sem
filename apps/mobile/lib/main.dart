import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const UsageMonitorPOCApp());
}

class UsageMonitorPOCApp extends StatelessWidget {
  const UsageMonitorPOCApp({super.key});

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
      home: const UsageMonitorScreen(),
    );
  }
}

class UsageMonitorScreen extends StatefulWidget {
  const UsageMonitorScreen({super.key});

  @override
  State<UsageMonitorScreen> createState() => _UsageMonitorScreenState();
}

class _UsageMonitorScreenState extends State<UsageMonitorScreen> with WidgetsBindingObserver {
  static const platform = MethodChannel('com.okoasem/usage_monitor');

  bool _hasPermission = false;
  String? _foregroundApp;
  List<Map<dynamic, dynamic>> _events = [];
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollingTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
      _fetchLatestUsage();
    }
  }

  Future<void> _checkPermission() async {
    try {
      final bool granted = await platform.invokeMethod('checkUsagePermission');
      setState(() {
        _hasPermission = granted;
      });
      if (granted) {
        _startPolling();
      }
    } on PlatformException catch (e) {
      debugPrint('Permission error: ${e.message}');
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _fetchLatestUsage();
    });
  }

  Future<void> _fetchLatestUsage() async {
    if (!_hasPermission) return;
    try {
      final String? current = await platform.invokeMethod('getForegroundApp');
      final List<dynamic> history = await platform.invokeMethod('getRecentEvents', {'seconds': 30});

      setState(() {
        _foregroundApp = current;
        _events = history.cast<Map<dynamic, dynamic>>();
      });
    } on PlatformException catch (e) {
      debugPrint('Usage query error: ${e.message}');
    }
  }

  Future<void> _openSettings() async {
    try {
      await platform.invokeMethod('openUsageSettings');
    } on PlatformException catch (e) {
      debugPrint('Open settings error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('POC 2.2: UsageStats Monitor'),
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
                  color: _hasPermission ? Colors.green : Colors.red,
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _hasPermission ? 'USAGE ACCESS: GRANTED' : 'USAGE ACCESS: REQUIRED',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _hasPermission ? Colors.green : Colors.red,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!_hasPermission)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF1493),
                      ),
                      onPressed: _openSettings,
                      child: const Text('Open Settings & Grant Access'),
                    ),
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
                  const Text('Foreground App Detected:', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 6),
                  Text(
                    _foregroundApp ?? 'None / Not determined',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFFF1493)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text('Recent Usage Events (Last 30s):', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Expanded(
              child: _events.isEmpty
                  ? const Center(child: Text('No recent foreground events recorded.'))
                  : ListView.separated(
                      itemCount: _events.length,
                      separatorBuilder: (_, __) => const Divider(color: Colors.white10),
                      itemBuilder: (context, index) {
                        final event = _events[index];
                        final time = DateTime.fromMillisecondsSinceEpoch(event['timestamp'] as int);
                        final timeStr = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}:${time.second.toString().padLeft(2, '0')}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          leading: Text(event['type'] == 'RESUMED' ? '▶' : '⏸',
                              style: TextStyle(color: event['type'] == 'RESUMED' ? Colors.green : Colors.amber)),
                          title: Text(event['packageName'].toString(), style: const TextStyle(fontSize: 14)),
                          subtitle: Text('$timeStr | ${event['className']}'),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
