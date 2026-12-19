import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/auth_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../../notifications/presentation/notification_bell.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(currentUserProvider);
    if (userState.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final user = userState.valueOrNull;
    if (user == null) {
      return Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('auth.network_error'.tr()),
            TextButton(
              onPressed: () => ref.invalidate(currentUserProvider),
              child: Text('common.retry'.tr()),
            ),
          ]),
        ),
      );
    }
    final role = user.role;
    return Scaffold(
      appBar: ScreenAppBar(
        title: const Row(children: [
          Icon(Icons.eco_rounded, color: Colors.white),
          SizedBox(width: 8),
          Expanded(
              child: Text('LeafSight',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800)))
        ]),
        actions: [
          const NotificationBell(),
          AppBarLocaleActions(speechText: 'LeafSight. ${'home.tools'.tr()}'),
          PopupMenuButton<String>(
            tooltip: 'common.more'.tr(),
            onSelected: (value) async {
              if (value == 'history') {
                context.push('/diagnoses');
              } else {
                await ref.read(authRepositoryProvider).signOut();
                if (context.mounted) context.go('/login');
              }
            },
            itemBuilder: (_) => [
              if (role == UserRole.farmer)
                PopupMenuItem(
                    value: 'history', child: Text('crop_doctor.history'.tr())),
              PopupMenuItem(
                  value: 'sign_out', child: Text('common.sign_out'.tr())),
            ],
          ),
        ],
      ),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1050),
                  child: CustomScrollView(slivers: [
                    SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                        sliver: SliverList(
                            delegate: SliverChildListDelegate([
                          if (role == UserRole.farmer)
                            _FarmerDashboard(name: user.name)
                          else if (role == UserRole.expert)
                            _ExpertDashboard(name: user.name)
                          else
                            _AdminDashboard(name: user.name),
                          const SizedBox(height: 28),
                          InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => context.push('/responsible-ai'),
                              child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20)),
                                  child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.verified_user_outlined,
                                            color: AppTheme.forest),
                                        const SizedBox(width: 12),
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text('home.responsible'.tr(),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w800)),
                                              const SizedBox(height: 4),
                                              Text('home.responsible_body'.tr(),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                          height: 1.4,
                                                          color: Colors.blueGrey
                                                              .shade700)),
                                            ])),
                                      ]))),
                          const SizedBox(height: 18),
                          Center(
                              child: Text('home.pilot'.tr(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(color: Colors.blueGrey))),
                        ]))),
                  ])))),
    );
  }
}

class _FarmerDashboard extends StatelessWidget {
  const _FarmerDashboard({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('home.greeting'.tr(args: [name]),
            style: const TextStyle(
                fontSize: 29,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink)),
        const SizedBox(height: 5),
        Text('home.farmer_subtitle'.tr(),
            style: TextStyle(color: Colors.blueGrey.shade700)),
        const SizedBox(height: 20),
        InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => context.push('/weather-water'),
            child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                        colors: [Color(0xFF1E6548), Color(0xFF37825F)])),
                child: Row(children: [
                  Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .17),
                          borderRadius: BorderRadius.circular(17)),
                      child: const Icon(Icons.wb_sunny_rounded,
                          color: Colors.white, size: 27)),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('home.weather_banner'.tr(),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 16)),
                        const SizedBox(height: 4),
                        Text('home.weather_wait'.tr(),
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: .83),
                                fontSize: 13)),
                      ])),
                  Icon(Icons.cloud_queue_rounded,
                      color: Colors.white.withValues(alpha: .88), size: 30),
                ]))),
        const SizedBox(height: 26),
        Text('home.tools'.tr(),
            style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 19,
                color: AppTheme.ink)),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          final cross = constraints.maxWidth > 650 ? 4 : 2;
          final items = [
            const _Tool(
                'farm.title', Icons.agriculture_rounded, Color(0xFFE7F1E7),
                route: '/my-farm'),
            const _Tool('home.crop_doctor', Icons.document_scanner_rounded,
                Color(0xFFE4F1E8),
                route: '/crop-doctor'),
            const _Tool('home.weather_water', Icons.water_drop_rounded,
                Color(0xFFE4EFF8),
                route: '/weather-water'),
            const _Tool(
                'home.mandi', Icons.trending_up_rounded, Color(0xFFFFF1D9),
                route: '/market'),
            const _Tool(
                'home.assistant', Icons.forum_rounded, Color(0xFFECE8F5),
                route: '/assistant'),
          ];
          return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cross,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.12),
              itemBuilder: (context, index) => _ToolCard(tool: items[index]));
        }),
      ]);
}

class _Tool {
  const _Tool(this.labelKey, this.icon, this.color, {this.route});
  final String labelKey;
  final IconData icon;
  final Color color;
  final String? route;
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool});
  final _Tool tool;
  @override
  Widget build(BuildContext context) => Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: tool.route == null ? null : () => context.push(tool.route!),
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                            color: tool.color,
                            borderRadius: BorderRadius.circular(16)),
                        child:
                            Icon(tool.icon, color: AppTheme.forest, size: 27)),
                    const Spacer(),
                    Text(tool.labelKey.tr(),
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink)),
                  ]))));
}

class _ExpertDashboard extends StatelessWidget {
  const _ExpertDashboard({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('home.expert_greeting'.tr(args: [name]),
            style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink)),
        const SizedBox(height: 6),
        Text('home.expert_subtitle'.tr(),
            style: TextStyle(color: Colors.blueGrey.shade700)),
        const SizedBox(height: 24),
        _RoleBanner(
            icon: Icons.health_and_safety_rounded,
            title: 'home.review_title'.tr(),
            body: 'home.review_body'.tr()),
        const SizedBox(height: 16),
        _RoleBanner(
            icon: Icons.fact_check_outlined,
            title: 'home.human_title'.tr(),
            body: 'home.human_body'.tr()),
        const SizedBox(height: 14),
        FilledButton.icon(
            onPressed: () => context.push('/expert/reviews'),
            icon: const Icon(Icons.fact_check_rounded),
            label: Text('expert.open_queue'.tr())),
      ]);
}

class _AdminDashboard extends StatelessWidget {
  const _AdminDashboard({required this.name});
  final String name;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('home.admin_greeting'.tr(args: [name]),
            style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink)),
        const SizedBox(height: 6),
        Text('home.admin_subtitle'.tr(),
            style: TextStyle(color: Colors.blueGrey.shade700)),
        const SizedBox(height: 24),
        _RoleBanner(
            icon: Icons.admin_panel_settings_rounded,
            title: 'home.admin_title'.tr(),
            body: 'home.admin_body'.tr()),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => context.push('/market'),
            icon: const Icon(Icons.price_change_outlined),
            label: Text('market.admin_prices'.tr())),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
            onPressed: () => context.push('/admin/dashboard'),
            icon: const Icon(Icons.dashboard_outlined),
            label: Text('home.open_dashboard'.tr())),
      ]);
}

class _RoleBanner extends StatelessWidget {
  const _RoleBanner(
      {required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) => Card(
      child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: const Color(0xFFE4F1E8),
                    borderRadius: BorderRadius.circular(15)),
                child: Icon(icon, color: AppTheme.forest)),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 5),
                  Text(body,
                      style: TextStyle(
                          height: 1.45, color: Colors.blueGrey.shade700))
                ])),
          ])));
}
