# Changelog

## [Unreleased]

### Fixed
- Decimal credit values (for example 1.5 credits per SMS) are now kept in the SMS log and cached balance instead of failing. Upgrade step: run `supabase db push` once to apply migration 012.

### Security
- The login code (OTP) is no longer stored in the SMS log. Older rows written by earlier versions still hold it; to clear them, run in the SQL editor: `update sms_queue set message = regexp_replace(message, '[0-9]{4,8}', '***', 'g') where template_slug = 'auth_otp';` and the same on `sms_log`.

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
