pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../core/ClockFormat.js" as Clock
import "../../modules/notifications/RelativeTime.js" as Age
import "../../modules/notifications/NotificationIcons.js" as Icons
TestCase {
    name: "DateClockAndNotificationAge"
    function test_default_has_short_weekday() {
        compare(Clock.pattern({}), "ddd d MMM · h:mm AP");
        compare(Clock.pattern({clockWeekdayStyle:"long"}), "dddd d MMM · h:mm AP");
        const date = new Date(2026,9,28,16,5,9);
        const es = Clock.format(date, Qt.locale("es_PE"), {});
        verify(es.toLowerCase().includes("mié"));verify(!es.toLowerCase().includes("miércoles"));
        verify(es.includes("4:05"));
        const en = Clock.format(date, Qt.locale("en_GB"), {});
        verify(en.includes("Wed"));verify(!en.includes("Wednesday"));
    }
    function test_formats_order_and_visibility_are_independent() {
        compare(Clock.pattern({clockWeekdayStyle:"short",clockDateFormat:"dmy",clockShowYear:true,clock24Hour:true,clockShowSeconds:true,clockOrder:"time-date"}), "HH:mm:ss · ddd dd/MM/yyyy");
        compare(Clock.pattern({clockShowWeekday:false,clockShowTime:false,clockDateFormat:"mdy"}), "MM/dd");
        compare(Clock.pattern({clockShowDate:false,clockShowTime:false}), "ddd");
        compare(Clock.pattern({clockShowDate:false,clockShowWeekday:false,clock24Hour:true}), "HH:mm");
    }
    function test_deepin_clock_lines_keep_visibility_and_order_preferences(){
        const date=new Date(2026,9,30,16,5,9),locale=Qt.locale("en_GB");
        const defaults=Clock.deepinLines(date,locale,{});compare(defaults.length,2);verify(defaults[0].includes("4:05"));compare(defaults[1],"30/10/2026");
        const custom=Clock.deepinLines(date,locale,{clockShowTime:false,clockShowWeekday:true,clockShowDate:false});compare(custom,["Fri"]);
        const ordered=Clock.deepinLines(date,locale,{clockOrder:"date-time",clock24Hour:true});compare(ordered[0],"30/10/2026");compare(ordered[1],"16:05");
    }
    function test_hidden_period_keeps_twelve_hour_clock() {
        const date = new Date(2026,9,28,16,5,9);
        for (const locale of [Qt.locale("es_PE"),Qt.locale("en_GB")]) {
            const text = Clock.format(date,locale,{clockShowDate:false,clockShowWeekday:false,clockShowPeriod:false});
            compare(text,"4:05");
        }
    }
    function test_preserves_other_preferences_and_prevents_empty_clock() {
        const original={webSearchEngine:"y",clockShowDate:false,clockShowWeekday:false,clockShowTime:true};
        compare(Clock.validChange(original,"clockShowTime",false),null);
        const changed=Clock.validChange(original,"clockShowSeconds",true);
        compare(changed.webSearchEngine,"y");
        compare(original.clockShowSeconds,undefined);
        for (const [key,value] of [["clockOrder","random"],["clockShowDate","yes"],["__proto__",{}],["unknown",true]])
            compare(Clock.validChange({},key,value),null);
    }
    function test_each_part_of_the_clock_is_one_choice() {
        compare(["weekday", "date", "time"].map(part => Clock.chosen({}, part)), ["short", "text", "12h"]);
        for (const part of Object.keys(Clock.choices)) for (const value of Object.keys(Clock.choices[part])) {
            const next = Clock.choose({webSearchEngine: "y"}, part, value);
            compare(Clock.chosen(next, part), value); compare(next.webSearchEngine, "y");
        }
        compare(Clock.chosen({clock24Hour: true, clockShowPeriod: false}, "time"), "24h");
        const onlyTime = {clockShowDate: false, clockShowWeekday: false};
        compare(Clock.choose(onlyTime, "time", "none"), null); compare(Clock.chosen(Clock.choose(onlyTime, "date", "dmy"), "date"), "dmy");
        for (const [part, value] of [["time", "13h"], ["second", "none"], ["__proto__", "x"], ["date", "constructor"]]) compare(Clock.choose({}, part, value), null);
    }
    function test_restoring_forgets_only_the_clock() {
        verify(!Clock.changed({})); verify(!Clock.changed({clockShowYear: false, webSearchEngine: "y"})); verify(Clock.changed({clock24Hour: true}));
        compare(Clock.restored({clock24Hour: true, clockOrder: "time-date", webSearchEngine: "y"}), {webSearchEngine: "y"});
    }
    function test_notification_age_updates_and_handles_clock_skew() {
        const now=1700000000000;
        compare(Age.label(now-45000,now,false),"ahora");
        compare(Age.label(now-14*60000,now,false),"hace 14 min");
        compare(Age.label(now-14*60000,now,true),"14m ago");
        compare(Age.label(now-4*3600000,now,true),"4h ago");
        compare(Age.label(now-3*86400000,now,false),"hace 3 d");
        compare(Age.label(now+5000,now,true),"now");
        compare(Age.label(0,now,true),"");
        compare(Age.label(NaN,now,true),"");
    }
    function test_icon_hints_are_left_icons_but_photos_remain_attachments() {
        const libnotify={appIcon:"",hints:{"image-path":"utilities-terminal"}};
        compare(Icons.iconName(libnotify),"utilities-terminal");
        compare(Icons.imageIsIcon(libnotify),true);
        const photo={appIcon:"telegram",hints:{"image-path":"/tmp/photo.png"}};
        compare(Icons.iconName(photo),"telegram");
        compare(Icons.imageIsIcon(photo),false);
        compare(Icons.imageIsIcon({hints:{"image-path":"utilities-terminal","image-data":[1,2,3]}}),false);
        compare(Icons.resolvedSource("image://icon/terminal",()=>"incorrect"),"image://icon/terminal");
        compare(Icons.resolvedSource("file:///tmp/icon.png",()=>"incorrect"),"file:///tmp/icon.png");
        compare(Icons.resolvedSource("terminal",name=>"resolved:"+name),"resolved:terminal");
    }
}
