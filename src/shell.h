#pragma once
#include <QLoggingCategory>
#include <QObject>
#include <QVariantMap>

class QSystemTrayIcon;
class QMenu;
class QAction;

// Autostart entry and tray icon, like suzune's Shell.
class Shell : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)
    Q_PROPERTY(bool tray READ tray WRITE setTray NOTIFY trayChanged)
    Q_PROPERTY(QString icon READ icon CONSTANT)
    Q_PROPERTY(QString techStack READ techStack CONSTANT)

public:
    Shell(QObject *parent = nullptr);
    ~Shell() override;

    QString version() const { return QString::fromLatin1(KOEMORI_VERSION); }
    bool autostart() const;
    void setAutostart(bool on);
    bool tray() const { return tray_; }
    void setTray(bool on);
    QString icon() const { return ":/qt/qml/Koemori/data/icons/koemori-symbolic.svg"; }
    QString techStack() const { return "Qt 6.5+ / C++20 / QML / Material 3 / PipeWire + PulseAudio / LADSPA / FFT"; }

    static QString host(); // "KDE" / "GNOME" / ... or "Other" (also sets desktopHints)
    static QString theme(); // "light" / "dark" / "" (follow the system)
    static QString accent(); // "blue", "teal", ... or "custom"
    static QString visualizerStyle(); // "bars" / "line"
    static bool systemFont();
    // The app controller; the tray's Enable toggle drives it.
    void setController(class Controller *c);

signals:
    void autostartChanged();
    void trayChanged();
    void quitRequested();
    void showWindowRequested();
    void toggleWindowRequested();

private:
    void startTray();
    void wireController();
    void stopTray();

    bool tray_ = true;
    class Controller *ctrl_ = nullptr;
    QSystemTrayIcon *trayIcon_ = nullptr;
    QMenu *trayMenu_ = nullptr;
    QAction *trayToggle_ = nullptr;
};

