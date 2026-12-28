# Folio 0.3.0 for KOReader

Folio adds Home, a book browser and quick reading controls to KOReader. This is an early build for device testing. Keep a current backup of your KOReader settings and book sidecars before trying a new plugin.

## Install on Android or BOOX

1. Exit KOReader completely. Extract `folio.koplugin.zip`.
2. Copy the single **folio.koplugin** folder to **Internal storage → koreader → plugins**. Create the plugins folder if needed. Check that the file is at `koreader/plugins/folio.koplugin/main.lua`. Avoid an extra enclosing folder.
3. Start KOReader, open the top menu and choose **Tools → Folio home**. If it is missing, check that external plugins and Folio are enabled in KOReader’s plugin manager. Restart after changing these options.
4. On the BOOX Note Air6 C, try **Settings → Display → Color e-ink** first. KOReader must allow color rendering for covers and accents to appear in color. If refresh artifacts are distracting, try **Monochrome**, or turn off Home artwork and book covers.
5. **Start in Folio** and **Center tap** are off initially. Turn them on separately in Folio Settings. Start in Folio opens with the file browser. The host's direct book launches and other active startup screens take priority.

## Find a book

From Home, tap the magnifier and type part of the file name. You can also use **Menu → Find a book**.

- **Search** checks file names across available drives. Tap **All storage** to choose one drive or tap the search words to edit them. For title and author metadata, use **Search recent titles and authors**.
- Tap a result to read it. Tap **Folder** to open the containing folder with that book highlighted. Back returns to the results.
- **Stop** keeps the matches found so far. **Retry** starts a fresh scan. If a drive is unavailable, reconnect it and try again. Refine the search if it reaches 300 books or 10,000 folders.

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
