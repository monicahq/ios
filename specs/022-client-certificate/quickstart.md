# Quickstart: Client certificate (mTLS) for an instance

## Automated

```sh
xcodegen generate && swiftformat . && swiftlint --strict
xcodebuild test -project Monica.xcodeproj -scheme Monica \
  -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:MonicaTests \
  -resultBundlePath build/unit-tests.xcresult
scripts/check-coverage.sh build/unit-tests.xcresult
```

## By hand, in the simulator

Prerequisite: a Monica instance behind a proxy that requires a client certificate (for example the
local `monica.test` behind nginx with `ssl_verify_client on` and a throwaway CA from `openssl`),
and a `.p12` of a client certificate signed by it, AirDropped or dragged into the simulator's Files.

1. Open the instance sheet, type the address: "Client certificate: None" appears under it. Type
   `app.monicahq.com`: the row disappears.
2. Save without a certificate: the message says the instance requires one.
3. Choose the file, type a wrong passphrase: the message says so; type the right one: the name shows.
4. Save: the sheet closes; log in and open a vault. The proxy log shows the certificate on every call.
5. Restart the app (and the simulator): everything still loads without choosing again.
6. Choose a certificate the proxy does not trust: "did not accept". Remove it, save: "requires one".
7. Switch to another address: the row says None and the proxy of the other host never saw it. In the
   Keychain (Xcode Debug > Keychain) no identity remains after "Remove".
8. VoiceOver, largest Dynamic Type, light and dark; Accessibility Inspector audit of the sheet.
