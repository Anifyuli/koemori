// Koemori Purevoice: voice effects for the microphone.
#include "apps.h"
#include "cli.h"
#include "controller.h"
#include "spectrum.h"
#include "take.h"
#include "shell.h"
#include <QApplication>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QSysInfo>
#include <QTimer>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QLoggingCategory>
#include <QLocalServer>
#include <QLocalSocket>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTranslator>
#include <QFontDatabase>
#include <QTextStream>
#include <cstdio>
#include <unistd.h>

Q_DECLARE_LOGGING_CATEGORY(lcKoemori)

// Single instance: CLI commands (and a second launch) go to the running
// instance over a socket in $XDG_RUNTIME_DIR, which only this user can reach.
static QString socketPath()
{
    const QString flatpak = qEnvironmentVariable("FLATPAK_ID");
    return QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + (flatpak.isEmpty() ? "" : "/app/" + flatpak) + "/koemori.sock";
}

static void setNames()
{
    QCoreApplication::setOrganizationName("Koemori");
    QCoreApplication::setApplicationName("Purevoice");
    QCoreApplication::setApplicationVersion(KOEMORI_VERSION);
}

// Returns the exit code, or -1 if no instance is running.
static int sendToRunning(const QStringList &args)
{
    QLocalSocket s;
    s.connectToServer(socketPath());
    if (!s.waitForConnected(500)) return -1;
    const QJsonObject req{{"cwd", QDir::currentPath()}, {"args", QJsonArray::fromStringList(args)}};
    s.write(QJsonDocument(req).toJson(QJsonDocument::Compact) + "\n");
    QByteArray resp;
    while (s.waitForReadyRead(10000)) resp += s.readAll();
    resp += s.readAll();
    const int nl = resp.indexOf('\n');
    if (nl < 0) return 1;
    const int code = resp.left(nl).toInt();
    std::fputs(resp.mid(nl + 1).constData(), code ? stderr : stdout);
    return code;
}

