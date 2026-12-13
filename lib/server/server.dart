// Windows Server - WebSocket server that receives commands from iOS client
// and simulates keyboard/mouse input on Windows

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';
import '../shared/protocol.dart';
import 'windows_input.dart';

class RemoteControlServer {
  HttpServer? _httpServer;
  final List<WebSocketChannel> _clients = [];
  final WindowsInputSimulator _input = WindowsInputSimulator();
  final StreamController<ServerEvent> _events = StreamController.broadcast();
  int _sequenceCounter = 0;
  String? _authToken;
  bool _requireAuth = true;
  int _port = 8080;
  String _host = '0.0.0.0';

  Stream<ServerEvent> get events => _events.stream;

  Future<void> start({
    int port = 8080,
    String host = '0.0.0.0',
    String? authToken,
    bool requireAuth = true,
  }) async {
    _port = port;
    _host = host;
    _authToken = authToken;
    _requireAuth = requireAuth;

    _httpServer = await HttpServer.bind(_host, _port);
    _httpServer!.listen(_handleRequest);

    _events.add(ServerEvent(
      type: ServerEventType.started,
      message: 'Server started on $_host:$_port',
      data: {'port': _port, 'host': _host, 'authRequired': _requireAuth},
    ));

    // Start heartbeat
    _startHeartbeat();
  }

  Future<void> stop() async {
    _events.add(ServerEvent(
      type: ServerEventType.stopping,
      message: 'Stopping server...',
    ));

    // Close all client connections
    for (final client in _clients) {
      client.sink.close();
    }
    _clients.clear();

    await _httpServer?.close();
    _httpServer = null;
    _input.dispose();

    _events.add(ServerEvent(
      type: ServerEventType.stopped,
      message: 'Server stopped',
    ));
  }

  void _handleRequest(HttpRequest request) {
    if (WebSocketTransformer.isUpgradeRequest(request)) {
      WebSocketTransformer.upgrade(request).then(_handleWebSocket);
    } else {
      // Serve a simple status page
      _serveStatusPage(request);
    }
  }

  void _serveStatusPage(HttpRequest request) {
    request.response
      ..headers.contentType = ContentType.html
      ..write('''
<!DOCTYPE html>
<html>
<head>
  <title>Remote Control Server</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    body { font-family: system-ui; max-width: 600px; margin: 2rem auto; padding: 1rem; }
    .status { padding: 1rem; border-radius: 8px; margin: 1rem 0; }
    .running { background: #e8f5e9; color: #2e7d32; }
    .clients { background: #e3f2fd; color: #1565c0; }
    code { background: #f5f5f5; padding: 0.2rem 0.4rem; border-radius: 4px; }
  </style>
</head>
<body>
  <h1>🖥️ Remote Control Server</h1>
  <div class="status running">✅ Server Running</div>
  <div class="status clients">📱 Connected Clients: ${_clients.length}</div>
  <p>Port: <code>$port</code></p>
  <p>Auth Required: <code>$_requireAuth</code></p>
  <hr>
  <h3>API Endpoints</h3>
  <ul>
    <li><code>WS /ws</code> - WebSocket endpoint for remote control</li>
    <li><code>GET /status</code> - JSON status</li>
    <li><code>GET /clients</code> - Connected clients info</li>
  </ul>
</body>
</html>
''')
      ..close();
  }

  void _handleWebSocket(WebSocket socket) {
    final channel = IOWebSocketChannel(socket);
    _clients.add(channel);

    _events.add(ServerEvent(
      type: ServerEventType.clientConnected,
      message: 'Client connected: ${socket.remoteAddress.address}',
      data: {'clientCount': _clients.length},
    ));

    bool authenticated = !_requireAuth;
    int clientSequenceId = 0;

    channel.stream.listen(
      (message) {
        _handleMessage(channel, message, authenticated, clientSequenceId++);
      },
      onDone: () {
        _clients.remove(channel);
        _events.add(ServerEvent(
          type: ServerEventType.clientDisconnected,
          message: 'Client disconnected',
          data: {'clientCount': _clients.length},
        ));
      },
      onError: (error) {
        _events.add(ServerEvent(
          type: ServerEventType.error,
          message: 'WebSocket error: $error',
        ));
        _clients.remove(channel);
      },
    );
  }

