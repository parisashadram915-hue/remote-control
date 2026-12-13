// Windows input simulation using FFI (dart:ffi)
// This simulates keyboard and mouse input on Windows

import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import '../shared/protocol.dart';

class WindowsInputSimulator {
  late final DynamicLibrary _user32;
  late final DynamicLibrary _kernel32;

  // Function pointers
  late final SendInputFunc _sendInput;
  late final MapVirtualKeyFunc _mapVirtualKey;
  late final GetAsyncKeyStateFunc _getAsyncKeyState;
  late final SetCursorPosFunc _setCursorPos;
  late final GetCursorPosFunc _getCursorPos;
  late final GetSystemMetricsFunc _getSystemMetrics;
  late final GetMessageExtraInfoFunc _getMessageExtraInfo;

  // Constants
  static const int INPUT_MOUSE = 0;
  static const int INPUT_KEYBOARD = 1;
  static const int INPUT_HARDWARE = 2;

  static const int KEYEVENTF_EXTENDEDKEY = 0x0001;
  static const int KEYEVENTF_KEYUP = 0x0002;
  static const int KEYEVENTF_UNICODE = 0x0004;
  static const int KEYEVENTF_SCANCODE = 0x0008;

  static const int MOUSEEVENTF_MOVE = 0x0001;
  static const int MOUSEEVENTF_LEFTDOWN = 0x0002;
  static const int MOUSEEVENTF_LEFTUP = 0x0004;
  static const int MOUSEEVENTF_RIGHTDOWN = 0x0008;
  static const int MOUSEEVENTF_RIGHTUP = 0x0010;
  static const int MOUSEEVENTF_MIDDLEDOWN = 0x0020;
  static const int MOUSEEVENTF_MIDDLEUP = 0x0040;
  static const int MOUSEEVENTF_WHEEL = 0x0800;
  static const int MOUSEEVENTF_HWHEEL = 0x1000;
  static const int MOUSEEVENTF_ABSOLUTE = 0x8000;
  static const int MOUSEEVENTF_VIRTUALDESK = 0x4000;

  static const int SM_CXSCREEN = 0;
  static const int SM_CYSCREEN = 1;
  static const int SM_CXVIRTUALSCREEN = 78;
  static const int SM_CYVIRTUALSCREEN = 79;
  static const int SM_XVIRTUALSCREEN = 76;
  static const int SM_YVIRTUALSCREEN = 77;

  // Virtual key codes
  static const int VK_SHIFT = 0x10;
  static const int VK_CONTROL = 0x11;
  static const int VK_MENU = 0x12; // Alt
  static const int VK_LWIN = 0x5B;
  static const int VK_RWIN = 0x5C;

  WindowsInputSimulator() {
    if (!Platform.isWindows) {
      throw UnsupportedError('WindowsInputSimulator only works on Windows');
    }
    _initLibraries();
  }

  void _initLibraries() {
    _user32 = DynamicLibrary.open('user32.dll');
    _kernel32 = DynamicLibrary.open('kernel32.dll');

    _sendInput = _user32
        .lookup<NativeFunction<SendInputNative>>('SendInput')
        .asFunction<SendInputFunc>();

    _mapVirtualKey = _user32
        .lookup<NativeFunction<MapVirtualKeyNative>>('MapVirtualKeyW')
        .asFunction<MapVirtualKeyFunc>();

    _getAsyncKeyState = _user32
        .lookup<NativeFunction<GetAsyncKeyStateNative>>('GetAsyncKeyState')
        .asFunction<GetAsyncKeyStateFunc>();

    _setCursorPos = _user32
        .lookup<NativeFunction<SetCursorPosNative>>('SetCursorPos')
        .asFunction<SetCursorPosFunc>();

    _getCursorPos = _user32
        .lookup<NativeFunction<GetCursorPosNative>>('GetCursorPos')
        .asFunction<GetCursorPosFunc>();

    _getSystemMetrics = _user32
        .lookup<NativeFunction<GetSystemMetricsNative>>('GetSystemMetrics')
        .asFunction<GetSystemMetricsFunc>();

    _getMessageExtraInfo = _user32
        .lookup<NativeFunction<GetMessageExtraInfoNative>>('GetMessageExtraInfo')
        .asFunction<GetMessageExtraInfoFunc>();
  }

  // ============ Keyboard Simulation ============

  void keyDown(int vkCode, {bool extended = false}) {
    _sendKeyboardInput(vkCode, 0, extended: extended);
  }

  void keyUp(int vkCode, {bool extended = false}) {
    _sendKeyboardInput(vkCode, KEYEVENTF_KEYUP, extended: extended);
  }

  void keyPress(int vkCode, {bool extended = false, int delayMs = 10}) {
    keyDown(vkCode, extended: extended);
    if (delayMs > 0) {
      sleep(Duration(milliseconds: delayMs));
    }
    keyUp(vkCode, extended: extended);
  }

