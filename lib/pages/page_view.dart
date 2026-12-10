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

  // 🔴 SIRA: Stations, Calculate, Questions, Profile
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
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.ev_station),
            label: "Stations",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.bolt), label: "Calculate"),
          BottomNavigationBarItem(
            icon: Icon(Icons.help_outline),
            label: "Route",
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
        ],
      ),
    );
  }
}
