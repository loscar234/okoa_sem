import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MovementPOCApp());
}

class MovementPOCApp extends StatelessWidget {
  const MovementPOCApp({super.key});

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
      home: const MovementTestScreen(),
    );
  }
}

class MovementTestScreen extends StatefulWidget {
  const MovementTestScreen({super.key});

  @override
  State<MovementTestScreen> createState() => _MovementTestScreenState();
}

class _MovementTestScreenState extends State<MovementTestScreen> {
  static const platform = MethodChannel('com.okoasem/movement_channel');
  static const stepStream = EventChannel('com.okoasem/step_stream');

  Map<dynamic, dynamic> _sensorStatus = {};
  double _steps = 0;
  double _initialSteps = -1;
  StreamSubscription? _stepSubscription;

  @override
  void initState() {
    super.initState();
    _checkSensors();
    _startListeningToSteps();
  }

  @override
  void dispose() {
    _stepSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkSensors() async {
    try {
      final status = await platform.invokeMapMethod('checkSensors');
      setState(() => _sensorStatus = status ?? {});
    } on PlatformException catch (e) {
      debugPrint('Sensor check error: ${e.message}');
    }
  }

  Future<void> _requestPermissions() async {
    await platform.invokeMethod('requestPermissions');
  }

  void _startListeningToSteps() {
    _stepSubscription = stepStream.receiveBroadcastStream().listen((event) {
      setState(() {
        if (_initialSteps == -1) _initialSteps = event as double;
        _steps = (event as double) - _initialSteps; // Calculate steps since app opened
      });
    }, onError: (error) {
      debugPrint('Step stream error: $error');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('POC 2.5: Movement & Sensors'),
        backgroundColor: const Color(0xFF141416),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF1493)),
              onPressed: _requestPermissions,
              child: const Text('Request Physical Activity & GPS Permissions'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF141416), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Hardware Availability', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  _buildStatusRow('Hardware Step Counter', _sensorStatus['hasStepCounter'] == true),
                  _buildStatusRow('Hardware Accelerometer', _sensorStatus['hasAccelerometer'] == true),
                  _buildStatusRow('GPS Provider Enabled', _sensorStatus['isGpsEnabled'] == true),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: const Color(0xFF141416), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Live Activity Feed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  const Text('Steps taken in current session:', style: TextStyle(color: Colors.grey)),
                  Text(
                    _steps.toInt().toString(),
                    style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Color(0xFFFF1493)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Expanded(
              child: SingleChildScrollView(
                child: Text(
                  'Test Instructions:\n\n'
                  '1. Request permissions above.\n'
                  '2. Leave phone on table (Steps should not change).\n'
                  '3. Shake the phone violently (Should NOT register as steps).\n'
                  '4. Walk around the room (Steps should increase).\n'
                  '5. Lock the screen, walk 20 steps, unlock. (Steps should update).',
                  style: TextStyle(color: Colors.grey, height: 1.5),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildStatusRow(String label, bool isAvailable) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Icon(isAvailable ? Icons.check_circle : Icons.cancel, color: isAvailable ? Colors.green : Colors.red),
        ],
      ),
    );
  }
}
