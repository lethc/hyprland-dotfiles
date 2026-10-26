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

// Observe actual client minimise requests, not click coordinates or focus.
// Policy, animation and restore metadata remain in the existing dock queue.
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

    static void request(const PHLWINDOWREF& reference, uint64_t stable) {
        const auto window = reference.lock();
        if (!window || !window->m_isMapped || window->m_stableID != stable || window->getPID() <= 0
            || !window->m_workspace || window->m_workspace->m_name == "special:quickshell-dock") return;
        g_pEventManager->postEvent({"custom",std::format("quickshell-dock,minimize,0x{:x},{},{}",
            reinterpret_cast<uintptr_t>(window.get()),window->getPID(),window->m_stableID)});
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
            });
        }
    }
};
