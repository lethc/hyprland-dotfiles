.pragma library

const PURPOSES = ["copy", "save", "edit", "text"];
// What goes behind a window that is not opaque, or outside its rounded corners.
const BACKGROUNDS = ["system", "white", "black", "real", "transparent"];

function number(value, least, most, usual) {
    return typeof value === "number" && isFinite(value) ? Math.max(least, Math.min(most, Math.round(value))) : usual;
}
// The saved options, whatever the file holds.
function options(text) {
    let data = {};
    try {
        data = JSON.parse(text) || {};
    } catch (e) {}
    return {
        background: BACKGROUNDS.includes(data.background) ? data.background : "system",
        // Also to the folder of screenshots, besides the clipboard.
        save: data.save === true,
        colour: /^#[0-9a-f]{6}$/i.test(data.colour) ? data.colour.toLowerCase() : "#ff5252",
        width: number(data.width, 1, 20, 4),
        font: typeof data.font === "string" && data.font ? data.font : "Google Sans Flex",
        size: number(data.size, 8, 200, 20)
    };
}
function background(choice, theme) {
    return {white: "#ffffff", black: "#000000", real: "real", transparent: "transparent"}[choice] ?? (theme === "light" ? "#ffffff" : "#000000");
}
// What the script said; its last line is the answer.
function answer(text) {
    try {
        return JSON.parse(String(text).trim().split("\n").pop());
    } catch (e) {
        return {error: "screenshot.py"};
    }
}
