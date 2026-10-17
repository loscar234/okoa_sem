import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark().copyWith(
      scaffoldBackgroundColor: const Color(0xFF080809),
      colorScheme: const ColorScheme.dark(primary: Color(0xFFFF1493)),
    ),
    home: const BatteryTestScreen(),
  ),
);

class BatteryTestScreen extends StatefulWidget {
  const BatteryTestScreen({super.key});
  @override
  State<BatteryTestScreen> createState() => _BatteryTestScreenState();
}

class _BatteryTestScreenState extends State<BatteryTestScreen> {
  static const enforcementChannel = MethodChannel(
    'com.okoasem/enforcement_channel',
  );
  bool _isEnforcementActive = false;
  bool _isServiceAlive = false;

  @override
  void initState() {
    super.initState();
    _checkService();
  }

  Future<void> _checkService() async {
    try {
      final alive = await enforcementChannel.invokeMethod<bool>(
        'isAccessibilityServiceEnabled',
      );
      setState(() => _isServiceAlive = alive ?? false);
    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  Future<void> _toggleEnforcement(bool value) async {
    if (!_isServiceAlive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Accessibility Service is DEAD. Run ADB commands to re-enable!',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    try {
      final active = await enforcementChannel.invokeMethod<bool>(
        'setEnforcementActive',
        {'active': value},
      );
      setState(() => _isEnforcementActive = active ?? false);
    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('POC 2.7: Battery Test'),
        backgroundColor: const Color(0xFF141416),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ElevatedButton(
              onPressed: _checkService,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isServiceAlive ? Colors.green : Colors.red,
              ),
              child: Text(
                _isServiceAlive
                    ? 'SERVICE ALIVE (Tap to refresh)'
                    : 'SERVICE DEAD (Tap to refresh)',
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF141416),
                borderRadius: BorderRadius.circular(12),
              ),
              child: SwitchListTile(
                title: const Text(
                  'Enforcement Gate Active',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  _isEnforcementActive
                      ? 'ON: Chrome is locked.'
                      : 'OFF: Idle mode.',
                ),
                value: _isEnforcementActive,
                activeThumbColor: const Color(0xFFFF1493),
                onChanged: _toggleEnforcement,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
