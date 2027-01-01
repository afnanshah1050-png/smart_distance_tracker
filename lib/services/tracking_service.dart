import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pedometer/pedometer.dart';

import 'journey_draft.dart';

class TrackingService {
  static final ValueNotifier<Map<String, dynamic>> trackingData =
      ValueNotifier({
        'distance': 0.0,
        'steps': 0,
        'duration': 0,
        'speed': 0.0,
        'maxSpeed': 0.0,
        'isRunning': false,
        'isActive': false,
        'mode': 'Walking',
        'vehicle': null,
        'startTime': null,
      });

  static bool _initialized = false;

  static void initialize() {
    if (_initialized) return;

    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'distance_tracking',
        channelName: 'Distance Tracking',
        channelDescription: 'Active walking and running tracking',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(1000),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );

    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    _initialized = true;
  }

  static void _onTaskData(Object data) {
    if (data is Map) {
      trackingData.value = Map<String, dynamic>.from(data);
    }
  }

  static Future<void> requestPermissions() async {
    final notificationPermission =
        await FlutterForegroundTask.checkNotificationPermission();

    if (notificationPermission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
  }

  static Future<void> start(String mode, {String? vehicle}) async {
    initialize();
    await requestPermissions();

    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }

    // Save any unfinished journey before a new one replaces its draft.
    await JourneyDraft.recover();

    final startTime = DateTime.now().toIso8601String();

    trackingData.value = {
      'distance': 0.0,
      'steps': 0,
      'duration': 0,
      'speed': 0.0,
      'maxSpeed': 0.0,
      'isRunning': true,
      'isActive': true,
      'mode': mode,
      'vehicle': vehicle,
      'startTime': startTime,
    };

    await FlutterForegroundTask.startService(
      serviceId: 256,
      notificationTitle: '$mode Tracking Active',
      notificationText: 'Your journey is being tracked.',
      callback: trackingStartCallback,
    );

    FlutterForegroundTask.sendDataToTask({
      'command': 'start',
      'mode': mode,
      'vehicle': vehicle,
      'startTime': startTime,
    });
  }

  static void pause() {
    FlutterForegroundTask.sendDataToTask({'command': 'pause'});
  }

  static void resume() {
    FlutterForegroundTask.sendDataToTask({'command': 'resume'});
  }

  static Future<void> stop() async {
    FlutterForegroundTask.sendDataToTask({'command': 'stop'});
  }

  static void dispose() {
    FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    _initialized = false;
  }
}

@pragma('vm:entry-point')
void trackingStartCallback() {
  FlutterForegroundTask.setTaskHandler(TrackingTaskHandler());
}

class TrackingTaskHandler extends TaskHandler {
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<StepCount>? _stepSubscription;

  String _mode = 'Walking';
  String? _vehicle;
  String? _startTime;

  double _distance = 0;
  double _speed = 0;
  double _maxSpeed = 0;

  int _steps = 0;
  int? _lastStepReading;

  int _elapsedSeconds = 0;
  // Time carried over when a session is restored after a restart.
  int _elapsedOffset = 0;
  DateTime _lastDraft = DateTime.now();
  DateTime? _lastPosition;

  Position? _previousPosition;

  bool _isRunning = false;
  bool _isActive = false;

  // Auto-pause: the timer stops after 20 seconds without movement.
  bool _autoPaused = false;
  DateTime _lastMove = DateTime.now();
  final List<List<double>> _route = [];

  void _moved() {
    _lastMove = DateTime.now();
    if (_autoPaused) {
      _autoPaused = false;
      _stopwatch.start();
    }
  }

  Stopwatch _stopwatch = Stopwatch();

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    // Android restarted the service by itself: restore the session, paused.
    if (starter != TaskStarter.system) return;

    final draft = await JourneyDraft.read();
    if (draft == null) return;

