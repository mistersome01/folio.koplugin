# Folio 0.1.0 for KOReader

Folio adds Home, a book browser and quick reading controls to KOReader. This is an early build for device testing. Keep a current backup of your KOReader settings and book sidecars before trying a new plugin.

## Install on Android or BOOX

1. Exit KOReader completely. Extract `folio.koplugin.zip`.
2. Copy the single **folio.koplugin** folder to **Internal storage → koreader → plugins**. Create the plugins folder if needed. Check that the file is at `koreader/plugins/folio.koplugin/main.lua`. Avoid an extra enclosing folder.
3. Start KOReader, open the top menu and choose **Tools → Folio home**. If it is missing, check that external plugins and Folio are enabled in KOReader’s plugin manager. Restart after changing these options.
4. On the BOOX Note Air6 C, try **Settings → Display → Color e-ink** first. KOReader must allow color rendering for covers and accents to appear in color. If refresh artifacts are distracting, try **Monochrome**, or turn off Home artwork and book covers.
5. **Start in Folio** and **Center tap** are off initially. Turn them on separately in Folio Settings. Start in Folio opens with the file browser. The host's direct book launches and other active startup screens take priority.

## Find a book

- Choose **Library → Places**. On first use, Library opens Places directly. Internal storage, Books, Downloads and recognized removable drives appear when accessible. The home folder can also appear. Identical paths appear once.
- Open a folder. The **up arrow** goes to its parent. Tap the **folder name** to see the full path and jump up several levels. Tap the **star** to pin or unpin this folder. A pinned folder remains in Places when a drive is detached.
- After inserting a card or connecting a drive, choose **Refresh storage**. A volume number can identify either a card or a USB drive. If it stays missing, check Android file access for KOReader, the drive mount and KOReader's home folder lock. Folio cannot grant storage access.
- Use the magnifier inside Library to search the current folder by file name or known metadata. Choose **Menu → Find a file** for KOReader's wider search with subfolders. That search uses KOReader's own current, book or home folder.
- Tap **Select** or hold a book. Tap more books, then **Add to**. Choose or create a collection. In a collection, **Remove** changes membership only. **Undo** reverses the last membership change in the open Folio session.

## Read and take notes

- Open a book and choose **Tools → Folio reading tools**. If Center tap is enabled, tap near the middle of a page. Tap the page again to dismiss the bars.
- **Text** adjusts the font, size and spacing for reflowable books. **Zoom** offers fit and zoom controls for fixed pages. KOReader keeps your document settings. **More** opens additional controls and the full KOReader menu.
- **Notes** opens KOReader's annotations for the current book or a recent title. From the file browser, **Browse annotations** lets you choose a wider source. KOReader handles editing and saving annotations.
- If a compatible Ink Away installation exposes its integration API, choose **More → Writing with Ink Away**. Ink Away controls the pen, notebook storage and split layout. Folio does not install a pen driver.
- Tab and Shift+Tab cycle through actions. Arrow keys move focus. Enter activates an action, Ctrl+F opens search, Page Up and Page Down change pages, and Back or Esc goes back. Swipe to page through longer lists.

## Return to KOReader

Choose **Menu → Open KOReader** from the file browser or **Return to book** while reading. To uninstall, disable Folio in the plugin manager and restart, or exit KOReader and remove only the `folio.koplugin` folder. KOReader retains your books, collections, history, annotations and stored Folio preferences.

See the enclosed CREDITS.md and LICENSE. The project lives at [mistersome01/folio.koplugin](https://github.com/mistersome01/folio.koplugin).
