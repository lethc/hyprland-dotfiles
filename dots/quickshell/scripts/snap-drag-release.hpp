#pragma once
#include <cstdint>
#include <optional>
#include <set>
#include <string>

// Associate a compositor MOVE with its physical initiating button. A release
// of a different button must never end that gesture or a replacement window.
class SnapDragRelease {
  public:
    void press(uint32_t button) {
        held.insert(button);
        latest = button;
        if (!owner) blocked = false;
    }
    void observe(const std::string& identity) {
        if (owner && window != identity) {
            clearMove();
            blocked = true;
        }
        if (!owner && !blocked && latest && held.contains(*latest)) {
            owner = latest;
            window = identity;
        }
    }
    void release(uint32_t button) {
        const bool wasHeld = held.erase(button) != 0;
        if (wasHeld && owner == button) released = true;
    }
    bool pending() const { return released; }
    bool pendingFor(const std::string& identity) const { return released && owner && window == identity; }
    void clearMove() {
        owner.reset();
        window.clear();
        released = false;
    }
    void reset() {
        clearMove();
        held.clear();
        latest.reset();
        blocked = false;
    }

  private:
    std::set<uint32_t> held;
    std::optional<uint32_t> latest, owner;
    std::string window;
    bool released = false;
    bool blocked = false;
};
