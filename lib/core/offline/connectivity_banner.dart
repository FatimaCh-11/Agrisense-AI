import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class ConnectivityBanner extends StatelessWidget {
  const ConnectivityBanner({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ConnectivityResult>>(
        stream: Connectivity().onConnectivityChanged,
        builder: (context, snapshot) {
          final offline = snapshot.hasData &&
              snapshot.data!
                  .every((status) => status == ConnectivityResult.none);
          if (!offline) return child;
          return Column(children: [
            Material(
              color: Colors.amber.shade100,
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(children: [
                      const Icon(Icons.cloud_off_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text('offline.banner'.tr())),
                    ]),
                  ),
                ),
              ),
            ),
            Expanded(child: child),
          ]);
        },
      );
}
