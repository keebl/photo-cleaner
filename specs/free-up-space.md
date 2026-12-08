# Spec: Free up space ("Ruimte vrijmaken")

Status: approved (Guus, 2026-12-06)
Date: 2026-12-06

## Goal
Most people install a cleanup app because their phone is full, not to relive old memories.
PhotoCleaner shows how much space each decision is worth, lets the user start with the
biggest files, and lets them clean one folder at a time (on Android above all WhatsApp),
on Android and iOS.

## Users and context
- The general Play Store / App Store user with a full phone: wants gigabytes back in
  minutes, does not care about dates. Today the app only offers date-based browsing and a
  duplicate scan, and only counts items, not bytes.
- On Android the biggest source of clutter is chat media: `WhatsApp Images`,
  `WhatsApp Video`, `WhatsApp Animated Gifs`, Telegram, `Download`. MediaStore already
  returns the folder (`BUCKET_DISPLAY_NAME`) and the size (`SIZE`) for every item; the app
  reads both but does not use them for browsing.
- On iOS there are no folders; WhatsApp saves to a "WhatsApp" album when the user enables
  "Save to Photos". File size is only available lazily (`PHAssetResource` `fileSize`, see
  `PhotoKitSource.byteSizes`).
- Out of reach on both: photos that exist only in Google Photos' or iCloud's cloud
  (ADR-0004). This spec is about the copies on the device.

## Scope (in)
1. **Sizes everywhere it helps**: the file size on the deck card (small label next to the
   date), in the grid (on selection: "12 geselecteerd · 340 MB") and per duplicate group
   (already shown on Android, check iOS parity).
2. **Space counters**: the trash screen header shows the total size of the items in the
   in-app trash ("1,2 GB komt vrij na legen"). Settings shows the lifetime cleaned size next
   to the existing item count ("Totaal opgeschoond: 1.234 items · 8,4 GB"). The size of an
   item is recorded when it is discarded (new field `byteSize` on `TrashItem`), so the
   counters do not depend on the item still being readable.
3. **"Grootste eerst" sort**: a third sort order next to "Nieuwste eerst" / "Oudste eerst",
   for photos and videos, in every browse mode.
4. **Browse mode "Alles"**: the whole library (photos or videos, category and folder filter
   applied) in one deck or grid, without a period. Together with "Grootste eerst" this is the
   "biggest files first" view. Period navigation is hidden in this mode.
5. **Folder filter (Android, NAS on both)**: a "Map" choice in the filter menu next to the
   category filter: "Alle mappen" plus every folder that has items, sorted by total size,
   each with its item count and size ("WhatsApp Video · 214 · 3,1 GB"). It combines with the
   category filter, the sort order and every browse mode. The choice is remembered.
6. **Album filter (iOS, phone library)**: the same control, named "Album", listing the
   user's own albums (`PHAssetCollection` type `.album`), so the "WhatsApp" album can be
   cleaned on its own. Sorted by item count (sizes may not be known yet, see Performance).
7. **A "Ruimte" entry point**: on the media tab (phone library) a small card above the deck
   ("Begin met je grootste bestanden · 8,4 GB aan foto's") that sets Alles + Grootste eerst
   for the current kind in one tap. Shown only when that view holds at least 1 GB; a cross
   hides it for good.
8. **Honest wording about when space is freed** (see Edge cases): the in-app trash frees
   nothing until it is emptied; on Android the files then sit in the system trash for up to
   30 days; on iOS in "Recently Deleted" for 30 days.
9. Store listing (NL/EN): short and full description mention freeing space, biggest files
   and WhatsApp (`store/play/listing.md`, `docs/APPSTORE.md`).

## Non-goals (out)
- Google Photos or iCloud cloud copies (ADR-0004; the API cannot list or delete them).
- Deleting immediately and skipping the system trash (`createDeleteRequest` on Android) —
  see Open questions; not in this round.
- Cleaning app caches, APKs, documents or other non-media files (`MANAGE_EXTERNAL_STORAGE`
  is not allowed for this use, `specs/android-app.md`).
- Compressing or re-encoding photos/videos to save space.
- Blur, darkness, burst or "bad photo" detection (a later spec).
- A storage chart of the whole phone (the app only knows its own media).

## Acceptance criteria
Sizes and counters
1. Given an item with a known size, when it is shown in the deck, then its size is shown
   next to the date in the system's short file-size format.
2. Given items selected in the grid, then the selection bar shows the count and their total
   size.
