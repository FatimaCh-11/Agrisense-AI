import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/auth_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../../../core/widgets/leafsight_brand_mark.dart';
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
          LeafSightBrandMark(size: 32, onDark: true),
          SizedBox(width: 8),
          Expanded(
              child: Text('LeafSight',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800)))
        ]),
        actions: [
          const NotificationBell(),
          AppBarLocaleActions(
              speechText: switch (role) {
            UserRole.farmer => 'read_aloud.home_farmer'.tr(),
            UserRole.expert => 'read_aloud.home_expert'.tr(),
            UserRole.admin => 'read_aloud.home_admin'.tr(),
          }),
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
                                      ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          shadows:
                                              AppTheme.wallpaperTextHalo))),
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
                color: Colors.white,
                letterSpacing: .15,
                shadows: AppTheme.wallpaperTextHalo)),
        const SizedBox(height: 5),
        Text('home.farmer_subtitle'.tr(),
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                shadows: AppTheme.wallpaperTextHalo)),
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
                color: Colors.white,
                letterSpacing: .15,
                shadows: AppTheme.wallpaperTextHalo)),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          final cross = constraints.maxWidth >= 1000
              ? 4
              : constraints.maxWidth >= 560
                  ? 3
                  : 2;
          final items = [
            const _Tool('farm.title', 'home.farm_card_body',
                Icons.agriculture_rounded, Color(0xFFE7F1E7),
                route: '/my-farm'),
            const _Tool('home.crop_doctor', 'home.crop_card_body',
                Icons.document_scanner_rounded, Color(0xFFE4F1E8),
                route: '/crop-doctor'),
            const _Tool('home.weather_water', 'home.weather_card_body',
                Icons.water_drop_rounded, Color(0xFFE4EFF8),
                route: '/weather-water'),
            const _Tool('home.mandi', 'home.mandi_card_body',
                Icons.trending_up_rounded, Color(0xFFFFF1D9),
                route: '/market'),
            const _Tool('home.assistant', 'home.assistant_card_body',
                Icons.forum_rounded, Color(0xFFECE8F5),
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
                  childAspectRatio: constraints.maxWidth < 420 ? 1.10 : 1.16),
              itemBuilder: (context, index) => _ToolCard(tool: items[index]));
        }),
      ]);
}

class _Tool {
  const _Tool(this.labelKey, this.descriptionKey, this.icon, this.color,
      {this.route});
  final String labelKey;
  final String descriptionKey;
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
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFE8EEE9)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: tool.route == null ? null : () => context.push(tool.route!),
          child: LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxWidth < 190;
            final iconSize = compact ? 37.0 : 42.0;
            return Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                            compact ? 11 : 14, compact ? 11 : 13, 11, 3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: iconSize,
                              height: iconSize,
                              decoration: BoxDecoration(
                                color: tool.color,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(tool.icon,
                                  color: AppTheme.forest,
                                  size: compact ? 22 : 25),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              tool.labelKey.tr(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compact ? 13 : 15,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Expanded(
                              child: Text(
                                tool.descriptionKey.tr(),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: compact ? 10.5 : 11.5,
                                  height: 1.2,
                                  color: const Color(0xFF53635A),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _ToolCardIllustration(tool: tool),
                  ],
                ),
                PositionedDirectional(
                  end: compact ? 9 : 12,
                  bottom: compact ? 7 : 9,
                  child: Container(
                    width: compact ? 28 : 32,
                    height: compact ? 28 : 32,
                    decoration: const BoxDecoration(
                      color: AppTheme.darkForest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.arrow_forward_rounded,
                        size: compact ? 16 : 18, color: Colors.white),
                  ),
                ),
              ],
            );
          }),
        ),
      );
}

class _ToolCardIllustration extends StatelessWidget {
  const _ToolCardIllustration({required this.tool});
  final _Tool tool;

  @override
  Widget build(BuildContext context) {
    final (mainIcon, smallIcon, tint) = switch (tool.labelKey) {
      'farm.title' => (
          Icons.agriculture_rounded,
          Icons.home_work_rounded,
          Color(0xFF84B76A)
        ),
      'home.crop_doctor' => (
          Icons.spa_rounded,
          Icons.eco_rounded,
          Color(0xFF75A94E)
        ),
      'home.weather_water' => (
          Icons.water_drop_rounded,
          Icons.wb_cloudy_rounded,
          Color(0xFF68AFC6)
        ),
      'home.mandi' => (
          Icons.grass_rounded,
          Icons.inventory_2_rounded,
          Color(0xFFD5A33A)
        ),
      _ => (Icons.agriculture_rounded, Icons.forum_rounded, Color(0xFF6E9F6C)),
    };

    return SizedBox(
      height: 50,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [tool.color.withValues(alpha: .45), tint],
                ),
              ),
            ),
          ),
          Positioned(
            left: 9,
            bottom: -14,
            child: Icon(mainIcon,
                size: 64, color: Colors.white.withValues(alpha: .83)),
          ),
          Positioned(
            left: 58,
            bottom: -10,
            child: Icon(smallIcon,
                size: 44, color: Colors.white.withValues(alpha: .62)),
          ),
          Positioned(
            right: 40,
            bottom: -13,
            child: Icon(mainIcon,
                size: 55, color: AppTheme.darkForest.withValues(alpha: .16)),
          ),
        ],
      ),
    );
  }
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
                color: Colors.white,
                letterSpacing: .15,
                shadows: AppTheme.wallpaperTextHalo)),
        const SizedBox(height: 6),
        Text('home.expert_subtitle'.tr(),
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                shadows: AppTheme.wallpaperTextHalo)),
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
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: () => context.push('/expert/reviews'),
                icon: const Icon(Icons.fact_check_rounded),
                label: Text('expert.open_queue'.tr()))),
        const SizedBox(height: 10),
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: () => context.push('/expert/disease-kb'),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(context.locale.languageCode == 'ur'
                    ? 'بیماریوں کے علم کا جائزہ'
                    : 'Review disease knowledge'))),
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
                color: Colors.white,
                letterSpacing: .15,
                shadows: AppTheme.wallpaperTextHalo)),
        const SizedBox(height: 6),
        Text('home.admin_subtitle'.tr(),
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                shadows: AppTheme.wallpaperTextHalo)),
        const SizedBox(height: 24),
        _RoleBanner(
            icon: Icons.admin_panel_settings_rounded,
            title: 'home.admin_title'.tr(),
            body: 'home.admin_body'.tr()),
        const SizedBox(height: 12),
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: () => context.push('/market'),
                icon: const Icon(Icons.price_change_outlined),
                label: Text('market.admin_prices'.tr()))),
        const SizedBox(height: 10),
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
                onPressed: () => context.push('/admin/dashboard'),
                icon: const Icon(Icons.dashboard_outlined),
                label: Text('home.open_dashboard'.tr()))),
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
