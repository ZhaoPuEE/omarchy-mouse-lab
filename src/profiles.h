#pragma once
#include <QJsonObject>
namespace Profiles {
QJsonObject defaults(bool example = false);
QJsonObject initial(const QJsonObject &previous = {});
QJsonObject current(const QJsonObject &db, const QString &id);
QJsonObject update(QJsonObject db, QString id, QJsonObject info, QJsonObject profile, QString intent);
bool validBinding(QString combo);
QByteArray compile(const QJsonObject &db, QString *error);
} // namespace Profiles
