# Provider Hub

A SwiftUI app for iOS 16+ that keeps a list of service providers, each described by a small JSON spec. New providers rest until a check passes, then you move them to Active. It has no third-party dependencies.

## Screenshots

_To be added._

## Get the IPA

Every push and pull request runs [`build-ipa.yml`](.github/workflows/build-ipa.yml). Open the run in the **Actions** tab and download `ProviderHub.ipa` from **Artifacts**. On a pull request, the link is also posted as a comment.

The IPA is unsigned, so iOS won't install it as is. Sign it with your own Apple ID using a sideloading tool such as AltStore or Sideloadly.

To build it yourself on a Mac:

```sh
brew install xcodegen
xcodegen generate
open ProviderHub.xcodeproj
```

## From Resting to Active

1. **Add.** Paste a spec in the Add tab, or fetch one from a URL. It is validated as you type. When it is valid, check the preview and tap **Save to Resting**.
2. **Check.** Open the provider from Resting.
   - **Manual:** tap **Open** to see its reference page in the app. Close it, then tap **Mark passed** or **Mark failed**.
   - **Automated:** tap **Run check**. The reply decides the result (see below).
3. **Move.** After a pass, tap **Move to Active**, or swipe right on the row.
4. **Move back.** Swipe right on an Active row, or open it and tap **Move back to Resting**.

Good to know:

- **Check all** in Active runs every automated provider, one at a time. Manual ones are skipped.
- A provider that fails a later check stays in Active, marked as failed, until you move it.
- Editing anything that affects a check clears the last result, so the provider needs a new check.
- Deleting shows **Undo** for 5 seconds. Past checks stay in History.

## Automated checks

The app sends the provider's spec as JSON with `POST` to its `endpoint` and waits up to 2 minutes. It expects a reply like this:

```json
{ "status": "ok", "message": "Everything works", "reward_detail": "Optional text" }
```

The check passes when the HTTP status is 2xx and `status` starts with `ok` or `created`. Anything else fails, and the app shows why.

Every check sends a real `POST`. If your endpoint creates something, each check does it again, including those started by **Check all**.

## JSON schema

Paste one object, or an array of them.

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `id` | string | yes | Unique, no spaces |
| `name` | string | yes | Display name |
| `mode` | `"manual"` or `"automated"` | yes | How the check runs |
| `url` | string | no | http(s) reference page, opened by manual checks |
| `endpoint` | string | no | http(s) URL, or a path such as `/check` that is added to the base URL in Settings |
| `fields` | array | no | `key` and `type` are required, `selector` is optional |
| `consents` | array | no | `key` is required; `label`, `selector` and `required` (true/false) are optional |
| `submit` | string | no | Submit control |
| `success_text` | array of strings | no | Text that shows success |
| `reward_hint` | string | no | Shown in the header |
| `notes` | string | no | |

The app itself never fills in or submits a form. It shows these values and passes them to your endpoint. Unknown keys are ignored.

```json
{
  "id": "my-service",
  "name": "My Service",
  "mode": "automated",
  "url": "https://example.com",
  "endpoint": "/check",
  "fields": [{ "key": "email", "type": "email", "selector": "#email" }]
}
```

## Network and storage

The app goes online only when you run a check, open a reference page or fetch a spec. iOS blocks plain `http` except on your local network, and asks for permission the first time you use a local address.

| File | Contents |
| --- | --- |
| `providers.json` (in the app) | Demo providers |
| `Documents/providers.json` | All providers, and whether each is active |
| `Documents/check_records.json` | The newest 500 checks |
| `Documents/settings.json` | Backend base URL, default email domain and phone |

The email domain and phone never leave the device: checks and exports don't include them. Data from version 1 is brought over on first launch.

## Source

Everything is in `ProviderHub/`.

| Folder | Role |
| --- | --- |
| `App` | Entry point, tabs and navigation |
| `Models` | Data types, validation and JSON parsing |
| `Store` | App state, files and checks |
| `DesignSystem` | Colors, spacing, type, motion and haptics |
| `Components` | Shared controls |
| `Features` | One folder per screen, plus `Shared` |
| `Resources` | Demo providers, icon and accent color |
