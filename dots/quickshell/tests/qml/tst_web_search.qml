pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../services/WebSearchLogic.js" as Web

TestCase {
    name: "WebSearch"
    property var engines: [{label:"Google",value:"g"},{label:"Brave",value:"br"},{label:"Bing",value:"b"},
        {label:"Reddit",value:"rd"},{label:"GitHub",value:"gh"},
        {label:"Traductor de Google (es)",value:"gt",aliases:["Google Translate (es)"]},
        {label:"Traductor de Google (en)",value:"gteng",aliases:["Google Translate (en)"]}]
    function test_unmatched_query_searches_default_instead_of_an_empty_list() {
        compare(Web.filter(engines,"a completely different query").length,0);
        compare(Web.submission(engines,"br","","a completely different query"),{engine:"br",query:"a completely different query"});
    }
    function test_exact_codes_and_names_select_the_engine_without_a_default_search_row() {
        for (const query of ["rd","Reddit","redd","redit"]) {
            compare(Web.filter(engines,query)[0].value,"rd");
            compare(Web.intent(engines,"g","",query).kind,"engine");
            compare(Web.intent(engines,"g","",query).engine,"rd");
            compare(Web.submission(engines,"g","",query),null);
        }
        compare(Web.intent(engines,"br","","Google"),{kind:"engine",engine:"g",query:""});
    }
    function test_exact_codes_rank_before_ambiguous_prefixes() {
        compare(Web.filter(engines,"g")[0].value,"g");
        compare(Web.filter(engines,"gh")[0].value,"gh");
        compare(Web.filter(engines,"gt")[0].value,"gt");
        compare(Web.filter(engines,"gteng")[0].value,"gteng");
    }
    function test_code_space_consumes_only_the_keyword_and_keeps_the_query() {
        compare(Web.keywordPrefix(engines,"rd "),{engine:"rd",query:""});
        compare(Web.keywordPrefix(engines,"  RD  café & linux "),{engine:"rd",query:"café & linux "});
        compare(Web.submission(engines,"g","","rd café & linux"),{engine:"rd",query:"café & linux"});
        compare(Web.keywordPrefix(engines,"gteng hello"),{engine:"gteng",query:"hello"});
        compare(Web.keywordPrefix(engines,"rdx hello"),null);
        compare(Web.keywordPrefix(engines,"red shoes"),null);
    }
    function test_name_keywords_are_case_insensitive_and_bilingual() {
        compare(Web.submission(engines,"g","","REDDIT news"),{engine:"rd",query:"news"});
        compare(Web.keywordPrefix(engines,"Google Translate (en) hola"),{engine:"gteng",query:"hola"});
        compare(Web.keywordPrefix(engines,"Traductor de Google (es) hello"),{engine:"gt",query:"hello"});
    }
    function test_ordinary_phrase_mentioning_a_provider_still_uses_default() {
        compare(Web.intent(engines,"br","","how to open reddit"),{kind:"search",engine:"br",query:"how to open reddit"});
    }
    function test_explicit_engine_is_not_replaced_by_words_inside_the_query() {
        compare(Web.submission(engines,"br","g","rd cats"),{engine:"g",query:"rd cats"});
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
