#pragma once
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/decorations/DecorationPositioner.hpp>
#if QS_HYPR_WINDOW_BACKEND
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/WindowRenderPresentation.hpp>
#endif
#include <cairo/cairo.h>
#include <cmath>

// Render only this window's real Hyprbar, never a crop of the desktop. The
// ordinary toplevel-export texture intentionally excludes server decorations.
// PNG travels through IPC in memory; no application images are saved on disk.
static std::string dockBase64(const std::string& bytes) {
    static constexpr char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string out;
    for (size_t i = 0; i < bytes.size(); i += 3) {
        const auto a = static_cast<unsigned char>(bytes[i]);
        const auto b = i+1 < bytes.size() ? static_cast<unsigned char>(bytes[i+1]) : 0;
        const auto c = i+2 < bytes.size() ? static_cast<unsigned char>(bytes[i+2]) : 0;
        out += alphabet[a >> 2]; out += alphabet[((a & 3) << 4) | (b >> 4)];
        out += i+1 < bytes.size() ? alphabet[((b & 15) << 2) | (c >> 6)] : '=';
        out += i+2 < bytes.size() ? alphabet[c & 63] : '=';
    }
    return out;
}
static int dockDecoration(lua_State* L) {
    const std::string address = luaL_checkstring(L, 1);
    const auto pid = luaL_checkinteger(L,2); const auto stable = SnapBridge::stableArgument(L,3);
    std::string result = "{}";
    for (const auto& window : Desktop::windowState()->windows()) {
        if (!SnapBridge::mapped(window) || SnapBridge::pid(window) != pid || SnapBridge::stable(window) != stable
            || std::format("0x{:x}", reinterpret_cast<uintptr_t>(window.get())) != address) continue;
        const auto pos = window->position(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        const auto size = window->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        const auto monitor = window->m_monitor.lock();
        if (!monitor) break;
        const auto client = std::format(R"("client":{{"at":[{},{}],"size":[{},{}],"monitor":{}}})", pos.x,pos.y,size.x,size.y,monitor->m_id);
        result = "{" + client + "}";
        if (!g_pHyprRenderer || g_pHyprRenderer->type() != Render::IHyprRenderer::RT_GL
            || window->m_ruleApplicator->noScreenShare().valueOrDefault()
            || !window->m_ruleApplicator->decorate().valueOrDefault()) break;
#if QS_HYPR_WINDOW_BACKEND
        for (const auto& decoration : window->presentation().decorations())
#else
        for (const auto& decoration : window->m_windowDecorations)
#endif
        {
            if (decoration->getDisplayName() != "Hyprbar") continue;
            const auto info = decoration->getPositioningInfo();
            if (info.desiredExtents.topLeft.y <= 0) break;
            const auto box = g_pDecorationPositioner->getWindowDecorationBox(decoration.get());
            const auto scale = monitor->m_scale;
            const auto extent = (monitor->m_size * scale).round();
            const int x = std::lround((box.x-monitor->m_position.x)*scale);
            const int y = std::lround((box.y-monitor->m_position.y)*scale);
            const int width = std::lround(box.w*scale), height = std::lround(box.h*scale);
            if (width < 1 || width > 8192 || height < 1 || height > 512
                || x < 0 || y < 0 || x+width > extent.x || y+height > extent.y
                || extent.x*extent.y > 16*1024*1024) break;
            auto fb = g_pHyprRenderer->createFB("dock titlebar");
            if (!fb->alloc(extent.x, extent.y, DRM_FORMAT_ABGR8888)) break;
            fb->setImageDescription(monitor->workBufferImageDescription());
            CRegion damage{CBox{0, 0, extent.x, extent.y}};
            if (!g_pHyprRenderer->beginFullFakeRender(monitor, damage, fb)) break;
#if QS_HYPR_WINDOW_BACKEND
            auto& context = g_pHyprRenderer->context();
            const bool snapshot = context.m_renderingSnapshot;
            context.m_renderingSnapshot = true;
            context.m_data.fbSize = extent;
            g_pHyprRenderer->setViewport(0, 0, extent.x, extent.y);
            g_pHyprRenderer->setProjectionType(context,Render::RPT_FB);
            g_pHyprRenderer->draw(context,CClearPassElement::SClearData{CHyprColor(0, 0, 0, 0)});
            g_pHyprRenderer->startRenderPass(context);
            decoration->draw(context,monitor,1.f,Render::SWindowRenderPresentation{});
            g_pHyprRenderer->endRender();
            context.m_renderingSnapshot = snapshot;
#else
            const bool snapshot = g_pHyprRenderer->m_bRenderingSnapshot;
            g_pHyprRenderer->m_bRenderingSnapshot = true;
            g_pHyprRenderer->m_renderData.fbSize = extent;
            g_pHyprRenderer->setViewport(0, 0, extent.x, extent.y);
            g_pHyprRenderer->setProjectionType(Render::RPT_FB);
            g_pHyprRenderer->draw(CClearPassElement::SClearData{CHyprColor(0, 0, 0, 0)});
            g_pHyprRenderer->startRenderPass();
            decoration->draw(monitor, 1.f);
            g_pHyprRenderer->endRender();
            g_pHyprRenderer->m_bRenderingSnapshot = snapshot;
#endif
            GLint previousFB = 0, previousPack = 4, previousPBO = 0;
            glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &previousFB);
            glGetIntegerv(GL_PACK_ALIGNMENT, &previousPack);
            glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &previousPBO);
            glBindFramebuffer(GL_READ_FRAMEBUFFER, static_cast<Render::GL::CGLFramebuffer*>(fb.get())->getFBID());
            glBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
            glPixelStorei(GL_PACK_ALIGNMENT, 1);
            std::vector<unsigned char> rgba(width*height*4);
            const bool complete = glCheckFramebufferStatus(GL_READ_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
            if (complete)
                glReadPixels(x, y, width, height, GL_RGBA, GL_UNSIGNED_BYTE, rgba.data());
            glBindFramebuffer(GL_READ_FRAMEBUFFER, previousFB);
            glPixelStorei(GL_PACK_ALIGNMENT, previousPack);
            glBindBuffer(GL_PIXEL_PACK_BUFFER, previousPBO);
            if (!complete) break;
            std::vector<uint32_t> pixels(width*height);
            for (int row = 0; row < height; ++row) {
                for (int col = 0; col < width; ++col) {
                    const auto* pixel = &rgba[(row*width+col)*4];
                    pixels[row*width+col] = (uint32_t(pixel[3])<<24) | (uint32_t(pixel[0])<<16) | (uint32_t(pixel[1])<<8) | pixel[2];
                }
            }
            auto* image = cairo_image_surface_create_for_data(reinterpret_cast<unsigned char*>(pixels.data()), CAIRO_FORMAT_ARGB32, width, height, width*4);
            std::string png;
            const auto status = cairo_surface_write_to_png_stream(image, [](void* data, const unsigned char* bytes, unsigned length) {
                static_cast<std::string*>(data)->append(reinterpret_cast<const char*>(bytes), length);
                return CAIRO_STATUS_SUCCESS;
            }, &png);
            cairo_surface_destroy(image);
            if (status != CAIRO_STATUS_SUCCESS) break;
            result = "{" + client + ",\"decoration\":" + std::format(R"({{"x":{},"y":{},"width":{},"height":{},"image":"data:image/png;base64,{}"}})",
                box.x-pos.x, box.y-pos.y, box.w, box.h, dockBase64(png)) + "}";
            break;
        }
        break;
    }
    lua_pushlstring(L, result.data(), result.size());
    return 1;
}
