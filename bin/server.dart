// Windows Server Entry Point
// Run with: dart run bin/server.dart

import 'dart:io';
import 'package:args/args.dart';
import '../lib/server/server.dart';
import '../lib/server/windows_input.dart';

void main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('port', abbr: 'p', defaultsTo: '8080', help: 'Port to listen on')
    ..addOption('host', abbr: 'h', defaultsTo: '0.0.0.0', help: 'Host to bind to')
    ..addOption('token', abbr: 't', help: 'Authentication token (optional)')
    ..addFlag('no-auth', negatable: false, help: 'Disable authentication requirement')
    ..addFlag('verbose', abbr: 'v', negatable: false, help: 'Verbose logging')
    ..addFlag('help', abbr: '?', negatable: false, help: 'Show help');

  final results = parser.parse(args);

  if (results['help'] as bool) {
    print('Remote Control Server - Windows Input Simulator');
    print('');
    print('Usage: dart run bin/server.dart [options]');
    print('');
    print(parser.usage);
    return;
  }

  // Verify Windows
  if (!Platform.isWindows) {
    print('Error: This server only runs on Windows');
    exit(1);
  }

  final port = int.parse(results['port'] as String);
  final host = results['host'] as String;
  final token = results['token'] as String?;
  final requireAuth = !(results['no-auth'] as bool);
  final verbose = results['verbose'] as bool;

  print('╔══════════════════════════════════════════════════════════╗');
  print('║           Remote Control Server v1.0.0                   ║');
  print('║         Windows Keyboard/Mouse Simulator                 ║');
  print('╚══════════════════════════════════════════════════════════╝');
  print('');

  final server = RemoteControlServer();

  // Set up event logging
  server.events.listen((event) {
    final prefix = switch (event.type) {
      ServerEventType.error => '❌ ERROR',
      ServerEventType.warning => '⚠️  WARN',
      ServerEventType.clientConnected => '📱 CONNECT',
      ServerEventType.clientDisconnected => '📱 DISCONNECT',
      _ => 'ℹ️  INFO',
    };
    if (verbose || event.type != ServerEventType.warning) {
      print('[$prefix] ${event.message}');
      if (event.data != null && verbose) {
        print('         Data: ${event.data}');
      }
    }
  });

  // Handle shutdown signals
  ProcessSignal.sigint.watch().listen((_) => _shutdown(server));
  ProcessSignal.sigterm.watch().listen((_) => _shutdown(server));

  try {
    await server.start(
      port: port,
      host: host,
      authToken: token,
      requireAuth: requireAuth,
    );

    print('✅ Server ready for connections');
    print('   WebSocket: ws://$host:$port/ws');
    print('   Status:    http://$host:$port/');
    if (token != null) {
      print('   Auth Token: $token');
    }
    print('');
    print('Press Ctrl+C to stop');
  } catch (e) {
    print('❌ Failed to start server: $e');
    exit(1);
  }
}

Future<void> _shutdown(RemoteControlServer server) async {
  print('\n🛑 Shutting down...');
  await server.stop();
  print('✅ Server stopped');
  exit(0);
}