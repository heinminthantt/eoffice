# Deferred items

Engineering note, 2026-11-23. Items below were found during the November
2026 audit and fix programme and were deliberately not done in the fix
batches. Each entry says what it is and why it is deferred, so a future
reader does not have to re-derive the decision.

## V-5: fixed item extent in the inbox/document lists

Not done. A fixed `itemExtent` (or prototype item) only helps when every
row has the same height, and the inbox and document tiles genuinely vary
in height with content (titles wrap, meta lines and badges come and go).
Forcing a fixed extent would clip or pad rows. The lists already build
lazily; the remaining scroll cost was accepted.

## gov_theme.dart god-file split

`client/lib/core/theme/gov_theme.dart` is about 1,469 lines and mixes
theme tokens, shared widgets and parsing helpers. Splitting it is a
staged refactor (tokens, widgets, helpers into separate files, then
updating imports across the app). It was not attempted inside the fix
batches because it touches nearly every screen and would have made every
other batch's diff harder to review. Do it on its own, with no behaviour
change intended.

## Sanctum installed but unused

The backend has Laravel Sanctum installed, but the app authenticates
with cookie sessions through the web routes and nothing issues Sanctum
tokens. It was left in place deliberately: removing a package is a
separate, verifiable change (composer files, config, a boot check), and
an unused package is inert. Remove it in its own change if it is still
unused then.

## Burmese free-text annotation flattening

Free-text annotations added in the annotation contract v2 (Batch 9)
flatten into the reviewed PDF as a marker only when the text is
Burmese. The backend has no Myanmar font rendering path for PDF
flattening, and embedding the text with a Latin font would produce
broken glyphs. The note text itself is stored with the review and shown
in the app overlay. Closing this needs a spike on server-side image
rendering of the text with a bundled Myanmar font, then drawing that
image into the flattened PDF.

## iOS WireGuard tunnel

The one-click VPN flow (Batch 6) works on Android through the platform
VPN service. iOS cannot use it yet: an iOS tunnel requires a separate
NetworkExtension (packet tunnel provider) app-extension target in the
iOS project, which does not exist. Until that target is built and the
app is signed for it, iOS keeps the manual setup-code path.

## Certificate pinning disabled

The client has SPKI certificate pinning scaffolded (Batch 8) but ships
with an empty pin set, so it is disabled and platform TLS validation
applies, exactly as before. It stays off until the production server's
pin (and a backup pin for rotation) are obtained and set in the app
config; enabling it with a wrong or single unrotated pin would lock
every installed app out at the next certificate change.
