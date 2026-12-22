# Vendored web scripts

Third-party scripts the web plugins expect as globals. They are served from this
origin (not a CDN) so the service worker can cache them for offline use
(PWA_IMPLEMENTATION_PLAN.md, D5). They are loaded by `web/index.html` before
`flutter.js` (except `supabase-js`, which only the consent page loads).

| File | Global | Needed by | Source | License | SHA-256 |
|---|---|---|---|---|---|
| `zxing-wasm-reader-3.1.4.js` + `zxing_reader-3.1.4.wasm` | `ZXingWASM` | our web QR loop (`SturdyQrReader` in `lib/core/web/web_qr_reader.dart`); the wasm path is set with `prepareZXingModule` in `installQrReader` | npm `zxing-wasm@3.1.4` (`dist/iife/reader/index.js`, `dist/reader/zxing_reader.wasm`), tarball sha512 `1+v8p7sauddySVNG+ye7GD/0TS95BG2ycdkrC+EnBrFBFkHeIghzUt2yVjtx3NucJeNrQnhT8yGAIz60Vx9o0w==` matched the registry | MIT (`LICENSE`, © 2023 Ze-Zheng Wu) | `d33d09ce132a692faffbed0dce656c36cb2573b4b843885a6e036390d1071d95` / `e8af31edb56d0522f4de74495839385ef019ba8bc90d38e5ecb2f18795d86fb2` |
| `supabase-js-2.121.0.js` | `supabase` | the Claude connector's consent page (`web/oauth/consent`, MCP_CONNECTOR.md); the app itself uses supabase_flutter | npm `@supabase/supabase-js@2.121.0` (`dist/umd/supabase.js`), tarball sha512 `SvsOszZwEBWk3UFlt8uaRcrKjPVnL56rj3qTEVk7FpoB4neJfZac4cc9yKSpvSeYamtJUAL23nkedcfzjAZavQ==` matched the registry | MIT (`package.json`) | `4ec3b7e87b1e41c3b11e62ff3a5a066bb8f35cc18a9f06ea97e03ed58952b782` |
| `zxing-library-0.19.1.min.js` | `ZXing` | `mobile_scanner` 4.0.1 web (QR scanning) | https://unpkg.com/@zxing/library@0.19.1/umd/index.min.js (the target of the README URL `https://unpkg.com/@zxing/library@0.19.1`) | MIT (`@zxing/library@0.19.1/package.json`) | `c5837e4858a3775173bab09ee36e6052545c7880c9d7452e2f464770c6e642ce` |

The versions are the ones the plugin READMEs name. Update them only together with
the plugin, re-download from the same URLs, and update the checksums above
(`shasum -a 256 web/vendor/*.js`).

`pica-9.0.1.min.js` (for `flutter_image_compress_web`) was removed on 2026-10-12: its resize
failed on iPhone Safari, so web photos are now re-encoded by `encodeJpegForUpload` in
`lib/core/web/web_platform_html.dart` and the plugin's web code is never called.

## SQLite for the web database (`web/sqlite3.wasm`, `web/sqflite_sw.js`)

Used by `sqflite_common_ffi_web` 0.4.2+1 (see `lib/core/database/database_platform_web.dart`).
They live in `web/` (not `web/vendor/`) because the package loads them from those
paths.

| File | Source | SHA-256 |
|---|---|---|
| `sqflite_sw.js` | Built locally with `tool/build_sqflite_worker.sh`: the package's shared worker compiled against `sqlite3` 2.1.0 plus every `tool/patches/sqlite3-2.1.0-*.patch` | `4b01521fc6714769981c33a0b989eaaaa6be12fa9c7dd726024ecfb9000f878f` |
| `sqlite3.wasm` | https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-2.1.0/sqlite3.wasm | `5ec135f5407f5626982717034ce0d3346ae4e630d86253da57319c78c8513562` |

**Why the patch:** in `sqlite3` 2.1.0 the in-memory file behind the IndexedDB file
system copies the whole file into a new exact-size array on every write past its
end. sqlite grows files one page at a time, so writing the 2.6 MB farm hierarchy
cache took ~40 s on a Pixel 4 emulator (profiled 2026-10-12). The patch keeps
files as views over a buffer with doubling capacity; a randomized check against a
plain model matched over 60,000 operations, and 10 MB of 8 KB appends went from
4.9 s to 17 ms on the Dart VM. Newer `sqlite3` releases need Dart 3.2+.

**Why the write-order patch (2026-11-30):** the IndexedDB file system saves
sqlite's writes in the background, one queue item per IndexedDB transaction.
Upstream 2.1.0 optimised that queue by merging a write into an earlier pending
write to the same file past other files' work, and by dropping a journal's
pending writes when the journal is deleted, wherever they sat in the queue.
Either can let database pages reach IndexedDB without the journal that would
roll them back, so a page killed mid-save (iPhone Safari does this) left a
"database disk image is malformed" file; an inspector hit this on 2026-11-30.
The patch keeps both optimisations only at the end of the queue, so saves land
in the order sqlite made them and the journal can undo a half-finished one. A
headless-Chrome kill test (`tool/web_harness/db_crash.dart`) found no damage
in 30 worker kills, at the same write speed. Desktop Chrome saves too fast to
reproduce the old damage, so that test cannot show the difference.
`AppDatabase.open` also checks the file on every launch and rebuilds a damaged
one, keeping the outbox and pending photos.

Do **not** run `dart run sqflite_common_ffi_web:setup` on its own: it rebuilds an
unpatched worker, and without `--no-sqlite3-wasm` it also fetches the
`sqlite3-2.2.0` wasm (the Dart `sqlite3` package is pinned at 2.1.0 because 2.2.0
needs Dart 3.2). The wasm must come from the release matching `sqlite3` in
`pubspec.lock`. If that version changes, the build script stops; port the patch
and download the matching wasm.
