#include "apps.h"
#include "backend.h"
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QIcon>
#include <QImage>
#include <QPixmap>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <cmath>

namespace { QString own() { return QString::number(QCoreApplication::applicationPid()); } }

Apps::Apps(QObject *parent) : QAbstractListModel(parent)
{
    connect(&Pulse::get(), &Pulse::sourceOutputsChanged, this, &Apps::refresh);
}

QVariantMap Apps::icon(const QString &command, const QString &appName) const
{
    QString key;
    QDir dirs(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + "/icons");
    for (const QString &part : {command.section(' ', 0, 0), appName}) {
        if (part.isEmpty()) continue;
        const QByteArray id = QCryptographicHash::hash(part.toUtf8(), QCryptographicHash::Sha1).toHex().left(16);
        key = QStringLiteral("image://apps/%1-%2.png").arg(part, QString::fromLatin1(id));
        const QString file = dirs.filePath(QString::fromLatin1(id) + ".png");
        if (QFile::exists(file)) return {{"key", key}, {"url", QUrl::fromLocalFile(file)}};
        QString found;
        int best = 1 << 30;
        for (const QString &theme : {QStringLiteral("hicolor"), QIcon::themeName()}) {
            for (const QString &sub : {"apps", "actions", "devices", "mimetypes", "places", "status", "categories"}) {
                QDir d(dirs.filePath(theme + "/" + sub));
                const QStringList names = {part, part + QStringLiteral(".png"), part + QStringLiteral(".svg")};
                for (const QFileInfo &fi : d.entryInfoList(names, QDir::Files)) {
                    const int px = fi.fileName().section('-', 0, 0).section('x', 1).toInt();
                    if (std::abs(px - 48) < best) { best = std::abs(px - 48); found = fi.absoluteFilePath(); }
                }
            }
        }
        if (found.isEmpty()) continue;
        QImage img(found);
        if (!img.isNull() && img.width() > 256) img = img.scaled(256, 256, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        QDir().mkpath(dirs.absolutePath());
        if (img.save(file, "PNG")) return {{"key", key}, {"url", QUrl::fromLocalFile(file)}};
    }
    return {{"key", key}, {"url", {}}};
}

const Apps::App *Apps::find(const QString &id) const
{
    for (const App &a : apps_)
        if (a.key == id) return &a;
    return nullptr;
}

void Apps::refresh()
{
    QList<App> fresh;
    for (const SourceOutputInfo &o : Pulse::get().sourceOutputs()) {
        if (o.props.value("application.process.id") == own()) continue;
        const QString key = o.props.value("application.process.id") + ":" + o.props.value("application.process.binary", o.props.value("node.name"));
        bool dup = false;
        for (const App &a : fresh) dup |= a.key == key;
        if (!dup) fresh << App{o.index, o.props, key, o.volume, o.muted};
    }
    bool changed = fresh.size() != apps_.size();
    for (int i = 0; !changed && i < fresh.size(); ++i)
        changed = fresh[i].key != apps_[i].key || fresh[i].props != apps_[i].props
               || fresh[i].volume != apps_[i].volume || fresh[i].muted != apps_[i].muted;
    if (!changed) return;
    beginResetModel();
    apps_ = fresh;
    endResetModel();
    emit listChanged();
}

QVariant Apps::data(const QModelIndex &idx, int role) const
{
    if (!idx.isValid() || idx.row() >= apps_.size()) return {};
    const App &a = apps_[idx.row()];
    switch (role) {
    case IdRole: return a.key;
    case IconRole: return icon(a.props.value("application.process.binary"), a.props.value("application.name")).value("url");
    case NameRole: {
        const QString n = a.props.value("application.name");
        return n.isEmpty() ? a.props.value("node.name") : n;
    }
    case DetailRole: {
        const QString v = a.props.value("application.process.binary");
        return v.isEmpty() ? a.props.value("node.name") : v;
    }
    case VolumeRole: return a.volume;
    case MutedRole: return a.muted;
    case BypassedRole: return QSettings().value("excluded").toStringList().contains(data(idx, NameRole).toString());
    }
    return {};
}

QHash<int, QByteArray> Apps::roleNames() const
{
    return {{IdRole, "key"}, {IconRole, "icon"}, {NameRole, "name"}, {DetailRole, "detail"},
            {VolumeRole, "volume"}, {MutedRole, "muted"}, {BypassedRole, "bypassed"}};
}

QStringList Apps::ids() const
{
    QStringList l;
    for (const App &a : apps_) l << a.key;
    return l;
}

QVariantMap Apps::get(const QString &id) const
{
    const App *a = find(id);
    if (!a) return {};
    return {{"index", a->index}};
}

void Apps::setVolume(const QString &id, double v)
{
    if (const App *a = find(id)) Pulse::get().setSourceOutputVolume(a->index, v);
}

void Apps::setMuted(const QString &id, bool muted)
{
    if (const App *a = find(id)) Pulse::get().setSourceOutputMuted(a->index, muted);
}

void Apps::setBypassed(const QString &id, bool bypassed)
{
    const App *a = find(id);
    if (!a) return;
    QStringList ex = QSettings().value("excluded").toStringList();
    QString name = a->props.value("application.name");
    if (name.isEmpty()) name = a->props.value("node.name");
    ex.removeAll(name);
    if (bypassed && !name.isEmpty()) ex << name;
    ex.removeDuplicates();
    emit excludedChanged(ex);
    emit dataChanged(index(0), index(qMax(0, rowCount() - 1)), {BypassedRole});
}
