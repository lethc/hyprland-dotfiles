// Observe real compositor gestures; guarded re-anchoring preserves the grab after resize.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include "hypr-bridge-compat.hpp"
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <lua.hpp>
#include <hyprland/src/desktop/state/LayerState.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/protocols/LayerShell.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <chrono>
#include <format>
#include <stdexcept>
#include <unordered_map>
#include "snap-drag-release.hpp"
#include "dock-minimize-bridge.hpp"
#include "dock-decoration-capture.hpp"

static CHyprSignalListener motion, button, configReload, dockPreRender;
struct DockVisualMask {
    PHLWINDOWREF window;
    float fadeGoal;
    PHLLSREF layer;
};
static std::unordered_map<uint64_t, DockVisualMask> dockMasks;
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
    return std::format("0x{:x},{},{}",reinterpret_cast<uintptr_t>(window.get()),SnapBridge::pid(window),SnapBridge::stable(window));
}

static bool floatingMove(const PHLWINDOW& window) {
    const auto& drag = g_layoutManager->dragController();
    return window && SnapBridge::mapped(window) && SnapBridge::floating(window) && drag->mode() == MBIND_MOVE
        && !Fullscreen::controller()->isFullscreen(window)
        && (!window->m_workspace || SnapBridge::workspaceName(window) != "special:quickshell-dock");
}

static void finish() {
    poll->updateTimeout(std::nullopt);
    if (!releasePacket.empty()) {
        // Keep the exact release position, even if the cursor moves before
        // the idle callback runs. Also cover a quick press/move/release.
        last = releasePacket;
        SnapBridge::post("quickshell-snap,move," + last);
    }
    if (!last.empty()) {
        const auto third = last.find(',',last.find(',',last.find(',')+1)+1);
        const auto ending = releasePacket.empty() ? packet(last.substr(0,third)) : releasePacket;
        SnapBridge::post("quickshell-snap,end," + (ending.empty() ? last : ending));
    }
    last.clear(); releasePacket.clear(); releaseTracker.clearMove();
}

