import QtQuick
import QtTest
import "../../services/UniversalSearchLogic.js" as Logic
TestCase {
    name:"UniversalSearch"
    function test_modes_and_prefixes() {
        compare(Logic.modes(false).length,18);
        for (const prefix of ["dic","dict","dictionary"]) { compare(Logic.modePrefix("@"+prefix+" casa").mode,"dictionary"); compare(Logic.modePrefix("@"+prefix+" casa").query,"casa"); }
        compare(Logic.modePrefix("@style i3").mode,"style");
        compare(Logic.keywordMode("tema ").mode,"style");
        compare(Logic.keywordMode("Theme dee").query,"dee");
        compare(Logic.keywordMode("temario"),null);
        compare(Logic.keywordMode("tema"),null);
        compare(Logic.keywordMode("color ").mode,"colors");
        compare(Logic.keywordMode("Colour dra").query,"dra");
        compare(Logic.keywordMode("colores ").mode,"colors");
        compare(Logic.keywordMode("colorido"),null);
        compare(Logic.modePrefix("@colors x").mode,"colors");
        compare(Logic.category("style",false),"Estilo del escritorio");
        compare(Logic.modePrefix("@files ext:pdf hola").mode,"files");
        compare(Logic.modePrefix("@files ext:pdf hola").query,"ext:pdf hola");
        compare(Logic.modePrefix("@herdr ").query,"");
        compare(Logic.modePrefix("ordinary query"),null);
        compare(Logic.modePrefix("@unknown x"),null);
    }
    function test_menu_actions_respect_visibility_and_enabled_state() {
        const menu=[{label:"File",children:[{id:1,label:"Open",shortcut:"Ctrl+O"},{id:2,label:"Hidden",visible:false},{id:3,label:"Disabled",enabled:false},{separator:true},{id:4,label:"Recent",submenu:true,children:[]}]}];
        const items=Logic.flattenMenus(menu,true,"");
        compare(items.length,1);compare(items[0].id,1);compare(items[0].subtitle,"File › Open");
        compare(Logic.filter(items,"file open").length,1);
        compare(Logic.filter(items,"hidden").length,0);
    }
    function test_file_sizes() {
        compare(Logic.size(0),"0 B");compare(Logic.size(1024),"1.0 KB");compare(Logic.size(1024*1024),"1.0 MB");
        compare(Logic.category("file",true),"Files");compare(Logic.category("file",false),"Archivos");
    }
    function test_language_filter() {
        const names={auto:["Detectar idioma","Detect language"],es:["Español","Spanish"],en:["Inglés","English"],de:["Alemán","German"],"zh-CN":["Chino (simplificado)","Chinese (Simplified)"],ja:["Japonés","Japanese"]};
        const langs=Object.keys(names).map(code=>({value:code,label:names[code][0]}));
        const ids=text=>Logic.filterLanguages(langs,names,text).map(l=>l.value);
        compare(ids("").length,6);
        compare(ids("ingl"),["en"]);
        compare(ids("INGLES"),["en"]);
        compare(ids("english"),["en"]);
        compare(ids("ale"),["de"]);
        compare(ids("simpl"),["zh-CN"]);
        compare(ids("ja")[0],"ja");
        compare(ids("es")[0],"es");
        compare(ids("xyz"),[]);
    }
}
