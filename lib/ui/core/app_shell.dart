import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/nota/buat_nota_screen.dart';
import '../features/pengaturan/pengaturan_screen.dart';
import '../features/rekap/rekap_screen.dart';
import '../features/tentang/tentang_aplikasi_screen.dart';
import 'app_state.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _screens = <Widget>[
    BuatNotaScreen(),
    RekapScreen(),
    PengaturanScreen(),
    TentangAplikasiScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();

    if (appState.loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: appState.tabIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: appState.tabIndex,
        onDestinationSelected: appState.setTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Buat Nota',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'Rekap',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: 'Toko & Backup',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Tentang',
          ),
        ],
      ),
    );
  }
}
