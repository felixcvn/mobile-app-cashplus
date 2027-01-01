# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Primary: young active professionals who use myBCA as their main payment app (payments, transfers, QRIS). They want to know their total spending without keeping a spreadsheet, are willing to fix a wrong category but not re-enter amounts, and are highly sensitive about banking data privacy.

Secondary: small-business owners who separate personal and business spending in a simple way and need a quick summary of business expenses.

## Product Purpose

Tilik (internal project name RapiCash) turns myBCA transaction notifications into draft transactions the user reviews before they are recorded, so spending is tracked without typing each transaction. It also tracks installment and pay-later bills (GoPayLater, ShopeePinjam, YUP, TikTok PayLater, credit cards) with their due dates.

Success means: drafts appear in the review list within 10 seconds of a notification, at least 70% of detected transactions get confirmed, and zero raw notifications are ever stored.

## Positioning

It reads notifications on the device and never connects to a bank account. It never asks for or stores PIN, OTP, CVV, or full card numbers, and it discards raw notification text after parsing.

## Operating Context

Android only (Flutter UI plus a native Kotlin notification listener). Used several times a day, briefly: a notification arrives, the user confirms or fixes the draft, and checks totals. Core functions must work offline after sign-in. Sign-in is required and data syncs per account to Cloud Firestore so it follows the user to a new device.

## Capabilities and Constraints

- Reads notifications only from an allow-list: `com.bca.mybca.omni.android` (primary), Gmail and Outlook (email previews, always needing review). Anything else is ignored without being read.
- On-device parsing of Rupiah amounts and categories; a failed amount parse creates no transaction.
- Deduplication by fingerprint within a 60-second bucket; at most 200 open drafts; dismissed drafts kept for 30 days.
- Manual entry, receipt OCR (fully on-device, text discarded), review with confirm, edit, delete.
- Dashboard over confirmed transactions only: today, this month, 7 days, custom range, top categories, 7-day trend, deterministic recommendations.
- Installment bills: platform name, this month's amount, due date, mark as paid. Scheduled reminders (14, 7, 3, and 0 days before due) are planned for a later release.
- Local data encrypted with `EncryptedSharedPreferences` and Android Keystore. No raw notification text is stored, uploaded, or logged.
- The app makes no payments and performs no financial actions. It is not a bank app.
- No analytics SDK, CSV export, custom-category UI, or budget feature.

## Brand Commitments

- Name is `Tilik` (renamed from `Cash+` on 1 Jan 2027; internal project name RapiCash). Logo: eye with `Rp` (asset: `assets/icon/icon.png`, adaptive foreground `assets/icon/foreground.png`).
- Voice: plain Indonesian, concrete, never hype. It always makes clear that the app reads notifications, not bank accounts.
- Visual world: neo-brutalism, chosen by the user on 1 Jan 2027 — solid color blocks, thick black outlines, hard offset shadows, bold display numerals. It must make important amounts and actions stand out at a glance (the user rejected two earlier looks as flat and hard to scan).
- The green success snackbar (`#2FBF71`) stays at the top of the screen.

## Evidence on Hand

- `RapiCash_PRD_MVP.md`: product requirements, sample notification format, acceptance criteria.
- `README.md`: shipped feature list and architecture.
- Working app with screens for splash, sign-in and sign-up, onboarding, dashboard, review, history, installment bills, transaction edit, and settings. Screenshots can be captured from the Android emulator.
- No user research, testimonials, or usage data exists. Do not invent any.

## Product Principles

1. Privacy is the product: nothing raw is kept, and the interface should make that legible without lecturing.
2. The user confirms; the app proposes. Nothing is recorded without a human decision.
3. Amounts must be readable at a glance and never distinguished by color alone.
4. Be fast for the few-seconds visit: confirm a draft or check a total in one or two taps.

## Accessibility & Inclusion

All transaction actions carry screen-reader labels, contrast targets WCAG AA where possible, and amounts are never differentiated by color alone.
