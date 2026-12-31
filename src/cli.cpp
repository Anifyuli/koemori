#include "cli.h"
#include "controller.h"
#include "shell.h"
#include <QCoreApplication>
#include <QFileInfo>
#include <QTextStream>
#include <QTimer>
#include <QUrl>

static const char *kUsage = R"(Usage: koemori [command]

Without a command the window opens (or an open window is raised).

  --headless                    run the effects without a window
  --verbose                     also print what Koemori is doing, for bug reports
  status                        show input, preset and backend
  on | off                      enable or disable the effects
  config                        list the settings
  set <key> <value>             change one setting, e.g. set compDb -20
                                keys: gainDb agc agcDb nr nrAmount pitch gate gateDb
                                      deess deessDb comp compDb compRatio
                                      compAtk compRel limiter limiterDb mute
                                      source (or auto) enabled preset
  devices                       list detected inputs (* = selected)
  presets                       list presets (* = active)
  load <preset>                 load a preset
  save <name>                   save the current settings as a preset
  delete <preset>               delete a user preset
  rename <preset> <new name>    rename a user preset
  note <preset> <text>          set a preset's note ("" removes it)
  pin <preset> | unpin <preset> pin or unpin a preset
  import <file>                 import a preset file and load it
  export <file>                 export the current preset
  backup <file>                 save all settings and your presets in one file
  restore <file>                bring them back (replaces the current settings)
  undo | redo                   undo or redo the last change
  quit                          stop a running instance
  help                          show this help

Effects apply to the input that is currently selected; every source
keeps its own settings and preset.
)";

static bool setValue(Controller &ctl, const QString &key, const QString &text)
{
    if (key == "source") {
        const QString name = text == "auto" ? QString() : text;
        bool known = name.isEmpty();
        for (const QVariant &d : ctl.devices()) known |= d.toMap()["source"] == name;
        if (known) ctl.setSource(name);
        return known;
    }
    if (key == "enabled") {
        if (text != "on" && text != "off") return false;
        ctl.setEnabled(text == "on");
        return true;
    }
    if (key == "preset") { return ctl.loadPreset(text); }
    QVariant v = text;
    if (v == "true" || v == "on") v = true;
    else if (v == "false" || v == "off") v = false;
    else { bool ok; const double d = v.toDouble(&ok); if (ok) v = d; }
    return ctl.setFx(key, v);
}

static QUrl fileArg(const QDir &cwd, const QString &a) { return QUrl::fromLocalFile(cwd.filePath(a)); }

int runCli(Controller &ctl, Shell *shell, const QStringList &a, const QDir &cwd, QTextStream &out)
{
    const QString cmd = a.value(0);
    if (cmd.isEmpty() || cmd == "help" || cmd == "--help" || cmd == "-h") {
        out << kUsage;
        return cmd.isEmpty() ? 1 : 0;
    }
    if (cmd == "status") { out << ctl.status() << '\n'; return 0; }
    if (cmd == "on" || cmd == "off") { ctl.setEnabled(cmd == "on"); out << (ctl.enabled() ? "on\n" : "off\n"); return 0; }
    if (cmd == "config") {
        if (a.size() == 1) { out << ctl.config() << '\n'; return 0; }
        // config <key> [value]
        if (a.size() == 2) {
            const QVariantMap m = ctl.fxMap();
            if (m.contains(a[1])) { out << a[1] << " = " << m[a[1]].toString() << '\n'; return 0; }
            if (a[1] == "preset") { out << ctl.preset() << '\n'; return 0; }
            if (a[1] == "source") { out << ctl.source() << '\n'; return 0; }
            out << "unknown key: " << a[1] << '\n'; return 1;
        }
        if (!setValue(ctl, a[1], a[2])) { out << "unknown key or bad value: " << a[1] << " " << a[2] << '\n'; return 1; }
        return 0;
    }
    if (cmd == "set") {
        if (a.size() != 3) { out << "usage: set <key> <value>\n"; return 1; }
        if (!setValue(ctl, a[1], a[2])) { out << "unknown key or bad value: " << a[1] << " " << a[2] << '\n'; return 1; }
        return 0;
    }
    if (cmd == "devices") { out << ctl.devicesText() << '\n'; return 0; }
    if (cmd == "presets") {
        for (const QString &p : ctl.presets())
            out << (p == ctl.preset() ? "* " : "  ") << p << "  — " << ctl.presetHint(p, false) << '\n';
        return 0;
    }
    if (cmd == "load" && a.size() == 2) return ctl.loadPreset(a[1]) ? 0 : 1;
    if (cmd == "save" && a.size() == 2) return ctl.savePreset(a[1]) ? 0 : 1;
    if (cmd == "delete" && a.size() == 2) return ctl.deletePreset(a[1]) ? 0 : 1;
    if (cmd == "rename" && a.size() == 3) return ctl.renamePreset(a[1], a[2]) ? 0 : 1;
    if (cmd == "note" && a.size() >= 2) return ctl.setPresetNote(a[1], a.mid(2).join(' ')) ? 0 : 1;
    if (cmd == "pin" && a.size() == 2) { ctl.setPinned(a[1], true); return 0; }
    if (cmd == "unpin" && a.size() == 2) { ctl.setPinned(a[1], false); return 0; }
    if (cmd == "import" && a.size() == 2) return ctl.importFile(fileArg(cwd, a[1])) ? 0 : 1;
    if (cmd == "export" && a.size() == 2) return ctl.exportFile(fileArg(cwd, a[1])) ? 0 : 1;
    if (cmd == "backup" && a.size() == 2) return ctl.backup(fileArg(cwd, a[1])) ? 0 : 1;
    if (cmd == "restore" && a.size() == 2) {
        if (!ctl.restoreBackup(fileArg(cwd, a[1]))) { out << "not a Koemori backup, or it could not be restored\n"; return 1; }
        out << "Restored. The previous settings are in " << Controller::beforeRestore() << "\n";
        if (shell) QTimer::singleShot(200, shell, [shell] { emit shell->restartRequested(false); }); // after this answer
        return 0;
    }
    if (cmd == "undo") return ctl.undo() ? 0 : 1;
    if (cmd == "redo") return ctl.redo() ? 0 : 1;
    if (cmd == "show") { /* handled by the socket layer */ return 0; }
    if (cmd == "quit") { /* handled by the socket layer */ return 0; }
    out << "unknown command: " << cmd << "\n" << kUsage;
    return 1;
}
