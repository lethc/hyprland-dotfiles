/* GTK3 module: lets CSS know the pointer is over a group of title-bar buttons.
 *
 * GTK3 only marks the pointed button as :hover, never its box, so a theme
 * cannot show every symbol of the group the way Hyprbar does. This adds the
 * class `window-buttons-hover` to the box holding the pointed button. What that
 * looks like is decided by the theme's CSS. GTK4 does not need it.
 */
#include <gmodule.h>
#include <gtk/gtk.h>

static gboolean on_crossing(GSignalInvocationHint *hint, guint n_params, const GValue *params, gpointer entered) {
    GtkWidget *widget = g_value_get_object(&params[0]);
    (void)hint;
    (void)n_params;
    if (GTK_IS_BUTTON(widget) && gtk_style_context_has_class(gtk_widget_get_style_context(widget), "titlebutton")) {
        GtkWidget *group = gtk_widget_get_parent(widget);
        if (group != NULL) {
            GtkStyleContext *context = gtk_widget_get_style_context(group);
            if (entered)
                gtk_style_context_add_class(context, "window-buttons-hover");
            else
                gtk_style_context_remove_class(context, "window-buttons-hover");
        }
    }
    return TRUE; /* keep the hook */
}

static void hook(const char *signal, gboolean entered) {
    g_signal_add_emission_hook(g_signal_lookup(signal, GTK_TYPE_WIDGET), 0, on_crossing,
                               GINT_TO_POINTER(entered), NULL);
}

/* GTK unloads modules dropped from its settings; the hooks must outlive that. */
G_MODULE_EXPORT const gchar *g_module_check_init(GModule *module) {
    g_module_make_resident(module);
    return NULL;
}

G_MODULE_EXPORT void gtk_module_init(gint *argc, gchar ***argv) {
    (void)argc;
    (void)argv;
    g_type_class_ref(GTK_TYPE_WIDGET); /* registers the widget signals */
    hook("enter-notify-event", TRUE);
    hook("leave-notify-event", FALSE);
}
