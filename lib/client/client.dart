// iOS Client - Flutter app for remote control
// Run with: flutter run -d ios (on macOS) or build via cloud

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../shared/protocol.dart';
import 'connection_manager.dart';
import 'keyboard_page.dart';
import 'trackpad_page.dart';
import 'settings_page.dart';
import 'server_discovery.dart';

class RemoteControlApp extends StatelessWidget {
  const RemoteControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Remote Control',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const MainShell(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late final ConnectionManager _connectionManager;
  late final TabController _tabController;

  final List<Widget> _pages = [
    const TrackpadPage(),
    const KeyboardPage(),
    const SettingsPage(),
  ];

  @override
  void initState() {
    super.initState();
    _connectionManager = ConnectionManager();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _currentIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _connectionManager.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: _pages[_currentIndex],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          _tabController.animateTo(index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.touch_app_outlined),
            selectedIcon: Icon(Icons.touch_app),
            label: 'Trackpad',
          ),
          NavigationDestination(
            icon: Icon(Icons.keyboard_outlined),
            selectedIcon: Icon(Icons.keyboard),
            label: 'Keyboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

// ============ Connection Manager ============

class ConnectionManager extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  ConnectionState _state = ConnectionState.disconnected;
  String? _lastError;
  String _serverAddress = '';
  int _serverPort = 8080;
  String? _authToken;
  int _sequenceId = 0;
  final Map<int, Completer<ProtocolMessage>> _pendingRequests = {};

  // Server info
  int _screenWidth = 1920;
  int _screenHeight = 1080;
  String _serverName = '';

  ConnectionManager() {
    _loadSettings();
  }

  ConnectionState get state => _state;
  String? get lastError => _lastError;
  String get serverAddress => _serverAddress;
  int get serverPort => _serverPort;
  bool get isConnected => _state == ConnectionState.connected;
  int get screenWidth => _screenWidth;
  int get screenHeight => _screenHeight;
  String get serverName => _serverName;

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _serverAddress = prefs.getString('server_address') ?? '';
    _serverPort = prefs.getInt('server_port') ?? 8080;
    _authToken = prefs.getString('auth_token');
    notifyListeners();
  }

  Future<void> saveSettings({
    required String address,
    required int port,
    String? token,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_address', address);
    await prefs.setInt('server_port', port);
    if (token != null) {
      await prefs.setString('auth_token', token);
      _authToken = token;
    }
    _serverAddress = address;
    _serverPort = port;
    notifyListeners();
  }

  Future<void> connect() async {
    if (_state == ConnectionState.connecting || _state == ConnectionState.connected) return;

    _setState(ConnectionState.connecting);
    _lastError = null;

    try {
      final uri = Uri.parse('ws://$_serverAddress:$_serverPort/ws');
      _channel = WebSocketChannel.connect(uri);

      _subscription = _channel!.stream.listen(
        _handleMessage,
        onDone: _onDisconnected,
        onError: (error) => _onError(error.toString()),
      );

      // Send handshake
      await _sendMessage(ProtocolMessage.handshake(
        sequenceId: _nextSequenceId(),
        clientName: 'RemoteControl iOS',
        version: '1.0.0',
      ));

      // Send auth if token exists
      if (_authToken != null && _authToken!.isNotEmpty) {
        await _sendMessage(ProtocolMessage.auth(
          sequenceId: _nextSequenceId(),
          token: _authToken!,
        ));
      }
    } catch (e) {
      _onError('Connection failed: $e');
    }
  }

  void disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
    _channel = null;
    _setState(ConnectionState.disconnected);
  }

  void _setState(ConnectionState newState) {
    _state = newState;
    notifyListeners();
  }

  void _onError(String error) {
    _lastError = error;
    _setState(ConnectionState.error);
    debugPrint('Connection error: $error');
  }

  void _onDisconnected() {
    _channel = null;
    _setState(ConnectionState.disconnected);
  }

