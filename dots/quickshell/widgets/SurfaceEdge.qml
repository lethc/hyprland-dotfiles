pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A one-pixel neutral rim and a short inward falloff. With `sheen`, Skyline glass also gets a soft
// light across its upper part, strongest at the top and at the left corner, like light on a pane;
// otherwise the centre and the compositor's existing blur remain untouched.
Canvas {
    id: edge
    property real radius: DesktopStyle.i3 ? 0 : 20
    property real strength: 1
    // How much light the pane catches, 0 for none (the Skyline style only).
    property real sheen: 0
    readonly property color ink: Theme.text
    readonly property bool light: Theme.mode === "light"
    enabled: false
    z: 100
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Cooperative
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onRadiusChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onSheenChanged: requestPaint()
    onInkChanged: requestPaint()
    onLightChanged: requestPaint()
    onAvailableChanged: if (available)
        requestPaint()
    function roundedPath(ctx, x, y, w, h, r) {
        r = Math.max(0, Math.min(r, w / 2, h / 2));
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.lineTo(x + w - r, y);
        ctx.arcTo(x + w, y, x + w, y + r, r);
        ctx.lineTo(x + w, y + h - r);
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
        ctx.lineTo(x + r, y + h);
        ctx.arcTo(x, y + h, x, y + h - r, r);
        ctx.lineTo(x, y + r);
        ctx.arcTo(x, y, x + r, y, r);
        ctx.closePath();
    }
    function tint(alpha) {
        const neutral = (ink.r + ink.g + ink.b) / 3;
        return Qt.rgba(neutral, neutral, neutral, Math.max(0, Math.min(1, alpha * strength)));
    }
    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (width < 2 || height < 2 || strength <= 0)
            return;
        if (sheen > 0 && DesktopStyle.skyline) {
            const peak = (light ? .24 : .09) * sheen;
            const fill = (gradient, alpha) => {
                gradient.addColorStop(0, Qt.rgba(1, 1, 1, alpha));
                gradient.addColorStop(1, Qt.rgba(1, 1, 1, 0));
                ctx.fillStyle = gradient;
                roundedPath(ctx, .5, .5, width - 1, height - 1, radius - .5);
                ctx.fill();
            };
            fill(ctx.createLinearGradient(0, 0, 0, Math.max(1, Math.min(height * .5, 90))), peak);
            fill(ctx.createLinearGradient(0, 0, Math.max(1, Math.min(width * .45, 140)), 0), peak * .55);
        }
        ctx.lineWidth = 1;
        for (let i = 0; i < 6; i++) {
            const inset = i + .5, w = width - 2 * inset, h = height - 2 * inset;
            if (w <= 0 || h <= 0)
                break;
            const alpha = i === 0 ? (light ? .15 : .20) : (light ? .042 : .055) * Math.pow(1 - i / 6, 2);
            const sheen = i === 0 ? (light ? .04 : .14) : alpha * .3;
            const gradient = ctx.createLinearGradient(0, 0, width, height);
            gradient.addColorStop(0, tint(alpha + sheen));
            gradient.addColorStop(.6, tint(alpha));
            gradient.addColorStop(1, tint(alpha * .8));
            ctx.strokeStyle = gradient;
            roundedPath(ctx, inset, inset, w, h, radius - inset);
            ctx.stroke();
        }
    }
}