    _mode = draft['mode'] ?? 'Walking';
    _vehicle = draft['vehicle'];
    _startTime = draft['startTime'];
    _distance = (draft['distance'] as num?)?.toDouble() ?? 0;
    _steps = (draft['steps'] as num?)?.toInt() ?? 0;
    _maxSpeed = (draft['maxSpeed'] as num?)?.toDouble() ?? 0;
    _elapsedOffset = (draft['duration'] as num?)?.toInt() ?? 0;
    _elapsedSeconds = _elapsedOffset;
    _route
      ..clear()
      ..addAll([
        for (final p in draft['route'] as List)
          [(p[0] as num).toDouble(), (p[1] as num).toDouble()],
      ]);
    _isRunning = false;
    _isActive = true;
    _sendUpdate();
  }

  Future<void> _saveDraft() async {
    _lastDraft = DateTime.now();
    await JourneyDraft.write({
      'mode': _mode,
      'vehicle': _vehicle,
      'startTime': _startTime,
      'distance': _distance,
      'steps': _steps,
      'duration': _elapsedSeconds,
      'maxSpeed': _maxSpeed,
      'route': _route,
      'savedAt': _lastDraft.toIso8601String(),
    });
  }

  void _sendUpdate() {
    final data = {
      'distance': _distance,
      'steps': _steps,
      'duration': _elapsedSeconds,
      'speed': _speed,
      'maxSpeed': _maxSpeed,
      'isRunning': _isRunning,
      'isActive': _isActive,
      'mode': _mode,
      'vehicle': _vehicle,
      'startTime': _startTime,
      'autoPaused': _autoPaused,
      'position': _route.isEmpty ? null : _route.last,
      // The route is only needed once, when the journey is saved.
      if (!_isActive) 'route': _route,
    };

    FlutterForegroundTask.sendDataToMain(data);

    FlutterForegroundTask.updateService(
      notificationTitle: !_isRunning
          ? '$_mode Tracking Paused'
          : _autoPaused
          ? '$_mode Auto-paused'
          : '$_mode Tracking Active',
      notificationText: '${(_distance / 1000).toStringAsFixed(2)} km travelled',
      notificationButtons: [
        NotificationButton(id: 'toggle', text: _isRunning ? 'Pause' : 'Resume'),
      ],
    );
  }

  Future<void> _startSensors() async {
    await _positionSubscription?.cancel();

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 3,
    );

    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: settings).listen((
          position,
        ) {
          if (!_isRunning || position.accuracy > 25) return;

          if (_previousPosition != null) {
            final distance = Geolocator.distanceBetween(
              _previousPosition!.latitude,
              _previousPosition!.longitude,
              position.latitude,
              position.longitude,
            );

            if (distance > 100) {
              _previousPosition = position;
              return;
            }

            if (distance >= 1) {
              _distance += distance;
              _moved();
            }
          }

          _previousPosition = position;
          _route.add([position.latitude, position.longitude]);

          final newSpeed = position.speed * 3.6;

          if (newSpeed >= 0 && newSpeed < 250) {
            _speed = newSpeed;

            if (_speed > _maxSpeed) {
              _maxSpeed = _speed;
            }
          }

          _sendUpdate();
        });

    if (_mode == 'Walking' || _mode == 'Running') {
      await _stepSubscription?.cancel();

      _lastStepReading = null;

      _stepSubscription = Pedometer.stepCountStream.listen((event) {
        if (!_isRunning) return;

        if (_lastStepReading == null) {
          _lastStepReading = event.steps;
          return;
        }

        if (event.steps >= _lastStepReading!) {
          _steps += event.steps - _lastStepReading!;
          if (event.steps > _lastStepReading!) _moved();
        }

        _lastStepReading = event.steps;
        _sendUpdate();
      });
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    // Keep sending while paused, so a reopened app can find the session.
    if (!_isActive) return;

    if (_isRunning &&
        !_autoPaused &&
        DateTime.now().difference(_lastMove).inSeconds >= 20) {
      _autoPaused = true;
      _stopwatch.stop();
      _speed = 0;
    }

    _elapsedSeconds = _elapsedOffset + _stopwatch.elapsed.inSeconds;

    if (DateTime.now().difference(_lastDraft).inSeconds >= 10) {
      _saveDraft();
    }

    _sendUpdate();
  }

  @override
  void onReceiveData(Object data) {
    if (data is! Map) return;

    final command = data['command'];

    if (command == 'start') {
      _mode = data['mode'] ?? 'Walking';
      _vehicle = data['vehicle'];
      _startTime = data['startTime'];

      _distance = 0;
      _steps = 0;
      _speed = 0;
      _maxSpeed = 0;
      _elapsedSeconds = 0;
      _elapsedOffset = 0;

      _stopwatch = Stopwatch()..start();
      _autoPaused = false;
      _lastMove = DateTime.now();
      _route.clear();

      _isRunning = true;
      _isActive = true;

      _startSensors();
      _sendUpdate();
    }

    if (command == 'pause') {
      _stopwatch.stop();
      _isRunning = false;
      _autoPaused = false;
      _speed = 0;

      _positionSubscription?.cancel();
      _stepSubscription?.cancel();

      _saveDraft();
      _sendUpdate();
    }

    if (command == 'resume') {
      if (!_isActive || _isRunning) return;

      _stopwatch.start();
      _isRunning = true;
      _lastMove = DateTime.now();

      _previousPosition = null;
      _lastStepReading = null;

      _startSensors();
      _sendUpdate();
    }

    if (command == 'stop') {
      _stopwatch.stop();
      _isRunning = false;
      _isActive = false;

      _elapsedSeconds = _elapsedOffset + _stopwatch.elapsed.inSeconds;

      _positionSubscription?.cancel();
      _stepSubscription?.cancel();

      _sendUpdate();

      FlutterForegroundTask.stopService();
    }
  }

  @override
  void onNotificationButtonPressed(String id) {
    if (id == 'toggle') {
      onReceiveData({'command': _isRunning ? 'pause' : 'resume'});
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _stopwatch.stop();

    await _positionSubscription?.cancel();
    await _stepSubscription?.cancel();
  }
}
