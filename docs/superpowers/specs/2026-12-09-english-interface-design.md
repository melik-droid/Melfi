# English interface

Date: 2026-12-09. Status: built. The owner asked in chat for English versions of the app and the site, a language that follows the device but can be chosen by hand, and a localization setup for the app. This document records what was built.

## Intent

Melfi was Turkish only, with Turkish text written into the code. The owner wants an English version so people outside Turkey can use it, and wants new languages to be cheap to add later.

## Goals

- The whole app is available in Turkish and English: screens, sheets, toasts, notifications, the month-end summary, the CSV export and the file names.
- The language follows the device. Settings > General has a choice of device language, Türkçe and English.
- Dates, month names, weekdays and amounts follow the language. English reads `₺1,250.50` and `Nov 5`; Turkish reads `₺1.250,50` and `5 Kas`.
- The quick-add line understands the words of both languages, whatever the app's language: `3 taksit` and `3 installments`, `dün` and `yesterday`.
- A new language means adding an ARB file and its grammar, not hunting through the code.
- The site already had a Turkish and English toggle; its English is finished too.

## Non-goals

- Languages other than Turkish and English. A device in any other language gets English.
- Translating what the user wrote. Card names, notes and categories the user added or renamed stay as typed.
- Changing the currency. It is ₺ in both languages.
- English web addresses. The paths (`/hareketler`, `/butce`) stay Turkish.
- Right-to-left layouts.

## Approaches considered

1. **Flutter's gen-l10n with ARB files** (chosen). It is the framework's own way, it generates typed getters, it handles ICU `plural` and `select`, and CI can check the generated file is current. The cost is a code-generation step, which the project already has for Drift and icons.
2. **A hand-written map of strings per language.** No generation, but no typed keys, no plural support and no check that the two languages have the same keys.
3. **A third-party package** (easy_localization and similar). More features than needed, and another dependency to keep up.

Turkish is the template language (`app_tr.arb`): the app was written in it.

## Decisions

- **Device language by default.** `AppLanguage.system` follows `PlatformDispatcher.locales`, and the app listens for changes.
- **Strings travel as an `AppLocalizations` argument** into code that has no `BuildContext` (domain, models, notices), so that code stays testable in either language. Code that runs after an `await` takes the strings first, because a widget may be gone by then.
- **Turkish suffixes are code.** Turkish adds endings that depend on a number or month name (`Ocak'ın`, `5'ine`). `lib/l10n/grammar.dart` holds them. English uses ICU `plural` and ordinals instead.
- **Starter rows follow the language.** The database stores names, so a first version wrote them once and a later language change left them behind. `localizeSeed` now renames the cash account and the starter categories (found by their fixed ids) when the language changes and at every launch. It renames only a row whose name is still a starter name in the other language, skips a name another category already has, and replaces keywords only if the user has not edited them. What the user typed is never translated.
- **CSV follows the language.** Turkish spreadsheets expect `;` and decimal commas; English ones expect `,` and decimal points. Dates are `dd.mm.yyyy` in Turkish and ISO in English.
- **Notification channel names** are written in the language of the app when the notice is planned, and notices are planned again when the language changes.
- **The app regenerates nothing at runtime.** The generated `lib/l10n/gen/` is committed, and CI runs `flutter gen-l10n` then fails on a diff.

## Testing

- `test/app/english_test.dart` opens each main screen on a phone and in a wide window, the settings pages and some forms in English, and fails if any text holds a Turkish letter. Test data the user would have written is allowed.
- `localizeSeed` has unit tests for switching both ways, renamed and edited rows, a name clash and repeated runs; an app test checks the starter rows follow the app's language.
- Unit tests cover English dates, amounts, quick-add words, the CSV, the summary document and the seeded categories next to the Turkish ones.
- Tests run in Turkish by default (`test/flutter_test_config.dart`).

## Left for later

- A third language. Besides the two ARB files it needs `Numerals`, a thousand suffix, the date formats in `dates.dart` and a grammar helper if the language has endings.
- English web paths and a language-specific page title.
- Archive documents under `docs/archive/` stay in Turkish.
