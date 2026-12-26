/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QDateTime>
#include <QHash>
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QSet>
#include <QSize>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <qqmlregistration.h>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

// The pictures that Spectacle has put in the clipboard, out of the history that Klipper keeps in this same process. Nothing of
// Klipper is started by this: without its applet there is no history, and none is begun. They are asked for over the connection
// to its database that Klipper itself has open, only read, and only what has a picture and the name Spectacle gives it: no
// text that was copied is ever looked at. What is changed (put in the clipboard again, taken away) is changed by Klipper's own model.
// Nothing is copied anywhere, unless he saves one.
class NgClips : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // Klipper keeps a history
    Q_PROPERTY(bool there READ there NOTIFY changed)
    // { uuid, url, at, used }: when it came in, and when it was in the clipboard last (ms). The latest first
    Q_PROPERTY(QVariantList pictures READ pictures NOTIFY changed)
    // goes on whenever a picture has been measured, for what asks sizeOf()
    Q_PROPERTY(int measures READ measures NOTIFY measured)

public:
    explicit NgClips(QObject *parent = nullptr);
    ~NgClips() override;

    bool there() const;
    QVariantList pictures() const;
    int measures() const;

    // while the column is open
    Q_INVOKABLE void watch(bool on);
    // Klipper can come and go while it is open
    Q_INVOKABLE void look();
    // how large a picture is: read in a thread, measured() when it is known. (0, 0): not yet known; (-1, -1): it cannot be read
    Q_INVOKABLE QSize sizeOf(const QUrl &url);

    // into the clipboard again: one of Klipper's, or a file (as itself, and a picture as a picture too). copied() says whether it is there
    Q_INVOKABLE void copy(const QString &uuid);
    Q_INVOKABLE void copyFile(const QUrl &url, bool picture);
    // into Spectacle's folder with the name it had given it, or one with its date and time. Never over another file
    Q_INVOKABLE void save(const QString &uuid);
    // where it was saved since the login
    Q_INVOKABLE QUrl savedAs(const QString &uuid) const;
    // out of the clipboard's history
    Q_INVOKABLE void remove(const QString &uuid);
    // in the program for pictures
    Q_INVOKABLE void open(const QUrl &url, bool picture);
    // out of the column: a file as a file, one of the clipboard as a picture with its name
    Q_INVOKABLE void drag(QQuickItem *item, const QString &uuid, const QUrl &url);

Q_SIGNALS:
    void changed();
    void measured();
    // @p problem: nothing, or why not
    void saved(const QString &uuid, const QUrl &url, const QString &problem);
    // @p what: the uuid, or the address of the file
    void copied(const QString &what, bool done);

private:
    struct Clip {
        QString uuid;
        QString path;
        QString namePath; // the file in which Klipper keeps the name that Spectacle suggested
        qint64 at = 0;
        qint64 used = 0;
        bool operator==(const Clip &) const = default;
    };
    const Clip *find(const QString &uuid) const;
    void read();
    bool ensureModel();
    void leave();

    bool m_on = false;
    bool m_was = false;
    int m_measures = 0;
    QList<Clip> m_clips;
    QPointer<QObject> m_klipper;
    QObject *m_model = nullptr;
    QTimer m_soon;
    QHash<QString, QSize> m_sizes;
    QHash<QString, QUrl> m_saved;
    QSet<QString> m_saving;
};

} // namespace NgNotify
