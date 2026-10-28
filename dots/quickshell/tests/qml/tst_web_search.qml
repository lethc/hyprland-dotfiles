pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/WebSearchLogic.js" as Web

TestCase {
    name: "WebSearch"
    property var engines: [{label: "Google",value:"g"},{label:"Brave",value:"br"},{label:"Bing",value:"b"}]
    function test_unmatched_query_searches_default_instead_of_an_empty_list() {
        compare(Web.filter(engines,"a completely different query").length,0);
        compare(Web.submission(engines,"br","","a completely different query"),{engine:"br",query:"a completely different query"});
    }
    function test_matching_an_engine_name_does_not_select_it_implicitly() {
        compare(Web.filter(engines,"Google").length,1);
        compare(Web.submission(engines,"br","","Google"),{engine:"br",query:"Google"});
    }
    function test_explicit_engine_overrides_default_for_one_query() {
        compare(Web.submission(engines,"br","g"," query "),{engine:"g",query:"query"});
        compare(Web.submission(engines,"br","","next query"),{engine:"br",query:"next query"});
    }
    function test_invalid_saved_preference_falls_back_and_empty_query_never_submits() {
        compare(Web.engine(engines,"missing").value,"g");
        compare(Web.submission(engines,"br","","   "),null);
        compare(Web.submission([],"br","","query"),null);
    }
    function test_server_rejects_unknown_engines_empty_or_malformed_responses() {
        verify(Web.validResponse(engines,JSON.stringify({engine:"g",query:"data & unicode ñ"})));
        verify(!Web.validResponse(engines,JSON.stringify({engine:"evil",query:"data"})));
        verify(!Web.validResponse(engines,JSON.stringify({engine:"g",query:" "})));
        verify(!Web.validResponse(engines,"bad json"));
        verify(!Web.validResponse(engines,null));
    }
}
