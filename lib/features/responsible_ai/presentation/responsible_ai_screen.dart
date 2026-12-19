import 'package:flutter/material.dart';

import '../../../core/widgets/app_bar_locale_actions.dart';

class ResponsibleAiScreen extends StatelessWidget {
  const ResponsibleAiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final sections = urdu
        ? const [
            (
              'مصنوعی ذہانت کی حدود',
              'تصویر سے حاصل نتیجہ ایک تخمینہ ہے۔ روشنی، تصویر کے زاویے، فصل کی قسم اور ملتی جلتی علامات نتیجے پر اثر انداز ہو سکتی ہیں۔'
            ),
            (
              'اعتماد اور ماہر کا جائزہ',
              'کم اعتماد والے نتائج کو غیر یقینی دکھایا جاتا ہے۔ ممکنہ نتائج انسانی جائزے کے لیے بھیجے جاتے ہیں۔'
            ),
            (
              'کیمیائی حفاظت',
              'کیمیائی علاج صرف واضح، معاون شواہد پر دکھایا جاتا ہے۔ استعمال سے پہلے مقامی زرعی توسیعی دفتر اور رجسٹرڈ مصنوعات کے لیبل سے تصدیق کریں۔'
            ),
            (
              'موسم اور آبپاشی',
              'موسم اور پانی کی تجاویز منصوبہ بندی میں مدد دیتی ہیں۔ کھیت کی مٹی، پانی کی دستیابی اور مقامی حالات خود جانچیں۔'
            ),
            (
              'آپ کا ڈیٹا',
              'فصل کی تصاویر نجی اسٹوریج میں رکھی جاتی ہیں۔ اپنی تصاویر اور ذاتی معلومات شیئر کرنے سے پہلے اجازت اور اکاؤنٹ کی حفاظت کا خیال رکھیں۔'
            ),
          ]
        : const [
            (
              'Limits of AI',
              'A photo based result is an estimate. Lighting, camera angle, crop variety and similar symptoms can affect it.'
            ),
            (
              'Confidence and expert review',
              'Low confidence results are labelled uncertain. Possible results can be sent for human review.'
            ),
            (
              'Chemical safety',
              'Chemical advice appears only with clear supporting evidence. Confirm choices with your local agriculture extension office and the registered product label.'
            ),
            (
              'Weather and irrigation',
              'Weather and water suggestions support planning. Check soil, water availability and field conditions yourself.'
            ),
            (
              'Your data',
              'Crop photos are kept in private storage. Consider consent and account security before sharing photos or personal information.'
            ),
          ];
    return Scaffold(
      appBar: ScreenAppBar(
        title: Text(urdu ? 'ذمہ دارانہ مصنوعی ذہانت' : 'Responsible AI'),
        actions: [
          AppBarLocaleActions(
              speechText: urdu
                  ? 'ذمہ دارانہ مصنوعی ذہانت۔ فیصلے میں مدد، ماہر کا متبادل نہیں۔'
                  : 'Responsible AI. Decision support, not a replacement for an expert.'),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
              urdu
                  ? 'فیصلے میں مدد، ماہر کا متبادل نہیں'
                  : 'Decision support, not a replacement for an expert',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(urdu
              ? 'LeafSight کی رہنمائی کو احتیاط سے استعمال کریں اور اہم فیصلوں کی تصدیق کریں۔'
              : 'Use LeafSight guidance thoughtfully and verify important decisions.'),
          const SizedBox(height: 16),
          for (final section in sections)
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(section.$1,
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(section.$2)
                        ]))),
        ],
      ),
    );
  }
}
