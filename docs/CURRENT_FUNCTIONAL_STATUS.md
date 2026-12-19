# LeafSight functional status

## Conclusion

The app is implemented and compiles, but it is not yet fully functional with real production data. A read-only aggregate query on the linked project returned 0 verified non-sample diseases, 0 non-sample mandi prices, 0 diagnoses and 0 non-sample farms. Demo farms exist separately as sample records.

## Evidence

- `flutter analyze --no-pub` completed with no issues after fixing four informational diagnostics.
- `flutter test --no-pub` passed all four existing tests. They cover calculation thresholds, irrigation and profit arithmetic, and the Responsible AI screen. The widget test was updated to include the app's localization wrapper.
- Android and Web release builds succeeded in the previous build session. Small source changes for analyzer diagnostics were made afterward, so rebuild before distributing the latest source.
- A previous direct Open-Meteo request returned forecast data. The full app-to-function weather flow remains unverified.

## Feature status

| Feature | Status |
| --- | --- |
| UI, splash and navigation | Implemented and compiled. Full device and browser walkthrough remains. |
| English, Urdu and voice | Implemented. Device voices and translation quality need a manual check. |
| Farmer and expert demo login | Previously verified. The public reviewer build excludes Admin. |
| My Farm and crop records | Screens and database integration exist. Real farmer creation and retrieval remain unverified. |
| Crop Doctor | Image upload, analysis and history code exist. No verified disease records or saved diagnoses currently exist. A real photo diagnosis remains unverified. |
| Kisan Assistant | Gemini integration exists in source. Live responses in English and Urdu remain unverified. The latest local error handling change has not been deployed. |
| Weather and irrigation | Calculation tests passed and the public forecast provider responded. App integration and real farm recommendations remain unverified. |
| Mandi and profit | Profit arithmetic passed. No non-sample prices exist, so live market comparisons and trends are unavailable. |
| Expert review and notifications | Implemented. The full farmer to expert review cycle remains unverified. |
| Admin | Screens exist. An earlier browser check reported a failed admin report, and a successful end-to-end report is still unverified. |
| Offline | Cache and connectivity UI exist. Offline and reconnect behavior remain unverified. |
| Distribution | Release builds succeeded with reviewer settings and debug signing. Public distribution preparation remains. |

## Next priorities

1. Obtain agronomist-reviewed disease records for the six supported crops and sourced mandi observations.
2. In an authorized test environment, verify Gemini, photo diagnosis, saving/history, chat in both languages, weather and irrigation, and the expert review cycle.
3. Resolve the admin report failure and check Urdu, voice and offline behavior on a phone and browser.
4. Rebuild with the intended public settings and complete Android signing and hosting setup before release.
