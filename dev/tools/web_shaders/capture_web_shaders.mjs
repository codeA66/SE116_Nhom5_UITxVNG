// Ghi danh sách shader mà từng khu dùng trên web, để trang dịch sẵn lúc tải và ở menu (autoload/web_pack_loader/shader_pool.js).
// Chạy game thật trong Chrome (GPU thật, hồ sơ trình duyệt mới cho mỗi khu), vào từng khu và ghi mọi chương trình
// WebGL mà Godot link. Cần Node 22+ và Chrome. Xem README.md cùng thư mục.
//
//   node capture_web_shaders.mjs <thư mục web đã giải nén từ zip của package_web_itch.py> --godot <Godot console>
//     --measure      chỉ đo thời gian vào khu, không ghi danh sách. Mỗi khu là một người chơi quay lại có hồ sơ dở ở đó,
//                    trình duyệt chưa lưu gì (như lúc game vừa có bản mới)
//     --route        (cùng --measure) người chơi mới đi liền các khu
//     --zones a,b    chỉ các khu có đường dẫn chứa chữ này. Khu ghi xong được lưu tạm, đủ mọi khu thì mới ghép danh sách
//     --mbps 50      giả lập tốc độ mạng (mặc định: không giới hạn)
//     --wait 2       giây đứng ở menu trước khi vào khu
//     --stay 3       giây ở lại mỗi khu
import { spawn, spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const PROJECT = path.resolve(HERE, '../../..');
const OUTPUT = path.join(HERE, 'web_shaders.json.gz');
// Đường chơi: sau khu này thường tới khu nào. Kho dịch sẵn khu sắp vào và vài khu kế tiếp. Thêm khu mới vào đây
const ROUTE = [
	'tutorial/tutorial', 'temple_center/hub/hub',
	'zone_1_wind/level_1/tiers/tier_1', 'zone_1_wind/level_1/tiers/tier_2', 'zone_1_wind/level_1/tiers/tier_3',
	'zone_1_wind/final_boss/wind_final_arena',
	'zone_2_fire/tier_1/tier_1', 'zone_2_fire/tier_2/tier_2', 'zone_2_fire/level_3/rooms/tier_3/tier_3_walkthrough',
	'zone_2_fire/level_3/pyralon_arena/pyralon_arena',
	'zone_3_ice/tier_1/tier_1', 'zone_3_ice/tier_2/tier_2', 'zone_3_ice/tier_3/tier_3',
	'zone_3_ice/boss_arenas/frostguard_jarl_arena/frostguard_jarl_arena',
].map((zone) => `res://levels/${zone}.tscn`);
const CHROME_PATHS = [process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe',
	'/usr/bin/google-chrome', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'];
const TIMEOUT_BASE_MS = 60000;
const TIMEOUT_PER_ZONE_MS = 60000;
// Chrome có thể tự tắt khi máy thiếu RAM: mở lại chừng này lần cho mỗi khu
const ATTEMPTS = 2;
// Khu hướng dẫn chơi trước khi có kỹ năng nào nên không cần danh sách phụ
const NO_POWERS = 'tutorial/tutorial';
// Tỉ lệ nén gzip lúc máy chủ gửi, để tính đúng lượng tải khi giả lập mạng (đo 25/12/2026)
const GZIP_RATIO = { '.pck': 1.23, '.wasm': 3.9 };
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };

const argv = process.argv.slice(2);
const option = (name, fallback) => (argv.includes(name) ? argv[argv.indexOf(name) + 1] : fallback);
const webDir = argv[0];
const measure = argv.includes('--measure');
const mbps = Number(option('--mbps', 0));
const godot = option('--godot', process.env.GODOT);
const chrome = CHROME_PATHS.find((file) => file && fs.existsSync(file));
if (!webDir || !fs.existsSync(path.join(webDir, 'core.pck')) || !godot || !chrome) {
	console.error('Cần: thư mục web có core.pck, --godot <đường dẫn Godot console>, và Chrome (hoặc biến CHROME).');
	process.exit(1);
}
const filter = option('--zones', '').split(',').filter(Boolean);
const zones = ROUTE.filter((zone) => filter.length === 0 || filter.some((text) => zone.includes(text)));

const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'foxy-shaders-'));
const probeCore = path.join(temp, 'core.pck');
const injected = spawnSync(godot, ['--headless', '--path', PROJECT, '-s', path.join(HERE, 'inject_probe.gd'), '--', path.resolve(webDir, 'core.pck'), probeCore],
	{ encoding: 'utf8', env: { ...process.env, APPDATA: temp, LOCALAPPDATA: temp } });
