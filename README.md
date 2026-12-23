<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/readme-header-dark.png">
  <img alt="kwtSMS for Supabase" src=".github/assets/readme-header-light.png">
</picture>

<h1 align="center">kwtSMS for Supabase</h1>

<p align="center">
  SMS gateway integration for Supabase using <a href="https://www.kwtsms.com">kwtSMS</a>
</p>

<p align="center">All kwtSMS integrations: <a href="https://www.kwtsms.com/integrations/">kwtsms.com/integrations</a></p>

<p align="center">
  <a href="https://github.com/kwtsms/kwtsms-supabase/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License"></a>
  <a href="https://supabase.com"><img src="https://img.shields.io/badge/Supabase-Edge_Functions-3FCF8E?logo=supabase&logoColor=white" alt="Supabase"></a>
  <a href="https://deno.land"><img src="https://img.shields.io/badge/Deno-TypeScript-000000?logo=deno&logoColor=white" alt="Deno"></a>
  <a href="https://www.kwtsms.com"><img src="https://img.shields.io/badge/kwtSMS-Gateway-FFA200" alt="kwtSMS"></a>
  <img src="https://img.shields.io/badge/i18n-EN%20%7C%20AR-blueviolet" alt="Languages">
</p>

---

## About kwtSMS

[kwtSMS](https://www.kwtsms.com) is a Kuwait-based SMS gateway providing A2P (application-to-person) messaging across 200+ countries. It supports transactional and promotional sender IDs, Arabic and English messages, and a REST/JSON API for programmatic SMS delivery.

This integration connects kwtSMS to your Supabase project, replacing the default SMS provider for phone authentication and adding event-driven SMS notifications through a simple queue-based architecture.

## Features

- **Phone OTP login** using the Supabase Auth Send SMS Hook
- **Event-driven notifications** through an `sms_queue` table (INSERT to send)
- **Multilingual templates** with `{{placeholder}}` support (English and Arabic)
- **Customer and admin recipients** from a single queue
- **Phone normalization** with Arabic digit conversion, prefix stripping, and country code prepend
- **Message cleaning** strips emoji, hidden characters, and HTML tags before send
- **Balance, sender ID, and coverage sync** cached locally, updated daily
- **SMS audit log** with full API response history
- **Gateway test mode** for development: queued, not delivered; credits held until you delete them from the Sending Queue

## Architecture

```
Supabase Auth ──> sms-auth-hook ──> kwtSMS API
                                        ^
App / DB ──> sms_queue table            |
                 |                      |
           pg_cron (30s) ──> send-sms ──┘

sms-admin ──> settings, templates, logs
sms-cron  ──> daily balance/coverage sync
```

Four Edge Functions, five database tables, PL/pgSQL triggers for normalization and template rendering, and pg_cron for queue processing.

## Quick start

### Prerequisites

- Supabase project (local or hosted)
- [Supabase CLI](https://supabase.com/docs/guides/cli) installed
- [kwtSMS account](https://www.kwtsms.com) with API access

### Install

1. Clone this repo:

   ```bash
   git clone https://github.com/kwtsms/kwtsms-supabase.git
   cd kwtsms-supabase
   ```

2. Link to your Supabase project:

   ```bash
   supabase link --project-ref <YOUR_PROJECT_ID>
   ```

3. Run database migrations:

   ```bash
   supabase db push
   ```

4. Set your kwtSMS credentials:

   ```bash
   supabase secrets set KWTSMS_USERNAME=your_api_username
   supabase secrets set KWTSMS_PASSWORD=your_api_password
   supabase secrets set SEND_SMS_HOOK_SECRET=v1,whsec_your_secret_here
   ```

5. Deploy Edge Functions:

   ```bash
   supabase functions deploy
   ```

   > **Never deploy with `--no-verify-jwt`.** `send-sms` and `sms-cron` read the caller's role from the token and rely on Supabase to check its signature, so with this flag they accept an unsigned token. Only `sms-auth-hook` (checks the hook signature itself) and `sms-dashboard` (checks the signed-in admin itself) run without that check, and `supabase/config.toml` already sets this for them.

6. Enable the Send SMS Hook in the Supabase Dashboard:
   - Go to **Authentication > Hooks > Send SMS**
   - Select HTTP and enter the `sms-auth-hook` function URL

   Supabase Auth waits 5 seconds for the hook, so the function waits for kwtSMS at most 4 seconds. If no answer arrives in that time, sign-in returns an error and the log row shows `UNKNOWN_OUTCOME`. A code may still arrive on the phone, but it will not work; ask the user to request a new one.

### Send an SMS

Queue an SMS with a template:

```sql
INSERT INTO sms_queue (phone, template_slug, variables, language)
VALUES ('965XXXXXXXX', 'order_confirmed', '{"order_id": "1234"}', 'en');
```

Or call the RPC function:

```typescript
const { data } = await supabase.rpc('send_sms', {
  p_phone: '965XXXXXXXX',
  p_template_slug: 'order_confirmed',
  p_variables: { order_id: '1234' },
  p_language: 'en'
})
```

### Who can queue messages

Server code using the `service_role` key, database triggers you write, and admins (`app_metadata.kwtsms_admin = true`) can queue messages. A signed-in ordinary user cannot, so call `send_sms` from your server or a trigger.

A trigger you write queues messages no matter who caused it. If it runs on a table your users can write to, they can make it send SMS with your credits, so check the values it uses (above all the phone number) and limit who can write and how often.

If your app must let any signed-in user queue messages to customers, turn it on. It is off by default, and it lets those users send any text to any number with your credits. Anonymous sign-ins are still refused:

```sql
update sms_settings set allow_user_send = true where id = 1;
```

The queue processor picks up pending rows every 30 seconds, normalizes the phone number, cleans the message, and sends it through the kwtSMS API.

## Default templates

| Slug | English | Arabic |
|------|---------|--------|
| `auth_otp` | Your verification code is: `{{otp}}` | رمز التحقق الخاص بك هو: `{{otp}}` |
| `order_confirmed` | Your order #`{{order_id}}` has been confirmed. | تم تأكيد طلبك رقم #`{{order_id}}`. |
| `order_shipped` | Your order #`{{order_id}}` has been shipped. | تم شحن طلبك رقم #`{{order_id}}`. |
| `order_delivered` | Your order #`{{order_id}}` has been delivered. | تم توصيل طلبك رقم #`{{order_id}}`. |
| `order_cancelled` | Your order #`{{order_id}}` has been cancelled. | تم إلغاء طلبك رقم #`{{order_id}}`. |
| `payment_received` | Payment of `{{amount}}` received. Thank you. | تم استلام دفعة بقيمة `{{amount}}`. شكرا لك. |
| `welcome` | Welcome to `{{app_name}}`! | مرحبا بك في `{{app_name}}`! |

Templates are editable through the `sms-admin` Edge Function and can be reset to defaults at any time.

## Admin API

The `sms-admin` Edge Function exposes these endpoints (requires your project's `service_role` key):

| Method | Path | Description |
|--------|------|-------------|
| POST | `/login` | Test credentials, save to settings |
| GET | `/settings` | Get settings (credentials masked) |
| PUT | `/settings` | Update gateway settings |
| GET | `/templates` | List all templates |
| PUT | `/templates/:slug` | Update a template |
| POST | `/templates/:slug/reset` | Reset a template to default |
| POST | `/templates/reset` | Reset all templates |
| GET | `/logs` | Paginated SMS log |
| DELETE | `/logs` | Clear logs |
| GET | `/balance` | Get cached balance |
| POST | `/balance/sync` | Sync balance from kwtSMS |
| POST | `/test-gateway` | Send a test SMS |

## Who can open the dashboard

The `sms-dashboard` function opens only for admins you choose. Until you add one, nobody can sign in.

**Recommended:** set `app_metadata.kwtsms_admin` to `true` on a Supabase Auth user. Only `service_role` can set it. In the SQL editor:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"kwtsms_admin": true}'
where email = 'you@example.com';
```

Fallback: list emails in the `KWTSMS_ADMIN_EMAILS` secret (comma separated, any case). Only a confirmed email counts.

```bash
supabase secrets set KWTSMS_ADMIN_EMAILS=you@example.com,colleague@example.com
```

> **Warning:** if email confirmation is turned off in your project, every new account counts as confirmed. A stranger can then register a listed address that has no account yet and become admin. Do not use the list in that case. Otherwise, list only addresses of users that already exist.

`user_metadata` is never used, because users can edit it themselves.

### Upgrading from 1.2.1 or earlier

1. Add your admin (above) before you upgrade.
2. Run `supabase db push`, then `supabase functions deploy` right after it.
3. Messages still `processing` during the upgrade are marked `failed` with `UNKNOWN_OUTCOME` and are not sent again. Check the kwtSMS archive before sending them again.
4. Signed-in users can no longer queue messages. If your app relies on that, see [Who can queue messages](#who-can-queue-messages).

## License

MIT
