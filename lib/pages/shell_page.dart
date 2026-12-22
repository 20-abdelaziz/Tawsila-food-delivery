import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/voice_assistant.dart';
import 'account_page.dart';
import 'chatbot_page.dart';
import 'favorites_page.dart';
import 'home_page.dart';
import 'orders_page.dart';

/// Customer app shell: bottom navigation on phones, side rail on wide screens.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  static void switchTab(BuildContext context, int index) =>
      context.findAncestorStateOfType<_ShellPageState>()?.select(index);

  static _ShellPageState? _active;

  /// Switches tab from anywhere (used by the voice assistant).
  static void goTo(int index) => _active?.select(index);

  /// Index of the visible tab (0 Home, 1 Assistant, 2 Favorites, 3 Orders, 4 Account).
  static int get currentTab => _active?._index ?? 0;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _index = 0;

  static const _dest = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.smart_toy_outlined, Icons.smart_toy_rounded, 'Assistant'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favorites'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
  ];

  void select(int i) => setState(() => _index = i);

  @override
  void initState() {
    super.initState();
    ShellPage._active = this;
  }

  @override
  void dispose() {
    if (ShellPage._active == this) ShellPage._active = null;
    super.dispose();
  }

  // The chatbot tab has its own input bar (and a mic in its app bar).
  Widget? get _voiceFab => _index == 1 ? null : const VoiceFab();

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pages = [
      const HomePage(),
      const ChatbotPage(embedded: true),
      const FavoritesPage(),
      const OrdersPage(),
      const AccountPage(),
    ];
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(a), child: child),
      ),
      child: KeyedSubtree(key: ValueKey(_index), child: pages[_index]),
    );

    if (wide) {
      return Scaffold(
        floatingActionButton: _voiceFab,
        body: Row(children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: select,
            labelType: NavigationRailLabelType.all,
            leading: const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: AppLogo(size: 44)),
            destinations: [
              for (final d in _dest)
                NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }

    return Scaffold(
      body: body,
      floatingActionButton: _voiceFab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: select,
        height: 68,
        backgroundColor: AppColors.surface,
        destinations: [
          for (final d in _dest) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    );
  }
}
