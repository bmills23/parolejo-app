# Parolejo

Parolejo is a free Esperanto course app for Android and iOS, built on the 12-lesson Zagreb-method
course. It works offline, has no accounts or ads, and collects no data.

- Lesson texts where every word is timed to Emilio Cid's narration: tap a word for its meaning,
  to hear it, or to play the lesson from there, and follow the highlight as the lesson plays.
- Grammar notes and exercises, with the course translated into 35 languages.
- Refresh: short reviews of finished lessons on a 1, 3, 7 and 21 day schedule, with optional
  reminders scheduled on the device.
- Flashcards and a dictionary built from the course vocabulary and ESPDIC.

Store pages and support: [parolejo.app](https://parolejo.app). Questions: support@parolejo.app.

## Content and licenses

The app source code is MIT licensed (see `LICENSE`). The bundled content keeps its own licenses,
listed in full in `CONTENT_LICENSES.md` and on the app's About screen. In short:

- Lesson texts from [kurso-zagreba-metodo](https://github.com/Esperanto/kurso-zagreba-metodo)
  are CC BY-ND 4.0 and are reproduced unchanged.
- Vocabulary, grammar notes, exercises, translations, illustrations and Emilio Cid's narration
  from the same project are CC BY 4.0.
- ESPDIC by Paul Denisowski is CC BY 3.0 Unported.
- Some extra content (the B1 reading, appendix extras, the Refresh questions) was written for
  this app with AI assistance; `CONTENT_LICENSES.md` says which.

Course authors: Zlatko Tišljar, Spomenka Štimec, Ivica Špoljarec, Roger Imbert.

## Building

Flutter stable (see `.metadata` for the version this was last built with). The Dart package is
still called `esperanto12` internally.

```sh
flutter pub get
flutter test
flutter run
```

Release builds need your own signing setup: an `android/key.properties` file pointing at your
upload keystore (it is git-ignored), and your Apple team in Xcode for iOS.

Regenerate content from a checkout of the course repository:

```sh
dart run tool/convert.dart [path-to-kurso-zagreba-metodo]   # defaults to ../kurso-zagreba-metodo
dart run tool/espdic_convert.dart                          # the dictionary
```

The word timings (`assets/content/align/`) come from `tool/align_lessons.py`, which needs a
Python environment with an Esperanto wav2vec2 model; see the comments at the top of that file.
