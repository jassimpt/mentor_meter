# MentorMeter Flutter

The app uses the same Next.js API as the MentorMeter web app at
https://www.mentormeter.online. It no longer initializes Supabase or requires
Supabase/Google environment keys. Existing Supabase sessions are not compatible;
sign in with an account from the current website.

The default origin is in `lib/core/constants/api_constants.dart`. An alternate
origin can be supplied with `--dart-define=API_BASE_URL=https://your-host.example`
(no `/api` suffix). All API paths below are relative to that origin.

| Feature | Method and endpoint |
| --- | --- |
| Sign in | `POST /api/auth/login` |
| Create account | `POST /api/auth/register` |
| Refresh session | `POST /api/auth/refresh` |
| Current profile | `GET /api/users/me` |
| List/create reviews | `GET`, `POST /api/reviews` |
| Update/delete review | `PUT`, `DELETE /api/reviews/{id}` |
| List/create schedules | `GET`, `POST /api/schedules` |
| Update/delete schedule | `PUT`, `DELETE /api/schedules/{id}` |
| Change schedule status | `PATCH /api/schedules/{id}/status` with `status` |
| Complete schedule and create review | `POST /api/schedules/{id}/complete` with `review_score` |

The shared API client persists access/refresh tokens, sends bearer authentication,
refreshes once on a protected 401, and clears the session when refresh is rejected.
Parallel requests share one refresh. Sign-out clears local tokens (the Next.js
app has no logout/revocation endpoint), dismisses protected routes, and clears
loaded reviews/schedules. Temporary network/server failures preserve the session
for retry. Requests from a previous session cannot populate another account's data.

The Next.js list routes do not support query filters, pagination, or individual
GET routes. The mobile services filter/search/sort/paginate the authenticated
user's returned records locally and use those lists for ID lookups. Dates are
sent as `yyyy-MM-dd`, times as 24-hour `HH:mm`, and decimal review scores are
preserved, including Prisma decimal strings. Schedules include `meet_link` and
`schedule_status`; completion uses the server's combined schedule/review endpoint.
Payment-per-review settings remain local because no payment configuration route
exists in the supplied Next.js app.

Google OAuth and password recovery are unavailable in the supplied Next.js routes.
Google buttons are hidden and password recovery shows an availability message;
neither flow calls the previous authentication provider or a guessed endpoint.
They require corresponding server routes before they can be enabled.

API contract tests use mocked HTTP responses and do not touch production data:

```sh
flutter test --no-pub test/network
```

No device or simulator build is needed for those tests.
