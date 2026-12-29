.pragma library
// Presentation profiles share services and controls; Kali also offers its own palette.
// i3 draws its bar, tabs and menus with i3wm's colour roles, filled from the
// selected palette (`theme` is the Theme singleton), so it follows Colours.
function i3Palette(theme) {
    return {
        background:theme.background, statusline:theme.text, separator:theme.muted,
        // A selected row's colours: the i3 palette gives i3's #285577 on #4c7899.
        focused:{border:theme.accent, background:theme.selection, text:theme.text},
        active:{border:theme.border, background:theme.surfaceAlt, text:theme.text},
        inactive:{border:theme.border, background:theme.surface, text:theme.muted},
        urgent:{border:theme.red, background:theme.red, text:theme.onAccent},
        // Network speed arrows; the values use the status line colour.
        arrow:theme.accent,
        good:theme.green, degraded:theme.yellow, bad:theme.red,
        // The launcher and other menus, in dmenu's layout.
        menu:{background:theme.background, text:theme.text, muted:theme.muted, hover:theme.surfaceAlt,
              selectedBackground:theme.selection, selectedText:theme.text}
    };
}

// Names shown in Settings and in the launcher's Desktop mode.
function catalog(english) {
    const tr=(es,en)=>english?en:es;
    return [
        {id:'current', title:tr('Skyline','Skyline'), subtitle:tr('Barra superior y dock','Top bar and dock')},
        {id:'bottom', title:tr('Groundwork','Groundwork'), subtitle:tr('Barra de tareas inferior','Bottom taskbar')},
        {id:'deepin', title:'Deepin / UOS', subtitle:tr('Aplicaciones centradas y paneles Deepin','Centred applications and Deepin panels')},
        {id:'kali', title:'Kali Linux', subtitle:tr('Barra compacta y colores originales de Kali','Compact panel and original Kali colours')},
        {id:'i3', title:'i3', subtitle:tr('Pestañas de workspaces y barra i3bar','Workspace tabs and an i3bar')}
    ];
}
var defaults = {
    current: {bottom:false,barHeight:24,controlHeight:20,panelRadius:20,controlRadius:9,panelOpacity:.80},
    bottom: {bottom:true,barHeight:44,controlHeight:30,panelRadius:8,controlRadius:4,panelOpacity:.96},
    deepin: {bottom:true,barHeight:52,controlHeight:32,panelRadius:12,controlRadius:6,panelOpacity:.90},
    kali: {bottom:false,barHeight:32,controlHeight:26,panelRadius:6,controlRadius:4,panelOpacity:.97},
    i3: {bottom:true,barHeight:24,controlHeight:20,panelRadius:0,controlRadius:0,panelOpacity:1}
};
function profile(id, overrides) {
    const base=defaults[id] || defaults.current;
    const values=Object.assign({},base,overrides || {});
    for(const key of ['barHeight','controlHeight','panelRadius','controlRadius','panelOpacity'])
        if(typeof values[key]!=='number' || !Number.isFinite(values[key])) values[key]=base[key];
    values.barHeight=Math.max(24,Math.min(64,values.barHeight));
    values.controlHeight=Math.max(20,Math.min(values.barHeight-4,values.controlHeight));
    values.panelRadius=Math.max(0,Math.min(32,values.panelRadius));
    values.controlRadius=Math.max(0,Math.min(16,values.controlRadius));
    values.panelOpacity=Math.max(.5,Math.min(1,values.panelOpacity));
    values.bottom=id==='bottom' || id==='deepin' || id==='i3';
    return values;
}
function barY(height, barHeight, bottom) {return bottom ? height-barHeight : 0;}
function popupY(barHeight, popupHeight, bottom, gap) {return bottom ? -popupHeight-gap : barHeight+gap;}

// Embedded Deepin details retain the overview footprint; other profiles keep
// their existing expanded detail pane. Always respect the monitor work area.
// The column is as tall as what it shows, up to the room there is. Deepin keeps the
// height of the controls, whose surface goes on behind the details.
function quickSettingsHeight(detailHeight,availableHeight,overviewHeight,details,deepin) {
    return Math.max(120,Math.min(availableHeight,details && !deepin?detailHeight:overviewHeight));
}
