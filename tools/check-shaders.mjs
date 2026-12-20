#!/usr/bin/env node
// 零依赖 GLSL Shader 与 Stage3D 不变量静态守卫（T-VIS-02）：
//   node tools/check-shaders.mjs
// 检查项：
// 1. 扫描 client/shaders/ 下全部 .gdshader（含 2D 与 3D）：
//    - ()、{}、[] 括号配平（忽略 // 和 /* */ 注释）
//    - 所有字面量数值 smoothstep(a, b, x) 严格满足 a < b（GLES3 移动端未定义行为守卫）
//    - 无 g_wet / g_snow / g_night 之外的新增 global uniform
// 2. 扫描 client/scripts/world3d/stage3d.gd 与 client/scripts/world/actor.gd：
//    - BUILDERS 里注册的每个场景脚本不得在 stage3d.gd 中 preload(...)
//    - Stage3D.FIG_SCALE 数值必须与 Actor.BODY_3D_K 完全相等

import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const shadersDir = join(root, "client", "shaders");
const stagePath = join(root, "client", "scripts", "world3d", "stage3d.gd");
const actorPath = join(root, "client", "scripts", "world", "actor.gd");
const ALLOWED_GLOBALS = new Set(["g_wet", "g_snow", "g_night"]);
const STRICT = process.argv.includes("--strict");
// 存量未修的旧 3D shader 倒置 smoothstep 基线（待对应文件通道后续修成 1.0 - smoothstep(b, a, x)）；
// 默认模式打印精确文件:行号告警并保持 exit 0，任何新增倒置立即 exit 1；传 --strict 可把存量也升为错误。
const LEGACY_SMOOTHSTEP = new Set([
	"client/shaders/3d/cloth_wave.gdshader|smoothstep(0.32, 0.26, d + 0.06 * sin(atan(f.y, f.x) * 5.0))",
	"client/shaders/3d/cloth_wave.gdshader|smoothstep(0.12, 0.06, abs(d - 0.36))",
	"client/shaders/3d/cloth_wave.gdshader|smoothstep(0.08, 0.03, d)",
	"client/shaders/3d/face_tex.gdshader|smoothstep(-0.4, -1.0, yy)",
	"client/shaders/3d/title_cloud.gdshader|smoothstep(1.0, 0.65, uv.x)",
	"client/shaders/3d/title_cloud.gdshader|smoothstep(1.0, 0.55, uv.y)",
	"client/shaders/3d/title_sky.gdshader|smoothstep(0.0, -0.15, h)",
	"client/shaders/3d/title_water.gdshader|smoothstep(-60.0, -125.0, wpos.z)",
]);

function collectShaders(dir) {
	const out = [];
	for (const entry of readdirSync(dir).sort()) {
		const full = join(dir, entry);
		const st = statSync(full);
		if (st.isDirectory()) {
			out.push(...collectShaders(full));
		} else if (entry.endsWith(".gdshader")) {
			out.push(full);
		}
	}
	return out;
}

// 去除 // 与 /* */ 注释，但保留换行和占位空格，保证报错行号与列号精确不变
function stripComments(src) {
	let out = "";
	let i = 0;
	while (i < src.length) {
		const ch = src[i];
		const nx = src[i + 1];
		if (ch === "/" && nx === "/") {
			out += "  ";
			i += 2;
			while (i < src.length && src[i] !== "\n") {
				out += " ";
				i++;
			}
		} else if (ch === "/" && nx === "*") {
			out += "  ";
			i += 2;
			while (i < src.length && !(src[i] === "*" && src[i + 1] === "/")) {
				out += src[i] === "\n" ? "\n" : " ";
				i++;
			}
			if (i < src.length) {
				out += "  ";
				i += 2;
			}
		} else {
			out += ch;
			i++;
		}
	}
	return out;
}

function lineAt(src, index) {
	let line = 1;
	for (let i = 0; i < index && i < src.length; i++) {
		if (src[i] === "\n") line++;
	}
	return line;
}

