// Keyboard Page - Virtual keyboard for text input and special keys

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'client.dart';

class KeyboardPage extends StatelessWidget {
  const KeyboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectionManager>(
      builder: (context, connection, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Keyboard'),
            centerTitle: true,
            actions: [
              ConnectionStatusIndicator(connection: connection),
              const SizedBox(width: 16),
            ],
          ),
          body: connection.isConnected
              ? const _KeyboardView()
              : _DisconnectedView(onConnect: connection.connect),
        );
      },
    );
  }
}

class _KeyboardView extends StatefulWidget {
  const _KeyboardView();

  @override
  State<_KeyboardView> createState() => _KeyboardViewState();
}

class _KeyboardViewState extends State<_KeyboardView> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _showSpecialKeys = true;
  bool _capsLock = false;
  bool _shiftPressed = false;
  bool _ctrlPressed = false;
  bool _altPressed = false;
  bool _metaPressed = false;

  // Modifier key state
  final Set<SpecialKey> _activeModifiers = {};

  @override
  void initState() {
    super.initState();
    // Request focus to show keyboard
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connection = context.read<ConnectionManager>();
    final theme = Theme.of(context);

    return Column(
      children: [
        // Text input field (shows what you're typing)
        Container(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _textController,
            focusNode: _focusNode,
            decoration: InputDecoration(
              hintText: 'Type here to send text to computer...',
              prefixIcon: const Icon(Icons.keyboard),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
            ),
            onChanged: (text) {
              // Send text as you type
              if (text.isNotEmpty) {
                connection.sendText(text);
                _textController.clear();
              }
            },
            onEditingComplete: () {
              connection.sendKeyPress('enter');
            },
            textInputAction: TextInputAction.send,
          ),
        ),

        // Modifier keys row
        _buildModifierRow(theme),

        // Special keys toggle
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text('Special Keys', style: theme.textTheme.labelLarge),
              const Spacer(),
              Switch(
                value: _showSpecialKeys,
                onChanged: (v) => setState(() => _showSpecialKeys = v),
              ),
            ],
          ),
        ),

        // Special keys grid
        if (_showSpecialKeys)
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildKeyRow([
                    _SpecialKeyButton(
                      key: SpecialKey.escape,
                      label: 'Esc',
                      isActive: _activeModifiers.contains(SpecialKey.escape),
                      onTap: () => _handleSpecialKey(SpecialKey.escape),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f1,
                      label: 'F1',
                      onTap: () => _handleSpecialKey(SpecialKey.f1),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f2,
                      label: 'F2',
                      onTap: () => _handleSpecialKey(SpecialKey.f2),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f3,
                      label: 'F3',
                      onTap: () => _handleSpecialKey(SpecialKey.f3),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f4,
                      label: 'F4',
                      onTap: () => _handleSpecialKey(SpecialKey.f4),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f5,
                      label: 'F5',
                      onTap: () => _handleSpecialKey(SpecialKey.f5),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f6,
                      label: 'F6',
                      onTap: () => _handleSpecialKey(SpecialKey.f6),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f7,
                      label: 'F7',
                      onTap: () => _handleSpecialKey(SpecialKey.f7),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f8,
                      label: 'F8',
                      onTap: () => _handleSpecialKey(SpecialKey.f8),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f9,
                      label: 'F9',
                      onTap: () => _handleSpecialKey(SpecialKey.f9),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f10,
                      label: 'F10',
                      onTap: () => _handleSpecialKey(SpecialKey.f10),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f11,
                      label: 'F11',
                      onTap: () => _handleSpecialKey(SpecialKey.f11),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.f12,
                      label: 'F12',
                      onTap: () => _handleSpecialKey(SpecialKey.f12),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _buildKeyRow([
                    _SpecialKeyButton(
                      key: SpecialKey.tab,
                      label: 'Tab',
                      wide: true,
                      onTap: () => _handleSpecialKey(SpecialKey.tab),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.backspace,
                      label: '⌫',
                      wide: true,
                      onTap: () => _handleSpecialKey(SpecialKey.backspace),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.enter,
                      label: 'Enter',
                      wide: true,
                      onTap: () => _handleSpecialKey(SpecialKey.enter),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _buildKeyRow([
                    _ModifierKeyButton(
                      key: SpecialKey.ctrl,
                      label: 'Ctrl',
                      isPressed: _ctrlPressed,
                      onPressed: () => _toggleModifier(SpecialKey.ctrl),
                    ),
                    _ModifierKeyButton(
                      key: SpecialKey.alt,
                      label: 'Alt',
                      isPressed: _altPressed,
                      onPressed: () => _toggleModifier(SpecialKey.alt),
                    ),
                    _ModifierKeyButton(
                      key: SpecialKey.shift,
                      label: 'Shift',
                      isPressed: _shiftPressed,
                      onPressed: () => _toggleModifier(SpecialKey.shift),
                    ),
                    _ModifierKeyButton(
                      key: SpecialKey.meta,
                      label: 'Win/Cmd',
                      isPressed: _metaPressed,
                      onPressed: () => _toggleModifier(SpecialKey.meta),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.space,
                      label: 'Space',
                      wide: true,
                      extraWide: true,
                      onTap: () => _handleSpecialKey(SpecialKey.space),
                    ),
                    _ModifierKeyButton(
                      key: SpecialKey.alt,
                      label: 'Alt',
                      isPressed: _altPressed,
                      onPressed: () => _toggleModifier(SpecialKey.alt),
                    ),
                    _ModifierKeyButton(
                      key: SpecialKey.ctrl,
                      label: 'Ctrl',
                      isPressed: _ctrlPressed,
                      onPressed: () => _toggleModifier(SpecialKey.ctrl),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _buildKeyRow([
                    _SpecialKeyButton(
                      key: SpecialKey.up,
                      label: '▲',
                      onTap: () => _handleSpecialKey(SpecialKey.up),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.left,
                      label: '◀',
                      onTap: () => _handleSpecialKey(SpecialKey.left),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.down,
                      label: '▼',
                      onTap: () => _handleSpecialKey(SpecialKey.down),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.right,
                      label: '▶',
                      onTap: () => _handleSpecialKey(SpecialKey.right),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.home,
                      label: 'Home',
                      onTap: () => _handleSpecialKey(SpecialKey.home),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.end,
                      label: 'End',
                      onTap: () => _handleSpecialKey(SpecialKey.end),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.pageUp,
                      label: 'PgUp',
                      onTap: () => _handleSpecialKey(SpecialKey.pageUp),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.pageDown,
                      label: 'PgDn',
                      onTap: () => _handleSpecialKey(SpecialKey.pageDown),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.insert,
                      label: 'Ins',
                      onTap: () => _handleSpecialKey(SpecialKey.insert),
                    ),
                    _SpecialKeyButton(
                      key: SpecialKey.delete,
                      label: 'Del',
                      onTap: () => _handleSpecialKey(SpecialKey.delete),
                    ),
                  ]),
                ],
              ),
            ),
          ),

        // Quick shortcuts
        _buildQuickShortcuts(connection, theme),
      ],
    );
  }

  Widget _buildModifierRow(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _ModifierChip(
            label: 'Ctrl',
            isActive: _ctrlPressed,
            onTap: () => _toggleModifier(SpecialKey.ctrl),
            color: Colors.blue,
          ),
          _ModifierChip(
            label: 'Alt',
            isActive: _altPressed,
            onTap: () => _toggleModifier(SpecialKey.alt),
            color: Colors.green,
          ),
          _ModifierChip(
            label: 'Shift',
            isActive: _shiftPressed,
            onTap: () => _toggleModifier(SpecialKey.shift),
            color: Colors.orange,
          ),
          _ModifierChip(
            label: 'Win/Cmd',
            isActive: _metaPressed,
            onTap: () => _toggleModifier(SpecialKey.meta),
            color: Colors.purple,
          ),
          _ModifierChip(
            label: 'Caps',
            isActive: _capsLock,
            onTap: () => _toggleCapsLock(),
            color: Colors.red,
          ),
        ],
      ),
    );
  }

  Widget _buildKeyRow(List<Widget> keys) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys.map((k) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: k))).toList(),
    );
  }

  Widget _buildQuickShortcuts(ConnectionManager connection, ThemeData theme) {
    final shortcuts = [
      ('Copy', [SpecialKey.ctrl], 'c'),
      ('Paste', [SpecialKey.ctrl], 'v'),
      ('Cut', [SpecialKey.ctrl], 'x'),
      ('Select All', [SpecialKey.ctrl], 'a'),
      ('Undo', [SpecialKey.ctrl], 'z'),
      ('Redo', [SpecialKey.ctrl, SpecialKey.shift], 'z'),
      ('Save', [SpecialKey.ctrl], 's'),
      ('New Tab', [SpecialKey.ctrl], 't'),
      ('Close Tab', [SpecialKey.ctrl], 'w'),
      ('Switch App', [SpecialKey.alt], 'tab'),
      ('Task Manager', [SpecialKey.ctrl, SpecialKey.shift], 'escape'),
      ('Run', [SpecialKey.meta], 'r'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick Shortcuts', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: shortcuts.map((s) {
              final (label, modifiers, key) = s;
              return ActionChip(
                label: Text(label),
                onPressed: () => _sendShortcut(connection, modifiers, key),
                backgroundColor: theme.colorScheme.primaryContainer,
                labelStyle: TextStyle(color: theme.colorScheme.onPrimaryContainer),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _handleSpecialKey(SpecialKey key) {
    final connection = context.read<ConnectionManager>();
    connection.sendKeyPress(key.name);
    _clearMomentaryModifiers();
  }

  void _toggleModifier(SpecialKey key) {
    setState(() {
      switch (key) {
        case SpecialKey.ctrl:
          _ctrlPressed = !_ctrlPressed;
          break;
        case SpecialKey.alt:
          _altPressed = !_altPressed;
          break;
        case SpecialKey.shift:
          _shiftPressed = !_shiftPressed;
          break;
        case SpecialKey.meta:
          _metaPressed = !_metaPressed;
          break;
        default:
          return;
      }

      if (_isModifierPressed(key)) {
        _activeModifiers.add(key);
      } else {
        _activeModifiers.remove(key);
      }
    });

    final connection = context.read<ConnectionManager>();
    connection.sendSpecialKey(key, _isModifierPressed(key));
  }

  void _toggleCapsLock() {
    setState(() => _capsLock = !_capsLock);
    final connection = context.read<ConnectionManager>();
    connection.sendKeyPress('capslock');
  }

  void _clearMomentaryModifiers() {
    // Only clear non-locked modifiers
    if (!_shiftPressed) _activeModifiers.remove(SpecialKey.shift);
    // Ctrl, Alt, Meta stay until explicitly toggled
  }

  bool _isModifierPressed(SpecialKey key) {
    switch (key) {
      case SpecialKey.ctrl:
        return _ctrlPressed;
      case SpecialKey.alt:
        return _altPressed;
      case SpecialKey.shift:
        return _shiftPressed;
      case SpecialKey.meta:
        return _metaPressed;
      default:
        return false;
    }
  }

  void _sendShortcut(ConnectionManager connection, List<SpecialKey> modifiers, String key) {
    connection.sendKeyPress(key, modifiers: modifiers);
  }
}

class _SpecialKeyButton extends StatelessWidget {
  final SpecialKey key;
  final String label;
  final bool isActive;
  final bool wide;
  final bool extraWide;
  final VoidCallback onTap;

  const _SpecialKeyButton({
    required this.key,
    required this.label,
    this.isActive = false,
    this.wide = false,
    this.extraWide = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        double width;
        if (extraWide) {
          width = constraints.maxWidth * 1.5;
        } else if (wide) {
          width = constraints.maxWidth * 1.2;
        } else {
          width = constraints.maxWidth;
        }

        return SizedBox(
          width: width,
          child: Material(
            color: isActive
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isActive
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ModifierKeyButton extends StatelessWidget {
  final SpecialKey key;
  final String label;
  final bool isPressed;
  final VoidCallback onPressed;

  const _ModifierKeyButton({
    required this.key,
    required this.label,
    required this.isPressed,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: Material(
        color: isPressed
            ? theme.colorScheme.primary
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 48,
            alignment: Alignment.center,
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: isPressed
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurface,
                fontWeight: isPressed ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModifierChip extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final Color color;

  const _ModifierChip({
    required this.label,
    required this.isActive,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FilterChip(
      label: Text(label),
      selected: isActive,
      onSelected: (_) => onTap(),
      selectedColor: color.withOpacity(0.3),
      checkmarkColor: color,
      labelStyle: TextStyle(
        color: isActive ? color : theme.colorScheme.onSurfaceVariant,
        fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
      ),
      side: BorderSide(color: color.withOpacity(0.5)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}

class _DisconnectedView extends StatelessWidget {
  final VoidCallback onConnect;

  const _DisconnectedView({required this.onConnect});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.keyboard_off,
              size: 80,
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
            ),
            const SizedBox(height: 24),
            Text('Not Connected', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Configure your server in Settings,\nthen tap to connect.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              icon: const Icon(Icons.link),
              label: const Text('Connect'),
              onPressed: onConnect,
            ),
          ],
        ),
      ),
    );
  }
}

class ConnectionStatusIndicator extends StatelessWidget {
  final ConnectionManager connection;

  const ConnectionStatusIndicator({super.key, required this.connection});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color color;
    IconData icon;

    switch (connection.state) {
      case ConnectionState.connected:
        color = Colors.green;
        icon = Icons.wifi;
        break;
      case ConnectionState.connecting:
        color = Colors.orange;
        icon = Icons.wifi_find;
        break;
      case ConnectionState.error:
        color = Colors.red;
        icon = Icons.wifi_off;
        break;
      case ConnectionState.disconnected:
        color = theme.colorScheme.onSurfaceVariant;
        icon = Icons.wifi_off;
        break;
    }

    return Icon(icon, color: color, size: 20);
  }
}