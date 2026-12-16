# Core vocabulary v1

A first usable edition: 250 independently authored vocabulary entries, 50 for each of the five languages, 10 in each of five provisional level bands A0–B2. This is a pilot, not a complete high-quality 5,000-word course or a CEFR-certified inventory. Core meanings, part of speech, major forms, collocations/usage, original example and Japanese translation are authored separately from corpus ranks. Cantonese has headword and sentence Jyutping. Review status is ai_draft; the data has not undergone independent native-speaker or dictionary verification.

## Data and ranking

- Edit vocabulary/core/{language}.txt. Fields: level, lemma, POS, stable sense slug, central Japanese gloss, forms as form=feature separated by semicolons, usage, example, Japanese translation; Cantonese adds two Jyutping fields.
- Stable IDs derive from language, lemma, sense slug; do not rename released IDs without migration.
- Source rank metadata is separately attributed and licensed CC BY-SA 4.0 in vocabulary/ATTRIBUTION.md and content/vocabulary/ATTRIBUTION.md. Exact-form matches: DE 50, SV 48, FI 48, KO 42, YUE 0. Frequency is a subtitle surface-form rank, not a lemma frequency or CEFR level; the highest-ranked listed form is used for prioritization within provisional bands. Cantonese uses editorial order, not Mandarin frequency. Cifu was inspected but no GPL-licensed records are bundled.
- No dictionary data or proprietary wordbook is copied. The initial word selection is editorial and subsequently matched against frequency evidence, not extracted as a full corpus syllabus.
- Future releases should first define independent language-specific frequency/educational lists, validate licenses, align lemmas and senses, verify collocations and examples independently, and only then extend the released set. Do not inflate item counts by counting inflections as independent lexemes.

## Learning flow

Vocab tab: cumulative level, search by headword/Japanese/reading/forms, status, recommended new vocabulary with next-lesson priority and daily capacity. The existing Review scheduler remains the only scheduler; mode cards have deterministic IDs and shared stable word tags. New suggestions respect global pending new cards and overdue reviews, up to ten candidates. Manually adding additional mode cards is explicit and uses the normal review limits.

Recognition (term → meaning), production (Japanese → spelling, optional typed recall), listening (TTS → meaning), inflection (lemma/features → form) have distinct cards and histories. The review result is self-rated; exact typed comparison is a hint, not automatic grading. Retention is a heuristic (last Good/Easy, scheduled interval at least 21 days, not due), not a probability estimate. Self-declared known forms used for reading coverage remain separate; review results do not silently mark an entire lemma family known.

Existing chat/manual basic cards with an unambiguous exact lemma and compatible central meaning can be linked via tags while preserving ID, text, schedule and logs. Ambiguous senses, inflected surface cards and duplicate legacy cards are kept independent. Lesson vocabulary gets a matching core ID only when form and gloss match uniquely; otherwise a separate stable lesson-derived entry is used. No loss of personal cards. Existing synchronization transports cards/tags/logs; independently created standard mode cards share deterministic IDs. Legacy cards independently linked on two devices can still have different IDs and require explicit review rather than destructive automatic merging.

Settings moves from sixth tab to Today toolbar so iPhone keeps five primary tabs. Today and Lessons link directly to vocabulary. The core file is in the existing bundled content folder, no live network needed.

## Checks

```sh
node vocabulary/build.mjs
node vocabulary/build.mjs --check
node --test vocabulary/compiler.test.mjs
swift test
```

CI extends the existing Node checks; Swift tests cover catalog decoding, stable card identity, conservative sense matching, enrollment preserving history, daily pending budget. Structural verification of all entries and four negative cases was run during authoring. Native audio, iOS UI and full Swift test suite require Apple CI/device validation.

## Deferred

5,000 entries per language, independent dictionary and expert review, richer sense inventories and corpus-derived syllabus, full Cantonese corpus integration, actual proficiency calibration, FSRS, handwritten vocabulary-specific answer input, contextual cloze, and automatic review-to-reading mastery updates remain future work. This PR delivers the data and app integration foundation without claiming commercial-wordbook quality.

## Reliability patch

The 250 stable entry IDs and 188 exact-form frequency matches remain unchanged. Corrections to Swedish supinum labels, Finnish comparative forms and selected usage notes do not constitute independent review. The report now explicitly records the number of draft and independently reviewed entries and the provisional per-level counts. Existing user-created SRS cards are retained; edits to source metadata do not automatically rewrite saved cards.

## Editorial screening (V5 phase 2)

All 250 entries received a preliminary AI editorial screen of central gloss, example and Japanese translation; 38 entries were adjusted and 9 have scoped external reference records. This is not independent dictionary/native review. All entries remain ai_draft. The input ledger is vocabulary/review/records.json; vocabulary/audit.mjs validates IDs and exact snapshots, and build.mjs emits a normalized lexicon and a review report. The app continues reading the flat, backwards-compatible core.json; optional editorial_review metadata is shown in word details. No existing card is overwritten. See docs/VOCABULARY_REVIEW_PHASE2.md for residual gaps and tests.

## V6 batch 01

The catalog now includes 375 entries (75 per language; 45 cumulative A0–A1). The original 250 are unchanged except for editorial order. New entries are in `batches/v6-01/` with a topic and educational selection reason. The compiler rejects duplicate lemmas in beginner batches, invalid topics and invalid levels, and generates `expansion-report.json`. The new 125 entries are original AI-authored drafts, not frequency-checked or independently reviewed. Existing evidence (188 surface matches) is unchanged. See [V6 plan](../docs/V6_BEGINNER_VOCABULARY.md).

## V6 batch 02

The catalog now contains 525 entries (105 per language, 75 through A1). Batch 02 adds 30 per language: numbers 3–10, weekdays, telling time, family, body parts, daily routines and basic connective words. All 150 are original AI drafts; frequency and independent review remain unverified. Batch counts are generated automatically. All 375 previous entries are preserved except editorial order. Existing 188 surface-rank matches and 250 review records are unchanged.

## V6 batch 03

The catalog now contains 775 entries (155 per language, 125 cumulative through A1). Batch 03 adds 50 per language: language-specific numbers and calendar/time expressions, food, places, transport, descriptions, routine actions, requests and connectors. All 250 entries are original AI drafts, with frequency and independent review unverified. All 525 earlier entries are preserved except editorial order. Existing 188 surface-rank matches and 250 editorial screening records remain unchanged.
