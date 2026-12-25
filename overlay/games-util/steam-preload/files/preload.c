/* Steam's ARM client reports every processor as "ARM-64" "Unknown". This gives it the values of the running one. */
#include <dlfcn.h>
#include <glob.h>
#include <pthread.h>
#include <stdio.h>

struct cpu {
	int size;
	char counts[12];
	long long hertz;
	const char *vendor, *name;
	char rest[16];
};

static struct cpu *cpu;
static char name[64] = "Snapdragon ";

static void correct(void)
{
	void *tier0 = dlopen("libtier0_s.so", RTLD_LAZY | RTLD_NOLOAD);
	struct cpu *(*original)(void) = (struct cpu * (*)(void)) dlsym(tier0, "_Z17GetCPUInformationv");
	size_t prefix = sizeof("Snapdragon ") - 1;
	glob_t limits;
	FILE *file;

	cpu = original();
	/* Another size is another layout */
	if (cpu->size != sizeof(*cpu))
		return;

	cpu->vendor = "Qualcomm";
	if ((file = fopen("/sys/devices/soc0/machine", "r"))) {
		if (fscanf(file, "%50s", name + prefix) == 1)
			cpu->name = name;
		fclose(file);
	}

	if (glob("/sys/devices/system/cpu/cpu*/cpufreq/cpuinfo_max_freq", 0, NULL, &limits))
		return;
	for (size_t i = 0; i < limits.gl_pathc; i++) {
		long long kilohertz;

		if (!(file = fopen(limits.gl_pathv[i], "r")))
			continue;
		if (fscanf(file, "%lld", &kilohertz) == 1 && kilohertz * 1000 > cpu->hertz)
			cpu->hertz = kilohertz * 1000;
		fclose(file);
	}
	globfree(&limits);
}

/* GetCPUInformation() */
struct cpu *_Z17GetCPUInformationv(void)
{
	static pthread_once_t once = PTHREAD_ONCE_INIT;

	pthread_once(&once, correct);
	return cpu;
}
