// An always empty clipboard: SDL games crash when Android has none. The real service replaces this one.
#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <stddef.h>

// Part of Android's libbinder_ndk, but not of the NDK
binder_status_t AServiceManager_addService(AIBinder *binder, const char *name);
void ABinderProcess_joinThreadPool(void);

static void *create(void *data)
{
	return data;
}

static void destroy(void *data)
{
	(void)data;
}

static binder_status_t transact(AIBinder *binder, transaction_code_t code, const AParcel *in, AParcel *out)
{
	(void)binder, (void)code, (void)in;
	// No exception, then null for a clip or false for a question
	AParcel_writeInt32(out, 0);
	return AParcel_writeInt32(out, 0);
}

int main(void)
{
	AIBinder_Class *clipboard = AIBinder_Class_define("android.content.IClipboard", create, destroy, transact);

	if (AServiceManager_addService(AIBinder_new(clipboard, NULL), "clipboard") != STATUS_OK)
		return 1;
	ABinderProcess_joinThreadPool();
}
