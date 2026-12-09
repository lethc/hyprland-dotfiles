.pragma library

// Texts and choices for the Bluetooth bar tile and popup. `tr(spanish, english)` picks the language.

// Icon of the bar tile for a summary (see scripts/bluetooth-control.py).
function icon(summary) {
    return ({off: "bluetooth_disabled", idle: "bluetooth", connected: "bluetooth_connected", problem: "bluetooth_searching"})[summary] || "bluetooth";
}

function stateText(state, tr) {
    switch (state) {
    case "ready":
        return tr("Audio funcionando", "Audio working");
    case "call-profile":
        return tr("Perfil de llamadas (calidad baja)", "Call profile (low quality)");
    case "no-audio":
        return tr("Conectado, pero sin audio: falta el enlace de sonido", "Connected, but no audio: the sound link is missing");
    case "profile-off":
        return tr("Conectado, pero el perfil de audio está apagado", "Connected, but the audio profile is off");
    case "not-default":
        return tr("Conectado, pero el sonido sale por otro dispositivo", "Connected, but the sound plays on another output");
    case "connected":
        return tr("Conectado", "Connected");
    default:
        return tr("Desconectado", "Disconnected");
    }
}

function actionText(device, tr) {
    if (device.state === "disconnected")
        return tr("Conectar", "Connect");
    if (device.state === "call-profile")
        return tr("Usar música", "Use music");
    return tr("Reparar audio", "Repair audio");
}

function resultText(result, tr) {
    if (!result)
        return "";
    if (result.action === "repair") {
        if (result.ok)
            return tr("Audio reparado", "Audio repaired");
        if (result.reason === "connect")
            return tr("No se pudo conectar. ¿Están encendidos y cerca?", "Could not connect. Are they on and nearby?");
        if (result.reason === "unavailable")
            return tr("No hay un adaptador Bluetooth", "No Bluetooth adapter");
        return tr("Sigue sin audio. Prueba a apagarlos y encenderlos.", "Still no audio. Try turning them off and on.");
    }
    if (result.ok)
        return "";
    return tr("La acción de Bluetooth falló", "The Bluetooth action failed");
}

// One line for the tooltip of the bar tile.
function tooltip(bluetooth, tr) {
    if (!bluetooth.powered)
        return tr("Bluetooth apagado · Clic para ver", "Bluetooth off · Click to open");
    const connected = bluetooth.devices.filter(device => device.connected);
    if (!connected.length)
        return tr("Bluetooth · Sin dispositivos conectados", "Bluetooth · No devices connected");
    return connected.map(device => device.name + " · " + stateText(device.state, tr)
        + (device.battery !== null && device.battery !== undefined ? " · " + device.battery + "%" : "")).join("\n");
}
