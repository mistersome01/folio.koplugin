# Folio for KOReader

Folio is a removable Lua plugin for browsing and reading books on an Android tablet. It opens to the book you last read, makes internal and removable storage easy to find, and keeps common reading tools close to the page.

**0.3.0 · Device test build** &nbsp; [Download the installable ZIP](dist/folio.koplugin.zip) · [Installation and controls](INSTALL.md) · [Credits](design/CREDITS.md)

| Home | Places | Reading tools |
| --- | --- | --- |
| ![Portrait Home in color e-ink](design/previews/930x1240-color-home.png) | ![Internal storage, downloads and a removable drive](design/previews/930x1240-color-places.png) | ![Reading bars over a sample passage](design/previews/reader-color-930x1240-bars.png) |

These are headless renders from the plugin using sample books. [Landscape](design/previews/1240x930-color-home.png) · [Dark library](design/previews/1240x930-dark-library.png) · [Monochrome](design/previews/930x1240-mono-home.png) · [Menu](design/previews/930x1240-color-tools.png) · [Phone](design/previews/390x844-light-settings.png) · [Text controls](design/previews/reader-color-930x1240-text.png)

## Get started

1. Download **dist/folio.koplugin.zip** and extract the single folder into **Internal storage → koreader → plugins** while KOReader is closed.
2. Restart KOReader and open **Tools → Folio home**. Try **Settings → Display → Color e-ink** on a BOOX Note Air6 C.
3. Open **Library** to browse Places. Star a folder to keep it handy. In a book, use **Tools → Folio reading tools**. Startup and center-tap shortcuts are opt-in.

## Book details in 0.3.0

Tap the **ⓘ** beside Resume on Home, tap a library cover's caption, or choose **More → Book details** in the reading tools. Check progress, open notes and highlights, star a favorite, or add the book to a collection. **Open folder** highlights that copy of the book, even when two drives have the same file name. **Return** takes you straight back to the open page.

| Portrait on color e-ink | Landscape in dark mode |
| --- | --- |
| ![Book details with reading progress and favorite star](design/previews/930x1240-color-details.png) | ![Book details with folder and collection shortcuts in landscape](design/previews/1240x930-dark-details.png) |

[Library](design/previews/930x1240-color-library.png) · [Reader menu](design/previews/reader-color-930x1240-more.png) · [Undo a favorite change](design/previews/930x1240-color-details-undo.png) · [Phone](design/previews/390x844-light-details.png)

## Finding a book

Tap the magnifier on Home and type a file name. Folio searches accessible storage and subfolders in small batches. Tap **All storage** to narrow the search to a drive. Each result shows its location. Tap the file to open it or **Folder** to see it in context. Back returns to the results.

In Places, pin a folder or use **Edit → Name in Folio** on an external drive to give it a memorable label. These names stay in KOReader settings. They never rename a file or change a volume label.

| Same book on two drives | Named and pinned drive |
| --- | --- |
| ![Search results with distinct paths and Folder controls](design/previews/930x1240-color-results.png) | ![Removable storage named Travel card in Folio](design/previews/930x1240-color-pinned-drive.png) |

## How it works

- **Home** shows the last accessible book and recent covers. New libraries start with storage choices. The plugin reads KOReader's history, document metadata and collections. It keeps a bounded thumbnail cache in memory.
- **Library** provides folders, local search, sorting, reading filters, list and grid views, multiselect and collection Undo. When the last book is in the remembered folder, Folio opens Library at that book. In-session search, selection and navigation state survive resizing.
- **Storage search** runs only on request. It skips symbolic links and respects the home folder lock. The search stops at 300 matches or 10,000 folders. It does not build an index or open documents to search their contents. Use recent-book search for known titles and authors.
- **Reading tools** use KOReader events for contents, text search, progress, bookmarks, typography, zoom and night mode. Ink Away is optional. Its notebook and pen actions appear when it supplies a compatible API.
- **Menu** groups file, setting and reader actions. Full KOReader controls, native search and the original file browser remain available. Folio leaves the page renderer, annotations, dialogs and advanced settings with KOReader.
- **Display** offers Automatic, Color e-ink, Monochrome, Light and Dark. Color displays offer Teal, Ocean and Clay accents. Conventional color displays get a tinted rail and soft edges. Ink layouts use static surfaces and omit shadow effects. There is no live blur or refresh timer. Noto fonts and icons come from the host.
- Local preferences and search or collection-name drafts use KOReader settings with a `folio_` prefix. They persist according to KOReader's settings flush cycle. Folio adds no network service or private book database.

## Testing and limitations

The test suite covers real KOReader widgets and blitbuffers with simulated device, book, storage and input services. It checks menu registration, touch bounds, keyboard navigation, both rotation directions, settings, collections, dialogs, reading controls and optional Ink Away events. The default matrix runs 11 window sizes in five display modes plus 72 empty, coverless and long-title cases. See [test instructions](tests/runtime/README.md).

A physical BOOX Note Air6 C is still needed to check Android permissions and mounts, real EPUB and PDF opening, rotation and sleep, color rendering, refresh artifacts, pen latency and accessibility. Automatic mode follows KOReader's reported capabilities with a Note Air6 C model fallback. A theme cannot add missing hardware support. TalkBack and WCAG conformance have not been verified. Annotation drafts and device-specific actions depend on the host applications. [Device checklist](tests/DEVICE.md)

## Build

Run `python3 build.py` from this checkout. The standard-library packager writes `dist/folio.koplugin.zip`, validates each member against the source and prints the archive's SHA-256. Install that ZIP, not GitHub’s repository source archive. Rebuild it whenever the packaged code, artwork or instructions change.

## Credits and license

We learned from KOReader, Project: Title, SimpleUI, Bookshelf, Bookends, App Store, SeriousHornet's Visual Overhaul Suite, KindleModShelf, Solar, Ink Away and Onyx Android Demo. [Credits and reference links](design/CREDITS.md) describe the ideas each project contributed. The [original design notes](design/Design-notes.md) describe the intended experience. The current scope is documented above.

Folio is licensed under the [GNU Affero General Public License v3.0 only](LICENSE). Contributions should preserve these credits and the licenses of any third-party material.
