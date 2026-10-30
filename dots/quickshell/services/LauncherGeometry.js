// Logical screen coordinates; reserve the dock even while it is auto-hidden so
// revealing it never covers a search result or preview control.
function bounds(width, height, barHeight, dock, bottomBar = false) {
    const gap = 24;
    let left = gap, right = gap, top = (bottomBar ? 0 : barHeight) + gap, bottom = (bottomBar ? barHeight : 0) + gap;
    if (dock.enabled) {
        // Use the configured maximum icon size: the actual dock can shrink to
        // fit many pins, but may grow again when entries change or on hover.
        const edge = dock.iconSize * dock.magnification + 2 * dock.padding + dock.margin + 12;
        if (dock.position === "left") left += edge;
        else if (dock.position === "right") right += edge;
        else bottom += edge;
    }
    return {x: left, y: top, width: Math.max(1, width - left - right),
            height: Math.max(1, height - top - bottom)};
}

function height(preferred, area) {
    // Leave breathing room on short displays without shrinking the typography.
    return Math.min(preferred, Math.floor(area.height * 0.90));
}
