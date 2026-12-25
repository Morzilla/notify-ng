/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "nghistory.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDateTime>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QUuid>

#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KIO/OpenFileManagerWindowJob>
#include <KService>

#include "server.h"

using namespace Qt::StringLiterals;

static const QString s_service = u"org.ng.Notify1"_s;
static const QString s_path = u"/org/ng/Notify1"_s;

NgHistory::NgHistory(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().connect(s_service, s_path, s_service, u"Changed"_s, this, SLOT(take(QString)));
    // who closed it is known only here: what the user closes is not kept, what its program takes back is
    connect(&NotificationManager::Server::self(),
            &NotificationManager::Server::notificationRemoved,
            this,
            [this](uint id, NotificationManager::Server::CloseReason reason) {
                if (reason == NotificationManager::Server::CloseReason::DismissedByUser) {
                    send(u"Closed"_s, {QString(session() + u':' + QString::number(id))});
                }
            });
    const QDBusMessage list = QDBusMessage::createMethodCall(s_service, s_path, s_service, u"List"_s);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(list), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        const QDBusPendingReply<QString> reply = *watcher;
        if (reply.isValid()) {
            take(reply.value());
        }
        watcher->deleteLater();
    });
}

void NgHistory::send(const QString &method, const QVariantList &arguments)
{
    QDBusMessage message = QDBusMessage::createMethodCall(s_service, s_path, s_service, method);
    message.setArguments(arguments);
    QDBusConnection::sessionBus().send(message);
}

void NgHistory::take(const QString &json)
{
    const QJsonObject said = QJsonDocument::fromJson(json.toUtf8()).object();
    m_entries = said.value("entries"_L1).toArray().toVariantList();
    m_rules = said.value("rules"_L1).toObject().toVariantMap();
    m_there = true;
    Q_EMIT changed();
}

QVariantList NgHistory::entries() const
{
    return m_entries;
}

QVariantMap NgHistory::rules() const
{
    return m_rules;
}

bool NgHistory::there() const
{
    return m_there;
}

QString NgHistory::session() const
{
    static const QString s_session = QUuid::createUuid().toString(QUuid::Id128).left(12);
    return s_session;
}

void NgHistory::record(const QVariantMap &notification)
{
    send(u"Record"_s, {QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(notification)).toJson(QJsonDocument::Compact))});
}

void NgHistory::refresh()
{
    send(u"Refresh"_s);
}

void NgHistory::act(const QString &id, const QString &action)
{
    QDBusMessage message = QDBusMessage::createMethodCall(s_service, s_path, s_service, u"Act"_s);
    message.setArguments({id, action});
    // (a password may be asked meanwhile)
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message, 6 * 60 * 1000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id] {
        const QDBusPendingReply<QString> reply = *watcher;
        Q_EMIT acted(id, reply.isValid() ? reply.value() : "failed: "_L1 + reply.error().message());
        watcher->deleteLater();
    });
}

void NgHistory::dismiss(const QString &id)
{
    send(u"Dismiss"_s, {id});
}

void NgHistory::clear()
{
    send(u"Clear"_s);
}

void NgHistory::setRule(const QString &name, const QVariant &value)
{
    send(u"SetRule"_s, {name, QVariant::fromValue(QDBusVariant(value))});
}

QString NgHistory::groupOf(const QString &desktopEntry, const QString &category, bool hasFiles) const
{
    if (category.startsWith("im"_L1) || category.startsWith("email"_L1) || category.startsWith("call"_L1)) {
        return u"chat"_s;
    }
    if (hasFiles) {
        return u"file"_s;
    }
    if (const KService::Ptr service = KService::serviceByDesktopName(desktopEntry)) {
        for (const auto &kind : {u"InstantMessaging"_s, u"Chat"_s, u"IRCClient"_s, u"Email"_s}) {
            if (service->categories().contains(kind)) {
                return u"chat"_s;
            }
        }
    }
    return u"system"_s;
}

bool NgHistory::exists(const QUrl &url) const
{
    return !url.isEmpty() && (!url.isLocalFile() || QFileInfo::exists(url.toLocalFile()));
}

bool NgHistory::isPicture(const QUrl &url) const
{
    return url.isLocalFile() && QMimeDatabase().mimeTypeForFile(url.toLocalFile(), QMimeDatabase::MatchExtension).name().startsWith("image/"_L1);
}

void NgHistory::showInFolder(const QUrl &url)
{
    KIO::highlightInFileManager({url});
}

bool NgHistory::hasProgram(const QString &desktopEntry) const
{
    return !desktopEntry.isEmpty() && KService::serviceByDesktopName(desktopEntry);
}

void NgHistory::openProgram(const QString &desktopEntry)
{
    if (const KService::Ptr service = KService::serviceByDesktopName(desktopEntry)) {
        (new KIO::ApplicationLauncherJob(service))->start();
    }
}

void NgHistory::openPage(const QString &page, const QString &other)
{
    const bool ng = !page.isEmpty() && !QStandardPaths::findExecutable(u"ng-settings"_s).isEmpty();
    auto *job = ng ? new KIO::CommandLauncherJob(u"ng-settings"_s, {page}) : new KIO::CommandLauncherJob(u"systemsettings"_s, {other});
    job->setDesktopName(ng ? u"org.ng.settings"_s : u"systemsettings"_s);
    job->start();
}

static bool italian()
{
    static const bool s_italian = QLocale().uiLanguages().value(0).startsWith("it"_L1);
    return s_italian;
}

QString NgHistory::t(const QString &english, const QString &inItalian) const
{
    return italian() ? inItalian : english;
}

QString NgHistory::when(double milliseconds) const
{
    const QDateTime moment = QDateTime::fromMSecsSinceEpoch(qint64(milliseconds)), now = QDateTime::currentDateTime();
    const qint64 days = moment.date().daysTo(now.date());
    const QLocale locale;
    if (days <= 0) {
        return locale.toString(moment.time(), QLocale::ShortFormat);
    }
    return days == 1 ? t(u"yesterday"_s, u"ieri"_s) : locale.toString(moment.date(), u"d MMM"_s);
}

QString NgHistory::bytes(double size) const
{
    const double gigabytes = size / 1e9;
    return QLocale().toString(gigabytes, 'f', gigabytes < 10 ? 1 : 0);
}
