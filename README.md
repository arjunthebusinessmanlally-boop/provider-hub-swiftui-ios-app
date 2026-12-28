# Provider Hub

A SwiftUI app for iOS 16+ that keeps a list of service providers, each described by a small JSON spec. New providers rest until a check passes, then you move them to Active. It has no third-party dependencies.

## Get the IPA

Every push runs [`build-ipa.yml`](.github/workflows/build-ipa.yml). Open the run in the **Actions** tab and download `ProviderHub-unsigned.ipa` from **Artifacts**.

The IPA is unsigned, so iOS won't install it as is. Sign it with your own Apple ID using a sideloading tool such as AltStore or Sideloadly.

To build it yourself on a Mac:

```sh
brew install xcodegen
xcodegen generate
open ProviderHub.xcodeproj
```

## From Resting to Active

1. **Add.** Paste a spec in the Add tab and tap **Parse**. Problems appear inline. If it is valid, check the preview and tap **Save to Resting**.
2. **Check.** Tap the provider in Resting, then **Run check**.
   - **Manual:** opens `url` in your browser. Come back and answer whether it worked.
   - **Automated:** sends one GET request to `endpoint`. It passes on a 2xx status. If the spec has `success_text`, the response must also contain at least one of those strings, ignoring case.
3. **Move.** After a pass, **Move to Active** appears. The Active row shows the last result and when it was checked.
4. **Move back.** Swipe or long-press an Active row, or open it, and choose to move it back to Resting.

If an Active provider fails a later check, it stays in Active with a red dot until you move it. You can delete providers you added by swiping them in Resting. The bundled demos can't be deleted.

## JSON schema

Paste one object, or an array of them.

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `id` | string | yes | Unique, no spaces |
| `name` | string | yes | Display name |
| `mode` | `"manual"` or `"automated"` | yes | How the check runs |
| `url` | string | no | http(s) reference page, opened by manual checks |
| `endpoint` | string | no | http(s) URL, or a path such as `/health` that is added to the base URL in Settings |
| `fields` | array | no | `key` and `type` are required, `selector` is optional |
| `consents` | array | no | `key` is required; `label`, `selector` and `required` (true/false) are optional |
| `submit` | string | no | Submit control |
| `success_text` | array of strings | no | Text that shows success |
| `reward_hint` | string | no | |
| `notes` | string | no | |

`fields`, `consents`, `submit` and `reward_hint` are only displayed. The app never fills in or submits a form. Unknown keys are ignored.

This one passes as soon as you run its check:

```json
{
  "id": "example-site",
  "name": "Example Site",
  "mode": "automated",
  "endpoint": "https://example.com",
  "success_text": ["Example Domain"]
}
```

## Network and storage

The app makes a network request only when you tap **Run check** on an automated provider. iOS blocks plain `http` except on your local network.

| File | Contents |
| --- | --- |
| `providers.json` (in the app) | Demo providers |
| `Documents/user_providers.json` | Providers you added |
| `Documents/check_results.json` | Last result per provider, and whether it is active |
| `Documents/settings.json` | Base URL, email domain and phone |

The email domain and phone are only stored for reference. Checks never send them.

## Source

| File | Role |
| --- | --- |
| `Models.swift` | Data types, validation and JSON parsing |
| `ProviderStore.swift` | Reading and writing files |
| `Runners.swift` | Manual and automated checks |
| `AppState.swift` | App state and the rules for moving providers |
| `Views.swift` | All screens |
