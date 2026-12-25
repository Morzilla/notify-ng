/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "ngclips.h"

#include <QAbstractItemModel>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDir>
#include <QDrag>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QMimeData>
#include <QMimeDatabase>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QThread>
#include <QThreadPool>

#include <KConfigGroup>
#include <KIO/JobUiDelegateFactory>
#include <KIO/OpenUrlJob>
#include <KLocalizedString>
#include <KSharedConfig>
#include <KSystemClipboard>
#include <KUrlMimeData>

#include <algorithm>
#include <utility>

using namespace Qt::StringLiterals;

namespace NgNotify
{

// (never taken apart: a thread that waits for a dead disk would keep the shell from ending)
static QThreadPool *threads()
{
    static auto *s_threads = [] {
        auto *threads = new QThreadPool;
        threads->setMaxThreadCount(2);
        return threads;
    }();
    return s_threads;
}

NgClips::NgClips(QObject *parent)
    : QObject(parent)
{
    // (several things change at once)
    m_soon.setSingleShot(true);
    connect(&m_soon, &QTimer::timeout, this, &NgClips::read);
}

NgClips::~NgClips() = default;

bool NgClips::there() const
{
    return m_klipper;
}

QVariantList NgClips::pictures() const
{
    QVariantList list;
    for (const Clip &clip : m_clips) {
        list.append(QVariantMap{{u"uuid"_s, clip.uuid}, {u"url"_s, QUrl::fromLocalFile(clip.path)}, {u"at"_s, clip.at}, {u"used"_s, clip.used}});
    }
    return list;
}

int NgClips::measures() const
{
    return m_measures;
}

const NgClips::Clip *NgClips::find(const QString &uuid) const
{
    const auto it = std::ranges::find(m_clips, uuid, &Clip::uuid);
    return it == m_clips.cend() ? nullptr : &*it;
}

void NgClips::watch(bool on)
{
    m_on = on;
    if (on) {
        look();
        read();
        // (it is not needed to see them, only to hear of changes: not while the column is opening)
        QTimer::singleShot(400, this, [this] {
            if (m_on && ensureModel()) {
                m_soon.start(120);
            }
        });
    } else {
        leave();
    }
}

void NgClips::look()
{
    // (Klipper is in this process, or there is none: another one's history is not for us)
    QObject *klipper = QDBusConnection::sessionBus().objectRegisteredAt(u"/klipper"_s);
    if (klipper == m_klipper) {
        return;
    }
    leave();
    m_klipper = klipper;
    if (klipper) {
        connect(klipper, &QObject::destroyed, this, [this] {
            // (its model lives as long as somebody uses it, and would go on writing down what is copied)
            m_klipper = nullptr;
            leave();
            m_soon.start(120);
        });
    }
    m_soon.start(120);
    if (m_on) {
        ensureModel();
    }
}

void NgClips::leave()
{
    delete std::exchange(m_model, nullptr);
}

bool NgClips::ensureModel()
{
    if (m_model) {
        return true;
    }
    QQmlEngine *engine = qmlEngine(this);
    // (made without Klipper it would begin a history of its own)
    if (!m_klipper || !engine) {
        return false;
    }
    QQmlComponent component(engine);
    component.setData("import org.kde.plasma.private.clipboard\nHistoryModel {}", QUrl());
    m_model = component.create();
    if (!m_model) {
        qWarning("Notify NG: the history of the clipboard cannot be followed: %s", qPrintable(component.errorString()));
        return false;
    }
    m_model->setParent(this);
    if (auto *model = qobject_cast<QAbstractItemModel *>(m_model)) {
        const auto later = [this] {
            m_soon.start(120);
        };
        connect(model, &QAbstractItemModel::rowsInserted, this, later);
        connect(model, &QAbstractItemModel::rowsRemoved, this, later);
        connect(model, &QAbstractItemModel::rowsMoved, this, later);
        connect(model, &QAbstractItemModel::dataChanged, this, later);
        connect(model, &QAbstractItemModel::modelReset, this, later);
        connect(model, &QAbstractItemModel::layoutChanged, this, later);
    }
    return true;
}

void NgClips::read()
{
    QList<Clip> clips;
    bool coming = false;
    if (m_klipper) {
        const QSqlDatabase database = QSqlDatabase::database(u"klipper"_s, false);
        if (database.isOpen()) {
            const QString folder = QFileInfo(database.databaseName()).absolutePath() + "/data/"_L1;
            QSqlQuery query(database);
            query.setForwardOnly(true);
            // What Spectacle puts there: a picture with the name for its file, without any text or address. (Klipper keeps every picture as PNG)
            query.exec(
                u"SELECT main.uuid, main.added_time, main.last_used_time, picture.data_uuid, name.data_uuid FROM main "
                "JOIN aux AS picture ON picture.uuid = main.uuid AND picture.mimetype = 'image/png' "
                "JOIN aux AS name ON name.uuid = main.uuid AND name.mimetype = 'application/x-kde-suggestedfilename' "
                "WHERE main.mimetypes NOT LIKE '%text/%' ORDER BY main.added_time DESC"_s);
            while (query.next()) {
                const QString uuid = query.value(0).toString();
                const Clip clip{uuid, folder + uuid + u'/' + query.value(3).toString(), folder + uuid + u'/' + query.value(4).toString(),
                                qint64(query.value(1).toDouble() * 1000), qint64(query.value(2).toDouble() * 1000)};
                // (Klipper lists a picture before it is on the disk, which it is all at once: its file gets its name when it is whole)
                if (QFile::exists(clip.path)) {
                    clips.append(clip);
                } else if (qAbs(QDateTime::currentMSecsSinceEpoch() - clip.at) < 120'000) {
                    coming = true;
                }
            }
        }
    }
    if (coming && m_on) {
        m_soon.start(300);
    }
    if (const bool was = std::exchange(m_was, there()); clips != m_clips || was != m_was) {
        m_clips = clips;
        Q_EMIT changed();
    }
}

QSize NgClips::sizeOf(const QUrl &url)
{
    if (!url.isLocalFile()) {
        return {-1, -1};
    }
    const QString path = url.toLocalFile();
    if (const auto it = m_sizes.constFind(path); it != m_sizes.cend()) {
        return *it;
    }
    if (m_sizes.size() > 3000) {
        m_sizes.clear();
    }
    m_sizes.insert(path, QSize(0, 0));
    threads()->start([path, self = QPointer(this)] {
        const QSize size = QImageReader(path).size();
        const QFileInfo file(path);
        // (somebody may still be writing it: it is measured again when it is asked for next)
        const bool young = !size.isValid() && file.exists() && file.lastModified().secsTo(QDateTime::currentDateTime()) < 10;
        if (young) {
            QThread::msleep(300);
        }
        QMetaObject::invokeMethod(QCoreApplication::instance(), [path, self, size, young] {
            if (self) {
                if (young) {
                    self->m_sizes.remove(path);
                } else {
                    self->m_sizes.insert(path, size.isValid() ? size : QSize(-1, -1));
                }
                ++self->m_measures;
                Q_EMIT self->measured();
            }
        });
    });
    return {0, 0};
}

void NgClips::copy(const QString &uuid)
{
    const Clip *clip = find(uuid);
    // (Klipper puts it there also when its file is gone, and then there is nothing in the clipboard)
    const bool done = clip && QFileInfo(clip->path).isReadable() && ensureModel() && QMetaObject::invokeMethod(m_model, "moveToTop", Q_ARG(QString, uuid));
    Q_EMIT copied(uuid, done);
}

void NgClips::remove(const QString &uuid)
{
    if (ensureModel()) {
        QMetaObject::invokeMethod(m_model, "remove", Q_ARG(QString, uuid));
    }
}

void NgClips::copyFile(const QUrl &url, bool picture)
{
    const QString path = url.toLocalFile();
    threads()->start([url, path, picture, self = QPointer(this)] {
        const bool there = QFileInfo(path).isReadable();
        QByteArray bytes;
        QImage image;
        if (QFile file(path); picture && file.size() < 100'000'000 && file.open(QIODevice::ReadOnly)) {
            bytes = file.readAll();
            image = QImage::fromData(bytes);
        }
        QMetaObject::invokeMethod(QCoreApplication::instance(), [url, path, bytes, image, there, self] {
            if (self) {
                Q_EMIT self->copied(url.toString(), there);
            }
            if (!there) {
                return;
            }
            auto *data = new QMimeData;
            data->setUrls({url});
            KUrlMimeData::exportUrlsToPortal(data);
            if (!image.isNull()) {
                data->setData(QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchExtension).name(), bytes);
                data->setImageData(image);
            }
            KSystemClipboard::instance()->setMimeData(data, QClipboard::Clipboard);
        });
    });
}

