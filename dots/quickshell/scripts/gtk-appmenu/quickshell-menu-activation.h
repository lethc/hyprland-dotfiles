/* Compatibility for legacy menubar buttons, including nwg-look 1.2.1.
 * Keep ordinary GtkMenuItem/GAction activation unchanged. */
#ifndef QUICKSHELL_MENU_ACTIVATION_H
#define QUICKSHELL_MENU_ACTIVATION_H
#include <gtk/gtk.h>

static void quickshell_menu_item_activate(GtkMenuItem *item)
{
    GtkWidget *widget = GTK_WIDGET(item);
    guint activate = g_signal_lookup("activate", GTK_TYPE_MENU_ITEM);
    guint release = g_signal_lookup("button-release-event", GTK_TYPE_WIDGET);
    gboolean has_action = gtk_activatable_get_related_action(GTK_ACTIVATABLE(item)) != NULL;
#if GTK_CHECK_VERSION(3, 4, 0)
    has_action |= GTK_IS_ACTIONABLE(item) &&
                  gtk_actionable_get_action_name(GTK_ACTIONABLE(item)) != NULL;
#endif

    /* Some applications use leaf menubar items as page buttons and connect
     * only button-release-event. An exported GAction otherwise does nothing.
     * Never synthesize a second activation for normal actions or submenus. */
    if (GTK_IS_MENU_BAR(gtk_widget_get_parent(widget)) &&
        !GTK_IS_CHECK_MENU_ITEM(item) &&
        gtk_menu_item_get_submenu(item) == NULL &&
        !has_action &&
        !g_signal_has_handler_pending(item, activate, 0, TRUE) &&
        g_signal_has_handler_pending(item, release, 0, FALSE))
    {
        GdkEvent *event = gdk_event_new(GDK_BUTTON_RELEASE);
        GdkWindow *window = gtk_widget_get_window(widget);
        gboolean handled = FALSE;
        event->button.window = window ? g_object_ref(window) : NULL;
        event->button.send_event = TRUE;
        event->button.time = GDK_CURRENT_TIME;
        event->button.button = 1;
        g_signal_emit_by_name(item, "button-release-event", event, &handled);
        gdk_event_free(event);
        return;
    }
    gtk_menu_item_activate(item);
}
#endif
