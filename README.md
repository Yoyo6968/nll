# Naam Jap Seva

Next.js 15 + Supabase multi-deity devotional Naam Jap platform.

## Vercel deployment

This repository stores the app source as six base64 chunks so the initial source can be transferred using GitHub's file API. Vercel runs `bash ./install-source.sh` as the install command; it reconstructs the app tree and installs dependencies, then Vercel runs `npm run build`.

## Required environment variables

- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` (or `NEXT_PUBLIC_SUPABASE_ANON_KEY` for legacy compatibility)
- `NEXT_PUBLIC_SITE_URL`

Never commit real Supabase service-role keys or OAuth secrets.

## Google sign-in

Enable Google under Supabase Authentication providers and add the deployed site's `/auth/callback` URL to the allowed redirect URLs. Configure the Google OAuth web client callback as:

`https://<project-ref>.supabase.co/auth/v1/callback`

Google OAuth Client ID and Client Secret must be entered directly in the Supabase dashboard.