static void sample() {
    const auto& drag = g_layoutManager->dragController();
    const auto target = drag->target();
    const auto window = target ? target->window() : nullptr;
    const bool moving = window && SnapBridge::mapped(window) && drag->mode() == MBIND_MOVE;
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
    if (window->m_workspace && SnapBridge::workspaceName(window) == "special:quickshell-dock") return;
    poll->updateTimeout(std::chrono::milliseconds(32));
    if (!drag->dragThresholdReached()) return;
    const auto now = std::chrono::steady_clock::now();
    if (now - previous < std::chrono::milliseconds(30)) return;
    previous = now;
    last = packet(identityOf(window));
    if (last.empty()) return;
    SnapBridge::post("quickshell-snap,move," + last);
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
    const auto stable = SnapBridge::stableArgument(L,3);
    for (const auto& window : Desktop::windowState()->windows()) {
        if (std::format("0x{:x}", reinterpret_cast<uintptr_t>(window.get())) != address || SnapBridge::pid(window) != pid || SnapBridge::stable(window) != stable)
            continue;
        const auto parent = SnapBridge::parent(window);
        if (parent && SnapBridge::mapped(parent))
            lua_pushstring(L, std::format("0x{:x}", reinterpret_cast<uintptr_t>(parent.get())).c_str());
        else
            lua_pushnil(L);
        lua_pushboolean(L, SnapBridge::modal(window));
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
    if (!window || !SnapBridge::mapped(window) || drag->mode() != MBIND_MOVE) { lua_pushnil(L); return 1; }
    const auto cursor = g_pInputManager->getMouseCoordsInternal();
    lua_newtable(L);
    lua_pushstring(L, std::format("0x{:x}",reinterpret_cast<uintptr_t>(window.get())).c_str()); lua_setfield(L,-2,"address");
    lua_pushinteger(L,SnapBridge::pid(window)); lua_setfield(L,-2,"pid");
    lua_pushinteger(L,SnapBridge::stable(window)); lua_setfield(L,-2,"stable_id");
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
    const auto pid=luaL_checkinteger(L,2); const auto stable=SnapBridge::stableArgument(L,3);
    const auto& drag=g_layoutManager->dragController();
    const auto target=drag->target();
    const auto window=target ? target->window() : nullptr;
    if (!window || !SnapBridge::mapped(window) || !target->floating() || drag->mode()!=MBIND_MOVE
        || !drag->dragThresholdReached() || Fullscreen::controller()->isFullscreen(window) || SnapBridge::pid(window)!=pid || SnapBridge::stable(window)!=stable
        || std::format("0x{:x}",reinterpret_cast<uintptr_t>(window.get()))!=address) {
        lua_pushboolean(L,false); return 1;
    }
    lua_pushboolean(L,!drag->updateDragWindow()); return 1;
}
// Only these per-output effect surfaces participate in the atomic replacement.
// Keep a prepared Qt buffer invisible until its real window is hidden; cleanup
// reverses both opacities in the same compositor transaction, with no overlap.
static void dockLayerOpacity(const PHLLS& layer, float opacity) {
    if (!layer || !SnapBridge::layerMapped(layer)) return;
    auto& alpha = layer->alpha()[Desktop::View::LS_ALPHA_FADE];
    if (alpha->value() == opacity && alpha->goal() == opacity) return;
    alpha->setValueAndWarp(opacity);
    if (const auto monitor = layer->m_monitor.lock()) g_pHyprRenderer->damageMonitor(monitor);
}
static PHLLS dockLayer(const std::string& output) {
    if (output.empty()) return nullptr;
    for (const auto& layer : Desktop::layerState()->layers()) {
        const auto monitor = layer->m_monitor.lock();
        if (SnapBridge::layerMapped(layer) && monitor && monitor->m_name == output
            && layer->m_namespace == "quickshell-dock-genie-"+output) return layer;
    }
    return nullptr;
}
// Settle only the explicitly validated dock window's current decoration goals.
// Rules preserve the user's opacity; no global animation setting is changed.
static int syncDockVisuals(lua_State* L) {
    const std::string address = luaL_checkstring(L,1);
    const auto pid = luaL_checkinteger(L,2); const auto stable = SnapBridge::stableArgument(L,3);
    for (const auto& window : Desktop::windowState()->windows()) {
        if (!SnapBridge::mapped(window) || SnapBridge::pid(window)!=pid || SnapBridge::stable(window)!=stable
            || std::format("0x{:x}",reinterpret_cast<uintptr_t>(window.get()))!=address) continue;
        const bool inspectOnly = lua_gettop(L)>=4 && lua_toboolean(L,4);
        if (!inspectOnly) {
            const std::string output = lua_gettop(L)>=5 ? luaL_checkstring(L,5) : "";
            SnapBridge::refresh(window);
            const bool held = window->m_ruleApplicator->m_tagKeeper.isTagged("quickshell-dock-genie");
            if (held) {
                auto [mask, inserted] = dockMasks.try_emplace(SnapBridge::stable(window),
                    DockVisualMask{window,SnapBridge::alphaGoal(window,Desktop::View::WINDOW_ALPHA_FADE),dockLayer(output)});
                if (!output.empty() && mask->second.layer.expired()) mask->second.layer = dockLayer(output);
                dockLayerOpacity(mask->second.layer.lock(), 1.f);
                SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_ACTIVE)->setValueAndWarp(0.f);
                SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_FADE)->setValueAndWarp(0.f);
            } else {
                const auto mask=dockMasks.find(SnapBridge::stable(window));
                if (mask!=dockMasks.end()) {
                    SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_FADE)->setValueAndWarp(mask->second.fadeGoal);
                    dockLayerOpacity(mask->second.layer.lock(), 0.f);
                    dockMasks.erase(mask);
                }
                SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_ACTIVE)->warp(false);
            }
            // Complete the per-window workspace fades, including their end
            // callback which removes the old-workspace rendering branch.
            SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_MOVE_TO_WORKSPACE)->warp();
            SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_MOVE_FROM_WORKSPACE)->warp();
            window->positionAnimation()->warp(false);
            window->sizeAnimation()->warp(false);
        }
        lua_pushboolean(L,true);
        lua_pushnumber(L,SnapBridge::alphaValue(window,Desktop::View::WINDOW_ALPHA_ACTIVE));
        lua_pushnumber(L,SnapBridge::alphaGoal(window,Desktop::View::WINDOW_ALPHA_ACTIVE));
        lua_pushnumber(L,SnapBridge::alphaValue(window,Desktop::View::WINDOW_ALPHA_FADE));
        lua_pushnumber(L,SnapBridge::alphaGoal(window,Desktop::View::WINDOW_ALPHA_FADE));
        return 5;
    }
    lua_pushboolean(L,false);
    return 1;
}
// Focus/decoration refreshes may retarget opacity during a workspace switch.
// Keep only the weak, explicitly masked windows at zero until their tag is gone.
static void holdDockMasks(PHLMONITOR renderingMonitor) {
    for (auto it=dockMasks.begin(); it!=dockMasks.end();) {
        const auto window=it->second.window.lock();
        if (!window || !SnapBridge::mapped(window) || SnapBridge::stable(window)!=it->first) {
            dockLayerOpacity(it->second.layer.lock(), 0.f);
            it=dockMasks.erase(it);
            continue;
        }
        if (!window->m_ruleApplicator->m_tagKeeper.isTagged("quickshell-dock-genie")) {
            SnapBridge::refresh(window);
            SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_FADE)->setValueAndWarp(it->second.fadeGoal);
            SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_ACTIVE)->warp(false);
            dockLayerOpacity(it->second.layer.lock(), 0.f);
            it=dockMasks.erase(it);
            continue;
        }
        auto& alpha=SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_ACTIVE);
        if (alpha->value()!=0.f || alpha->goal()!=0.f) alpha->setValueAndWarp(0.f);
        auto& fade=SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_FADE);
        if (fade->value()!=0.f || fade->goal()!=0.f) fade->setValueAndWarp(0.f);
        ++it;
    }
    for (const auto& layer : Desktop::layerState()->layers()) {
        if (!SnapBridge::layerMapped(layer) || !layer->m_namespace.starts_with("quickshell-dock-genie-")) continue;
        const bool held = std::ranges::any_of(dockMasks, [&](const auto& mask) {
            return mask.second.layer.lock() == layer;
        });
        dockLayerOpacity(layer, held ? 1.f : 0.f);
        // Invisible preparation buffers are deliberately omitted from rendering.
        // Still acknowledge their frame requests on their own output: Qt needs
        // subsequent commits to freeze and publish the texture before handoff.
        // Without these callbacks, preparation waits on a frame that an alpha-0
        // layer can never receive and the dock falls back to an instant move.
        if (!held && layer->m_monitor.lock() == renderingMonitor) {
            const auto role = layer->m_layerSurface.lock();
            const auto surface = role ? role->m_surface.lock() : nullptr;
            if (surface) surface->frame(Time::steadyNow());
        }
    }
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
    if (!HyprlandAPI::addLuaFunction(handle,"quickshell_snap","sync_dock_visuals",syncDockVisuals))
        throw std::runtime_error("quickshell-snap: could not register dock visual synchronization");
    if (!HyprlandAPI::addLuaFunction(handle,"quickshell_snap","dock_decoration",dockDecoration))
        throw std::runtime_error("quickshell-snap: could not register dock decoration capture");
    configReload = Event::bus()->m_events.config.reloaded.listen([handle] {
        HyprlandAPI::removeLuaFunction(handle,"quickshell_snap","dock_decoration");
        HyprlandAPI::addLuaFunction(handle,"quickshell_snap","dock_decoration",dockDecoration);
        HyprlandAPI::removeLuaFunction(handle,"quickshell_snap","sync_dock_visuals");
        HyprlandAPI::addLuaFunction(handle,"quickshell_snap","sync_dock_visuals",syncDockVisuals);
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
    dockPreRender = Event::bus()->m_events.render.preChecks.listen([](PHLMONITOR monitor) { holdDockMasks(monitor); });
    dockMinimize.start();
    return {"quickshell-snap", "Drag/release and native window controls", "Local configuration", "1.9"};
}
APICALL EXPORT void PLUGIN_EXIT() {
    dockMinimize.stop();
    dockPreRender.reset();
    for (const auto& [stable,mask] : dockMasks) {
        dockLayerOpacity(mask.layer.lock(), 0.f);
        const auto window=mask.window.lock();
        if (window && SnapBridge::mapped(window) && SnapBridge::stable(window)==stable)
            SnapBridge::alpha(window,Desktop::View::WINDOW_ALPHA_FADE)->setValueAndWarp(mask.fadeGoal);
    }
    dockMasks.clear();
    motion.reset(); button.reset(); configReload.reset(); idle.reset();
    if (poll) { poll->cancel(); g_pEventLoopManager->removeTimer(poll); poll.reset(); }
    last.clear(); releasePacket.clear(); releaseTracker.reset();
}
