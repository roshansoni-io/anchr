# F-Droid submission

anchr is submitted to F-Droid through the
[fdroiddata](https://gitlab.com/fdroid/fdroiddata) repository. F-Droid builds
the APK itself from source and signs it with its own key; nothing is uploaded
to a store.

## Files

- `com.roshansoni_io.anchr.yml` — build recipe. This is the only file that
  goes into fdroiddata:

  ```
  metadata/com.roshansoni_io.anchr.yml
  ```

- The listing text, icon, feature graphic, changelogs and (once available)
  screenshots come from
  [`fastlane/metadata/android/en-US/`](../fastlane/metadata/android/en-US) in
  this repository. F-Droid reads them from the source tree at the build
  commit, so they do not need to be copied into fdroiddata.

## Recipe notes

- `commit` points at a commit that contains `tool/fetch_sqlite.sh`; SQLite is
  compiled from source at build time, so no prebuilt native library is
  downloaded or packaged.
- `prebuild` raises the Gradle heap because the Flutter/AGP build needs more
  than the local default of 750 MB.
- `ndk: r28c` matches the NDK version used by Flutter 3.50.3.
- The universal APK is built (no `--split-per-abi`); a single APK is simpler
  to serve and does not need per-ABI version codes.
- `scandelete: .pub-cache` lets the scanner drop any prebuilt binaries that
  pub packages might ship instead of failing the build.
- No `Binaries:` entry is set, so F-Droid signs the app with its own key. If
  reproducible builds are set up later (same NDK and Flutter version as the
  release CI, `--no-split` universal APK), add `Binaries:` with the upstream
  APK hash so F-Droid can verify and keep the upstream signature.

## When the next version is tagged

The recipe builds `v1.0.2` plus the SQLite fix by commit hash, because the
`v1.0.2` tag predates `tool/fetch_sqlite.sh`. After tagging `v1.0.3` and
confirming the release APKs are published, change the build entry to:

```yaml
    versionName: 1.0.3
    versionCode: 4
    commit: v1.0.3
```

and update `CurrentVersion` / `CurrentVersionCode` to match. Later versions
are picked up automatically by `UpdateCheckMode: Tags`.

## Submitting

1. Create a GitLab account and fork
   [fdroiddata](https://gitlab.com/fdroid/fdroiddata).
2. Add the recipe as `metadata/com.roshansoni_io.anchr.yml` (no comments; this
   file is already comment-free).
3. Install `fdroidserver` locally (or use the `registry.gitlab.com/fdroid/fdroidserver:buildserver`
   image) and check the recipe:

   ```sh
   fdroid lint com.roshansoni_io.anchr
   fdroid rewritemeta com.roshansoni_io.anchr
   ```

4. Commit, push to `origin` as a branch named `com.roshansoni_io.anchr`, and
   open a merge request against `master` with the **New App** label.
5. Answer reviewer questions in the MR. The build is done by F-Droid's
   buildserver; a first successful build usually takes a few days.

If you would rather have someone else handle the submission, open a
[Request For Packaging](https://gitlab.com/fdroid/rfp/-/issues/new) instead
and link this repository.

## Notes for reviewers

- **No network access for app data.** The `INTERNET` permission exists only
  so the app can create a local `VpnService` socket for per-app internet
  blocking. No traffic is sent to a remote server; there are no ads, accounts,
  analytics or crash reporting.
- **Special permissions are opt-in.** Accessibility service, usage stats,
  notification listener, device admin and `QUERY_ALL_PACKAGES` are used to
  detect app usage and enforce limits. Each is enabled by the user, the app
  works with reduced functionality without them, and no anti-feature applies.
- **Build.** Flutter app; the only native code is SQLite, compiled from the
  amalgamation downloaded and checksum-verified in `prebuild`.
