# App Store listing for 1.1

One folder per App Store Connect language, one text file per field (the layout `fastlane deliver` reads).
Limits: name and subtitle 30 characters, keywords 100, promotional text 170.

- Words already in the name or subtitle are left out of the keywords; Apple indexes all three together.
- The translations were not reviewed by native speakers.

Before submitting:

- [x] Screenshots (iPhone, iPhone Duo, iPad; 11 languages) and the app preview are in the 1.1 draft
- [ ] Age rating: answer the new questions (App Store Connect asks for them by 15 January 2027 or the next submission)
- [ ] Play one run on a real iPhone: frame rate, sound, haptics
- [ ] Build number is above the last uploaded build (3)

## Screenshots and app preview

- `scripts/frame_screenshots.py` adds the localized captions to raw simulator captures.
- `scripts/make_preview.swift` cuts simulator recordings into the preview video (30 fps, under 30 seconds).
- Raw captures come from debug builds launched with `-demoShot YES` (stages a scene, then freezes it) or `-demoVideo YES`.
- Record the preview on an iPhone without a Dynamic Island (iPhone 17e): the simulator draws the island into recordings.
