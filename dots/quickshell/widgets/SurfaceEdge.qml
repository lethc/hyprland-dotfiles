pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// A one-pixel neutral rim and a short inward falloff. Only the rim is painted;
// the centre and the compositor's existing blur remain untouched.
Canvas {
    id: edge
    property real radius: DesktopStyle.i3 ? 0 : 20
    property real strength: 1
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
