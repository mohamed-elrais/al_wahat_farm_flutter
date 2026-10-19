# Inspection walk: "Next" never waits for the internet

Started 2026-10-19 after the owner reported that "Next" takes a long time
with weak internet and with no internet. Nothing is built yet.

## Why "Next" is slow today (from the code)

Tapping "Next" (`_saveStation` in `inspection_runner_screen.dart`) waits
for the network up to **three times** before the next station appears.

1. **Saving.** `OfflineInspectionRepository.saveStation` asks
   `ConnectivityController` whether the phone is online. The phone counts
   as online whenever it has Wi-Fi or mobile data, **even if that
   connection is very slow or reaches nothing**. When "online", the
   station is saved directly:
   - every issue photo is uploaded first, one after another;
   - then the station is saved with `save_inspection_station`;
   - then the **whole inspection** is downloaded again (`_refreshAndCache`):
     every tree in the section and every observation.
2. **Reloading.** The walk screen then calls `loadByTask` again: a
   **second full download**. It tries the network before the phone's copy,
   even when the phone knows it is offline.
3. **No limit on waiting.** None of these calls has a time limit. On a
   connection that reaches nothing, each one waits until the browser gives
   up, which can be a minute or more.

When a direct save fails partway (for example the connection drops during
the photo upload), "Next" shows an error and the station isn't saved, so
the inspector has to try again.

The **offline path already works well**:
- it saves the station, its photos and the updated walk on the phone in
  one step (`InspectionStationLocalStore`);
- the outbox sends it later, in order;
- the photos go up before the save, and a save sent twice is only applied
  once.

The problem is that "Next" uses it only when the phone *knows* it is
offline.

## The fix: save on the phone first, send in the background

### 1. "Next" always saves on the phone

- `saveStation` always takes the local path: the station and its photos
  go into the outbox in one step, and the walk moves on at once.
- The background sync sends it straight away when there is internet, and
  later when there isn't.
- The header's "waiting to sync" chip (already there) shows how many
  stations are still on the phone.

### 2. No downloads between stations

- After "Next" the walk screen reads the updated walk **from the phone**:
  the station just saved is already marked there.
- A fresh copy from the internet is fetched **in the background** after
  the sync sends the waiting stations. It never blocks the walk.

### 3. Opening an inspection uses the phone's copy first

- `loadByTask` shows the phone's copy at once and refreshes from the
  internet in the background.
- Without a phone copy (the first time on this phone), it waits for the
  internet, up to a time limit.

### 4. Time limits on every inspection call

- Loading, saving, pausing and submitting give up after **15 seconds**
  and are treated like being offline. The sync then retries later instead
  of hanging.
- Pause and "Submit" also save on the phone first, like "Next". Submit is
  queued after the stations, so the server always receives the stations
  first.

### What changes for the inspector

- "Next", pause and submit respond in well under a second, with or
  without internet.
- **If the server refuses a station later** (rare, for example if a
  manager took over the inspection meanwhile), it no longer shows on that
  station. It appears in the sync screen's failed list, as offline saves
  already do today.
- Nothing is lost if the phone is closed: the station is stored on the
  phone before the walk moves on.

## Tests

- **Fake slow and broken connections:** a repository whose network calls
  never answer, and one whose calls fail. In both, "Next" moves on at once,
  the station is in the outbox, and the sync sends it when the network
  returns.
- **The next station shows as saved** from the phone copy after "Next",
  with no network call.
- **Opening with a phone copy** shows it at once; the background refresh
  replaces it when it arrives.
- **Order:** submit is queued after the stations.
- **Time limit:** a call that never answers gives up after 15 seconds
  (simulated time in the test).
- **Checks with people:** on the iPhone, walk a few stations with Wi-Fi
  off, then with a weak signal, and check that the stations sync when the
  connection is back.

## Phases

| Phase | What |
|---|---|
| S1 | Local-first `saveStation`, pause and submit; the background sync starts at once |
| S2 | The walk screen reads the phone copy after "Next"; background refresh after sync |
| S3 | Phone copy first when opening; 15-second limits on inspection network calls |
| S4 | Tests above; deploy to staging and production |
