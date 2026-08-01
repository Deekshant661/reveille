// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session_dao.dart';

// ignore_for_file: type=lint
mixin _$SessionDaoMixin on DatabaseAccessor<ReveilleDatabase> {
  $MissionSessionsTable get missionSessions => attachedDatabase.missionSessions;
  SessionDaoManager get managers => SessionDaoManager(this);
}

class SessionDaoManager {
  final _$SessionDaoMixin _db;
  SessionDaoManager(this._db);
  $$MissionSessionsTableTableManager get missionSessions =>
      $$MissionSessionsTableTableManager(
        _db.attachedDatabase,
        _db.missionSessions,
      );
}
