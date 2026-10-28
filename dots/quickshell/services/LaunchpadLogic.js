.pragma library

function columns(width) { return Math.max(3, Math.min(7, Math.floor(width / 156))); }
function move(index, direction, columns, count) {
    if (!count) return -1;
    const steps = {left: -1, right: 1, up: -columns, down: columns,
                   previous: -columns * 3, next: columns * 3};
    if (direction === "first") return 0;
    if (direction === "last") return count - 1;
    return Math.max(0, Math.min(count - 1, Math.max(0, index) + (steps[direction] || 0)));
}
