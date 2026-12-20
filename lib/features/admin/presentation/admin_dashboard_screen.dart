import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'admin_audit_screen.dart';
import 'admin_knowledge_screen.dart';
import 'admin_overview_screen.dart';
import 'admin_users_screen.dart';
import '../../../core/widgets/app_bar_locale_actions.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: ScreenAppBar(
            title: Text('admin.title'.tr()),
            actions: [
              AppBarLocaleActions(speechText: 'read_aloud.admin_dashboard'.tr()),
              IconButton(
                tooltip: 'market.admin_prices'.tr(),
                onPressed: () => context.push('/market'),
                icon: const Icon(Icons.price_change_outlined),
              ),
            ],
            bottom: TabBar(isScrollable: true, tabs: [
              Tab(
                  icon: const Icon(Icons.insights_outlined),
                  text: 'admin.overview'.tr()),
              Tab(
                  icon: const Icon(Icons.menu_book_outlined),
                  text: 'admin.knowledge'.tr()),
              Tab(
                  icon: const Icon(Icons.people_outline),
                  text: 'admin.users'.tr()),
              Tab(
                  icon: const Icon(Icons.receipt_long_outlined),
                  text: 'admin.audit'.tr()),
            ]),
          ),
          body: const TabBarView(children: [
            AdminOverviewScreen(),
            AdminKnowledgeScreen(),
            AdminUsersScreen(),
            AdminAuditScreen(),
          ]),
        ),
      );
}
