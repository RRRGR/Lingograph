# AGENTS.md

## Project overview

This project is an iOS/iPadOS language-learning app.

The app combines:

- Anki-like spaced repetition
- Structured language lessons
- Handwritten answers on iPad
- AI grading for written answers
- Chat-based vocabulary and sentence lookup
- One-tap creation of review cards from lessons, mistakes, and chat

The MVP targets iPhone and iPad with a shared codebase and shared data model.
iPad should be optimized for handwriting and lessons.
iPhone should be optimized for quick chat, vocabulary capture, and review.

Initial MVP languages:

- Cantonese
- German
- Korean
- Swedish
- Finnish

Initial learning level target:

- Beginner to B2 (core curricula, not a comprehensive CEFR certification course)

## Engineering rules

- Prefer simple, maintainable code over clever abstractions.
- Keep business logic separate from UI code.
- Use clear domain models for Language, Course, Lesson, Exercise, Card, ReviewLog, and Attempt.
- AI calls must go through an injectable service/client so they can be mocked in tests.
- Do not hard-code API keys or secrets in the app.
- Keep iPhone and iPad experiences adaptive, not separate apps.

## Testing rules

- Add or update tests for every meaningful behavior change.
- Write unit tests for:
  - SRS scheduling
  - Card creation
  - Lesson progress
  - AI grading response parsing
  - Chat-to-card conversion
  - Course/content loading
- Mock AI/network/storage dependencies in tests.
- Do not rely on live AI API calls in automated tests.
- Before finishing a task, run the relevant test suite and report what passed or failed.

## UI rules

- Use a clean, focused UI suitable for daily language study.
- Prioritize fast review, low friction card creation, and clear feedback after answers.
- Use adaptive layouts so the same features work on both iPhone and iPad.
- On iPad, make handwriting and lesson work feel first-class.
- On iPhone, make chat lookup and quick review feel first-class.
