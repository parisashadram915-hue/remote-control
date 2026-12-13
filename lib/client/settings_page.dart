// Settings Page - Configure server connection, authentication, and preferences

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'client.dart';
import 'server_discovery.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectionManager>(
      builder: (context, connection, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
            centerTitle: true,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Server Connection Section
              _buildSectionHeader(context, 'Server Connection'),
              _buildServerConfig(connection),
              const SizedBox(height: 24),

              // Authentication Section
              _buildSectionHeader(context, 'Authentication'),
              _buildAuthConfig(connection),
              const SizedBox(height: 24),

              // Server Discovery
              _buildSectionHeader(context, 'Auto Discovery'),
              _buildDiscoverySection(connection, context),
              const SizedBox(height: 24),

              // Preferences
              _buildSectionHeader(context, 'Preferences'),
              _buildPreferences(connection),
              const SizedBox(height: 24),

              // Advanced
              _buildSectionHeader(context, 'Advanced'),
              _buildAdvanced(connection),
              const SizedBox(height: 24),

              // About
              _buildSectionHeader(context, 'About'),
              _buildAbout(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildServerConfig(ConnectionManager connection) {
    final addressController = TextEditingController(text: connection.serverAddress);
    final portController = TextEditingController(text: connection.serverPort.toString());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextFormField(
              controller: addressController,
              decoration: const InputDecoration(
                labelText: 'Server Address',
                hintText: '192.168.1.100 or myserver.local',
                prefixIcon: Icon(Icons.computer),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: portController,
              decoration: const InputDecoration(
                labelText: 'Port',
                hintText: '8080',
                prefixIcon: Icon(Icons.settings_ethernet),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.cancel),
                    label: const Text('Disconnect'),
                    onPressed: connection.isConnected ? connection.disconnect : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.save),
                    label: const Text('Save & Connect'),
                    onPressed: () async {
                      final port = int.tryParse(portController.text) ?? 8080;
                      await connection.saveSettings(
                        address: addressController.text.trim(),
                        port: port,
                      );
                      if (connection.state != ConnectionState.connected) {
                        connection.connect();
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthConfig(ConnectionManager connection) {
    final tokenController = TextEditingController(text: connection._authToken ?? '');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: const Text('Require Authentication'),
              subtitle: const Text('Enable token-based authentication'),
              value: connection._requireAuth,
              onChanged: (value) {
                // This would need a setter in ConnectionManager
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: tokenController,
              decoration: const InputDecoration(
                labelText: 'Auth Token',
                hintText: 'Enter shared secret token',
                prefixIcon: Icon(Icons.lock),
                border: OutlineInputBorder(),
              ),
              obscureText: true,
            ),
            const SizedBox(height: 8),
            Text(
              'Leave empty to disable authentication. Token must match server config.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.save),
              label: const Text('Save Token'),
              onPressed: () async {
                await connection.saveSettings(
                  address: connection.serverAddress,
                  port: connection.serverPort,
                  token: tokenController.text.trim().isEmpty ? null : tokenController.text.trim(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscoverySection(ConnectionManager connection, BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Scan for Servers'),
              subtitle: const Text('Automatically find servers on local network'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showDiscoveryDialog(context, connection),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Scan QR Code'),
              subtitle: const Text('Scan QR code from server to auto-configure'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showQRScanner(context, connection),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferences(ConnectionManager connection) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Haptic Feedback'),
              subtitle: const Text('Vibrate on key press and clicks'),
              value: true, // Would come from SharedPreferences
              onChanged: (v) {},
            ),
            SwitchListTile(
              title: const Text('Sound Effects'),
              subtitle: const Text('Play click sounds'),
              value: false,
              onChanged: (v) {},
            ),
            SwitchListTile(
              title: const Text('Keep Screen On'),
              subtitle: const Text('Prevent screen timeout while connected'),
              value: true,
              onChanged: (v) {},
            ),
            SwitchListTile(
              title: const Text('Auto Reconnect'),
              subtitle: const Text('Automatically reconnect on app launch'),
              value: true,
              onChanged: (v) {},
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvanced(ConnectionManager connection) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.developer_mode),
              title: const Text('Debug Logging'),
              subtitle: const Text('Enable verbose connection logging'),
              trailing: Switch(value: false, onChanged: (v) {}),
            ),
            ListTile(
              leading: const Icon(Icons.speed),
              title: const Text('Connection Timeout'),
              subtitle: const Text('5 seconds'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {},
            ),
            ListTile(
              leading: const Icon(Icons.clear_all),
              title: const Text('Clear All Data'),
              subtitle: const Text('Reset settings and cached data'),
              textColor: Colors.red,
              iconColor: Colors.red,
              onTap: () => _showClearDataDialog(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAbout(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Version'),
              subtitle: const Text('1.0.0'),
            ),
            ListTile(
              leading: const Icon(Icons.code),
              title: const Text('Open Source'),
              subtitle: const Text('View on GitHub'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => launchUrl(Uri.parse('https://github.com/yourusername/remote-control')),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Help & Documentation'),
              subtitle: const Text('Setup guide and troubleshooting'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => launchUrl(Uri.parse('https://github.com/yourusername/remote-control/wiki')),
            ),
            ListTile(
              leading: const Icon(Icons.bug_report),
              title: const Text('Report Issue'),
              subtitle: const Text('Found a bug? Let us know'),
              trailing: const Icon(Icons.open_in_new),
              onTap: () => launchUrl(Uri.parse('https://github.com/yourusername/remote-control/issues')),
            ),
          ],
        ),
      ),
    );
  }

  void _showDiscoveryDialog(BuildContext context, ConnectionManager connection) {
    showDialog(
      context: context,
      builder: (context) => ServerDiscoveryDialog(
        onServerFound: (address, port) {
          Navigator.pop(context);
          connection.saveSettings(address: address, port: port);
          connection.connect();
        },
      ),
    );
  }

  void _showQRScanner(BuildContext context, ConnectionManager connection) {
    // Would use mobile_scanner package
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('QR Scanner coming soon')),
    );
  }

  void _showClearDataDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Data?'),
        content: const Text('This will reset all settings and disconnect from the server.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              // Clear SharedPreferences
              Navigator.pop(context);
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}