.pragma library
.import "Translations.js" as Messages

function localeName(code) { return code === "en_GB" ? "en_GB" : "es_ES"; }
function text(code, value) {
    return code === "en_GB" && Object.prototype.hasOwnProperty.call(Messages.english, value) ? Messages.english[value] : value;
}
function environment(code) {
    const british = code === "en_GB";
    return {LANG: british ? "en_GB.UTF-8" : "es_ES.UTF-8",
        LC_MESSAGES: british ? "en_GB.UTF-8" : "es_ES.UTF-8",
        LANGUAGE: british ? "en_GB:en" : "es_ES:es:en_GB:en", LC_ALL: ""};
}
