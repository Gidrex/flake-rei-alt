/**
 * Glide Browser Configuration
 * File: ~/.config/glide/glide.ts
 *
 * For API details and configuration cookbook, visit:
 * https://glide-browser.app/
 */

// --- TypeScript Definitions for API & Autocomplete ---

interface SearchEngine {
	name: string;
	keyword: string;
	search_url: string;
	favicon_url?: string;
	is_default?: boolean;
}

interface KeymapContext {
	tab_id: number;
	url?: string;
}

interface AutocmdContext {
	tab_id: number;
	url: string;
}

interface GlideOptions {
	native_tabs?: "show" | "hide" | "autohide";
	hint_chars?: string;
	switch_mode_on_focus?: boolean;
	go_next_patterns?: string[];
	go_previous_patterns?: string[];
	keymaps_use_physical_layout?: boolean;
	keyboard_layouts?: string[];
}

interface GlideSearchEngines {
	add(engine: SearchEngine): void;
}

type GlideModeName = "normal" | "insert" | "visual" | "hint" | "command" | "ignore" | "op-pending";

interface GlideKeymaps {
	set(
		mode: GlideModeName | GlideModeName[],
		key: string,
		action: string | ((context: KeymapContext) => void | Promise<void>),
	): void;
	del(
		mode: GlideModeName | GlideModeName[],
		key: string,
	): void;
}

interface GlideAutocmds {
	create(
		event:
			| "UrlEnter"
			| "ConfigLoaded"
			| "ModeChanged"
			| "TabEnter"
			| "CommandLineExit"
			| "AddonInstalled",
		pattern: RegExp,
		callback: (context: AutocmdContext) => void | Promise<void>,
	): void;
	remove(id: string): void;
}

interface GlideExcmds {
	create(
		meta: { name: string; description: string },
		callback: (args: string[]) => void | Promise<void>,
	): void;
}

interface GlideStyles {
	add(styles: string, opts?: { id: string; overwrite?: boolean }): void;
	remove(id: string): boolean;
	has(id: string): boolean;
	get(id: string): string | undefined;
}

interface GlideAddons {
	install(
		xpi_url: string,
		opts?: { force?: boolean; private_browsing_allowed?: boolean },
	): Promise<void>;
	list(types?: string | string[]): Promise<unknown[]>;
}

interface GlidePrefs {
	set(name: string, value: string | number | boolean): void;
	get(name: string): string | number | boolean | undefined;
	clear(name: string): void;
}

interface CommandLineCustomOption {
	label: string;
	description?: string;
	render?(): unknown;
	matches?(props: { input: string }): boolean | null;
	execute(props: { input: string }): void;
}

interface CommandLineShowOpts {
	input?: string;
	title?: string;
	options?: CommandLineCustomOption[];
}

interface GlideAPI {
	o: GlideOptions;
	search_engines: GlideSearchEngines;
	keymaps: GlideKeymaps;
	autocmds: GlideAutocmds;
	excmds: GlideExcmds;
	styles: GlideStyles;
	addons: GlideAddons;
	prefs: GlidePrefs;
	tabs: GlideTabs;
	commandline: {
		show(opts?: CommandLineShowOpts): Promise<void>;
		close(): Promise<boolean>;
		is_active(): boolean;
	};
	include(path: string): void;
}

interface GlideTab {
	id?: number;
	pinned?: boolean;
	active?: boolean;
	lastAccessed?: number;
	title?: string;
	url?: string;
	favIconUrl?: string;
}

declare const DOM: {
	create_element(tag: string, props?: unknown): unknown;
};

interface GlideTabs {
	query(query?: Record<string, unknown>): Promise<GlideTab[]>;
	unload(...tabs: Array<number | GlideTab>): Promise<void>;
}

declare const browser: {
	tabs: {
		remove(tabIds: number | number[]): Promise<void>;
		update(tabId: number, props: { active: boolean }): Promise<unknown>;
		create(props: { url: string }): Promise<unknown>;
	};
	history: {
		search(query: {
			text: string;
			startTime?: number;
			maxResults?: number;
		}): Promise<Array<{ url?: string; title?: string; lastVisitTime?: number }>>;
	};
	search: {
		search(props: { query: string }): Promise<void>;
	};
};

declare const glide: GlideAPI;

// --- Configuration ---

// Customize core behavior of the browser.
glide.o.native_tabs = "show"; // options: "show" | "hide" | "autohide"
glide.o.hint_chars = "asdfghjkl"; // characters used for link hint labels (home-row friendly)
glide.o.switch_mode_on_focus = true; // auto switch to insert mode when a text input gains focus

// Define custom search engines for the address bar.
glide.search_engines.add({
	name: "Google",
	keyword: "g",
	search_url: "https://www.google.com/search?q={searchTerms}",
	is_default: true,
});

glide.search_engines.add({
	name: "GitHub",
	keyword: "gh",
	search_url: "https://github.com/search?q={searchTerms}",
	is_default: false,
});

// Keymaps

