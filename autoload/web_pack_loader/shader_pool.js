// Kho shader dịch trước của bản web (window.foxyShaders). dev/tools/package_web_itch.py chèn file này vào index.html.
//
// Vì sao có: khu nào cũng cần 80-230 chương trình shader, trình duyệt dịch mất 10-30 s nếu đợi tới lúc vào khu.
// Kho dịch chúng ngay trong ngữ cảnh WebGL của game từ lúc trang còn đang tải dữ liệu và lúc người chơi ở menu. Khi
// Godot link một chương trình có mã giống hệt thì nhận luôn bản đã dịch. Không dựa vào bộ đệm shader của trình duyệt:
// bộ đệm đó nhỏ và bị xoá khi máy thiếu RAM (đo 25/12/2026).
//
// Danh sách mã shader (web_shaders.json.gz) do dev/tools/web_shaders/capture_web_shaders.mjs ghi lại. Danh sách cũ
// hoặc thiếu thì shader đó dịch như bình thường: vào khu chậm hơn, hình vẫn đúng.
(function () {
	const COMPLETION_STATUS = 0x91B1;
	const HINT_KEY = 'foxy.shader_zones';
	const BOOT = 'boot';
	// Đuôi tên danh sách phụ: shader của kỹ năng, vũ khí, bùa mà hồ sơ mới chưa có
	const POWERS_SUFFIX = '+';
	// Số chương trình dịch cùng lúc. Đo trên 8 luồng, Intel UHD: ở menu 48 cho tổng thời gian ngắn nhất; lúc vào khu
	// 24 để chừa CPU cho việc đọc scene. Lúc trang còn tải dữ liệu phải nhẹ tay: 48 ở đây làm nghẽn cả việc tải, mạng
	// nhanh mà menu hiện sau 23-35 s thay vì 10 s. booting: gửi một lượt trước khi engine chiếm luồng chính
	const PARALLEL = { download: 4, booting: 24, menu: 48, loading: 24 };
	// Ngoài khu sắp vào, dịch sẵn thêm chừng này khu kế tiếp trên đường chơi (giới hạn bộ nhớ GPU)
	const ZONES_AHEAD = 2;
	const FEED_INTERVAL_MS = 16;
	// Phải giống thuộc tính Godot xin (platform/web/display_server_web.cpp): canvas chỉ có một ngữ cảnh, ai xin trước
	// thì thuộc tính của người đó được dùng
	const CONTEXT_ATTRIBUTES = {
		alpha: false, depth: true, stencil: false, antialias: false, premultipliedAlpha: true,
		preserveDrawingBuffer: true, powerPreference: 'default',
	};
	// Tiện ích Emscripten bật sẵn cho Godot, bật trước để mã dịch trong cùng điều kiện
	const EXTENSIONS = ['ANGLE_instanced_arrays', 'EXT_clip_control', 'EXT_color_buffer_float', 'EXT_color_buffer_half_float',
		'EXT_conservative_depth', 'EXT_depth_clamp', 'EXT_disjoint_timer_query_webgl2', 'EXT_float_blend', 'EXT_polygon_offset_clamp',
		'EXT_texture_compression_bptc', 'EXT_texture_compression_rgtc', 'EXT_texture_filter_anisotropic', 'EXT_texture_norm16',
		'KHR_parallel_shader_compile', 'NV_shader_noperspective_interpolation', 'OES_texture_float_linear', 'OES_vertex_array_object',
		'OVR_multiview2', 'WEBGL_blend_func_extended', 'WEBGL_clip_cull_distance', 'WEBGL_compressed_texture_astc',
		'WEBGL_compressed_texture_etc', 'WEBGL_compressed_texture_etc1', 'WEBGL_compressed_texture_s3tc',
		'WEBGL_compressed_texture_s3tc_srgb', 'WEBGL_draw_buffers', 'WEBGL_multi_draw', 'WEBGL_polygon_mode'];
	// Godot chèn vào mọi shader hạt phần tính 32 lực hút và 32 vật cản (GPUParticlesAttractor / GPUParticlesCollision).
	// Game không dùng node nào trong số đó nên hai vòng lặp chạy 0 lần, nhưng trình duyệt vẫn mất 2-2,7 s để dịch chúng.
	// Dùng tới các node đó thì phải bỏ danh sách này và ghi lại danh sách shader
	const UNUSED_PARTICLE_CODE = [
		['i < attractor_count', 'i < 0u'],
		['i < collider_count', 'i < 0u'],
		['collider_count == 1u && colliders', 'false && colliders'],
	];
	// Hàm WebGL nhận chương trình ở tham số đầu: chuyển sang bản lấy từ kho
	const PROGRAM_METHODS = ['getProgramParameter', 'getProgramInfoLog', 'getUniformLocation', 'getActiveUniform',
		'getActiveUniforms', 'getUniformIndices', 'getUniformBlockIndex', 'getActiveUniformBlockParameter',
		'getActiveUniformBlockName', 'uniformBlockBinding', 'getAttribLocation', 'getActiveAttrib',
		'getTransformFeedbackVarying', 'getFragDataLocation', 'getUniform', 'validateProgram', 'isProgram'];

	// Băm 53 bit (cyrb53): giữ nguyên văn mã làm khoá thì tốn hàng chục MB
	function hash(text) {
		let a = 0xdeadbeef;
		let b = 0x41c6ce57;
		for (let i = 0; i < text.length; i++) {
			const c = text.charCodeAt(i);
			a = Math.imul(a ^ c, 2654435761);
			b = Math.imul(b ^ c, 1597334677);
		}
		a = Math.imul(a ^ (a >>> 16), 2246822507) ^ Math.imul(b ^ (b >>> 13), 3266489909);
		b = Math.imul(b ^ (b >>> 16), 2246822507) ^ Math.imul(a ^ (a >>> 13), 3266489909);
		return (4294967296 * (2097151 & b) + (a >>> 0)).toString(36) + '.' + text.length;
	}

	function keyOf(vertex, fragment, attributes, varyings) {
		return hash(vertex) + '|' + hash(fragment) + '|' + JSON.stringify([attributes, varyings]);
	}

	function stripUnused(source) {
		if (!source.includes(UNUSED_PARTICLE_CODE[0][0])) {
			return source;
		}
		return UNUSED_PARTICLE_CODE.reduce((text, cut) => text.replace(cut[0], cut[1]), source);
	}

	function readHint() {
		try {
			const hint = JSON.parse(localStorage.getItem(HINT_KEY));
			return hint && typeof hint.zone === 'string' ? hint : null;
		} catch (err) {
			return null;
		}
	}

	function writeHint(zone, powers) {
		try {
			localStorage.setItem(HINT_KEY, JSON.stringify({ zone, powers }));
		} catch (err) {
			// Trình duyệt chặn lưu trữ trong iframe: lần sau dịch theo thứ tự của người chơi mới
		}
	}

	function create(canvas) {
		const gl = canvas.getContext('webgl2', CONTEXT_ATTRIBUTES);
		if (!gl) {
			return null;
		}
		const supported = new Set(gl.getSupportedExtensions());
		EXTENSIONS.filter((name) => supported.has(name)).forEach((name) => gl.getExtension(name));
		const proto = WebGL2RenderingContext.prototype;
		const call = (name, ...args) => proto[name].apply(gl, args);

		// Chương trình đã gửi dịch mà Godot chưa nhận, theo khoá mã
		const pool = new Map();
		let inFlight = [];
		let list = null;
		const sent = new Set();
		let mode = 'download';
		let queue = [];
		let timer = 0;
		const stats = { hit: 0, miss: 0 };

		// --- Phía Godot: hoãn dịch tới lúc link, có bản trong kho thì dùng luôn -------------------------------------
		gl.createShader = function (type) {
			const shader = call('createShader', type);
			if (shader) {
				shader.foxyVertex = type === gl.VERTEX_SHADER;
			}
			return shader;
		};
		gl.shaderSource = function (shader, source) {
			shader.foxySource = stripUnused(source);
			shader.foxyPooled = false;
		};
		gl.compileShader = function () {};
		function compileNow(shader) {
			if (shader.foxySource !== null && shader.foxySource !== undefined && !shader.foxyPooled) {
				call('shaderSource', shader, shader.foxySource);
				call('compileShader', shader);
				shader.foxySource = null;
			}
		}
		gl.getShaderParameter = function (shader, name) {
			if (shader.foxyPooled && name === gl.COMPILE_STATUS) {
				return true;
			}
			compileNow(shader);
			return call('getShaderParameter', shader, name);
		};
		gl.getShaderInfoLog = function (shader) {
			compileNow(shader);
			return call('getShaderInfoLog', shader);
		};
		gl.attachShader = function (program, shader) {
			(program.foxyShaders || (program.foxyShaders = [])).push(shader);
			call('attachShader', program, shader);
		};
		gl.bindAttribLocation = function (program, index, name) {
			(program.foxyAttributes || (program.foxyAttributes = [])).push([index, name]);
			call('bindAttribLocation', program, index, name);
		};
		gl.transformFeedbackVaryings = function (program, varyings, bufferMode) {
			program.foxyVaryings = [Array.from(varyings), bufferMode];
			call('transformFeedbackVaryings', program, varyings, bufferMode);
		};
		gl.linkProgram = function (program) {
			const shaders = program.foxyShaders || [];
			const vertex = shaders.find((shader) => shader.foxyVertex);
			const fragment = shaders.find((shader) => !shader.foxyVertex);
			if (vertex && fragment && vertex.foxySource && fragment.foxySource) {
				const attributes = program.foxyAttributes || [];
				const varyings = program.foxyVaryings || null;
				const key = keyOf(vertex.foxySource, fragment.foxySource, attributes, varyings);
				if (window.foxyShaderCapture) {
					window.foxyShaderCapture.push([key, vertex.foxySource, fragment.foxySource, attributes, varyings]);
				}
				const ready = pool.get(key);
				if (ready) {
					pool.delete(key);
					program.foxyReal = ready;
					shaders.forEach((shader) => {
						shader.foxyPooled = true;
						shader.foxySource = null;
					});
					stats.hit++;
					return;
				}
			}
			stats.miss++;
			shaders.forEach(compileNow);
			call('linkProgram', program);
		};
		PROGRAM_METHODS.forEach((name) => {
			gl[name] = function (program, ...args) {
				return proto[name].call(gl, (program && program.foxyReal) || program, ...args);
			};
		});
		// Gọi mỗi lệnh vẽ: viết riêng để không cấp phát mảng tham số
		const useProgram = proto.useProgram;
		gl.useProgram = function (program) {
			useProgram.call(gl, (program && program.foxyReal) || program);
		};
		gl.deleteProgram = function (program) {
			if (program && program.foxyReal) {
				call('deleteProgram', program.foxyReal);
				program.foxyReal = null;
			}
			call('deleteProgram', program);
		};

		// --- Dịch trước ---------------------------------------------------------------------------------------------
		// Mã lưu dạng đoạn [dòng đầu, số dòng] trong bảng dòng chung: các shader giống nhau tới 95%
		function unpack(runs) {
			const lines = [];
			for (let i = 0; i < runs.length; i += 2) {
				for (let n = 0; n < runs[i + 1]; n++) {
					lines.push(list.lines[runs[i] + n]);
				}
			}
			return lines.join('\n');
		}

		function compile(index) {
			const [key, vertex, fragment, attributes, varyings] = list.programs[index];
			sent.add(index);
			const program = call('createProgram');
			[[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]].forEach(([type, runs]) => {
				const shader = call('createShader', type);
				call('shaderSource', shader, unpack(runs));
				call('compileShader', shader);
				call('attachShader', program, shader);
				call('deleteShader', shader);
			});
			attributes.forEach(([slot, name]) => call('bindAttribLocation', program, slot, name));
			if (varyings) {
				call('transformFeedbackVaryings', program, varyings[0], varyings[1]);
			}
			call('linkProgram', program);
			pool.set(key, program);
			inFlight.push(program);
		}

		function feed() {
			inFlight = inFlight.filter((program) => !call('getProgramParameter', program, COMPLETION_STATUS));
			const limit = PARALLEL[mode] || 0;
			while (queue.length > 0 && inFlight.length < limit) {
				const index = queue.shift();
				if (!sent.has(index)) {
					compile(index);
				}
			}
			if (queue.length === 0 || limit === 0) {
				clearInterval(timer);
				timer = 0;
			}
		}

		function start(names) {
			queue = [];
			names.forEach((name) => queue.push(...((list && list.zones[name]) || [])));
			if (timer === 0 && queue.length > 0) {
				timer = setInterval(feed, FEED_INTERVAL_MS);
			}
		}

		const namesOf = (zone, powers) => (powers ? [zone, zone + POWERS_SUFFIX] : [zone]);

		// Khu sẽ vào trước, rồi vài khu kế tiếp trên đường chơi
		function menuNames(hint) {
			const route = list.route;
			const zone = hint ? hint.zone : route[0];
			const next = route.indexOf(zone) + 1;
			const names = [BOOT, ...namesOf(zone, hint && hint.powers)];
			if (next > 0) {
				route.slice(next, next + ZONES_AHEAD).forEach((name) => names.push(...namesOf(name, hint && hint.powers)));
			}
			return names;
		}

		return {
			stats,
			poolSize: () => pool.size,
			// Khu vào gần nhất ở lần chơi trước, rỗng = chưa chơi. Trang dùng để tải trước đúng gói dữ liệu
			lastZone() {
				const hint = readHint();
				return hint ? hint.zone : '';
			},
			// Danh sách tải xong. Chưa biết hồ sơ nào sẽ chơi nên đoán theo khu vào gần nhất ở lần chơi trước
			setList(value) {
				list = value;
				if (mode !== 'loading' && mode !== 'playing') {
					start(menuNames(readHint()));
				}
			},
			// Trang báo: dữ liệu tải xong, engine sắp khởi động và luồng chính sẽ đứng vài giây. Gửi sẵn việc cho lúc đó
			booting() {
				mode = 'booting';
				feed();
			},
			// Game báo: đang ở menu, "Tiếp tục" sẽ vào khu này
			atMenu(zone, powers) {
				mode = 'menu';
				writeHint(zone, powers);
				if (list) {
					start(menuNames({ zone, powers }));
				}
			},
			// Game báo: đang ở màn tải của khu này. Chỉ dịch cho khu này
			loading(zone, powers) {
				mode = 'loading';
				writeHint(zone, powers);
				start(namesOf(zone, powers));
			},
			// Game báo: đang chơi. Không dịch ngầm nữa vì CPU bận dịch làm khung hình tụt từ 18 xuống 95 ms (đo 25/12/2026)
			playing() {
				mode = 'playing';
				queue = [];
			},
			// Rời menu mà không qua màn tải khu (chơi mạng): cũng là đang chơi
			leftMenu() {
				if (mode !== 'loading') {
					this.playing();
				}
			},
		};
	}

	async function fetchList(url) {
		const response = await fetch(url);
		if (!response.ok) {
			throw new Error('HTTP ' + response.status + ' ' + url);
		}
		const data = await response.arrayBuffer();
		const head = new Uint8Array(data, 0, 2);
		// Máy chủ có thể đã tự giải nén .gz lúc gửi: nhận theo nội dung chứ không theo tên
		if (head[0] !== 0x1f || head[1] !== 0x8b) {
			return JSON.parse(new TextDecoder().decode(data));
		}
		return new Response(new Response(data).body.pipeThrough(new DecompressionStream('gzip'))).json();
	}

	// Gọi trước khi Godot khởi động. listUrl rỗng = không có danh sách, chỉ bỏ phần thừa trong shader hạt
	window.foxyStartShaderPool = function (canvas, listUrl) {
		try {
			const pool = create(canvas);
			if (pool === null) {
				return;
			}
			window.foxyShaders = pool;
			// Không có tiện ích này (Firefox) thì dịch trước sẽ làm trang đứng, nên để Godot tự dịch như cũ
			if (listUrl && canvas.getContext('webgl2').getExtension('KHR_parallel_shader_compile')) {
				fetchList(listUrl).then(pool.setList).catch((err) => {
					console.warn('[Foxy] Không đọc được danh sách shader, shader sẽ dịch lúc vào khu: ' + err);
				});
			}
		} catch (err) {
			console.warn('[Foxy] Không tạo được kho shader: ' + err);
		}
	};
}());
