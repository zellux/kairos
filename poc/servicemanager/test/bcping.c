/* Cross-process binder round trip through servicemanager.
 *
 *   bcping serve NAME   register NAME and answer pings forever
 *   bcping ping NAME N  look NAME up and send it N
 *
 * The server replies with N+1, so a correct answer proves the transaction went
 * client -> kernel -> server -> kernel -> client with the v8 protocol.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "binder.h"

#define PING_CODE 1

uint32_t svcmgr_lookup(struct binder_state *bs, uint32_t target, const char *name);
int svcmgr_publish(struct binder_state *bs, uint32_t target, const char *name, void *ptr);

static int token;

static int ping_handler(struct binder_state *bs, struct binder_transaction_data *txn,
		struct binder_io *msg, struct binder_io *reply)
{
	uint32_t n;

	if (txn->target.ptr != (binder_uintptr_t)(uintptr_t)&token || txn->code != PING_CODE)
		return -1;
	n = bio_get_uint32(msg);
	fprintf(stderr, "serve: got %u from pid %d uid %d\n", n, txn->sender_pid, txn->sender_euid);
	bio_put_uint32(reply, n + 1);
	return 0;
}

int main(int argc, char **argv)
{
	struct binder_state *bs;
	struct binder_io msg, reply;
	unsigned iodata[512 / 4];
	uint32_t handle, n;

	if (argc < 3) {
		fprintf(stderr, "usage: %s serve NAME | ping NAME N\n", argv[0]);
		return 2;
	}
	bs = binder_open(128 * 1024);
	if (!bs)
		return 1;

	if (!strcmp(argv[1], "serve")) {
		if (svcmgr_publish(bs, BINDER_SERVICE_MANAGER, argv[2], &token))
			return 1;
		fprintf(stderr, "serve: published %s\n", argv[2]);
		binder_loop(bs, ping_handler);
		return 0;
	}

	n = argc > 3 ? strtoul(argv[3], NULL, 0) : 41;
	handle = svcmgr_lookup(bs, BINDER_SERVICE_MANAGER, argv[2]);
	fprintf(stderr, "ping: lookup(%s) = %x\n", argv[2], handle);
	if (!handle)
		return 1;
	bio_init(&msg, iodata, sizeof(iodata), 4);
	bio_put_uint32(&msg, n);
	if (binder_call(bs, &msg, &reply, handle, PING_CODE))
		return 1;
	fprintf(stderr, "ping: sent %u, got %u\n", n, bio_get_uint32(&reply));
	binder_done(bs, &msg, &reply);
	return 0;
}
