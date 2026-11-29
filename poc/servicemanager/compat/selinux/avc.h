/* SELinux is not used in the container; see selinux_stub.c. */
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <sys/types.h>
#ifndef __unused
#define __unused __attribute__((unused))
#endif
typedef unsigned short security_class_t;
struct selabel_handle;
union selinux_callback {
	int (*func_log)(int type, const char *fmt, ...);
	int (*func_audit)(void *auditdata, security_class_t cls, char *msgbuf, size_t msgbufsize);
};
#define SELINUX_CB_LOG 0
#define SELINUX_CB_AUDIT 1
int is_selinux_enabled(void);
int getcon(char **con);
int getpidcon(pid_t pid, char **con);
void freecon(char *con);
int selinux_check_access(const char *scon, const char *tcon, const char *tclass, const char *perm, void *aux);
int selabel_lookup(struct selabel_handle *h, char **con, const char *key, int type);
void selabel_close(struct selabel_handle *h);
int selinux_status_open(int fallback);
int selinux_status_updated(void);
void selinux_set_callback(int type, union selinux_callback cb);
