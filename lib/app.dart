import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'services/bluetooth_printer_service.dart';
import 'ui/core/app_shell.dart';
import 'ui/core/app_state.dart';

class NotaPetaniApp extends StatelessWidget {
  const NotaPetaniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AppState()..init(),
        ),
        ChangeNotifierProvider(
          create: (_) => BluetoothPrinterService(),
        ),
      ],
      child: MaterialApp(
        title: 'Nota Petani',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const AppShell(),
      ),
    );
  }
}
