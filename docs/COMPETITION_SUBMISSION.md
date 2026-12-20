# LeafSight competition submission pack

Use this page to complete the event portal. Review every claim against the live app on the day you submit.

## Portal fields

| Portal field | Value / next action |
|---|---|
| GitHub source repository | [https://github.com/FatimaCh-11/Agrisense-AI](https://github.com/FatimaCh-11/Agrisense-AI). Push the final reviewed source commit before submitting. |
| Working deployment | [https://leafsight-99503.web.app](https://leafsight-99503.web.app). Open it in a private window and verify the reviewer flow before submitting. |
| Public 3-minute demo video | Record and upload your own final walkthrough to Google Drive, set “Anyone with the link can view,” then paste its `/view` link. Keep it at or below three minutes. |
| AI chat / prompt log | Link to your real shareable AI development conversation or prompt log. Do not claim this repository document is a transcript of a chat. |
| Architecture diagram | Use [ARCHITECTURE.md](ARCHITECTURE.md), or export its Mermaid diagram as an image and upload it if the portal requires an image. |
| Evaluator walkthrough | Use the steps below and provide reviewer credentials through the portal’s private field, if available. |

## Evaluator walkthrough

1. Open the live URL and sign in with the reviewer account details you have verified. Do not put passwords in the public repository or video description.
2. Show English and Urdu, including the Urdu right-to-left layout and read-aloud control.
3. Open My Farm and show the saved reviewer farm and crop details.
4. Open Weather & Water. Show the farm-area forecast and irrigation estimate. Explain that weather comes from Open-Meteo and the estimate depends on farm/crop details and available weather inputs.
5. Open Mandi Prices. Choose a crop and market with an observation. Show the source, observation date, unit and freshness. If a market/crop has no quote, state that no verified observation is available; do not imply full coverage.
6. Open Crop Doctor, choose a crop and upload a clear leaf photo. Show the returned possibilities, visual evidence, uncertainty and expert-review action. Describe the score as a model match score, not a calibrated probability. Do not present chemical treatment unless an agronomist-approved record supports it.
7. Open Kisan Assistant and ask a short question about a crop or farm. Show a live response and explain that it uses supplied context and may ask for clarification. If a live service is unavailable during the presentation, say so and continue without presenting a fabricated response.
8. If demonstrating Expert/Admin screens, use the intended account and show only data that account is authorized to view. Explain which disease entries await expert review.

## Project summary and responsible-AI disclosure

LeafSight is a Flutter agricultural decision-support app for small farms in Punjab, Pakistan. It combines farm records, local weather, available mandi observations, an image-assisted crop-health workflow and an agriculture question assistant. Gemini is called from Supabase Edge Functions; provider secrets are not shipped in the Flutter app. English and Urdu are supported.

Gemini outputs are suggestions, not laboratory diagnoses. The image score is not a validated probability. A source-verified disease record is not automatically agronomist-approved. Treatment recommendations require an explicitly approved record, and pesticide use must follow the current product label and local agriculture-officer advice. Mandi data may be delayed or unavailable for a particular crop and market. Do not describe PakDataHub as the official AMIS operator; identify it as the upstream provider/attribution shown on each observation.

AI-assisted development tools were used in this project. The participant must accurately disclose the tools and contributions they personally used and understand the submitted code. Never create a fake prompt transcript or claim expert review that did not happen.

## Milestones and evidence

1. **Problem analysis & local constraints:** Explain the Punjab crop/market focus, connectivity constraints, Android-first use, and English/Urdu accessibility.
2. **Architecture & data schema:** Link [ARCHITECTURE.md](ARCHITECTURE.md) and the Supabase migration directory.
3. **Core app workflow:** Rehearse sign-in, farm, weather/irrigation, mandi, assistant and crop-photo flows with the reviewer account.
4. **AI pipeline:** Demonstrate a real image request and response; explain candidate grounding, uncertainty, citations and expert review.
5. **Security, privacy & validation:** Explain server-side secrets, authenticated functions and role access. Do not claim an independent security audit unless one has actually been completed.
6. **Final testing & deliverables:** Attach the final repository, working deployment, public video, prompt-log link and evaluator instructions.

The event participant must complete their identity and student ID, portrait, portal fields, Google Drive access check and copyright/showcase license declaration. Read and personally confirm the license statement before checking it; this is the participant’s declaration.

## Before pressing Submit

- Confirm the public GitHub `main` branch contains the version shown in the demo.
- Test the deployment in a fresh browser session and verify the credentials you plan to give evaluators.
- Confirm the video is three minutes or less and “Anyone with the link” can view it.
- Confirm every link opens without your personal sign-in.
- Remove private keys, personal data and non-public credentials from public artifacts.
- Recheck the portal’s license declaration and only confirm it if it is accurate.
