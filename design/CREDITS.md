# Folio for KOReader

## Acknowledgments

Folio is a proposed independent, open-source interface plugin for KOReader. We learned from the projects below and thank their authors and contributors. We plan to keep these credits in the README and in Settings → About Folio. No endorsement is implied.

### [KOReader](https://github.com/koreader/koreader)

The file manager and reader load plugins separately. Use the existing history, collections, bookmarks, document settings and page renderer.

AGPL-3.0. Reviewed material includes frontend/apps/filemanager/filemanager.lua, frontend/apps/reader/readerui.lua, frontend/apps/reader/modules/readerview.lua, frontend/device/android/device.lua, frontend/device/generic/device.lua, frontend/ui/uimanager.lua, frontend/readcollection.lua.

### [Project: Title](https://github.com/joshuacant/ProjectTitle)

@joshuacant, @elfbutt and contributors built on Cover Browser. Use clear cover grids, readable lists and a title fallback for books without art.

AGPL-3.0. Reviewed material includes main.lua, mosaicmenu.lua, listmenu.lua, bookinfomanager.lua.

### [SimpleUI](https://github.com/doctorhetfield-cmd/simpleui.koplugin)

Doctor Hetfield and contributors inspired the Home view, tab order, quick controls and reusable tinted surfaces.

GPL-3.0-or-later. Reviewed material includes main.lua, infra/sui_router.lua, infra/sui_backdrop.lua, infra/sui_cover_cache.lua, infra/sui_compat_check.lua.

### [Bookshelf](https://github.com/AndyHazz/bookshelf.koplugin)

AndyHazz and contributors inspired the collection previews, shared book data, cached frost and e-ink refresh choices.

AGPL-3.0. Reviewed material includes main.lua, lib/bookshelf_book_repository.lua, lib/bookshelf_frost.lua, lib/bookshelf_anti_ghost.lua, lib/bookshelf_focus.lua.

### [App Store](https://github.com/omer-faruq/appstore.koplugin)

omer-faruq and contributors showed how to keep filters, paging and keyboard focus predictable while browsing offline.

GPL-3.0. Reviewed material includes main.lua, appstore_nav.lua, appstore_cache.lua, tests/appstore_nav_test.lua.

### [Bookends](https://github.com/AndyHazz/bookends.koplugin)

AndyHazz and contributors inspired a single optional progress line, format-specific defaults and updates during normal page turns.

AGPL-3.0. Reviewed material includes main.lua, bookends_tokens.lua, bookends_overlay_widget.lua, preset_manager.lua.

### [Visual Overhaul Suite](https://github.com/SeriousHornet/KOReader.patches)

SeriousHornet’s patches inspired clean covers, optional progress or series markers and paired color and monochrome symbols.

GPL-3.0. Reviewed material includes 2-new-progress-bar.lua, 2-series-badge-numbered.lua, 2--rounded-covers.lua, 2-new-status-icons.lua, 2-navbar-vos.lua.

### [KindleModShelf](https://kindlemodshelf.me/icons)

The community icon catalog informed the choice to keep one symbol per action, with color and monochrome versions.

Icon directory. Reviewed material includes Community Icons directory.

### [Solar Icon Pack](https://github.com/pxlflux/solariconpack.koplugin)

pxlflux’s adaptations of Solar by 480 Design illustrate how a single icon set can serve several interfaces. No pack artwork is included.

Icons under CC BY 4.0. Reviewed material includes README and credits. The pack identifies the KOReader logo source separately as CC BY 3.0. Installer code is AGPL-3.0.

The Visual Overhaul Suite also acknowledges @joshuacant, @sebdelsol and u/medinauta. Its navigation patch credits qewer333, Pedro and Marcos. Project: Title credits @poire-z and the KOReader team for Cover Browser.

### [Ink Away](https://github.com/EmirErtorer/ink-away.koplugin)

Emir Devlet Ertörer’s plugin offers book annotations, chapter notebooks and a split view. Keep its pen and storage controls together.

MIT. Reviewed material includes main.lua, ink/reader/split.lua, ink/reader/booknotes.lua, ink/view/display.lua, ink/booxink.lua, ink/booxdrive.lua, ink/pentest.lua, docs/INTEGRATION.md.

### [Onyx Android Demo](https://github.com/onyx-intl/OnyxAndroidDemo)

Onyx’s pen demo shows how to keep controls outside the writing area, pause drawing and restore screen updates on exit.

Demo under Apache-2.0. Reviewed material includes doc/Onyx-Pen-SDK.md, doc/Eink-Develop-Guide.md, app/OnyxPenDemo/build.gradle and ScribbleTouchHelperDemoActivity.java.

Ink Away 4.8.0 credits Kristan Laimon for its experimental viewer integration API. This design uses the [registered reading actions](https://github.com/EmirErtorer/ink-away.koplugin/blob/main/main.lua#L19-L89) as the integration point. The [Ink Away BOOX preview checks](https://github.com/EmirErtorer/ink-away.koplugin/blob/main/ink/view/display.lua#L425-L450) and [split layout rules](https://github.com/EmirErtorer/ink-away.koplugin/blob/main/ink/reader/split.lua#L79-L86) informed the device checks.

Onyx’s [Pen SDK guide](https://github.com/onyx-intl/OnyxAndroidDemo/blob/master/doc/Onyx-Pen-SDK.md), [Android sample](https://github.com/onyx-intl/OnyxAndroidDemo/blob/master/app/OnyxPenDemo/src/main/java/com/onyx/android/eink/pen/demo/scribble/ui/ScribbleTouchHelperDemoActivity.java) and [e-ink UI guidance](https://github.com/onyx-intl/OnyxAndroidDemo/blob/master/doc/Eink-Develop-Guide.md) are design references. The demo repository’s license describes the sample project. Folio’s proposed integration bundles no Onyx SDK binaries or third-party plugin code.

## Scope and license proposal

AGPL-3.0 is proposed for original Folio plugin code, subject to approval. This is a design review. The archive contains images and documentation only. It includes no third-party plugin code, icon packs or font files. The PDF uses embedded subsets of Source Serif 4 by Adobe and Inter by Rasmus Andersson and contributors, from the supplied Project: Title and SimpleUI snapshots respectively. Both are SIL Open Font License 1.1 families. See [Source Serif](https://github.com/adobe-fonts/source-serif) and [Inter](https://github.com/rsms/inter). Review each asset’s terms, preserve authorship, note modifications and include the applicable license before shipping any third-party work.

## Device references

- [BOOX Note Air6 C specifications](https://shop.boox.com/products/noteair6c)
- [KOReader Android device identification](https://github.com/koreader/android-luajit-launcher/blob/master/app/src/main/java/org/koreader/launcher/device/DeviceInfo.kt)
- [KOReader Android screen changes](https://github.com/koreader/koreader/blob/master/frontend/device/android/device.lua)
- [Android e-ink driver support](https://github.com/koreader/koreader/issues/8482)

These designs use the 4:3 panel as a layout reference. The BOOX views are illustrations, not captures from a tested device. Actual KOReader window dimensions, color rendering, firmware behavior and refresh quality need a hardware check.
