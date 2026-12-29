# Headless KOReader checks

Use a writable KOReader runtime for your computer with LuaJIT on the same architecture. Start from the Folio project root. A source archive alone lacks the compiled libraries. The isolated macOS runtime used during development was in `/private/tmp/folio-kor-runtime`. Substitute the directory of your test runtime below.

On an Apple silicon Mac with Xcode Command Line Tools, use the included setup script to create a fresh runtime. The destination must not already exist. It downloads checksum-verified dependencies and links the checkout's frontend and resources. To rebuild offline set `FOLIO_ARCHIVES` to a previous script-created runtime's `build` folder.

```sh
export FOLIO_KOREADER=/path/to/koreader-master
sh tests/runtime/setup-macos.sh "$FOLIO_KOREADER" /private/tmp/folio-kor-runtime
```

```sh
export FOLIO_PROJECT="$PWD"
cd /private/tmp/folio-kor-runtime
export KO_DYLD_PREFIX=''
./luajit "$FOLIO_PROJECT/tests/harness.lua" 930 1240 color home
./luajit "$FOLIO_PROJECT/tests/harness.lua" 1860 2480 auto all 300
./luajit "$FOLIO_PROJECT/tests/reader.lua" 930 1240 color
FOLIO_NATIVE=1 ./luajit "$FOLIO_PROJECT/tests/books.lua"
```

The shell harness takes width, height, display mode, view and optional DPI in that order. Available display modes are `auto`, `color`, `mono`, `light` and `dark`. Auto simulates a color e-ink device. Mono uses an 8-bit framebuffer. Choose `about`, `storage`, `home`, `library`, `places`, `history`, `catalog`, `details`, `collections`, `notes`, `settings`, `tools`, `test` for interactions or `all` for all views and interactions.

Output goes into `shots/` under the current runtime, for example `shots/930x1240-color-home.png`. Run with `FOLIO_DEBUG=1` to print every target or `FOLIO_NO_PNG=1` to paint and check in memory. Use `FOLIO_FIXTURE=empty`, `bare` or `long` to exercise an empty library, missing covers or a long title. With these special libraries `all` skips interactions that assume the default data.

To test an extracted release ZIP, set `FOLIO_PLUGIN_DIR` to the absolute path of its `folio.koplugin` directory. Leave `FOLIO_PROJECT` pointing to this checkout, where the tests live. For a quick pass across several display sizes, run the following in the same shell.

```sh
for mode in light dark color mono
do
    for size in 390x844 930x1240 1240x930 1024x768 1440x1024
    do
        FOLIO_NO_PNG=1 ./luajit "$FOLIO_PROJECT/tests/harness.lua" "${size%x*}" "${size#*x}" "$mode" all || break 2
    done
done
```

## Full matrix

From the repository root, set `FOLIO_KOREADER` to an upstream KOReader checkout for the additional menu sorting test. Run `sh tests/run.sh /path/to/runtime` for the full suite. To test the actual package, first build and extract it to a new directory and set `FOLIO_PLUGIN_DIR` to its absolute plugin path.

```sh
python3 build.py
work=$(mktemp -d)
unzip -q dist/folio.koplugin.zip -d "$work"
FOLIO_PLUGIN_DIR="$work/folio.koplugin" sh tests/run.sh /path/to/runtime
```

The suite checks the plugin entry point, the book model in two environments, 55 shell runs, 55 reader runs and 72 additional library fixtures. Set `FOLIO_READER_SHOTS=1` when running tests/reader.lua directly to render previews of the reading controls.

The shell interactions exercise the search task with a controlled callback queue, including a late callback after cancellation, stop and retry, suspend and resume, matching file names on two drives, opening the correct folder and rotating it. They also verify per-drive label drafts, pinning, unpinning and resetting the original name. Model tests cover inaccessible folders, the home lock, symbolic links, result limits and directory handle cleanup. The native model run also walks the extracted plugin folder with real LuaFileSystem.

All books tests cover overlapping roots, duplicate titles, author and keyword groups, numeric series order, selection after rotation, invalidation and cached metadata reuse. Search tests include literal matches, collections, note text and highlights, the active reader, inaccessible sidecars, cancellation inside a long annotation list and a simulated handoff to KOReader. A simulated 20,001-file folder checks the catalog limit, directory cleanup and filtering of retained results. A 350-file fixture exercises folder loading, Stop, Retry, filtering and focus after multiple batches. The Cover Browser extraction callback is simulated. No personal cache is modified.

The Book details tests cover Home, grid and list entry points, reading progress, Favorites, collection changes, Undo, rotation, focus and return to the open book. They check which file or event is sent to the simulated information and annotation services. Use the device checklist for native dialogs and real document checks.

## What this exercises

The harness loads Folio's main plugin, shell, painting and book model on the KOReader frontend. It uses real key matching, gesture ranges, native dialogs, FreeType text widgets, icon and image widgets, blitbuffers, framebuffer rotation and PNG export. It checks that touch centers are reachable, controls stay inside the viewport, focus keys are distinct and targets are at least 44 physical pixels in both directions.

The device, UI manager, dispatcher and document services run in memory. The library fixture supplies invented reading history, folders, collections and simple geometric cover bitmaps. It never opens personal files. Rendering uses KOReader's non-XText path, NanoSVG, LodePNG and nearest-neighbor image scaling. The frontend, resources, fonts, ffi and libs directories must be available at the runtime root. For the lightweight macOS build, libs contained the KOReader blitbuffer, LuaFileSystem and NanoSVG modules, plus FreeType, utf8proc and LodePNG.

These checks cannot measure physical e-ink refresh, hardware rotation, Android permissions, real document loading, pen input or screen reader support. Native shaping and scaling on a device may change line breaks and image detail.