static QString spectaclesFolder()
{
    const KSharedConfig::Ptr config = KSharedConfig::openConfig(u"spectaclerc"_s, KConfig::NoGlobals);
    config->reparseConfiguration();
    const KConfigGroup group = config->group(u"ImageSave"_s);
    if (const QUrl chosen = group.readEntry("imageSaveLocation", QUrl()); chosen.isLocalFile()) {
        return chosen.toLocalFile();
    }
    // (as Spectacle has it by itself, whose words are those of the first time)
    return QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + u'/'
        + group.readEntry("translatedScreenshotsFolder", i18ndc("spectacle", "translatable folder name", "Screenshots"));
}

void NgClips::save(const QString &uuid)
{
    const Clip *clip = find(uuid);
    // (two at once would not see each other's file)
    if (!clip || m_saving.contains(uuid)) {
        return;
    }
    m_saving.insert(uuid);
    const QString moment = QDateTime::fromMSecsSinceEpoch(clip->at).toString(u"yyyyMMdd_HHmmss"_s);
    threads()->start([clip = *clip, folder = spectaclesFolder(), moment, word = i18ndc("spectacle", "part of default image filename template", "Screenshot"), self = QPointer(this)] {
        QUrl url;
        QString problem;
        QFile from(clip.path);
        if (!from.open(QIODevice::ReadOnly) || !QDir().mkpath(folder)) {
            problem = from.isOpen() ? folder : from.errorString();
        } else {
            const QByteArray bytes = from.readAll();
            QString name;
            if (QFile file(clip.namePath); file.open(QIODevice::ReadOnly)) {
                name = QFileInfo(QFile::decodeName(file.read(1000))).completeBaseName();
            }
            static const QRegularExpression s_moment(u"\\d{2}.*\\d{2}"_s);
            name = name.isEmpty() ? word + u'_' + moment : name.contains(s_moment) ? name : name + u'_' + moment;
            for (int i = 1; i < 1000 && url.isEmpty() && problem.isEmpty(); ++i) {
                const QString path = QDir(folder).filePath(name + (i > 1 ? u" (%1)"_s.arg(i) : QString()) + ".png"_L1);
                QFile file(path);
                if (file.open(QIODevice::WriteOnly | QIODevice::NewOnly)) {
                    if (file.write(bytes) == bytes.size() && file.flush()) {
                        url = QUrl::fromLocalFile(path);
                    } else {
                        problem = file.errorString();
                        file.remove();
                    }
                } else if (!file.exists()) {
                    problem = file.errorString();
                } else if (file.size() == bytes.size() && file.open(QIODevice::ReadOnly) && file.readAll() == bytes) {
                    // (this very picture was saved before)
                    url = QUrl::fromLocalFile(path);
                }
            }
        }
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, uuid = clip.uuid, url, problem] {
            if (self) {
                self->m_saving.remove(uuid);
                if (!url.isEmpty()) {
                    self->m_saved.insert(uuid, url);
                }
                Q_EMIT self->saved(uuid, url, problem);
            }
        });
    });
}

