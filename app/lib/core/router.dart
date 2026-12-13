import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/change_password_screen.dart';
import '../features/auth/code_login_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/client/client_home.dart';
import '../features/client/client_order_screen.dart';
import '../features/client/client_trip_screen.dart';
import '../features/common/simple_screens.dart';
import '../features/common/notifications_screen.dart';
import '../features/driver/booking_screen.dart';
import '../features/driver/display_prefs.dart';
import '../features/driver/driver_home.dart';
import '../features/driver/onboarding_screen.dart';
import '../features/driver/order_screen.dart';
import '../features/driver/trip_screen.dart';
import '../features/public/tracking_page.dart';
import '../features/staff/admin_screen.dart';
import '../features/staff/analytics_screen.dart';
import '../features/staff/audit_screen.dart';
import '../features/staff/checkpoints_screen.dart';
import '../features/staff/clients_screen.dart';
import '../features/staff/dashboard_screen.dart';
import '../features/staff/deletions_screen.dart';
import '../features/staff/disputes_screen.dart';
import '../features/staff/driver_screen.dart';
import '../features/staff/drivers_screen.dart';
import '../features/staff/finance_screen.dart';
import '../features/staff/inbox_screen.dart';
import '../features/staff/monitoring_screen.dart';
import '../features/staff/order_form_screen.dart';
import '../features/staff/order_screen.dart';
import '../features/staff/orders_screen.dart';
import '../features/staff/staff_shell.dart';
import '../features/staff/trip_screen.dart';
import 'session.dart';
import 'supa.dart';

