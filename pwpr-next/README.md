# PWPR Whiteboard 3.0 — Next.js development pilot

Use fictional data only until organisational approval. This is not a certified production system.

## GitHub Codespaces
Create a private repository, upload the extracted contents (not the ZIP), then Code > Codespaces > Create codespace. Use Node 22 or later. Run `npm install`, `npm run typecheck`, `npm run build`, then `npm run dev`. Open forwarded port 3000 privately. Without environment variables the app runs in local demo mode. Commit the generated package-lock.json after successful install. Do not commit .env.local. Stop the Codespace when finished.

## Supabase
Create a fresh test project. SQL Editor > New query > paste supabase/schema.sql > Run once. Disable public signup in Authentication settings. Create and confirm the first SM test user in Authentication > Users, copy UUID, then run:

```sql
insert into public.staff(id,name,role,active) values ('REPLACE_UUID','Test Manager','sm',true);
```

Copy .env.example to .env.local and set project URL, publishable key, legacy service-role key (server only), and a strong random REPORT_TOKEN (generate with `openssl rand -hex 32`). Restart dev server. Sign in. SM can create employee accounts with a temporary password; admin must confirm email in Supabase before login. Use secure credential delivery; invitation/reset workflow not implemented. Test as two different accounts. Never expose the service-role key. Configure auth site URL to approved deployed URL.

## Vercel and Google Sheets
Import private repo into approved Vercel project, select Next.js, set the four environment variables in project settings, deploy. Keep development and production databases separate. Create a restricted Google Sheet, Extensions > Apps Script, paste GoogleSync.gs. In project settings add REPORT_URL (https://your-approved-host/api/report), REPORT_TOKEN (same server token), SHEET_ID (ID from URL). Run syncWhiteboard, authorize, then add a time-driven five-minute trigger. Keep script editors restricted. Generated tabs are replaced; use separate tabs for charts. Do not publish the report or share credentials. Report excludes reasons but still contains staff names and statuses.

## Verification and limits
Dependency installation was blocked by DNS in the authoring environment; no Next.js build, live SQL or browser tests were completed. Test RLS with employee, manager, inactive user and unauthenticated user; test AM/PM, recurring dates, full-team finder, private reasons, reporting token rejection and pagination. Availability is planning, not approved leave. Unknown is not available. Headcount is not a safety clearance. Polling every 15 seconds, not push realtime. No formal leave approvals, OIL accrual, duty conflict detection, PWA, equipment maintenance, Excel import, push notifications or historical effective-dated staffing. Audit log records actor/action/time, not before/after values. Account creation uses a privileged server endpoint; production needs rate limiting, secure invitations, MFA/SSO, security review, recovery tests and approval. Deactivation excludes staff from current roster but does not rewrite historical records. Google reporting is a snapshot, not transactional across tabs.

## 3.1 independent leave planning upgrade
Fresh Supabase project: run supabase/schema.sql once. Existing database created from the earlier 3.0 schema: back up and run supabase/upgrade.sql once instead. Do not run both. Not compatible with the separate Lakebase-derived schema.
Use the Leave tab to declare annual and carry-forward entitlement; SM verifies total. Use My status to establish confirmed AM/PM work schedules and reserve Leave. Cancel or move individual half-day sessions in Leave. Database RPC serializes availability changes, validates verified entitlement and checks three-person minimum for new leave. Unknown is not available. Unexpected absences can create shortages. The model is AM/PM only, not continuous time. Work schedule confirmation remains self-service; review with management. No formal HR approval, booking windows, MFA, or full-day atomic rescheduling UI yet. Existing temporary-password onboarding retained. Demo mode is local only. Do not use actual employee data without approval. Build and live SQL tests pending.
