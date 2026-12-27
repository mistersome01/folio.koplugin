# Folio for KOReader

> Original design brief. The numbered images in this folder are concept art. See [the project README](../README.md) for the current build and [previews](previews/) for headless renders of its widgets.

Folio is a proposed open-source KOReader plugin for Android tablets. It puts the reader’s current book one tap away, offers a visual library and brings the most useful reading controls to the page.

**Review status** — These are static mockups. The plugin name and AGPL-3.0 license for original code are proposals. This package contains no installable code. Start with the two BOOX Home views, then the reading samples. The other images show how the same design adapts to other displays.

## The BOOX Note Air6 C

Use Color e-ink for this tablet, with a separate Monochrome choice. Use the ink layout even when KOReader can render color. Color e-ink keeps the original book covers, optional static coastal art, dark teal accents, black text and crisp outlines. A fine rim and solid tint give the controls their glass shape. Standard color mode on a conventional tablet adds soft shadows and a cached frosted backdrop. Disable blur, fading, animation, continuous scrubbing and timed repaint work in both e-ink modes.

Treat the panel’s 4:3 proportions as a design reference. Use the current KOReader window, scale, available margins and text measurements. The color sampling resolution is not a second coordinate system. The two BOOX samples show the intended arrangement, not calibrated color or verified hardware output.

- In landscape, use a labeled sidebar and a five-book row. In portrait, stack each symbol above its label in a slim sidebar and use a three-column grid. Keep all five destinations in order.
- Hide the sidebar while reading. Keep a single comfortable text measure in both directions unless the reader chooses a different KOReader layout. Preserve the document position, including PDF page and zoom as supported by the host.
- A long title can wrap. Hide the illustration before shrinking labels or touch targets. Narrow windows use the phone bar. If labels no longer fit, offer a short More menu with the remaining destinations.
- Respect rotation locks. On a resize, keep the focused book or passage as the anchor. Recalculate layout, touch areas and focus order together. Keep the current dialog, drafts, text cursor, search, sort, filters, selected books and focus. Test rotation in both directions, small windows, sleep and wake, and activity recreation.
- Auto should consult KOReader’s e-ink and color capabilities separately and respect the active color-rendering setting. Offer a persistent display override even on an unrecognized Android device. A manual choice controls Folio’s drawing strategy. It cannot provide a missing native display driver or force color output.

## Reading and navigation

| Location | Primary action | Secondary behavior |
| --- | --- | --- |
| Home | Resume the last accessible book | See all opens history. With no books, offer Choose a folder. If the file moved, offer Find book without clearing the saved record. |
| Library | Open a book | Search, sort, filter, select several, switch list or grid. Use the book’s real cover at its natural proportions. Offer a title and author when art is unavailable. |
| Collections | Open a group or create the first one | Add or remove selected books using KOReader collections. Removing membership never deletes a book. Keep Undo available after a brief notice disappears. |
| Reader | Turn the page | A center tap reveals controls if the gesture is available. The same command is available from KOReader’s menu and action dispatcher. Keep selection, lookup, dictionary and native highlight tools accessible. |
| Reading controls | Adjust the open page | Use font, size, spacing and page tone for reflowable books. Use fit and zoom for fixed pages. Offer an optional page number or chapter estimate. No second footer when Bookends or KOReader already supplies one. |
| Notes | Return to a passage | Search and filter notes, highlights and bookmarks. Use a visible Select command for bulk actions. Save edits as drafts while typing and on backgrounding. Keep a draft until KOReader confirms the write. On failure, show Retry and retain text. |
| Settings | Change one preference | Use short sheets on phones. Autosave choices. Keep Open KOReader and About Folio visible. Place project acknowledgments in About Folio and the README. |

Return to the originating view and scroll position after Back. Keep redraws local. Show a short status message only when the result is out of view. Hide a hint after three successful uses. Avoid requiring any gesture without a visible alternative.

## Design measurements to verify

Use Source Serif 4 for headings and Inter for controls, with host fallbacks. Preserve the reader’s book font. Sizes are starting points in logical units. Use 16–18 for controls, 28–44 for headings, a 48 × 48 dp minimum Android hit area, and a 44 × 44 px minimum in a desktop preview. Start from a 24-unit icon with one stable shape per action. Show the current destination with a shape change as well as tint.

| Proposed solid foreground | Background | Contrast |
| --- | --- | --- |
| Light text color #202421 | #FCF9F4 | 14.97 to 1 |
| Secondary #4D5C59 | #FCF9F4 | 6.69 to 1 |
| Dark mode #FCF6E8 | #0E191B | 16.60 to 1 |
| Resume #FFFFFF | Tide #005658 | 8.50 to 1 |
| Selection #00474A | #BFDCD5 | 7.21 to 1 |
| Ink #000000 | #FFFFFF | 21 to 1 |

These figures compare proposed opaque sRGB pairs. They do not measure the generated images or the physical panel. Offer Tide, Clay, Slate and Black and white. Verify all composited states and focus outlines after rendering. Use an opaque backing if contrast falls short. Check normal text at 4.5 to 1, large text and essential graphic controls at 3 to 1. Test keyboard and D-pad navigation, focus restoration, zoomed text and TalkBack on Android. Check names, roles, states, focus order and actions with an actual screen reader. Host support may be needed.

## Plugin boundary

Use an optional Lua plugin with its own widgets and an opt-in startup setting. Keep a menu entry and a way to return to the standard file manager. Leave another home plugin active if the user chose it. Offer manual launch if two plugins could compete for startup. Never silently change other plugins, install patches or replace shared fonts and icons.

- The supplied KOReader source loads plugins in FileManager and ReaderUI. Use these contexts to show the shelf and reading tools. Use KOReader to open files and own history, collections, document positions and annotations. Opening external files should continue to work.
- Listen for SetDimensions and ScreenResize, handling repeated updates as one layout change. Reuse the host’s page repaint for the optional indicator. Rebuild cached material on size, theme or artwork changes only.
- Project: Title expects Cover Browser to be disabled. Bookshelf expects it to be enabled. Folio should treat a compatible cover cache as optional, with metadata and text fallback. Inspect covers lazily and work offline. Avoid opening a whole library just to draw the first page.
- Use standard KOReader menus for advanced features outside Folio’s main screens. Avoid global widget replacements. Keep any version-specific integration isolated and reversible.

## Checks after design approval

Test every screen, sheet and empty state at phone and computer widths in both light and dark, including a narrow phone, tablet split view and a wide desktop emulator. Test both full tablet orientations with Color e-ink and Monochrome forced, plus Auto. Repeat with a keyboard, large text, a missing cover, long titles, an unavailable file, an interrupted note, and existing plugins. Check taps after rotation. Compare flash frequency and ghosting with unmodified KOReader on the Note Air6 C. Verify that disabling Folio leaves standard reading, settings and annotations intact.

See CREDITS.md for authors, licenses and reviewed code paths. Mockup-prompts.md records the image generation prompts.
