pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../core"
import "ScreenshotLogic.js" as Logic

// The screenshots of the desktop, for the shortcuts, the quick settings and `qs ipc call screenshot`.
// The screen is frozen first and chosen from afterwards; scripts/screenshot.py makes the files.
Scope {
    id: capture

    // How captures are made and drawn on, as they were left.
    property var options: Logic.options("")
    // What the choice is for: "copy", at once; "edit" and "save", in the editor; or "text".
    property string purpose: ""
    readonly property bool editor: purpose === "edit" || purpose === "save"
    // Whether this capture is also kept with the screenshots: "copy" never starts so. A button changes it for this one only.
    property bool saves: false
    property string textLanguage: ""
    // idle, freezing, choosing, editing, scrolling or finishing.
    property string stage: "idle"
    readonly property bool active: stage !== "idle"
    // What was on screen: {folder, outputs: {name: file}, focused, pointer, windows}.
    property var shot: null
    // The monitor with the pointer: the one that gets the keys.
    property string output: ""
    // What is being edited: {kind, output, box, tiles, window}.
    property var choice: null
    // The last capture, for its thumbnail, and the pictures pinned on screen.
    property var result: null
    property var pins: []
    // Said on the thumbnail, or in its place, when something fails.
    property string error: ""

    // "region", where a click is also a window, "window" or "scroll". Each capture starts with the first.
    property string mode: "region"
    readonly property string background: Logic.background(options.background, Theme.mode)

    function setOption(name, value) {
        options = Logic.options(JSON.stringify(Object.assign({}, options, {[name]: value})));
        saving.restart();
    }
    // Not for each colour that a drag goes through.
    Timer {
        id: saving
        interval: 400
        onTriggered: storage.setText(JSON.stringify(capture.options, null, 2) + "\n")
    }

    // Starts a capture; false while there is another.
    function take(what, language) {
        // The same shortcut ends a capture that is being scrolled: the window has the keys then.
        if (stage === "scrolling") {
            finishScroll();
            return true;
        }
        if (active || worker.running || !Logic.PURPOSES.includes(what))
            return false;
        purpose = what;
        saves = what === "edit" || what === "save";
        mode = "region";
        textLanguage = language || "eng";
        choice = null;
        // The last thumbnail would come out in the picture: it is given time to go.
        freeze.interval = result || error ? 80 : 1;
        dismiss();
        stage = "freezing";
        freeze.restart();
        return true;
    }
    // The monitor in use, at once and without choosing.
    function takeScreen(what) {
        if (!take(what))
            return false;
        wholeScreen = true;
        return true;
    }
    property bool wholeScreen: false
    Timer {
        id: freeze
        onTriggered: worker.ask(["freeze"], answer => {
            capture.shot = answer;
            capture.output = answer.focused;
            if (capture.wholeScreen) {
                capture.wholeScreen = false;
                capture.finish({screen: answer.outputs[answer.focused]});
            } else {
                capture.stage = "choosing";
            }
        })
    }

    // A choice made on a monitor: {kind, output, box, pixels, ratio, window}. It is the capture, or what the editor opens.
    function choose(chosen) {
        if (stage !== "choosing")
            return;
        const screen = shot.outputs[chosen.output];
        if (!editor) {
            finish({screen: screen, box: chosen.pixels, window: chosen.window, background: background});
        } else if (chosen.kind === "window") {
            stage = "finishing";
            worker.ask(["window", JSON.stringify({folder: shot.folder, window: chosen.window})], answer => {
                // Its pixels are the monitor's, unless the application draws at another scale.
                const whole = chosen.window.whole, drawn = answer.width / whole.width, ratio = Math.abs(drawn - chosen.ratio) < .02 ? chosen.ratio : drawn;
                const box = {x: whole.x, y: whole.y, width: answer.width / ratio, height: answer.height / ratio};
                choice = Object.assign({}, chosen, {box: box, ratio: ratio, tiles: [Object.assign({source: answer.file}, box)]});
                stage = "editing";
            });
        } else {
            choice = Object.assign({}, chosen, {tiles: null});
            stage = "editing";
        }
    }
    // Joins a window while it is scrolled: {output, box, ratio, window}, with the box in its monitor.
    property var scrolled: null
    // How it goes: {state: still, moved, lost or full; height; preview}.
    property var progress: ({state: "still", height: 0, preview: ""})
    function startScroll(chosen) {
        const whole = chosen.window.whole, job = {
            folder: shot.folder,
            window: chosen.window.id,
            box: [chosen.box.x - whole.x, chosen.box.y - whole.y, chosen.box.width, chosen.box.height].map(value => Math.round(value * chosen.ratio))
        };
        progress = {state: "still", height: 0, preview: ""};
        scrolled = chosen;
        stage = "scrolling";
        scroller.command = ["python3", Paths.script("scroll_capture.py"), JSON.stringify(job)];
        scroller.running = true;
    }
    function finishScroll() {
        if (stage === "scrolling")
            scroller.write("finish\n");
    }
    Process {
        id: scroller
        property bool ended: false
        stdinEnabled: true
        onStarted: ended = false
        stdout: SplitParser {
            onRead: line => {
                const said = Logic.answer(line);
                if (said.error)
                    capture.fail(said.error);
                else if (said.done)
                    capture.scrollDone(said);
                else
                    capture.progress = Object.assign({}, capture.progress, said);
            }
        }
        onExited: if (capture.stage === "scrolling")
            capture.fail("scroll_capture.py")
    }
    function scrollDone(picture) {
        scrolled = null;
        if (editor) {
            showImage(picture);
            return;
        }
        finish({strips: picture.tiles.map(tile => ({file: tile.file, width: picture.width, height: tile.height}))});
    }
    // Back to choosing, from the editor.
    function chooseAgain() {
        if (stage === "editing" && shot) {
            choice = null;
            stage = "choosing";
        }
    }
    // Makes the picture of a job, with the copy and the file that were asked for.
    function finish(job, then) {
        stage = "finishing";
        job.folder = shot.folder;
        if (purpose === "text") {
            job.language = textLanguage;
            worker.ask(["read", JSON.stringify(job)], answer => {
                close();
                capture.announceText(answer.text);
            });
            return;
        }
        job.copy = true;
        job.save = job.save || saves;
        worker.ask(["finish", JSON.stringify(job)], answer => {
            close();
            result = answer;
            if (then)
                then(answer);
        });
    }
    function announceText(text) {
        Language.execDetached(["notify-send", "-t", "3000", "--hint=boolean:suppress-sound:true",
            text ? Language.tr("Texto copiado", "Text copied") : Language.tr("No se encontró texto", "No text found"), text.slice(0, 200)]);
    }
    function cancel() {
        // Not while its file is being made.
        if (worker.running)
            return;
        // Nothing may be reported from it after this.
        stage = "idle";
        scroller.running = false;
        discard();
    }
    function fail(reason) {
        discard();
        error = Language.tr("No se pudo hacer la captura: ", "The screenshot failed: ") + reason;
    }
    function discard() {
        if (shot)
            Quickshell.execDetached(["rm", "-rf", "--", shot.folder]);
        close();
    }
    function close() {
        stage = "idle";
        shot = null;
        choice = null;
        scrolled = null;
        purpose = "";
        wholeScreen = false;
    }

    // What the thumbnail offers for the last capture.
    function keepResult() {
        if (result && !result.saved && !worker.running)
            worker.ask(["keep", result.file], answer => result = Object.assign({}, result, answer));
    }
    function revealResult() {
        Language.execDetached(["python3", Paths.script("screenshot.py"), "reveal", result.file]);
        dismiss();
    }
    function copyFile(file) {
        Quickshell.execDetached(["python3", Paths.script("screenshot.py"), "copy", file]);
    }
    // A picture that was already taken, back in the editor.
    function openImage(file) {
        if (active || worker.running)
            return false;
        purpose = "edit";
        // One that was only copied stays so.
        saves = result?.saved === true;
        stage = "freezing";
        dismiss();
        worker.ask(["open", file], answer => showImage(answer));
        return true;
    }
    function showImage(image) {
        const ratio = scaleOf(output);
        shot = {folder: image.folder, outputs: {}, windows: []};
        choice = {kind: "image", output: output, ratio: ratio, box: {x: 0, y: 0, width: image.width / ratio, height: image.height / ratio},
            tiles: image.tiles.map(tile => ({source: tile.file, x: 0, y: tile.top / ratio, width: image.width / ratio, height: tile.height / ratio}))};
        stage = "editing";
    }
    // Not the screen's devicePixelRatio: Wayland rounds a scale like 1.25 up to 2 in it.
    function scaleOf(name) {
        return Hyprland.monitors.values.find(each => each.name === name)?.scale || 1;
    }
    function screenOf(name) {
        return Quickshell.screens.find(each => each.name === name) ?? Quickshell.screens[0];
    }
    function dismiss() {
        result = null;
        error = "";
    }
    function openResult() {
        if (result)
            Language.execDetached(["xdg-open", result.file]);
        dismiss();
    }
    function pin(picture) {
        pins = pins.concat([Object.assign({serial: Date.now()}, picture)]);
    }
    // In the middle of the monitor, at its size or as large as fits.
    function pinResult() {
        const screen = screenOf(output), ratio = scaleOf(screen.name), width = result.width / ratio, height = result.height / ratio;
        const fit = Math.min(1, screen.width * .8 / width, screen.height * .8 / height);
        pin({file: result.file, output: screen.name, x: Math.round((screen.width - width * fit) / 2), y: Math.round((screen.height - height * fit) / 2), width: width * fit, height: height * fit});
    }
    function unpin(serial) {
        pins = pins.filter(each => each.serial !== serial);
    }

    Process {
        id: worker
        property var then: null
        property string answer: ""
        function ask(args, callback) {
            then = callback;
            answer = "";
            command = ["python3", Paths.script("screenshot.py")].concat(args);
            running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: worker.answer = text
        }
        onExited: {
            const data = Logic.answer(answer), callback = then;
            then = null;
            if (data.error) {
                capture.fail(data.error);
            } else if (callback) {
                callback(data);
            }
        }
    }
    FileView {
        id: storage
        path: Paths.screenshotState
        atomicWrites: true
        blockLoading: true
        printErrors: false
        onLoaded: capture.options = Logic.options(text())
    }
}
