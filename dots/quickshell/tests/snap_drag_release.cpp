#include "../scripts/snap-drag-release.hpp"
#include <cassert>
#include <iostream>

int main() {
    SnapDragRelease drag;
    const std::string window="0xabc,123,456", replacement="0xabc,123,457";
    constexpr uint32_t left=272, right=273;
    drag.press(left); drag.observe(window);
    assert(!drag.pending()); // Holding a title bar must keep the real grab.
    drag.release(left);
    assert(drag.pendingFor(window));
    assert(!drag.pendingFor(replacement));
    drag.observe(replacement);
    assert(!drag.pendingFor(replacement));
    drag.clearMove();
    assert(!drag.pending()); // Polling after release must not emit twice.

    drag.reset(); drag.press(left); drag.observe(window);
    drag.press(right); drag.release(right);
    assert(!drag.pending()); // An unrelated right click cannot end left drag.
    drag.release(left); assert(drag.pendingFor(window));

    drag.reset(); drag.press(right); drag.observe(window);
    drag.release(left); assert(!drag.pending());
    drag.release(right); assert(drag.pendingFor(window));

    drag.reset(); drag.press(left);
    drag.observe(window); drag.release(left); // Release observed before idle.
    assert(drag.pendingFor(window));

    drag.reset(); drag.observe(window); drag.release(left);
    assert(!drag.pending()); // No physical press: never stop a keyboard grab.
    drag.reset(); drag.press(left); drag.observe(window);
    drag.observe(replacement); drag.release(left);
    assert(!drag.pendingFor(replacement)); // Reused identities are not owned.
    std::cout << "PASS: button ownership, immediate left/right release, quick drags, unrelated buttons, duplicate ends and replaced targets\n";
}
