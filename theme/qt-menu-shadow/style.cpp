#include <QApplication>
#include <QMenu>
#include <QPainter>
#include <QProxyStyle>
#include <QStyleFactory>
#include <QStyleOption>
#include <QStylePlugin>

// KDE's server-side menu shadows need a protocol Hyprland does not advertise.
// Reserve transparent space inside the popup and paint the shadow there.
class MenuStyle final : public QProxyStyle {
    static constexpr int inset = 16;
    static bool menu(const QWidget *widget) { return qobject_cast<const QMenu *>(widget); }
public:
    explicit MenuStyle(QStyle *base) : QProxyStyle(base) {}
    int pixelMetric(PixelMetric metric, const QStyleOption *option, const QWidget *widget) const override {
        const int value = QProxyStyle::pixelMetric(metric, option, widget);
        if (menu(widget)) {
            if (metric == PM_MenuPanelWidth) return value + inset;
            // Darkly's overlap itself calls proxy()->pixelMetric(). Set the
            // placement explicitly so the two painted panels meet, not their
            // transparent shadow margins.
            if (metric == PM_SubMenuOverlap)
                return QProxyStyle::pixelMetric(PM_MenuPanelWidth, option, widget) - inset;
        }
        return value;
    }
    int styleHint(StyleHint hint, const QStyleOption *option, const QWidget *widget,
                  QStyleHintReturn *result) const override {
        if (hint == SH_Menu_Mask && menu(widget)) return 0;
        return QProxyStyle::styleHint(hint, option, widget, result);
    }
    void drawPrimitive(PrimitiveElement element, const QStyleOption *option, QPainter *painter,
                       const QWidget *widget) const override {
        if (element != PE_PanelMenu || !menu(widget)) {
            QProxyStyle::drawPrimitive(element, option, painter, widget);
            return;
        }
        QStyleOption panel(*option);
        panel.rect.adjust(inset, inset, -inset, -inset);
        painter->save();
        painter->setRenderHint(QPainter::Antialiasing);
        painter->setPen(Qt::NoPen);
        const bool light = option->palette.color(QPalette::Base).lightness() > 128;
        painter->setBrush(QColor(0, 0, 0, light ? 5 : 7));
        for (int spread = inset - 4; spread > 0; --spread) {
            const QRectF shadow = QRectF(panel.rect).translated(0, 3).adjusted(-spread, -spread, spread, spread);
            painter->drawRoundedRect(shadow, 7 + spread, 7 + spread);
        }
        painter->restore();
        QProxyStyle::drawPrimitive(element, &panel, painter, widget);
    }
};
class MenuPlugin final : public QStylePlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QStyleFactoryInterface" FILE "style.json")
public:
    QStyle *create(const QString &key) override {
        if (key.compare("NirvanaDarkly", Qt::CaseInsensitive)) return nullptr;
        QStyle *base = QStyleFactory::create("Darkly");
        if (!base) return nullptr;
        return new MenuStyle(base);
    }
};
#include "style.moc"