  void sendText(String text) {
    for (final codePoint in text.runes) {
      if (codePoint <= 0xFFFF) {
        // BMP character - use Unicode input
        _sendUnicodeChar(codePoint);
      } else {
        // Supplementary character - send as surrogate pair
        final lead = 0xD800 + ((codePoint - 0x10000) >> 10);
        final trail = 0xDC00 + ((codePoint - 0x10000) & 0x3FF);
        _sendUnicodeChar(lead);
        _sendUnicodeChar(trail);
      }
    }
  }

  void _sendKeyboardInput(int vkCode, int flags, {bool extended = false}) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_KEYBOARD;
      final ki = input.ref.ki;
      ki.wVk = vkCode;
      ki.wScan = _mapVirtualKey(vkCode, 0);
      ki.dwFlags = flags | (extended ? KEYEVENTF_EXTENDEDKEY : 0);
      ki.time = 0;
      ki.dwExtraInfo = _getMessageExtraInfo();

      _sendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  void _sendUnicodeChar(int charCode) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_KEYBOARD;
      final ki = input.ref.ki;
      ki.wVk = 0;
      ki.wScan = charCode;
      ki.dwFlags = KEYEVENTF_UNICODE;
      ki.time = 0;
      ki.dwExtraInfo = _getMessageExtraInfo();

      _sendInput(1, input, sizeOf<INPUT>());

      // Key up
      ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
      _sendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  // ============ Mouse Simulation ============

  void mouseMove(int x, int y, {bool absolute = true}) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_MOUSE;
      final mi = input.ref.mi;

      if (absolute) {
        // Convert to absolute coordinates (0-65535)
        final screenWidth = _getSystemMetrics(SM_CXVIRTUALSCREEN);
        final screenHeight = _getSystemMetrics(SM_CYVIRTUALSCREEN);
        final virtualX = _getSystemMetrics(SM_XVIRTUALSCREEN);
        final virtualY = _getSystemMetrics(SM_YVIRTUALSCREEN);

        mi.dx = ((x - virtualX) * 65535 ~/ screenWidth).clamp(0, 65535);
        mi.dy = ((y - virtualY) * 65535 ~/ screenHeight).clamp(0, 65535);
        mi.dwFlags = MOUSEEVENTF_MOVE | MOUSEEVENTF_ABSOLUTE | MOUSEEVENTF_VIRTUALDESK;
      } else {
        mi.dx = x;
        mi.dy = y;
        mi.dwFlags = MOUSEEVENTF_MOVE;
      }

      mi.mouseData = 0;
      mi.dwFlags |= 0;
      mi.time = 0;
      mi.dwExtraInfo = _getMessageExtraInfo();

      _sendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }

  void mouseDown(MouseButton button) {
    final flags = _getMouseDownFlags(button);
    _sendMouseInput(flags);
  }

  void mouseUp(MouseButton button) {
    final flags = _getMouseUpFlags(button);
    _sendMouseInput(flags);
  }

  void mouseClick(MouseButton button, {int clickCount = 1, int delayMs = 50}) {
    for (int i = 0; i < clickCount; i++) {
      mouseDown(button);
      if (delayMs > 0) sleep(Duration(milliseconds: delayMs));
      mouseUp(button);
      if (i < clickCount - 1 && delayMs > 0) sleep(Duration(milliseconds: delayMs));
    }
  }

  void mouseScroll(int deltaX, int deltaY) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_MOUSE;
      final mi = input.ref.mi;

      if (deltaY != 0) {
        mi.dwFlags = MOUSEEVENTF_WHEEL;
        mi.mouseData = deltaY * 120; // WHEEL_DELTA = 120
        _sendInput(1, input, sizeOf<INPUT>());
      }

      if (deltaX != 0) {
        mi.dwFlags = MOUSEEVENTF_HWHEEL;
        mi.mouseData = deltaX * 120;
        _sendInput(1, input, sizeOf<INPUT>());
      }
    } finally {
      calloc.free(input);
    }
  }

  void mouseDrag(int startX, int startY, int endX, int endY, {MouseButton button = MouseButton.left}) {
    mouseMove(startX, startY);
    mouseDown(button);
    sleep(const Duration(milliseconds: 10));
    mouseMove(endX, endY);
    sleep(const Duration(milliseconds: 10));
    mouseUp(button);
  }

  Point getCursorPos() {
    final point = calloc<POINT>();
    try {
      _getCursorPos(point);
      return Point(point.ref.x, point.ref.y);
    } finally {
      calloc.free(point);
    }
  }

  void setCursorPos(int x, int y) {
    _setCursorPos(x, y);
  }

  Size getScreenSize() {
    final width = _getSystemMetrics(SM_CXVIRTUALSCREEN);
    final height = _getSystemMetrics(SM_CYVIRTUALSCREEN);
    return Size(width, height);
  }

  bool isKeyPressed(int vkCode) {
    return (_getAsyncKeyState(vkCode) & 0x8000) != 0;
  }

  // Modifier key helpers
  void pressModifier(SpecialKey key) {
    final vk = KeyMapping.getSpecialKeyVk(key);
    if (vk != null) keyDown(vk);
  }

  void releaseModifier(SpecialKey key) {
    final vk = KeyMapping.getSpecialKeyVk(key);
    if (vk != null) keyUp(vk);
  }

  // Send key combination (e.g., Ctrl+C)
  void sendKeyCombination(List<SpecialKey> modifiers, int keyVk) {
    // Press modifiers
    for (final mod in modifiers) {
      pressModifier(mod);
    }
    sleep(const Duration(milliseconds: 10));

    // Press main key
    keyPress(keyVk);
    sleep(const Duration(milliseconds: 10));

    // Release modifiers in reverse order
    for (final mod in modifiers.reversed) {
      releaseModifier(mod);
    }
  }

  // Cleanup
  void dispose() {
    // No explicit cleanup needed for FFI in this case
  }

  // ============ Private Helpers ============

  int _getMouseDownFlags(MouseButton button) {
    switch (button) {
      case MouseButton.left:
        return MOUSEEVENTF_LEFTDOWN;
      case MouseButton.right:
        return MOUSEEVENTF_RIGHTDOWN;
      case MouseButton.middle:
        return MOUSEEVENTF_MIDDLEDOWN;
      case MouseButton.back:
      case MouseButton.forward:
        // These require extended buttons - simplified for now
        return MOUSEEVENTF_LEFTDOWN;
    }
  }

  int _getMouseUpFlags(MouseButton button) {
    switch (button) {
      case MouseButton.left:
        return MOUSEEVENTF_LEFTUP;
      case MouseButton.right:
        return MOUSEEVENTF_RIGHTUP;
      case MouseButton.middle:
        return MOUSEEVENTF_MIDDLEUP;
      case MouseButton.back:
      case MouseButton.forward:
        return MOUSEEVENTF_LEFTUP;
    }
  }

  void _sendMouseInput(int flags, {int mouseData = 0, int dx = 0, int dy = 0}) {
    final input = calloc<INPUT>();
    try {
      input.ref.type = INPUT_MOUSE;
      final mi = input.ref.mi;
      mi.dx = dx;
      mi.dy = dy;
      mi.mouseData = mouseData;
      mi.dwFlags = flags;
      mi.time = 0;
      mi.dwExtraInfo = _getMessageExtraInfo();
      _sendInput(1, input, sizeOf<INPUT>());
    } finally {
      calloc.free(input);
    }
  }
}

