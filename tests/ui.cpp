#include "backend.h"
#include "theme.h"
#include "translator.h"
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSaveFile>
#include <QtTest>

class UiTests : public QObject {
    Q_OBJECT
private slots:
    void initTestCase() { QQuickStyle::setStyle("Material"); }
    void appearance() {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        const auto current = tmp.path() + "/current";
        const auto colors = current + "/theme/colors.toml";
        const auto preference = tmp.path() + "/app/appearance";
        QVERIFY(QDir().mkpath(current + "/theme"));
        auto replace = [](const QString &path, const QByteArray &data) {
            QSaveFile file(path);
            return file.open(QIODevice::WriteOnly) && file.write(data) == data.size() && file.commit();
        };
        QVERIFY(replace(colors, "mode = 'dark' # system\naccent = '#b6b6ee'\n"));
        Theme theme(current, preference);
        QCOMPARE(theme.mode(), "system");
        QVERIFY(!theme.light());
        QCOMPARE(theme.accent(), "#b6b6ee");
        QVERIFY(!theme.setMode("invalid"));
        QVERIFY(!QFile::exists(preference));
        QVERIFY(replace(colors, "mode = 'light'\naccent = '#ffffff'\n"));
        QTRY_VERIFY(theme.light());
        QCOMPARE(theme.accentForeground(), "white");
        QVERIFY(theme.setMode("dark"));
        QVERIFY(!theme.light());
        QVERIFY(replace(colors, "mode = 'light'\naccent = '#000000'\n"));
        QTRY_COMPARE(theme.accentForeground(), "black");
        QVERIFY(!theme.light());
        Theme reopened(current, preference);
        QCOMPARE(reopened.mode(), "dark");
        QVERIFY(!reopened.light());
        QVERIFY(reopened.setMode("light"));
        QVERIFY(reopened.light());
        Theme afterLight(current, preference);
        QCOMPARE(afterLight.mode(), "light");
        QVERIFY(afterLight.setMode("system"));
        Theme follow(current, preference);
        QCOMPARE(follow.mode(), "system");
        QVERIFY(follow.light());
        QVERIFY(QDir().rename(current + "/theme", current + "/theme.old"));
        QVERIFY(QDir().mkpath(current + "/theme"));
        QVERIFY(replace(colors, "theme_type = 'dark'\nbackground = '#ffffff'\n"));
        QTRY_VERIFY(!follow.light());
        QVERIFY(replace(colors, "background = '#ffffff'\n"));
        QTRY_VERIFY(follow.light());
        QVERIFY(replace(colors, "background = '#111111'\n"));
        QTRY_VERIFY(!follow.light());
        QVERIFY(replace(current + "/theme/light.mode", ""));
        QTRY_VERIFY(follow.light());
        QVERIFY(replace(colors, "mode = 'dark'\ntheme_type = 'light'\n"));
        QTRY_VERIFY(!follow.light());
        Theme broken(current, colors + "/invalid");
        QVERIFY(!broken.setMode("light"));
        QCOMPARE(broken.mode(), "system");
        QVERIFY(!broken.light());
        QVERIFY(replace(preference, "bad setting"));
        Theme fallback(current, preference);
        QCOMPARE(fallback.mode(), "system");
    }
    void editor() {
        QTemporaryDir tmp;
        Backend backend(true, tmp.path());
        Theme theme(tmp.path());
        Translator translator(tmp.path() + "/language");
        QQmlApplicationEngine engine;
        engine.rootContext()->setContextProperty("backend", &backend);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.load(QUrl("qrc:/Main.qml"));
        QVERIFY(!engine.rootObjects().isEmpty());
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window);
        auto *editor = window->findChild<QObject *>("assignmentEditor");
        QVERIFY(editor);
        auto *name = editor->findChild<QObject *>("macroName");
        QVERIFY(name);
        QTRY_VERIFY(window->isVisible());
        window->requestActivate();
        QTRY_VERIFY(window->isActive());
        const auto savedProfile = backend.profile();
        auto click = [&](const char *id) {
            auto *item = window->findChild<QQuickItem *>(id);
            QVERIFY2(item, id);
            QTRY_VERIFY(item->isVisible() && item->width() > 0);
            QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier,
                              item->mapToScene(item->boundingRect().center()).toPoint());
        };
        auto *menu = window->findChild<QObject *>("preferences");
        QVERIFY(menu);
        click("openPreferences");
        QTRY_VERIFY(menu->property("visible").toBool());
        click("appearance-light");
        QCOMPARE(theme.mode(), "light");
        QTRY_VERIFY(window->property("lightMode").toBool());
        QVERIFY(window->color().lightness() > 200);
        click("appearance-dark");
        QCOMPARE(theme.mode(), "dark");
        QTRY_VERIFY(!window->property("lightMode").toBool());
        QVERIFY(window->color().lightness() < 60);
        click("appearance-system");
        QCOMPARE(theme.mode(), "system");
        QCOMPARE(backend.profile(), savedProfile);
        QVERIFY(!backend.canUndo());
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY(!menu->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(window, "editKey", Q_ARG(QVariant, 0)));
        QTRY_VERIFY(editor->property("visible").toBool());
        editor->setProperty("recording", true);
        QTest::keyClick(window, Qt::Key_V, Qt::ControlModifier);
        QTRY_COMPARE(backend.profile()["buttons"].toList().at(0).toString(), QString("CTRL+V"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        QVERIFY(QMetaObject::invokeMethod(window, "editKey", Q_ARG(QVariant, 1)));
        editor->setProperty("macro", true);
        name->setProperty("text", "Two keys");
        editor->setProperty("recording", true);
        QTest::keyClick(window, Qt::Key_F1);
        QTest::keyClick(window, Qt::Key_V, Qt::AltModifier);
        QTest::keyClick(window, Qt::Key_Escape);
        QVERIFY(!editor->property("recording").toBool());
        QVERIFY(QMetaObject::invokeMethod(editor, "saveMacro"));
        QVERIFY2(backend.error().isEmpty(), qPrintable(backend.error()));
        auto p = backend.profile();
        auto macroId = p["buttons"].toList().at(1).toString();
        auto steps = p["macros"].toMap()[macroId].toMap()["steps"].toList();
        QCOMPARE(steps.size(), 2);
        QCOMPARE(steps.first().toList().at(0).toString(), QString("F1"));
        QCOMPARE(steps.last().toList().at(0).toString(), QString("ALT+V"));
        QTRY_VERIFY(!editor->property("visible").toBool());
        backend.select("a7");
        QCOMPARE(backend.profile()["buttons"], p["buttons"]);
        QVERIFY(QMetaObject::invokeMethod(window, "editKey", Q_ARG(QVariant, 1)));
        QVERIFY(QMetaObject::invokeMethod(editor, "removeMacro"));
        QCOMPARE(backend.profile()["buttons"].toList().at(1).toString(), QString("native"));
        backend.undo(false);
        QCOMPARE(backend.profile()["buttons"], p["buttons"]);
        backend.undo(true);
        QVERIFY(backend.profile()["macros"].toMap().isEmpty());
        window->setProperty("tab", 1);
        auto *target = window->findChild<QObject *>("targetDpi");
        QVERIFY(target);
        QMetaObject::invokeMethod(target, "forceActiveFocus");
        QTest::keyClick(window, Qt::Key_A, Qt::ControlModifier);
        for (auto key : {Qt::Key_9, Qt::Key_5, Qt::Key_0, Qt::Key_Enter})
            QTest::keyClick(window, key);
        QTRY_COMPARE(backend.profile()["levels"].toList().at(2).toInt(), 950);
        window->setProperty("tab", 2);
        QVERIFY(
            QMetaObject::invokeMethod(window, "patch", Q_ARG(QVariant, "scroll"), Q_ARG(QVariant, 115)));
        QCOMPARE(backend.profile()["scroll"].toInt(), 115);
        QVERIFY(!QFile::exists(tmp.path() + "/lab.json"));
    }
};
QTEST_MAIN(UiTests)
#include "ui.moc"
