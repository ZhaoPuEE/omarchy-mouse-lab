#include "backend.h"
#include "theme.h"
#include "translator.h"
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QtTest>

class UiTests : public QObject {
    Q_OBJECT
private slots:
    void editor() {
        QQuickStyle::setStyle("Material");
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
