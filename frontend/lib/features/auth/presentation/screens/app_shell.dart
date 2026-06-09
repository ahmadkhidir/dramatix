/// App shell — persistent scaffold holding the bottom navigation bar.
///
/// Used as the builder for go_router's `StatefulShellRoute.indexedStack`.
/// The `navigationShell` manages tab switching with state preservation
/// (each branch's widget tree stays alive when switching tabs).
///
/// See docs/Dramatix/screens.md for the four-tab app shell layout.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:dramatix/core/theme/app_colors.dart';

/// The persistent shell containing the bottom navigation bar and the
/// body area that hosts the active tab's content.
class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => navigationShell.goBranch(
          index,
          // Navigate to the initial route of the branch when switching tabs.
          initialLocation: index == navigationShell.currentIndex,
        ),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.movie_outlined),
            activeIcon: Icon(Icons.movie),
            label: 'Stories',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_outline),
            activeIcon: Icon(Icons.people),
            label: 'Cast',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// A placeholder screen used for tabs not yet fully implemented.
class TabPlaceholderScreen extends StatelessWidget {
  final String title;
  const TabPlaceholderScreen({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction, size: 64, color: AppColors.sceneGray),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Coming in a future slice',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: AppColors.sceneGray),
            ),
          ],
        ),
      ),
    );
  }
}
