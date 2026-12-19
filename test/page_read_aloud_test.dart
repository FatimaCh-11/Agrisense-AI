import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_ai/core/widgets/app_bar_locale_actions.dart';

void main() {
  testWidgets('reads displayed text and excludes editable fields and buttons',
      (tester) async {
    late BuildContext readContext;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Toolbar')),
        body: Column(children: [
          Builder(builder: (context) {
            readContext = context;
            return const Text('Page heading');
          }),
          const Text('Current result'),
          const TextField(obscureText: true),
          TextButton(onPressed: () {}, child: const Text('Submit')),
        ]),
      ),
    ));
    final text = pageReadAloudText(readContext, 'Fallback');
    expect(text, contains('Page heading'));
    expect(text, contains('Current result'));
    expect(text, isNot(contains('Toolbar')));
    expect(text, isNot(contains('Submit')));
  });
}
