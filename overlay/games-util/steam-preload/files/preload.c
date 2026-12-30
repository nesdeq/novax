/* Corrects what Steam's ARM client believes about the device, also inside games, makes novax Proton its default, and gives it a switch for frame generation. */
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
#include <sys/utsname.h>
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

static int replace(uint32_t *code, uint32_t instruction)
{
	long page = sysconf(_SC_PAGESIZE);
	void *start = (void *)((uintptr_t)code & -page);

	if (mprotect(start, page, PROT_READ | PROT_WRITE | PROT_EXEC))
		return 0;
	*code = instruction;
	__builtin___clear_cache((char *)code, (char *)(code + 1));
	mprotect(start, page, PROT_READ | PROT_EXEC);
	return 1;
}

static int is_call(uint32_t code)
{
	return (code & 0xfc000000) == 0x94000000;
}

static uint32_t *target(uint32_t *call)
{
	return call + ((int32_t)(*call << 6) >> 6);
}

struct tool {
	const char *name, *settings;
	int priority;
};

static struct tool *(*valves_choice)(void *, uint32_t), *(*default_tool)(void *, uint32_t);

/* Android games and ARM64 versions keep the tool that Valve chose */
static struct tool *default_for(void *tools, uint32_t app)
{
	struct tool *choice = valves_choice(tools, app);

	if (choice && choice->name && (!strncmp(choice->name, "lepton", strlen("lepton")) || !strcmp(choice->name, "steamrt4-any")))
		return NULL;
	return default_tool(tools, app);
}

/* Keeps a default of priority 250 away from shortcuts to ARM programs, and returns the first of the two calls that would log each use */
static uint32_t *correct_default(uint32_t *branch, uint32_t app)
{
	uint32_t *log[2], *next = branch + (*branch >> 5 & 0x3fff);

	for (int i = 0; i < 2; next++)
		if (is_call(*next))
			log[i++] = next;
	/* cbz in front of the six instructions with the first call's arguments */
	if (target(log[0]) != target(log[1]) || log[0][-7] >> 24 != 0xb4)
		return NULL;
	/* b past the first call, nop for the second, and tbz wN, #31, because only shortcuts have that bit */
	if (!replace(log[0] - 6, 0x14000007) || !replace(log[1], 0xd503201f) || !replace(branch, 0x36f80000 | (*branch & 0x7ffe0) | app))
		return NULL;
	return log[0];
}

/* Calls default_for() instead, over a jump in the place of the unused log call, because this library is out of a call's reach */
static int correct_choice(uint32_t *choice, uint32_t *call, uint32_t *log)
{
	uint64_t address = (uintptr_t)default_for;
	uint32_t *jump = log - 5;

	valves_choice = (struct tool * (*)(void *, uint32_t)) target(choice);
	default_tool = (struct tool * (*)(void *, uint32_t)) target(call);
	/* ldr x16, the address behind it; br x16; bl */
	return replace(jump, 0x58000050) && replace(jump + 1, 0xd61f0200) && replace(jump + 2, address) && replace(jump + 3, address >> 32) &&
	       replace(call, 0x94000000 | ((jump - call) & 0x3ffffff));
}

#define VARIABLE "STEAM_COMPAT_TOOL_MAPPINGS="

/* App, priority and tool. From priority 250 on, the default (app 0) overrides Valve's choice for a game and its Linux version. */
static char tools[] =
	/* In place of the first app's 0, so that the variable is empty until correct_client() writes it */
	VARIABLE "\0"
	" 250 novax-proton,"
	/* Parts of Proton that only exist for Linux: BattlEye, EasyAntiCheat, Voice Files, Contrib */
	"1161040 250 native,1826330 250 native,3086180 250 native,4862110 250 native,"
	/* RimWorld has an ARM64 version, but Valve's choice does not show it */
	"294100 250 steamrt4-any";

/* The environment may only change while Steam has no other threads. Steam's own putenv() reports every use. */
__attribute__((constructor)) static void reserve_tools(void)
{
	int (*original)(char *) = (int (*)(char *)) dlsym(RTLD_NEXT, "putenv");

	if (!strcmp(program_invocation_short_name, "steam"))
		original(tools);
}

static int is_module(const struct dl_phdr_info *module, const char *end)
{
	size_t length = strlen(module->dlpi_name);

	return length > strlen(end) && !strcmp(module->dlpi_name + length - strlen(end), end);
}

