/* Corrects what Steam's ARM client believes about the device: its processor, and the letters on its buttons. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <glob.h>
#include <link.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

struct cpu {
	int size;
	char counts[12];
	long long hertz;
	const char *vendor, *name;
	char rest[16];
};

static struct cpu *cpu;
static char name[64] = "Snapdragon ";

/* Steam calls every processor "ARM-64" "Unknown" */
static void correct_cpu(void)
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

/* Bit 26 of a controller's abilities stands for Nintendo's letters, but every handheld gets the constant 0x160bfff */
static int add_nintendo_letters(struct dl_phdr_info *module, size_t size, void *done)
{
	static const char client[] = "/steamrtarm64/steamclient.so";
	size_t length = strlen(module->dlpi_name);
	long page = sysconf(_SC_PAGESIZE);

	if (length < sizeof(client) || strcmp(module->dlpi_name + length - (sizeof(client) - 1), client))
		return 0;
	*(int *)done = 1;
	for (int i = 0; i < module->dlpi_phnum; i++) {
		const ElfW(Phdr) *segment = &module->dlpi_phdr[i];
		uint32_t *code = (uint32_t *)(module->dlpi_addr + segment->p_vaddr);
		uint32_t low[32] = { 0 };

		if (segment->p_type != PT_LOAD || !(segment->p_flags & PF_X))
			continue;
		for (size_t j = 0; j < segment->p_filesz / sizeof(*code); j++) {
			void *start = (void *)((uintptr_t)&code[j] & -page);

			/* mov xN, #low */
			if ((code[j] & 0xffe00000) == 0xd2800000)
				low[code[j] & 31] = code[j] >> 5 & 0xffff;
			/* movk xN, #0x160, lsl 16 */
			if ((code[j] & ~31u) != 0xf2a02c00 || low[code[j] & 31] != 0xbfff)
				continue;
			if (mprotect(start, page, PROT_READ | PROT_WRITE | PROT_EXEC))
				continue;
			code[j] |= 1 << (26 - 16 + 5);
			__builtin___clear_cache((char *)&code[j], (char *)&code[j + 1]);
			mprotect(start, page, PROT_READ | PROT_EXEC);
		}
	}
	return 1;
}

/* GetCPUInformation(), which Steam also calls right after it has loaded its client library */
struct cpu *_Z17GetCPUInformationv(void)
{
	static pthread_once_t once = PTHREAD_ONCE_INIT;
	static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
	static int done;

	pthread_once(&once, correct_cpu);
	pthread_mutex_lock(&lock);
	if (!done)
		dl_iterate_phdr(add_nintendo_letters, &done);
	pthread_mutex_unlock(&lock);
	return cpu;
}
