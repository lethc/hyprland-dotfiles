import QtQuick
import QtTest
import "../../services/UpdateVersions.js" as Versions

TestCase {
    name: "UpdateVersions"
    function test_change_data() {
        return [
            {tag: "last number", from: "4.3.2-1", to: "4.3.3-1", old: "4.3.2", same: "4.3.", changed: "3"},
            {tag: "from the middle", from: "16.1.0-1", to: "16.2.0-1", old: "16.1.0", same: "16.", changed: "2.0"},
            {tag: "whole numbers", from: "1.19-1", to: "1.110-1", old: "1.19", same: "1.", changed: "110"},
            {tag: "all of it", from: "19.56994.1-1", to: "20.3155.1-1", old: "19.56994.1", same: "", changed: "20.3155.1"},
            {tag: "packaged again", from: "2.3.11-1", to: "2.3.11-2", old: "2.3.11-1", same: "", changed: "-2"},
            {tag: "one more number", from: "1.2-1", to: "1.2.1-1", old: "1.2", same: "1.2", changed: ".1"},
            {tag: "one number less", from: "1.2.3-1", to: "1.2-1", old: "1.2.3", same: "1.", changed: "2"},
            {tag: "same epoch", from: "2:1.0-1", to: "2:1.1-1", old: "1.0", same: "1.", changed: "1"},
            {tag: "new epoch", from: "5.0-1", to: "1:4.0-1", old: "5.0", same: "", changed: "1:4.0"},
            {tag: "from git", from: "r120.abc1234-1", to: "r121.def5678-1", old: "r120.abc1234", same: "", changed: "r121.def5678"},
            {tag: "no release", from: "1.0", to: "1.1", old: "1.0", same: "1.", changed: "1"},
            {tag: "missing", from: undefined, to: "1.1-1", old: "", same: "", changed: "1.1"}
        ];
    }
    function test_change(data) {
        compare(Versions.change(data.from, data.to), {old: data.old, same: data.same, changed: data.changed});
    }
}
