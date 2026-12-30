///|
#external
priv type Database

///|
#borrow(name)
extern "C" fn db_open(name : Bytes) -> Database = "audit_sql_open"

///|
extern "C" fn Database::close(self : Database) -> Unit = "audit_sql_close"

///|
extern "C" fn Database::ready(self : Database) -> Bool = "audit_sql_ready"

///|
#borrow(sql)
extern "C" fn Database::prepare(self : Database, sql : Bytes) -> Bool = "audit_sql_query"

///|
extern "C" fn Database::step(self : Database) -> Int32 = "audit_sql_step"

///|
extern "C" fn Database::number(self : Database, column : Int32) -> Int64 = "audit_sql_number"

///|
extern "C" fn Database::bytes(
  self : Database,
  column : Int32,
  kind : Int32,
) -> Bytes = "audit_sql_bytes"

///|
priv suberror BadDatabase {
  DbError(String)
}

///|
fn Database::query(self : Database, sql : String) -> Unit raise BadDatabase {
  guard self.prepare(@utf8.encode(sql + "\u{0}")) else {
    raise DbError(
      "Expected a COLMAP database with images, cameras, keypoints and two_view_geometries.",
    )
  }
}

///|
fn Database::next(self : Database) -> Bool raise BadDatabase {
  match self.step() {
    100 => true // SQLITE_ROW
    101 => false // SQLITE_DONE
    _ => raise DbError("Cannot read rows from the COLMAP database.")
  }
}

///|
fn Database::positive(
  self : Database,
  column : Int32,
) -> Int32 raise BadDatabase {
  let n = self.number(column)
  guard n > 0L && n < 2147483647L else {
    raise DbError("Invalid database ID, count or camera dimensions.")
  }
  n.to_int()
}
