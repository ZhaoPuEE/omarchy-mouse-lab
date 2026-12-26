#include "backend.h"
#include "devices.h"
#include "profiles.h"
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QKeySequence>
#include <QProcess>
#include <QSaveFile>
#include <QThread>
#include <QtConcurrent>

QString Backend::execute(QString cmd, QStringList args, int timeout) {
    QProcess p;
    p.start(cmd, args);
    if (!p.waitForFinished(timeout)) {
        p.kill();
        p.waitForFinished();
        return {};
    }
    return p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0
               ? QString::fromUtf8(p.readAllStandardOutput()).trimmed()
               : QString();
}
static QJsonObject fileObject(const QString &path) {
    QFile f(path);
    if (!f.open(QFile::ReadOnly)) return {};
    return QJsonDocument::fromJson(f.readAll()).object();
}
bool Backend::write(const QString &path, const QByteArray &data, QString *error) {
    QSaveFile f(path);
    if (!f.open(QFile::WriteOnly) || !f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner) ||
        f.write(data) != data.size() || !f.commit()) {
        *error = f.errorString();
        return false;
    }
    return true;
}
QJsonObject Backend::load(const QString &root, QString *error) {
    auto path = root + "/lab.json";
    auto db =
        QFile::exists(path) ? fileObject(path) : Profiles::initial(fileObject(root + "/profiles.json"));
    Profiles::compile(db, error);
    return db;
}
static QString shellPath() { return QDir::homePath() + "/.config/omarchy/shell.json"; }
static bool hasWidget() {
    const auto layout = fileObject(shellPath())["bar"].toObject()["layout"].toObject();
    for (auto group : layout) {
        for (auto item : group.toArray())
            if (item.toObject()["id"] == "local.mouse-lab") return true;
    }
    return false;
}
bool Backend::setupBar(bool enabled, QString *error) {
    if (hasWidget() == enabled) return true;
    if (enabled)
        execute("omarchy", {"bar", "put", "local.mouse-lab", "--section", "right", "--index", "1"}, 6000);
    else {
        auto settings = fileObject(shellPath());
        auto bar = settings["bar"].toObject(), layout = bar["layout"].toObject();
        for (auto key : layout.keys()) {
            if (!layout[key].isArray()) continue;
            auto items = layout[key].toArray();
            for (int i = items.size() - 1; i >= 0; --i)
                if (items[i].toObject()["id"] == "local.mouse-lab") items.removeAt(i);
            layout[key] = items;
        }
        auto old = settings;
        bar["layout"] = layout;
        settings["bar"] = bar;
        if (old.isEmpty() || old != fileObject(shellPath()) ||
            !write(shellPath(), QJsonDocument(settings).toJson(), error))
            return false;
    }
    if (hasWidget() != enabled) {
        *error = tr("Check the Omarchy Shell plugin installation.");
        return false;
    }
    return true;
}
bool Backend::setBar(bool enabled) {
    if (preview) return false;
    QString error;
    bool ok = setupBar(enabled, &error);
    if (!broken) problem = ok ? QString() : error;
    barVisible = hasWidget();
    emit changed();
    return ok;
}

Backend::Backend(bool demo, const QString &dir, QObject *parent)
    : QObject(parent), preview(demo), root(dir) {
    if (preview) {
        db = Profiles::initial();
        db["shared"] = Profiles::defaults(true);
        live = Devices::demo();
        for (auto key : live.keys())
            db = Profiles::update(db, key, live[key].toObject(), Profiles::current(db, key), "join");
        id = "pro";
        ready = true;
        return;
    }
    db = load(root, &problem);
    broken = !problem.isEmpty();
    if (broken) db = Profiles::initial();
    ready = !broken && QFile::exists(QDir::homePath() + "/.config/hypr/oml.lua") &&
            execute("hyprctl", {"repl", "return type(package.loaded['hypr.oml'])"}) == "table";
    connect(&watcher, &QFutureWatcher<QJsonObject>::finished, this, [this] { refresh(watcher.result()); });
    connect(&timer, &QTimer::timeout, this, &Backend::scan);
    timer.start(4500);
    scan();
}
void Backend::scan() {
    if (preview || watcher.isRunning()) return;
    watcher.setFuture(QtConcurrent::run(Devices::scan));
}
void Backend::refresh(QJsonObject d) {
    bool widget = hasWidget();
    if (live == d && widget == barVisible && !id.isEmpty()) return;
    live = d;
    barVisible = widget;
    auto stored = db["devices"].toObject();
    if (id.isEmpty() || (!live.contains(id) && !stored.contains(id))) {
        auto choices = devices();
        id = choices.isEmpty() ? QString() : choices.first().toMap()["id"].toString();
    }
    // Discover additional transport aliases for an already enrolled model.
    if (ready) {
        auto next = db;
        for (auto key : live.keys()) {
            if (!stored.contains(key)) continue;
            next = Profiles::update(next, key, live[key].toObject(), Profiles::current(next, key), "edit");
        }
        if (next != db) commit(next);
    }
    emit changed();
}
QJsonObject Backend::describe(QString key) const {
    auto stored = db["devices"].toObject();
    auto d = stored[key].toObject(), out = live[key].toObject();
    if (!live.contains(key)) {
        out["title"] = d["title"];
        out["names"] = d["names"];
        out["connected"] = false;
    }
    out["id"] = key;
    out["linked"] = d["linked"].toBool(false);
    out["known"] = stored.contains(key);
    out["generic"] = Devices::aliases(key).isEmpty();
    int count = 0;
    for (auto v : stored)
        if (v.toObject()["linked"].toBool()) ++count;
    out["count"] = count;
    return out;
}
QVariantList Backend::devices() const {
    QVariantList result;
    for (auto key : live.keys())
        result << describe(key).toVariantMap();
    for (auto key : db["devices"].toObject().keys())
        if (!live.contains(key)) result << describe(key).toVariantMap();
    return result;
}
QVariantMap Backend::info() const { return describe(id).toVariantMap(); }
QVariantMap Backend::profile() const {
    auto p = Profiles::current(db, id);
    if (!db["devices"].toObject().contains(id)) {
        p = Profiles::defaults();
        p["base"] = live[id].toObject()["dpi"].toInt(800);
    }
    return p.toVariantMap();
}
void Backend::select(QString key) {
    if (!live.contains(key) && !db["devices"].toObject().contains(key)) return;
    id = key;
    emit changed();
}

