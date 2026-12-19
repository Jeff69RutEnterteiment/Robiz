# Robiz — offline alpha

This repository contains an offline-friendly, single-player build based on the recovered Robiz alpha HTML.

## Run locally

1. Download `index.html` from this repository.
2. Open it in a modern browser (Chrome, Edge, or Firefox).
3. For the best experience, use a desktop browser with WebGL enabled.

The game includes local NPC bots and saves supported settings/progress in the browser's local storage. Online rooms and AI capability integrations are unavailable in this standalone build. The external Google Fonts links were removed so the page does not need them to load.

## Important

This is an alpha build, not the original final version of Robiz. Some features may be incomplete or behave differently from the original hosted game. The administrator login from the source build has been disabled in this public copy.


## Accounts

The public offline build now has local account registration and login. Usernames are unique within this browser profile; passwords are stored as salted PBKDF2 hashes. Each account gets separate local game data.

**Limitations:** these are browser-local accounts, not online accounts. They do not sync between devices or browsers, and clearing site data can remove them. A real shared account system needs a server-side authentication service and database. Do not reuse an important password here.


## Supabase accounts

The game now uses Supabase Auth for email/password registration and login, and the `robiz_profiles` table for unique game nicknames. The public publishable key is configured in `index.html`; this key is intended for browser use and is protected by the database's RLS policies.

To finish setup:
1. Run all of `supabase/setup.sql` in the Supabase SQL Editor.
2. In Authentication → URL Configuration, add the deployed game's URL to the allowed redirect/site URLs.
3. In Authentication → Providers → Email, choose whether email confirmation is required. If it is enabled, users must confirm their email before their first login.
4. The project owner must create the administrator Auth user and set `raw_app_meta_data.role = 'admin'` for that user's exact email using the commented SQL in `supabase/setup.sql`.
5. Sign out and sign back in after changing the role so Supabase issues a fresh session token.

The admin role is read only from the verified Supabase Auth `app_metadata` claim. Never place a service-role/secret key or an administrator password in this repository. This browser integration requires an internet connection and is no longer fully offline. Local game progress is still stored in the browser; this change does not yet synchronize progress between devices.

This is an alpha integration and has not yet been browser-tested end-to-end.