// restart: what to start in place of this process once everything here is closed.
static int run(int argc, char *argv[], QByteArray &restart, bool &hidden)
{
    QStringList args;
    for (int i = 1; i < argc; ++i) args << QString::fromLocal8Bit(argv[i]);
    const bool headless = args.removeAll("--headless") > 0;
    if (args.removeAll("--verbose") > 0) {
        qputenv("QT_LOGGING_RULES", qgetenv("QT_LOGGING_RULES") + ";koemori.debug=true");
        qputenv("QT_FORCE_STDERR_LOGGING", "1");
        if (qEnvironmentVariableIsEmpty("QT_MESSAGE_PATTERN")) qputenv("QT_MESSAGE_PATTERN", "%{time hh:mm:ss.zzz} %{category}: %{message}");
    }

    if (!args.isEmpty()) { // CLI
        QCoreApplication app(argc, argv);
        setNames();
        if (int code = sendToRunning(args); code >= 0) return code;
        Controller ctl(false); // nobody running: edit the stored state directly
        QTextStream out(stdout);
        return runCli(ctl, nullptr, args, QDir::current(), out);
    }

    setNames();
    // As the variable that Qt and KDE read, so their own dialogs match.
    if (const QString l = Shell::language(); l != "system") qputenv("LANGUAGE", l.toUtf8());
    QGuiApplication::setDesktopFileName(qEnvironmentVariable("FLATPAK_ID", "koemori"));
    QApplication app(argc, argv); // widgets only for the tray menu
    QTranslator translator;
    if (translator.load(QLocale(), "koemori", "_", ":/i18n")) app.installTranslator(&translator);
    if (sendToRunning({"show"}) >= 0) {
        qCDebug(lcKoemori, "already running: showed its window. To log from the start, run `koemori quit` first");
        return 0;
    }
    qCDebug(lcKoemori).noquote() << "Koemori Purevoice" << KOEMORI_VERSION << "· Qt" << qVersion() << "·" << QSysInfo::prettyProductName()
                                << "·" << app.platformName() << "·" << qEnvironmentVariable("XDG_CURRENT_DESKTOP");
    qCDebug(lcKoemori).noquote() << "settings:" << QSettings().fileName();

    app.setApplicationDisplayName("Koemori Purevoice");
    app.setWindowIcon(QIcon::fromTheme("koemori", QIcon(":/qt/qml/Koemori/data/koemori.svg")));
    app.setQuitOnLastWindowClosed(false); // closing goes to the tray; Main.qml quits otherwise
    QQuickStyle::setStyle("Material");
    QFontDatabase::addApplicationFont(":/qt/qml/Koemori/data/fonts/Roboto.ttf");

    // The plugins sit next to the binary; builds without rpath export this so the
    // linker can still find libpipewire and friends.
    if (qEnvironmentVariableIsEmpty("LD_LIBRARY_PATH")) {
        const QString plugins = QCoreApplication::applicationDirPath() + "/" KOEMORI_PLUGIN_RELDIR;
        qputenv("LD_LIBRARY_PATH", (qEnvironmentVariable("LD_LIBRARY_PATH") + ":" + plugins).toUtf8());
    }

    Controller ctl(true);
    Spectrum spec;
    Take take(&ctl);
    Apps apps;
    Shell shell(&ctl);
    QObject::connect(&apps, &Apps::excludedChanged, &ctl, &Controller::setExcluded);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("fx"), &ctl);
    engine.rootContext()->setContextProperty(QStringLiteral("spectrum"), &spec);
    engine.rootContext()->setContextProperty(QStringLiteral("apps"), &apps);
    engine.rootContext()->setContextProperty(QStringLiteral("take"), &take);
    engine.rootContext()->setContextProperty(QStringLiteral("shell"), &shell);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(2); }, Qt::QueuedConnection);
    engine.loadFromModule("Koemori", "Main");

    const auto show = [&] {
        for (QWindow *w : QGuiApplication::allWindows())
            if (w->isVisible()) { w->raise(); w->requestActivate(); return; }
        // Nothing visible (tray-only or fresh start): raise the main window.
        if (auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0))) { w->show(); w->raise(); w->requestActivate(); }
    };

    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    QLocalServer::removeServer(socketPath()); // stale socket: connecting above failed
    if (!server.listen(socketPath())) qWarning("CLI socket unavailable: %s", qPrintable(server.errorString()));
    QObject::connect(&server, &QLocalServer::newConnection, &app, [&] {
        QLocalSocket *c = server.nextPendingConnection();
        QObject::connect(c, &QLocalSocket::disconnected, c, &QObject::deleteLater);
        QObject::connect(c, &QLocalSocket::readyRead, c, [&, c] {
            if (!c->canReadLine()) return;
            const auto req = QJsonDocument::fromJson(c->readLine()).object();
            QStringList a;
            for (const auto &v : req["args"].toArray()) a << v.toString();
            QString text;
            int code = 0;
            if (a == QStringList{"show"}) {
                show();
            } else if (a == QStringList{"quit"}) {
                QTimer::singleShot(0, &app, &QCoreApplication::quit);
            } else {
                QTextStream out(&text);
                qCDebug(lcKoemori).noquote() << "command:" << a.join(' ');
                code = runCli(ctl, &shell, a, QDir(req["cwd"].toString()), out);
                out.flush();
            }
            c->write(QByteArray::number(code) + "\n" + text.toUtf8());
            c->disconnectFromServer();
        });
    });

    // The level meter taps the same input the FX see; retap when source/enable changes.
    QString specTarget = QStringLiteral("\x01");
    bool specEnabled = !ctl.enabled();
    const auto syncSpec = [&] {
        const QString want = (ctl.enabled() ? QStringLiteral("koemori_mic") : ctl.source());
        if (want == specTarget && ctl.enabled() == specEnabled) return;
        specTarget = want;
        specEnabled = ctl.enabled();
        spec.setTarget(specTarget);
    };
    QObject::connect(&ctl, &Controller::stateChanged, &app, syncSpec);
    syncSpec();

    QObject::connect(&shell, &Shell::restartRequested, &app, [&](bool showWin) {
        auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().value(0));
        hidden = !showWin && !(w && w->isVisible());
        restart = QFile::encodeName(Shell::program());
        QMetaObject::invokeMethod(&app, &QCoreApplication::quit, Qt::QueuedConnection);
    });
    QObject::connect(&shell, &Shell::quitRequested, &app, &QCoreApplication::quit);
    QObject::connect(&shell, &Shell::showWindowRequested, &app, show);
    QObject::connect(&shell, &Shell::toggleWindowRequested, &app, [&] {
        for (QWindow *w : QGuiApplication::allWindows()) {
            if (w->isVisible()) { w->hide(); return; }
            w->show(); w->raise(); w->requestActivate(); return;
        }
        show();
    });
    if (!headless && !engine.rootObjects().isEmpty()) show();
    return app.exec();
}

int main(int argc, char *argv[])
{
    QGuiApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::PassThrough);
    QByteArray restart;
    bool hidden = false;
    const bool hadLanguage = qEnvironmentVariableIsSet("LANGUAGE");
    const QByteArray language = qgetenv("LANGUAGE");
    const int code = run(argc, argv, restart, hidden);
    if (restart.isEmpty()) return code;
    hadLanguage ? qputenv("LANGUAGE", language) : qunsetenv("LANGUAGE"); // run() may have set another
    execl(restart.constData(), restart.constData(), hidden ? "--headless" : nullptr, static_cast<char *>(nullptr));
    std::perror("koemori: could not start the updated version");
    return 1;
}