  void _handleMessage(
    WebSocketChannel channel,
    dynamic message,
    bool authenticated,
    int clientSequenceId,
  ) {
    try {
      final json = jsonDecode(message as String);
      final msg = ProtocolMessage.fromJson(json);

      // Handle authentication first
      if (msg.type == MessageType.auth) {
        final token = msg.payload['token'] as String?;
        if (token == _authToken) {
          authenticated = true;
          _send(channel, ProtocolMessage.status(
            sequenceId: msg.sequenceId,
            message: 'Authentication successful',
          ));
          _send(channel, ProtocolMessage.screenSize(
            sequenceId: _nextSequenceId(),
            width: _input.getScreenSize().width,
            height: _input.getScreenSize().height,
          ));
        } else {
          _send(channel, ProtocolMessage.error(
            sequenceId: msg.sequenceId,
            message: 'Invalid authentication token',
            code: 'AUTH_FAILED',
          ));
          channel.sink.close();
        }
        return;
      }

      // Require authentication for other messages
      if (_requireAuth && !authenticated) {
        _send(channel, ProtocolMessage.error(
          sequenceId: msg.sequenceId,
          message: 'Authentication required',
          code: 'AUTH_REQUIRED',
        ));
        return;
      }

      // Process the message
      _processMessage(channel, msg);
    } catch (e) {
      _events.add(ServerEvent(
        type: ServerEventType.error,
        message: 'Failed to parse message: $e',
      ));
    }
  }

  void _processMessage(WebSocketChannel channel, ProtocolMessage msg) {
    switch (msg.type) {
      case MessageType.handshake:
        _send(channel, ProtocolMessage.status(
          sequenceId: msg.sequenceId,
          message: 'Handshake acknowledged',
          data: {'server': 'RemoteControl Windows Server', 'version': '1.0.0'},
        ));
        break;

      case MessageType.ping:
        _send(channel, ProtocolMessage(
          type: MessageType.pong,
          sequenceId: msg.sequenceId,
        ));
        break;

      case MessageType.keyDown:
        _handleKeyDown(msg);
        break;

      case MessageType.keyUp:
        _handleKeyUp(msg);
        break;

      case MessageType.keyPress:
        _handleKeyPress(msg);
        break;

      case MessageType.textInput:
        _handleTextInput(msg);
        break;

      case MessageType.specialKey:
        _handleSpecialKey(msg);
        break;

      case MessageType.mouseMove:
        _handleMouseMove(msg);
        break;

      case MessageType.mouseDown:
        _handleMouseDown(msg);
        break;

      case MessageType.mouseUp:
        _handleMouseUp(msg);
        break;

      case MessageType.mouseClick:
        _handleMouseClick(msg);
        break;

      case MessageType.mouseScroll:
        _handleMouseScroll(msg);
        break;

      case MessageType.mouseDrag:
        _handleMouseDrag(msg);
        break;

      case MessageType.requestScreenSize:
        final size = _input.getScreenSize();
        _send(channel, ProtocolMessage.screenSize(
          sequenceId: _nextSequenceId(),
          width: size.width,
          height: size.height,
        ));
        break;

      case MessageType.clipboardSet:
        _handleClipboardSet(msg);
        break;

      case MessageType.clipboardGet:
        _handleClipboardGet(channel, msg);
        break;

      case MessageType.systemInfo:
      case MessageType.requestSystemInfo:
        _handleSystemInfo(channel, msg);
        break;

      case MessageType.shutdown:
        _handleSystemCommand('shutdown');
        break;

      case MessageType.restart:
        _handleSystemCommand('restart');
        break;

      case MessageType.sleep:
        _handleSystemCommand('sleep');
        break;

      case MessageType.lock:
        _handleSystemCommand('lock');
        break;

      default:
        _events.add(ServerEvent(
          type: ServerEventType.warning,
          message: 'Unhandled message type: ${msg.type}',
        ));
    }
  }

  // ============ Input Handlers ============

