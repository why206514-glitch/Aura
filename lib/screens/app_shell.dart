import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// 主壳：根据是否有 Profile 切换页面
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (state.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (!state.hasProfile) {
      return const ProfileScreen(isInitialSetup: true);
    }

    return const HomeScreen();
  }
}
