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


## Secure online accounts and administrator access

A Supabase database/auth schema is provided in [supabase/setup.sql](supabase/setup.sql). It enables row-level security and reserves the admin role for server-controlled `app_metadata`; browser clients cannot promote themselves.

The live website is **not connected to Supabase yet**. To finish that safely, the project owner must create a Supabase project and provide the project URL and public anon/publishable key. Never provide or publish the service-role key or an administrator password. Create the admin user through Supabase Auth, then assign its role using the commented SQL statement in `supabase/setup.sql`.
