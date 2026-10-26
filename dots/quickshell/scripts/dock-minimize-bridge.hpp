#pragma once
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/managers/EventManager.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <unordered_map>
#include <format>
#include <utility>

// Observe native minimise/maximise requests, not click coordinates or focus.
// Dock and Snap retain their own policy, animation and restore metadata.
class DockMinimizeBridge {
  public:
    void start() {
        opened = Event::bus()->m_events.window.open.listen([this](PHLWINDOW window) { watch(window); });
        closed = Event::bus()->m_events.window.close.listen([this](PHLWINDOW window) { watches.erase(window->m_stableID); });
        for (const auto& window : Desktop::windowState()->windows()) watch(window);
    }
    void stop() {
        opened.reset(); closed.reset(); watches.clear();
    }

  private:
    struct Watch {
        CHyprSignalListener state;
    };
    CHyprSignalListener opened, closed;
    std::unordered_map<uint64_t, Watch> watches;

    static void request(const PHLWINDOWREF& reference, uint64_t stable, const std::string& action = "minimize") {
        const auto window = reference.lock();
        if (!window || !window->m_isMapped || window->m_stableID != stable || window->getPID() <= 0
            || !window->m_workspace || window->m_workspace->m_name == "special:quickshell-dock") return;
        g_pEventManager->postEvent({"custom",std::format("{},{},0x{:x},{},{}",action == "minimize" ? "quickshell-dock" : "quickshell-snap",action,
            reinterpret_cast<uintptr_t>(window.get()),window->getPID(),window->m_stableID)});
    }
    static void maximizeRequest(const PHLWINDOWREF& reference, uint64_t stable, bool maximize, bool toggle = false) {
        const auto window = reference.lock();
        if (!window || window->m_stableID != stable) return;
        // Preserve Hyprland's suppression of the maximise echo on fullscreen exit.
        if (maximize && window->m_suppressNextMaximize) {
            window->m_suppressNextMaximize = false;
            return;
        }
        request(reference,stable,toggle ? "toggle-maximize" : (maximize ? "maximize" : "unmaximize"));
    }
    void watch(const PHLWINDOW& window) {
        if (!window || !window->m_isMapped || watches.contains(window->m_stableID)) return;
        const PHLWINDOWREF reference = window;
        const auto stable = window->m_stableID;
        if (const auto surface = window->m_xdgSurface.lock(); surface && surface->m_toplevel) {
            const auto top = surface->m_toplevel;
            watches[stable].state = top->m_events.stateChanged.listen([reference,stable,top] {
                if (!top) return;
                if (top->m_state.requestsMinimize.value_or(false)) request(reference,stable);
                const auto maximize = std::exchange(top->m_state.requestsMaximize,std::nullopt);
                if (maximize.has_value()) maximizeRequest(reference,stable,*maximize);
            });
        } else if (const auto surface = window->m_xwaylandSurface.lock(); surface && !surface->m_overrideRedirect) {
            const WP<CXWaylandSurface> weak = surface;
            watches[stable].state = surface->m_events.stateChanged.listen([reference,stable,weak] {
                if (!weak) return;
                // Unlike xdg-shell, this XWM keeps the volatile request after
                // emitting stateChanged. Consume handled requests so an unrelated
                // fullscreen/metadata event cannot replay an old action.
                const auto minimize = std::exchange(weak->m_state.requestsMinimize,std::nullopt);
                if (minimize.value_or(false)) request(reference,stable);
                const auto maximize = std::exchange(weak->m_state.requestsMaximize,std::nullopt);
                // XWM converts both explicit and toggle EWMH actions to one bool.
                // Match Hyprland's native toggle semantics for that protocol.
                if (maximize.has_value()) maximizeRequest(reference,stable,*maximize,true);
            });
        }
    }
};
