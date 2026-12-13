// Main entry point for Flutter iOS/Android app

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'client/client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => ConnectionManager(),
      child: const RemoteControlApp(),
    ),
  );
}