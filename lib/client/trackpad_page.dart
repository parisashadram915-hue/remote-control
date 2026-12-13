// Trackpad Page - Virtual trackpad for mouse control

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'client.dart';

class TrackpadPage extends StatelessWidget {
  const TrackpadPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectionManager>(
      builder: (context, connection, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Trackpad'),
            centerTitle: true,
            actions: [
              ConnectionStatusIndicator(connection: connection),
              const SizedBox(width: 16),
            ],
          ),
          body: connection.isConnected
              ? const _TrackpadView()
              : _DisconnectedView(onConnect: connection.connect),
        );
      },
    );
  }
}

class _TrackpadView extends StatefulWidget {
  const _TrackpadView();

  @override
  State<_TrackpadView> createState() => _TrackpadViewState();
}

class _TrackpadViewState extends State<_TrackpadView> {
  // Trackpad state
  Offset? _lastPosition;
  bool _isDragging = false;
  MouseButton _dragButton = MouseButton.left;
  double _scrollAccumulator = 0;

  // Settings
  double _sensitivity = 1.0;
  bool _tapToClick = true;
  bool _twoFingerScroll = true;
  bool _threeFingerDrag = false;

  @override
  Widget build(BuildContext context) {
    final connection = context.watch<ConnectionManager>();
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;

    // Trackpad area - use most of the screen
    final trackpadSize = Size(
      size.width * 0.95,
      size.height * 0.75,
    );

    return SafeArea(
      child: Column(
        children: [
          // Status bar
          _buildStatusBar(connection, theme),

          // Trackpad area
          Expanded(
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: _handlePanStart,
                onPanUpdate: _handlePanUpdate,
                onPanEnd: _handlePanEnd,
                onTapDown: _tapToClick ? _handleTapDown : null,
                onTapUp: _tapToClick ? _handleTapUp : null,
                onTap: _tapToClick ? _handleTap : null,
                onDoubleTap: _tapToClick ? _handleDoubleTap : null,
                onLongPress: _handleLongPress,
                onScaleStart: _twoFingerScroll ? _handleScaleStart : null,
                onScaleUpdate: _twoFingerScroll ? _handleScaleUpdate : null,
                onScaleEnd: _twoFingerScroll ? _handleScaleEnd : null,
                child: Container(
                  width: trackpadSize.width,
                  height: trackpadSize.height,
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.shadow.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Center indicator
                      Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.3),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      // Drag indicator
                      if (_isDragging)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Dragging...',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                      // Position indicator
                      if (_lastPosition != null)
                        Positioned(
                          top: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.inverseSurface.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '(${_lastPosition!.dx.toInt()}, ${_lastPosition!.dy.toInt()})',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onInverseSurface,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Control buttons
          _buildControlButtons(connection, theme),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildStatusBar(ConnectionManager connection, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            Icons.computer,
            size: 16,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              connection.serverName.isEmpty
                  ? '${connection.serverAddress}:${connection.serverPort}'
                  : '${connection.serverName} (${connection.serverAddress}:${connection.serverPort})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '${connection.screenWidth} × ${connection.screenHeight}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButtons(ConnectionManager connection, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Left click
          _ControlButton(
            icon: Icons.mouse_outlined,
            label: 'Left',
            onTap: () => connection.sendMouseClick(MouseButton.left, 0, 0),
            onLongPress: () => _startDrag(MouseButton.left),
          ),
          // Right click
          _ControlButton(
            icon: Icons.mouse_outlined,
            label: 'Right',
            color: theme.colorScheme.secondary,
            onTap: () => connection.sendMouseClick(MouseButton.right, 0, 0),
          ),
          // Middle click
          _ControlButton(
            icon: Icons.more_horiz,
            label: 'Middle',
            onTap: () => connection.sendMouseClick(MouseButton.middle, 0, 0),
          ),
          // Scroll indicator
          _ControlButton(
            icon: Icons.swipe_up_down,
            label: 'Scroll',
            onTap: null,
          ),
        ],
      ),
    );
  }

  // ============ Gesture Handlers ============

  void _handlePanStart(DragStartDetails details) {
    final connection = context.read<ConnectionManager>();
    _lastPosition = details.localPosition;
    _isDragging = false;

    // Convert to screen coordinates
    final screenX = (_lastPosition!.dx / context.size!.width) * connection.screenWidth;
    final screenY = (_lastPosition!.dy / context.size!.height) * connection.screenHeight;

    connection.sendMouseMove(screenX, screenY);
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    final connection = context.read<ConnectionManager>();
    _lastPosition = details.localPosition;

    final screenX = (_lastPosition!.dx / context.size!.width) * connection.screenWidth;
    final screenY = (_lastPosition!.dy / context.size!.height) * connection.screenHeight;

    connection.sendMouseMove(screenX, screenY);
  }

  void _handlePanEnd(DragEndDetails details) {
    if (_isDragging) {
      final connection = context.read<ConnectionManager>();
      connection.sendMouseUp(_dragButton);
      _isDragging = false;
    }
    _lastPosition = null;
  }

  void _handleTapDown(TapDownDetails details) {
    _lastPosition = details.localPosition;
  }

  void _handleTapUp(TapUpDetails details) {
    final connection = context.read<ConnectionManager>();
    final screenX = (_lastPosition!.dx / context.size!.width) * connection.screenWidth;
    final screenY = (_lastPosition!.dy / context.size!.height) * connection.screenHeight;
    connection.sendMouseMove(screenX, screenY);
  }

  void _handleTap() {
    final connection = context.read<ConnectionManager>();
    connection.sendMouseClick(MouseButton.left, 0, 0);
  }

  void _handleDoubleTap() {
    final connection = context.read<ConnectionManager>();
    connection.sendMouseClick(MouseButton.left, 0, 0, clickCount: 2);
  }

  void _handleLongPress() {
    _startDrag(MouseButton.left);
  }

  void _startDrag(MouseButton button) {
    final connection = context.read<ConnectionManager>();
    if (_lastPosition != null) {
      final screenX = (_lastPosition!.dx / context.size!.width) * connection.screenWidth;
      final screenY = (_lastPosition!.dy / context.size!.height) * connection.screenHeight;
      connection.sendMouseMove(screenX, screenY);
    }
    connection.sendMouseDown(button);
    _isDragging = true;
    _dragButton = button;
    setState(() {});
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _scrollAccumulator = 0;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    final connection = context.read<ConnectionManager>();

    // Two finger scroll - vertical
    final scrollDelta = details.focalPointDelta.dy * -0.5;
    _scrollAccumulator += scrollDelta;

    if (_scrollAccumulator.abs() > 1.0) {
      final delta = _scrollAccumulator.round();
      connection.sendMouseScroll(0, delta);
      _scrollAccumulator -= delta;
    }

    // Horizontal scroll from scale
    if ((details.scale - 1.0).abs() > 0.01) {
      final hDelta = (details.scale - 1.0) * 100;
      connection.sendMouseScroll(hDelta.round(), 0);
    }
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    _scrollAccumulator = 0;
  }
}

class _ControlButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _ControlButton({
    required this.icon,
    required this.label,
    this.color,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final btnColor = color ?? theme.colorScheme.primary;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: btnColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: btnColor.withOpacity(0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: btnColor, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: btnColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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
              Icons.desktop_access_disabled,
              size: 80,
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
            ).animate().fadeIn(duration: 600.ms).scale(),
            const SizedBox(height: 24),
            Text(
              'Not Connected',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2),
            const SizedBox(height: 8),
            Text(
              'Configure your server in Settings,\nthen tap to connect.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.2),
            const SizedBox(height: 32),
            FilledButton.icon(
              icon: const Icon(Icons.link),
              label: const Text('Connect'),
              onPressed: onConnect,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
            ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.3),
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

    return Icon(
      icon,
      color: color,
      size: 20,
    ).animate(
      target: connection.state == ConnectionState.connecting ? 1 : 0,
    ).shake(duration: 1.seconds);
  }
}