function checkBrackets(clean, relPath, errors) {
	const stack = [];
	const pairs = { ")": "(", "}": "{", "]": "[" };
	for (let i = 0; i < clean.length; i++) {
		const ch = clean[i];
		if (ch === "(" || ch === "{" || ch === "[") {
			stack.push({ ch, line: lineAt(clean, i) });
		} else if (ch in pairs) {
			const top = stack.pop();
			if (!top || top.ch !== pairs[ch]) {
				const ln = lineAt(clean, i);
				errors.push(`${relPath}:${ln} 括号不匹配：多出或错配 "${ch}"${top ? `（期望闭合 "${top.ch}"@L${top.line}）` : ""}`);
			}
		}
	}
	for (const unclosed of stack) {
		errors.push(`${relPath}:${unclosed.line} 括号未闭合："${unclosed.ch}"`);
	}
}

function splitTopLevelArgs(argStr) {
	const args = [];
	let depth = 0;
	let start = 0;
	for (let i = 0; i < argStr.length; i++) {
		const ch = argStr[i];
		if (ch === "(" || ch === "[" || ch === "{") depth++;
		else if (ch === ")" || ch === "]" || ch === "}") depth--;
		else if (ch === "," && depth === 0) {
			args.push(argStr.slice(start, i).trim());
			start = i + 1;
		}
	}
	args.push(argStr.slice(start).trim());
	return args;
}

