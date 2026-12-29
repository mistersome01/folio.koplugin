# Folio 0.4.0 for KOReader

Folio adds Home, a book browser and quick reading controls to KOReader. This is an early build for device testing. Keep a current backup of your KOReader settings and book sidecars before trying a new plugin.

## Install or update on Android or BOOX

Updating from 0.3.0? Exit KOReader and replace just the existing **folio.koplugin** folder with the extracted one. Keep your other plugins, settings and books. If you keep a backup of the older version, store it outside the plugins folder.

1. Exit KOReader completely. Extract `folio.koplugin.zip`.
2. Copy the single **folio.koplugin** folder to **Internal storage → koreader → plugins**. Create the plugins folder if needed. Check that the file is at `koreader/plugins/folio.koplugin/main.lua`. Avoid an extra enclosing folder.
3. Start KOReader, open the top menu and choose **Tools → Folio home**. If it is missing, check that external plugins and Folio are enabled in KOReader’s plugin manager. Restart after changing these options.
4. On the BOOX Note Air6 C, try **Settings → Display → Color e-ink** first. KOReader must allow color rendering for covers and accents to appear in color. If refresh artifacts are distracting, try **Monochrome**, or turn off Home artwork and book covers.
5. **Start in Folio** and **Center tap** are off initially. Turn them on separately in Folio Settings. Start in Folio opens with the file browser. The host's direct book launches and other active startup screens take priority.

## Browse all your books

1. Open **Menu → All books** in Folio. You can also choose **All books** in Places. Folio gathers supported books from accessible storage, including attached drives. It leaves the files in their original folders.
2. Choose **Books**, **Authors**, **Series** or **Genres**. Tap a group to see its books. Series use volume order when available. Switch to list view to see volume numbers. Multiple copies of a title show their formats and locations.
3. Tap a cover to read or its caption for details. **Refresh** checks for changed files and connected drives. You can stop a long scan and choose **Retry** later.

### Missing authors or genres?

Folio uses details KOReader already knows. A new book may appear by file name until you open it. Genres use saved genre labels or keywords, so some books have none.

To fill in details for many books, browse to a specific folder from the file browser and choose **Menu → Load book details** in Folio. This option requires KOReader’s Cover Browser with folder extraction available, an unlocked home folder and no open document. KOReader asks before processing. Start with a small folder since extraction can use battery and space. Then open **All books → Refresh**.

## Find a book or a note

- Tap the magnifier on Home or in **All books → Books**. Search for part of a title, author, series, keyword, collection, file name, note or highlighted passage. A search shows each matching file once. **File names only** skips metadata and notes.
- Tap **All storage** to choose a drive. Tap the search words to edit them. Tap a result to read it or **Folder** to see it in context. Back returns to the results.
- Use **Notes → Search notes** to find annotations even when the same phrase also occurs in a title. Tap **Notes** beside a match to open KOReader's annotation browser with your search. Its other active filters still apply.
- **Stop** keeps the matches found so far. **Retry** starts a fresh scan. Narrow the search if it reaches 300 matches or 10,000 folders. All books has its own limit of 20,000 files and 10,000 folders. If a drive is missing, reconnect it and refresh.

## Browse storage

- Choose **Library → Places**. On first use, Library opens Places directly. Internal storage, Books, Downloads and recognized removable drives appear when accessible. The home folder can also appear. Identical paths appear once.
- Open a folder. The **up arrow** goes to its parent. Tap the **folder name** to see the full path and jump up several levels. Tap the **star** to pin or unpin this folder. A pinned folder remains in Places when a drive is detached.
- After inserting a card or connecting a drive, choose **Refresh storage**. A volume number can identify either a card or a USB drive. If it stays missing, check Android file access for KOReader, the drive mount and KOReader's home folder lock. Folio cannot grant storage access.
- Tap **Edit → Name in Folio** beside a removable drive or pinned folder. For example, name a drive “Travel card.” Use **Edit → Use original name** to undo the label. The actual storage names never change.
- Inside Library, the magnifier searches the current folder by file name or known metadata. **Find file names in subfolders** includes the folder's descendants. Use KOReader's full menu for its own advanced file search.
- Tap **Select** or hold a book. Tap more books, then **Add to**. Choose or create a collection. In a collection, **Remove** changes membership only. **Undo** reverses the last membership change in the open Folio session.

## Book details

- On Home, tap the **ⓘ** beside Resume or hold a recent cover. In Library, tap the **ⓘ** in a list or the caption below a cover. Tap the cover itself to read. Hold a book in Library to select it.
- While reading, choose **More → Book details** in Folio reading tools. **Return** closes the panel and keeps your place.
- Tap the **star** to add or remove the book from KOReader Favorites. **Add to collection** opens the collection picker. **Undo** reverses your last change.
- **Notes and highlights** opens KOReader's annotations for that book. **Open folder** shows where the book is stored and highlights it. Back returns to details.
- **Book information** opens KOReader's information panel when available. When you are reading a different book, Folio shows saved details and the full file path.

## Read and take notes

- Open a book and choose **Tools → Folio reading tools**. If Center tap is enabled, tap near the middle of a page. Tap the page again to dismiss the bars.
- **Text** adjusts the font, size and spacing for reflowable books. **Zoom** offers fit and zoom controls for fixed pages. KOReader keeps your document settings. **More** opens additional controls and the full KOReader menu.
- **Notes** opens KOReader's annotations for the current book or a recent title. From the file browser, **Browse annotations** lets you choose a wider source. KOReader handles editing and saving annotations.
- If a compatible Ink Away installation exposes its integration API, choose **More → Writing with Ink Away**. Ink Away controls the pen, notebook storage and split layout. Folio does not install a pen driver.
- Tab and Shift+Tab cycle through actions. Arrow keys move focus. Enter activates an action, Ctrl+F opens search, Page Up and Page Down change pages, and Back or Esc goes back. Swipe to page through longer lists.

## Return to KOReader

Choose **Menu → Open KOReader** from the file browser or **Return to book** while reading. To uninstall, disable Folio in the plugin manager and restart, or exit KOReader and remove only the `folio.koplugin` folder. KOReader retains your books, collections, history, annotations and stored Folio preferences.

See the enclosed CREDITS.md and LICENSE. The project lives at [mistersome01/folio.koplugin](https://github.com/mistersome01/folio.koplugin).
