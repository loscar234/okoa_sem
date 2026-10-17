import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const PermissionPOCApp());
}

class PermissionPOCApp extends StatelessWidget {
  const PermissionPOCApp({super.key});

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
      home: const PermissionMatrixScreen(),
    );
  }
}

class PermissionMatrixScreen extends StatefulWidget {
  const PermissionMatrixScreen({super.key});

  @override
  State<PermissionMatrixScreen> createState() => _PermissionMatrixScreenState();
}

class _PermissionMatrixScreenState extends State<PermissionMatrixScreen> with WidgetsBindingObserver {
  static const platform = MethodChannel('com.okoasem/permissions_channel');

  Map<dynamic, dynamic> _permissionStates = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pollPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Instantly check permissions when the user returns to the app
    if (state == AppLifecycleState.resumed) {
      _pollPermissions();
    }
  }

  Future<void> _pollPermissions() async {
    try {
      final states = await platform.invokeMapMethod('checkAllPermissions');
      setState(() {
        _permissionStates = states ?? {};
      });
    } on PlatformException catch (e) {
      debugPrint('Permission poll error: ${e.message}');
    }
  }

  Future<void> _requestRuntime() async {
    await platform.invokeMethod('requestRuntimePermissions');
    // Add a slight delay to allow the OS to process before polling again
    Future.delayed(const Duration(milliseconds: 500), _pollPermissions);
  }

  Future<void> _openSettings() async {
    await platform.invokeMethod('openSettings');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('POC 2.6: Permission Matrix'),
        backgroundColor: const Color(0xFF141416),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _pollPermissions,
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF1493)),
              onPressed: _requestRuntime,
              child: const Text('Request Standard Runtime Permissions'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _openSettings,
              child: const Text('Open App Info (Settings)', style: TextStyle(color: Colors.white)),
            ),
            const SizedBox(height: 16),
            const Text('Real-Time Permission States', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            const Text(
              'The app checks these states every time it resumes. Try revoking one in Settings and returning here.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                children: [
                  _buildPermRow('Usage Access', _permissionStates['usageAccess'], isSpecial: true),
                  _buildPermRow('Accessibility Service', _permissionStates['accessibility'], isSpecial: true),
                  _buildPermRow('Display Over Other Apps', _permissionStates['overlay'], isSpecial: true),
                  _buildPermRow('Physical Activity', _permissionStates['activityRecognition']),
                  _buildPermRow('Precise Location', _permissionStates['location']),
                  _buildPermRow('Notifications', _permissionStates['notifications']),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermRow(String name, bool? isGranted, {bool isSpecial = false}) {
    final granted = isGranted == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF141416),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: granted ? Colors.green.withOpacity(0.5) : Colors.red.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (isSpecial) const Text('Special Access', style: TextStyle(fontSize: 10, color: Colors.amber)),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: granted ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              granted ? 'GRANTED' : 'DENIED/REVOKED',
              style: TextStyle(
                color: granted ? Colors.green : Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
