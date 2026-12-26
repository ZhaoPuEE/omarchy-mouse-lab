#include "backend.h"
#include "devices.h"
#include "profiles.h"
#include "theme.h"
#include "translator.h"
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QImage>
#include <QJsonDocument>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTextStream>
#include <QThread>
#include <QTimer>

static const QString name = "omarchy-mouse-lab";
static int fail(const QString &message) {
    QTextStream(stderr) << message << Qt::endl;
    return 1;
}
static int command(const QStringList &args, const QString &root) {
    const QString mode = args.value(1);
    QString error;
    QJsonObject result;
    if (mode == "devices")
        result = Devices::scan();
    else if (mode == "check" || mode == "init") {
        auto db = Backend::load(root, &error);
        if (!error.isEmpty()) return fail(error);
        auto lua = Profiles::compile(db, &error);
        if (!error.isEmpty()) return fail(error);
        if (mode == "init") {
            if (!QDir().mkpath(root)) return fail("Could not create the configuration folder");
            if (!Backend::write(root + "/lab.lua", lua, &error) ||
                !Backend::write(root + "/lab.json", QJsonDocument(db).toJson(), &error))
                return fail(error);
        }
        result = {{"version", 1}, {"profiles", db["devices"].toObject().size()}, {"valid", true}};
    } else if (mode == "bar" && QStringList{"show", "hide"}.contains(args.value(2))) {
        bool visible = args.value(2) == "show";
        if (!Backend::setupBar(visible, &error))
            return fail(error.isEmpty() ? "Could not update the bar" : error);
        result = {{"visible", visible}};
    } else if (mode == "skill" && args.value(2) == "install") {
        auto dir = QDir::homePath() + "/.agents/skills/" + name;
        QFile file(":/SKILL.md");
        if (!QDir().mkpath(dir) || !file.open(QIODevice::ReadOnly) || QFile::exists(dir + "/SKILL.md") ||
            !Backend::write(dir + "/SKILL.md", file.readAll(), &error))
            return fail("Could not install skill or file exists.");
        result = {{"installed", true}};
    } else {
        QTextStream(stdout) << "omarchy-mouse-lab [open|demo|devices|check|init|bar show|bar hide|skill "
                               "install] [--json]\n";
        return mode == "--help" ? 0 : 1;
    }
    QTextStream(stdout) << QJsonDocument(result).toJson(args.contains("--json") ? QJsonDocument::Compact
                                                                                : QJsonDocument::Indented)
                        << Qt::endl;
    return 0;
}
int main(int argc, char **argv) {
    const QString cmd = argc > 1 ? QString::fromLocal8Bit(argv[1]) : "open";
    const auto root = QDir::homePath() + "/.config/" + name;
    if (cmd != "open" && cmd != "demo") {
        QCoreApplication app(argc, argv);
        return command(app.arguments(), root);
    }
    bool preview = cmd == "demo";
    QGuiApplication app(argc, argv);
    app.setApplicationName(name);
    app.setDesktopFileName(name);
    app.setApplicationVersion("0.1.1");
    app.setWindowIcon(QIcon(":/icon.svg"));
    const auto address =
        QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + "/omarchy-mouse-lab.sock";
    QLockFile lock(address + ".lock");
    QLocalServer server;
    if (!preview) {
        // A Unix socket using Qt's UserAccessOption can replace a live path on listen().
        // Elect one editor before binding, including when two launcher events race.
        lock.setStaleLockTime(0);
        if (!lock.tryLock()) {
            for (int i = 0; i < 20; ++i) {
                QLocalSocket socket;
                socket.connectToServer(address);
                if (socket.waitForConnected(100)) return 0;
                QThread::msleep(50);
            }
            return fail("Cannot reach the running Mouse Lab editor.");
        }
        server.setSocketOptions(QLocalServer::UserAccessOption);
        QLocalServer::removeServer(address);
        if (!server.listen(address)) return fail("Cannot start the local control socket.");
    }
    QQuickStyle::setStyle("Material");
    auto localLanguage = root + "/language";
    Translator translator(!preview && QFile::exists(localLanguage) ? localLanguage : QString());
    app.installTranslator(&translator);
    Theme theme({}, preview ? QString() : root + "/appearance");
    Backend backend(preview, root);
    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlApplicationEngine::retranslate);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty()) return 1;
    auto *w = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QObject::connect(&server, &QLocalServer::newConnection, w, [&] {
        if (auto *s = server.nextPendingConnection()) s->deleteLater();
        w->show();
        w->raise();
        w->requestActivate();
    });
    if (preview && argc > 2) {
        auto args = app.arguments();
        backend.select(args.value(3, "pro"));
        w->setProperty("tab", args.value(4).toInt());
        if (args.value(5) == "editor")
            QMetaObject::invokeMethod(w, "editKey", Q_ARG(QVariant, QVariant(1)));
        QTimer::singleShot(650, w, [&, args] {
            auto image = w->grabWindow();
            app.exit(image.save(args[2]) ? 0 : 1);
        });
    }
    return app.exec();
}
