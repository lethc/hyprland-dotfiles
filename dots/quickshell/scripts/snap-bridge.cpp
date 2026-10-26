// Observe real compositor gestures; guarded re-anchoring preserves the grab after resize.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/managers/EventManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <lua.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <chrono>
#include <format>
#include <stdexcept>
#include "snap-drag-release.hpp"
#include "dock-minimize-bridge.hpp"

static CHyprSignalListener motion, button, configReload;
static UP<SEventLoopDoLaterLock> idle;
static SP<CEventLoopTimer> poll;
static std::string last, releasePacket;
static SnapDragRelease releaseTracker;
static DockMinimizeBridge dockMinimize;
static auto previous = std::chrono::steady_clock::now();

static std::string packet(const std::string& identity) {
    const auto cursor = g_pInputManager->getMouseCoordsInternal();
    for (const auto& monitor : State::monitorState()->monitors()) {
        const auto& p = monitor->m_position;
        const auto& s = monitor->m_size;
        if (cursor.x >= p.x && cursor.x < p.x+s.x && cursor.y >= p.y && cursor.y < p.y+s.y)
            return std::format("{},{},{:.2f},{:.2f}",identity,monitor->m_name,cursor.x,cursor.y);
    }
    return {};
}

static std::string identityOf(const PHLWINDOW& window) {
    return std::format("0x{:x},{},{}",reinterpret_cast<uintptr_t>(window.get()),window->getPID(),window->m_stableID);
}

static bool floatingMove(const PHLWINDOW& window) {
    const auto& drag = g_layoutManager->dragController();
    return window && window->m_isMapped && window->m_isFloating && drag->mode() == MBIND_MOVE
        && !Fullscreen::controller()->isFullscreen(window)
        && (!window->m_workspace || window->m_workspace->m_name != "special:quickshell-dock");
}

static void finish() {
    poll->updateTimeout(std::nullopt);
    if (!releasePacket.empty()) {
        // Keep the exact release position, even if the cursor moves before
        // the idle callback runs. Also cover a quick press/move/release.
        last = releasePacket;
        g_pEventManager->postEvent({"custom", "quickshell-snap,move," + last});
    }
    if (!last.empty()) {
        const auto third = last.find(',',last.find(',',last.find(',')+1)+1);
        const auto ending = releasePacket.empty() ? packet(last.substr(0,third)) : releasePacket;
        g_pEventManager->postEvent({"custom", "quickshell-snap,end," + (ending.empty() ? last : ending)});
    }
    last.clear(); releasePacket.clear(); releaseTracker.clearMove();
}

static void sample() {
    const auto& drag = g_layoutManager->dragController();
    const auto target = drag->target();
    const auto window = target ? target->window() : nullptr;
    const bool moving = window && window->m_isMapped && drag->mode() == MBIND_MOVE;
    if (!moving) { finish(); return; }
    const auto identity = identityOf(window);
    if (releaseTracker.pending() && !releaseTracker.pendingFor(identity)) releasePacket.clear();
    if (floatingMove(window)) {
        releaseTracker.observe(identity);
        if (releaseTracker.pendingFor(identity)) {
            // Hyprbars/CSD may leave a MOVE active when release occurs over
            // another surface. End only our verified floating gesture, after
            // normal input handlers have seen the original button release.
            g_layoutManager->endDragTarget();
            finish();
            return;
        }
    }
    if (window->m_workspace && window->m_workspace->m_name == "special:quickshell-dock") return;
    poll->updateTimeout(std::chrono::milliseconds(32));
    if (!drag->dragThresholdReached()) return;
    const auto now = std::chrono::steady_clock::now();
    if (now - previous < std::chrono::milliseconds(30)) return;
    previous = now;
    last = packet(identityOf(window));
    if (last.empty()) return;
    g_pEventManager->postEvent({"custom", "quickshell-snap,move," + last});
}

