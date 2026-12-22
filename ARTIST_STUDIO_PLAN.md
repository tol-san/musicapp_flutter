# Noise 7 for Artists

Extend the existing Flutter Creator Studio so a musician can publish a song, check how it performs and manage their public identity from one place. Use [Spotify for Artists](https://artists.spotify.com/) as a product reference for music, audience and fan engagement. All data comes from Noise 7. Connecting Spotify accounts or importing Spotify statistics is outside this proposal.

## First release

Keep the Creator Studio entry in [Home](lib/features/music/home_page.dart). Retain one artist per verified account and the existing setup form. After setup, open Music for an empty catalog and Overview for a returning artist with tracks. Make Upload accessible from both. Keep the active upload alive when switching views.

| View | What the artist can do | Existing Go API |
| --- | --- | --- |
| Overview | Choose 7, 30 or 90 days, see qualified plays and distinct listeners, open a ranked song, and see current followers and likes separately | GET /me/analytics?days=30 |
| Music | Find processing, failed, private and published tracks, retry failures, preview ready audio, edit metadata and change visibility | GET /me/tracks, PATCH /tracks/{id}, existing upload, retry, stream and publishing routes |
| Profile | Edit name, username, bio and image, then preview the public result | GET and PATCH /me/artist, PUT /me/artist/image, GET /artists/{id} |

### 1. Deliver Overview first

- In [music_api.dart](lib/features/music/music_api.dart), add typed artist, summary and track-stat models. Preserve the existing name-only caller until migrated. Check the response against [creator.go](../musicapp-backend/internal/analytics/creator.go). No schema change is needed.
- In [studio_page.dart](lib/features/music/studio_page.dart), separate onboarding and upload state from the dashboard. Load analytics independently so a failed request never blocks an upload. Default to 30 days, support refresh, ignore stale responses and clear private data on account change.
- Show the top five tracks by plays with a link to the full list. Join by track ID. Distinguish no catalog, no plays, loading and retry states. Only a missing artist profile should trigger onboarding.
- **Acceptance check** — One listener playing two different songs once yields two plays and one listener. Switching periods leaves current likes and followers unchanged. A second artist cannot see the first artist’s tracks or counts.

### 2. Complete Music and Profile

- Reuse [upload widgets](lib/features/music/upload_widgets.dart) and the [upload lifecycle](../musicapp-backend/MUSIC_API.md). Preserve cancellation, retry and rights confirmation. Separate upload completion from publishing. Disable Publish until processing succeeds and confirm deletion.
- Add track editing and artist profile forms using the [catalog routes](../musicapp-backend/internal/catalog/http.go). Surface username conflicts and image validation errors without discarding drafts. Refresh affected lists, artwork and profile after saving.
- **Acceptance check** — On Android, upload a song, switch tabs during transfer, preview it privately, publish it and play it as another user. Verify the play after refresh, then unpublish and verify that the listener cannot obtain a new stream URL. Confirm profile edits in the public artist view.

## Next release

1. **Audience trends.** Extend GET /me/analytics with optional daily buckets and a previous-period summary. Use one cutoff for both periods, label partial UTC days, fill missing days with zero and calculate distinct listeners independently for each period. Show absolute change when the previous count is zero. Keep the existing response compatible. Check query performance on a large catalog before adding indexes or rollups.
2. **Releases.** Connect album creation, track order, editing and cover uploads to the existing album routes. Show each track’s visibility. Define scheduling and partial-failure behavior before offering a single release-wide publish action.
3. **Audience geography.** The current Flutter play request omits country. Establish a privacy-reviewed source and minimum audience size before displaying market breakdowns. Keep unknown markets in global totals. Never return listener identities.
4. **Later options.** Prioritize featured tracks and release announcements based on artist feedback. Team access needs roles, revocation and audit history. Paid campaigns, merchandise and ticketing each need separate product and integration work.

## Measurement and rollout

- Follow [server counting rules](../musicapp-backend/internal/analytics/http.go). A play qualifies at 30 seconds or half the track, whichever comes first, with a five-minute repeat window per listener and track. Use the server’s accepted plays. The current query includes nonremoved owned tracks across visibility states. Verify creator self-play behavior before describing counts as fan-only.
- [Flutter playback](lib/features/music/listener.dart) reports once at qualification and ignores delivery errors. Omit total listening hours and completion rates until end-of-play reporting and retry deduplication are validated. Current likes and follows cannot establish historical net growth.
- Extend [Flutter tests](test/music_test.dart) and [Go creator tests](../musicapp-backend/internal/catalog/creator_test.go) for the acceptance checks, invalid periods, account switching, zero counts and failed requests. Run flutter analyze and flutter test in the app, then go test ./... in the backend with a disposable database for integration coverage.
- Pilot with a small creator group. Reconcile displayed counts with accepted plays and check upload success, dashboard errors and load time. Keep the original upload entry available if the dashboard must be disabled. Expand after the ownership, playback and upload checks pass.
