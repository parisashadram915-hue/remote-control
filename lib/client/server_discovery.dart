// Server Discovery - mDNS/Bonjour discovery for local servers

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:multicast_dns/multicast_dns.dart';
import '../shared/protocol.dart';

class ServerDiscoveryDialog extends StatefulWidget {
  final Function(String address, int port) onServerFound;

  const ServerDiscoveryDialog({super.key, required this.onServerFound});

  @override
  State<ServerDiscoveryDialog> createState() => _ServerDiscoveryDialogState();
}

class _ServerDiscoveryDialogState extends State<ServerDiscoveryDialog> {
  final List<DiscoveredServer> _servers = [];
  bool _isScanning = false;
  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
      _servers.clear();
    });

    try {
      final MDnsClient client = MDnsClient();
      await client.start();

      // Query for our service type
      final serviceName = '_remotecontrol._tcp.local';
      final ptrRecords = await client.lookup<PtrRecordResourceRecord>(
        serviceName,
        type: ResourceRecordType.PTR,
      );

      for (final ptr in ptrRecords) {
        final srvRecords = await client.lookup<SrvRecordResourceRecord>(
          ptr.domainName,
          type: ResourceRecordType.SRV,
        );

        for (final srv in srvRecords) {
          final ipRecords = await client.lookup<IPAddressResourceRecord>(
            srv.target,
            type: ResourceRecordType.A,
          );

          for (final ip in ipRecords) {
            final server = DiscoveredServer(
              name: ptr.domainName.replaceAll('.$serviceName', ''),
              address: ip.ipAddress.address,
              port: srv.port,
            );
            if (!_servers.any((s) => s.address == server.address && s.port == server.port)) {
              setState(() => _servers.add(server));
            }
          }
        }
      }

      await client.stop();
    } catch (e) {
      debugPrint('Discovery error: $e');
    }

    setState(() => _isScanning = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.search),
          const SizedBox(width: 8),
          const Text('Discover Servers'),
          if (_isScanning) ...[
            const Spacer(),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: _servers.isEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 20),
                  Icon(
                    _isScanning ? Icons.wifi_find : Icons.wifi_off,
                    size: 48,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isScanning ? 'Scanning for servers...' : 'No servers found',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Make sure the Windows server is running and on the same network.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              )
            : ListView.separated(
                shrinkWrap: true,
                itemCount: _servers.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (context, index) {
                  final server = _servers[index];
                  return ListTile(
                    leading: const Icon(Icons.computer),
                    title: Text(server.name.isEmpty ? 'Remote Control Server' : server.name),
                    subtitle: Text('${server.address}:${server.port}'),
                    trailing: FilledButton(
                      onPressed: () => widget.onServerFound(server.address, server.port),
                      child: const Text('Connect'),
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (!_isScanning)
          TextButton(
            onPressed: _startScan,
            child: const Text('Rescan'),
          ),
      ],
    );
  }
}

class DiscoveredServer {
  final String name;
  final String address;
  final int port;

  DiscoveredServer({
    required this.name,
    required this.address,
    required this.port,
  });
}

// Server-side mDNS advertising (for Windows server)
class ServerAdvertiser {
  MDnsClient? _client;
  String? _serviceName;
  int? _port;
  String? _hostname;

  Future<void> start({
    required String serviceName,
    required int port,
    String? hostname,
  }) async {
    _serviceName = serviceName;
    _port = port;
    _hostname = hostname ?? 'remote-control.local';

    _client = MDnsClient();
    await _client!.start();

    // Advertise the service
    await _client!.advertise(
      ServiceRecord(
        name: '$_serviceName._remotecontrol._tcp.local',
        port: _port!,
        target: _hostname!,
        type: '_remotecontrol._tcp.local',
        txtRecord: {
          'version': '1.0.0',
          'platform': 'windows',
          'auth': 'optional',
        },
      ),
    );

    // Also advertise HTTP service for status page
    await _client!.advertise(
      ServiceRecord(
        name: '$_serviceName._http._tcp.local',
        port: _port!,
        target: _hostname!,
        type: '_http._tcp.local',
        txtRecord: {
          'path': '/',
        },
      ),
    );
  }

  Future<void> stop() async {
    await _client?.stop();
    _client = null;
  }
}