static void observeButton(const IPointer::SButtonEvent& event) {
    if (event.state == WL_POINTER_BUTTON_STATE_PRESSED) {
        releaseTracker.press(event.button);
        return;
    }
    const auto& drag = g_layoutManager->dragController();
    const auto target = drag->target();
    const auto window = target ? target->window() : nullptr;
    if (floatingMove(window)) releaseTracker.observe(identityOf(window));
    releaseTracker.release(event.button);
    if (floatingMove(window) && releaseTracker.pendingFor(identityOf(window)) && drag->dragThresholdReached())
        releasePacket = packet(identityOf(window));
}
// Read-only role lookup: Lua's window wrapper does not expose protocol parents.
static int windowRole(lua_State* L) {
    const std::string address = luaL_checkstring(L, 1);
    const auto pid = luaL_checkinteger(L, 2);
    const auto stable = luaL_checkinteger(L, 3);
    for (const auto& window : Desktop::windowState()->windows()) {
        if (std::format("0x{:x}", reinterpret_cast<uintptr_t>(window.get())) != address || window->getPID() != pid || window->m_stableID != stable)
            continue;
        const auto parent = window->parent();
        if (parent && parent->m_isMapped)
            lua_pushstring(L, std::format("0x{:x}", reinterpret_cast<uintptr_t>(parent.get())).c_str());
        else
            lua_pushnil(L);
        lua_pushboolean(L, window->isModal());
        return 2;
    }
    lua_pushnil(L); lua_pushboolean(L, false);
    return 2;
}
// Snapshot only: Lua owns placement policy and excludes protected windows.
static int dragState(lua_State* L) {
    const auto& drag = g_layoutManager->dragController();
    const auto target = drag->target();
    const auto window = target ? target->window() : nullptr;
    if (!window || !window->m_isMapped || drag->mode() != MBIND_MOVE) { lua_pushnil(L); return 1; }
    const auto cursor = g_pInputManager->getMouseCoordsInternal();
    lua_newtable(L);
    lua_pushstring(L, std::format("0x{:x}",reinterpret_cast<uintptr_t>(window.get())).c_str()); lua_setfield(L,-2,"address");
    lua_pushinteger(L,window->getPID()); lua_setfield(L,-2,"pid");
    lua_pushinteger(L,window->m_stableID); lua_setfield(L,-2,"stable_id");
    lua_pushnumber(L,cursor.x); lua_setfield(L,-2,"x");
    lua_pushnumber(L,cursor.y); lua_setfield(L,-2,"y");
    lua_pushboolean(L,drag->dragThresholdReached()); lua_setfield(L,-2,"moved");
    return 1;
}
// Re-anchor an existing floating MOVE after Lua resizes it. This uses the public
// controller API, preserving the current pointer grab (including CSD requests).
// Never start/end a gesture, move another target, or touch tiled/fullscreen apps.
static int rebaseDrag(lua_State* L) {
    const std::string address=luaL_checkstring(L,1);
    const auto pid=luaL_checkinteger(L,2), stable=luaL_checkinteger(L,3);
    const auto& drag=g_layoutManager->dragController();
    const auto target=drag->target();
    const auto window=target ? target->window() : nullptr;
    if (!window || !window->m_isMapped || !target->floating() || drag->mode()!=MBIND_MOVE
        || !drag->dragThresholdReached() || Fullscreen::controller()->isFullscreen(window) || window->getPID()!=pid || window->m_stableID!=stable
        || std::format("0x{:x}",reinterpret_cast<uintptr_t>(window.get()))!=address) {
        lua_pushboolean(L,false); return 1;
    }
    lua_pushboolean(L,!drag->updateDragWindow()); return 1;
}
APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (std::string(__hyprland_api_get_hash()) != __hyprland_api_get_client_hash())
        throw std::runtime_error("quickshell-snap: compositor/header ABI mismatch");
    if (!HyprlandAPI::addLuaFunction(handle, "quickshell_snap", "window_role", windowRole))
        throw std::runtime_error("quickshell-snap: could not register window role lookup");
    if (!HyprlandAPI::addLuaFunction(handle,"quickshell_snap","drag_state",dragState)
        || !HyprlandAPI::addLuaFunction(handle,"quickshell_snap","rebase_drag",rebaseDrag))
        throw std::runtime_error("quickshell-snap: could not register drag geometry helpers");
    configReload = Event::bus()->m_events.config.reloaded.listen([handle] {
        HyprlandAPI::removeLuaFunction(handle, "quickshell_snap", "window_role");
        HyprlandAPI::addLuaFunction(handle, "quickshell_snap", "window_role", windowRole);
        HyprlandAPI::removeLuaFunction(handle,"quickshell_snap","drag_state");
        HyprlandAPI::removeLuaFunction(handle,"quickshell_snap","rebase_drag");
        HyprlandAPI::addLuaFunction(handle,"quickshell_snap","drag_state",dragState);
        HyprlandAPI::addLuaFunction(handle,"quickshell_snap","rebase_drag",rebaseDrag);
    });
    poll = makeShared<CEventLoopTimer>(std::nullopt, [](auto, void*) { sample(); }, nullptr);
    g_pEventLoopManager->addTimer(poll);
    auto schedule = [] { idle = g_pEventLoopManager->doLaterLock([] { sample(); }); };
    motion = Event::bus()->m_events.input.mouse.move.listen([schedule](Vector2D, Event::SCallbackInfo&) { schedule(); });
    button = Event::bus()->m_events.input.mouse.button.listen([schedule](IPointer::SButtonEvent event, Event::SCallbackInfo&) {
        observeButton(event);
        schedule();
    });
    dockMinimize.start();
    return {"quickshell-snap", "Drag/release and native dock minimize bridge", "Local configuration", "1.4"};
}
APICALL EXPORT void PLUGIN_EXIT() {
    dockMinimize.stop();
    motion.reset(); button.reset(); configReload.reset(); idle.reset();
    if (poll) { poll->cancel(); g_pEventLoopManager->removeTimer(poll); poll.reset(); }
    last.clear(); releasePacket.clear(); releaseTracker.reset();
}
