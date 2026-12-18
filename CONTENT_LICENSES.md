# Content Licenses

Parolejo bundles third-party content for offline use.

| Content | Source | License | Notes |
| --- | --- | --- | --- |
| Lesson texts (12 lessons) | github.com/Esperanto/kurso-zagreba-metodo, enhavo/netradukenda/tekstoj | CC BY-ND 4.0 | reproduced verbatim, no modifications |
| Vocabulary, grammar notes, exercises, UI strings | same repo, other enhavo/ paths | CC BY 4.0 | converted YAML to JSON via tool/convert.dart |
| Lesson narration audio | same repo (narration by Emilio Cid) | CC BY 4.0 | re-encoded OGG |
| Lesson illustrations (12 images) | same repo, html_generiloj/output/assets/img/lecionaj (by Carlos Devizia, @deviziaart) | CC BY 4.0 | bundled as WebP, one per lesson |
| Word timings (assets/content/align/) | computed by this project from the lesson narration and texts (tool/align_lessons.py) | timing data only; contains no text or audio of its own | the lesson texts themselves are not altered |
| Per-word audio clips | cut from the lesson narration by Emilio Cid (tool/gen_word_audio.py) | CC BY 4.0 (adapted) | one clip per lesson word, taken from the clearest occurrence, faded in and out and peak-normalized; changes disclosed in-app |
| Course languages Basque (eu) and Icelandic (is) | same repo, enhavo/tradukenda/eu and /is, credited upstream to OpenAI (agordoj/lingvoj.yml) | CC BY 4.0 | machine-translated upstream; marked "AI-translated" in the app's language pickers |
| Complete-the-sentence translations, lesson picture descriptions | same repo, enhavo/tradukenda/<lang>/ekzercoj/kompletigu and enhavo/netradukenda/lecionaj_bildoj.yml | CC BY 4.0 | converted YAML to JSON |
| ESPDIC dictionary | denisowski.org/Esperanto/ESPDIC | CC BY 3.0 Unported | duplicates merged; some glosses corrected and explicit/profane terms removed (see modifications note below); otherwise as published |
| Reading: La novaj vestoj de la imperiestro (adapted) | Original simplified Esperanto retelling by Bryan Mills, drafted with AI assistance (Claude), of Hans Christian Andersen's public-domain tale "The Emperor's New Clothes" | Bryan Mills's own contributions are his; text drafted by the AI model may not be protected by copyright; underlying tale public domain (Andersen died 1875) | Path A retelling: an original new Esperanto text, not a reproduction of any existing translation |
| Refresh comprehension questions (assets/content/refresh_questions.json) | Original Esperanto questions by Bryan Mills, drafted with AI assistance (Claude), reviewed by Bryan before release | Bryan Mills's own contributions are his; AI-drafted text may not be protected by copyright | answer choices are verbatim quotes from the CC BY-ND lesson texts, which stay unmodified |
| Appendix enrichment (affix worked-examples, color derivation) | Original content by Bryan Mills, drafted with AI assistance (Claude) (assets/content/enrichment.json) | Bryan Mills's own contributions are his; AI-drafted text may not be protected by copyright | Not from the source course; our own additions to the appendices |

## License verification record

ESPDIC license statement verified 2026-06-09 at http://www.denisowski.org/Esperanto/ESPDIC/espdic_readme.html, quote: "ESPDIC (Esperanto English Dictionary) by Paul Denisowski is licensed under a Creative Commons Attribution 3.0 Unported License. What this means is that anyone can use, transmit, or modify ESPDIC for any purpose, including commercial purposes, as long as the source is properly attributed."

Bundled file: espdic.txt dated 6 October 2024, 63,617 source lines, sha256 6060203720d782cc7eddbc4e7250e781410d31ddbd35ff7b3d24856823a22deb. After the build converter splits lines that share a gloss across several headwords, the bundled `dictionary.json` exposes 63,771 entries (the figure used in the store listing).

For the course rows above, the course authors are Zlatko Tišljar, Spomenka Štimec, Ivica Špoljarec, Roger Imbert. The lesson illustrations were created by Carlos Devizia (credited on esperanto12.net/en/auxtoroj; a December 2024 commission funded by UEA) and are credited per the upstream authors page.

## Modifications to the CC BY / CC BY 3.0 content

Our corrections to the CC BY course vocabulary and the CC BY 3.0 ESPDIC dictionary are recorded as auditable override files (`assets/content/vocab_overrides.json`, `assets/content/dictionary_overrides.json`) applied by the build converters; the upstream source files are not edited. For the dictionary these modifications are: (1) a set of explicit/profane and slur entries removed (suppressed) so the app is suitable for an all-ages education listing, and (2) a small number of glosses corrected to drop vulgar synonyms while keeping the legitimate word (e.g. `hundino` "female dog", `branĉaĵo` "bundle of branches"). Legitimate vocabulary, including anatomical, clinical, and occupational terms, is retained. The vocabulary override adds one place-name gloss (`Montokalva`).
