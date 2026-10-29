#pragma once
#include <lua.hpp>
#include <charconv>
// Keep the bridge's small native boundary explicit across Hyprland SDK layouts.
#if __has_include(<hyprland/src/desktop/view/window/Window.hpp>)
#define QS_HYPR_WINDOW_BACKEND 1
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowMetadata.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/view/window/WindowFullscreenPolicy.hpp>
#include <hyprland/src/ipc/s2/S2.hpp>
#else
#define QS_HYPR_WINDOW_BACKEND 0
#include <hyprland/src/desktop/view/Window.hpp>
#include <hyprland/src/managers/EventManager.hpp>
#endif

#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/layout/target/Target.hpp>

namespace SnapBridge {
inline uint64_t stableArgument(lua_State* L,int index) {
    if (lua_type(L,index)==LUA_TNUMBER) return luaL_checkinteger(L,index);
    size_t size=0;
    const char* text=luaL_checklstring(L,index,&size);
    if (size>2 && text[0]=='0' && (text[1]=='x' || text[1]=='X')) {text+=2;size-=2;}
    uint64_t result=0;
    const auto [end,error]=std::from_chars(text,text+size,result,16);
    if (size==0 || error!=std::errc{} || end!=text+size) luaL_argerror(L,index,"invalid window identity");
    return result;
}
inline bool layerMapped(const PHLLS& layer) {
#if QS_HYPR_WINDOW_BACKEND
    return layer && layer->mapped();
#else
    return layer && layer->m_mapped;
#endif
}
inline bool mapped(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w && w->mapped();
#else
    return w && w->m_isMapped;
#endif
}
inline pid_t pid(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w->backend().pid();
#else
    return w->getPID();
#endif
}
inline uint64_t stable(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w->metadata().stableID();
#else
    return w->m_stableID;
#endif
}
inline bool floating(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    const auto target = w->layoutTarget();
    return target && target->floating();
#else
    return w->m_isFloating;
#endif
}
inline PHLWINDOW parent(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w->backend().parent();
#else
    return w->parent();
#endif
}
inline std::string workspaceName(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w->workspaceAddress();
#else
    return w->m_workspace ? w->m_workspace->m_name : "";
#endif
}
inline bool modal(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    return w->backend().traits().modal;
#else
    return w->isModal();
#endif
}
inline void refresh(const PHLWINDOW& w) {
#if QS_HYPR_WINDOW_BACKEND
    w->presentation().refreshValues();
#else
    w->updateDecorationValues();
#endif
}
inline decltype(auto) alpha(const PHLWINDOW& w, Desktop::View::eWindowAlpha key) {
#if QS_HYPR_WINDOW_BACKEND
    return w->presentation().alpha(key);
#else
    return w->alpha(key);
#endif
}
inline float alphaValue(const PHLWINDOW& w, Desktop::View::eWindowAlpha key) { return alpha(w,key)->value(); }
inline float alphaGoal(const PHLWINDOW& w, Desktop::View::eWindowAlpha key) { return alpha(w,key)->goal(); }
inline void post(const std::string& data) {
#if QS_HYPR_WINDOW_BACKEND
    IPC::Socket2::sock()->postEvent({"custom",data});
#else
    g_pEventManager->postEvent({"custom",data});
#endif
}
}