bool Backend::commit(const QJsonObject &next) {
    if (!ready || broken) return false;
    QString error;
    auto data = Profiles::compile(next, &error);
    if (!error.isEmpty()) {
        problem = error;
        emit changed();
        return false;
    }
    if (!preview) {
        auto old = Profiles::compile(db, &error);
        const QString path = root + "/lab.lua";
        auto reload = []() {
            auto answer = execute("hyprctl", {"repl", "return require('hypr.oml').refresh()"});
            if (answer == "reload") {
                if (execute("hyprctl", {"reload"}) != "ok") return false;
                QThread::msleep(220);
                if (!execute("hyprctl", {"configerrors"}).isEmpty()) return false;
                answer = execute("hyprctl", {"repl", "return require('hypr.oml').refresh()"});
            }
            return answer == "oml-ok";
        };
        if (data != old && !write(path, data, &error)) {
            problem = error;
            emit changed();
            return false;
        }
        if ((data != old && !reload()) ||
            !write(root + "/lab.json", QJsonDocument(next).toJson(), &error)) {
            if (data != old) {
                write(path, old, &error);
                reload();
            }
            problem = error.isEmpty() ? tr("Hyprland rejected the update. Check integration.") : error;
            emit changed();
            return false;
        }
    }
    db = next;
    problem.clear();
    if (!live.contains(id) && !db["devices"].toObject().contains(id)) {
        auto choices = devices();
        id = choices.isEmpty() ? QString() : choices.first().toMap()["id"].toString();
    }
    return true;
}
bool Backend::change(QVariantMap value, QString intent) {
    if (!ready || id.isEmpty()) return false;
    auto before = db;
    auto p = QJsonObject::fromVariantMap(value);
    auto next = Profiles::update(db, id, describe(id), p, intent);
    if (next == db) {
        if (!broken) problem.clear();
        emit changed();
        return true;
    }
    if (!commit(next)) return false;
    undoList.append(before);
    if (undoList.size() > 40) undoList.removeFirst();
    redoList.clear();
    emit changed();
    emit saved();
    return true;
}
void Backend::undo(bool redo) {
    auto &source = redo ? redoList : undoList;
    auto &target = redo ? undoList : redoList;
    auto old = db;
    if (!source.isEmpty() && commit(source.last())) {
        target.append(old);
        source.removeLast();
        emit changed();
        emit saved();
    }
}
void Backend::reset() {
    auto p = Profiles::defaults();
    p["base"] = profile()["base"].toInt();
    p["macros"] = QJsonObject::fromVariantMap(profile()["macros"].toMap());
    change(p.toVariantMap(), "edit");
}
QString Backend::keyName(int k, int m) const {
    static const QMap<int, QString> specials = {{Qt::Key_Enter, "Return"},
                                                {Qt::Key_Return, "Return"},
                                                {Qt::Key_Escape, "Escape"},
                                                {Qt::Key_Space, "space"},
                                                {Qt::Key_PageUp, "Page_Up"},
                                                {Qt::Key_PageDown, "Page_Down"},
                                                {Qt::Key_Backspace, "BackSpace"},
                                                {Qt::Key_Comma, "comma"},
                                                {Qt::Key_Period, "period"},
                                                {Qt::Key_Minus, "minus"},
                                                {Qt::Key_Equal, "equal"},
                                                {Qt::Key_Backtab, "Tab"},
                                                {Qt::Key_Slash, "slash"},
                                                {Qt::Key_Semicolon, "semicolon"},
                                                {Qt::Key_BracketLeft, "bracketleft"},
                                                {Qt::Key_BracketRight, "bracketright"},
                                                {Qt::Key_Backslash, "backslash"},
                                                {Qt::Key_QuoteLeft, "grave"},
                                                {Qt::Key_Apostrophe, "apostrophe"}};
    QString key = specials.value(k, QKeySequence(k).toString(QKeySequence::PortableText));
    QStringList parts;
    if (m & Qt::MetaModifier) parts << "SUPER";
    if (m & Qt::ControlModifier) parts << "CTRL";
    if (m & Qt::AltModifier) parts << "ALT";
    if (m & Qt::ShiftModifier) parts << "SHIFT";
    parts << key;
    auto combo = parts.join('+');
    return Profiles::validBinding(combo) ? combo : QString();
}
