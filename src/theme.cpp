// Theme watching follows Omacut (MIT, David Heinemeier Hansson).
#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QStyleHints>
#include <cmath>

Theme::Theme(const QString &directory, const QString &modeFile, QObject *parent, const QString &hyprctl)
    : QObject(parent),
      m_directory(directory.isEmpty() ? QDir::homePath() + "/.local/state/omarchy/current" : directory),
      m_modeFile(modeFile) {
    if (!m_modeFile.isEmpty()) {
        QFile f(m_modeFile);
        if (f.open(QIODevice::ReadOnly)) {
            const auto mode = f.read(32).trimmed();
            if (mode == "light" || mode == "dark") m_mode = QString::fromLatin1(mode);
        }
    }
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged, this, [this] {
        if (m_mode == "system") m_debounce.start();
    });
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    // Corners follow Hyprland's effective rounding, which themes and personal
    // overrides can both set, so ask hyprctl rather than reading its config.
    // Without Hyprland the corners stay sharp, like Omarchy's default.
    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
                : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                    ? QStandardPaths::findExecutable("hyprctl")
                    : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value =
            QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput()).object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0) return;
        if (value.toInt() != m_radius) {
            m_radius = value.toInt();
            emit changed();
        }
    });
    m_roundingPoll.setInterval(12000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty()) m_roundingPoll.start();
    reload();
}

Theme::~Theme() {
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
}

void Theme::refreshRounding() {
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning) return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
}

bool Theme::setMode(const QString &mode) {
    if (mode != "system" && mode != "dark" && mode != "light") return false;
    if (mode == m_mode) return true;
    // Demo and preview instances never persist changes.
    if (!m_modeFile.isEmpty()) {
        if (!QDir().mkpath(QFileInfo(m_modeFile).absolutePath())) return false;
        QSaveFile f(m_modeFile);
        auto data = mode.toUtf8() + '\n';
        if (!f.open(QIODevice::WriteOnly) || !f.setPermissions(QFile::ReadOwner | QFile::WriteOwner) ||
            f.write(data) != data.size() || !f.commit())
            return false;
    }
    m_mode = mode;
    reload();
    emit modeChanged();
    return true;
}

namespace {
struct DesktopPalette {
    bool light;
    QColor accent;
};

DesktopPalette readDesktop(const QString &dir) {
    QFile file(dir + "/colors.toml");
    QHash<QString, QString> values;
    if (file.open(QIODevice::ReadOnly)) {
        static const QRegularExpression line(
            R"re(^\s*["']?(accent|mode|theme_type|background)["']?\s*=\s*["']?(#[0-9a-fA-F]{6}|light|dark)["']?\s*(?:#.*)?$)re");
        while (!file.atEnd()) {
            const auto match = line.match(QString::fromUtf8(file.readLine()));
            if (match.hasMatch()) values.insert(match.captured(1), match.captured(2));
        }
    }
    // Follow omarchy-theme-color's precedence, including themes from before the mode key.
    const auto mode = values.value("mode", values.value("theme_type"));
    const QColor background(values.value("background"));
    bool light = false;
    if (mode == "light" || mode == "dark")
        light = mode == "light";
    else if (QFileInfo(dir + "/light.mode").isFile())
        light = true;
    else if (background.isValid())
        light = background.red() + background.green() + background.blue() > 382;
    else if (values.isEmpty())
        light = QGuiApplication::styleHints()->colorScheme() == Qt::ColorScheme::Light;
    QColor accent(values.value("accent"));
    if (!accent.isValid()) accent = QColor("#FFD60A");
    return {light, accent};
}

double luminance(const QColor &c) {
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };
    return .2126 * linear(c.redF()) + .7152 * linear(c.greenF()) + .0722 * linear(c.blueF());
}

// Accent text is also used on the slightly tinted hover and selection surfaces.
QString readableAccent(QColor color, bool light) {
    int l = color.lightness();
    const int hue = color.hslHue(), saturation = color.hslSaturation();
    while (light ? luminance(color) > .117 : luminance(color) < .37) {
        l = qBound(0, l + (light ? -3 : 3), 255);
        color.setHsl(hue, saturation, l);
        if (l == 0 || l == 255) break;
    }
    return color.name();
}
} // namespace

QString Theme::accentForeground() const { return luminance(QColor(m_accent)) > .179 ? "black" : "white"; }

void Theme::reload() {
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty()) m_watcher.removePaths(paths);

    // A theme switch replaces symlinks and files, so watch the parents too and
    // re-arm after every change. Watching the nearest existing ancestor means
    // installing Omarchy later works without restarting the app.
    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path)) m_watcher.addPath(path);

    const auto desktop = readDesktop(m_directory + "/theme");
    const bool light = m_mode == "system" ? desktop.light : m_mode == "light";
    const auto accent = readableAccent(desktop.accent, light);
    if (accent != m_accent || light != m_light) {
        m_light = light;
        m_accent = accent;
        emit changed();
    }
}
