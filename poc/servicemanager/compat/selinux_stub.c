/* SELinux stubs: report SELinux as disabled so servicemanager allows all. */
#include <errno.h>
#include <selinux/android.h>

int is_selinux_enabled(void) { return 0; }
int getcon(char **con) { *con = NULL; errno = ENOSYS; return -1; }
int getpidcon(pid_t pid, char **con) { (void)pid; *con = NULL; errno = ENOSYS; return -1; }
void freecon(char *con) { (void)con; }
int selinux_check_access(const char *s, const char *t, const char *c, const char *p, void *a)
{ (void)s; (void)t; (void)c; (void)p; (void)a; return 0; }
int selabel_lookup(struct selabel_handle *h, char **con, const char *k, int t)
{ (void)h; (void)k; (void)t; *con = NULL; return -1; }
void selabel_close(struct selabel_handle *h) { (void)h; }
int selinux_status_open(int fallback) { (void)fallback; return -1; }
int selinux_status_updated(void) { return 0; }
void selinux_set_callback(int type, union selinux_callback cb) { (void)type; (void)cb; }
struct selabel_handle *selinux_android_service_context_handle(void) { return NULL; }
int selinux_log_callback(int type, const char *fmt, ...) { (void)type; (void)fmt; return 0; }
