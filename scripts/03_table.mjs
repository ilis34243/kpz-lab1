import fs from "node:fs";

const files = process.argv.slice(2);
for (const f of files) {
	const txt = fs.readFileSync(`logs/03_cache/${f}.txt`, "utf8").split("\n");
	const steps = new Map();
	for (const line of txt) {
		const m = /^#(\d+) \[(\d+\/\d+)\] (.*)$/u.exec(line);
		if (m) {
			steps.set(m[1], { order: m[2], instr: m[3].slice(0, 42), state: "exec" });
			continue;
		}
		const c = /^#(\d+) CACHED$/u.exec(line);
		if (c && steps.has(c[1])) steps.get(c[1]).state = "CACHED";
	}
	const list = [...steps.values()];
	const cached = list.filter((s) => s.state === "CACHED").length;
	console.log(`--- ${f}: кроків ${list.length}, з кешу ${cached}, виконано ${list.length - cached}`);
	for (const s of list) console.log(`   [${s.order}] ${s.instr.padEnd(42)} ${s.state}`);
}
