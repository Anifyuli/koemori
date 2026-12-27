#pragma once
#include <QDir>
#include <QStringList>
#include <QTextStream>

class Controller;
class Shell;

// CLI commands against a Controller, like suzune's runCli. Used headless
// (no instance running) and by the socket server in the running instance.
int runCli(Controller &ctl, Shell *shell, const QStringList &args, const QDir &cwd, QTextStream &out);