QUrl NgClips::savedAs(const QString &uuid) const
{
    return m_saved.value(uuid);
}

void NgClips::open(const QUrl &url, bool picture)
{
    // (one of the clipboard has a name without an ending)
    auto *job = picture ? new KIO::OpenUrlJob(url, QMimeDatabase().mimeTypeForFile(url.toLocalFile()).name()) : new KIO::OpenUrlJob(url);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

void NgClips::drag(QQuickItem *item, const QString &uuid, const QUrl &url)
{
    const Clip *clip = find(uuid);
    auto *data = new QMimeData;
    if (clip) {
        QFile file(clip->path), name(clip->namePath);
        if (!file.open(QIODevice::ReadOnly)) {
            delete data;
            return;
        }
        data->setData(u"image/png"_s, file.readAll());
        if (name.open(QIODevice::ReadOnly)) {
            data->setData(u"application/x-kde-suggestedfilename"_s, name.readAll());
        }
    } else {
        data->setUrls({url});
        KUrlMimeData::exportUrlsToPortal(data);
    }
    QImageReader reader(url.toLocalFile());
    const qreal ratio = item && item->window() ? item->window()->effectiveDevicePixelRatio() : 1;
    if (const QSize size = reader.size(); size.isValid()) {
        reader.setScaledSize(size.scaled(QSize(160, 160) * ratio, Qt::KeepAspectRatio).expandedTo({1, 1}));
    }
    QPixmap pixmap = QPixmap::fromImage(reader.read());
    pixmap.setDevicePixelRatio(ratio);
    // (what is pressed is let go first, and may be gone before the drag is over)
    QMetaObject::invokeMethod(
        this,
        [this, data, pixmap, item = QPointer(item), clip = clip != nullptr] {
            if (item && item->window() && item->window()->mouseGrabberItem()) {
                item->window()->mouseGrabberItem()->ungrabMouse();
            }
            auto *drag = new QDrag(this);
            drag->setMimeData(data);
            if (!pixmap.isNull()) {
                drag->setPixmap(pixmap);
            }
            // (as the popups offer it: where it is let go, the program asks what to do with a file)
            drag->exec(clip ? Qt::CopyAction : Qt::CopyAction | Qt::MoveAction | Qt::LinkAction, Qt::CopyAction);
        },
        Qt::QueuedConnection);
}

} // namespace NgNotify