  void _handleMessage(dynamic message) {
    try {
      final json = jsonDecode(message as String);
      final msg = ProtocolMessage.fromJson(json);

      // Handle responses to our requests
      if (_pendingRequests.containsKey(msg.sequenceId)) {
        final completer = _pendingRequests.remove(msg.sequenceId)!;
        completer.complete(msg);
        return;
      }

      // Handle server-initiated messages
      switch (msg.type) {
        case MessageType.handshakeAck:
        case MessageType.status:
          debugPrint('Server status: ${msg.payload['message']}');
          if (_state == ConnectionState.connecting) {
            _setState(ConnectionState.connected);
          }
          break;

        case MessageType.screenSize:
          _screenWidth = msg.payload['width'] as int? ?? _screenWidth;
          _screenHeight = msg.payload['height'] as int? ?? _screenHeight;
          notifyListeners();
          break;

        case MessageType.systemInfo:
          _serverName = msg.payload['hostname'] as String? ?? _serverName;
          notifyListeners();
          break;

        case MessageType.pong:
          // Heartbeat response
          break;

        case MessageType.error:
          debugPrint('Server error: ${msg.payload['message']}');
          break;

        default:
          debugPrint('Unhandled message: ${msg.type}');
      }
    } catch (e) {
      debugPrint('Failed to parse message: $e');
    }
  }

  int _nextSequenceId() => ++_sequenceId;

  Future<void> _sendMessage(ProtocolMessage msg) async {
    if (_channel == null) return;
    _channel!.sink.add(jsonEncode(msg.toJson()));
  }

  // Request-response pattern
  Future<ProtocolMessage?> sendRequest(ProtocolMessage msg, {Duration timeout = const Duration(seconds: 5)}) async {
    if (_channel == null) return null;

    final completer = Completer<ProtocolMessage>();
    _pendingRequests[msg.sequenceId] = completer;
    _channel!.sink.add(jsonEncode(msg.toJson()));

    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      _pendingRequests.remove(msg.sequenceId);
      return null;
    }
  }

  // Convenience methods for input
  void sendKeyDown(String key, {int? keyCode, List<SpecialKey> modifiers = const []}) {
    _sendMessage(ProtocolMessage.keyDown(
      sequenceId: _nextSequenceId(),
      key: key,
      keyCode: keyCode,
      modifiers: modifiers,
    ));
  }

  void sendKeyUp(String key, {int? keyCode, List<SpecialKey> modifiers = const []}) {
    _sendMessage(ProtocolMessage.keyUp(
      sequenceId: _nextSequenceId(),
      key: key,
      keyCode: keyCode,
      modifiers: modifiers,
    ));
  }

  void sendKeyPress(String key, {int? keyCode, List<SpecialKey> modifiers = const []}) {
    _sendMessage(ProtocolMessage.keyPress(
      sequenceId: _nextSequenceId(),
      key: key,
      keyCode: keyCode,
      modifiers: modifiers,
    ));
  }

  void sendText(String text) {
    _sendMessage(ProtocolMessage.textInput(
      sequenceId: _nextSequenceId(),
      text: text,
    ));
  }

  void sendSpecialKey(SpecialKey key, bool pressed) {
    _sendMessage(ProtocolMessage.specialKey(
      sequenceId: _nextSequenceId(),
      key: key,
      pressed: pressed,
    ));
  }

  void sendMouseMove(double x, double y, {bool absolute = true}) {
    _sendMessage(ProtocolMessage.mouseMove(
      sequenceId: _nextSequenceId(),
      x: x,
      y: y,
      absolute: absolute,
    ));
  }

  void sendMouseClick(MouseButton button, double x, double y, {int clickCount = 1}) {
    _sendMessage(ProtocolMessage.mouseClick(
      sequenceId: _nextSequenceId(),
      button: button,
      x: x,
      y: y,
      clickCount: clickCount,
    ));
  }

  void sendMouseScroll(double deltaX, double deltaY) {
    _sendMessage(ProtocolMessage.mouseScroll(
      sequenceId: _nextSequenceId(),
      deltaX: deltaX,
      deltaY: deltaY,
    ));
  }

  void sendClipboardText(String text) {
    _sendMessage(ProtocolMessage.clipboardSet(
      sequenceId: _nextSequenceId(),
      text: text,
    ));
  }

  void requestScreenSize() {
    _sendMessage(ProtocolMessage(
      type: MessageType.requestScreenSize,
      sequenceId: _nextSequenceId(),
    ));
  }

  void dispose() {
    disconnect();
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) {
        completer.completeError('Disposed');
      }
    }
    _pendingRequests.clear();
  }
}

enum ConnectionState {
  disconnected,
  connecting,
  connected,
  error,
}