3. Given an item is discarded, when it is added to the in-app trash, then its size at that
   moment is stored with it; restoring it subtracts that size from the lifetime counter.
4. Given a `trash.json` written by an earlier version (no `byteSize`), when the app loads,
   then those items count as 0 bytes, nothing crashes, and the item counter is unchanged.
5. Given items in the in-app trash, when the trash screen opens, then its header shows
   their total size and says the space is freed after emptying.
6. Given items were discarded, then Settings shows the lifetime cleaned size next to the
   item count, and it survives an app restart and purging the trash.

Sort and "Alles"
7. Given "Grootste eerst" is chosen, when any browse mode loads, then the items are ordered
   by size descending; ties by capture date, newest first; items with unknown size (0) last.
8. Given browse mode "Alles", then every photo (or video) of the library that passes the
   category and folder filter is in the deck/grid, minus kept and trashed items, and the
   period controls are hidden.
9. Given "Alles" + "Grootste eerst" on the video tab, then the first card is the largest
   video on the device that is not kept or trashed.

Folder / album filter
10. Given the Android phone library, when the folder menu opens, then it lists each folder
    (`BUCKET_DISPLAY_NAME`) that has photos or videos, with count and total size, largest
    first, plus "Alle mappen" on top.
11. Given a folder is chosen, when any browse mode loads, then only items in that folder are
    shown, combined with the category filter; "Alle mappen" shows everything.
12. Given the chosen folder no longer has items (all discarded or deleted), when the media
    tab loads, then the filter falls back to "Alle mappen" with a short notice.
13. Given the NAS source (both platforms), then the folder menu lists the NAS folders that
    hold media (the existing `folder` field), with the same behaviour as 10–12.
14. Given the iOS phone library, when the album menu opens, then it lists the user's own
    albums with their item counts, plus "Alle foto's"; choosing one limits every view to
    the album's assets.
15. Given an item is discarded while a folder or album filter is active, then it goes to the
    in-app trash like any other discard (reason from the browse mode; "Alles" in "Alles"),
    and restoring it works.

Entry point and free tier
16. Given the library has at least 1 GB of items in "Alles + Grootste eerst", then the media
    tab shows the "Grootste bestanden" card; tapping it sets that view (Pro, see 18).
17. Given a free user, then sizes, both space counters, the "Grootste eerst" sort and the
    folder/album filter all work within the free view ("Op deze dag" for today, photos).
18. Given a free user, when they tap "Alles", the "Ruimte" card or the video tab, then the
    Pro sheet opens; the card still shows the size ("3,1 GB in WhatsApp Video") as the
    reason to upgrade. The Pro sheet's feature list adds "Grootste bestanden eerst".

## Edge cases and error states
- Unknown size (MediaStore `SIZE` null, iOS lookup failed, NAS stat failed): show no size
  label, sort last, count 0 bytes. Never show "0 MB".
- iOS with "Optimize iPhone Storage": the full-size original may live only in iCloud; the
  size PhotoKit reports is the original's, so deleting frees iCloud space more than phone
  space. The trash/Settings copy says "op je telefoon of in iCloud" on iOS.
- Android system trash: `createTrashRequest` moves files to the system trash, where they
  still use space for up to 30 days (Android empties it). The counters call it "opgeschoond",
  not "vrijgemaakt", and the trash screen explains when the space really comes back.
- WhatsApp media: deleting a file that WhatsApp still references shows "media not
  available" in that chat. Android shows a one-time note after the first discard from a
  chat app's folder (WhatsApp, Telegram, Signal, Messenger, Viber); the item is still in the
  in-app trash then, so nothing is lost. iOS needs no note: "Save to Photos" makes a copy, and
  deleting it from the library leaves the chat's own copy alone.
  WhatsApp's own "Sent" folders contain `.nomedia` and are not in MediaStore: not shown.
- Folder names are not unique across volumes (SD card and internal can both have
  "Camera"): the filter groups by folder name, so same-named folders are shown as one.
  Accepted for this round; `BUCKET_ID` grouping is a follow-up if it confuses people.
- Very large libraries (50k+): folder totals and the size sort are computed off the main
  thread from the already loaded asset list; the menu shows a spinner until ready.
- Partial access (Android 14+ "selected photos", iOS limited library): folders/albums and
  totals only cover what the app may see; the existing banner already says so.
- An album that is a shared or smart album (iOS): not listed (only `.album` user albums).

