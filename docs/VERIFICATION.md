# 🔏 Verification

anchr release APKs are signed with the project's release key. Verify a downloaded APK with
[apksigner](https://developer.android.com/studio/command-line/apksigner.html#options-verify):

```sh
apksigner verify --print-certs --verbose anchr-1.0.0-arm64-v8a.apk
```

The certificate details should match:

```sh
Owner: CN=Roshan Soni, OU=anchr, O=anchr, L=India, ST=India, C=IN
SHA-1: DF:B4:65:EB:4E:02:FD:E7:A0:7C:0E:F5:4D:31:B5:1D:36:8E:EC:BD
SHA-256: 83:8D:83:3C:4B:70:03:45:46:BA:53:C4:EA:A3:9F:3D:26:B9:AE:B0:4C:DD:08:0B:41:50:80:36:A3:C6:C9:69
```

> If anchr is later distributed through Google Play with Play App Signing, Play re-signs the APK with its own certificate, so the fingerprint will differ from the one above.
