# Support Integration

AirSpace uses the iChaseU walnut portal for in-app help, announcements, agreements, contact channels, and update checks. The integration is read-only and anonymous; it does not use user accounts, JWT, or device sessions.

## Client

`Sources/AppBundle/network/WalnutClient.swift` calls the public portal API:

| Feature | Endpoint |
| --- | --- |
| Help documents | `GET /portal/docs`, `GET /portal/doc/:slug` |
| Announcements | `GET /portal/activities`, `GET /portal/activity/:slug` |
| Agreements | `GET /portal/agreements`, `GET /portal/agreement/:slug` |
| Contact channels | `GET /portal/contacts` |
| Update check | `GET /portal/versions/check` |

Every request sends:

- `X-App-Code: air-space`
- `X-Platform: macos`
- `X-Locale` and `Accept-Language`: `zh-CN` or `en`

The default base URL is `https://walnut.ichaseu.com`. Set `WALNUT_BASE_URL` in the environment to point a development build at another gateway.

The gateway serialises portal responses in snake_case. `WalnutClient` uses `JSONDecoder.keyDecodingStrategy = .convertFromSnakeCase`; do not remove it.

## Update check

The client sends its current integer version code and checks the stable channel. When an update is available, it shows the release notes (across all newer versions when several are returned) and opens the preferred HTTPS download for the current Mac architecture: the Walnut R2 mirror when a ready mirror exists, otherwise the GitHub direct link. A separate **Download Directly from GitHub** button is offered whenever the preferred link is not GitHub itself. GitHub releases appear in the portal after the release source is configured and the signed manifest has been verified. See [release.md](./release.md#walnut-release-configuration) and [release notes](./release.md#release-notes-and-changelog).

## UI

`Sources/AppBundle/ui/support/SupportWindow.swift` contains the Support window. The menu bar panel exposes it through **Help & Support** and **Check for Updates**. The window is opened by the `supportView` scene declared in `Sources/AirSpaceApp/AirSpaceApp.swift`.

## Platform data

The portal identifies the app by `app_code = air-space` under `org_code = ichaseu`. The current registration has:

- an active `app` row with login and registration disabled;
- zh-CN and en `app_profile` rows;
- a `getting-started` document in both locales;
- a GitHub Issues contact channel in both locales.

Agreements are platform content. Templates that are not bound to any app are visible to every app, so AirSpace currently sees the generic iChaseU agreement templates. To show only AirSpace-specific terms, publish and bind separate templates in the portal admin instead of filtering them in the client.

The portal admin has an `app.air-space` permission node under `app-scope`. Assign it to non-super-admin roles and refresh the admin permission cache before those roles can manage AirSpace data.

## Current decisions

- **Agreements:** keep the platform default for now. The Agreements tab shows the unbound iChaseU templates until AirSpace-specific templates are published and bound.
- **Release source:** `ShermanTsang/AirSpace` is registered and enabled in the production portal. A published, signed stable release is still required before update checks can return an available version.
