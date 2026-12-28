#include "apps.h"
#include <QIcon>
#include <QSettings>

Apps::Apps(QObject *parent) : QAbstractListModel(parent)
{
    connect(&Pulse::get(), &Pulse::sourceOutputsChanged, this, &Apps::refresh);
}

// The icon theme's name for the app's icon, "" if it has none.
static QString iconName(const QHash<QString, QString> &props)
{
    for (const char *key : {"application.icon_name", "application.icon-name", "application.process.binary", "application.name"}) {
        const QString name = props.value(key);
        for (const QString &n : {name, name.toLower(), name.toLower().replace(' ', '-')})
            if (!n.isEmpty() && QIcon::hasThemeIcon(n)) return n;
    }
    return {};
}

QPixmap AppIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requested)
{
    const QPixmap px = QIcon::fromTheme(id).pixmap(requested.isValid() ? requested : QSize(64, 64));
    if (size) *size = px.size();
    return px;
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
        if (o.ours()) continue;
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
    case IconRole: {
        const QString n = iconName(a.props);
        return n.isEmpty() ? QString() : "image://appicon/" + n;
    }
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