  void _handleKeyDown(ProtocolMessage msg) {
    final key = msg.payload['key'] as String?;
    final keyCode = msg.payload['keyCode'] as int?;
    final modifiers = (msg.payload['modifiers'] as List?)?.cast<String>() ?? [];

    int? vkCode;
    if (keyCode != null) {
      vkCode = keyCode;
    } else if (key != null) {
      vkCode = KeyMapping.getVkCode(key);
    }

    if (vkCode != null) {
      // Press modifiers first
      for (final modStr in modifiers) {
        final mod = SpecialKey.values.firstWhere(
          (e) => e.name == modStr,
          orElse: () => SpecialKey.shift,
        );
        _input.pressModifier(mod);
      }
      _input.keyDown(vkCode);
    }
  }

  void _handleKeyUp(ProtocolMessage msg) {
    final key = msg.payload['key'] as String?;
    final keyCode = msg.payload['keyCode'] as int?;
    final modifiers = (msg.payload['modifiers'] as List?)?.cast<String>() ?? [];

    int? vkCode;
    if (keyCode != null) {
      vkCode = keyCode;
    } else if (key != null) {
      vkCode = KeyMapping.getVkCode(key);
    }

    if (vkCode != null) {
      _input.keyUp(vkCode);
      // Release modifiers in reverse
      for (final modStr in modifiers.reversed) {
        final mod = SpecialKey.values.firstWhere(
          (e) => e.name == modStr,
          orElse: () => SpecialKey.shift,
        );
        _input.releaseModifier(mod);
      }
    }
  }

  void _handleKeyPress(ProtocolMessage msg) {
    final key = msg.payload['key'] as String?;
    final keyCode = msg.payload['keyCode'] as int?;
    final modifiers = (msg.payload['modifiers'] as List?)?.cast<String>() ?? [];

    int? vkCode;
    if (keyCode != null) {
      vkCode = keyCode;
    } else if (key != null) {
      vkCode = KeyMapping.getVkCode(key);
    }

    if (vkCode != null) {
      final modKeys = modifiers.map((m) => SpecialKey.values.firstWhere(
        (e) => e.name == m,
        orElse: () => SpecialKey.shift,
      )).toList();

      _input.sendKeyCombination(modKeys, vkCode);
    }
  }

  void _handleTextInput(ProtocolMessage msg) {
    final text = msg.payload['text'] as String?;
    if (text != null && text.isNotEmpty) {
      _input.sendText(text);
    }
  }

  void _handleSpecialKey(ProtocolMessage msg) {
    final keyName = msg.payload['key'] as String?;
    final pressed = msg.payload['pressed'] as bool? ?? false;

    final key = SpecialKey.values.firstWhere(
      (e) => e.name == keyName,
      orElse: () => SpecialKey.shift,
    );

    if (pressed) {
      _input.pressModifier(key);
    } else {
      _input.releaseModifier(key);
    }
  }

  void _handleMouseMove(ProtocolMessage msg) {
    final x = (msg.payload['x'] as num).toInt();
    final y = (msg.payload['y'] as num).toInt();
    final absolute = msg.payload['absolute'] as bool? ?? true;

    if (absolute) {
      _input.mouseMove(x, y);
    } else {
      // Relative move - get current position and add
      final current = _input.getCursorPos();
      _input.mouseMove(current.x + x, current.y + y);
    }
  }

  void _handleMouseDown(ProtocolMessage msg) {
    final buttonName = msg.payload['button'] as String?;
    final button = MouseButton.values.firstWhere(
      (e) => e.name == buttonName,
      orElse: () => MouseButton.left,
    );
    _input.mouseDown(button);
  }

  void _handleMouseUp(ProtocolMessage msg) {
    final buttonName = msg.payload['button'] as String?;
    final button = MouseButton.values.firstWhere(
      (e) => e.name == buttonName,
      orElse: () => MouseButton.left,
    );
    _input.mouseUp(button);
  }

  void _handleMouseClick(ProtocolMessage msg) {
    final buttonName = msg.payload['button'] as String?;
    final x = (msg.payload['x'] as num).toInt();
    final y = (msg.payload['y'] as num).toInt();
    final clickCount = msg.payload['clickCount'] as int? ?? 1;

    final button = MouseButton.values.firstWhere(
      (e) => e.name == buttonName,
      orElse: () => MouseButton.left,
    );

    _input.mouseMove(x, y);
    _input.mouseClick(button, clickCount: clickCount);
  }