String homeFor(String role) => switch (role) {
  'driver' => '/driver',
  'client' => '/client',
  _ => '/staff',
};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(profileProvider, (_, _) => refresh.value++);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    errorBuilder: (_, _) => const NotFoundScreen(),
    redirect: (context, state) {
      final loc = state.matchedLocation;
      // T-6: the public tracking page opens for anyone, signed in or not.
      if (loc.startsWith('/t/')) return null;
      final session = sb.auth.currentSession;
      if (session == null) return loc.startsWith('/login') ? null : '/login';

      final profileAsync = ref.read(profileProvider);
      final profile = profileAsync.value;
      if (profile == null || profile.id != session.user.id) {
        if (profileAsync.hasError || (!profileAsync.isLoading && profile == null)) {
          return loc == '/login' ? null : '/login';
        }
        return loc == '/splash' ? null : '/splash';
      }
      if (profile.status == 'blocked') return loc == '/blocked' ? null : '/blocked';
      // A driver with the dispatcher's temporary password picks their own first.
      if (profile.mustChangePassword) return loc == '/password' ? null : '/password';

      final home = homeFor(profile.role);
      if (loc == '/splash' || loc.startsWith('/login') || loc == '/blocked' || loc == '/') return home;
      if (loc.startsWith('/driver') && profile.role != 'driver') return home;
      if (loc.startsWith('/client') && profile.role != 'client') return home;
      if (loc.startsWith('/staff') && !profile.isStaff) return home;
      if (loc.startsWith('/staff/admin') && !profile.isAdmin) return '/staff';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/login/code',
        builder: (_, s) => CodeLoginScreen(initialEmail: s.extra as String?),
      ),
      GoRoute(path: '/blocked', builder: (_, _) => const BlockedScreen()),
      GoRoute(path: '/password', builder: (_, _) => const ChangePasswordScreen()),
      GoRoute(path: '/notifications', builder: (_, _) => const NotificationsScreen()),
      GoRoute(
        path: '/t/:token',
        builder: (_, s) => PublicTrackingScreen(token: s.pathParameters['token']!),
      ),
      // ------------------------------------------------------------ driver
      GoRoute(
        path: '/driver',
        builder: (_, _) => const DriverDisplay(child: DriverHome()),
        routes: [
          // m10: registration (profile, truck, documents) keeps its own layout: no large text there.
          GoRoute(path: 'onboarding', builder: (_, _) => const DriverOnboardingScreen()),
          GoRoute(
            path: 'order/:id',
            builder: (_, s) => DriverDisplay(child: DriverOrderScreen(orderId: s.pathParameters['id']!)),
          ),
          GoRoute(
            path: 'booking/:id',
            builder: (_, s) => DriverDisplay(child: DriverBookingScreen(bookingId: s.pathParameters['id']!)),
          ),
          GoRoute(
            path: 'trip/:id',
            builder: (_, s) => DriverDisplay(child: DriverTripScreen(tripId: s.pathParameters['id']!)),
          ),
        ],
      ),
      // ------------------------------------------------------------ client
      GoRoute(
        path: '/client',
        builder: (_, _) => const ClientHome(),
        routes: [
          GoRoute(
            path: 'order/:id',
            builder: (_, s) => ClientOrderScreen(orderId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: 'trip/:id',
            builder: (_, s) => ClientTripScreen(tripId: s.pathParameters['id']!),
          ),
        ],
      ),
      // ------------------------------------------------------------ staff
      ShellRoute(
        builder: (context, state, child) => StaffShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/staff', builder: (_, _) => const StaffDashboardScreen()),
          GoRoute(path: '/staff/inbox', builder: (_, _) => const StaffInboxScreen()),
          GoRoute(path: '/staff/orders', builder: (_, _) => const StaffOrdersScreen()),
          GoRoute(
              path: '/staff/orders/new',
              builder: (_, s) => StaffOrderFormScreen(copyFrom: s.uri.queryParameters['copy'])),
          GoRoute(
            path: '/staff/orders/:id',
            builder: (_, s) => StaffOrderScreen(orderId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/staff/orders/:id/edit',
            builder: (_, s) => StaffOrderFormScreen(orderId: s.pathParameters['id']),
          ),
          GoRoute(
            path: '/staff/trips/:id',
            builder: (_, s) => StaffTripScreen(tripId: s.pathParameters['id']!),
          ),
          GoRoute(path: '/staff/drivers', builder: (_, _) => const StaffDriversScreen()),
          GoRoute(
            path: '/staff/drivers/:id',
            builder: (_, s) => StaffDriverScreen(driverId: s.pathParameters['id']!),
          ),
          GoRoute(path: '/staff/clients', builder: (_, _) => const StaffClientsScreen()),
          GoRoute(
            path: '/staff/monitoring',
            builder: (_, s) => StaffMonitoringScreen(byCheckpoint: s.uri.queryParameters['view'] == 'borders'),
          ),
          GoRoute(path: '/staff/disputes', builder: (_, _) => const StaffDisputesScreen()),
          GoRoute(path: '/staff/finance', builder: (_, _) => const StaffFinanceScreen()),
          GoRoute(path: '/staff/admin', builder: (_, _) => const StaffAdminScreen()),
          GoRoute(path: '/staff/admin/checkpoints', builder: (_, _) => const StaffCheckpointsScreen()),
          GoRoute(path: '/staff/analytics', builder: (_, _) => const StaffAnalyticsScreen()),
          GoRoute(path: '/staff/audit', builder: (_, _) => const StaffAuditScreen()),
          GoRoute(path: '/staff/deletions', builder: (_, _) => const StaffDeletionsScreen()),
        ],
      ),
    ],
  );
});

/// Where a notification should lead (deep link by role and params).
String? notificationTarget(String role, Map<String, dynamic> p) {
  String? s(String k) => p[k]?.toString();
  switch (role) {
    case 'driver':
      if (s('trip_id') != null) return '/driver/trip/${s('trip_id')}';
      if (s('booking_id') != null) return '/driver/booking/${s('booking_id')}';
      if (s('order_id') != null) return '/driver/order/${s('order_id')}';
      return '/driver';
    case 'client':
      if (s('trip_id') != null) return '/client/trip/${s('trip_id')}';
      if (s('order_id') != null) return '/client/order/${s('order_id')}';
      return '/client';
    default:
      if (s('trip_id') != null) return '/staff/trips/${s('trip_id')}';
      if (s('driver_id') != null) return '/staff/drivers/${s('driver_id')}';
      if (s('order_id') != null) return '/staff/orders/${s('order_id')}';
      if (s('user_id') != null) return '/staff/deletions';
      return '/staff';
  }
}
