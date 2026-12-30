# Myrial iOS Wrapper

A minimal native iOS `WKWebView` wrapper for Myrial that removes iOS Safari's keyboard form accessory bar (`^ v ✓`), handles file downloads, JS dialogs, external links, and local/Tailscale HTTPS servers.

## Features
- **No keyboard accessory bar:** Suppresses `WKContentView.inputAccessoryView` so the message box sits right above the keyboard.
- **Easy URL setup:** Enter your Myrial URL on first launch (or bake it in via the `MYRIAL_URL` GitHub secret). Triple-finger double-tap anywhere—or open **iPhone Settings → Myrial**—to change it later.
- **Native polish:** Persistent session cookies, dark/light launch screen matching Myrial (`#0c131d`), native Share/Save sheet for file downloads, Safari sheet for external links, and local/Tailscale TLS support.

## Option 1: Free ($0) Wireless Install via SideStore / AltStore
1. Push this folder to a GitHub repo.
2. Run the **Build Unsigned IPA (SideStore / AltStore)** workflow in GitHub Actions (runs automatically on push to `main`).
3. Download `Myrial-unsigned.ipa` from the workflow artifacts on your iPhone and open it in **SideStore** (or AltStore).

## Option 2: TestFlight Wireless Install ($99/yr Apple Developer Account)
No local Mac or `.p12` certificate needed — Xcode cloud-signs and uploads directly to TestFlight.
1. In **App Store Connect → Apps**, create a new iOS app record with your unique Bundle ID (e.g. `com.yourname.myrial`).
2. In **App Store Connect → Users and Access → Integrations → App Store Connect API**, generate an **Admin** or **App Manager** key and download the `.p8` file.
3. Add these **GitHub Repository Secrets** (`Settings → Secrets and variables → Actions`):
   - `APPLE_TEAM_ID`: Your 10-character Apple Developer Team ID
   - `APP_BUNDLE_ID`: The Bundle ID you registered in step 1
   - `ASC_KEY_ID`: The API Key ID
   - `ASC_ISSUER_ID`: Your App Store Connect Issuer ID
   - `ASC_PRIVATE_KEY`: Full text contents of the `.p8` file
   - `MYRIAL_URL` *(optional)*: Your Myrial URL to pre-fill on first launch
4. Run the **Build & Upload to TestFlight** workflow manually in GitHub Actions, then install wirelessly from the **TestFlight** app on your iPhone.