// Number ordinary tabs in strip order, independently of the MRU launcher.
for (let position = 1; position <= 10; position++) {
	glide.keymaps.set(["normal", "insert", "visual"], `<A-${position % 10}>`, async () => {
		const tabs = await glide.tabs.query({ currentWindow: true, pinned: false, hidden: false });
		const id = tabs[position - 1]?.id;
		if (id != null) {
			await browser.tabs.update(id, { active: true });
		}
	});
}

glide.styles.add(
	`
	#tabbrowser-tabs[orient="vertical"] :is(#tabs-newtab-button, #vertical-tabs-newtab-button) {
		display: none !important;
	}
	#tabbrowser-tabs {
		counter-reset: ordinary-tab;
	}
	.tabbrowser-tab:not([pinned], [hidden]) {
		counter-increment: ordinary-tab;
	}
	#tabbrowser-tabs .tabbrowser-tab:not([pinned], [hidden]) .tab-content::before {
		content: counter(ordinary-tab);
		margin-inline-end: 5px;
		min-width: 1.4em;
		line-height: 1.4;
		text-align: center;
		font-size: 11px;
		font-weight: 600;
		font-variant-numeric: tabular-nums;
		border-radius: 4px;
		background: color-mix(in srgb, currentColor 14%, transparent);
	}
	#tabbrowser-tabs[orient="vertical"]:not([expanded]) .tabbrowser-tab:not([pinned], [hidden]) .tab-content::before {
		position: absolute;
		inset-inline-start: calc(50% - 17px);
		bottom: 0;
		margin-inline-end: 0;
		min-width: 1.2em;
		font-size: 10px;
		line-height: 1.2;
		color: white;
		background: rgb(0 0 0 / 75%);
		pointer-events: none;
	}
	`,
	{ id: "ordinary-tab-numbers", overwrite: true },
);

// One launcher row: two even columns inside a fixed-width centered block, name
// cell (icon + ellipsis-clipped title) and URL cell keep stable edges
// regardless of URL length.
function launcher_row(title: string, url: string, icon?: string): unknown {
	const clip = { minWidth: "0", overflow: "hidden", textOverflow: "ellipsis", whiteSpace: "nowrap" };
	return DOM.create_element("div", {
		style: { display: "flex", justifyContent: "center", width: "100%" },
		children: [
			DOM.create_element("div", {
				style: { display: "flex", alignItems: "center", gap: "16px", width: "1100px", maxWidth: "100%" },
				children: [
					DOM.create_element("div", {
						style: { display: "flex", alignItems: "center", gap: "8px", width: "480px", flexShrink: "0" },
						children: [
							...(icon != null
								? [
										DOM.create_element("img", {
											src: icon,
											alt: "",
											style: { width: "16px", height: "16px", flexShrink: "0" },
										}),
									]
								: []),
							DOM.create_element("span", { title, style: { flex: "1", ...clip }, children: [title] }),
						],
					}),
					DOM.create_element("span", { style: { flex: "1", opacity: "0.6", ...clip }, children: [url] }),
				],
			}),
		],
	});
}

glide.keymaps.set(["normal", "insert", "visual", "hint", "command", "ignore", "op-pending"], "<C-space>", async () => {
	// MRU tab switcher: most recently used first (built-in `tab` picker
	// follows tab-bar order and has no recency sort). Below the tabs: history
	// sites, most recently visited first, capped to HISTORY_SHOWN rows. Nothing
	// matched at all: a single row that searches the input in the default engine.
	const tabs = (await glide.tabs.query({ currentWindow: true })).sort(
		(a, b) => (b.lastAccessed ?? 0) - (a.lastAccessed ?? 0),
	);
	const hay = (title?: string, url?: string) => `${title ?? ""} ${url ?? ""}`.toLowerCase();
	const open_urls = new Set(tabs.map((tab) => tab.url));
	// shortcut: last 2000 visited pages preloaded once per open (options are static), raise if old sites go missing.
	const history = (await browser.history.search({ text: "", startTime: 0, maxResults: 2000 }))
		.filter((item) => item.url != null && !open_urls.has(item.url))
		.sort((a, b) => (b.lastVisitTime ?? 0) - (a.lastVisitTime ?? 0));
	const history_hays = history.map((item) => hay(item.title, item.url));
	// Glide builds DOM for every option up front, so history gets a fixed pool
	// of HISTORY_SHOWN slot rows refilled on each keystroke with the newest
	// plain-substring hits. matches() runs per slot,
	// so hits are computed once per input.
	const HISTORY_SHOWN = 100;
	let last_q: string | undefined;
	let hits: typeof history = [];
	const history_hits = (q: string) => {
		if (q !== last_q) {
			last_q = q;
			hits = [];
			for (let j = 0; j < history_hays.length && hits.length < HISTORY_SHOWN; j++) {
				if (history_hays[j].includes(q)) {
					hits.push(history[j]);
				}
			}
		}
		return hits;
	};
	await glide.commandline.show({
		title: "tabs (recent first), then history",
		options: [
			...tabs.map((tab) => ({
				label: tab.title ?? tab.url ?? `#${tab.id}`,
				description: tab.url ?? "",
				render: () => launcher_row(tab.title ?? tab.url ?? "", tab.url ?? "", tab.favIconUrl),
				matches: (props: { input: string }) => hay(tab.title, tab.url).includes(props.input.toLowerCase()),
				execute: async () => {
					if (tab.id != null) {
						await browser.tabs.update(tab.id, { active: true });
					}
				},
			})),
			...Array.from({ length: HISTORY_SHOWN }, (_, i) => {
				let row: HTMLElement | undefined;
				let item: (typeof history)[number] | undefined;
				return {
					label: "history",
					render: () => (row = launcher_row("", "") as HTMLElement),
					matches: (props: { input: string }) => {
						item = history_hits(props.input.toLowerCase().trim())[i];
						const [title_el, url_el] = row?.querySelectorAll("span") ?? [];
						if (item != null && title_el != null && url_el != null) {
							title_el.textContent = title_el.title = item.title || item.url!;
							url_el.textContent = item.url!;
						}
						return item != null;
					},
					execute: async () => {
						if (item != null) {
							await browser.tabs.create({ url: item.url! });
						}
					},
				};
			}),
			{
				label: "search",
				render: () => launcher_row("Search in default engine", ""),
				matches: (props: { input: string }) => {
					const q = props.input.toLowerCase();
					return (
						q.trim() !== "" &&
						!tabs.some((tab) => hay(tab.title, tab.url).includes(q)) &&
						history_hits(q.trim()).length === 0
					);
				},
				execute: async (props: { input: string }) => {
					await browser.search.search({ query: props.input.trim() });
				},
			},
		],
	});
});
glide.keymaps.del("normal", "<leader><leader>");

