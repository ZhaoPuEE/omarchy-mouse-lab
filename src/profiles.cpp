#include "profiles.h"
#include "devices.h"
#include <QJsonArray>
#include <QJsonDocument>
#include <QObject>
#include <QRegularExpression>
#include <QSet>

namespace Profiles {
QJsonObject defaults(bool example) {
    return {{"buttons",
             example ? QJsonArray{"SUPER+C", "SUPER+V", "F8"} : QJsonArray{"native", "native", "native"}},
            {"macros", QJsonObject{}},
            {"natural", false},
            {"hop", false},
            {"scroll", 100},
            {"linear", example},
            {"levels", QJsonArray{400, 500, 800, 1200, 1600}},
            {"slot", 2}};
}

QJsonObject initial(const QJsonObject &previous) {
    QJsonObject devices, shared = defaults();
    for (const QString &id : QStringList{"pro", "g304", "a7"}) {
        if (!previous.contains(id)) continue;
        auto v = previous[id].toObject();
        int base = v.take("base").toInt(800);
        v.remove("target");
        if (devices.isEmpty()) shared = v;
        devices[id] = QJsonObject{{"title", Devices::label(id)},
                                  {"names", QJsonArray::fromStringList(Devices::aliases(id))},
                                  {"base", base},
                                  {"linked", false},
                                  {"local", v}};
    }
    return {{"version", 1}, {"shared", shared}, {"devices", devices}};
}
QJsonObject current(const QJsonObject &db, const QString &id) {
    auto d = db["devices"].toObject()[id].toObject();
    auto profile = (d.isEmpty() || d["linked"].toBool()) ? db["shared"].toObject() : d["local"].toObject();
    profile["base"] = d["base"].toInt(800);
    return profile;
}

QJsonObject update(QJsonObject db, QString id, QJsonObject info, QJsonObject profile, QString intent) {
    auto devices = db["devices"].toObject();
    if (intent == "forget")
        devices.remove(id);
    else {
        auto d = devices[id].toObject();
        d["title"] = info["title"];
        auto names = d["names"].toArray();
        for (auto x : info["names"].toArray())
            if (!names.contains(x)) names.append(x);
        d["names"] = names;
        d["base"] = profile.take("base");
        bool linked = d["linked"].toBool(false);
        if (intent == "own") linked = false;
        if (intent == "join" || intent == "publish") linked = true;
        d["linked"] = linked;
        if (!linked)
            d["local"] = profile;
        else if (intent != "join")
            db["shared"] = profile;
        devices[id] = d;
    }
    db["devices"] = devices;
    return db;
}

bool validBinding(QString combo) {
    static const QRegularExpression valid(
        R"(\A(?:(?:CTRL|SUPER|SHIFT|ALT)\+){0,4}(?:[A-Z0-9]|F(?:[1-9]|1[0-2])|Tab|Escape|Return|space|BackSpace|Delete|Insert|Print|Home|End|Page_Up|Page_Down|Left|Right|Up|Down|comma|period|slash|backslash|bracketleft|bracketright|grave|minus|equal|semicolon|apostrophe|Caps_Lock|(?:Control|Super|Alt|Shift)_[LR]|XF86[A-Za-z0-9]{1,36})\z)");
    return valid.match(combo).hasMatch();
}

// Only compiled device names, fixed action tokens and bounded numbers enter Lua.
// USB product strings, macro titles and window titles must never become executable code.
static QString quote(const QString &s) {
    QString q = "\"";
    for (unsigned char c : s.toUtf8())
        q += c >= 32 && c <= 126 && c != '\\' && c != '"' ? QString(QChar(c))
                                                          : QString("\\%1").arg(c, 3, 10, QChar('0'));
    return q + "\"";
}
static bool range(QJsonValue n, int lo, int hi) { return n.toInt(-1) >= lo && n.toInt(-1) <= hi; }
static QString validate(const QJsonObject &p) {
    const auto levels = p["levels"].toArray();
    if (!p["macros"].isObject() || !range(p["base"], 50, 50000) ||
        !range(p["slot"], 0, levels.size() - 1) || levels.size() > 5)
        return QObject::tr("Check the DPI stage and sensor baseline.");
    for (auto level : levels)
        if (!range(level, 50, 50000)) return QObject::tr("DPI must be between 50 and 50000.");
    if (!range(p["scroll"], 10, 300) || !p["linear"].isBool() || !p["natural"].isBool() ||
        !p["hop"].isBool())
        return QObject::tr("Invalid pointer or scroll settings.");
    auto gain = levels.at(p["slot"].toInt()).toDouble() / p["base"].toDouble();
    if (p["linear"].toBool() && (gain < 0.05 || gain > 10))
        return QObject::tr("The ratio must be between 0.05 and 10 on each linked mouse.");
    auto macros = p["macros"].toObject();
    static const QRegularExpression macroKey(R"(\Am[0-9]{1,20}\z)");
    for (const QString &m : macros.keys()) {
        auto macro = macros[m].toObject();
        auto steps = macro["steps"].toArray();
        auto title = macro["name"].toString().trimmed();
        if (!macroKey.match(m).hasMatch() || title.isEmpty() || title.size() > 48 || steps.isEmpty() ||
            steps.size() > 100)
            return QObject::tr("Name the macro and record 1–100 steps.");
        for (auto step : steps) {
            auto pair = step.toArray();
            if (pair.size() != 2 || !validBinding(pair.at(0).toString()) || !range(pair.at(1), 65, 10000))
                return QObject::tr("Check the shortcut and delay (65–10000 ms).");
        }
    }
    auto buttons = p["buttons"].toArray();
    if (buttons.size() != 3) return QObject::tr("Three button assignments are required.");
    for (auto b : buttons) {
        const auto action = b.toString();
        if (action != "off" && action != "native" && !validBinding(action) && !macros.contains(action))
            return QObject::tr("Invalid shortcut or missing macro.");
    }
    return {};
}
QByteArray compile(const QJsonObject &db, QString *error) {
    QString out = "return {\n";
    if (db["version"].toInt() != 1 || !db["devices"].isObject()) {
        *error = QObject::tr("Unsupported configuration format.");
        return {};
    }
    auto devices = db["devices"].toObject();
    *error = validate(current(db, QString()));
    if (!error->isEmpty()) return {};
    QSet<QString> claimed;
    for (auto id : devices.keys()) {
        auto p = current(db, id);
        *error = validate(p);
        if (!error->isEmpty()) return {};
        const auto d = devices.value(id).toObject();
        QStringList names, buttons;
        for (auto x : d["names"].toArray()) {
            QString n = x.toString();
            if (n.isEmpty() || n.size() > 256 || n.contains(QChar(0))) {
                *error = QObject::tr("Invalid device name.");
                return {};
            }
            if (claimed.contains(n)) {
                *error = QObject::tr("Another profile already uses this pointer.");
                return {};
            }
            claimed.insert(n);
            names << quote(n);
        }
        if (names.isEmpty()) {
            *error = QObject::tr("No matching Hyprland pointer.");
            return {};
        }
        for (auto b : p["buttons"].toArray()) {
            QString action = b.toString();
            if (action == "native") {
                buttons << "false";
                continue;
            }
            QStringList seq;
            if (p["macros"].toObject().contains(action)) {
                for (auto v : p["macros"].toObject()[action].toObject()["steps"].toArray()) {
                    auto step = v.toArray();
                    seq << QString("{%1,%2}").arg(quote(step.at(0).toString())).arg(step.at(1).toInt());
                }
            } else if (action != "off")
                seq << "{" + quote(action) + ",0}";
            buttons << "{" + seq.join(',') + "}";
        }
        const double gain = p["levels"].toArray().at(p["slot"].toInt()).toDouble() / p["base"].toDouble();
        auto profile = p["linear"].toBool() ? "custom 1 0 " + QString::number(gain, 'f', 8)
                                            : QStringLiteral("adaptive");
        out += "  [" + quote(id) + "]={names={" + names.join(',') + "},buttons={" + buttons.join(',') +
               "},profile=" + quote(profile) +
               ",scroll=" + QString::number(p["scroll"].toDouble() / 100, 'f', 2) +
               ",natural=" + (p["natural"].toBool() ? "true" : "false") +
               ",hop=" + (p["hop"].toBool() ? "true" : "false") + "},\n";
    }
    return (out + "}\n").toUtf8();
}
} // namespace Profiles
