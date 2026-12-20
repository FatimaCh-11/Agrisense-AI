import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';
import '../../../core/widgets/leafsight_brand_mark.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;
  final _slides = const [
    (
      Icons.spa_rounded,
      'onboarding.title1',
      'onboarding.body1',
      Color(0xFFDDF0E3)
    ),
    (
      Icons.cloud_outlined,
      'onboarding.title2',
      'onboarding.body2',
      Color(0xFFE5EDF9)
    ),
    (
      Icons.support_agent_rounded,
      'onboarding.title3',
      'onboarding.body3',
      Color(0xFFFFF0D5)
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const _WebWelcomeScreen();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
              child: Column(children: [
                const Row(children: [
                  LeafSightBrandMark(size: 30),
                  SizedBox(width: 8),
                  Text('LeafSight',
                      style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          shadows: AppTheme.wallpaperTextHalo)),
                ]),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppBarLocaleActions(
                      speechText:
                          '${_slides[_page].$2.tr()}. ${_slides[_page].$3.tr()}',
                      wallpaperStyle: true),
                ),
                const Spacer(),
                Expanded(
                  flex: 7,
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (value) => setState(() => _page = value),
                    itemBuilder: (context, index) {
                      final item = _slides[index];
                      return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 260,
                              height: 260,
                              decoration: BoxDecoration(
                                  color: item.$4, shape: BoxShape.circle),
                              child: Icon(item.$1,
                                  size: 112, color: AppTheme.forest),
                            ),
                            const SizedBox(height: 40),
                            Text(item.$2.tr(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 28,
                                    height: 1.2,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    shadows: AppTheme.wallpaperTextHalo)),
                            const SizedBox(height: 14),
                            Text(item.$3.tr(),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 16,
                                    height: 1.6,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    shadows: AppTheme.wallpaperTextHalo)),
                          ]);
                    },
                  ),
                ),
                const Spacer(),
                Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                        3,
                        (i) => AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: i == _page ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                  color: i == _page
                                      ? AppTheme.forest
                                      : Colors.black26,
                                  borderRadius: BorderRadius.circular(10)),
                            ))),
                const SizedBox(height: 22),
                SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton.icon(
                      onPressed: () {
                        if (_page < 2) {
                          _controller.nextPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut);
                        } else {
                          context.go('/login');
                        }
                      },
                      icon: Icon(_page == 2
                          ? Icons.login_rounded
                          : Icons.arrow_forward_rounded),
                      label: Text(
                          (_page == 2 ? 'onboarding.start' : 'common.continue')
                              .tr()),
                    )),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _WebWelcomeScreen extends StatelessWidget {
  const _WebWelcomeScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: CustomScrollView(slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(28, 20, 28, 36),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const Row(children: [
                        LeafSightBrandMark(size: 30),
                        SizedBox(width: 9),
                        Text('LeafSight',
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                shadows: AppTheme.wallpaperTextHalo)),
                      ]),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: AppBarLocaleActions(
                            speechText: 'read_aloud.welcome'.tr(),
                            wallpaperStyle: true),
                      ),
                      const SizedBox(height: 58),
                      LayoutBuilder(builder: (context, constraints) {
                        final compact = constraints.maxWidth < 700;
                        final hero = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 13, vertical: 8),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFE5F0E8),
                                      borderRadius: BorderRadius.circular(20)),
                                  child: Text('welcome.pilot'.tr(),
                                      style: const TextStyle(
                                          color: AppTheme.forest,
                                          fontWeight: FontWeight.w700))),
                              const SizedBox(height: 20),
                              Text('welcome.title'.tr(),
                                  style: TextStyle(
                                      fontSize: compact ? 36 : 52,
                                      height: 1.12,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      shadows: AppTheme.wallpaperTextHalo)),
                              const SizedBox(height: 16),
                              Text('welcome.subtitle'.tr(),
                                  style: TextStyle(
                                      fontSize: 17,
                                      height: 1.6,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                      shadows: AppTheme.wallpaperTextHalo)),
                              const SizedBox(height: 25),
                              Wrap(spacing: 12, runSpacing: 12, children: [
                                FilledButton.icon(
                                    onPressed: () => context.go('/login'),
                                    icon: const Icon(Icons.login_rounded),
                                    label: Text('welcome.get_started'.tr())),
                                FilledButton.icon(
                                    onPressed: () => context.go('/login'),
                                    icon: const Icon(Icons.science_outlined),
                                    label: Text('welcome.try_demo'.tr())),
                              ]),
                            ]);
                        final visual = Container(
                            height: 300,
                            decoration: BoxDecoration(
                                color: const Color(0xFFE0EFE4),
                                borderRadius: BorderRadius.circular(32)),
                            child:
                                Stack(alignment: Alignment.center, children: [
                              Container(
                                  width: 230,
                                  height: 230,
                                  decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: .68),
                                      shape: BoxShape.circle)),
                              const Icon(Icons.agriculture_rounded,
                                  color: AppTheme.forest, size: 112),
                              Positioned(
                                  right: 24,
                                  top: 26,
                                  child: _FloatTag(
                                      icon: Icons.wb_sunny_rounded,
                                      label: 'welcome.local_weather'.tr())),
                              Positioned(
                                  left: 20,
                                  bottom: 26,
                                  child: _FloatTag(
                                      icon: Icons.spa_rounded,
                                      label: 'welcome.crop_care'.tr())),
                            ]));
                        if (compact) {
                          return Column(children: [
                            hero,
                            const SizedBox(height: 34),
                            visual
                          ]);
                        }
                        return Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: hero),
                              const SizedBox(width: 46),
                              Expanded(child: visual)
                            ]);
                      }),
                      const SizedBox(height: 72),
                      Text('welcome.problem_title'.tr(),
                          style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              shadows: AppTheme.wallpaperTextHalo)),
                      const SizedBox(height: 10),
                      Text('welcome.problem_body'.tr(),
                          style: TextStyle(
                              fontSize: 16,
                              height: 1.6,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              shadows: AppTheme.wallpaperTextHalo)),
                      const SizedBox(height: 28),
                      Text('welcome.how_title'.tr(),
                          style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              shadows: AppTheme.wallpaperTextHalo)),
                      const SizedBox(height: 16),
                      Wrap(spacing: 14, runSpacing: 14, children: [
                        _WelcomeStep(
                            icon: Icons.photo_camera_outlined,
                            title: 'welcome.step1_title'.tr(),
                            body: 'welcome.step1_body'.tr()),
                        _WelcomeStep(
                            icon: Icons.insights_rounded,
                            title: 'welcome.step2_title'.tr(),
                            body: 'welcome.step2_body'.tr()),
                        _WelcomeStep(
                            icon: Icons.support_agent_rounded,
                            title: 'welcome.step3_title'.tr(),
                            body: 'welcome.step3_body'.tr()),
                      ]),
                      const SizedBox(height: 34),
                      Text('welcome.features_title'.tr(),
                          style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              shadows: AppTheme.wallpaperTextHalo)),
                      const SizedBox(height: 16),
                      Wrap(spacing: 14, runSpacing: 14, children: [
                        _WelcomeFeature(
                            icon: Icons.document_scanner_rounded,
                            title: 'home.crop_doctor'.tr(),
                            color: const Color(0xFFE4F1E8)),
                        _WelcomeFeature(
                            icon: Icons.water_drop_rounded,
                            title: 'home.weather_water'.tr(),
                            color: const Color(0xFFE4EFF8)),
                        _WelcomeFeature(
                            icon: Icons.trending_up_rounded,
                            title: 'home.mandi'.tr(),
                            color: const Color(0xFFFFF1D9)),
                        _WelcomeFeature(
                            icon: Icons.forum_rounded,
                            title: 'home.assistant'.tr(),
                            color: const Color(0xFFECE8F5)),
                      ]),
                      const SizedBox(height: 30),
                      Container(
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24)),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.verified_user_outlined,
                                    color: AppTheme.forest, size: 27),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text('home.responsible'.tr(),
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 6),
                                      Text('welcome.responsible_body'.tr(),
                                          style: TextStyle(
                                              height: 1.55,
                                              color: Colors.blueGrey.shade700))
                                    ])),
                              ])),
                      const SizedBox(height: 28),
                      Center(
                          child: Text('welcome.footer'.tr(),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      shadows: AppTheme.wallpaperTextHalo))),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _FloatTag extends StatelessWidget {
  const _FloatTag({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          boxShadow: const [
            BoxShadow(color: Color(0x12000000), blurRadius: 14)
          ]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: AppTheme.forest, size: 18),
        const SizedBox(width: 8),
        Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))
      ]));
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep(
      {required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;
  @override
  Widget build(BuildContext context) {
    final width =
        (MediaQuery.sizeOf(context).width - 72).clamp(250.0, 330.0).toDouble();
    return SizedBox(
        width: width,
        child: Card(
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: AppTheme.forest, size: 28),
                      const SizedBox(height: 14),
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 7),
                      Text(body,
                          style: TextStyle(
                              height: 1.45, color: Colors.blueGrey.shade700))
                    ]))));
  }
}

class _WelcomeFeature extends StatelessWidget {
  const _WelcomeFeature(
      {required this.icon, required this.title, required this.color});
  final IconData icon;
  final String title;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final width =
        (MediaQuery.sizeOf(context).width - 72).clamp(240.0, 260.0).toDouble();
    return SizedBox(
        width: width,
        child: Card(
            child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(15)),
                      child: Icon(icon, color: AppTheme.forest)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w700)))
                ]))));
  }
}
