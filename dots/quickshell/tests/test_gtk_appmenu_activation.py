"""Native GTK regression; opt in with QUICKSHELL_TEST_GTK_RUNTIME=1."""
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import unittest

HEADER = Path(__file__).parents[1]/'scripts/gtk-appmenu'
FIXTURE = r'''
#include "quickshell-menu-activation.h"
static int released = 0, activated = 0;
static gboolean release_cb(GtkWidget *item, GdkEventButton *event, gpointer data) {
    g_assert_cmpint(event->type, ==, GDK_BUTTON_RELEASE);
    g_assert_cmpint(event->button, ==, 1);
    released++;
    return TRUE;
}
static void activate_cb(GtkMenuItem *item, gpointer data) { activated++; }
int main(int argc, char **argv) {
    if (!gtk_init_check(&argc, &argv)) return 77;
    GtkWidget *bar = gtk_menu_bar_new();
    GtkWidget *legacy = gtk_menu_item_new_with_label("Page");
    gtk_menu_shell_append(GTK_MENU_SHELL(bar), legacy);
    g_signal_connect(legacy, "button-release-event", G_CALLBACK(release_cb), NULL);
    quickshell_menu_item_activate(GTK_MENU_ITEM(legacy));
    g_assert_cmpint(released, ==, 1);

    /* An ordinary action with both handlers must execute only once. */
    GtkWidget *normal = gtk_menu_item_new_with_label("Normal");
    gtk_menu_shell_append(GTK_MENU_SHELL(bar), normal);
    g_signal_connect(normal, "activate", G_CALLBACK(activate_cb), NULL);
    g_signal_connect(normal, "button-release-event", G_CALLBACK(release_cb), NULL);
    quickshell_menu_item_activate(GTK_MENU_ITEM(normal));
    g_assert_cmpint(activated, ==, 1);
    g_assert_cmpint(released, ==, 1);

    /* Check items retain GTK's default activation and checked state. */
    GtkWidget *check = gtk_check_menu_item_new_with_label("Check");
    gtk_menu_shell_append(GTK_MENU_SHELL(bar), check);
    g_signal_connect(check, "button-release-event", G_CALLBACK(release_cb), NULL);
    quickshell_menu_item_activate(GTK_MENU_ITEM(check));
    g_assert_true(gtk_check_menu_item_get_active(GTK_CHECK_MENU_ITEM(check)));
    g_assert_cmpint(released, ==, 1);

    /* GtkAction proxies keep their own activation route. */
    GtkAction *action = gtk_action_new("action", "Action", NULL, NULL);
    GtkWidget *proxy = gtk_menu_item_new_with_label("Action");
    gtk_menu_shell_append(GTK_MENU_SHELL(bar), proxy);
    gtk_activatable_set_related_action(GTK_ACTIVATABLE(proxy), action);
    g_signal_connect(action, "activate", G_CALLBACK(activate_cb), NULL);
    g_signal_connect(proxy, "button-release-event", G_CALLBACK(release_cb), NULL);
    quickshell_menu_item_activate(GTK_MENU_ITEM(proxy));
    g_assert_cmpint(activated, ==, 2);
    g_assert_cmpint(released, ==, 1);

    /* Blocked normal actions must not be converted into release callbacks. */
    gulong handler = g_signal_connect(legacy, "activate", G_CALLBACK(activate_cb), NULL);
    g_signal_handler_block(legacy, handler);
    quickshell_menu_item_activate(GTK_MENU_ITEM(legacy));
    g_assert_cmpint(activated, ==, 2);
    g_assert_cmpint(released, ==, 1);
    gtk_widget_destroy(bar);
    g_object_unref(action);
    return 0;
}
'''


@unittest.skipUnless(os.environ.get('QUICKSHELL_TEST_GTK_RUNTIME') == '1',
                     'Native GTK test needs a graphical session and explicit opt-in')
class GtkActivationTests(unittest.TestCase):
    def test_legacy_pages_and_ordinary_actions_on_gtk2_and_gtk3(self):
        if not shutil.which('cc') or not shutil.which('pkg-config'):
            self.skipTest('C compiler and GTK development packages required')
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root/'activate.c'
            source.write_text(FIXTURE)
            for version in ('2', '3'):
                with self.subTest(gtk=version):
                    flags = shlex.split(subprocess.check_output(
                        ['pkg-config', '--cflags', '--libs', f'gtk+-{version}.0'], text=True))
                    binary = root/('activate-'+version)
                    subprocess.run(['cc', '-Wno-deprecated-declarations', '-I'+str(HEADER),
                                    str(source), '-o', str(binary), *flags], check=True)
                    result = subprocess.run([str(binary)], capture_output=True, text=True)
                    if result.returncode == 77:
                        self.skipTest('GTK could not connect to a display')
                    self.assertEqual(result.returncode, 0, result.stderr)
