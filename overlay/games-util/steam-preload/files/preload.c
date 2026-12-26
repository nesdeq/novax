/* Corrects what Steam's ARM client believes about the device, and gives its interface a switch for frame generation. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <glob.h>
#include <link.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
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

static const char *last(const char *text, const char *end, const char *wanted)
{
	size_t length = strlen(wanted);

	while (end > text && strncmp(end, wanted, length))
		end--;
	return end;
}

/* Steam still saves a low latency mode per game but shows no switch for it, and sends gamescope only the setting for tearing */
static FILE *add_frame_generation(FILE *script)
{
	static const char label[] = "`#QuickAccess_Tab_Perf_EnableVRR`", tearing[] = "setting:`gamescope_allow_tearing`";
	static const char nothing[] = "null}";
	const char *state, *hook, *slot, *component, *old_switch;
	char *text = NULL, wanted[64];
	size_t size = 0;
	FILE *changed;

	if (getdelim(&text, &size, '\0', script) < 0)
		goto unchanged;
	state = strstr(text, "}CreateSettingsUpdateRequest(");
	hook = strstr(text, ".SetLowLatencyModeEnabled]}");
	component = strstr(text, label);
	old_switch = strstr(text, tearing);
	if (!state || !hook || !component || !old_switch)
		goto unchanged;

	hook = last(text, hook, "function ") + strlen("function ");
	snprintf(wanted, sizeof(wanted), "let[t,n]=%.*s();return %s", (int)strcspn(hook, "("), hook, nothing);
	slot = strstr(text, wanted);
	component = last(text, component, "(0,");
	if (!slot || slot > old_switch || old_switch > state)
		goto unchanged;
	slot += strlen(wanted) - strlen(nothing);

	changed = fdopen(memfd_create("steamui", MFD_CLOEXEC), "w+");
	fwrite(text, 1, slot - text, changed);
	fwrite(component, 1, strcspn(component, "{"), changed);
	fputs("{available:!0,label:`Frame Generation`,checked:t,onChange:n})}", changed);
	slot += strlen(nothing);
	fwrite(slot, 1, old_switch - slot, changed);
	fputs("setting:``", changed);
	old_switch += strlen(tearing);
	fwrite(old_switch, 1, state - old_switch, changed);
	/* gamescope_allow_tearing, field 21009 of the settings message, as true or false */
	fputs(";SteamClient.Settings.SetSetting(this.msgSettingsPerApp?.is_low_latency_mode_enabled?`iKEKAQ==`:`iKEKAA==`)", changed);
	fputs(state, changed);
	fclose(script);
	script = changed;
unchanged:
	free(text);
	rewind(script);
	return script;
}

/* Steam's web helper reads the interface with this. The client also does, to check the files, and has to see the real ones. */
FILE *fopen64(const char *path, const char *mode)
{
	FILE *(*original)(const char *, const char *) = (FILE * (*)(const char *, const char *)) dlsym(RTLD_NEXT, "fopen64");
	FILE *file = original(path, mode);

	if (file && !strcmp(program_invocation_short_name, "steamwebhelper") && strstr(path, "/steamui/chunk~") && strstr(path, ".js"))
		return add_frame_generation(file);
	return file;
}
