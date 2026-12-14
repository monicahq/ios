# Data Model: Client certificate (mTLS) for an instance

## SavedCertificate (Keychain, one at most)

| Field | Where | Notes |
|---|---|---|
| identity (certificate + private key) | Keychain identity item, label `com.monicahq.ios.client-certificate`, `AfterFirstUnlockThisDeviceOnly`, not synchronizable | never exported, never logged |
| `instance` | `SecretKey.clientCertificate` record | the normalised address it belongs to |
| `name` | same record | the certificate's common name, shown in the sheet |

Rules: `credential(for: base)` is non-nil only when `base == instance`. Erased when the instance
changes, on "Remove", on fresh install. Kept on sign-out and on any session end.

## PendingCertificate (memory only)

The identity just opened from a file plus its `name`. Lives in the view model while the sheet is
open and during one check; written to the Keychain only by `save(_:for:)` after the check passed.

## InstanceSheetState.certificate (screen state)

```text
enum CertificateChoice: Equatable {
    case unchanged(name: String?)                       // what is saved ("None" when nil)
    case askingPassphrase(file: String, error: CertificateImportError?)
    case chosen(name: String)                           // a candidate, saved with the address
    case removed                                        // saved one to erase on save
}
```

`showsCertificate: Bool` (from `showsCertificateChoice(draft)`) drives whether the row is drawn.

## CertificateImportError

`wrongPassphrase`, `notACertificate` (not a PKCS#12 file, or no identity inside).

## AuthError additions

`certificateRequired`, `certificateRejected`, `certificateUnavailable`; all `isNetwork == true`.

## Transitions

- pick file → `askingPassphrase` → (ok) `chosen` | (error) `askingPassphrase(error:)`
- remove → `removed` (from `unchanged(name != nil)` or `chosen` → back to `unchanged(saved)`/`removed`)
- draft becomes default / non-https → candidate and removal dropped, row hidden
- save ok → `chosen`: save with address; `removed`: erase; address changed and not `chosen`: erase
