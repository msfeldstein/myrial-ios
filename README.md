# Myrial iOS Wrapper

A minimal native iOS `WKWebView` wrapper for Myrial that removes iOS Safari's keyboard form accessory bar (`^ v ✓`), auto-discovers your server via Bonjour on Wi-Fi, and seamlessly switches to your remote/Tailscale URL when away from home.

## Features
- **No keyboard accessory bar:** Suppresses `WKContentView.inputAccessoryView` so the message box sits right above the keyboard.
- **Bonjour auto-discovery (`_myrial._tcp`):** Automatically finds Myrial on home Wi-Fi, saves both the local address and optional `remote=` TXT record (e.g. Tailscale URL), and auto-connects on first launch.
- **Home + Away failover:** Uses the fast local URL on home Wi-Fi and automatically fails over to your remote/Tailscale URL when you're away.
- **Native polish:** Persistent cookies, adaptive dark/light launch screen (`#0c131d`), Share/Save sheet for downloads, Safari sheet for external links, JS dialogs, and local/Tailscale TLS support.

## Enabling Bonjour on the Raspberry Pi (Avahi)
Since Myrial runs inside Docker, add one small Avahi service file on the Pi at `/etc/avahi/services/myrial.service`:

```xml
<?xml version="1.0" standalone='no'?>
<!DOCTYPE service-group SYSTEM "avahi-service.dtd">
<service-group>
  <name>Myrial</name>
  <service>
    <type>_myrial._tcp</type>
    <port>8103</port>
    <txt-record>scheme=http</txt-record>
    <txt-record>remote=https://your-pi.tailnet.ts.net:9103</txt-record>
  </service>
</service-group>
```

Avahi picks it up automatically (or run `sudo systemctl reload avahi-daemon`).

## Option 1: Free ($0) Wireless Install via SideStore / AltStore
1. Push this folder to a GitHub repo.
2. Run **Build Unsigned IPA (SideStore / AltStore)** in GitHub Actions.
3. Download `Myrial-unsigned.ipa` on your iPhone and install via **SideStore** (or AltStore).

## Option 2: TestFlight Wireless Install ($99/yr Apple Developer Account)
No local Mac or `.p12` certificate needed — Xcode cloud-signs and uploads directly to TestFlight.
1. In **App Store Connect → Apps**, create an iOS app with your Bundle ID (e.g. `com.yourname.myrial`).
2. In **App Store Connect → Users and Access → Integrations → App Store Connect API**, generate an **Admin** or **App Manager** key and download the `.p8` file.
3. Add these **GitHub Repository Secrets**:
   - `APPLE_TEAM_ID`: Your 10-character Apple Developer Team ID
   - `APP_BUNDLE_ID`: Your Bundle ID
   - `ASC_KEY_ID`: The API Key ID
   - `ASC_ISSUER_ID`: Your App Store Connect Issuer ID
   - `ASC_PRIVATE_KEY`: Full text of the `.p8` file
   - `MYRIAL_URL` *(optional)*: Default local URL
   - `MYRIAL_REMOTE_URL` *(optional)*: Default remote/Tailscale URL
4. Run **Build & Upload to TestFlight** in GitHub Actions, then install from the **TestFlight** app on your iPhone.