  void _handleMouseScroll(ProtocolMessage msg) {
    final deltaX = (msg.payload['deltaX'] as num).toInt();
    final deltaY = (msg.payload['deltaY'] as num).toInt();
    _input.mouseScroll(deltaX, deltaY);
  }

  void _handleMouseDrag(ProtocolMessage msg) {
    final startX = (msg.payload['startX'] as num).toInt();
    final startY = (msg.payload['startY'] as num).toInt();
    final endX = (msg.payload['endX'] as num).toInt();
    final endY = (msg.payload['endY'] as num).toInt();
    final buttonName = msg.payload['button'] as String?;

    final button = MouseButton.values.firstWhere(
      (e) => e.name == buttonName,
      orElse: () => MouseButton.left,
    );

    _input.mouseDrag(startX, startY, endX, endY, button: button);
  }

  void _handleClipboardSet(ProtocolMessage msg) {
    final text = msg.payload['text'] as String?;
    if (text != null) {
      // Use PowerShell to set clipboard
      Process.run('powershell', ['-command', 'Set-Clipboard -Value @$input', '-'],
        runInShell: true, stdin: text);
    }
  }

  Future<void> _handleClipboardGet(WebSocketChannel channel, ProtocolMessage msg) async {
    try {
      final result = await Process.run('powershell', [
        '-command', 'Get-Clipboard -Format Text'
      ], runInShell: true);
      final text = result.stdout.toString().trim();
      _send(channel, ProtocolMessage(
        type: MessageType.clipboardData,
        sequenceId: _nextSequenceId(),
        payload: {'text': text},
      ));
    } catch (e) {
      _send(channel, ProtocolMessage.error(
        sequenceId: msg.sequenceId,
        message: 'Failed to get clipboard: $e',
      ));
    }
  }

  void _handleSystemInfo(WebSocketChannel channel, ProtocolMessage msg) {
    final info = {
      'os': Platform.operatingSystem,
      'osVersion': Platform.operatingSystemVersion,
      'hostname': Platform.localHostname,
      'screenSize': {
        'width': _input.getScreenSize().width,
        'height': _input.getScreenSize().height,
      },
      'connectedClients': _clients.length,
    };
    _send(channel, ProtocolMessage(
      type: MessageType.systemInfo,
      sequenceId: msg.sequenceId,
      payload: info,
    ));
  }

  void _handleSystemCommand(String command) {
    String cmd;
    switch (command) {
      case 'shutdown':
        cmd = 'shutdown /s /t 0';
        break;
      case 'restart':
        cmd = 'shutdown /r /t 0';
        break;
      case 'sleep':
        cmd = 'rundll32.exe powrprof.dll,SetSuspendState 0,1,0';
        break;
      case 'lock':
        cmd = 'rundll32.exe user32.dll,LockWorkStation';
        break;
      default:
        return;
    }
    Process.run('cmd', ['/c', cmd], runInShell: true);
  }

  // ============ Helpers ============

  int _nextSequenceId() => ++_sequenceCounter;

  void _send(WebSocketChannel channel, ProtocolMessage msg) {
    if (channel.sink.closeCode == null) {
      channel.sink.add(jsonEncode(msg.toJson()));
    }
  }

  void _startHeartbeat() {
    Timer.periodic(const Duration(seconds: 30), (timer) {
      if (_httpServer == null) {
        timer.cancel();
        return;
      }
      for (final client in _clients) {
        _send(client, ProtocolMessage(
          type: MessageType.ping,
          sequenceId: _nextSequenceId(),
        ));
      }
    });
  }

  // Broadcast to all clients
  void broadcast(ProtocolMessage msg) {
    for (final client in _clients) {
      _send(client, msg);
    }
  }
}

enum ServerEventType {
  started,
  stopping,
  stopped,
  clientConnected,
  clientDisconnected,
  error,
  warning,
}

class ServerEvent {
  final ServerEventType type;
  final String message;
  final Map<String, dynamic>? data;
  final DateTime timestamp;

  ServerEvent({
    required this.type,
    required this.message,
    this.data,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}