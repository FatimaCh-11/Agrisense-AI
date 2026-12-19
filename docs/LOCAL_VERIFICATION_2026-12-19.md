# LeafSight local verification — 19 December 2026

## Completed

- Flutter analysis reported no issues.
- Ten selected weather, market-location, calculation, language, read-aloud and Responsible AI tests passed.
- Chrome rendered the local welcome, sign-in and registration screens. The registration language selector switched between English and Urdu with right-to-left alignment.
- The public Open-Meteo forecast for 30.7° N, 73.1° E returned seven days in Asia/Karachi. The first day returned a 19.4°C maximum, 0 mm rain, 1.76 mm ET₀ and 7.6 km/h maximum wind. The first hourly humidity value was 80%. These are forecast values.
- Web and Android release builds succeeded using the existing reviewer settings.

## Local changes

- Crop-loading failures now show a retry option in the irrigation screen.
- Restored irrigation estimates are labelled as saved estimates.
- Area forecasts are cached after a successful fallback request. Cache write failures do not discard a successful irrigation response.
- Added a test for the saved-estimate flag and English/Urdu messages for the new states.

## Still unverified

- Live account flows, AI responses, database persistence and the full expert review cycle.
- Current market feed availability and verified real-price coverage.
- Device speech output, offline reconnection and full Android screen behavior.
- Public deployment. The release artifacts use reviewer settings.

No production data was changed and nothing was deployed during this check.
