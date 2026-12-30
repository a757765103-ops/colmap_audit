/* Read-only native SQLite bridge. Resolve the system library only for --database.
 * Keep the statement, connection and loaded module in one scoped handle. */
#include <moonbit.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#define LOAD() LoadLibraryExW(L"winsqlite3.dll", NULL, 0x00000800 /* SYSTEM32 */)
#define SYMBOL(m,n) GetProcAddress((HMODULE)(m), n)
#define RELEASE(m) FreeLibrary((HMODULE)(m))
#else
#include <dlfcn.h>
#ifdef __APPLE__
#define LOAD() dlopen("/usr/lib/libsqlite3.dylib", RTLD_NOW | RTLD_LOCAL)
#else
#define LOAD() dlopen("libsqlite3.so.0", RTLD_NOW | RTLD_LOCAL)
#endif
#define SYMBOL(m,n) dlsym(m, n)
#define RELEASE(m) dlclose(m)
#endif

typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
typedef struct {
  void *module;
  sqlite3 *db;
  sqlite3_stmt *stmt;
  int (*open_v2)(const char *, sqlite3 **, int, const char *);
  int (*close)(sqlite3 *);
  int (*prepare_v2)(sqlite3 *, const char *, int, sqlite3_stmt **, const char **);
  int (*step)(sqlite3_stmt *);
  int (*finalize)(sqlite3_stmt *);
  int (*column_type)(sqlite3_stmt *, int);
  int64_t (*column_int64)(sqlite3_stmt *, int);
  const void *(*column_blob)(sqlite3_stmt *, int);
  int (*column_bytes)(sqlite3_stmt *, int);
} Reader;

MOONBIT_FFI_EXPORT void audit_sql_close(void *ptr) {
  Reader *r = (Reader *)ptr;
  if (!r) return;
  if (r->stmt) r->finalize(r->stmt);
  if (r->db) r->close(r->db);
  if (r->module) RELEASE(r->module);
  free(r);
}

MOONBIT_FFI_EXPORT void *audit_sql_open(moonbit_bytes_t name) {
  Reader *r = (Reader *)calloc(1, sizeof(*r));
  if (!r) return NULL;
  r->module = LOAD();
  if (!r->module) goto fail;
#define RESOLVE(f) do { \
    r->f = (void *)SYMBOL(r->module, "sqlite3_" #f); \
    if (!r->f) goto fail; \
  } while (0)
  RESOLVE(open_v2);
  RESOLVE(close);
  RESOLVE(prepare_v2);
  RESOLVE(step);
  RESOLVE(finalize);
  RESOLVE(column_type);
  RESOLVE(column_int64);
  RESOLVE(column_blob);
  RESOLVE(column_bytes);
#undef RESOLVE
  if (r->open_v2((const char *)name, &r->db, 1 /* SQLITE_OPEN_READONLY */, NULL))
    goto fail;
  return r;
fail:
  audit_sql_close(r);
  return NULL;
}

MOONBIT_FFI_EXPORT int32_t audit_sql_ready(void *ptr) { return ptr != NULL; }

MOONBIT_FFI_EXPORT int32_t audit_sql_query(void *ptr, moonbit_bytes_t sql) {
  Reader *r = (Reader *)ptr;
  if (r->stmt) r->finalize(r->stmt);
  r->stmt = NULL;
  return r->prepare_v2(r->db, (const char *)sql, -1, &r->stmt, NULL) == 0 && r->stmt;
}

MOONBIT_FFI_EXPORT int32_t audit_sql_step(void *ptr) {
  Reader *r = (Reader *)ptr;
  return r->step(r->stmt);
}

/* Only nonnegative integer columns are used. Reject other SQLite types. */
MOONBIT_FFI_EXPORT int64_t audit_sql_number(void *ptr, int32_t column) {
  Reader *r = (Reader *)ptr;
  if (r->column_type(r->stmt, column) != 1) return -1;
  return r->column_int64(r->stmt, column);
}

/* A column pointer is only valid until the next step. Copy before returning. */
MOONBIT_FFI_EXPORT moonbit_bytes_t audit_sql_bytes(void *ptr, int32_t column, int32_t type) {
  Reader *r = (Reader *)ptr;
  if (r->column_type(r->stmt, column) != type) return moonbit_make_bytes_raw(0);
  const void *src = r->column_blob(r->stmt, column);
  int size = r->column_bytes(r->stmt, column);
  if (!src || size <= 0 || size > 67108864) return moonbit_make_bytes_raw(0);
  moonbit_bytes_t copy = moonbit_make_bytes_raw(size);
  memcpy(copy, src, (size_t)size);
  return copy;
}
