# Changelog

## [Unreleased]

## [1.3.0] - 2026-12-30

- The dashboard shows a notice when kwtSMS refuses the saved API username or API password.
- Bug fixes.
- Upgrade: run `supabase db push`, then deploy the functions again.

## [1.2.2] - 2026-12-24

- Decimal credit values are kept.
- The dashboard opens only for admins you choose. Add your admin before you upgrade.
- `send_sms()` from a signed-in user of your app is off by default. To keep it, set `allow_user_send` to true in `sms_settings`.
- The dashboard page is now at addins.kwtsms.com/supabase.
- Bug fixes.
- Upgrade: run `supabase db push` once, then deploy the functions again right after it. Messages still `processing` at that moment are marked `UNKNOWN_OUTCOME` and are not sent again.

## [1.0.0] - Unreleased

### Added
- Phone OTP authentication through the Supabase Auth Send SMS Hook.
- Event-driven SMS notifications and a `send_sms()` function.
- English and Arabic templates with 7 defaults.
- Customer and admin recipients.
- Cached balance, sender IDs and coverage with daily sync.
- SMS audit log.
- Admin API.
- Test mode and a global on/off switch.
- Integration name and version sent with requests.
