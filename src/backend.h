#pragma once
#include <QFutureWatcher>
#include <QJsonObject>
#include <QObject>
#include <QTimer>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    Q_PROPERTY(QString selected READ selected NOTIFY changed)
    Q_PROPERTY(QVariantMap profile READ profile NOTIFY changed)
    Q_PROPERTY(QVariantMap info READ info NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(bool demo READ demo CONSTANT)
    Q_PROPERTY(bool integrated READ integrated NOTIFY changed)
    Q_PROPERTY(bool bar READ bar NOTIFY changed)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY changed)
public:
    Backend(bool demo, const QString &root, QObject *parent = nullptr);
    QVariantList devices() const;
    QString selected() const { return id; }
    QVariantMap profile() const;
    QVariantMap info() const;
    QString error() const { return problem; }
    bool demo() const { return preview; }
    bool integrated() const { return ready; }
    bool bar() const { return barVisible; }
    bool canUndo() const { return !undoList.isEmpty(); }
    Q_INVOKABLE void select(QString);
    Q_INVOKABLE void scan();
    Q_INVOKABLE bool setBar(bool visible);
    Q_INVOKABLE bool change(QVariantMap profile, QString intent);
    Q_INVOKABLE void undo(bool redo);
    Q_INVOKABLE void reset();
    Q_INVOKABLE QString keyName(int key, int modifiers) const;
    static bool write(const QString &, const QByteArray &, QString *);
    static QJsonObject load(const QString &, QString *);
    static QString execute(QString cmd, QStringList args, int timeout = 2500);
    static bool setupBar(bool enabled, QString *error);
signals:
    void changed();
    void saved();

private:
    const bool preview;
    const QString root;
    bool ready = false, barVisible = false, broken = false;
    QString id, problem;
    QJsonObject db, live;
    QFutureWatcher<QJsonObject> watcher;
    QTimer timer;
    QList<QJsonObject> undoList, redoList;
    void refresh(QJsonObject d);
    bool commit(const QJsonObject &next);
    QJsonObject describe(QString key) const;
};