function parseNumericLiteral(expr) {
	const s = expr.trim();
	if (/^[+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?$/.test(s)) {
		return Number(s);
	}
	return null;
}

function checkSmoothsteps(clean, relPath, errors, warnings, seenLegacy) {
	const re = /\bsmoothstep\s*\(/g;
	let match;
	while ((match = re.exec(clean)) !== null) {
		const openIdx = match.index + match[0].length - 1;
		let depth = 1;
		let i = openIdx + 1;
		while (i < clean.length && depth > 0) {
			if (clean[i] === "(") depth++;
			else if (clean[i] === ")") depth--;
			i++;
		}
		if (depth !== 0) continue; // 括号不匹配已由 checkBrackets 报错
		const argStr = clean.slice(openIdx + 1, i - 1);
		const args = splitTopLevelArgs(argStr);
		if (args.length < 3) continue;
		const a = parseNumericLiteral(args[0]);
		const b = parseNumericLiteral(args[1]);
		if (a !== null && b !== null && !(a < b)) {
			const ln = lineAt(clean, match.index);
			const sig = `smoothstep(${args[0]}, ${args[1]}, ${args[2]})`;
			const key = `${relPath}|${sig}`;
			const msg = `${relPath}:${ln} smoothstep 字面量参数倒置或相等：${sig}（GLES3 要求严格 a < b）`;
			if (!STRICT && LEGACY_SMOOTHSTEP.has(key)) {
				seenLegacy.add(key);
				warnings.push(msg);
			} else {
				errors.push(msg);
			}
		}
	}
}

function checkGlobalUniforms(clean, relPath, errors) {
	const re = /\bglobal\s+uniform\s+\w+\s+([A-Za-z_]\w*)/g;
	let match;
	while ((match = re.exec(clean)) !== null) {
		const name = match[1];
		if (!ALLOWED_GLOBALS.has(name)) {
			const ln = lineAt(clean, match.index);
			errors.push(`${relPath}:${ln} 新增了未授权的 global uniform "${name}"（仅允许：${[...ALLOWED_GLOBALS].join(", ")}）`);
		}
	}
}

function stripGdComments(src) {
	return src
		.split("\n")
		.map((line) => {
			let inStr = null;
			for (let i = 0; i < line.length; i++) {
				const ch = line[i];
				if (inStr) {
					if (ch === "\\") i++;
					else if (ch === inStr) inStr = null;
				} else if (ch === '"' || ch === "'") {
					inStr = ch;
				} else if (ch === "#") {
					return line.slice(0, i);
				}
			}
			return line;
		})
		.join("\n");
}

function checkStageInvariants(errors) {
	const stageRaw = readFileSync(stagePath, "utf8");
	const stageClean = stripGdComments(stageRaw);
	const actorRaw = readFileSync(actorPath, "utf8");
	const actorClean = stripGdComments(actorRaw);

	// 1. 检查 BUILDERS 中所有脚本路径在 stage3d.gd 里不得出现 preload(...)
	const buildersMatch = stageClean.match(/const\s+BUILDERS\s*:=\s*\{([\s\S]*?)\}/);
	let builderCount = 0;
	if (!buildersMatch) {
		errors.push("client/scripts/world3d/stage3d.gd: 未找到 const BUILDERS 字典");
	} else {
		const paths = [...buildersMatch[1].matchAll(/:\s*"([^"]+\.gd)"/g)].map((m) => m[1]);
		builderCount = paths.length;
		if (paths.length === 0) {
			errors.push("client/scripts/world3d/stage3d.gd: BUILDERS 为空或格式无法识别");
		}
		for (const p of paths) {
			const preloadRe = new RegExp(`preload\\s*\\(\\s*["']${p.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}["']\\s*\\)`);
			if (preloadRe.test(stageClean)) {
				errors.push(`client/scripts/world3d/stage3d.gd: BUILDERS 懒加载违反——不得 preload("${p}")`);
			}
		}
	}

	// 2. 检查 Stage3D.FIG_SCALE == Actor.BODY_3D_K
	const figMatch = stageClean.match(/const\s+FIG_SCALE\s*(?::\s*float\s*)?(?::=|=)\s*([+-]?\d+(?:\.\d+)?)/);
	const bodyMatch = actorClean.match(/const\s+BODY_3D_K\s*(?::\s*float\s*)?(?::=|=)\s*([+-]?\d+(?:\.\d+)?)/);
	if (!figMatch) {
		errors.push("client/scripts/world3d/stage3d.gd: 未找到 const FIG_SCALE");
	}
	if (!bodyMatch) {
		errors.push("client/scripts/world/actor.gd: 未找到 const BODY_3D_K");
	}
	if (figMatch && bodyMatch) {
		const figVal = Number(figMatch[1]);
		const bodyVal = Number(bodyMatch[1]);
		if (figVal !== bodyVal) {
			errors.push(`缩放不同步：Stage3D.FIG_SCALE (${figVal}) != Actor.BODY_3D_K (${bodyVal})`);
		}
	}

	return {
		builderCount,
		figScale: figMatch ? Number(figMatch[1]) : null,
		body3dK: bodyMatch ? Number(bodyMatch[1]) : null,
	};
}

const errors = [];
const warnings = [];
const seenLegacy = new Set();
const shaderFiles = collectShaders(shadersDir);
for (const file of shaderFiles) {
	const rel = relative(root, file).replace(/\\/g, "/");
	const src = readFileSync(file, "utf8");
	const clean = stripComments(src);
	checkBrackets(clean, rel, errors);
	checkSmoothsteps(clean, rel, errors, warnings, seenLegacy);
	checkGlobalUniforms(clean, rel, errors);
}
const stageInfo = checkStageInvariants(errors);

console.log(`[check-shaders] 扫描 ${shaderFiles.length} 个 .gdshader，${stageInfo.builderCount} 个 BUILDERS，FIG_SCALE=${stageInfo.figScale} / BODY_3D_K=${stageInfo.body3dK}`);
if (warnings.length > 0) {
	for (const w of warnings) {
		console.warn(`  ⚠ [存量待修] ${w}`);
	}
	console.warn(`[check-shaders] 存量告警 ${warnings.length} 条（传 --strict 可升级为错误；新增倒置始终阻断）`);
}
if (!STRICT) {
	for (const key of LEGACY_SMOOTHSTEP) {
		if (!seenLegacy.has(key)) {
			console.log(`  ℹ [基线已修] ${key} 已不存在，可从 LEGACY_SMOOTHSTEP 移除`);
		}
	}
}
if (errors.length > 0) {
	for (const err of errors) {
		console.error(`  ✗ ${err}`);
	}
	console.error(`[check-shaders] 发现 ${errors.length} 个问题`);
	process.exit(1);
}
console.log("[check-shaders] ✓ 守卫通过（括号配平、无新增倒置 smoothstep、global uniform 合法、懒加载与角色缩放一致）");
