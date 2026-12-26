#include "devices.h"
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <cstring>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>

namespace Devices {
static QString read(const QString &file) {
    QFile f(file);
    return f.open(QFile::ReadOnly) ? QString::fromUtf8(f.read(8192)).trimmed() : QString();
}

QString identify(QString name) {
    name = name.simplified().toLower();
    if (name == "logitech g pro" || name == "logitech g pro wireless gaming mouse") return "pro";
    if (name == "logitech g304 x" || name == "logitech g304 x lightspeed") return "g304";
    if (name.contains("mchose") && name.contains("a7 pro")) return "a7";
    return {};
}

QString label(QString id) {
    if (id == "pro") return "G PRO Wireless";
    if (id == "g304") return "G304 X";
    if (id == "a7") return "A7 Pro";
    return id;
}

QStringList aliases(QString id) {
    if (id == "pro")
        return {"logitech-g-pro--1", "logitech-g-pro-", "logitech-g-pro-wireless-gaming-mouse"};
    if (id == "g304") return {"logitech-g304-x-1", "logitech-g304-x"};
    if (id == "a7")
        return {"mchose-a7-pro-mouse", "mchose-a7-pro", "mchose-a7-pro-1", "mchose-a7-pro-2.4g-mouse",
                "mchose-a7-pro-wireless-mouse"};
    return {};
}

QString link(QString bus, QString vid, QString pid, QString product) {
    if (bus == "0005") return "Bluetooth";
    if (vid == "046d" && (pid == "4079" || pid == "40bc")) return "2.4 GHz";
    if (bus != "0003") return "HID";
    product = product.toLower();
    if (product.contains("receiver") || product.contains("dongle") || product.contains("2.4g"))
        return "Receiver";
    if ((vid == "046d" && (pid == "c088" || pid == "c0a7")) || product.contains("wired"))
        return "USB cable";
    return "USB"; // Both radios and cables enumerate on the USB bus.
}

// Only read feature indexes and active sensor DPI. Never set host mode or write flash.
static int sensor(const QString &path) {
    int fd = ::open(QFile::encodeName(path).constData(), O_RDWR | O_CLOEXEC | O_NONBLOCK | O_NOFOLLOW);
    if (fd < 0) return 0;
    auto query = [fd](int feature, int function, int param) -> QByteArray {
        unsigned char request[20] = {
            0x11, 1, quint8(feature), quint8(function * 16 + 11), quint8(param >> 8), quint8(param)};
        if (::write(fd, request, 20) != 20) return {};
        QElapsedTimer timer;
        timer.start();
        struct pollfd p = {fd, POLLIN, 0};
        while (timer.elapsed() < 320 && ::poll(&p, 1, qMax(1, 320 - int(timer.elapsed()))) > 0) {
            char reply[64];
            int n = ::read(fd, reply, sizeof(reply));
            if (n <= 0) break;
            if (n >= 9 && !memcmp(reply, request, 4)) return QByteArray(reply + 4, n - 4);
        }
        return {};
    };
    int dpi = 0;
    for (int code : {0x2201, 0x2202}) {
        auto index = query(0, 0, code);
        if (index.isEmpty() || !index[0]) continue;
        auto r = query(quint8(index[0]), code == 0x2201 ? 2 : 5, 0);
        if (r.size() >= 5) {
            dpi = quint8(r.at(1)) * 256 + quint8(r.at(2));
            if (!dpi) dpi = quint8(r.at(3)) * 256 + quint8(r.at(4));
        }
        if (dpi) break;
    }
    ::close(fd);
    return dpi >= 50 && dpi <= 50000 ? dpi : 0;
}

QJsonObject scan() {
    QProcess hypr;
    hypr.start("hyprctl", {"-j", "devices"});
    if (!hypr.waitForFinished(1300)) {
        hypr.kill();
        hypr.waitForFinished();
    }
    QStringList mice;
    for (auto v : QJsonDocument::fromJson(hypr.readAllStandardOutput()).object()["mice"].toArray())
        mice.append(v.toObject()["name"].toString());

    QJsonObject out;
    QDir input("/sys/class/input");
    for (auto event : input.entryList({"event*"}, QDir::Dirs)) {
        QDir dev(input.filePath(event + "/device"));
        if (dev.entryList({"mouse*"}, QDir::Dirs).isEmpty()) continue;
        auto bus = read(dev.filePath("id/bustype"));
        if (bus != "0003" && bus != "0005") continue;
        auto caps = read(dev.filePath("capabilities/rel"));
        if ((caps.section(' ', -1).toULongLong(nullptr, 16) & 3) != 3) continue;
        const auto name = read(dev.filePath("name"));
        if (name.isEmpty() || name.contains(QRegularExpression(
                                  "(touchpad|trackpoint|pointing stick|touchscreen|virtual pointer)",
                                  QRegularExpression::CaseInsensitiveOption)))
            continue;
        const auto vid = read(dev.filePath("id/vendor")), pid = read(dev.filePath("id/product"));
        auto id = identify(name);
        QString slug = name.toLower().replace(' ', '-');
        QStringList candidates = aliases(id);
        candidates.append({slug, slug + "-1", slug + "-", slug + "--1"});
        QStringList matches;
        for (const QString &m : mice)
            if (candidates.contains(m)) matches.append(m);
        if (id.isEmpty()) {
            if (matches.isEmpty() && !mice.isEmpty()) continue;
            id = "usb-" + vid + "-" + pid + "-" + name.toUtf8().toHex().left(96);
        }
        QDir hid(QFileInfo(dev.canonicalPath()).dir().absolutePath() + "/..");
        hid = QDir(hid.canonicalPath());
        if (hid.path().isEmpty() || !hid.path().startsWith("/sys/")) continue;
        QString product;
        QDir parent = hid;
        for (int n = 0; n < 6 && product.isEmpty(); n++, parent.cdUp())
            product = read(parent.filePath("product"));
        QJsonObject d{{"title", label(id) == id ? name : label(id)},
                      {"link", link(bus, vid, pid, product)},
                      {"names", QJsonArray::fromStringList(matches)},
                      {"connected", true}};
        QDir power(hid.filePath("power_supply"));
        for (auto battery : power.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            bool ok = false;
            int val = read(power.filePath(battery + "/capacity")).toInt(&ok);
            if (ok && val >= 0 && val <= 100) d["battery"] = val;
        }
        if (vid == "046d" && (pid == "4079" || pid == "40bc") &&
            hid.dirName().startsWith("0003:046D:" + pid.toUpper() + ".")) {
            for (auto node : QDir(hid.filePath("hidraw")).entryList({"hidraw*"}, QDir::Dirs)) {
                int dpi = sensor("/dev/" + node);
                if (dpi) d["dpi"] = dpi;
            }
        }
        if (out.contains(id)) {
            auto previous = out.value(id).toObject();
            auto paths = previous["names"].toArray();
            for (auto x : d["names"].toArray())
                if (!paths.contains(x)) paths.append(x);
            d["names"] = paths;
        }
        out[id] = d;
    }
    return out;
}

QJsonObject demo() {
    QJsonObject out;
    for (auto id : QStringList{"pro", "g304", "a7"})
        out[id] = QJsonObject{{"title", label(id)},
                              {"connected", true},
                              {"names", QJsonArray::fromStringList(aliases(id))},
                              {"link", id == "a7" ? "Bluetooth" : "2.4 GHz"},
                              {"battery", 82},
                              {"dpi", 800}};
    return out;
}
} // namespace Devices
