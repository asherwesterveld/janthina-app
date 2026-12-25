# Security & Privacy Policy

## Reporting a Vulnerability

If you discover a security issue, please report it privately via GitHub Security Advisories on the repository instead of opening a public issue. Include steps to reproduce and affected versions/platforms.

## Data Storage & Network Security

- **Access tokens:** Stored in platform secure storage (`flutter_secure_storage` — Android Keystore / iOS Keychain), never in SQLite or URLs persisted on disk.
- **Cleartext traffic & TLS:** Android `network_security_config.xml` trusts both system and user-installed certificates for homelab TLS and permits cleartext HTTP (`cleartextTrafficPermitted="true"`) so self-hosted/LAN/Tailscale Jellyfin servers and `http://` podcast RSS feeds work. HTTPS is recommended for remote connections.
- **External links & OPML:** All external URLs and imported OPML feed URLs are validated with `isSafeHttpUrl()` (`http`/`https` with a non-empty host) before launching or subscribing.

## Optional Third-Party Services

Janthina has **no analytics, ads, or telemetry**. The only optional external APIs are:

| Service | Purpose | Setting to Disable |
| :--- | :--- | :--- |
| [LRCLIB](https://lrclib.net) | Time-synced lyrics fallback when Jellyfin has none | Settings → Privacy → Online lyrics fallback |
| Deezer / iTunes | 30s previews, new releases, related artists, podcast search | Settings → Privacy → Music discovery & previews |
| MusicBrainz | Upcoming artist concerts | Settings → Privacy → Music discovery & previews |
