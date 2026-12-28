/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "nghistory.h"
#include "ngsort.h"
#include "../service/src/codes.h"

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
#include <QMimeData>
#include <QPointer>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QThreadPool>
#include <QTimer>
#include <QUuid>

#include <algorithm>
#include <cstdlib>
#include <utility>

#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KIO/OpenFileManagerWindowJob>
#include <KService>
#include <KSycoca>
#include <KSystemClipboard>

using namespace Qt::StringLiterals;

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

static const QString s_service = u"org.ng.Notify1"_s;
static const QString s_path = u"/org/ng/Notify1"_s;
static const QString s_server = u"/org/freedesktop/Notifications"_s;
static const QString s_serverName = u"org.freedesktop.Notifications"_s;

NgHistory::NgHistory(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().connect(s_service, s_path, s_service, u"Changed"_s, this, SLOT(take(QString)));
    auto *back = new QDBusServiceWatcher(s_service, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForRegistration, this);
    connect(back, &QDBusServiceWatcher::serviceRegistered, this, [this] {
        tellAgain();
    });
    // (it is what wakes up when something is to come back: it must not stay away then)
    auto *gone = new QDBusServiceWatcher(s_service, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForUnregistration, this);
    connect(gone, &QDBusServiceWatcher::serviceUnregistered, this, [this] {
        const bool waits = !m_silenced.isEmpty() || std::ranges::any_of(std::as_const(m_entries), [](const QVariant &entry) {
            return entry.toMap().contains(u"until"_s);
        });
        if (waits) {
            QTimer::singleShot(10000, this, &NgHistory::list);
        }
    });
    connect(KSycoca::self(), &KSycoca::databaseChanged, this, [this] {
        m_kinds.clear();
        sort();
        Q_EMIT changed();
    });
    list();
}

void NgHistory::list()
{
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
            if (message.member() == "Pin"_L1 || message.member() == "PutOff"_L1) {
                const QString answer = watcher->isError() ? u"gone"_s : watcher->reply().arguments().value(0).toString();
                if (answer != "done"_L1) {
                    Q_EMIT refused(message.arguments().value(0).toString(), answer);
                }
            }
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
    m_silenced = said.value("silenced"_L1).toArray().toVariantList();
    m_corrections.clear();
    const QJsonObject corrections = said.value("categories"_L1).toObject();
    for (auto it = corrections.begin(); it != corrections.end(); ++it) {
        m_corrections.insert(it.key(), it.value().toString());
    }
    sort();
    m_there = true;
    Q_EMIT changed();
}

void NgHistory::sort()
{
    for (QVariant &one : m_entries) {
        QVariantMap entry = one.toMap();
        const bool followed = entry.contains(u"watch"_s);
        const QString rc = entry.value(u"rc"_s).toString();
        entry.insert(u"category"_s, categoryOf(entry));
        entry.insert(u"program"_s, followed ? QString() : programOf(entry.value(u"app"_s).toString(), rc, entry.value(u"appName"_s).toString()));
        entry.insert(u"kindKey"_s, followed || rc.isEmpty() ? QString() : entry.value(u"event"_s).toString());
        one = entry;
    }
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

// --- what he does with one (see the top of nghistory.h)

static QString json(const QVariantMap &words)
{
    return words.isEmpty() ? QString() : QString::fromUtf8(QJsonDocument(QJsonObject::fromVariantMap(words)).toJson(QJsonDocument::Compact));
}

void NgHistory::pin(const QString &ref, bool on, const QVariantMap &words)
{
    send(u"Pin"_s, {ref, on, json(words)});
}

void NgHistory::putOff(const QString &ref, double until, const QVariantMap &words)
{
    send(u"PutOff"_s, {ref, qlonglong(until), json(words)});
}

bool NgHistory::asksFirst(const QVariantMap &facts) const
{
    const bool isPrivate = facts.value(u"private"_s).toBool() || facts.value(u"group"_s) == u"chat"_s;
    return m_there && isPrivate && !m_rules.value(u"keepText"_s).toBool() && m_rules.value(u"keepChosen"_s) == u"ask"_s;
}

QVariantList NgHistory::moments() const
{
    QVariantList list;
    const QList<NgSort::Moment> moments = NgSort::moments(QDateTime::currentDateTime());
    for (const NgSort::Moment &moment : moments) {
        list.append(QVariantMap{{u"id"_s, moment.id}, {u"at"_s, double(moment.at.toMSecsSinceEpoch())}});
    }
    return list;
}

void NgHistory::ring(const QString &id, const QString &appName, const QString &icon, const QString &title, const QString &text)
{
    if (m_ringing.contains(id)) {
        return;
    }
    m_ringing.insert(id);
    QDBusMessage claim = QDBusMessage::createMethodCall(s_service, s_path, s_service, u"Ring"_s);
    claim.setArguments({id});
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(claim), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, id, appName, icon, title, text] {
        watcher->deleteLater();
        m_ringing.remove(id);
        const QDBusPendingReply<bool> reply = *watcher;
        if (!reply.isValid() || !reply.value()) {
            return;
        }
        // An ordinary notification: "do not disturb" is Plasma's to respect. (Its text can have tags: what is written there is no tag)
        QDBusMessage notify = QDBusMessage::createMethodCall(s_serverName, s_server, s_serverName, u"Notify"_s);
        const QString name = t(u"Reminder"_s, u"Promemoria"_s) + (appName.isEmpty() ? QString() : QString(u" · "_s + appName));
        notify.setArguments({name, 0u, icon, title, text.toHtmlEscaped(),
                             QStringList{u"default"_s, t(u"Show"_s, u"Mostra"_s)}, QVariantMap{{u"x-ng-entry"_s, id}}, -1});
        // (a click on it is seen where the popups are, in global/Globals.qml: it is in the same process)
        QDBusConnection::sessionBus().asyncCall(notify);
    });
}

