/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "nghistory.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QDateTime>
#include <QFileInfo>
#include <QIcon>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QMimeDatabase>
#include <QPointer>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QThreadPool>
#include <QUuid>

#include <algorithm>
#include <utility>

#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KIO/OpenFileManagerWindowJob>
#include <KService>

using namespace Qt::StringLiterals;

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

static const QString s_service = u"org.ng.Notify1"_s;
static const QString s_path = u"/org/ng/Notify1"_s;

NgHistory::NgHistory(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().connect(s_service, s_path, s_service, u"Changed"_s, this, SLOT(take(QString)));
    auto *back = new QDBusServiceWatcher(s_service, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForRegistration, this);
    connect(back, &QDBusServiceWatcher::serviceRegistered, this, [this] {
        tellAgain();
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
    dispatch(message);
}

void NgHistory::tellAgain()
{
    const QList<QDBusMessage> untold = std::exchange(m_untold, {});
    for (const QDBusMessage &message : untold) {
        dispatch(message);
    }
}

void NgHistory::dispatch(const QDBusMessage &message)
{
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, message] {
        watcher->deleteLater();
        const QDBusError error = watcher->error();
        // (a refusal is an answer too)
        const bool gone = error.type() == QDBusError::ServiceUnknown || error.type() == QDBusError::NoReply || error.name().startsWith("org.freedesktop.DBus.Error.Spawn"_L1);
        if (!watcher->isError() || !gone) {
            // (it was only stuck, and answers again)
            if (!m_there) {
                m_there = true;
                Q_EMIT changed();
                tellAgain();
            }
            return;
        }
        if (message.member() != "Refresh"_L1) {
            m_untold.append(message);
            if (m_untold.size() > 500) {
                m_untold.removeFirst();
            }
        }
        if (m_there) {
            m_there = false;
            Q_EMIT changed();
        }
    });
}

