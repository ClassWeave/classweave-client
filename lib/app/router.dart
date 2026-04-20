import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/session/session_provider.dart';
import '../features/session/session_state.dart';
import '../ui/pairing/pairing_screen.dart';
import '../ui/phone/phone_shell.dart';
import '../ui/shared/design_tokens.dart';
import '../ui/shared/username_dialog.dart';
import '../ui/tablet/tablet_shell.dart';

/// Root widget that routes between username → pairing → main session view.
class AppRouter extends ConsumerWidget {
  const AppRouter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch state to trigger rebuilds on any state change
    final session = ref.watch(sessionProvider);
    final sessionNotifier = ref.read(sessionProvider.notifier);

    // 0. Still loading from SharedPreferences → show splash
    if (!sessionNotifier.isInitialized) {
      return const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    // 1. No username yet → show username entry
    if (sessionNotifier.username.isEmpty) {
      return UsernameScreen(
        onSubmit: (name) {
          sessionNotifier.setUsername(name);
        },
      );
    }

    // 2. Not connected / discovering → show pairing screen
    if (session.phase == SessionPhase.disconnected ||
        session.phase == SessionPhase.discovering ||
        session.phase == SessionPhase.connecting ||
        session.phase == SessionPhase.helloSent) {
      return const PairingScreen();
    }

    // 3. Active session → show phone or tablet layout
    final layout = getDeviceLayout(context);
    return switch (layout) {
      DeviceLayout.phone => const PhoneShell(),
      DeviceLayout.tablet => const TabletShell(),
    };
  }
}