// ============ FFI Type Definitions ============

typedef SendInputNative = Int32 Function(
  Int32 nInputs,
  Pointer<INPUT> pInputs,
  Int32 cbSize,
);
typedef SendInputFunc = int Function(
  int nInputs,
  Pointer<INPUT> pInputs,
  int cbSize,
);

typedef MapVirtualKeyNative = Uint32 Function(
  Uint32 uCode,
  Uint32 uMapType,
);
typedef MapVirtualKeyFunc = int Function(
  int uCode,
  int uMapType,
);

typedef GetAsyncKeyStateNative = Int16 Function(Int32 vKey);
typedef GetAsyncKeyStateFunc = int Function(int vKey);

typedef SetCursorPosNative = Int32 Function(Int32 x, Int32 y);
typedef SetCursorPosFunc = int Function(int x, int y);

typedef GetCursorPosNative = Int32 Function(Pointer<POINT> lpPoint);
typedef GetCursorPosFunc = int Function(Pointer<POINT> lpPoint);

typedef GetSystemMetricsNative = Int32 Function(Int32 nIndex);
typedef GetSystemMetricsFunc = int Function(int nIndex);

typedef GetMessageExtraInfoNative = IntPtr Function();
typedef GetMessageExtraInfoFunc = int Function();

// Structures
class POINT extends Struct {
  @Int32()
  external int x;

  @Int32()
  external int y;
}

class MOUSEINPUT extends Struct {
  @Int32()
  external int dx;

  @Int32()
  external int dy;

  @Uint32()
  external int mouseData;

  @Uint32()
  external int dwFlags;

  @Uint32()
  external int time;

  @IntPtr()
  external int dwExtraInfo;
}

class KEYBDINPUT extends Struct {
  @Uint16()
  external int wVk;

  @Uint16()
  external int wScan;

  @Uint32()
  external int dwFlags;

  @Uint32()
  external int time;

  @IntPtr()
  external int dwExtraInfo;
}

class HARDWAREINPUT extends Struct {
  @Uint32()
  external int uMsg;

  @Uint16()
  external int wParamL;

  @Uint16()
  external int wParamH;
}

class INPUT_UNION extends Union {
  external MOUSEINPUT mi;
  external KEYBDINPUT ki;
  external HARDWAREINPUT hi;
}

class INPUT extends Struct {
  @Uint32()
  external int type;

  external INPUT_UNION u;

  // Convenience getters
  MOUSEINPUT get mi => u.mi;
  KEYBDINPUT get ki => u.ki;
  HARDWAREINPUT get hi => u.hi;
}

// Helper classes
class Point {
  final int x;
  final int y;
  Point(this.x, this.y);
}

class Size {
  final int width;
  final int height;
  Size(this.width, this.height);
}