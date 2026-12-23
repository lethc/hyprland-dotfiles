pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/AudioMixerLogic.js" as Mixer

TestCase {
    name: "AudioMixer"
    function stream(id, name, volume) {
        return {id:id,isStream:true,isSink:true,ready:true,
            properties:{"application.id":name,"application.name":name},audio:{volume:volume,muted:false}};
    }
    function test_playback_filter_never_exposes_recording_or_device_controls() {
        const playback=stream(1,"app",1);
        const microphone=Object.assign({},playback,{isSink:false});
        const device=Object.assign({},playback,{isStream:false});
        const video=Object.assign({},playback,{audio:null});
        compare(Mixer.groups([playback,microphone,device,video,null]).length,1);
        verify(Mixer.isPlayback(playback));
        verify(!Mixer.isPlayback(microphone)); verify(!Mixer.isPlayback(device)); verify(!Mixer.isPlayback(video));
        Mixer.setPercentage([microphone,device],20);
        compare(playback.audio.volume,1);
        // Only the system volume row opts in to devices.
        const sink={id:9,isStream:false,isSink:true,ready:true,audio:{volume:.5,muted:false}};
        compare(Mixer.percentage([sink]),0);compare(Mixer.percentage([sink],true),13);
        Mixer.setPercentage([sink],30,true);fuzzyCompare(sink.audio.volume,.6694,.0001);
        Mixer.toggleMute([sink],true);verify(sink.audio.muted);verify(Mixer.allMuted([sink],true));
    }
    function test_same_app_groups_multiple_streams_and_fallbacks_are_stable() {
        const a=stream(1,"Editor",1), b=stream(2,"Editor",.5), c=stream(3,"Browser",1);
        const grouped=Mixer.groups([a,b,c]);
        compare(grouped.map(item=>item.appName),["Browser","Editor"]);
        compare(Mixer.appId(a),Mixer.appId(b));
        compare(Mixer.appId({id:4,properties:{"application.process.binary":"player"}}),"binary:player");
        compare(Mixer.appId({id:4,properties:{"application.name":"Player"}}),"name:Player");
        compare(Mixer.appId({id:4,properties:{"object.serial":"23"}}),"node:23");
    }
    function test_app_volume_only_changes_selected_streams_with_bounds() {
        const a=stream(1,"A",1), a2=stream(2,"A",.5), b=stream(3,"B",.8);
        Mixer.setPercentage([a,a2],35);
        fuzzyCompare(a.audio.volume,.35,.001); fuzzyCompare(a2.audio.volume,.35,.001);
        fuzzyCompare(b.audio.volume,.8,.001);
        compare(Mixer.percentage([a,a2]),35);
        Mixer.setPercentage([a],200);compare(a.audio.volume,1);
        Mixer.setPercentage([a],-1);compare(a.audio.volume,0);
        Mixer.setPercentage([b],NaN);fuzzyCompare(b.audio.volume,.8,.001);
    }
    function test_mute_applies_to_the_app_and_keeps_its_volume() {
        const a=stream(1,"A",.35), a2=stream(2,"A",.7), b=stream(3,"B",1);
        Mixer.toggleMute([a,a2]);verify(Mixer.allMuted([a,a2]));verify(!b.audio.muted);
        fuzzyCompare(a.audio.volume,.35,.001); fuzzyCompare(a2.audio.volume,.7,.001);
        Mixer.toggleMute([a,a2]);verify(!a.audio.muted);verify(!a2.audio.muted);
        a.audio.muted=true;Mixer.toggleMute([a,a2]);verify(Mixer.allMuted([a,a2]));
    }
    function test_disappearing_or_unbound_streams_are_not_modified() {
        const a=stream(1,"A",.4);a.ready=false;
        Mixer.setPercentage([a,null],80);Mixer.toggleMute([a,null]);
        fuzzyCompare(a.audio.volume,.4,.001);verify(!a.audio.muted);
        compare(Mixer.percentage([a,null]),0);verify(!Mixer.allMuted([a,null]));
    }
    function test_browser_detection_supports_native_and_flatpak_ids() {
        for (const name of ["Zen", "zen-bin", "org.mozilla.firefox", "com.brave.Browser", "chromium", "google-chrome-stable", "microsoft-edge", "io.gitlab.librewolf-community"])
            verify(Mixer.isBrowser([stream(1,name,1)]), name);
        verify(!Mixer.isBrowser([stream(1,"Telegram",1)]));
        verify(!Mixer.isBrowser([stream(1,"zenith-player",1)]));
    }
    function test_duplicate_titles_are_independent_and_renaming_keeps_identity() {
        const a=stream(1,"Zen",1), b=stream(2,"Zen",.8);
        a.properties["media.name"]="Same video"; b.properties["media.name"]="Same video";
        a.properties["object.serial"]="100"; b.properties["object.serial"]="101";
        let entries=Mixer.streamEntries([a,b]);
        compare(entries.length,2);verify(entries[0].appId!==entries[1].appId);
        const key=entries[0].appId;
        Mixer.setPercentage(Mixer.nodesForStream([a,b],key),25);
        fuzzyCompare(a.audio.volume,.25,.001);fuzzyCompare(b.audio.volume,.8,.001);
        Mixer.toggleMute(Mixer.nodesForStream([a,b],key));verify(a.audio.muted);verify(!b.audio.muted);
        a.properties["media.name"]="New title";
        entries=Mixer.streamEntries([b,a]);compare(entries[0].appId,key);compare(entries[0].appName,"New title");
        // PipeWire can reuse a node ID after a stream closes. Its serial changes.
        const replacement=stream(1,"Zen",1);replacement.properties["object.serial"]="102";
        compare(Mixer.nodesForStream([replacement,b],key).length,0);
    }
    function test_stream_list_handles_capture_unbound_missing_titles_and_closed_tabs() {
        const a=stream(10,"Zen",1), b=stream(2,"Zen",1), capture=stream(3,"Zen",1), pending=stream(4,"Zen",1);
        capture.isSink=false;pending.ready=false;b.properties["media.title"]="Fallback title";
        const entries=Mixer.streamEntries([a,b,capture,pending]);
        compare(entries.length,2);compare(entries[0].appId,"stream:2");compare(entries[0].appName,"Fallback title");
        compare(entries[1].appName,"");compare(Mixer.nodesForStream([b],Mixer.streamId(a)).length,0);
        compare(Mixer.groups([a,b]).length,1);
    }
    ListModel { id: streamModel }
    Repeater {
        id: streamRows
        model: streamModel
        Item { required property string appId }
    }
    function test_stream_slider_survives_title_changes_and_other_tabs_closing() {
        const a=stream(1,"Zen",1), b=stream(2,"Zen",1);
        Mixer.reconcile(streamModel,Mixer.streamEntries([a,b]));
        const row=streamRows.itemAt(0);verify(row);
        a.properties["media.name"]="Changed";
        Mixer.reconcile(streamModel,Mixer.streamEntries([a,b]));compare(streamRows.itemAt(0),row);
        Mixer.reconcile(streamModel,Mixer.streamEntries([a]));compare(streamRows.itemAt(0),row);
        Mixer.reconcile(streamModel,[]);compare(streamRows.count,0);
    }
    ListModel { id: model }
    Repeater {
        id: rows
        model: model
        Item { required property string appId }
    }
    function test_stream_updates_preserve_existing_slider_delegates() {
        const a=stream(1,"A",1), a2=stream(2,"A",.5), b=stream(3,"B",1);
        Mixer.reconcile(model,Mixer.groups([a,b]));
        compare(rows.count,2);const row=rows.itemAt(0);verify(row);
        Mixer.reconcile(model,Mixer.groups([a,a2,b]));compare(rows.itemAt(0),row);
        Mixer.setPercentage([a,a2],30);
        Mixer.reconcile(model,Mixer.groups([a,a2,b]));compare(rows.itemAt(0),row);
        Mixer.reconcile(model,Mixer.groups([a]));compare(rows.itemAt(0),row);
        Mixer.reconcile(model,[]);compare(rows.count,0);
    }
    function output(volume, muted) { return {ready: true, isStream: false, isSink: true, audio: {volume: volume, muted: !!muted}}; }
    function test_the_output_of_the_bars() {
        compare(Mixer.deviceStatus(output(.5165)), {percentage: 14, muted: false});
        compare(Mixer.deviceStatus(output(.4, true)), {percentage: 6, muted: true});
        compare(Mixer.deviceStatus(null), null);
        compare(Mixer.deviceStatus({ready: false, isSink: true, audio: {volume: 1}}), null);
        compare(Mixer.deviceStatus(output(NaN)), null);
    }
    function test_every_percentage_of_the_output_can_be_set() {
        const sink = output(1);
        for (let value = 0; value <= 100; ++value) { Mixer.setPercentage([sink], value, true); compare(Mixer.deviceStatus(sink).percentage, value); }
    }
    function test_short_system_sounds_are_not_listed_and_tracking_never_reads_properties() {
        const make = role => ({ready: true, isStream: true, isSink: true, id: 7, audio: {volume: 1, muted: false}, properties: {"application.name": "pw-play", "object.serial": 7, "media.role": role}});
        compare(Mixer.groups([make("Notification")]).length, 0); compare(Mixer.streamEntries([make("Notification")]).length, 0);
        compare(Mixer.groups([make("Music")]).length, 1); compare(Mixer.streamEntries([make("Music")]).length, 1);
        // Reading them while choosing what to track crashes Quickshell 0.3.2.
        const node = make("Music"); let read = false;
        Object.defineProperty(node, "properties", {get: () => { read = true; return {}; }});
        verify(Mixer.isPlayback(node)); verify(!read);
    }
    function test_quick_steps_add_up_and_stay_within_range() {
        const sink = output(.5165);
        for (let i = 0; i < 4; ++i) Mixer.stepDevice(sink, 5);
        compare(Mixer.deviceStatus(sink).percentage, 34);
        for (let i = 0; i < 20; ++i) Mixer.stepDevice(sink, 5);
        compare(sink.audio.volume, 1);
        for (let i = 0; i < 30; ++i) Mixer.stepDevice(sink, -5);
        compare(sink.audio.volume, 0);
        // The keys can go past 100 %: a step up must not bring it down.
        const loud = output(1.2); Mixer.stepDevice(loud, 5); compare(loud.audio.volume, 1.2); Mixer.stepDevice(loud, -5); compare(loud.audio.volume, 1);
        verify(!Mixer.stepDevice(null, 5)); verify(Mixer.stepDevice(output(1), 5));
    }
    function test_the_keys_have_no_limit() {
        const sink = output(1);
        Mixer.stepDevice(sink, 5, Infinity); Mixer.stepDevice(sink, 5, Infinity); compare(Mixer.deviceStatus(sink).percentage, 110);
        Mixer.stepDevice(sink, -5, Infinity); compare(Mixer.deviceStatus(sink).percentage, 105);
        for (let i = 0; i < 30; ++i) Mixer.stepDevice(sink, -5, Infinity);
        compare(sink.audio.volume, 0);
    }
}