static int correct_client(struct dl_phdr_info *module, size_t size, void *done)
{
	if (!is_module(module, "/steamrtarm64/steamclient.so"))
		return 0;
	*(int *)done = 1;
	for (int i = 0; i < module->dlpi_phnum; i++) {
		const ElfW(Phdr) *segment = &module->dlpi_phdr[i];
		uint32_t *code = (uint32_t *)(module->dlpi_addr + segment->p_vaddr);
		uint32_t low[32] = { 0 }, app = 0, *log = NULL;

		if (segment->p_type != PT_LOAD || !(segment->p_flags & PF_X))
			continue;
		for (size_t j = 10; j < segment->p_filesz / sizeof(*code); j++) {
			/* mov xN, #low */
			if ((code[j] & 0xffe00000) == 0xd2800000)
				low[code[j] & 31] = code[j] >> 5 & 0xffff;
			/* movk xN, #0x160, lsl 16: a handheld's abilities, 0x160bfff, where bit 26 stands for Nintendo's letters */
			if ((code[j] & ~31u) == 0xf2a02c00 && low[code[j] & 31] == 0xbfff)
				replace(&code[j], code[j] | 1 << (26 - 16 + 5));

			/* mov wN, w1: the app that a function is called for */
			if ((code[j] & ~31u) == 0x2a0103e0)
				app = code[j] & 31;
			/* ldr w0, [x0, #16]; cmp w0, #249; b.gt: the default's priority */
			if (code[j - 2] == 0xb9401000 && code[j - 1] == 0x7103e41f && (code[j] & 0xfffc001f) == 0x5400000c && app)
				log = correct_default(&code[j], app);
			/* ldr w1, [x0, #16]; cmp w1, w21; csel x20, x20, x0, le: Valve's choice, or the default if its priority is higher */
			if (log && code[j - 2] == 0xb9401001 && code[j - 1] == 0x6b15003f && code[j] == 0x9a80d294 && is_call(code[j - 10]) &&
			    is_call(code[j - 4]) && correct_choice(&code[j - 10], &code[j - 4], log))
				tools[strlen(VARIABLE)] = '0';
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
		dl_iterate_phdr(correct_client, &done);
	pthread_mutex_unlock(&lock);
	return cpu;
}

/* A row in Steam's table of button pictures */
struct picture {
	uint64_t origin;
	const char *family, *button;
	uint64_t style;
};

static void swap(struct picture *row)
{
	const char *button = row[0].button;

	row[0].button = row[1].button;
	row[1].button = button;
}

/* Games that ask Steam for button pictures get those of a Steam Deck, whose A, B, X and Y are where this device has B, A, Y and X */
static int correct_pictures(struct dl_phdr_info *module, size_t size, void *done)
{
	if (!is_module(module, "/linuxarm64/steamclient.so"))
		return 0;
	*(int *)done = 1;
	for (int i = 0; i < module->dlpi_phnum; i++) {
		const ElfW(Phdr) *segment = &module->dlpi_phdr[i];
		uint64_t *words = (uint64_t *)(module->dlpi_addr + segment->p_vaddr);

		if (segment->p_type != PT_GNU_RELRO)
			continue;
		for (size_t j = 0; (j * sizeof(*words)) + 4 * sizeof(struct picture) <= segment->p_memsz; j++) {
			struct picture *row = (struct picture *)&words[j];
			void *start = (void *)((uintptr_t)row & -sysconf(_SC_PAGESIZE));
			size_t length = (char *)(row + 4) - (char *)start;

			/* k_EInputActionOrigin_SteamDeck_A, _B, _X and _Y */
			if (row[0].origin != 333 || row[1].origin != 334 || row[2].origin != 335 || row[3].origin != 336 ||
			    strcmp(row[0].button, "button_a") || strcmp(row[1].button, "button_b") || strcmp(row[2].button, "button_x") ||
			    strcmp(row[3].button, "button_y") || mprotect(start, length, PROT_READ | PROT_WRITE))
				continue;
			swap(&row[0]);
			swap(&row[2]);
			mprotect(start, length, PROT_READ);
			return 1;
		}
	}
	return 1;
}

/* Steam's client library calls this once while a game loads it */
int uname(struct utsname *system)
{
	static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
	static int done;
	int (*original)(struct utsname *) = (int (*)(struct utsname *)) dlsym(RTLD_NEXT, "uname");

	pthread_mutex_lock(&lock);
	if (!done)
		dl_iterate_phdr(correct_pictures, &done);
	pthread_mutex_unlock(&lock);
	return original(system);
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
	if (!state || !hook || !component || !old_switch || !strstr(text, "async WaitForServicesInitialized()"))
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
	/* gamescope_allow_tearing, field 21009 of the settings message, as true or false, once the login has loaded the user's settings */
	fputs(";App.WaitForServicesInitialized().then(()=>SteamClient.Settings.SetSetting(this.msgSettingsPerApp?.is_low_latency_mode_enabled?`iKEKAQ==`:`iKEKAA==`))",
	      changed);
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
