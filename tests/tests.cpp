#include "devices.h"
#include "profiles.h"
#include <QtTest>
class LabTests : public QObject {
    Q_OBJECT
private slots:
    void transport() {
        QCOMPARE(Devices::link("0005", "", "", ""), "Bluetooth");
        QCOMPARE(Devices::link("0003", "046d", "4079", ""), "2.4 GHz");
        QCOMPARE(Devices::link("0003", "", "", "Wireless Receiver"), "Receiver");
        QCOMPARE(Devices::link("0003", "", "", "Ordinary Mouse"), "USB");
        QCOMPARE(Devices::link("0003", "", "", "Wired Gaming Mouse"), "USB cable");
        QCOMPARE(Devices::identify("Logitech G Pro "), "pro");
        QCOMPARE(Devices::identify("MCHOSE A7 Pro Mouse"), "a7");
    }
    void shared() {
        auto db = Profiles::initial();
        auto info = Devices::demo();
        auto p = Profiles::current(db, "pro");
        p["base"] = 600;
        p["scroll"] = 120;
        db = Profiles::update(db, "pro", info["pro"].toObject(), p, "publish");
        p["base"] = 800;
        db = Profiles::update(db, "a7", info["a7"].toObject(), p, "join");
        p["scroll"] = 90;
        db = Profiles::update(db, "a7", info["a7"].toObject(), p, "edit");
        QCOMPARE(Profiles::current(db, "pro")["scroll"].toInt(), 90);
        QCOMPARE(Profiles::current(db, "pro")["base"].toInt(), 600);
        p["scroll"] = 55;
        db = Profiles::update(db, "a7", info["a7"].toObject(), p, "own");
        QCOMPARE(Profiles::current(db, "pro")["scroll"].toInt(), 90);
        QString error;
        QVERIFY(!Profiles::compile(db, &error).isEmpty());
        QCOMPARE(Profiles::current(db, "a7")["scroll"].toInt(), 55);
    }
    void aliasCollision() {
        auto db = Profiles::initial();
        auto p = Profiles::current(db, "pro");
        auto info = Devices::demo()["pro"].toObject();
        db = Profiles::update(db, "pro", info, p, "own");
        db = Profiles::update(db, "other", info, p, "own");
        QString error;
        QVERIFY(Profiles::compile(db, &error).isEmpty());
        QVERIFY(!error.isEmpty());
    }
    void validation() {
        auto p = Profiles::defaults(true);
        p["base"] = 800;
        auto db = Profiles::initial();
        auto info = Devices::demo()["pro"].toObject();
        QString e;
        for (QString bad : {"CTRL+X\n", "os.execute('ls')", "m123"}) {
            p["buttons"] = QJsonArray{bad, "native", "off"};
            QVERIFY(Profiles::compile(Profiles::update(db, "pro", info, p, "own"), &e).isEmpty());
        }
        p["buttons"] = QJsonArray{"CTRL+V", "native", "off"};
        info["names"] = QJsonArray{"a\"; --\nx"};
        auto data = Profiles::compile(Profiles::update(db, "pro", info, p, "own"), &e);
        QVERIFY(!data.isEmpty());
        QVERIFY(!data.contains("a\";"));
        p["levels"] = QJsonArray{};
        QVERIFY(Profiles::compile(Profiles::update(db, "pro", info, p, "own"), &e).isEmpty());
    }
};
QTEST_GUILESS_MAIN(LabTests)
#include "tests.moc"
