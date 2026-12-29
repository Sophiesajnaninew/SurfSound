# Surf Sound — Draft 3 (0.3.0)

This contains the full Xcode project and source, assets, Supabase configuration, and database SQL. Keep the entire unzipped folder together. It targets iOS 17 or newer. Use a current Xcode (the pinned Supabase Swift v2.56.0 SDK requires Swift 6.1 or newer). No GoogleSignIn package, GoogleService-Info.plist, or native Google iOS OAuth client is required for this browser-based login.

## Open the project

1. Unzip the download.
2. Open `SoundSurf.xcodeproj` in Xcode. Let Swift packages resolve.
3. Select the SoundSurf scheme and an iPhone simulator, then press Run. Guest mode should work without a Supabase account.
4. If running on a physical iPhone, choose your Apple developer team in Signing & Capabilities. The existing bundle identifier is `org.riverconsulting.SurfSound`. Keep it if you already own it; if your friend will own and publish the app, choose their team's unique identifier before submission. This does not alter the callback URL for this implementation.

## Quick Google login setup (one-time)

### 1. Supabase project

Go to https://supabase.com/dashboard. Sign up or sign in, create an organization if needed, then create a project named Surf Sound. Use a separate project from other apps. Keep the database password somewhere safe; it does not belong in Xcode.

Open Authentication > Sign In / Providers (sometimes simply Providers) > Google. Copy the callback URL shown there. It normally looks like:

```
https://YOUR-PROJECT-REF.supabase.co/auth/v1/callback
```

### 2. Google Cloud OAuth

Go to https://console.cloud.google.com/ and select or create a project named Surf Sound.

Go to Google Auth Platform. Complete the Branding screen (app name Surf Sound, support email, developer contact). Choose External under Audience if you want friends or other Google accounts to be able to sign in. If the project is in Testing and Google asks for test users, add the Google accounts that will test it.

Under Data Access, only basic OpenID Connect identity scopes are needed: `openid`, email and profile. No Drive, Gmail, or other sensitive Google permissions are needed. If the list starts empty, no extra API scopes are required for this implementation; Google requests basic identity during login.

Go to Clients > Create client. Choose **Web application**, NOT iOS. Name it Surf Sound Supabase.

Under Authorized redirect URIs, paste the exact HTTPS callback copied from Supabase. Browser-based native OAuth does not need a JavaScript origin. Create the client, and copy its client ID and client secret privately.

### 3. Enable Google in Supabase

Return to the Google provider in your Surf Sound Supabase dashboard. Enable it, paste the Web application client ID and secret, and save. The secret stays in Supabase; never put it into Swift, email, or chat.

Open Authentication > URL Configuration. Add this exact value to Redirect URLs:

```
surfsound://auth-callback
```

Save. The app explicitly sends that redirect URL. Site URL is separate; use your real website URL if you have one, and leave the existing default for local testing if you don't. Do not enter the custom app URL in Google's Authorized redirect URIs: Google redirects to Supabase, and Supabase redirects to the app.

### 4. Connect Xcode

In Supabase, open Connect or Project Settings > API Keys. Copy the project URL (`https://...supabase.co`) and the **publishable key** (starts with `sb_publishable_`). This app intentionally accepts only the current publishable key format.

In Xcode open `SoundSurf/BackendConfig.swift` and replace the two placeholder strings:

```swift
static let projectURL = "https://YOUR-PROJECT-REF.supabase.co"
static let publishableKey = "YOUR-SUPABASE-PUBLISHABLE-KEY"
```

Leave the quotation marks and the redirect URL alone. Do not use a service_role, sb_secret_, or database password.

### 5. Set up saved beaches

In Supabase, open SQL Editor > New query. Copy the full contents of `supabase/schema.sql` from this folder into the editor and click Run. This creates one bookmark table with row-level security; each signed-in user can read, create, change and delete only their own bookmarks.

### 6. Test

Run the app again in the iPhone simulator. Tap Continue with Google and complete Google's browser consent screen. The app should return to the homepage; confirm the user appears in Supabase Authentication > Users.

- Search for "Ditch" and select Ditch Plains. Bookmark it and open Saved beaches via Home or Profile.
- Search for an additional beach not in the initial list, save it, and confirm it opens from Saved beaches.
- Return to Home, then Profile, Settings, and Help repeatedly. No nested navigation stack should exist.
- Log out from Profile, close and reopen the app, then sign back in with the same Google account; both bookmarks should return. Remove one; confirm the deletion persists.
- Sign in with a different Google account; the first account's bookmarks and local profile should not appear.
- Test canceling Google sign-in. It should leave you on the current screen.
- Try guest mode without credentials or internet. Curated suggestions, photos and local guest favorites should work.
- In Profile, choose a photo, change your skill level, and test permission management under Settings.

If Google shows `redirect_uri_mismatch`, match the Google client's authorized redirect URI exactly to the HTTPS Supabase callback in Step 1. If the browser returns to a website rather than the app, check the Supabase Redirect URLs entry and the `surfsound` scheme in Info.plist. If the bookmark button reports an error, check that schema.sql ran in the same Supabase project and that internet is available.

## What is implemented

- "Surf Sound" brand and display name, cream launch screen and app icon using the supplied logo.
- Five curated popular surf beaches, not a live popularity ranking: Waikiki, Huntington, Malibu Surfrider, Cocoa, and Cape Hatteras.
- Live debounced Apple Maps beach search suggestions, plus instant local results for the curated and original New York beaches. Searched beaches without known coastline orientations do not receive an assumed wind-direction bonus.
- One persistent home/profile header, no nested navigation stacks, and fully stored bookmark records (including searched beaches).
- Supabase Google OAuth, session restoration and local-device sign-out. Guest bookmarks persist on device; signed-in bookmarks require successful Supabase writes and cache the last synced collection on device. Guest and signed-in data are separate. Profile name, skill and photo remain device-local; notification permission is available but automated alerts are not implemented.
- Bundled ocean-only photographs from NOAA, so image loading does not depend on an API. They are illustrative and not location-specific or current-condition images. No Wikipedia town image search.
- Weather and marine data still come directly from Open-Meteo; no weather proxy or custom backend server is required by this version for noncommercial testing. Check Open-Meteo terms and commercial plan requirements before production use.
- Forecast estimates are not safety guarantees. Always use local official warnings, lifeguards and observations.

## Image credits

The supplied Surf Sound logo belongs to its owner. The following illustrative ocean photos are public-domain NOAA material:

- Large breaking wave — NOAA, https://commons.wikimedia.org/wiki/File:Large_breaking_wave.jpg
- North Pacific storm waves — NOAA, https://commons.wikimedia.org/wiki/File:Wea00816.jpg
- Clipperton Waves — Shannon Rankin / NOAA, https://commons.wikimedia.org/wiki/File:Clipperton_Waves.jpg

## Before App Store release

Google-only sign-in is suitable for development testing. Review Apple's login service requirements (typically add Sign in with Apple or another qualifying option), in-app account deletion, privacy disclosures, and applicable weather API licensing before publication.

References:
- Google login: https://supabase.com/docs/guides/auth/social-login/auth-google
- Redirect URL configuration: https://supabase.com/docs/guides/auth/redirect-urls
- Swift OAuth SDK: https://supabase.com/docs/reference/swift/auth-signinwithoauth
- Apple review guidelines: https://developer.apple.com/app-store/review/guidelines/

Validation in this environment is limited to static checks: there is no iOS SDK/Xcode simulator or configured Supabase project available here. Follow the live test checklist above on your Mac.
