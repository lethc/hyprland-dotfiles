pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/AudioCaptureLogic.js" as Capture

TestCase {
    name: "AudioCapture"
    readonly property int active: 4
    function stream(app, properties, extra) {
        return Object.assign({isStream: true, isSink: false, ready: true, audio: {}, name: app,
            properties: Object.assign({"application.name": app}, properties)}, extra);
    }
    readonly property var mic: ({isStream: false, isSink: false, name: "alsa", description: "Micro"})
    readonly property var speaker: ({isStream: false, isSink: true, name: "sink", description: "Altavoz"})
    function link(target, source, state) { return {target: target, source: source, state: state ?? active} }
    function names(links) { return Capture.recorders(links, active).map(app => app.appName) }

    function test_only_a_running_recording_counts() {
        const app = stream("Grabadora", {});
        compare(names([link(app, mic)]), ["Grabadora"]);
        compare(names([link(app, mic, 3)]), []);
        compare(names([link(stream("Nueva", {}, {ready: false}), mic)]), []);
        compare(names([]), []);
    }
    function test_playback_and_devices_are_not_recordings() {
        verify(!Capture.isCapture(link(stream("Zen", {}, {isSink: true}), mic)));
        verify(!Capture.isCapture(link(speaker, stream("Zen", {}, {isSink: true}))));
        verify(!Capture.isCapture(link(stream("Pantalla", {}, {audio: null}), mic)));
        verify(!Capture.isCapture(link(null, mic))); verify(!Capture.isCapture(null));
        verify(Capture.isCapture(link(stream("Zen", {}), mic)));
    }
    // What picks the nodes to track never reads their properties: Quickshell 0.3.2 crashes.
    function test_the_tracked_links_do_not_depend_on_properties() {
        const node = stream("Zen", {});
        Object.defineProperty(node, "properties", {get: () => { throw new Error("read") }});
        verify(Capture.isCapture(link(node, mic)));
    }
    function test_meters_and_filters_are_not_recordings() {
        compare(names([link(stream("Mezclador", {"stream.monitor": "true"}), mic), link(stream("Medidor", {"resample.peaks": true}), mic),
            link(stream("Ruido", {"node.link-group": "filter-1"}), mic), link(stream("Zen", {"stream.monitor": "false"}), mic)]), ["Zen"]);
    }
    function test_an_application_is_one_entry_with_all_it_hears() {
        const chrome = {"application.process.binary": "chrome", "application.process.id": 42};
        const found = Capture.recorders([link(stream("Google Chrome input", chrome), mic), link(stream("Google Chrome input", chrome), mic),
            link(stream("Google Chrome input", chrome), speaker), link(stream("Audacity", {}), mic)], active);
        compare(found.map(app => app.appName), ["Audacity", "Google Chrome"]);
        compare(found[1].process, "chrome"); compare(found[1].pid, "42"); compare(found[1].devices, "Micro, Altavoz");
        verify(found[1].microphone && found[1].system); verify(found[0].microphone && !found[0].system);
    }
    function test_a_browser_tells_the_page_that_listens() {
        const pages = (app, title) => Capture.recorders([link(stream(app, {"media.name": title}), mic)], active)[0].pages;
        compare(pages("Zen", "Meet"), "Meet"); compare(pages("Firefox", " Microsoft Teams "), "Microsoft Teams");
        // Fixed names say nothing, and other applications put files there.
        for (const title of ["", "RecordStream", "AudioStream", "Google Chrome input", "google chrome"])
            compare(pages("Google Chrome", title), "", title);
        compare(pages("pw-record", "/home/me/note.wav"), "");
        const two = Capture.recorders(["Meet", "Teams", "Meet"].map(title => link(stream("Zen", {"media.name": title}), mic)), active);
        compare(two.length, 1); compare(two[0].pages, "Meet, Teams");
    }
    function test_another_applications_sound_is_not_a_microphone() {
        verify(Capture.recorders([link(stream("OBS", {}), stream("Zen", {}, {isSink: true}))], active)[0].system);
    }
}