void NgHistory::closed(const QString &notificationId)
{
    send(u"Closed"_s, {QString(session() + u':' + notificationId)});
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

void NgHistory::dismissAll(const QStringList &ids)
{
    send(u"DismissAll"_s, {ids});
}

void NgHistory::drop(const QString &id, double at)
{
    send(u"Drop"_s, {id, qlonglong(at)});
}

void NgHistory::clear()
{
    send(u"Clear"_s);
}

void NgHistory::setRule(const QString &name, const QVariant &value)
{
    send(u"SetRule"_s, {name, QVariant::fromValue(QDBusVariant(value))});
}

static bool isMessage(const QString &category)
{
    return category.startsWith("im"_L1) || category.startsWith("email"_L1) || category.startsWith("call"_L1);
}

static bool isOfKind(const QString &desktopEntry, const QStringList &kinds)
{
    const KService::Ptr service = desktopEntry.isEmpty() ? KService::Ptr() : KService::serviceByDesktopName(desktopEntry);
    return service && std::ranges::any_of(kinds, [&](const QString &kind) {
        return service->categories().contains(kind);
    });
}

static const QStringList s_talkers = {u"InstantMessaging"_s, u"Chat"_s, u"IRCClient"_s, u"Email"_s};

QString NgHistory::groupOf(const QString &desktopEntry, const QString &category, bool hasFiles) const
{
    // (a picture that came in a chat is a message first)
    if (isMessage(category) || isOfKind(desktopEntry, s_talkers)) {
        return u"chat"_s;
    }
    return hasFiles ? u"file"_s : u"system"_s;
}

bool NgHistory::isPrivate(const QString &desktopEntry, const QString &category, const QString &notifyRcName, const QString &origin, bool canReply, bool hasFiles) const
{
    if (canReply || !origin.isEmpty() || isMessage(category) || isOfKind(desktopEntry, s_talkers)) {
        return true;
    }
    for (const auto &who : {"kdeconnect"_L1, "akonadi"_L1, "kmail"_L1}) {
        if (notifyRcName.startsWith(who)) {
            return true;
        }
    }
    if (desktopEntry.startsWith("org.kde.kdeconnect"_L1)) {
        return true;
    }
    // what a browser says is a web site's, unless it is about a file it has fetched
    return !hasFiles && isOfKind(desktopEntry, {u"WebBrowser"_s});
}

bool NgHistory::exists(const QUrl &url)
{
    if (url.isEmpty() || !url.isLocalFile()) {
        return !url.isEmpty();
    }
    // (never taken apart: a thread that waits for a dead disk would keep the shell from ending)
    static auto *s_threads = [] {
        auto *threads = new QThreadPool;
        threads->setMaxThreadCount(4);
        return threads;
    }();
    const QString path = url.toLocalFile();
    if (m_files.size() > 2000) {
        m_files.clear();
    }
    File &file = m_files[path];
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (!file.asking && now - file.asked > 4000) {
        file.asking = true;
        file.asked = now;
        s_threads->start([path, self = QPointer(this)] {
            const bool there = QFileInfo::exists(path);
            QMetaObject::invokeMethod(QCoreApplication::instance(), [path, self, there] {
                if (self) {
                    File &file = self->m_files[path];
                    file.asking = false;
                    if (std::exchange(file.there, there) != there) {
                        Q_EMIT self->filesChanged();
                    }
                }
            });
        });
    }
    return file.there;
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

bool NgHistory::isPlain(const QString &icon) const
{
    static QHash<QString, bool> known;
    const QString key = QIcon::themeName() + u'/' + icon;
    if (const auto it = known.constFind(key); it != known.cend()) {
        return *it;
    }
    const QImage image = QIcon::fromTheme(icon).pixmap(32).toImage().convertToFormat(QImage::Format_ARGB32);
    int seen = 0, lightest = 0, darkest = 255;
    bool grey = true;
    for (int y = 0; y < image.height() && grey; ++y) {
        const auto *line = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < image.width() && grey; ++x) {
            const QRgb c = line[x];
            if (qAlpha(c) > 160) {
                const auto [low, high] = std::minmax({qRed(c), qGreen(c), qBlue(c)});
                grey = high - low < 30;
                lightest = std::max(lightest, high);
                darkest = std::min(darkest, low);
                ++seen;
            }
        }
    }
    // (of two greys one would be lost: a dark window with a light sign in it)
    return known[key] = grey && seen > 0 && lightest - darkest < 50;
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

QString NgHistory::clock(double milliseconds) const
{
    return QLocale().toString(QDateTime::fromMSecsSinceEpoch(qint64(milliseconds)).time(), QLocale::ShortFormat);
}

static QString dayOf(const QDate &date)
{
    const QLocale locale;
    const qint64 days = date.daysTo(QDate::currentDate());
    if (days <= 0) {
        return italian() ? u"oggi"_s : u"today"_s;
    }
    if (days == 1) {
        return italian() ? u"ieri"_s : u"yesterday"_s;
    }
    // (the long date as it is written there, without the year: nothing here is that old)
    static const QRegularExpression s_year(u"[\\s,./-]*(\\b(de|del)\\b\\s*)?y+"_s);
    return locale.toString(date, locale.dateFormat(QLocale::LongFormat).remove(s_year).trimmed());
}

QString NgHistory::day(double milliseconds) const
{
    QString day = dayOf(QDateTime::fromMSecsSinceEpoch(qint64(milliseconds)).date());
    day[0] = day.at(0).toUpper();
    return day;
}

QString NgHistory::spoken(double milliseconds) const
{
    const QDateTime moment = QDateTime::fromMSecsSinceEpoch(qint64(milliseconds));
    return t(u"%1 at %2"_s, u"%1 alle %2"_s).arg(dayOf(moment.date()), QLocale().toString(moment.time(), QLocale::ShortFormat));
}

QString NgHistory::bytes(double size) const
{
    const double gigabytes = size / 1e9;
    return QLocale().toString(gigabytes, 'f', gigabytes < 10 ? 1 : 0);
}

} // namespace NgNotify
