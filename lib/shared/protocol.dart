// Shared communication protocol between iOS client and Windows server
// This file is used by both client and server

enum MessageType {
  // Connection
  handshake,
  handshakeAck,
  disconnect,
  ping,
  pong,

  // Input events
  keyDown,
  keyUp,
  keyPress,        // Combined down+up for simple keys
  textInput,       // For text composition
  mouseMove,
  mouseDown,
  mouseUp,
  mouseClick,
  mouseScroll,
  mouseDrag,

  // Special keys
  specialKey,      // Ctrl, Alt, Shift, Win, etc.
  modifierState,   // Current modifier key states

  // Screen/Display
  screenSize,
  screenUpdate,
  requestScreenSize,

  // Clipboard
  clipboardGet,
  clipboardSet,
  clipboardData,

  // System
  systemInfo,
  requestSystemInfo,
  shutdown,
  restart,
  sleep,
  lock,

  // File transfer (optional)
  fileList,
  fileDownload,
  fileUpload,

  // Error/Status
  error,
  status,
  auth,
  authChallenge,
  authResponse,
}

enum MouseButton {
  left,
  right,
  middle,
  back,
  forward,
}

enum SpecialKey {
  ctrl,
  alt,
  shift,
  meta,        // Windows/Command key
  tab,
  enter,
  escape,
  space,
  backspace,
  delete,
  home,
  end,
  pageUp,
  pageDown,
  up,
  down,
  left,
  right,
  insert,
  f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12,
  numLock,
  capsLock,
  scrollLock,
  printScreen,
  pause,
  menu,
}

class ProtocolMessage {
  final MessageType type;
  final Map<String, dynamic> payload;
  final int sequenceId;
  final DateTime timestamp;

