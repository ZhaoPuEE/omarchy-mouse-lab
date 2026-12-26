#pragma once
#include <QJsonArray>
#include <QJsonObject>

namespace Devices {
QString identify(QString name);
QString link(QString bus, QString vid, QString pid, QString product);
QStringList aliases(QString id);
QString label(QString id);
QJsonObject scan();
QJsonObject demo();
} // namespace Devices
