# Melfi

Income and expense tracking. One Flutter code base: an app on the phone and a web app on the computer. Data lives on the device (SQLite); an optional account keeps several devices in sync (new accounts are closed for now). The phone app works offline; the web app keeps its data in the browser but needs a connection to load. The interface is in Turkish or English: it follows the device language, and Settings > General can pick one.

![Özet, the home page](docs/screenshots/home.png)

The web app is at [app.melfi.melik.dev](https://app.melfi.melik.dev). The Android APK is attached to each [release](https://github.com/melik-droid/Melfi/releases).

## Status

Before 1.0. The app is usable but not complete:

- Releases are built for Android and the web. iOS has not been built.
- Only Turkish and English exist. A device set to any other language gets English.

What each version added is in the [changelog](CHANGELOG.md).

## What it does

- Income, expenses, installments and recurring records.
- Bank accounts and cash, with transfers and overdraft.
- Cards: debt, remaining limit, statement and due dates, reminders.
- Loans and personal debts.
- Category budgets.
- Sync between phones and browsers, optional: sign in with a code by e-mail. In a trial, so new accounts are closed for now. It is not end-to-end encrypted; the [privacy page](https://melfi.melik.dev/privacy) says who can read what.
- Month-end summary document, CSV export, backup and restore.
- On the web: a two-pane layout, a command palette (`⌘K` / `Ctrl+K`), `N` for a new expense and `1`–`6` for the pages.

| Movements | Wallet |
|---|---|
| ![Hareketler](docs/screenshots/movements.png) | ![Cüzdan](docs/screenshots/wallet.png) |

| Budget | Dark theme |
|---|---|
| ![Bütçe](docs/screenshots/budget.png) | ![Özet in the dark theme](docs/screenshots/home-dark.png) |

The screenshots show invented data.

## Quick start

Needs [Flutter](https://docs.flutter.dev/get-started/install) 3.50.1.

```bash
flutter pub get
./tool/setup_web.sh        # once, for the web
flutter run -d chrome      # or: flutter run -d android
```

## Documentation

- [Architecture](docs/architecture.md)
- [Development](docs/development.md)
- [Releasing](docs/releasing.md)
- [Motion values](docs/design/motion.md) and [design files](docs/design/)
- [Archive](docs/archive/README.md): specs and plans from the rewrite, in Turkish

## License

[MIT](LICENSE). The Melfi name and logo are not included, and the bundled fonts and icons keep their own licences; see [NOTICE](NOTICE).