void NgHistory::silence(const QString &program, const QString &name, double until)
{
    send(u"Silence"_s, {program, name, qlonglong(until)});
}

void NgHistory::unsilence(const QString &program)
{
    silence(program, QString(), 0);
}

QVariantList NgHistory::silenced() const
{
    return m_silenced;
}

bool NgHistory::isSilenced(const QString &program) const
{
    // (also when the service is not there to say that it is over)
    const double now = double(QDateTime::currentMSecsSinceEpoch());
    return !program.isEmpty() && std::ranges::any_of(m_silenced, [&](const QVariant &one) {
        const QVariantMap silence = one.toMap();
        return silence.value(u"program"_s) == program && silence.value(u"until"_s).toDouble() > now;
    });
}

QVariantList NgHistory::categories() const
{
    const QMap<QString, QStringList> names{
        {u"messages"_s, QStringList{t(u"Messages"_s, u"Messaggi"_s)}},
        {u"mail"_s, QStringList{t(u"Mail"_s, u"Posta"_s)}},
        {u"files"_s, QStringList{t(u"Files"_s, u"File"_s), t(u"Files and downloads"_s, u"File e scaricamenti"_s)}},
        {u"calendar"_s, QStringList{t(u"Calendar"_s, u"Calendario"_s)}},
        {u"jobs"_s, QStringList{t(u"Jobs and updates"_s, u"Lavori e aggiornamenti"_s)}},
        {u"system"_s, QStringList{t(u"System"_s, u"Sistema"_s)}},
        {u"web"_s, QStringList{t(u"Web sites"_s, u"Siti web"_s)}},
    };
    QVariantList list;
    const QStringList ids = NgSort::categories();
    for (const QString &id : ids) {
        list.append(QVariantMap{{u"id"_s, id}, {u"name"_s, names.value(id).constFirst()}, {u"longName"_s, names.value(id).constLast()}});
    }
    return list;
}

QVariantMap NgHistory::corrections() const
{
    QVariantMap all;
    for (auto it = m_corrections.begin(); it != m_corrections.end(); ++it) {
        all.insert(it.key(), it.value());
    }
    return all;
}

void NgHistory::setCategory(const QString &program, const QString &event, const QString &category)
{
    send(u"SetCategory"_s, {program, event, category});
}

QString NgHistory::programOf(const QString &app, const QString &rc, const QString &appName) const
{
    return NgSort::programOf(app, rc, appName);
}

QString NgHistory::categoryOf(const QVariantMap &facts) const
{
    const auto text = [&facts](const QString &name) {
        return facts.value(name).toString();
    };
    const QString app = text(u"app"_s);
    if (!app.isEmpty() && !m_kinds.contains(app)) {
        const KService::Ptr service = KService::serviceByDesktopName(app);
        m_kinds.insert(app, service ? service->categories() : QStringList());
    }
    return NgSort::categoryOf({.app = app,
                               .rc = text(u"rc"_s),
                               .event = text(u"event"_s),
                               .appName = text(u"appName"_s),
                               .hint = text(u"hint"_s),
                               .group = text(u"group"_s),
                               .watch = text(u"watch"_s),
                               .isJob = facts.value(u"isJob"_s).toBool(),
                               .isPrivate = facts.value(u"private"_s).toBool(),
                               .isSite = facts.value(u"site"_s).toBool(),
                               .kinds = m_kinds.value(app)},
                              m_corrections);
}

QString NgHistory::codeIn(const QString &title, const QString &text) const
{
    return Codes::first(title, text);
}

void NgHistory::copy(const QString &text, bool secret)
{
    auto *data = new QMimeData;
    data->setText(text);
    if (secret) {
        data->setData(u"x-kde-passwordManagerHint"_s, "secret");
    }
    KSystemClipboard::instance()->setMimeData(data, QClipboard::Clipboard);
}

bool NgHistory::matches(const QString &asked, const QString &text) const
{
    return NgSort::matches(asked, text);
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

QVariant NgHistory::sign(const QString &name) const
{
    if (name.isEmpty()) {
        return QString();
    }
    static QHash<QString, QIcon> made;
    auto it = made.find(name);
    if (it == made.end()) {
        it = made.insert(name, QIcon(u":/qt/qml/plasma/applet/org/morzilla/ngnotify/ng/"_s + name + u".svg"_s));
    }
    return *it;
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

QString NgHistory::shortDay(double milliseconds) const
{
    const QDate date = QDateTime::fromMSecsSinceEpoch(qint64(milliseconds)).date();
    switch (date.daysTo(QDate::currentDate())) {
    case 0:
        return t(u"today"_s, u"oggi"_s);
    case 1:
        return t(u"yesterday"_s, u"ieri"_s);
    case -1:
        return t(u"tomorrow"_s, u"domani"_s);
    default:
        // (the days before and after: far away the month is needed too)
        return QLocale().toString(date, std::abs(date.daysTo(QDate::currentDate())) < 25 ? u"dddd d"_s : u"ddd d MMM"_s);
    }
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
