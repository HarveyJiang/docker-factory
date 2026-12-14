// 构建期修补上游 packages/web/tsconfig.server.json：
// 关闭 declaration/sourceMap/inlineSources。
// v2.10 起 tsc 生成 .d.ts 会报 TS4023（RESOLVED_WORKTREE_START_COMMIT 无法命名）；
// 工厂镜像构建后本就要删 .d.ts/.map，运行时不需要类型声明。
// 用法：builder 阶段 COPY 到 /tmp，cwd=/app 下执行 `bun /tmp/patch-tsconfig.mjs`。
import { readFileSync, writeFileSync } from 'node:fs';

const p = 'packages/web/tsconfig.server.json';
const j = JSON.parse(readFileSync(p, 'utf8'));
j.compilerOptions = Object.assign({}, j.compilerOptions, {
  declaration: false,
  sourceMap: false,
  inlineSources: false,
});
writeFileSync(p, JSON.stringify(j, null, 2) + '\n');
console.log(`patched ${p}: declaration=false sourceMap=false inlineSources=false`);
