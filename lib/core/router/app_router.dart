import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../models/app_user.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/crop_doctor/domain/diagnosis_models.dart';
import '../../features/crop_doctor/presentation/crop_doctor_screen.dart';
import '../../features/crop_doctor/presentation/diagnosis_history_screen.dart';
import '../../features/crop_doctor/presentation/diagnosis_result_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/leafsight_splash_screen.dart';
import '../../features/weather_water/presentation/weather_water_screen.dart';
import '../../features/market/presentation/market_screen.dart';
import '../../features/assistant/presentation/kisan_assistant_screen.dart';
import '../../features/expert/presentation/expert_queue_screen.dart';
import '../../features/expert/presentation/expert_review_detail_screen.dart';
import '../../features/expert/presentation/expert_disease_kb_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/admin/presentation/admin_dashboard_screen.dart';
import '../../features/responsible_ai/presentation/responsible_ai_screen.dart';
import '../../features/farm/presentation/my_farm_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: _AuthRefresh(auth),
    redirect: (context, state) {
      final path = state.uri.path;
      final isSplash = path == '/splash';
      final isPublic = path == '/welcome' || path == '/login';
      final user = auth.isConfigured ? authUser(auth) : null;
      if (!auth.isConfigured) {
        return isPublic || isSplash ? null : '/login';
      }
      if (user == null && !isPublic && !isSplash) return '/login';
      if (user == null) return null;
      if (isSplash) return null;
      final roleHome = switch (user.role) {
        UserRole.farmer => '/farmer',
        UserRole.expert => '/expert',
        UserRole.admin => '/admin',
      };
      if (isPublic || path == '/home') return roleHome;
      if ((path == '/crop-doctor' ||
              path == '/diagnoses' ||
              path == '/diagnosis-result' ||
              path == '/weather-water' ||
              path == '/my-farm' ||
              path == '/assistant') &&
          user.role != UserRole.farmer) {
        return roleHome;
      }
      if ((path == '/expert/reviews' ||
              path == '/expert/disease-kb' ||
              path.startsWith('/expert-review/')) &&
          user.role != UserRole.expert) {
        return roleHome;
      }
      if (path == '/admin/dashboard' && user.role != UserRole.admin) {
        return roleHome;
      }
      if (path == '/market' && user.role == UserRole.expert) return roleHome;
      if (path == '/farmer' || path == '/expert' || path == '/admin') {
        return path == roleHome ? null : roleHome;
      }
      return null;
    },
    routes: [
      GoRoute(
          path: '/splash',
          builder: (context, state) => const LeafSightSplashScreen()),
      GoRoute(
          path: '/welcome',
          builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/farmer', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/expert', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/admin', builder: (context, state) => const HomeScreen()),
      GoRoute(
          path: '/crop-doctor',
          builder: (context, state) => const CropDoctorScreen()),
      GoRoute(
          path: '/diagnoses',
          builder: (context, state) => const DiagnosisHistoryScreen()),
      GoRoute(
          path: '/weather-water',
          builder: (context, state) => const WeatherWaterScreen()),
      GoRoute(
          path: '/my-farm', builder: (context, state) => const MyFarmScreen()),
      GoRoute(
          path: '/market', builder: (context, state) => const MarketScreen()),
      GoRoute(
          path: '/assistant',
          builder: (context, state) => const KisanAssistantScreen()),
      GoRoute(
          path: '/expert/reviews',
          builder: (context, state) => const ExpertQueueScreen()),
      GoRoute(
          path: '/expert/disease-kb',
          builder: (context, state) => const ExpertDiseaseKbScreen()),
      GoRoute(
          path: '/expert-review/:id',
          builder: (context, state) => ExpertReviewDetailScreen(
              diagnosisId: state.pathParameters['id']!)),
      GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationsScreen()),
      GoRoute(
          path: '/admin/dashboard',
          builder: (context, state) => const AdminDashboardScreen()),
      GoRoute(
          path: '/responsible-ai',
          builder: (context, state) => const ResponsibleAiScreen()),
      GoRoute(
        path: '/diagnosis-result',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is! DiagnosisRouteData) {
            return const DiagnosisHistoryScreen();
          }
          return DiagnosisResultScreen(
              result: extra.result, imageBytes: extra.imageBytes);
        },
      ),
    ],
  );
});

AppUser? authUser(AuthRepository auth) {
  // The repository emits the canonical profile role after authentication.
  final clientUser = auth.isConfigured ? auth.rawUser : null;
  if (clientUser == null) return null;
  return AppUser(
      id: clientUser.id,
      email: clientUser.email,
      name: clientUser.name,
      role: clientUser.role);
}

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(AuthRepository auth) {
    _subscription = auth.userChanges().listen((_) => notifyListeners());
  }
  late final dynamic _subscription;
  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