// --- Commandline as a centered floating panel (wofi-like) ---
// Same background as dotfiles/wofi/style.css #window.
glide.styles.add(
	[
		"glide-commandline {",
		"  top: 50% !important;",
		"  bottom: auto !important;",
		"  left: 50% !important;",
		"  transform: translate(-50%, -50%) !important;",
		"  width: min(1150px, 92%) !important;",
		"}",
		"glide-commandline .glide-commandline-container {",
		"  background: linear-gradient(135deg, rgba(30, 30, 46, 0.95) 0%, rgba(59, 66, 82, 0.95) 100%) !important;",
		"  border: 1px solid rgba(255, 255, 255, 0.1) !important;",
		"  border-radius: 16px !important;",
		"  overflow: hidden !important;",
		"  box-shadow: none !important;",
		"}",
		'glide-commandline [anonid="glide-commandline-holder"] {',
		"  background: transparent !important;",
		"  border-top: none !important;",
		"  padding: 10px 15px !important;",
		"}",
		'glide-commandline [anonid="glide-commandline-completions"] {',
		"  background: transparent !important;",
		"  border-top: none !important;",
		"}",
		'glide-commandline [anonid="glide-commandline-completions"] > div {',
		"  min-height: 50vh !important;",
		"  max-height: 70vh !important;",
		"}",
		"glide-commandline input {",
		"  background: linear-gradient(to right, rgba(255, 255, 255, 0.1) 0%, rgba(255, 255, 255, 0.05) 100%) !important;",
		"  border: 1px solid rgba(255, 255, 255, 0.2) !important;",
		"  border-radius: 8px !important;",
		"  padding: 10px !important;",
		"  color: #ffffff !important;",
		"}",
	].join("\n"),
	{ id: "centered-commandline", overwrite: true },
);

// --- Stale tabs ---
// Native Firefox auto-unload after 3h of inactivity (ms).
glide.prefs.set("browser.tabs.min_inactive_duration_before_unload", 3 * 3600 * 1000);

const TAB_UNLOAD_AFTER_MS = 3 * 3600 * 1000;
const TAB_CLOSE_AFTER_MS = 3 * 24 * 3600 * 1000;

// Unload tabs idle >3h, close tabs untouched >3d. Pinned and active tabs are
// never touched. Runs on startup and on every tab switch (no timers).
async function sweep_stale_tabs(): Promise<void> {
	try {
		const now = Date.now();
		const to_unload: number[] = [];
		const to_close: number[] = [];
		for (const tab of await glide.tabs.query({})) {
			if (tab.id == null || tab.pinned || tab.active) {
				continue;
			}
			const idle = now - (tab.lastAccessed ?? now);
			if (idle >= TAB_CLOSE_AFTER_MS) {
				to_close.push(tab.id);
			} else if (idle >= TAB_UNLOAD_AFTER_MS) {
				to_unload.push(tab.id);
			}
		}
		if (to_unload.length > 0) {
			await glide.tabs.unload(...to_unload);
		}
		if (to_close.length > 0) {
			await browser.tabs.remove(to_close);
		}
	} catch {
		// Stale-tab sweep must never break the config; ignore failures.
	}
}

glide.autocmds.create("ConfigLoaded", /.*/, () => void sweep_stale_tabs());
glide.autocmds.create("TabEnter", /.*/, () => void sweep_stale_tabs());
