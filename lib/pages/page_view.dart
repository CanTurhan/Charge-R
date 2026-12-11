import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import 'stations_view.dart';
import 'calculate_view.dart';
import 'route_planner_view.dart';
import 'profile_view.dart';
import '../theme/colors.dart';

class AppPageView extends StatefulWidget {
  const AppPageView({super.key});

  @override
  State<AppPageView> createState() => _AppPageViewState();
}

class _AppPageViewState extends State<AppPageView> {
  final PageController _controller = PageController();
  int _index = 0;

  // Stations, range calculator, route planner, and vehicle profile.
  void _select(int index) {
    setState(() => _index = index);
    _controller.jumpToPage(index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const StationsView(),
          const CalculateView(),
          RoutePlannerView(onOpenProfile: () => _select(3)),
          const ProfileView(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.accent,
        unselectedItemColor: Colors.white70,
        currentIndex: _index,
        onTap: _select,
        items: [
          BottomNavigationBarItem(
            icon: Icon(Icons.ev_station_outlined),
            label: context.t("Stations"),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bolt_rounded),
            label: context.t("Calculate"),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.route_rounded),
            label: context.t("Route"),
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            label: context.t("Profile"),
          ),
        ],
      ),
    );
  }
}