## Data and privacy
- New on-device data: `byteSize` per `TrashItem`, the lifetime cleaned size next to the
  existing counter (Android: same `trash.json`; iOS: `UserDefaults` like `totalCleaned`),
  and the chosen folder/album id in preferences. iOS adds a size cache (see Performance).
- Nothing new leaves the device; no new permissions on either platform (the folder and size
  columns are covered by the existing media read permission).

## Design direction (UI features)
`docs/DESIGN.md`: the folder/album control sits in the existing filter menu, same style as
the category filter; sizes in the secondary text style, never louder than the photo. The
"Ruimte" card is one line with a size figure and a chevron, dismissible, accent `#3380E6`.
NL and EN strings; sizes formatted with the system's file-size formatter
(`Formatter.formatShortFileSize` on Android, `ByteCountFormatter` with `.file` on iOS).

## Performance budget
- Android: no extra queries; size and folder come from the existing MediaStore cursor.
  Folder totals for 50k items: under 200 ms on a mid-range phone, off the main thread.
- iOS: `fileSize` per asset is slow on large libraries (one `PHAssetResource` lookup each).
  Sizes are fetched lazily in the background and cached per `localIdentifier` +
  `modificationDate` (same pattern as the hash cache). The deck keeps its order once shown,
  so "Grootste eerst" shows a progress indicator ("Groottes bepalen… nog N") until the sizes
  are known; the other sort orders are never blocked. Only the first start (and new items)
  needs sizing. Budget: 10k assets
  sized in under 30 s on an iPhone 13; measure in Plan step 5 and fall back to pixel count ×
  duration as a size estimate for videos if the budget is missed.
- `fileSize` is a non-public KVC key on `PHAssetResource`; it is already used in
  `PhotoKitSource.byteSizes`. If App Review or an iOS update breaks it, sizes become
  unknown (handled as above), nothing else breaks.

## Test plan
- Unit (Android, `MediaSelection` and new folder code): size sort with ties and unknown
  sizes (AC 7), "Alles" selection (AC 8, 9), folder filter combined with category (AC 11),
  fallback when a folder is empty (AC 12), folder totals and same-name folders (Edge cases).
- Unit (Android, `TrashStore`): size stored on mark, subtracted on restore, old JSON
  without `byteSize` (AC 3, 4, 6).
- Unit (iOS, Swift Testing): same rules for sort, "Alles", album filter selection, trash
  sizes and the size cache invalidation on `modificationDate`.
- Compose UI (instrumented): folder menu lists seeded folders with counts (AC 10); free user
  tapping "Alles" and the card opens the Pro sheet (AC 18); grid selection total (AC 2).
  `scripts/seed-emulator.sh` gets a `WhatsApp Images` and `WhatsApp Video` folder.
- Manual (real Android phone with WhatsApp): the WhatsApp folders appear, discarding and
  emptying works, and WhatsApp shows the expected "not available" state.
- Manual (iPhone with a large library): size fetch time against the budget.

## Decisions
- 2026-12-06 — Pro split as in AC 17–18: sizes, counters, the size sort and the folder filter
  are free within today's view; "Alles" (biggest files across the library) is Pro (Guus).
- 2026-12-06 — No "permanently delete" (`createDeleteRequest`) option on Android in this round:
  the system trash stays the second safety net (ADR-0003) (Guus).

## Open questions
- Does moving a backed-up photo to the Android system trash from PhotoCleaner also delete the
  Google Photos cloud copy? Google does not document it; test on a real phone with backup on
  before writing the store copy (thread advice of 2026-12-06, step 2).

## Plan (draft, refine before building)
1. Android data: `byteSize` on `TrashItem` (default 0), cleaned-bytes counter in
   `TrashStore`, `BUCKET_ID` on `PhotoAsset`; unit tests (AC 3–6).
2. Android selection: sort order enum with "largest", browse mode "Alles", folder filter in
   `MediaSelection` and preferences; unit tests (AC 7–12).
3. Android UI: size labels, grid total, trash header, Settings row, folder menu, "Ruimte"
   card, Pro gating and Pro sheet line; NL/EN strings; instrumented tests (AC 1–2, 10, 16–18).
4. NAS folder menu on Android (AC 13).
5. iOS: size cache and background sizing, measure the budget; then the same steps 1–4 for
   iOS with the album filter (AC 14) and Swift Testing.
6. Store texts NL/EN and `docs/PRODUCT.md` scope; manual tests on a real phone.
