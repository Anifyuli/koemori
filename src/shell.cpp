#include "shell.h"
#include "controller.h"
#include <QAction>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMenu>
#include <QPixmap>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QSystemTrayIcon>
#include <QUrl>

namespace {
QString autostartFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/autostart/koemori.desktop";
}
} // namespace

Shell::Shell(QObject *parent) : QObject(parent)
{
    tray_ = QSettings().value("tray", true).toBool();
    if (tray_ && QSystemTrayIcon::isSystemTrayAvailable()) startTray();
}

Shell::~Shell() { stopTray(); }

void Shell::startTray()
{
    if (trayIcon_ || !QSystemTrayIcon::isSystemTrayAvailable()) return;
    trayIcon_ = new QSystemTrayIcon(this);
    trayMenu_ = new QMenu();
    trayToggle_ = trayMenu_->addAction(QCoreApplication::translate("tray", "Enable Effects"));
    trayToggle_->setCheckable(true);
    QAction *quit = trayMenu_->addAction(QCoreApplication::translate("tray", "Quit"));
    trayIcon_->setContextMenu(trayMenu_);
    trayIcon_->setToolTip(QStringLiteral("Koemori Purevoice"));
    trayIcon_->setIcon(QIcon(QPixmap(":/qt/qml/Koemori/data/icons/koemori-symbolic.svg")));
    trayIcon_->show();

    QObject::connect(trayIcon_, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason r) {
        if (r == QSystemTrayIcon::Trigger || r == QSystemTrayIcon::DoubleClick) emit quitRequested();
    });
    QObject::connect(trayToggle_, &QAction::triggered, this, [this](bool on) {
        if (ctrl_) ctrl_->setEnabled(on);
        else QSettings().setValue("enabled", on);
    });
    QObject::connect(quit, &QAction::triggered, qApp, &QCoreApplication::quit);
    wireController();
}

void Shell::wireController()
{
    if (!trayIcon_ || !ctrl_) return;
    QObject::connect(ctrl_, &Controller::stateChanged, this, [this] {
        trayToggle_->setChecked(ctrl_->enabled());
        trayIcon_->setToolTip(ctrl_->enabled() ? QStringLiteral("Koemori Purevoice — FX on")
                                               : QStringLiteral("Koemori Purevoice — FX off"));
    });
}

void Shell::stopTray()
{
    delete trayIcon_;
    trayIcon_ = nullptr;
    trayMenu_ = nullptr;
    trayToggle_ = nullptr;
}

void Shell::setTray(bool on)
{
    QSettings().setValue("tray", on);
    if (on != tray_) {
        tray_ = on;
        on ? startTray() : stopTray();
        emit trayChanged();
    }
}

void Shell::setController(Controller *c)
{
    ctrl_ = c;
    wireController();
    if (trayToggle_) {
        trayToggle_->setChecked(c->enabled());
        trayIcon_->setToolTip(c->enabled() ? QStringLiteral("Koemori Purevoice — FX on")
                                           : QStringLiteral("Koemori Purevoice — FX off"));
    }
}

bool Shell::autostart() const { return QFile::exists(autostartFile()); }

void Shell::setAutostart(bool on)
{
    if (on == autostart()) return;
    if (on) {
        QDir().mkpath(QFileInfo(autostartFile()).path());
        QFile f(autostartFile());
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) return;
        const QString prog = QCoreApplication::applicationFilePath();
        f.write(QString("[Desktop Entry]\nType=Application\nName=Koemori Purevoice\n"
                        "Comment=Voice effects for the microphone on login\nExec=\"%1\" --headless\nIcon=koemori\n"
                        "Terminal=false\nX-GNOME-Autostart-enabled=true\n")
                    .arg(prog).toUtf8());
    } else {
        QFile::remove(autostartFile());
    }
    emit autostartChanged();
}

QString Shell::host()
{
    static const QString h = [] {
        const QString desktop = qEnvironmentVariable("XDG_CURRENT_DESKTOP");
        if (desktop.contains("KDE", Qt::CaseInsensitive)) return QStringLiteral("KDE");
        if (desktop.contains("GNOME", Qt::CaseInsensitive) || desktop.contains("Pantheon", Qt::CaseInsensitive)
            || desktop.contains("Budgie", Qt::CaseInsensitive)) return QStringLiteral("GNOME");
        if (desktop.contains("XFCE", Qt::CaseInsensitive)) return QStringLiteral("XFCE");
        if (desktop.contains("LXQt", Qt::CaseInsensitive)) return QStringLiteral("LXQt");
        if (desktop.contains("Cinnamon", Qt::CaseInsensitive) || desktop.contains("X-Cinnamon", Qt::CaseInsensitive))
            return QStringLiteral("Cinnamon");
        if (desktop.contains("MATE", Qt::CaseInsensitive)) return QStringLiteral("MATE");
        if (desktop.contains("i3", Qt::CaseInsensitive) || desktop.contains("sway", Qt::CaseInsensitive)
            || desktop.contains("Hyprland", Qt::CaseInsensitive)) return QStringLiteral("Wayland");
        if (desktop.contains("UKUI", Qt::CaseInsensitive)) return QStringLiteral("UKUI");
        if (desktop.contains("DDE", Qt::CaseInsensitive)) return QStringLiteral("DDE");
        if (desktop.contains("LXDE", Qt::CaseInsensitive)) return QStringLiteral("LXDE");
        return QStringLiteral("Other");
    }();
    return h;
}

QString Shell::theme() { return QSettings().value("theme", "system").toString(); }
QString Shell::accent() { return QSettings().value("accent", "blue").toString(); }
QString Shell::visualizerStyle() { return QSettings().value("visualizerStyle", "bars").toString(); }
bool Shell::systemFont() { return QSettings().value("systemFont", true).toBool(); }
