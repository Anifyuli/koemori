#pragma once
#include "pulse.h"
#include <QAbstractListModel>
#include <QLoggingCategory>
#include <QObject>
#include <QQuickImageProvider>

// image://appicon/<name>: through QIcon, so app icons follow the system icon theme.
class AppIconProvider : public QQuickImageProvider {
public:
    AppIconProvider() : QQuickImageProvider(Pixmap) {}
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requested) override;
};

// Which apps record from the mic, for the Apps page. Same shape as Suzune's Streams.
class Apps : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QStringList ids READ ids NOTIFY listChanged)

public:
    enum Role { IdRole = Qt::UserRole + 1, IconRole, NameRole, DetailRole, VolumeRole, MutedRole, BypassedRole };
    explicit Apps(QObject *parent = nullptr);
    int rowCount(const QModelIndex & = {}) const override { return apps_.size(); }
    QVariant data(const QModelIndex &i, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    QStringList ids() const;

    Q_INVOKABLE QVariantMap get(const QString &id) const;
    Q_INVOKABLE void setVolume(const QString &id, double v);
    Q_INVOKABLE void setMuted(const QString &id, bool muted);
    Q_INVOKABLE void setBypassed(const QString &id, bool bypassed);
    void refresh();

signals:
    void listChanged();
    void excludedChanged(const QStringList &apps);

public:
    struct App { quint32 index; QHash<QString, QString> props; QString key; double volume = 100; bool muted = false; };

private:
    const App *find(const QString &id) const;

    QList<App> apps_;
};