if (injected.status !== 0 || !fs.existsSync(probeCore)) {
	console.error(injected.stdout, injected.stderr);
	process.exit(1);
}

const network = { start: 0, sent: 0 };
async function sendThrottled(file, response) {
	const data = fs.readFileSync(file);
	const chunk = 262144;
	for (let i = 0; i < data.length; i += chunk) {
		response.write(data.subarray(i, i + chunk));
		network.sent += chunk / GZIP_RATIO[path.extname(file)];
		const wait = network.start + (network.sent * 8) / (mbps * 1000) - Date.now();
		if (wait > 5) {
			await new Promise((resolve) => setTimeout(resolve, wait));
		}
	}
	response.end();
}
const server = http.createServer((request, response) => {
	const name = decodeURIComponent(request.url.split('?')[0]).replace(/^\/$/, '/index.html');
	const file = name === '/core.pck' ? probeCore : path.join(webDir, name);
	if (!fs.existsSync(file)) {
		response.statusCode = 404;
		response.end();
		return;
	}
	response.setHeader('content-type', MIME[path.extname(file)] || 'application/octet-stream');
	if (mbps > 0 && GZIP_RATIO[path.extname(file)]) {
		sendThrottled(file, response);
	} else {
		fs.createReadStream(file).pipe(response);
	}
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const origin = `http://127.0.0.1:${server.address().port}`;

// Chạy trong trang, trước mọi script khác
function pageSetup() {
	const params = new URLSearchParams(location.search);
	if (params.get('resume') === '1') {
		localStorage.setItem('foxy.shader_zones', JSON.stringify({ zone: params.get('zones').split(',')[0], powers: false }));
	}
	window.foxyShaderCapture = [];
	window.foxyMarks = [];
	window.foxyFrames = [];
	window.foxyMark = (text) => window.foxyMarks.push([text, Math.round(performance.now()), window.foxyShaderCapture.length]);
	let last = performance.now();
	const tick = () => {
		const now = performance.now();
		window.foxyFrames.push([Math.round(now), Math.round(now - last)]);
		last = now;
		requestAnimationFrame(tick);
	};
	requestAnimationFrame(tick);
}

async function runSession(query, readResult, timeout) {
	const profile = fs.mkdtempSync(path.join(temp, 'chrome-'));
	const browser = spawn(chrome, ['--headless=new', '--enable-gpu', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
		'--no-first-run', '--no-default-browser-check', '--disable-extensions', '--mute-audio', '--window-size=1280,720',
		'--autoplay-policy=no-user-gesture-required', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
	const address = await new Promise((resolve) => {
		let text = '';
		browser.stderr.on('data', (data) => {
			text += data;
			const found = text.match(/ws:\/\/\S+/);
			if (found) {
				resolve(found[0]);
			}
		});
	});
	const pages = await (await fetch(`http://${new URL(address).host}/json`)).json();
	const socket = new WebSocket(pages.find((page) => page.type === 'page').webSocketDebuggerUrl);
	await new Promise((resolve) => { socket.onopen = resolve; });
	let closed = false;
	const waiting = new Map();
	const errors = [];
	let nextId = 0;
	const send = (method, params = {}) => new Promise((resolve, reject) => {
		if (closed) {
			reject(new Error('Chrome đã tắt giữa chừng'));
			return;
		}
		waiting.set(++nextId, { resolve, reject });
		socket.send(JSON.stringify({ id: nextId, method, params }));
	});
	socket.onmessage = (event) => {
		const message = JSON.parse(event.data);
		if (message.id) {
			waiting.get(message.id)?.resolve(message.result);
			waiting.delete(message.id);
		} else if (message.method === 'Runtime.consoleAPICalled') {
			const text = message.params.args.map((arg) => arg.value ?? arg.description).join(' ');
			if (/error|warn|\[Foxy\]/i.test(text)) {
				errors.push(text.slice(0, 300));
			}
		}
	};
	// Không có đoạn này thì lời gọi đang chờ không bao giờ trả về và công cụ treo mãi (25/12/2026)
	socket.onclose = () => {
		closed = true;
		waiting.forEach(({ reject }) => reject(new Error('Chrome đã tắt giữa chừng')));
		waiting.clear();
	};
	const evaluate = async (expression) => (await send('Runtime.evaluate', { expression, returnByValue: true }))?.result?.value;
	await send('Runtime.enable');
	await send('Page.enable');
	await send('Page.addScriptToEvaluateOnNewDocument', { source: `(${pageSetup})()` });
	network.start = Date.now();
	network.sent = 0;
	await send('Page.navigate', { url: `${origin}/?${query}` });
	const deadline = Date.now() + timeout;
	let finished = false;
	while (!finished && Date.now() < deadline) {
		await new Promise((resolve) => setTimeout(resolve, 300));
		finished = await evaluate("window.foxyMarks.some((mark) => mark[0] === 'end')") === true;
	}
	const result = JSON.parse(await evaluate(`JSON.stringify({ marks: foxyMarks, frames: foxyFrames, capture: ${readResult ? 'foxyShaderCapture' : '[]'},
		stats: window.foxyShaders ? foxyShaders.stats : null })`));
	if (option('--shot')) {
		const shot = await send('Page.captureScreenshot', { format: 'png' });
		fs.writeFileSync(option('--shot'), Buffer.from(shot.data, 'base64'));
	}
	await send('Browser.close').catch(() => {});
	await new Promise((resolve) => { browser.on('exit', resolve); setTimeout(resolve, 3000); });
	return { ...result, finished, errors };
}

function report(session) {
	const find = (text) => session.marks.find((mark) => mark[0] === text)?.[1];
	console.log(`  menu sau ${(find('menu') / 1000).toFixed(1)} s; kho: ${JSON.stringify(session.stats)}${session.finished ? '' : '; HẾT GIỜ'}`);
	for (const [text, time] of session.marks.filter((mark) => mark[0].startsWith('go '))) {
		const name = text.slice(3);
		const done = find('done ' + name);
		const stay = find('stay ' + name);
		// Bỏ giây đầu: tên khu và hiệu ứng mở màn
		const frames = session.frames.filter((frame) => frame[0] > done + 1000 && frame[0] < stay).map((frame) => frame[1]).sort((a, b) => a - b);
		const at = (part) => frames[Math.floor((frames.length - 1) * part)];
		console.log(`  ${((done - time) / 1000).toFixed(1).padStart(5)} s  ${name.replace('res://levels/', '')}  (khung giữa ${at(0.5)} ms, 99% ${at(0.99)}, dài nhất ${at(1)})`);
	}
	[...new Set(session.errors)].slice(0, 5).forEach((text) => console.log('  !', text));
}

const programs = new Map();
const lists = { boot: new Set() };
// Đoạn của phiên theo mốc: trước mốc "go" đầu tiên là khởi động + menu
function collect(session) {
	const starts = session.marks.filter((mark) => mark[0].startsWith('go '));
	session.capture.forEach((program, index) => {
		const mark = starts.filter((start) => start[2] <= index).pop();
		const name = mark ? mark[0].slice(3) : 'boot';
		if (!programs.has(program[0])) {
			programs.set(program[0], { index: programs.size, program });
		}
		(lists[name] || (lists[name] = new Set())).add(programs.get(program[0]).index);
	});
}

function writeList() {
	const lineIds = new Map();
	// Đoạn [dòng đầu, số dòng]: dòng mới được đánh số liên tiếp nên cả khối mã chung chỉ tốn hai số
	const pack = (source) => {
		const runs = [];
		for (const line of source.split('\n')) {
			if (!lineIds.has(line)) {
				lineIds.set(line, lineIds.size);
			}
			const id = lineIds.get(line);
			if (runs.length > 0 && runs[runs.length - 2] + runs[runs.length - 1] === id) {
				runs[runs.length - 1]++;
			} else {
				runs.push(id, 1);
			}
		}
		return runs;
	};
	const packed = [...programs.values()].map(({ program: [key, vertex, fragment, attributes, varyings] }) => [key, pack(vertex), pack(fragment), attributes, varyings]);
	// Danh sách phụ của khu ("+") chỉ giữ phần khu gốc chưa có
	const zonesOut = Object.fromEntries(Object.entries(lists).map(([name, set]) => {
		const base = name.endsWith('+') ? lists[name.slice(0, -1)] : null;
		return [name, [...set].filter((index) => !base || !base.has(index))];
	}));
	const text = JSON.stringify({ route: ROUTE, lines: [...lineIds.keys()], programs: packed, zones: zonesOut });
	fs.writeFileSync(OUTPUT, zlib.gzipSync(text, { level: 9 }));
	Object.entries(zonesOut).forEach(([name, list]) => console.log(`  ${String(list.length).padStart(4)} shader  ${name.replace('res://levels/', '')}`));
	console.log(`Ghi ${path.relative(PROJECT, OUTPUT)}: ${programs.size} shader, ${(text.length / 1e6).toFixed(1)} MB, nén ${(fs.statSync(OUTPUT).size / 1e3).toFixed(0)} KB`);
}

async function runWithRetry(group) {
	const powers = !measure && !group.some((zone) => zone.includes(NO_POWERS));
	const query = new URLSearchParams({ zones: group.join(','), wait: option('--wait', '1'), stay: option('--stay', '3'), powers: powers ? '1' : '0',
		resume: measure && !argv.includes('--route') ? '1' : '0' });
	for (let attempt = 1; ; attempt++) {
		try {
			return await runSession(query.toString(), !measure, TIMEOUT_BASE_MS + TIMEOUT_PER_ZONE_MS * group.length);
		} catch (err) {
			console.log(`  ! lần ${attempt}: ${err.message}`);
			if (attempt >= ATTEMPTS) {
				return null;
			}
		}
	}
}

// Kết quả từng khu, gắn với đúng bản build: bị ngắt giữa chừng thì chỉ chạy tiếp các khu còn thiếu
const build = crypto.createHash('sha1').update(fs.readFileSync(path.join(webDir, 'core.pck'))).digest('hex').slice(0, 12);
const partsDir = path.join(os.tmpdir(), `foxy-shader-parts-${build}`);
const partOf = (zone) => path.join(partsDir, `${zone.replace('res://levels/', '').replace(/\W+/g, '-')}.json`);

let failed = false;
const pending = measure ? zones : zones.filter((zone) => !fs.existsSync(partOf(zone)));
const groups = measure && argv.includes('--route') ? [pending] : pending.map((zone) => [zone]);
for (const group of groups) {
	console.log(group.length === 1 ? group[0] : 'Đi liền các khu');
	const session = await runWithRetry(group);
	if (session) {
		report(session);
	}
	if (!session || !session.finished) {
		failed = true;
	} else if (!measure) {
		fs.mkdirSync(partsDir, { recursive: true });
		fs.writeFileSync(partOf(group[0]), JSON.stringify({ marks: session.marks, capture: session.capture }));
	}
}
server.close();
fs.rmSync(temp, { recursive: true, force: true, maxRetries: 5, retryDelay: 500 });
if (!measure) {
	const missing = ROUTE.filter((zone) => !fs.existsSync(partOf(zone)));
	if (missing.length === 0) {
		ROUTE.forEach((zone) => collect(JSON.parse(fs.readFileSync(partOf(zone), 'utf8'))));
		writeList();
		fs.rmSync(partsDir, { recursive: true, force: true });
	} else {
		console.log(`Chưa ghép danh sách, còn thiếu ${missing.length} khu: ${missing.map((zone) => zone.replace('res://levels/', '')).join(', ')}. Chạy lại để ghi tiếp.`);
	}
}
process.exit(failed ? 1 : 0);