  ProtocolMessage({
    required this.type,
    this.payload = const {},
    required this.sequenceId,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'payload': payload,
    'sequenceId': sequenceId,
    'timestamp': timestamp.toIso8601String(),
  };

  factory ProtocolMessage.fromJson(Map<String, dynamic> json) {
    return ProtocolMessage(
      type: MessageType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => MessageType.error,
      ),
      payload: Map<String, dynamic>.from(json['payload'] ?? {}),
      sequenceId: json['sequenceId'] as int,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  // Helper constructors for common messages
  factory ProtocolMessage.handshake({
    required int sequenceId,
    String? clientName,
    String? version,
  }) => ProtocolMessage(
    type: MessageType.handshake,
    sequenceId: sequenceId,
    payload: {
      'clientName': clientName ?? 'RemoteControl Client',
      'version': version ?? '1.0.0',
      'platform': 'iOS',
    },
  );

  factory ProtocolMessage.keyDown({
    required int sequenceId,
    required String key,
    int? keyCode,
    List<SpecialKey> modifiers = const [],
  }) => ProtocolMessage(
    type: MessageType.keyDown,
    sequenceId: sequenceId,
    payload: {
      'key': key,
      'keyCode': keyCode,
      'modifiers': modifiers.map((e) => e.name).toList(),
    },
  );

  factory ProtocolMessage.keyUp({
    required int sequenceId,
    required String key,
    int? keyCode,
    List<SpecialKey> modifiers = const [],
  }) => ProtocolMessage(
    type: MessageType.keyUp,
    sequenceId: sequenceId,
    payload: {
      'key': key,
      'keyCode': keyCode,
      'modifiers': modifiers.map((e) => e.name).toList(),
    },
  );

  factory ProtocolMessage.textInput({
    required int sequenceId,
    required String text,
  }) => ProtocolMessage(
    type: MessageType.textInput,
    sequenceId: sequenceId,
    payload: {'text': text},
  );

  factory ProtocolMessage.mouseMove({
    required int sequenceId,
    required double x,
    required double y,
    bool absolute = true,
  }) => ProtocolMessage(
    type: MessageType.mouseMove,
    sequenceId: sequenceId,
    payload: {'x': x, 'y': y, 'absolute': absolute},
  );

  factory ProtocolMessage.mouseClick({
    required int sequenceId,
    required MouseButton button,
    required double x,
    required double y,
    int clickCount = 1,
  }) => ProtocolMessage(
    type: MessageType.mouseClick,
    sequenceId: sequenceId,
    payload: {
      'button': button.name,
      'x': x,
      'y': y,
      'clickCount': clickCount,
    },
  );

  factory ProtocolMessage.mouseScroll({
    required int sequenceId,
    required double deltaX,
    required double deltaY,
  }) => ProtocolMessage(
    type: MessageType.mouseScroll,
    sequenceId: sequenceId,
    payload: {'deltaX': deltaX, 'deltaY': deltaY},
  );

  factory ProtocolMessage.specialKey({
    required int sequenceId,
    required SpecialKey key,
    required bool pressed,
  }) => ProtocolMessage(
    type: MessageType.specialKey,
    sequenceId: sequenceId,
    payload: {'key': key.name, 'pressed': pressed},
  );

  factory ProtocolMessage.screenSize({
    required int sequenceId,
    required int width,
    required int height,
    double scaleFactor = 1.0,
  }) => ProtocolMessage(
    type: MessageType.screenSize,
    sequenceId: sequenceId,
    payload: {'width': width, 'height': height, 'scaleFactor': scaleFactor},
  );

  factory ProtocolMessage.clipboardSet({
    required int sequenceId,
    required String text,
  }) => ProtocolMessage(
    type: MessageType.clipboardSet,
    sequenceId: sequenceId,
    payload: {'text': text},
  );

  factory ProtocolMessage.auth({
    required int sequenceId,
    required String token,
  }) => ProtocolMessage(
    type: MessageType.auth,
    sequenceId: sequenceId,
    payload: {'token': token},
  );

  factory ProtocolMessage.error({
    required int sequenceId,
    required String message,
    String? code,
  }) => ProtocolMessage(
    type: MessageType.error,
    sequenceId: sequenceId,
    payload: {'message': message, 'code': code},
  );

  factory ProtocolMessage.status({
    required int sequenceId,
    required String message,
    Map<String, dynamic>? data,
  }) => ProtocolMessage(
    type: MessageType.status,
    sequenceId: sequenceId,
    payload: {'message': message, 'data': data ?? {}},
  );
}

// Key mapping for iOS virtual keyboard to Windows virtual key codes
class KeyMapping {
  static const Map<String, int> iosToWindowsVk = {
    // Letters
    'a': 0x41, 'b': 0x42, 'c': 0x43, 'd': 0x44, 'e': 0x45, 'f': 0x46,
    'g': 0x47, 'h': 0x48, 'i': 0x49, 'j': 0x4A, 'k': 0x4B, 'l': 0x4C,
    'm': 0x4D, 'n': 0x4E, 'o': 0x4F, 'p': 0x50, 'q': 0x51, 'r': 0x52,
    's': 0x53, 't': 0x54, 'u': 0x55, 'v': 0x56, 'w': 0x57, 'x': 0x58,
    'y': 0x59, 'z': 0x5A,

    // Numbers
    '0': 0x30, '1': 0x31, '2': 0x32, '3': 0x33, '4': 0x34,
    '5': 0x35, '6': 0x36, '7': 0x37, '8': 0x38, '9': 0x39,

    // Function keys
    'f1': 0x70, 'f2': 0x71, 'f3': 0x72, 'f4': 0x73, 'f5': 0x74,
    'f6': 0x75, 'f7': 0x76, 'f8': 0x77, 'f9': 0x78, 'f10': 0x79,
    'f11': 0x7A, 'f12': 0x7B,

    // Special keys
    'enter': 0x0D, 'escape': 0x1B, 'backspace': 0x08, 'tab': 0x09,
    'space': 0x20, 'delete': 0x2E, 'insert': 0x2D,
    'home': 0x24, 'end': 0x23, 'pageup': 0x21, 'pagedown': 0x22,
    'up': 0x26, 'down': 0x28, 'left': 0x25, 'right': 0x27,

    // Modifiers
    'shift': 0x10, 'ctrl': 0x11, 'alt': 0x12, 'meta': 0x5B, // Win key
    'capslock': 0x14, 'numlock': 0x90, 'scrolllock': 0x91,

    // Numpad
    'numpad0': 0x60, 'numpad1': 0x61, 'numpad2': 0x62, 'numpad3': 0x63,
    'numpad4': 0x64, 'numpad5': 0x65, 'numpad6': 0x66, 'numpad7': 0x67,
    'numpad8': 0x68, 'numpad9': 0x69,
    'multiply': 0x6A, 'add': 0x6B, 'subtract': 0x6D, 'decimal': 0x6E,
    'divide': 0x6F,

    // Punctuation
    ';': 0xBA, '=': 0xBB, ',': 0xBC, '-': 0xBD, '.': 0xBE, '/': 0xBF,
    '`': 0xC0, '[': 0xDB, '\\': 0xDC, ']': 0xDD, '\'': 0xDE,
  };

  static const Map<SpecialKey, int> specialKeyToVk = {
    SpecialKey.ctrl: 0x11,
    SpecialKey.alt: 0x12,
    SpecialKey.shift: 0x10,
    SpecialKey.meta: 0x5B,
    SpecialKey.tab: 0x09,
    SpecialKey.enter: 0x0D,
    SpecialKey.escape: 0x1B,
    SpecialKey.space: 0x20,
    SpecialKey.backspace: 0x08,
    SpecialKey.delete: 0x2E,
    SpecialKey.home: 0x24,
    SpecialKey.end: 0x23,
    SpecialKey.pageUp: 0x21,
    SpecialKey.pageDown: 0x22,
    SpecialKey.up: 0x26,
    SpecialKey.down: 0x28,
    SpecialKey.left: 0x25,
    SpecialKey.right: 0x27,
    SpecialKey.insert: 0x2D,
    SpecialKey.f1: 0x70, SpecialKey.f2: 0x71, SpecialKey.f3: 0x72,
    SpecialKey.f4: 0x73, SpecialKey.f5: 0x74, SpecialKey.f6: 0x75,
    SpecialKey.f7: 0x76, SpecialKey.f8: 0x77, SpecialKey.f9: 0x78,
    SpecialKey.f10: 0x79, SpecialKey.f11: 0x7A, SpecialKey.f12: 0x7B,
    SpecialKey.numLock: 0x90, SpecialKey.capsLock: 0x14,
    SpecialKey.scrollLock: 0x91, SpecialKey.printScreen: 0x2C,
    SpecialKey.pause: 0x13, SpecialKey.menu: 0x5D,
  };

  static int? getVkCode(String key) {
    final lower = key.toLowerCase();
    return iosToWindowsVk[lower];
  }

  static int? getSpecialKeyVk(SpecialKey key) {
    return specialKeyToVk[key];
  }
}