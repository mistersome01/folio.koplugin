# BOOX Note Air6 C device checklist

These are manual checks for a device test build. The headless tests use simulated storage and screen services. Record the KOReader version, BOOX firmware, display mode and any other active interface plugins with each result.

## First use in portrait

- [ ] Install from the ZIP following [the guide](../INSTALL.md). Start with the normal KOReader file browser. Confirm Tools → Folio home opens and Back returns to the same browser.
- [ ] Choose Color e-ink. Check text, selected tabs, the progress indicator and cover contrast in daylight. Compare Monochrome and Automatic. Try a host night-mode toggle.
- [ ] In Places, open internal Books and Downloads, pin a nested folder, use the path and parent button, and verify a restart remembers the folder.
- [ ] Connect a supported SD card or USB drive. Refresh Places, open a test book, close the book and safely unmount the drive in Android. Confirm a pinned folder on the absent drive offers a route back to Places. Repeat with the home folder lock enabled.
- [ ] Name the drive in Folio and pin it. Verify the label survives a restart and that Android still shows the original volume name. Unpin it and restore the original name.
- [ ] Use two test books with similar names on different drives. Search from Home, narrow by drive, choose Folder and return to results. Stop a long search, retry, rotate in both directions and check touch responsiveness while scanning. Verify that a locked home folder excludes outside paths.
- [ ] Search for titles and authors. Try missing covers, a long title, non-Latin text and a large folder. Select two test books and add them to a test collection. Undo. Remove an item from the collection and undo again. Verify the book files stay in place.
- [ ] Open Book details from Home, a list and a grid. Tap the star and check Favorites in KOReader. Undo a second change. Use Book information to edit a test title, then check that details refresh. Open the folder, rotate both ways and go back to the same book.
- [ ] In the file browser, open details for a test book on a removable drive, switch to Android to safely unmount it and return. Check the unavailable message and Find a book.

## All books and search

- [ ] Open Menu → All books with an EPUB on internal storage and a PDF with the same title on a card. Compare location labels, open each copy, then check Open folder and Back. Disconnect the drive safely and refresh.
- [ ] Try a folder with unvisited titles. Confirm the file name fallback, then use Menu → Load book details with Cover Browser enabled. Check KOReader asks before processing. Cancel once, then try a small folder. Refresh All books and verify authors, series volume order and keywords. Check that extraction is unavailable under a home folder lock.
- [ ] Try a large folder. Stop and retry loading, sorting and filtering. Verify taps remain usable and check for flashes. Rotate both ways while scanning. Leave a scan, suspend and resume. Confirm stale results never replace the active screen.
- [ ] From Home, look up an author, a collection name and a file name. Check the drive selector and File names only. Under Notes, search for a phrase in a saved highlight and in an open book’s note. Confirm Notes opens the right book with the same search in the native browser.
- [ ] Repeat with empty metadata, two authors on one title, non-Latin text and a folder without read access. Confirm a locked home folder excludes outside files from All books and search.

## Reading and rotation

- [ ] Open an EPUB and a PDF. Use the reading tools for font and spacing changes or page fit. Check contents, search, bookmarks, highlights and navigation back to the book.
- [ ] In reading tools, choose More → Book details. Compare the displayed page with KOReader. Use Return and confirm the page and zoom stay put. Reopen details and choose Notes and highlights. Check that only this book's annotations open.
- [ ] Enable Center tap, then disable it. Check native page turns, links, selection, dictionary lookup and other gesture plugins.
- [ ] Rotate portrait → landscape left → landscape right → portrait on Home, in a nested folder, with a search draft, with selected books and with the reader controls visible. Verify geometry, focus, taps, page position and PDF zoom after each rotation.
- [ ] Lock rotation, suspend the tablet and wake it. Relaunch KOReader. Check saved preferences and reading position.
- [ ] If Ink Away is installed, try the page and notebook actions on a test book. Verify split orientation, pen latency, UI exclusion and return to reading. Accelerated pen rendering depends on Ink Away, device firmware and software rotation.
- [ ] Check TalkBack, large text, keyboard focus and hardware page keys. Compare ghosting and flashes against stock KOReader with the same display settings.
- [ ] Disable Folio and restart. Confirm the normal library, test books, collections and annotations remain available.
